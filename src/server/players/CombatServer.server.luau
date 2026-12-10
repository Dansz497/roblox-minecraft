--!strict
-- Authoritative melee combat: weapon damage, cooldown scaling, criticals, sweep, axe shield break, mace smash, enchants.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local CombatEngine = require(ReplicatedStorage.Shared.combat.CombatEngine)
local FlammabilityData = require(ReplicatedStorage.Shared.data.FlammabilityData)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local MovementConstants = require(ReplicatedStorage.Shared.config.MovementConstants)
local CombatKnockback = require(script.Parent.CombatKnockback)
local PlayerStats = require(script.Parent.Parent.players.PlayerStats)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)
local StatusEffects = require(script.Parent.Parent.systems.StatusEffects)
local WorldApi = require(script.Parent.Parent.world.WorldApi)

local BSIZE = McConstants.BLOCK_SIZE

local eventsFolder = ReplicatedStorage:FindFirstChild("Events") :: Folder?
if not eventsFolder then
	eventsFolder = Instance.new("Folder")
	eventsFolder.Name = "Events"
	eventsFolder.Parent = ReplicatedStorage
end

local attackRemote = eventsFolder:FindFirstChild("PlayerAttack") :: RemoteEvent?
if not attackRemote then
	attackRemote = Instance.new("RemoteEvent")
	attackRemote.Name = "PlayerAttack"
	attackRemote.Parent = eventsFolder
end

local lastAttack: { [Player]: number } = {}
local airPeakY: { [Player]: number } = {}

RunService.Heartbeat:Connect(function()
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			if player:GetAttribute("ClearFallPeak") == true then
				airPeakY[player] = nil
			elseif hum.FloorMaterial == Enum.Material.Air and not WorldApi.isWaterAtWorldPos(root.Position) then
				local prev = airPeakY[player]
				if not prev or root.Position.Y > prev then
					airPeakY[player] = root.Position.Y
				end
			else
				airPeakY[player] = nil
			end
		else
			airPeakY[player] = nil
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastAttack[player] = nil
	airPeakY[player] = nil
end)

local function collectNearbyLivingModels(center: Vector3, radiusStuds: number, excludeA: Model, excludeB: Model?): { Model }
	local found: { Model } = {}
	local mobsFolder = workspace:FindFirstChild("Mobs")
	if mobsFolder then
		for _, child in ipairs(mobsFolder:GetChildren()) do
			if child:IsA("Model") and child ~= excludeA and child ~= excludeB then
				local root = child.PrimaryPart or child:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = child:FindFirstChildOfClass("Humanoid")
				if root and hum and hum.Health > 0 and (root.Position - center).Magnitude <= radiusStuds then
					table.insert(found, child)
				end
			end
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		if char and char ~= excludeA and char ~= excludeB then
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char:FindFirstChildOfClass("Humanoid")
			if root and hum and hum.Health > 0 and (root.Position - center).Magnitude <= radiusStuds then
				table.insert(found, char)
			end
		end
	end
	return found
end

local function applySecondaryEffects(attacker: Player, attackerChar: Model, targetModel: Model, result: CombatEngine.MeleeAttackResult)
	local mobKind = targetModel:GetAttribute("MobKind")
	local kindStr = if type(mobKind) == "string" then mobKind else nil
	if result.fireAspectSeconds > 0 and not (kindStr and FlammabilityData.isFireImmuneMob(kindStr)) then
		local nowClk = os.clock()
		targetModel:SetAttribute("OnFire", true)
		local curUntil = tonumber(targetModel:GetAttribute("FireUntil")) or 0
		targetModel:SetAttribute("FireUntil", math.max(curUntil, nowClk + result.fireAspectSeconds))
	end
	if result.baneSlownessDurationSec > 0 then
		StatusEffects.apply(targetModel, "slowness", result.baneSlownessDurationSec)
		targetModel:SetAttribute("Effect_slowness_amp", result.baneSlownessAmplifier)
	end
	if result.lootingLevel > 0 then
		targetModel:SetAttribute("LootingLevel", result.lootingLevel)
	end
	targetModel:SetAttribute("LastAttackerUserId", attacker.UserId)
	targetModel:SetAttribute("LastHurtTime", workspace:GetServerTimeNow())
	local ar = attackerChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if ar then
		targetModel:SetAttribute("LastAttackerPos", ar.Position)
	end
end

local function applyDamageAndKnockback(
	attacker: Player,
	attackerChar: Model,
	attackerPos: Vector3,
	targetModel: Model,
	dmg: number,
	horiz: number,
	vertGround: number,
	vertAir: number,
	maxHoriz: number,
	breachLevel: number,
	disablesShield: boolean
)
	local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
	if targetPlayer then
		local wasBlocking = targetPlayer:GetAttribute("UseAction") == "Block"
		PlayerStats.applyDamage(targetPlayer, dmg, false, attackerPos, "player_attack", {
			breachLevel = breachLevel,
			attacker = attackerChar,
			canDisableShield = disablesShield,
		})
		if disablesShield and wasBlocking then
			PlayerStats.disableShield(targetPlayer, CombatEngine.SHIELD_DISABLE_SECONDS)
		end
		return
	end

	local mobArmor = tonumber(targetModel:GetAttribute("Armor")) or 0
	local mobTough = tonumber(targetModel:GetAttribute("ArmorToughness")) or 0
	local finalDmg = if mobArmor > 0
		then CombatEngine.computeDamageAfterArmor(dmg, mobArmor, mobTough, breachLevel)
		else dmg

	if disablesShield and targetModel:GetAttribute("IsBlocking") == true then
		targetModel:SetAttribute("IsBlocking", false)
		targetModel:SetAttribute("ShieldDisabledUntil", workspace:GetServerTimeNow() + CombatEngine.SHIELD_DISABLE_SECONDS)
	end

	CombatKnockback.applyEntityHit(attacker, targetModel, finalDmg, attackerPos, horiz, vertGround, vertAir, maxHoriz)
end

attackRemote.OnServerEvent:Connect(function(player: Player, targetInstance: any, hitPosition: any)
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and rootPart and hum and hum.Health > 0) then return end
	if typeof(targetInstance) ~= "Instance" or typeof(hitPosition) ~= "Vector3" then return end

	if (rootPart.Position - hitPosition).Magnitude > MovementConstants.ATTACK_RANGE + 4 then
		return
	end

	-- Deflect Ghast fireballs on melee hit (Player.java 1142-1145)
	if targetInstance:GetAttribute("DeflectableProjectile") == true then
		targetInstance:SetAttribute("DeflectDir", rootPart.CFrame.LookVector)
		targetInstance:SetAttribute("DeflectOwnerUserId", player.UserId)
		return
	end
	local maybeProj = targetInstance:FindFirstAncestorWhichIsA("BasePart")
	if maybeProj and maybeProj:GetAttribute("DeflectableProjectile") == true then
		maybeProj:SetAttribute("DeflectDir", rootPart.CFrame.LookVector)
		maybeProj:SetAttribute("DeflectOwnerUserId", player.UserId)
		return
	end

	local targetModel = targetInstance:FindFirstAncestorOfClass("Model")
	if not targetModel or targetModel == character then return end
	if targetModel:GetAttribute("DeflectableProjectile") == true then
		targetModel:SetAttribute("DeflectDir", rootPart.CFrame.LookVector)
		targetModel:SetAttribute("DeflectOwnerUserId", player.UserId)
		return
	end

	local targetHumanoid = targetModel:FindFirstChildOfClass("Humanoid")
	if not targetHumanoid or targetHumanoid.Health <= 0 then return end
	local targetRoot = targetModel.PrimaryPart or targetModel:FindFirstChild("HumanoidRootPart") :: BasePart?

	local held = ServerInventory.getSelectedItem(player)
	local itemDef = held and InventoryTypes.Items[held.itemId]
	local baseDamage = (itemDef and itemDef.attackDamage) or 1
	local cooldown = (itemDef and itemDef.attackCooldown) or MovementConstants.ATTACK_COOLDOWN
	local toolType = itemDef and itemDef.toolType

	local now = os.clock()
	local elapsed = now - (lastAttack[player] or 0)
	lastAttack[player] = now
	local scale = math.clamp(elapsed / cooldown, 0, 1)

	local enchants = CombatEngine.mergeEnchantments({
		CombatEngine.extractEnchantments(held, player:GetAttribute("Enchants_MainHand")),
		CombatEngine.extractEnchantments(character:GetAttribute("Enchants_MainHand"), nil),
	})

	local peakY = airPeakY[player]
	local trackedFallBlocks = if peakY then math.max(0, (peakY - rootPart.Position.Y) / BSIZE) else 0
	local attrFallBlocks = tonumber(player:GetAttribute("FallDistanceBlocks")) or 0
	local fallBlocks = math.max(trackedFallBlocks, attrFallBlocks)

	local mobKindAttr = targetModel:GetAttribute("MobKind")
	local targetKind = if type(mobKindAttr) == "string" then mobKindAttr else nil
	local targetWet = if targetRoot then WorldApi.isWaterAtWorldPos(targetRoot.Position) else false

	local onGround = hum.FloorMaterial ~= Enum.Material.Air
	local sprinting = player:GetAttribute("Sprinting") == true

	local result = CombatEngine.computeMeleeAttack({
		baseDamage = baseDamage,
		meleeEffectModifier = StatusEffects.getMeleeModifier(character),
		chargeScale = scale,
		toolType = toolType,
		weaponEnchants = enchants,
		targetKind = targetKind,
		targetIsWet = targetWet,
		attackerOnGround = onGround,
		attackerSprinting = sprinting,
		attackerFallBlocks = fallBlocks,
		attackerVelocityY = rootPart.AssemblyLinearVelocity.Y,
	})

	if result.primaryDamage <= 0 and not result.disablesShield then
		return
	end

	local kbExtra = result.knockbackLevel * 12
	local horiz = (if sprinting then 24 else 16) + kbExtra
	local maxHoriz = (if sprinting then 26 else 18) + kbExtra

	applyDamageAndKnockback(
		player,
		character,
		rootPart.Position,
		targetModel,
		result.primaryDamage,
		horiz,
		22,
		8,
		maxHoriz,
		result.breachLevel,
		result.disablesShield
	)
	applySecondaryEffects(player, character, targetModel, result)

	-- 1a) Sword Sweep Attack: charge > 0.9, on ground, not sprinting, radius 3.0 studs
	local hitCenter = if targetRoot then targetRoot.Position else hitPosition
	if result.isSweep then
		player:SetAttribute("LastSweepTime", workspace:GetServerTimeNow())
		local nearby = collectNearbyLivingModels(hitCenter, result.sweepRadiusStuds, character, targetModel)
		for _, otherModel in ipairs(nearby) do
			local okKind = otherModel:GetAttribute("MobKind")
			local oKind = if type(okKind) == "string" then okKind else nil
			local enchExtra = CombatEngine.computeWeaponBonusDamage(enchants, oKind, false)
			local sDmg = result.sweepDamage + enchExtra * scale
			applyDamageAndKnockback(
				player,
				character,
				rootPart.Position,
				otherModel,
				sDmg,
				12,
				16,
				6,
				14,
				result.breachLevel,
				false
			)
			applySecondaryEffects(player, character, otherModel, result)
		end
	end

	-- 1c) Mace Smash + Wind Burst + fall reset
	if result.isMaceSmash then
		airPeakY[player] = nil
		player:SetAttribute("ClearFallPeak", true)
		player:SetAttribute("FallDistanceBlocks", 0)
		local curVel = rootPart.AssemblyLinearVelocity
		local newVy = if result.windBurstLaunchSpeedStuds > 0
			then result.windBurstLaunchSpeedStuds
			else math.max(0.5, curVel.Y)
		rootPart.AssemblyLinearVelocity = Vector3.new(curVel.X, newVy, curVel.Z)

		local radiusStuds = result.windBurstRadiusBlocks * BSIZE
		local blastTargets = collectNearbyLivingModels(hitCenter, radiusStuds, character, targetModel)
		for _, otherModel in ipairs(blastTargets) do
			local oRoot = otherModel.PrimaryPart or otherModel:FindFirstChild("HumanoidRootPart") :: BasePart?
			if oRoot then
				local distBlocks = (oRoot.Position - hitCenter).Magnitude / BSIZE
				local kbRes = tonumber(otherModel:GetAttribute("KnockbackResistance")) or 0
				local power = CombatEngine.computeMaceRadialKnockbackPower(fallBlocks, distBlocks, kbRes)
				if result.windBurstLevel > 0 then
					power += 0.6 * result.windBurstLevel
				end
				if power > 0 then
					local outHoriz = math.clamp(power * 16, 6, 48)
					CombatKnockback.applyEntityHit(player, otherModel, 0, hitCenter, outHoriz, 22, 14, outHoriz + 4, true)
				end
			end
		end
	end

	PlayerStats.addExhaustion(player, 0.1)
	if held and itemDef and itemDef.maxDurability and not AdminConfig.isVerifiedCreative(player) then
		local state = ServerInventory.getState(player)
		if state then
			ServerInventory.damageTool(player, state.selected, 1)
		end
	end
end)
