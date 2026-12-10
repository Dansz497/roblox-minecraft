--!strict
-- Authoritative projectile simulation for Bow/Arrow, Snowball, Ender Pearl, Eye of Ender,
-- Egg, Experience Bottle, Splash/Lingering Potion (+ AreaEffectCloud), Wind Charge, Trident, and Firework Rocket.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local CombatEngine = require(ReplicatedStorage.Shared.combat.CombatEngine)
local FlammabilityData = require(ReplicatedStorage.Shared.data.FlammabilityData)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local ItemComponentCatalog = require(ReplicatedStorage.Shared.data.ItemComponentCatalog)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local PotionData = require(ReplicatedStorage.Shared.data.PotionData)
local ThrowableConfig = require(ReplicatedStorage.Shared.data.ThrowableConfig)
local CombatKnockback = require(script.Parent.Parent.players.CombatKnockback)
local MobManager = require(script.Parent.Parent.mobs.MobManager)
local PlayerStats = require(script.Parent.Parent.players.PlayerStats)
local Remotes = require(script.Parent.Parent.network.Remotes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)
local StatusEffects = require(script.Parent.Parent.systems.StatusEffects)
local WorldAccessService = require(script.Parent.Parent.world.WorldAccessService)
local WorldApi = require(script.Parent.Parent.world.WorldApi)

local BSIZE = McConstants.BLOCK_SIZE
local BOW_ID = if InventoryTypes.ByName.bow then InventoryTypes.ByName.bow.id else 3033
local CROSSBOW_ID = if InventoryTypes.ByName.crossbow then InventoryTypes.ByName.crossbow.id else 3303
local ARROW_ID = if InventoryTypes.ByName.arrow then InventoryTypes.ByName.arrow.id else 3034
local SPECTRAL_ARROW_ID = if InventoryTypes.ByName.spectral_arrow then InventoryTypes.ByName.spectral_arrow.id else 3270
local TIPPED_ARROW_ID = if InventoryTypes.ByName.tipped_arrow then InventoryTypes.ByName.tipped_arrow.id else 3271
local TRIDENT_ID = if InventoryTypes.ByName.trident then InventoryTypes.ByName.trident.id else 3299
local ENDER_EYE_ID = if InventoryTypes.ByName.ender_eye then InventoryTypes.ByName.ender_eye.id else 3146
local FIREWORK_ID = if InventoryTypes.ByName.firework_rocket then InventoryTypes.ByName.firework_rocket.id else 3242
local FIRE_CHARGE_ID = if InventoryTypes.ByName.fire_charge then InventoryTypes.ByName.fire_charge.id else 3229
local FLINT_AND_STEEL_ID = if InventoryTypes.ByName.flint_and_steel then InventoryTypes.ByName.flint_and_steel.id else 3031

local STUDS_PER_MC_VEL = ThrowableConfig.STUDS_PER_MC_VEL
local ARROW_MAX_SPEED = 3.0 * STUDS_PER_MC_VEL
local ARROW_GRAVITY = 0.05 * ThrowableConfig.STUDS_PER_MC_ACCEL
local ARROW_AIR_DRAG = 0.99
local ARROW_WATER_DRAG = 0.6
local ARROW_BASE_DAMAGE = 2.0
local STICKY_GROUND_DESPAWN = 60
local PICKUP_RADIUS = 4.5
local MAX_AIR_TIME = 25

local projectilesFolder = workspace:FindFirstChild("Projectiles") :: Folder?
if not projectilesFolder then
	projectilesFolder = Instance.new("Folder")
	projectilesFolder.Name = "Projectiles"
	projectilesFolder.Parent = workspace
end

type ActiveProjectile = {
	kind: string,
	owner: Player?,
	ownerChar: Model?,
	isCreative: boolean,
	pos: Vector3,
	vel: Vector3,
	spawnedAt: number,
	isCrit: boolean,
	inGround: boolean,
	inGroundAt: number,
	pickupAllowed: boolean,
	pickupItemId: number?,
	pickupDurability: number?,
	pickupPotionId: string?,
	stuckPart: BasePart?,
	visual: Instance,
	lastDir: Vector3,
	-- Specific metadata
	potionId: string?,
	arrowType: string?,
	powerLevel: number?,
	punchLevel: number?,
	flame: boolean?,
	pierceLevel: number?,
	piercedModels: { [Model]: boolean }?,
	pierceHitCount: number?,
	loyaltyLevel: number?,
	channeling: boolean?,
	impalingLevel: number?,
	returningToOwner: boolean?,
	dealtEntityDamage: boolean?,
	targetPos: Vector3?,
	fireworkLifetime: number?,
	fireworkColors: { Color3 }?,
	isCrossbowFirework: boolean?,
}

type ActiveCloud = {
	owner: Player?,
	potion: PotionData.PotionDef,
	pos: Vector3,
	radiusBlocks: number,
	radiusOnUse: number,
	radiusPerTick: number,
	waitSec: number,
	durationSec: number,
	reapplySec: number,
	spawnedAt: number,
	victimsNextAt: { [Model]: number },
	part: Part,
}

type ChargeDrawState = {
	at: number,
	slot: number,
	chargeTimeSec: number?,
}

type CrossbowLoadedAmmo = {
	itemId: number,
	kind: string, -- "arrow" | "tipped_arrow" | "spectral_arrow" | "firework_rocket"
	potionId: string?,
}

local active: { ActiveProjectile } = {}
local clouds: { ActiveCloud } = {}
local bowDrawStarts: { [Player]: ChargeDrawState } = {}
local tridentDrawStarts: { [Player]: ChargeDrawState } = {}
local crossbowDrawStarts: { [Player]: ChargeDrawState } = {}
local crossbowLoadedMap: { [Player]: { [number]: CrossbowLoadedAmmo } } = {}
local lastCooldowns: { [Player]: { [string]: number } } = {}

local function getWeaponEnchants(player: Player, stack: any): CombatEngine.EnchantmentMap
	local char = player.Character
	return CombatEngine.mergeEnchantments({
		CombatEngine.extractEnchantments(stack, player:GetAttribute("Enchants_MainHand")),
		CombatEngine.extractEnchantments(if char then char:GetAttribute("Enchants_MainHand") else nil, nil),
	})
end

local function isRainingGlobal(): boolean
	local wApi: any = WorldApi
	if type(wApi.isRaining) == "function" and wApi.isRaining() then
		return true
	end
	if workspace:GetAttribute("IsRaining") == true then
		return true
	end
	local w = workspace:GetAttribute("Weather")
	return w == "rain" or w == "thunder"
end

local function isThunderingGlobal(): boolean
	local wApi: any = WorldApi
	if type(wApi.isThundering) == "function" and wApi.isThundering() then
		return true
	end
	if workspace:GetAttribute("IsThundering") == true then
		return true
	end
	return workspace:GetAttribute("Weather") == "thunder"
end

local function canSeeSky(pos: Vector3): boolean
	local bx = math.floor(pos.X / BSIZE + 0.5)
	local by = math.floor(pos.Y / BSIZE + 0.5)
	local bz = math.floor(pos.Z / BSIZE + 0.5)
	local topSolidY = WorldApi.getHighestSolidY(bx, bz)
	return by >= topSolidY
end

local function findAmmoSlot(player: Player, allowFirework: boolean): (number?, InventoryTypes.ItemStack?)
	local state = ServerInventory.getState(player)
	if not state then return nil, nil end
	local function matches(id: number): boolean
		return id == ARROW_ID or id == TIPPED_ARROW_ID or id == SPECTRAL_ARROW_ID or (allowFirework and id == FIREWORK_ID)
	end
	local offhand = ServerInventory.getOffhandItem(player)
	if offhand and matches(offhand.itemId) then
		return McConstants.OFFHAND_SLOT, offhand
	end
	for slot = 1, 36 do
		local st = state.slots[slot]
		if st and st.count > 0 and matches(st.itemId) then
			return slot, st
		end
	end
	return nil, nil
end

local function consumeAmmoSlot(player: Player, slot: number): boolean
	if slot == McConstants.OFFHAND_SLOT then
		return ServerInventory.consumeOffhand(player, 1) ~= nil
	end
	return ServerInventory.consumeSlot(player, slot, 1) ~= nil
end

local function isFiniteNum(v: any): boolean
	return type(v) == "number" and math.isfinite(v)
end

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function orientModel(model: Model, pos: Vector3, dir: Vector3)
	local look = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, -1)
	model:PivotTo(CFrame.lookAt(pos, pos + look))
end

local function makeModelBox(name: string, size: Vector3, relCf: CFrame, boxKey: string, parent: Instance): Part
	local p = makePart(name, size, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CFrame = relCf
	p:SetAttribute("BoxKey", boxKey)
	p.Parent = parent
	return p
end

local function buildArrowVisual(pos: Vector3, dir: Vector3, isCrit: boolean): Model
	local model = Instance.new("Model")
	model.Name = "ArrowProjectile"
	model:SetAttribute("ProjectileKind", "Arrow")
	if isCrit then
		model:SetAttribute("IsCrit", true)
	end
	local root = makePart("Root", Vector3.one * 0.1, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	root.Transparency = 1
	root.CFrame = CFrame.identity
	root.Parent = model
	-- ArrowRenderer.java: two perpendicular crossed cutout fins (5px x 16px) + 5x5 tail fletch
	makeModelBox("BladeA", Vector3.new(0.04, 0.72, 2.30), CFrame.Angles(0, 0, math.rad(45)), "blade", model)
	makeModelBox("BladeB", Vector3.new(0.04, 0.72, 2.30), CFrame.Angles(0, 0, math.rad(135)), "blade", model)
	makeModelBox("TailCap", Vector3.new(0.72, 0.72, 0.04), CFrame.new(0, 0, 0.94) * CFrame.Angles(0, 0, math.rad(45)), "tail", model)
	model.PrimaryPart = root
	model.WorldPivot = CFrame.identity
	orientModel(model, pos, dir)
	model.Parent = projectilesFolder
	return model
end

local function buildTridentVisual(pos: Vector3, dir: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "TridentProjectile"
	model:SetAttribute("ProjectileKind", "Trident")
	local root = makePart("Root", Vector3.one * 0.1, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	root.Transparency = 1
	root.CFrame = CFrame.identity
	root.Parent = model
	-- TridentModel.java pixel-accurate dimensions oriented with prongs toward -Z
	local px = 0.115
	local specs = {
		{ "Handle", Vector3.new(1, 1, 25) * px, CFrame.new(0, 0, 8.5 * px), "pole" },
		{ "Base", Vector3.new(3, 1, 2) * px, CFrame.new(0, 0, -5.0 * px), "base" },
		{ "ProngMid", Vector3.new(1, 1, 4) * px, CFrame.new(0, 0, -8.0 * px), "middle_spike" },
		{ "ProngLeft", Vector3.new(1, 1, 4) * px, CFrame.new(-2 * px, 0, -7.0 * px), "left_spike" },
		{ "ProngRight", Vector3.new(1, 1, 4) * px, CFrame.new(2 * px, 0, -7.0 * px), "right_spike" },
	}
	for _, s in specs do
		local part = makeModelBox(s[1], s[2], s[3], s[4], model)
		part.Color = Color3.fromRGB(78, 214, 198)
		part.Transparency = 0
	end
	model.PrimaryPart = root
	model.WorldPivot = CFrame.identity
	orientModel(model, pos, dir)
	model.Parent = projectilesFolder
	return model
end

local function buildOrbVisual(kind: string, pos: Vector3, size: number, color: Color3, itemId: number?, potionColor: Color3?): Part
	local p = makePart(kind .. "Projectile", Vector3.one * size, color, if kind == "Snowball" or kind == "Egg" then Enum.Material.Snow else Enum.Material.Neon)
	if kind == "WindCharge" then
		p.Shape = Enum.PartType.Ball
		p.Transparency = 0.25
	elseif kind == "EnderPearl" or kind == "EyeOfEnder" then
		p.Shape = Enum.PartType.Ball
	elseif kind == "FireworkRocket" then
		p.Size = Vector3.new(0.32, 0.95, 0.32)
		p.Material = Enum.Material.SmoothPlastic
	end
	p:SetAttribute("ProjectileKind", kind)
	if itemId then
		p:SetAttribute("ProjectileItemId", itemId)
	end
	if potionColor then
		p:SetAttribute("PotionColor", potionColor)
	end
	p.Position = pos
	p.Parent = projectilesFolder
	return p
end

local function updateProjectileVisual(proj: ActiveProjectile, dir: Vector3)
	if proj.visual:IsA("Model") then
		orientModel(proj.visual, proj.pos, dir)
	else
		(proj.visual :: Part).Position = proj.pos
	end
end

local function destroyProjectile(proj: ActiveProjectile, idx: number)
	if proj.visual and proj.visual.Parent then
		proj.visual:Destroy()
	end
	table.remove(active, idx)
end

local function validatePlayerAim(player: Player, ox: any, oy: any, oz: any, dx: any, dy: any, dz: any): (Vector3?, Vector3?)
	if player:GetAttribute("GameMode") ~= "Playing" then
		return nil, nil
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not root or not hum or hum.Health <= 0 then
		return nil, nil
	end
	local head = char:FindFirstChild("Head") :: BasePart?
	local eyePos = if head then head.Position else root.Position + Vector3.new(0, 1.5, 0)

	local origin = eyePos
	if isFiniteNum(ox) and isFiniteNum(oy) and isFiniteNum(oz) then
		local candidate = Vector3.new(ox, oy, oz)
		if (candidate - eyePos).Magnitude <= 6 then
			origin = candidate
		end
	end

	local dir = root.CFrame.LookVector
	if isFiniteNum(dx) and isFiniteNum(dy) and isFiniteNum(dz) then
		local v = Vector3.new(dx, dy, dz)
		if v.Magnitude > 0.01 then
			dir = v.Unit
		end
	end
	return origin, dir
end

local function applyPitchOffset(dir: Vector3, pitchOffsetDeg: number): Vector3
	if math.abs(pitchOffsetDeg) < 0.01 then
		return dir
	end
	-- Negative pitchOffsetDeg tilts aim upward (+Y) cleanly in MC shootFromRotation
	local upTilt = math.rad(-pitchOffsetDeg)
	local horiz = Vector3.new(dir.X, 0, dir.Z)
	if horiz.Magnitude < 0.01 then
		return dir
	end
	local right = horiz.Unit:Cross(Vector3.yAxis)
	if right.Magnitude < 0.01 then
		return dir
	end
	return (CFrame.fromAxisAngle(right.Unit, upTilt) * dir).Unit
end

local function resolveHitEntityModel(inst: Instance): Model?
	local mobsFolder = workspace:FindFirstChild("Mobs")
	local model = inst:FindFirstAncestorOfClass("Model")
	if not model then
		return nil
	end
	if Players:GetPlayerFromCharacter(model) or (mobsFolder and model:IsDescendantOf(mobsFolder)) then
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			return model
		end
	end
	return nil
end

local function collectEntitiesNear(centerPos: Vector3, horizStuds: number, vertStuds: number, maxDistStuds: number?): { { model: Model, distStuds: number } }
	local out: { { model: Model, distStuds: number } } = {}
	local function checkModel(m: Model?)
		if not m then return end
		local hum = m:FindFirstChildOfClass("Humanoid")
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not (hum and root) or hum.Health <= 0 then return end
		local delta = root.Position - centerPos
		if math.abs(delta.X) > horizStuds or math.abs(delta.Z) > horizStuds or math.abs(delta.Y) > vertStuds then
			return
		end
		local dist = delta.Magnitude
		if maxDistStuds and dist > maxDistStuds then
			return
		end
		table.insert(out, { model = m, distStuds = dist })
	end

	for _, p in Players:GetPlayers() do
		if p:GetAttribute("GameMode") == "Playing" then
			checkModel(p.Character)
		end
	end
	local mobsFolder = workspace:FindFirstChild("Mobs")
	if mobsFolder then
		for _, child in mobsFolder:GetChildren() do
			if child:IsA("Model") then
				checkModel(child)
			end
		end
	end
	return out
end

local function raycastProjectileSegment(proj: ActiveProjectile, targetPos: Vector3, now: number): RaycastResult?
	local worldFolder = workspace:FindFirstChild("World")
	local dropsFolder = workspace:FindFirstChild("Drops")
	local exclude: { Instance } = {}
	if projectilesFolder then table.insert(exclude, projectilesFolder) end
	if dropsFolder then table.insert(exclude, dropsFolder) end
	if proj.ownerChar and now - proj.spawnedAt < 0.25 then
		table.insert(exclude, proj.ownerChar)
	end

	local curPos = proj.pos
	for _ = 1, 6 do
		local delta = targetPos - curPos
		if delta.Magnitude < 0.001 then
			return nil
		end
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = exclude
		params.FilterType = Enum.RaycastFilterType.Exclude
		local hit = workspace:Raycast(curPos, delta, params)
		if not hit then
			return nil
		end
		local acc = hit.Instance:FindFirstAncestorOfClass("Accessory")
		if acc then
			table.insert(exclude, acc)
			curPos = hit.Position + delta.Unit * 0.02
			continue
		end
		local hitModel = resolveHitEntityModel(hit.Instance)
		if hitModel then
			if proj.piercedModels and proj.piercedModels[hitModel] then
				table.insert(exclude, hitModel)
				curPos = hit.Position + delta.Unit * 0.02
				continue
			end
			return hit
		end
		if worldFolder and hit.Instance:IsDescendantOf(worldFolder) and not hit.Instance.CanCollide then
			table.insert(exclude, hit.Instance)
			curPos = hit.Position + delta.Unit * 0.02
			continue
		end
		return hit
	end
	return nil
end

local function spawnAreaEffectCloud(owner: Player?, potion: PotionData.PotionDef, pos: Vector3)
	local radiusBlocks = 3.0
	local part = makePart("AreaEffectCloud", Vector3.new(radiusBlocks * 2 * BSIZE, 0.25, radiusBlocks * 2 * BSIZE), potion.color, Enum.Material.Neon)
	part.Shape = Enum.PartType.Cylinder
	-- Rotate cylinder so flat circular disk lies horizontally along X-Z ground plane
	part.CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi * 0.5)
	part.Transparency = 0.62
	part.Parent = projectilesFolder

	table.insert(clouds, {
		owner = owner,
		potion = potion,
		pos = pos,
		radiusBlocks = radiusBlocks,
		radiusOnUse = -0.5,
		radiusPerTick = -radiusBlocks / 600,
		waitSec = 0.5,
		durationSec = 30.0,
		reapplySec = 1.0,
		spawnedAt = os.clock(),
		victimsNextAt = {},
		part = part,
	})
end

local function handleSplashImpact(proj: ActiveProjectile, hitPos: Vector3, directTarget: Model?)
	local potion = PotionData.resolve(if proj.kind == "LingeringPotion" then "lingering_potion" else "splash_potion", proj.potionId)
	local attacker = if proj.owner and proj.owner.Parent == Players then proj.owner else nil
	if potion.isWater then
		WorldApi.extinguishFireNear(hitPos, 4)
	end

	if proj.kind == "LingeringPotion" then
		spawnAreaEffectCloud(attacker, potion, hitPos)
	else
		local nearby = collectEntitiesNear(hitPos, 4 * BSIZE, 2 * BSIZE, 4 * BSIZE)
		for _, entry in nearby do
			local scale = if entry.model == directTarget then 1.0 else math.clamp(1.0 - (entry.distStuds / BSIZE) / 4.0, 0.25, 1.0)
			StatusEffects.applyPotionToModel(entry.model, potion, scale, 1.0, attacker, hitPos)
		end
	end
	Remotes.ProjectileAction:FireAllClients("Hit", "Potion", hitPos, potion.color)
end

local function handleWindChargeBurst(proj: ActiveProjectile, burstPos: Vector3, directTarget: Model?)
	if directTarget then
		local attacker = if proj.owner and proj.owner.Parent == Players then proj.owner else nil
		CombatKnockback.applyEntityHit(attacker, directTarget, 1.0, burstPos, 10, 14, 5, 12, false)
	end

	-- AbstractWindCharge burst radius (~2.4 blocks = 7.2 studs for clean Roblox player wind-jump)
	local burstRadiusStuds = 2.4 * BSIZE
	local nearby = collectEntitiesNear(burstPos, burstRadiusStuds, burstRadiusStuds, burstRadiusStuds)
	for _, entry in nearby do
		local m = entry.model
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then continue end
		local diff = root.Position - burstPos
		local horiz = Vector3.new(diff.X, 0, diff.Z)
		local hDir = if horiz.Magnitude > 0.05 then horiz.Unit else Vector3.zero
		local closeness = math.clamp(1.0 - entry.distStuds / burstRadiusStuds, 0.25, 1.0)
		local impulse = hDir * (16 * closeness) + Vector3.new(0, 72 * math.max(0.7, closeness), 0)

		local targetPlayer = Players:GetPlayerFromCharacter(m)
		if targetPlayer then
			targetPlayer:SetAttribute("CapFallPeakY", math.max(root.Position.Y, burstPos.Y))
			Remotes.ProjectileAction:FireClient(targetPlayer, "WindImpulse", impulse)
		else
			root.AssemblyLinearVelocity = impulse
		end
	end
	Remotes.ProjectileAction:FireAllClients("Hit", "WindCharge", burstPos)
end

local function handleEnderPearlImpact(proj: ActiveProjectile, hitPos: Vector3, normal: Vector3, directTarget: Model?)
	local owner = proj.owner
	local attacker = if owner and owner.Parent == Players then owner else nil
	if directTarget then
		CombatKnockback.applyEntityHit(attacker, directTarget, 0, hitPos - proj.lastDir, 12, 16, 6, 14, true)
	end
	-- EnderPearl vanishes on owner death (GameRules.RULE_ENDER_PEARLS_VANISH_ON_DEATH)
	if not attacker then return end
	local char = attacker.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (hum and root) or hum.Health <= 0 then
		return
	end

	local oldPos = root.Position
	local safeNormal = if normal.Magnitude > 0.1 then normal.Unit else Vector3.yAxis
	local destPos = hitPos + safeNormal * 1.4 + Vector3.new(0, 1.6, 0)
	Remotes.ProjectileAction:FireAllClients("Hit", "EnderPearl", oldPos)

	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(destPos) * root.CFrame.Rotation
	attacker:SetAttribute("ClearFallPeak", true)
	Remotes.ProjectileAction:FireAllClients("Hit", "EnderPearl", destPos)

	if math.random(1, 20) == 1 then
		MobManager.spawnMob("Endermite", oldPos)
	end
	if not proj.isCreative then
		PlayerStats.applyDamage(attacker, 5, false, nil, "fall_small")
	end
end

local function checkCooldown(player: Player, key: string, minSec: number): boolean
	local map = lastCooldowns[player]
	if not map then
		map = {}
		lastCooldowns[player] = map
	end
	local now = os.clock()
	if now - (map[key] or -10) < minSec then
		return false
	end
	map[key] = now
	return true
end

local function applySpectralGlow(targetModel: Model)
	local expiry = workspace:GetServerTimeNow() + CombatEngine.SPECTRAL_GLOW_SECONDS
	targetModel:SetAttribute("Effect_glowing", expiry)
	targetModel:SetAttribute("Glowing", true)
	local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
	if targetPlayer then
		targetPlayer:SetAttribute("Effect_glowing", expiry)
		targetPlayer:SetAttribute("Glowing", true)
	end
	local hl = targetModel:FindFirstChild("SpectralGlowHighlight") :: Highlight?
	if not hl then
		hl = Instance.new("Highlight")
		hl.Name = "SpectralGlowHighlight"
		hl.FillTransparency = 0.8
		hl.OutlineColor = Color3.fromRGB(255, 255, 190)
		hl.OutlineTransparency = 0.05
		hl.Parent = targetModel
	end
	task.delay(CombatEngine.SPECTRAL_GLOW_SECONDS, function()
		if not targetModel.Parent then return end
		local exp = tonumber(targetModel:GetAttribute("Effect_glowing")) or 0
		if workspace:GetServerTimeNow() >= exp - 0.05 then
			targetModel:SetAttribute("Glowing", false)
			if targetPlayer and targetPlayer.Parent then
				targetPlayer:SetAttribute("Glowing", false)
			end
			local curHl = targetModel:FindFirstChild("SpectralGlowHighlight")
			if curHl then
				curHl:Destroy()
			end
		end
	end)
end

local function applyTippedArrowEffects(targetModel: Model, potionId: string?, attacker: Player?, hitPos: Vector3)
	local specs = CombatEngine.resolveTippedArrowEffects(potionId, ItemComponentCatalog, PotionData)
	local mobKindAttr = targetModel:GetAttribute("MobKind")
	local mobKind = if type(mobKindAttr) == "string" then mobKindAttr else ""
	local undead = CombatEngine.isUndead(mobKind)
	local hum = targetModel:FindFirstChildOfClass("Humanoid")
	local targetPlayer = Players:GetPlayerFromCharacter(targetModel)

	for _, eff in ipairs(specs) do
		if eff.isInstant then
			local mag = 4 * (2 ^ (eff.amplifier or 0))
			local isHarm = (eff.effectId == "instant_damage" and not undead) or (eff.effectId == "instant_health" and undead)
			if isHarm then
				if targetPlayer then
					PlayerStats.applyDamage(targetPlayer, mag, true, hitPos, "magic", { attacker = if attacker then attacker.Character else nil })
				elseif hum and hum.Health > 0 then
					hum:TakeDamage(mag)
				end
			elseif hum and hum.Health > 0 then
				hum.Health = math.min(hum.MaxHealth, hum.Health + mag)
			end
		else
			if StatusEffects.ALL_EFFECTS[eff.effectId] then
				StatusEffects.apply(targetModel, eff.effectId, eff.durationSec)
			else
				local exp = workspace:GetServerTimeNow() + eff.durationSec
				targetModel:SetAttribute("Effect_" .. eff.effectId, exp)
				if targetPlayer then
					targetPlayer:SetAttribute("Effect_" .. eff.effectId, exp)
				end
			end
			if eff.amplifier and eff.amplifier > 0 then
				targetModel:SetAttribute("Effect_" .. eff.effectId .. "_amp", eff.amplifier)
				if targetPlayer then
					targetPlayer:SetAttribute("Effect_" .. eff.effectId .. "_amp", eff.amplifier)
				end
			end
		end
	end
end

local function strikeLightning(hitPos: Vector3, attacker: Player?)
	local bolt = makePart("LightningBolt", Vector3.new(1.2, 72, 1.2), Color3.fromRGB(220, 240, 255), Enum.Material.Neon)
	bolt.Transparency = 0.15
	bolt.CFrame = CFrame.new(hitPos + Vector3.new(0, 36, 0))
	bolt.Parent = projectilesFolder
	task.delay(0.28, function()
		if bolt.Parent then
			bolt:Destroy()
		end
	end)

	local nearby = collectEntitiesNear(hitPos, 3 * BSIZE, 3 * BSIZE, 3.5 * BSIZE)
	for _, entry in ipairs(nearby) do
		local m = entry.model
		if m:GetAttribute("MobKind") == "Creeper" then
			m:SetAttribute("Charged", true)
		end
		local tp = Players:GetPlayerFromCharacter(m)
		if tp then
			PlayerStats.applyDamage(tp, 5, false, hitPos, "lightning", { attacker = if attacker then attacker.Character else nil })
		else
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				hum:TakeDamage(5)
			end
		end
		m:SetAttribute("OnFire", true)
		m:SetAttribute("FireUntil", os.clock() + 8.0)
	end
	Remotes.ProjectileAction:FireAllClients("Hit", "Lightning", hitPos)
end

local function applyProjectileEntityDamage(
	attacker: Player?,
	targetModel: Model,
	dmg: number,
	attackerPos: Vector3,
	horiz: number,
	cause: string,
	ignoreShield: boolean
)
	local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
	if targetPlayer then
		PlayerStats.applyDamage(targetPlayer, dmg, false, attackerPos, cause, {
			attacker = if attacker then attacker.Character else nil,
			isProjectile = true,
			ignoreShield = ignoreShield,
		})
		return
	end
	-- Wither <= 50% HP Wither Armor arrow immunity (WitherBoss.java)
	if targetModel:GetAttribute("WitherArmor") == true and (cause == "arrow" or cause == "trident" or cause == "projectile") then
		return
	end
	CombatKnockback.applyEntityHit(attacker, targetModel, dmg, attackerPos, horiz, 18, 7, horiz + 2, false)
end

local function dealFireworkExplosionAOE(proj: ActiveProjectile, pos: Vector3)
	local radiusStuds = 5.0 * BSIZE
	local nearby = collectEntitiesNear(pos, radiusStuds, radiusStuds, radiusStuds)
	local attacker = if proj.owner and proj.owner.Parent == Players then proj.owner else nil
	for _, entry in ipairs(nearby) do
		local distBlocks = entry.distStuds / BSIZE
		local dmg = CombatEngine.computeFireworkExplosionDamage(1, distBlocks)
		if dmg > 0 then
			applyProjectileEntityDamage(attacker, entry.model, dmg, pos, 14, "firework", false)
		end
	end
end

local function spawnCrossbowShots(
	player: Player,
	origin: Vector3,
	dir: Vector3,
	enchants: CombatEngine.EnchantmentMap,
	ammo: CrossbowLoadedAmmo,
	isCreative: boolean
)
	local multishotLvl = CombatEngine.getEnchantLevel(enchants, "multishot")
	local pierceLvl = CombatEngine.getEnchantLevel(enchants, "piercing")
	local angles = CombatEngine.getMultishotSpreadAnglesDeg(multishotLvl)

	for _, yawDeg in ipairs(angles) do
		local sx, sy, sz = CombatEngine.rotateDirectionYawDeg(dir.X, dir.Y, dir.Z, yawDeg)
		local shotDir = Vector3.new(sx, sy, sz).Unit
		local isCenter = yawDeg == 0

		if ammo.kind == "firework_rocket" then
			local pair = { Color3.fromRGB(255, 82, 92), Color3.fromRGB(255, 224, 92) }
			local fwSpec = ThrowableConfig.Specs.firework_rocket
			table.insert(active, {
				kind = "FireworkRocket",
				owner = player,
				ownerChar = player.Character,
				isCreative = isCreative,
				pos = origin,
				vel = shotDir * (1.6 * STUDS_PER_MC_VEL),
				spawnedAt = os.clock(),
				isCrit = false,
				inGround = false,
				inGroundAt = 0,
				pickupAllowed = false,
				stuckPart = nil,
				visual = buildOrbVisual("FireworkRocket", origin, fwSpec.visualSize, pair[1], FIREWORK_ID),
				lastDir = shotDir,
				fireworkLifetime = 1.0 + math.random(0, 11) * 0.05,
				fireworkColors = pair,
				isCrossbowFirework = true,
			})
			Remotes.ProjectileAction:FireAllClients("Fired", player.UserId, "FireworkRocket", origin, 1)
		else
			local arrowSpeed = 3.15 * STUDS_PER_MC_VEL
			local vis = buildArrowVisual(origin, shotDir, true)
			if ammo.kind == "spectral_arrow" then
				vis:SetAttribute("ArrowType", "spectral_arrow")
			elseif ammo.kind == "tipped_arrow" then
				vis:SetAttribute("ArrowType", "tipped_arrow")
				if ammo.potionId then
					vis:SetAttribute("PotionId", ammo.potionId)
				end
			end
			table.insert(active, {
				kind = "Arrow",
				owner = player,
				ownerChar = player.Character,
				isCreative = isCreative,
				pos = origin,
				vel = shotDir * arrowSpeed,
				spawnedAt = os.clock(),
				isCrit = true,
				inGround = false,
				inGroundAt = 0,
				pickupAllowed = (not isCreative) and isCenter and multishotLvl == 0,
				pickupItemId = ammo.itemId,
				pickupPotionId = ammo.potionId,
				potionId = ammo.potionId,
				arrowType = ammo.kind,
				pierceLevel = pierceLvl,
				piercedModels = if pierceLvl > 0 then {} else nil,
				pierceHitCount = 0,
				stuckPart = nil,
				visual = vis,
				lastDir = shotDir,
			})
			Remotes.ProjectileAction:FireAllClients("Fired", player.UserId, "Arrow", origin, 1.0)
		end
	end
end

Remotes.ProjectileAction.OnServerEvent:Connect(function(player: Player, action: any, a1: any, a2: any, a3: any, a4: any, a5: any, a6: any, a7: any)
	if type(action) ~= "string" then
		return
	end

	if action == "BowStart" or action == "TridentStart" or action == "CrossbowStart" then
		if player:GetAttribute("GameMode") ~= "Playing" then return end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local state = ServerInventory.getState(player)
		if not hum or hum.Health <= 0 or not state then return end
		local held = state.slots[state.selected]
		if action == "BowStart" then
			if not held or held.itemId ~= BOW_ID then return end
			local ammoSlot = findAmmoSlot(player, false)
			if not AdminConfig.isVerifiedCreative(player) and not ammoSlot then return end
			bowDrawStarts[player] = { at = os.clock(), slot = state.selected }
		elseif action == "CrossbowStart" then
			if not held or held.itemId ~= CROSSBOW_ID then return end
			local loadedMap = crossbowLoadedMap[player]
			if loadedMap and loadedMap[state.selected] then return end
			local ammoSlot = findAmmoSlot(player, true)
			if not AdminConfig.isVerifiedCreative(player) and not ammoSlot then return end
			local ench = getWeaponEnchants(player, held)
			local quickCharge = CombatEngine.getEnchantLevel(ench, "quick_charge")
			local chargeTime = CombatEngine.getCrossbowChargeDuration(quickCharge)
			crossbowDrawStarts[player] = { at = os.clock(), slot = state.selected, chargeTimeSec = chargeTime }
			player:SetAttribute("CrossbowCharging", true)
			player:SetAttribute("CrossbowChargeTime", chargeTime)
		else
			if not held or held.itemId ~= TRIDENT_ID then return end
			if not AdminConfig.isVerifiedCreative(player) and (held.durability or 250) <= 1 then return end
			tridentDrawStarts[player] = { at = os.clock(), slot = state.selected }
		end
		return

	elseif action == "BowCancel" then
		bowDrawStarts[player] = nil
		return

	elseif action == "CrossbowCancel" then
		crossbowDrawStarts[player] = nil
		player:SetAttribute("CrossbowCharging", false)
		return

	elseif action == "TridentCancel" then
		tridentDrawStarts[player] = nil
		return

	elseif action == "CrossbowLoad" then
		local drawInfo = crossbowDrawStarts[player]
		crossbowDrawStarts[player] = nil
		player:SetAttribute("CrossbowCharging", false)
		if not drawInfo then return end
		local state = ServerInventory.getState(player)
		if not state or state.selected ~= drawInfo.slot then return end
		local held = state.slots[state.selected]
		if not held or held.itemId ~= CROSSBOW_ID then return end

		local ench = getWeaponEnchants(player, held)
		local needed = drawInfo.chargeTimeSec or CombatEngine.getCrossbowChargeDuration(CombatEngine.getEnchantLevel(ench, "quick_charge"))
		if os.clock() - drawInfo.at < needed * 0.9 then return end

		local isCreative = AdminConfig.isVerifiedCreative(player)
		local ammoSlot, ammoStack = findAmmoSlot(player, true)
		local loaded: CrossbowLoadedAmmo
		if ammoStack then
			local ammoKind = if ammoStack.itemId == FIREWORK_ID
				then "firework_rocket"
				elseif ammoStack.itemId == SPECTRAL_ARROW_ID then "spectral_arrow"
				elseif ammoStack.itemId == TIPPED_ARROW_ID then "tipped_arrow"
				else "arrow"
			if not isCreative and ammoSlot and not consumeAmmoSlot(player, ammoSlot) then
				return
			end
			loaded = { itemId = ammoStack.itemId, kind = ammoKind, potionId = ammoStack.potionId }
		elseif isCreative then
			loaded = { itemId = ARROW_ID, kind = "arrow", potionId = nil }
		else
			return
		end

		local loadedMap = crossbowLoadedMap[player]
		if not loadedMap then
			loadedMap = {}
			crossbowLoadedMap[player] = loadedMap
		end
		loadedMap[state.selected] = loaded
		local heldAny: any = held
		heldAny.chargedProjectiles = { loaded }
		player:SetAttribute("CrossbowLoaded", loaded.kind)
		Remotes.ProjectileAction:FireAllClients("CrossbowLoaded", player.UserId, loaded.kind)
		return

	elseif action == "ShootCrossbow" then
		local state = ServerInventory.getState(player)
		if not state then return end
		local held = state.slots[state.selected]
		if not held or held.itemId ~= CROSSBOW_ID then return end

		local origin, dir = validatePlayerAim(player, a1, a2, a3, a4, a5, a6)
		if not origin or not dir then return end

		local isCreative = AdminConfig.isVerifiedCreative(player)
		local loadedMap = crossbowLoadedMap[player]
		local loaded: CrossbowLoadedAmmo? = if loadedMap then loadedMap[state.selected] else nil
		local heldAny: any = held
		if not loaded and type(heldAny.chargedProjectiles) == "table" and #heldAny.chargedProjectiles > 0 then
			local first = heldAny.chargedProjectiles[1]
			if type(first) == "table" and type(first.kind) == "string" then
				loaded = {
					itemId = tonumber(first.itemId) or ARROW_ID,
					kind = first.kind,
					potionId = first.potionId,
				}
			end
		end

		local ench = getWeaponEnchants(player, held)
		-- Also allow direct load+fire if player finished CrossbowStart charge
		if not loaded then
			local drawInfo = crossbowDrawStarts[player]
			if drawInfo and drawInfo.slot == state.selected then
				local needed = drawInfo.chargeTimeSec or CombatEngine.getCrossbowChargeDuration(CombatEngine.getEnchantLevel(ench, "quick_charge"))
				if os.clock() - drawInfo.at >= needed * 0.9 then
					crossbowDrawStarts[player] = nil
					player:SetAttribute("CrossbowCharging", false)
					local ammoSlot, ammoStack = findAmmoSlot(player, true)
					if ammoStack then
						local ammoKind = if ammoStack.itemId == FIREWORK_ID
							then "firework_rocket"
							elseif ammoStack.itemId == SPECTRAL_ARROW_ID then "spectral_arrow"
							elseif ammoStack.itemId == TIPPED_ARROW_ID then "tipped_arrow"
							else "arrow"
						if not isCreative and ammoSlot and not consumeAmmoSlot(player, ammoSlot) then
							return
						end
						loaded = { itemId = ammoStack.itemId, kind = ammoKind, potionId = ammoStack.potionId }
					elseif isCreative then
						loaded = { itemId = ARROW_ID, kind = "arrow", potionId = nil }
					end
				end
			end
		end
		if not loaded then return end

		if loadedMap then
			loadedMap[state.selected] = nil
		end
		heldAny.chargedProjectiles = nil
		player:SetAttribute("CrossbowLoaded", "")

		spawnCrossbowShots(player, origin, dir, ench, loaded, isCreative)
		if not isCreative then
			local durCost = if loaded.kind == "firework_rocket" then 3 else 1
			ServerInventory.damageTool(player, state.selected, durCost)
		end
		return

	elseif action == "ShootBow" then
		local drawInfo = bowDrawStarts[player]
		bowDrawStarts[player] = nil
		if not drawInfo or not isFiniteNum(a1) then return end
		local state = ServerInventory.getState(player)
		if not state or state.selected ~= drawInfo.slot then return end
		local held = state.slots[state.selected]
		if not held or held.itemId ~= BOW_ID then return end

		local serverHold = math.max(0, os.clock() - drawInfo.at)
		local holdSec = math.clamp(math.min(a1 :: number, serverHold + 0.12), 0, 10)
		local t = (holdSec / McConstants.TICK_DURATION) / 20
		local power = math.clamp((t * t + t * 2) / 3, 0, 1)
		if power < 0.1 then return end

		local origin, dir = validatePlayerAim(player, a2, a3, a4, a5, a6, a7)
		if not origin or not dir then return end

		local ench = getWeaponEnchants(player, held)
		local powerLvl = CombatEngine.getEnchantLevel(ench, "power")
		local punchLvl = CombatEngine.getEnchantLevel(ench, "punch")
		local flame = CombatEngine.getEnchantLevel(ench, "flame") > 0
		local infinity = CombatEngine.getEnchantLevel(ench, "infinity") > 0

		local isCreative = AdminConfig.isVerifiedCreative(player)
		local ammoSlot, ammoStack = findAmmoSlot(player, false)
		local ammoItemId = ARROW_ID
		local arrowType = "arrow"
		local potionId: string? = nil

		if ammoStack then
			ammoItemId = ammoStack.itemId
			potionId = ammoStack.potionId
			if ammoItemId == SPECTRAL_ARROW_ID then
				arrowType = "spectral_arrow"
			elseif ammoItemId == TIPPED_ARROW_ID then
				arrowType = "tipped_arrow"
			end
		end

		local infiniteArrow = infinity and arrowType == "arrow"
		if not isCreative then
			if not ammoSlot or not ammoStack then return end
			if not infiniteArrow then
				if not consumeAmmoSlot(player, ammoSlot) then return end
			end
			ServerInventory.damageTool(player, state.selected, 1)
		end

		local isCrit = power == 1.0
		local vis = buildArrowVisual(origin, dir, isCrit)
		if arrowType == "spectral_arrow" then
			vis:SetAttribute("ArrowType", "spectral_arrow")
		elseif arrowType == "tipped_arrow" then
			vis:SetAttribute("ArrowType", "tipped_arrow")
			if potionId then vis:SetAttribute("PotionId", potionId) end
		end
		if flame then
			vis:SetAttribute("OnFire", true)
		end

		table.insert(active, {
			kind = "Arrow",
			owner = player,
			ownerChar = player.Character,
			isCreative = isCreative,
			pos = origin,
			vel = dir * (power * ARROW_MAX_SPEED),
			spawnedAt = os.clock(),
			isCrit = isCrit,
			inGround = false,
			inGroundAt = 0,
			pickupAllowed = (not isCreative) and (not infiniteArrow),
			pickupItemId = ammoItemId,
			pickupPotionId = potionId,
			potionId = potionId,
			arrowType = arrowType,
			powerLevel = powerLvl,
			punchLevel = punchLvl,
			flame = flame,
			stuckPart = nil,
			visual = vis,
			lastDir = dir,
		})
		Remotes.ProjectileAction:FireAllClients("Fired", player.UserId, "Arrow", origin, power)
		return

	elseif action == "ThrowTrident" then
		local drawInfo = tridentDrawStarts[player]
		tridentDrawStarts[player] = nil
		if not drawInfo then return end
		local state = ServerInventory.getState(player)
		if not state or state.selected ~= drawInfo.slot then return end
		local held = state.slots[state.selected]
		if not held or held.itemId ~= TRIDENT_ID then return end
		if os.clock() - drawInfo.at < 0.42 then return end

		local isCreative = AdminConfig.isVerifiedCreative(player)
		local dur = held.durability or 250
		if not isCreative and dur <= 1 then return end

		local origin, dir = validatePlayerAim(player, a1, a2, a3, a4, a5, a6)
		if not origin or not dir then return end

		local ench = getWeaponEnchants(player, held)
		local riptideLvl = CombatEngine.getEnchantLevel(ench, "riptide")
		local loyaltyLvl = CombatEngine.getEnchantLevel(ench, "loyalty")
		local channeling = CombatEngine.getEnchantLevel(ench, "channeling") > 0
		local impalingLvl = CombatEngine.getEnchantLevel(ench, "impaling")

		-- Riptide spin-dash instead of throwing trident (TridentItem.java)
		if riptideLvl > 0 then
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then return end
			local wetOrRain = WorldApi.isWaterAtWorldPos(root.Position) or isRainingGlobal()
			if not wetOrRain then return end
			local dashSpeed = CombatEngine.getTridentRiptideSpeedStuds(riptideLvl)
			local dashVel = dir * dashSpeed + Vector3.new(0, 12, 0)
			root.AssemblyLinearVelocity = dashVel
			player:SetAttribute("RiptideUntil", os.clock() + 1.0)
			player:SetAttribute("CapFallPeakY", root.Position.Y)
			Remotes.ProjectileAction:FireClient(player, "WindImpulse", dashVel)
			Remotes.ProjectileAction:FireAllClients("Fired", player.UserId, "Riptide", origin, riptideLvl)
			if not isCreative then
				ServerInventory.damageTool(player, state.selected, 1)
			end
			return
		end

		if not isCreative then
			if not ServerInventory.consumeSlot(player, state.selected, 1) then return end
		end
		local spec = ThrowableConfig.Specs.trident
		table.insert(active, {
			kind = "Trident",
			owner = player,
			ownerChar = player.Character,
			isCreative = isCreative,
			pos = origin,
			vel = dir * spec.speedStuds,
			spawnedAt = os.clock(),
			isCrit = false,
			inGround = false,
			inGroundAt = 0,
			pickupAllowed = (not isCreative) or loyaltyLvl > 0,
			pickupItemId = TRIDENT_ID,
			pickupDurability = math.max(1, dur - 1),
			loyaltyLevel = loyaltyLvl,
			channeling = channeling,
			impalingLevel = impalingLvl,
			returningToOwner = false,
			stuckPart = nil,
			visual = buildTridentVisual(origin, dir),
			lastDir = dir,
		})
		Remotes.ProjectileAction:FireAllClients("Fired", player.UserId, "Trident", origin, 1)
		return

	elseif action == "ThrowEyeOfEnder" then
		if not checkCooldown(player, "ender_eye", 0.25) then return end
		local state = ServerInventory.getState(player)
		if not state then return end
		local held = state.slots[state.selected]
		if not held or held.itemId ~= ENDER_EYE_ID then return end
		local origin, dir = validatePlayerAim(player, a1, a2, a3, 0, 0, -1)
		if not origin or not dir then return end

		local isCreative = AdminConfig.isVerifiedCreative(player)
		if not isCreative and not ServerInventory.consumeSlot(player, state.selected, 1) then return end

		local targetPos = WorldApi.findNearestEndTarget(origin)
		local horiz = Vector3.new(targetPos.X - origin.X, 0, targetPos.Z - origin.Z)
		local cappedTarget = if horiz.Magnitude > 12 * BSIZE
			then origin + horiz.Unit * (12 * BSIZE)
			else Vector3.new(targetPos.X, origin.Y, targetPos.Z)
		local startPos = origin + Vector3.new(0, -0.4, 0)
		local eyeSpec = ThrowableConfig.Specs.ender_eye
		table.insert(active, {
			kind = "EyeOfEnder",
			owner = player,
			ownerChar = player.Character,
			isCreative = isCreative,
			pos = startPos,
			vel = Vector3.zero,
			spawnedAt = os.clock(),
			isCrit = false,
			inGround = false,
			inGroundAt = 0,
			pickupAllowed = false,
			stuckPart = nil,
			visual = buildOrbVisual("EyeOfEnder", startPos, eyeSpec.visualSize, eyeSpec.visualColor, ENDER_EYE_ID),
			lastDir = dir,
			targetPos = Vector3.new(cappedTarget.X, origin.Y + 7.5 * BSIZE, cappedTarget.Z),
		})
		Remotes.ProjectileAction:FireAllClients("Fired", player.UserId, "EyeOfEnder", startPos, 1)
		return

	elseif action == "LaunchFirework" then
		if not checkCooldown(player, "firework_rocket", 0.25) then return end
		if not (isFiniteNum(a1) and isFiniteNum(a2) and isFiniteNum(a3)) then return end
		local state = ServerInventory.getState(player)
		if not state then return end
		local held = state.slots[state.selected]
		if not held or held.itemId ~= FIREWORK_ID then return end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then return end
		local spawnPos = Vector3.new(a1, a2, a3)
		if (spawnPos - root.Position).Magnitude > 22 then return end

		local isCreative = AdminConfig.isVerifiedCreative(player)
		if not isCreative and not ServerInventory.consumeSlot(player, state.selected, 1) then return end

		if player:GetAttribute("IsGliding") == true then
			Remotes.ProjectileAction:FireClient(player, "FireworkBoost", (held.fireworkPower or 1))
			Remotes.ProjectileAction:FireAllClients("Fired", player.UserId, "FireworkRocket", root.Position, 1)
			return
		end

		local palette = {
			{ Color3.fromRGB(255, 78, 86), Color3.fromRGB(255, 224, 92) },
			{ Color3.fromRGB(82, 228, 128), Color3.fromRGB(110, 232, 255) },
			{ Color3.fromRGB(192, 108, 255), Color3.fromRGB(255, 134, 212) },
		}
		local pair = palette[math.random(1, #palette)]
		local fwSpec = ThrowableConfig.Specs.firework_rocket
		table.insert(active, {
			kind = "FireworkRocket",
			owner = player,
			ownerChar = player.Character,
			isCreative = isCreative,
			pos = spawnPos,
			vel = Vector3.new((math.random() - 0.5) * 4, 8, (math.random() - 0.5) * 4),
			spawnedAt = os.clock(),
			isCrit = false,
			inGround = false,
			inGroundAt = 0,
			pickupAllowed = false,
			stuckPart = nil,
			visual = buildOrbVisual("FireworkRocket", spawnPos, fwSpec.visualSize, pair[1], FIREWORK_ID),
			lastDir = Vector3.yAxis,
			fireworkLifetime = 1.0 + math.random(0, 11) * 0.05,
			fireworkColors = pair,
		})
		Remotes.ProjectileAction:FireAllClients("Fired", player.UserId, "FireworkRocket", spawnPos, 1)
		return

	elseif action == "IgniteMob" then
		if player:GetAttribute("GameMode") ~= "Playing" then return end
		if not WorldAccessService.checkModifyOrNotify(player) then return end
		if typeof(a1) ~= "Instance" or not a1:IsA("Model") then return end
		local held = ServerInventory.getSelectedItem(player)
		local isFlint = held ~= nil and held.itemId == FLINT_AND_STEEL_ID
		local isFireCharge = held ~= nil and held.itemId == FIRE_CHARGE_ID
		if not held or (not isFlint and not isFireCharge) then return end
		if not checkCooldown(player, if isFlint then "flint_and_steel" else "fire_charge", 0.16) then return end
		local mobsFolder = workspace:FindFirstChild("Mobs")
		if not mobsFolder or a1.Parent ~= mobsFolder or a1:GetAttribute("MobKind") ~= "Creeper" then return end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local phum = char and char:FindFirstChildOfClass("Humanoid")
		local thum = a1:FindFirstChildOfClass("Humanoid")
		local targetRoot = a1.PrimaryPart or a1:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or not phum or phum.Health <= 0 or not thum or thum.Health <= 0 or not targetRoot then return end
		if (targetRoot.Position - root.Position).Magnitude > 6.5 * BSIZE then return end
		if not AdminConfig.isVerifiedCreative(player) then
			if isFlint then
				local state = ServerInventory.getState(player)
				if not state then return end
				if held.durability == nil then
					local def = InventoryTypes.ById[FLINT_AND_STEEL_ID]
					held.durability = if def and def.maxDurability then def.maxDurability else 64
				end
				ServerInventory.damageTool(player, state.selected, 1)
			elseif not ServerInventory.consumeSelected(player, 1) then
				return
			end
		end
		a1:SetAttribute("CreeperForcedIgnite", true)
		Remotes.ProjectileAction:FireAllClients("Hit", if isFlint then "FlintAndSteel" else "FireCharge", targetRoot.Position)
		return

	elseif action == "ThrowSnowball" or action == "ThrowInstant" then
		local itemName: string
		local ox, oy, oz, dx, dy, dz: any, any, any, any, any, any
		if action == "ThrowSnowball" then
			itemName = "snowball"
			ox, oy, oz, dx, dy, dz = a1, a2, a3, a4, a5, a6
		else
			if type(a1) ~= "string" then return end
			itemName = a1
			ox, oy, oz, dx, dy, dz = a2, a3, a4, a5, a6, a7
		end

		local spec = ThrowableConfig.getByItemName(itemName)
		local itemDef = InventoryTypes.ByName[itemName]
		if not spec or not itemDef or spec.mode ~= "instant" then return end
		if not checkCooldown(player, itemName, spec.cooldownSec - 0.04) then return end

		local state = ServerInventory.getState(player)
		if not state then return end
		local held = state.slots[state.selected]
		if not held or held.itemId ~= itemDef.id then return end

		local origin, dir = validatePlayerAim(player, ox, oy, oz, dx, dy, dz)
		if not origin or not dir then return end

		local potionId = held.potionId
		local isCreative = AdminConfig.isVerifiedCreative(player)
		if not isCreative and not ServerInventory.consumeSlot(player, state.selected, 1) then return end

		local launchDir = applyPitchOffset(dir, spec.pitchOffsetDeg)
		local visColor = spec.visualColor
		local potCol: Color3? = nil
		if spec.kind == "SplashPotion" or spec.kind == "LingeringPotion" then
			visColor = PotionData.resolve(itemName, potionId).color
			potCol = visColor
		end

		table.insert(active, {
			kind = spec.kind,
			owner = player,
			ownerChar = player.Character,
			isCreative = isCreative,
			pos = origin,
			vel = launchDir * spec.speedStuds,
			spawnedAt = os.clock(),
			isCrit = false,
			inGround = false,
			inGroundAt = 0,
			pickupAllowed = false,
			stuckPart = nil,
			visual = buildOrbVisual(spec.kind, origin, spec.visualSize, visColor, itemDef.id, potCol),
			lastDir = launchDir,
			potionId = potionId,
		})
		Remotes.ProjectileAction:FireAllClients("Fired", player.UserId, spec.kind, origin, 1)
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	bowDrawStarts[player] = nil
	tridentDrawStarts[player] = nil
	crossbowDrawStarts[player] = nil
	crossbowLoadedMap[player] = nil
	lastCooldowns[player] = nil
end)

local function stepClouds(now: number, dt: number)
	for i = #clouds, 1, -1 do
		local c = clouds[i]
		local age = now - c.spawnedAt
		if age >= c.durationSec or c.radiusBlocks <= 0.1 or not c.part.Parent then
			if c.part and c.part.Parent then
				c.part:Destroy()
			end
			table.remove(clouds, i)
			continue
		end

		c.radiusBlocks += c.radiusPerTick * (dt / McConstants.TICK_DURATION)
		if age < c.waitSec then
			c.radiusBlocks = math.max(0.2, c.radiusBlocks)
		else
			local radStuds = c.radiusBlocks * BSIZE
			local nearby = collectEntitiesNear(c.pos, radStuds, 4.0, radStuds)
			for _, entry in nearby do
				local m = entry.model
				if (c.victimsNextAt[m] or 0) <= now then
					c.victimsNextAt[m] = now + c.reapplySec
					StatusEffects.applyPotionToModel(m, c.potion, 1.0, 0.25, c.owner, c.pos)
					c.radiusBlocks += c.radiusOnUse
					if c.radiusBlocks <= 0.1 then
						break
					end
				end
			end
		end

		if c.radiusBlocks <= 0.1 then
			c.part:Destroy()
			table.remove(clouds, i)
		else
			local d = math.max(0.3, c.radiusBlocks * 2 * BSIZE)
			c.part.Size = Vector3.new(0.25, d, d)
		end
	end
end

RunService.Heartbeat:Connect(function(rawDt: number)
	local dt = math.min(rawDt, 0.05)
	local now = os.clock()

	if #clouds > 0 then
		stepClouds(now, dt)
	end
	if #active == 0 then
		return
	end

	for i = #active, 1, -1 do
		local proj = active[i]
		if not proj.visual or not proj.visual.Parent then
			table.remove(active, i)
			continue
		end

		-- Special kinematic paths: EyeOfEnder & FireworkRocket
		if proj.kind == "EyeOfEnder" then
			local age = now - proj.spawnedAt
			local tgt = proj.targetPos or proj.pos
			if age >= 4.0 then
				if math.random(1, 5) > 1 then
					ServerInventory.spawnDrop(proj.pos, ENDER_EYE_ID, 1)
				else
					Remotes.ProjectileAction:FireAllClients("Hit", "EyeBurst", proj.pos)
				end
				destroyProjectile(proj, i)
				continue
			end
			local tickFrac = math.clamp(dt / McConstants.TICK_DURATION * 0.035, 0.01, 0.12)
			local nextPos = proj.pos:Lerp(tgt, tickFrac)
			proj.pos = nextPos
			updateProjectileVisual(proj, tgt - proj.pos)
			continue
		elseif proj.kind == "FireworkRocket" then
			local age = now - proj.spawnedAt
			local shouldExplode = age >= (proj.fireworkLifetime or 1.2)
			local explodePos = proj.pos
			if not shouldExplode then
				if proj.isCrossbowFirework then
					local stepVec = proj.vel * dt
					local hit = raycastProjectileSegment(proj, proj.pos + stepVec, now)
					if hit then
						shouldExplode = true
						explodePos = hit.Position
					else
						proj.pos += stepVec
					end
				else
					local tickScale = dt / McConstants.TICK_DURATION
					local dampXZ = 1.05 ^ tickScale
					proj.vel = Vector3.new(
						math.clamp(proj.vel.X * dampXZ, -14, 14),
						proj.vel.Y + 0.04 * ThrowableConfig.STUDS_PER_MC_ACCEL * dt,
						math.clamp(proj.vel.Z * dampXZ, -14, 14)
					)
					proj.pos += proj.vel * dt
				end
			end
			if shouldExplode then
				if proj.isCrossbowFirework then
					dealFireworkExplosionAOE(proj, explodePos)
				end
				local c = proj.fireworkColors or { Color3.fromRGB(255, 82, 92), Color3.fromRGB(255, 224, 92) }
				Remotes.ProjectileAction:FireAllClients("Hit", "FireworkRocket", explodePos, c[1], c[2])
				destroyProjectile(proj, i)
				continue
			end
			updateProjectileVisual(proj, proj.vel)
			continue
		end

		-- Loyalty Trident return path (ThrownTrident.java)
		if proj.returningToOwner then
			local owner = proj.owner
			local char = if owner and owner.Parent == Players then owner.Character else nil
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not owner or not root or not hum or hum.Health <= 0 then
				if proj.pickupAllowed and proj.pickupItemId then
					ServerInventory.spawnDrop(proj.pos, proj.pickupItemId, 1, proj.pickupDurability)
				end
				destroyProjectile(proj, i)
				continue
			end
			local eyePos = root.Position + Vector3.new(0, 1.8, 0)
			if (eyePos - proj.pos).Magnitude <= PICKUP_RADIUS then
				if not proj.isCreative and proj.pickupItemId then
					if ServerInventory.canFit(owner, proj.pickupItemId, 1) then
						ServerInventory.giveItem(owner, proj.pickupItemId, 1, proj.pickupDurability)
					else
						ServerInventory.spawnDrop(root.Position, proj.pickupItemId, 1, proj.pickupDurability)
					end
				end
				destroyProjectile(proj, i)
				continue
			end
			local vx, vy, vz = CombatEngine.computeLoyaltyVelocityStep(
				proj.pos,
				eyePos,
				proj.vel,
				proj.loyaltyLevel or 1,
				dt
			)
			proj.vel = Vector3.new(vx, vy, vz)
			proj.pos += proj.vel * dt
			if proj.vel.Magnitude > 0.05 then
				proj.lastDir = proj.vel.Unit
			end
			updateProjectileVisual(proj, proj.lastDir)
			continue
		end

		-- Sticky pickup logic for Arrow & Trident in ground
		if proj.inGround then
			if (proj.loyaltyLevel or 0) > 0 and proj.kind == "Trident" and now - proj.inGroundAt >= 0.2 then
				proj.inGround = false
				proj.stuckPart = nil
				proj.returningToOwner = true
				continue
			end
			if not proj.stuckPart or not proj.stuckPart.Parent then
				proj.inGround = false
				proj.stuckPart = nil
				proj.vel = Vector3.zero
				continue
			end
			if now - proj.inGroundAt >= STICKY_GROUND_DESPAWN then
				destroyProjectile(proj, i)
				continue
			end
			if now - proj.inGroundAt >= 0.05 then
				local pickedUp = false
				for _, p in Players:GetPlayers() do
					if proj.kind == "Trident" and proj.owner and p ~= proj.owner then
						continue
					end
					local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
					if root and hum and hum.Health > 0 and (root.Position - proj.pos).Magnitude <= PICKUP_RADIUS then
						local isCreative = AdminConfig.isVerifiedCreative(p)
						local itemId = proj.pickupItemId or ARROW_ID
						if proj.pickupAllowed then
							if isCreative then
								pickedUp = true
								break
							elseif ServerInventory.canFit(p, itemId, 1) then
								ServerInventory.giveItem(p, itemId, 1, proj.pickupDurability, proj.pickupPotionId)
								pickedUp = true
								break
							end
						elseif isCreative then
							pickedUp = true
							break
						end
					end
				end
				if pickedUp then
					destroyProjectile(proj, i)
					continue
				end
			end
			continue
		end

		if now - proj.spawnedAt >= MAX_AIR_TIME or proj.pos.Y < -200 then
			destroyProjectile(proj, i)
			continue
		end

		local inWater = WorldApi.isWaterAtWorldPos(proj.pos)
		local spec = ThrowableConfig.ByKind[proj.kind]
		local drag = if proj.kind == "Arrow"
			then (if inWater then ARROW_WATER_DRAG else ARROW_AIR_DRAG)
			elseif spec then (if inWater then spec.waterDrag else spec.airDrag)
			else 0.99
		local grav = if proj.kind == "Arrow" then ARROW_GRAVITY elseif spec then spec.gravityStuds else 0
		local tickScale = dt / McConstants.TICK_DURATION
		local damping = drag ^ tickScale

		local avgVel = proj.vel + Vector3.new(0, -grav * dt * 0.5, 0)
		local stepVec = avgVel * dt
		local hit = raycastProjectileSegment(proj, proj.pos + stepVec, now)
		if hit then
			local travelDir = if stepVec.Magnitude > 0.001 then stepVec.Unit else proj.lastDir
			local targetModel = resolveHitEntityModel(hit.Instance)
			if targetModel and targetModel:GetAttribute("MobKind") == "Enderman"
				and (proj.kind == "Arrow" or proj.kind == "Trident" or proj.kind == "Snowball" or proj.kind == "Egg"
					or proj.kind == "SplashPotion" or proj.kind == "LingeringPotion" or proj.kind == "WindCharge")
			then
				targetModel:SetAttribute("NeedProjectileTeleport", true)
				proj.pos = hit.Position + travelDir * 0.4
				continue
			end
			local attacker = if proj.owner and proj.owner.Parent == Players then proj.owner else nil
			local attackerPos = hit.Position - travelDir

			if proj.kind == "Arrow" and targetModel then
				local mcSpeed = proj.vel.Magnitude / STUDS_PER_MC_VEL
				local critBonus = if proj.isCrit then math.random(0, math.floor(mcSpeed * ARROW_BASE_DAMAGE / 2) + 1) else 0
				local dmg = CombatEngine.computeArrowDamage(ARROW_BASE_DAMAGE, mcSpeed, proj.powerLevel or 0, proj.isCrit, critBonus)
				local punchHoriz = 14 + (proj.punchLevel or 0) * 12
				local pierceLvl = proj.pierceLevel or 0
				applyProjectileEntityDamage(attacker, targetModel, dmg, attackerPos, punchHoriz, "arrow", pierceLvl > 0)

				local targetKindAttr = targetModel:GetAttribute("MobKind")
				local targetKindStr = if type(targetKindAttr) == "string" then targetKindAttr else nil
				if proj.flame and not (targetKindStr and FlammabilityData.isFireImmuneMob(targetKindStr)) then
					targetModel:SetAttribute("OnFire", true)
					targetModel:SetAttribute("FireUntil", math.max(tonumber(targetModel:GetAttribute("FireUntil")) or 0, now + 5.0))
				end
				if proj.arrowType == "spectral_arrow" then
					applySpectralGlow(targetModel)
				elseif proj.arrowType == "tipped_arrow" then
					applyTippedArrowEffects(targetModel, proj.potionId, attacker, hit.Position)
				end

				Remotes.ProjectileAction:FireAllClients("Hit", "Arrow", hit.Position, true, proj.isCrit)
				if pierceLvl > 0 then
					local pModels = proj.piercedModels or {}
					proj.piercedModels = pModels
					pModels[targetModel] = true
					local hits = (proj.pierceHitCount or 0) + 1
					proj.pierceHitCount = hits
					if hits >= pierceLvl + 1 then
						destroyProjectile(proj, i)
					else
						proj.pos = hit.Position + travelDir * 0.25
					end
				else
					destroyProjectile(proj, i)
				end
				continue
			elseif proj.kind == "Trident" and targetModel then
				if not proj.dealtEntityDamage then
					proj.dealtEntityDamage = true
					local mobKindAttr = targetModel:GetAttribute("MobKind")
					local mobKind = if type(mobKindAttr) == "string" then mobKindAttr else nil
					local impDmg = 8.0
					local impLvl = proj.impalingLevel or 0
					if impLvl > 0 and (CombatEngine.isAquatic(mobKind) or WorldApi.isWaterAtWorldPos(hit.Position)) then
						impDmg += 2.5 * impLvl
					end
					applyProjectileEntityDamage(attacker, targetModel, impDmg, attackerPos, 14, "trident", false)
					if proj.channeling and isThunderingGlobal() and canSeeSky(hit.Position) then
						strikeLightning(hit.Position, attacker)
					end
					Remotes.ProjectileAction:FireAllClients("Hit", "Trident", hit.Position, true)
					if (proj.loyaltyLevel or 0) > 0 then
						proj.returningToOwner = true
						proj.vel = Vector3.zero
					else
						proj.pos = hit.Position - travelDir * 0.6
						proj.vel = Vector3.new(-proj.vel.X * 0.02, -math.abs(proj.vel.Y) * 0.1, -proj.vel.Z * 0.02)
						updateProjectileVisual(proj, travelDir)
					end
				else
					proj.pos = hit.Position + travelDir * 0.3
				end
				continue
			elseif proj.kind == "Snowball" then
				if targetModel then
					local dmg = if targetModel:GetAttribute("MobKind") == "Blaze" then 3 else 0
					CombatKnockback.applyEntityHit(attacker, targetModel, dmg, attackerPos, 12, 16, 6, 14, true)
				end
				Remotes.ProjectileAction:FireAllClients("Hit", "Snowball", hit.Position, targetModel ~= nil, false)
				destroyProjectile(proj, i)
				continue
			elseif proj.kind == "Egg" then
				if targetModel then
					CombatKnockback.applyEntityHit(attacker, targetModel, 0, attackerPos, 10, 14, 5, 12, true)
				end
				if math.random(1, 8) == 1 then
					local count = if math.random(1, 32) == 1 then 4 else 1
					local spawnPos = hit.Position + hit.Normal * 0.8 + Vector3.new(0, 1.2, 0)
					for _ = 1, count do
						MobManager.spawnMob("Chicken", spawnPos)
					end
				end
				Remotes.ProjectileAction:FireAllClients("Hit", "Egg", hit.Position)
				destroyProjectile(proj, i)
				continue
			elseif proj.kind == "ExperienceBottle" then
				local xpTotal = 3 + math.random(0, 4) + math.random(0, 4)
				local xpPos = hit.Position + hit.Normal * 0.8
				while xpTotal > 0 do
					local chunk = math.min(xpTotal, math.random(2, 4))
					ServerInventory.spawnXpOrb(xpPos, chunk)
					xpTotal -= chunk
				end
				Remotes.ProjectileAction:FireAllClients("Hit", "ExperienceBottle", hit.Position)
				destroyProjectile(proj, i)
				continue
			elseif proj.kind == "EnderPearl" then
				handleEnderPearlImpact(proj, hit.Position, hit.Normal, targetModel)
				destroyProjectile(proj, i)
				continue
			elseif proj.kind == "SplashPotion" or proj.kind == "LingeringPotion" then
				handleSplashImpact(proj, hit.Position + hit.Normal * 0.4, targetModel)
				destroyProjectile(proj, i)
				continue
			elseif proj.kind == "WindCharge" then
				handleWindChargeBurst(proj, hit.Position + hit.Normal * 0.75, targetModel)
				destroyProjectile(proj, i)
				continue
			end

			if proj.kind == "Arrow" or proj.kind == "Trident" then
				if proj.kind == "Trident" and proj.channeling and isThunderingGlobal() and canSeeSky(hit.Position) then
					local hitBid = tonumber(hit.Instance:GetAttribute("BlockId"))
					if hitBid == 1456 or hit.Instance.Name == "LightningRod" then -- lightning_rod
						strikeLightning(hit.Position, attacker)
					end
				end
				proj.pos = hit.Position - travelDir * (if proj.kind == "Trident" then 0.55 else 0.35)
				proj.vel = Vector3.zero
				proj.inGround = true
				proj.inGroundAt = now
				proj.stuckPart = hit.Instance
				proj.lastDir = travelDir
				updateProjectileVisual(proj, travelDir)
				Remotes.ProjectileAction:FireAllClients("Hit", proj.kind, hit.Position, false, false)
			else
				destroyProjectile(proj, i)
			end
			continue
		end

		proj.pos += stepVec
		proj.vel = (proj.vel + Vector3.new(0, -grav * dt, 0)) * damping
		if proj.vel.Magnitude > 0.05 then
			proj.lastDir = proj.vel.Unit
		end
		updateProjectileVisual(proj, proj.lastDir)
	end
end)
