--!strict
-- Unified Minecraft 1.21.1 MobEffect / Status Effect tracking and ticking for players and mobs.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local PotionData = require(ReplicatedStorage.Shared.data.PotionData)
local CombatKnockback = require(script.Parent.Parent.players.CombatKnockback)

local StatusEffects = {}

local ALL_EFFECT_LIST: { string } = {
	"speed",
	"slowness",
	"haste",
	"mining_fatigue",
	"strength",
	"weakness",
	"resistance",
	"regeneration",
	"poison",
	"fire_resistance",
	"leaping",
	"slow_falling",
}

local ALL_EFFECTS: { [string]: boolean } = {}
for _, eff in ALL_EFFECT_LIST do
	ALL_EFFECTS[eff] = true
end
StatusEffects.ALL_EFFECTS = ALL_EFFECTS

type ModelEffects = {
	expiries: { [string]: number },
	amplifiers: { [string]: number },
	ambient: { [string]: boolean },
	regenTicks: number,
	poisonTicks: number,
}

local active: { [Model]: ModelEffects } = {}
local tickConn: RBXScriptConnection? = nil

local function normalizeEffectId(effectId: string): string
	if effectId == "jump_boost" then
		return "leaping"
	end
	return effectId
end

local function syncAttribute(model: Model, player: Player?, effectId: string, val: number?, amp: number?, isAmbient: boolean?)
	local attr = "Effect_" .. effectId
	local ampVal: number? = if val ~= nil then math.max(0, math.floor(amp or 0)) else nil
	local ambVal: boolean? = if val ~= nil and isAmbient == true then true else nil
	model:SetAttribute(attr, val)
	model:SetAttribute(attr .. "_amp", ampVal)
	model:SetAttribute(attr .. "_ambient", ambVal)
	if player and player.Parent == Players then
		player:SetAttribute(attr, val)
		player:SetAttribute(attr .. "_amp", ampVal)
		player:SetAttribute(attr .. "_ambient", ambVal)
	end
end

local function ensureEntry(model: Model): ModelEffects
	local entry = active[model]
	if entry then
		return entry
	end
	entry = {
		expiries = {},
		amplifiers = {},
		ambient = {},
		regenTicks = 0,
		poisonTicks = 0,
	}
	active[model] = entry
	model.Destroying:Connect(function()
		active[model] = nil
	end)
	return entry
end

function StatusEffects.apply(
	model: Model,
	effectId: PotionData.EffectId | string,
	durationSec: number,
	amplifier: number?,
	isAmbient: boolean?
)
	local canonId = normalizeEffectId(tostring(effectId))
	if not ALL_EFFECTS[canonId] or not model.Parent or durationSec < 1.0 then
		return
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	if canonId == "poison" then
		local mobKind = model:GetAttribute("MobKind")
		if type(mobKind) == "string" and PotionData.isUndeadMob(mobKind) then
			return
		end
	end

	local now = workspace:GetServerTimeNow()
	local newExpiry = now + durationSec
	local newAmp = math.max(0, math.floor(tonumber(amplifier) or 0))
	local newAmbient = isAmbient == true
	local entry = ensureEntry(model)
	local prev = entry.expiries[canonId]
	local prevAmp = entry.amplifiers[canonId] or 0
	if prev and prev > now then
		if newAmp < prevAmp then
			return
		end
		if newAmp == prevAmp and newExpiry < prev then
			return
		end
	end
	entry.expiries[canonId] = newExpiry
	entry.amplifiers[canonId] = newAmp
	entry.ambient[canonId] = newAmbient
	syncAttribute(model, Players:GetPlayerFromCharacter(model), canonId, newExpiry, newAmp, newAmbient)
end

function StatusEffects.has(model: Model?, effectId: PotionData.EffectId | string, now: number?): boolean
	if not model then
		return false
	end
	local canonId = normalizeEffectId(tostring(effectId))
	local curNow = now or workspace:GetServerTimeNow()
	local exp = tonumber(model:GetAttribute("Effect_" .. canonId))
	return exp ~= nil and exp > curNow
end

function StatusEffects.getAmplifier(model: Model?, effectId: PotionData.EffectId | string, now: number?): number
	if not model or not StatusEffects.has(model, effectId, now) then
		return -1
	end
	local canonId = normalizeEffectId(tostring(effectId))
	local entry = active[model]
	local attrAmp = tonumber(model:GetAttribute("Effect_" .. canonId .. "_amp"))
	local entryAmp = if entry then entry.amplifiers[canonId] else nil
	return math.max(0, math.floor(attrAmp or entryAmp or 0))
end

function StatusEffects.getMeleeModifier(model: Model?): number
	if not model then
		return 0
	end
	local now = workspace:GetServerTimeNow()
	local mod = 0
	local strAmp = StatusEffects.getAmplifier(model, "strength", now)
	if strAmp >= 0 then
		mod += 3 * (strAmp + 1)
	end
	local weakAmp = StatusEffects.getAmplifier(model, "weakness", now)
	if weakAmp >= 0 then
		mod -= 4 * (weakAmp + 1)
	end
	return mod
end

function StatusEffects.clear(model: Model?, player: Player?)
	if model then
		active[model] = nil
	end
	for _, eff in ALL_EFFECT_LIST do
		local attr = "Effect_" .. eff
		if model then
			model:SetAttribute(attr, nil)
			model:SetAttribute(attr .. "_amp", nil)
			model:SetAttribute(attr .. "_ambient", nil)
		end
		if player then
			player:SetAttribute(attr, nil)
			player:SetAttribute(attr .. "_amp", nil)
			player:SetAttribute(attr .. "_ambient", nil)
		end
	end
end

function StatusEffects.applyPotionToModel(
	model: Model,
	potion: PotionData.PotionDef,
	intensityScale: number,
	durationScale: number,
	attacker: Player?,
	sourcePos: Vector3
)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local scale = math.clamp(intensityScale, 0, 1)
	if scale <= 0 then
		return
	end

	local mobKind = model:GetAttribute("MobKind")
	local mobKindStr = if type(mobKind) == "string" then mobKind else nil
	local targetPlayer = Players:GetPlayerFromCharacter(model)

	if potion.isWater then
		model:SetAttribute("ExtinguishFire", true)
		model:SetAttribute("OnFire", false)
		if targetPlayer then
			targetPlayer:SetAttribute("ExtinguishFire", true)
			targetPlayer:SetAttribute("OnFire", false)
		elseif PotionData.isWaterSensitiveMob(mobKindStr) then
			CombatKnockback.applyEntityHit(attacker, model, 1, sourcePos, 8, 12, 5, 10, false)
		end
		return
	end

	local undead = PotionData.isUndeadMob(mobKindStr)
	if potion.heal then
		if not undead then
			hum.Health = math.min(hum.MaxHealth, hum.Health + potion.heal * scale)
		else
			local dmg = math.max(1, math.floor(6 * scale + 0.5))
			CombatKnockback.applyEntityHit(attacker, model, dmg, sourcePos, 6, 8, 4, 8, false)
		end
	end
	if potion.harm then
		if not undead then
			local dmg = math.max(1, math.floor(potion.harm * scale + 0.5))
			CombatKnockback.applyEntityHit(attacker, model, dmg, sourcePos, 6, 8, 4, 8, false)
		else
			hum.Health = math.min(hum.MaxHealth, hum.Health + 4 * scale)
		end
	end

	if potion.effectId and potion.durationSec then
		local finalDuration = potion.durationSec * durationScale * scale
		if finalDuration >= 1.0 then
			StatusEffects.apply(model, potion.effectId, finalDuration)
		end
	end
end

local function stepAll()
	local now = workspace:GetServerTimeNow()
	for model, entry in pairs(active) do
		local hum = if model.Parent then model:FindFirstChildOfClass("Humanoid") else nil
		local player = Players:GetPlayerFromCharacter(model)
		if not hum or hum.Health <= 0 then
			StatusEffects.clear(model, player)
			continue
		end

		local anyActive = false
		for eff, exp in pairs(entry.expiries) do
			if exp <= now then
				entry.expiries[eff] = nil
				entry.amplifiers[eff] = nil
				entry.ambient[eff] = nil
				syncAttribute(model, player, eff, nil)
			else
				anyActive = true
			end
		end

		if not anyActive then
			active[model] = nil
			continue
		end

		if entry.expiries.regeneration then
			local amp = math.max(entry.amplifiers.regeneration or 0, tonumber(model:GetAttribute("Effect_regeneration_amp")) or 0)
			local interval = math.max(1, bit32.rshift(50, math.min(amp, 5)))
			entry.regenTicks += 1
			if entry.regenTicks >= interval then
				entry.regenTicks = 0
				if hum.Health < hum.MaxHealth then
					hum.Health = math.min(hum.MaxHealth, hum.Health + 1)
				end
			end
		else
			entry.regenTicks = 0
		end

		if entry.expiries.poison then
			entry.poisonTicks += 1
			if entry.poisonTicks >= 25 then
				entry.poisonTicks = 0
				if hum.Health > 1 then
					hum.Health = math.max(1, hum.Health - 1)
					model:SetAttribute("LastHurtCause", "generic")
					model:SetAttribute("LastHurtTime", now)
				end
			end
		else
			entry.poisonTicks = 0
		end
	end
end

if not tickConn then
	local acc = 0
	tickConn = RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		while acc >= McConstants.TICK_DURATION do
			acc -= McConstants.TICK_DURATION
			stepAll()
		end
	end)
end

Players.PlayerRemoving:Connect(function(player: Player)
	StatusEffects.clear(player.Character, player)
end)

return StatusEffects
