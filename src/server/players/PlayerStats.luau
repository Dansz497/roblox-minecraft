--!strict
-- Shared server-side health, armor absorption, XP leveling, and food helpers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local CombatEngine = require(ReplicatedStorage.Shared.combat.CombatEngine)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local Remotes = require(script.Parent.Parent.network.Remotes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)

local PlayerStats = {}

export type DamageOptions = {
	breachLevel: number?,
	attacker: Instance?,
	isProjectile: boolean?,
	ignoreShield: boolean?,
	canDisableShield: boolean?,
}

local ARMOR_ATTR_KEYS: { [number]: string } = {
	[37] = "Enchants_Helmet",
	[38] = "Enchants_Chestplate",
	[39] = "Enchants_Leggings",
	[40] = "Enchants_Boots",
}

local function getArmorEnchantsBySlot(player: Player): ({ [number]: CombatEngine.EnchantmentMap }, { CombatEngine.EnchantmentMap })
	local bySlot: { [number]: CombatEngine.EnchantmentMap } = {}
	local list: { CombatEngine.EnchantmentMap } = {}
	local state = ServerInventory.getState(player)
	local char = player.Character
	for slot = 37, 40 do
		local stack = if state then state.slots[slot] else nil
		local slotKey = ARMOR_ATTR_KEYS[slot]
		local pAttr = player:GetAttribute(slotKey) or player:GetAttribute("Enchants_Armor" .. tostring(slot))
		local cAttr = if char then (char:GetAttribute(slotKey) or char:GetAttribute("Enchants_Armor" .. tostring(slot))) else nil
		local merged = CombatEngine.mergeEnchantments({
			CombatEngine.extractEnchantments(stack, pAttr),
			CombatEngine.extractEnchantments(cAttr, nil),
		})
		bySlot[slot] = merged
		table.insert(list, merged)
	end
	local globalAttr = player:GetAttribute("Enchants_Armor") or (if char then char:GetAttribute("Enchants_Armor") else nil)
	if globalAttr ~= nil then
		table.insert(list, CombatEngine.extractEnchantments(globalAttr, nil))
	end
	return bySlot, list
end

local onSleepWake: ((player: Player) -> ())? = nil

function PlayerStats.setSleepWaker(fn: (player: Player) -> ())
	onSleepWake = fn
end

local function num(player: Player, name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

function PlayerStats.addExhaustion(player: Player, amount: number)
	if amount <= 0 or AdminConfig.isVerifiedCreative(player) then return end
	local ex = num(player, "Exhaustion")
	player:SetAttribute("Exhaustion", math.min(ex + amount, 40))
end

function PlayerStats.giveXp(player: Player, points: number)
	if points == 0 then return end
	local level = num(player, "XpLevel")
	local prog = num(player, "XpProgress")
	local score = num(player, "Score") + math.max(0, points)
	player:SetAttribute("Score", score)

	local needed = McConstants.xpNeededForLevel(level)
	prog += points / needed

	while prog < 0 do
		local rem = prog * McConstants.xpNeededForLevel(level)
		if level > 0 then
			level -= 1
			prog = 1 + rem / McConstants.xpNeededForLevel(level)
		else
			level = 0
			prog = 0
		end
	end

	while prog >= 1 do
		local rem = (prog - 1) * McConstants.xpNeededForLevel(level)
		level += 1
		prog = rem / McConstants.xpNeededForLevel(level)
	end

	player:SetAttribute("XpLevel", level)
	player:SetAttribute("XpProgress", prog)
end

function PlayerStats.spendXpLevels(player: Player, levels: number): boolean
	if levels <= 0 then return true end
	if AdminConfig.isVerifiedCreative(player) then return true end
	local cur = num(player, "XpLevel")
	if cur < levels then return false end
	player:SetAttribute("XpLevel", math.max(0, cur - levels))
	return true
end

function PlayerStats.eatFood(player: Player, nutrition: number, satMod: number, absorbBonus: number?)
	local food = num(player, "Food")
	local sat = num(player, "Saturation")
	local newFood = math.clamp(food + nutrition, 0, 20)
	local addedSat = McConstants.saturationByModifier(nutrition, satMod)
	local newSat = math.clamp(sat + addedSat, 0, newFood)
	player:SetAttribute("Food", newFood)
	player:SetAttribute("Saturation", newSat)
	if absorbBonus and absorbBonus > 0 then
		player:SetAttribute("Absorption", math.max(num(player, "Absorption"), absorbBonus))
	end
end

local function computeAndApplyKnockback(player: Player, attackerPos: Vector3?): (number?, Vector3?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (root and attackerPos) then
		return nil, nil
	end
	local toAttacker = attackerPos - root.Position
	local flat = Vector3.new(toAttacker.X, 0, toAttacker.Z)
	if flat.Magnitude <= 0.05 then
		return nil, nil
	end
	local dirOut = -flat.Unit
	local look = root.CFrame.LookVector
	local right = root.CFrame.RightVector
	local hurtYaw = math.atan2(flat.Unit:Dot(right), flat.Unit:Dot(look))
	local curVel = root.AssemblyLinearVelocity
	local kbVec = Vector3.new(
		curVel.X * 0.35 + dirOut.X * 14,
		math.clamp(math.max(curVel.Y * 0.35, 0) + 15, 0, 21),
		curVel.Z * 0.35 + dirOut.Z * 14
	)
	root.AssemblyLinearVelocity = kbVec
	return hurtYaw, kbVec
end

function PlayerStats.applyKnockbackOnly(player: Player, attackerPos: Vector3)
	if AdminConfig.isVerifiedCreative(player) then return end
	if os.clock() < num(player, "SpawnShieldUntil") then return end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return end
	local hurtYaw, kbVec = computeAndApplyKnockback(player, attackerPos)
	local now = workspace:GetServerTimeNow()
	player:SetAttribute("LastHurtTime", now)
	player:SetAttribute("LastHurtCause", "generic")
	if hurtYaw ~= nil then
		player:SetAttribute("HurtYaw", hurtYaw)
	end
	if character then
		character:SetAttribute("LastHurtTime", now)
		character:SetAttribute("LastHurtCause", "generic")
		if hurtYaw ~= nil then
			character:SetAttribute("HurtYaw", hurtYaw)
		end
	end
	Remotes.DamageEffect:FireClient(player, 0, hurtYaw, kbVec, "generic", false)
end

function PlayerStats.disableShield(player: Player, durationSec: number?)
	local dur = durationSec or CombatEngine.SHIELD_DISABLE_SECONDS
	local now = workspace:GetServerTimeNow()
	local untilTime = math.max(num(player, "ShieldDisabledUntil"), now + dur)
	player:SetAttribute("ShieldDisabledUntil", untilTime)
	if player:GetAttribute("UseAction") == "Block" then
		player:SetAttribute("UseAction", "")
	end
	local char = player.Character
	if char then
		char:SetAttribute("ShieldDisabledUntil", untilTime)
		if char:GetAttribute("UseAction") == "Block" then
			char:SetAttribute("UseAction", "")
		end
	end
	Remotes.DamageEffect:FireClient(player, 0, nil, nil, "shield_break", false)
end

local function applyThornsToAttacker(defender: Player, attackerInst: Instance, thornsDmg: number, damagedSlots: { number })
	for _, slot in ipairs(damagedSlots) do
		ServerInventory.damageTool(defender, slot, 2)
	end
	local defChar = defender.Character
	local defRoot = defChar and defChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	local defPos = if defRoot then defRoot.Position else nil

	if attackerInst:IsA("Player") then
		PlayerStats.applyDamage(attackerInst, thornsDmg, true, defPos, "thorns")
		return
	end
	local model = if attackerInst:IsA("Model") then attackerInst else attackerInst:FindFirstAncestorOfClass("Model")
	if not model then return end
	local Players = game:GetService("Players")
	local attPlayer = Players:GetPlayerFromCharacter(model)
	if attPlayer then
		PlayerStats.applyDamage(attPlayer, thornsDmg, true, defPos, "thorns")
		return
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum:TakeDamage(thornsDmg)
	end
end

function PlayerStats.applyDamage(
	player: Player,
	rawDamage: number,
	bypassArmor: boolean?,
	attackerPos: Vector3?,
	cause: string?,
	opts: DamageOptions?
)
	if rawDamage <= 0 or AdminConfig.isVerifiedCreative(player) then return end
	if not bypassArmor and os.clock() < num(player, "SpawnShieldUntil") then return end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return end

	local causeFlags = CombatEngine.classifyDamageCause(cause)
	local skipArmor = bypassArmor == true or causeFlags.bypassesArmor
	local skipEnchants = causeFlags.bypassesEnchants
	local now = workspace:GetServerTimeNow()
	local dmg = rawDamage

	if not bypassArmor and not causeFlags.bypassesShield and not (opts and opts.ignoreShield) then
		-- Shield directional block (LivingEntity.isDamageSourceBlocked lines 1138-1156)
		local isBlocking = player:GetAttribute("UseAction") == "Block"
			or (character ~= nil and character:GetAttribute("UseAction") == "Block")
		local disabledUntilAttr = player:GetAttribute("ShieldDisabledUntil")
			or (if character then character:GetAttribute("ShieldDisabledUntil") else nil)
		local disabledUntil = if type(disabledUntilAttr) == "number" then disabledUntilAttr else nil
		local shieldReady = CombatEngine.isShieldBlockingActive(isBlocking, disabledUntil, now)
		if shieldReady and ServerInventory.isHoldingShield(player) then
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local inFront = true
			if root and attackerPos then
				local toAttacker = attackerPos - root.Position
				local flat = Vector3.new(toAttacker.X, 0, toAttacker.Z)
				if flat.Magnitude > 0.05 then
					inFront = flat.Unit:Dot(root.CFrame.LookVector) > 0.0
				end
			end
			if inFront then
				ServerInventory.damageShield(player, rawDamage)
				local hurtYaw, kbVec = computeAndApplyKnockback(player, attackerPos)
				Remotes.DamageEffect:FireClient(player, 0, hurtYaw, kbVec, "shield_block", false)
				if opts and opts.canDisableShield then
					PlayerStats.disableShield(player, CombatEngine.SHIELD_DISABLE_SECONDS)
				end
				return
			end
		end
	end

	local armorBySlot: { [number]: CombatEngine.EnchantmentMap }, armorList = getArmorEnchantsBySlot(player)

	if not skipArmor then
		local def, tough = ServerInventory.getArmorStats(player)
		local breach = if opts and opts.breachLevel then opts.breachLevel else 0
		if def > 0 then
			dmg = CombatEngine.computeDamageAfterArmor(rawDamage, def, tough, breach)
			ServerInventory.damageArmor(player, rawDamage)
		end
	end

	if not skipEnchants and dmg > 0 then
		if cause ~= "sonic_boom" and (player:GetAttribute("Effect_resistance") == true or (character and character:GetAttribute("Effect_resistance") == true)) then
			local rawAmp = player:GetAttribute("Effect_resistance_amp")
				or (if character then character:GetAttribute("Effect_resistance_amp") else nil)
			local resAmp = math.max(0, tonumber(rawAmp) or 0)
			local keepFactor = math.max(0, (25 - (resAmp + 1) * 5) / 25)
			dmg *= keepFactor
		end
		local epf = CombatEngine.computeEpfFromArmor(armorList, cause)
		if epf > 0 then
			dmg = CombatEngine.computeDamageAfterEpf(dmg, epf)
		end
	end

	if opts and opts.attacker and not skipEnchants and string.lower(cause or "") ~= "thorns" then
		local thornsDmg, damagedSlots = CombatEngine.rollThornsDamage(armorBySlot)
		if thornsDmg > 0 then
			applyThornsToAttacker(player, opts.attacker, thornsDmg, damagedSlots)
		end
	end

	-- Absorb buffer first (Golden Apple golden hearts)
	local absorb = num(player, "Absorption")
	if absorb > 0 then
		local used = math.min(absorb, dmg)
		absorb -= used
		dmg -= used
		player:SetAttribute("Absorption", absorb)
	end

	if dmg > 0 then
		if onSleepWake and player:GetAttribute("IsSleeping") then
			onSleepWake(player)
		end
		-- Totem of Undying death protection (LivingEntity.checkTotemDeathProtection lines 1230-1262)
		if humanoid.Health - dmg <= 0 and not bypassArmor and ServerInventory.consumeTotem(player) ~= nil then
			humanoid.Health = math.min(humanoid.MaxHealth, 2)
			player:SetAttribute("Absorption", math.max(num(player, "Absorption"), 8))
			player:SetAttribute("OnFire", false)
			local nowClk = os.clock()
			player:SetAttribute("RegenUntil", math.max(num(player, "RegenUntil"), nowClk + 45))
			player:SetAttribute("FireResUntil", math.max(num(player, "FireResUntil"), nowClk + 40))
			local hurtYaw, kbVec = computeAndApplyKnockback(player, attackerPos)
			Remotes.DamageEffect:FireClient(player, 0, hurtYaw, kbVec, "totem", false)
			return
		end
		humanoid:TakeDamage(dmg)
		PlayerStats.addExhaustion(player, 0.1)
	end

	local died = humanoid.Health <= 0
	local hurtCause = cause or "generic"
	local now = workspace:GetServerTimeNow()
	local hurtYaw, kbVec = computeAndApplyKnockback(player, attackerPos)
	player:SetAttribute("LastHurtTime", now)
	player:SetAttribute("LastHurtCause", hurtCause)
	player:SetAttribute("HurtYaw", hurtYaw)
	if character then
		character:SetAttribute("LastHurtTime", now)
		character:SetAttribute("LastHurtCause", hurtCause)
		character:SetAttribute("HurtYaw", hurtYaw)
	end
	if died then
		player:SetAttribute("LastDeathTime", now)
		if character then
			character:SetAttribute("LastDeathTime", now)
		end
	end
	Remotes.DamageEffect:FireClient(player, rawDamage, hurtYaw, kbVec, hurtCause, died)
end

ServerInventory.setXpCollector(PlayerStats.giveXp)

return PlayerStats
