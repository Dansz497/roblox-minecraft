--!strict
-- Special hostile mob AI, EnderDragon/Wither boss state machines, mob interactions, hazard-safe steering, and natural spawning.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AchievementsService = require(script.Parent.Parent.systems.AchievementsService)
local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local CombatEngine = require(ReplicatedStorage.Shared.combat.CombatEngine)
local FlammabilityData = require(ReplicatedStorage.Shared.data.FlammabilityData)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local PlayerStats = require(script.Parent.Parent.players.PlayerStats)
local Remotes = require(script.Parent.Parent.network.Remotes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)
local StatusEffects = require(script.Parent.Parent.systems.StatusEffects)
local WorldApi = require(script.Parent.Parent.world.WorldApi)

local MobAIService = {}

local openMerchantFn: ((Player, Model) -> ())? = nil
function MobAIService.setMerchantOpener(fn: ((Player, Model) -> ())?)
	openMerchantFn = fn
end

local BSIZE = McConstants.BLOCK_SIZE
local SEA_LEVEL = McConstants.SEA_LEVEL
local rgb = Color3.fromRGB

local CACTUS_ID = if BlockData.ByName and BlockData.ByName.cactus then BlockData.ByName.cactus.id else 1230
local END_STONE_ID = if BlockData.ByName and BlockData.ByName.end_stone then BlockData.ByName.end_stone.id else 1317
local SNOW_BLOCK_ID = if BlockData.ByName and BlockData.ByName.snow_block then BlockData.ByName.snow_block.id else 1173
local SNOW_ID = if BlockData.ByName and BlockData.ByName.snow then BlockData.ByName.snow.id else 1171
local ICE_ID = if BlockData.ByName and BlockData.ByName.ice then BlockData.ByName.ice.id else 1172
local CRIMSON_NYLIUM_ID = if BlockData.ByName and BlockData.ByName.crimson_nylium then BlockData.ByName.crimson_nylium.id else 1785
local WARPED_NYLIUM_ID = if BlockData.ByName and BlockData.ByName.warped_nylium then BlockData.ByName.warped_nylium.id else 1775
local SOUL_SAND_ID = if BlockData.ByName and BlockData.ByName.soul_sand then BlockData.ByName.soul_sand.id else 1236
local SOUL_SOIL_ID = if BlockData.ByName and BlockData.ByName.soul_soil then BlockData.ByName.soul_soil.id else 1237

local function itemId(name: string, fallback: number): number
	local def = InventoryTypes.ByName[name]
	return if def then def.id else fallback
end

local ID_ARROW = itemId("arrow", 3034)
local ID_SPECTRAL_ARROW = itemId("spectral_arrow", 3270)
local ID_BONE = itemId("bone", 3127)
local ID_COD = itemId("cod", 3102)
local ID_SALMON = itemId("salmon", 3103)
local ID_WHEAT = itemId("wheat", 3062)
local ID_WHEAT_SEEDS = itemId("wheat_seeds", 1164)
local ID_CARROT = itemId("carrot", 1363)
local ID_POTATO = itemId("potato", 1364)
local ID_BEETROOT = itemId("beetroot", 3266)
local ID_SHEARS = itemId("shears", 3131)
local ID_WHITE_WOOL = itemId("white_wool", 1114)
local ID_BUCKET = itemId("bucket", 3078)
local ID_MILK_BUCKET = itemId("milk_bucket", 3082)
local ID_BOWL = itemId("bowl", 3032)
local ID_MUSHROOM_STEW = itemId("mushroom_stew", 3060)
local ID_SADDLE = itemId("saddle", 3000)
local ID_EMERALD = itemId("emerald", 3036)
local ID_GOLD_INGOT = itemId("gold_ingot", 3043)
local ID_NETHER_STAR = itemId("nether_star", 3240)
local ID_APPLE = itemId("apple", 3030)
local ID_SUGAR = itemId("sugar", 3128)
local ID_GOLDEN_APPLE = itemId("golden_apple", 3091)
local ID_GOLDEN_CARROT = itemId("golden_carrot", 3180)
local ID_SWEET_BERRIES = itemId("sweet_berries", 1768)
local ID_BREAD = itemId("bread", 3059)
local ID_ENDER_PEARL = itemId("ender_pearl", 3136)
local ID_OBSIDIAN = itemId("obsidian", 1154)
local ID_CRYING_OBSIDIAN = itemId("crying_obsidian", 1822)
local ID_FIRE_CHARGE = itemId("fire_charge", 3229)
local ID_QUARTZ = itemId("quartz", 3038)
local ID_GLOWSTONE_DUST = itemId("glowstone_dust", 3101)
local ID_MAGMA_CREAM = itemId("magma_cream", 3145)
local ID_STRING = itemId("string", 1326)
local ID_LEATHER = itemId("leather", 206)

type MobProjectile = {
	kind: string, -- "arrow" | "stray_arrow" | "bogged_arrow" | "blaze_fireball" | "ghast_fireball" | "witch_potion" | "wind_charge" | "shulker_bullet" | "wither_skull"
	ownerMob: Model?,
	deflectedBy: Player?,
	potionId: string?,
	pos: Vector3,
	vel: Vector3,
	damage: number,
	explodePower: number?,
	spawnedAt: number,
	maxAge: number,
	part: Part,
	homingTarget: Model?,
}

local mobProjectiles: { MobProjectile } = {}
local projFolder = workspace:FindFirstChild("Projectiles") :: Folder?
if not projFolder then
	projFolder = Instance.new("Folder")
	projFolder.Name = "Projectiles"
	projFolder.Parent = workspace
end

-- Per-mob AI state tables
local mobAttackAt: { [Model]: number } = {}
local blazeBurstLeft: { [Model]: number } = {}
local blazeNextShotAt: { [Model]: number } = {}
local breezeJumpAt: { [Model]: number } = {}
local shulkerOpenUntil: { [Model]: number } = {}
local shulkerNextToggle: { [Model]: number } = {}
local wardenAnger: { [Model]: { [Player]: number } } = {}
local wardenSonicChargeAt: { [Model]: number } = {}
local wardenSonicTarget: { [Model]: Player? } = {}
local wardenDecayAt: { [Model]: number } = {}
local evokerSpellAt: { [Model]: number } = {}
local evokerSpellToggle: { [Model]: number } = {}
local guardianBeamStart: { [Model]: number } = {}
local guardianBeamTarget: { [Model]: Player? } = {}
local guardianBeamPart: { [Model]: Part } = {}
local elderFatigueAt: { [Model]: number } = {}
local witchDrinkUntil: { [Model]: number } = {}
local endermanTeleportAt: { [Model]: number } = {}
local endermanBlockAt: { [Model]: number } = {}
local dragonPhase: { [Model]: string } = {}
local dragonPhaseUntil: { [Model]: number } = {}
local dragonOrbitAngle: { [Model]: number } = {}
local dragonBreathAt: { [Model]: number } = {}
local dragonCrystalHealAt: { [Model]: number } = {}
local witherRegenAt: { [Model]: number } = {}
local statusTickAt: { [Instance]: number } = {}

local spawnMobCallback: ((kind: string, pos: Vector3) -> Model?)? = nil
local getSpecDefaultsCallback: ((kind: string) -> { hostile: boolean, speed: number, damage: number }?)? = nil

function MobAIService.setMobCallbacks(
	spawnFn: (kind: string, pos: Vector3) -> Model?,
	specFn: ((kind: string) -> { hostile: boolean, speed: number, damage: number }?)?
)
	spawnMobCallback = spawnFn
	getSpecDefaultsCallback = specFn
end

local function makeProjPart(name: string, size: Vector3, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function isLoadedXZ(wx: number, wz: number): boolean
	local chunkStuds = McConstants.CHUNK_SIZE * BSIZE
	return WorldApi.hasChunk(math.floor(wx / chunkStuds), math.floor(wz / chunkStuds))
end

local function nearestPlayer(pos: Vector3, maxStuds: number): (Player?, BasePart?, number)
	local bestP: Player? = nil
	local bestR: BasePart? = nil
	local bestDist = maxStuds
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("GameMode") ~= "Playing" or AdminConfig.isVerifiedCreative(p) then
			continue
		end
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			local d = (root.Position - pos).Magnitude
			if d < bestDist then
				bestDist = d
				bestP = p
				bestR = root
			end
		end
	end
	return bestP, bestR, bestDist
end

local function getMobRootAndHum(m: Model): (BasePart?, Humanoid?)
	return m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") :: BasePart?, m:FindFirstChildOfClass("Humanoid")
end

local function hasLineOfSight(fromPos: Vector3, toPos: Vector3, ignoreModel: Model?): boolean
	local delta = toPos - fromPos
	if delta.Magnitude < 0.5 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excl: { Instance } = {}
	if ignoreModel then table.insert(excl, ignoreModel) end
	if projFolder then table.insert(excl, projFolder) end
	local mobsFolder = workspace:FindFirstChild("Mobs")
	if mobsFolder then table.insert(excl, mobsFolder) end
	params.FilterDescendantsInstances = excl
	local res = workspace:Raycast(fromPos, delta, params)
	if not res then
		return true
	end
	local worldFolder = workspace:FindFirstChild("World")
	if worldFolder and res.Instance:IsDescendantOf(worldFolder) then
		return false
	end
	return true
end

local function spawnMobProjectile(spec: MobProjectile)
	spec.part.CFrame = CFrame.lookAt(spec.pos, spec.pos + (if spec.vel.Magnitude > 0.1 then spec.vel.Unit else Vector3.zAxis))
	spec.part.Parent = projFolder
	table.insert(mobProjectiles, spec)
end

-- 2d) Hazard-avoidant steering: lava, fire, cactus, cliffs > 3 blocks
function MobAIService.isBlockHazard(blockId: number, fireImmune: boolean, canWalkLava: boolean): boolean
	if blockId == BlockData.LAVA then
		return not canWalkLava
	end
	if blockId == CACTUS_ID then
		return true
	end
	if blockId == BlockData.FIRE or blockId == BlockData.SOUL_FIRE or blockId == BlockData.MAGMA_BLOCK
		or blockId == BlockData.CAMPFIRE or blockId == BlockData.SOUL_CAMPFIRE then
		return not fireImmune
	end
	return false
end

local function isColumnSafe(bx: number, by: number, bz: number, fireImmune: boolean, canWalkLava: boolean, maxDropBlocks: number): boolean
	if not isLoadedXZ(bx * BSIZE, bz * BSIZE) then
		return false
	end
	local idAtFeet = WorldApi.getBlock(bx, by, bz)
	local idAtBody = WorldApi.getBlock(bx, math.min(McConstants.CHUNK_HEIGHT - 1, by + 1), bz)
	if MobAIService.isBlockHazard(idAtFeet, fireImmune, canWalkLava) or MobAIService.isBlockHazard(idAtBody, fireImmune, canWalkLava) then
		return false
	end
	-- Reject > 3 block drops or hazardous floor blocks
	local floorFound = false
	for dy = 0, maxDropBlocks do
		local checkY = by - 1 - dy
		if checkY < 0 then
			break
		end
		local belowId = WorldApi.getBlock(bx, checkY, bz)
		if MobAIService.isBlockHazard(belowId, fireImmune, canWalkLava) then
			return false
		end
		if belowId ~= 0 and belowId ~= BlockData.WATER then
			floorFound = true
			break
		end
	end
	return floorFound
end

function MobAIService.computeSafeMoveTarget(
	mobModel: Model?,
	currentPos: Vector3,
	desiredTarget: Vector3,
	options: { fireImmune: boolean?, canWalkLava: boolean?, maxDropBlocks: number?, stepStuds: number? }?
): Vector3
	local kindAttr = if mobModel then mobModel:GetAttribute("MobKind") else nil
	local kind = if type(kindAttr) == "string" then kindAttr else ""
	local fireImmune = (options and options.fireImmune) == true or FlammabilityData.isFireImmuneMob(kind)
	local canWalkLava = (options and options.canWalkLava) == true or kind == "Strider"
	local maxDrop = (options and options.maxDropBlocks) or 3
	local stepStuds = (options and options.stepStuds) or (BSIZE * 2.0)

	local delta = Vector3.new(desiredTarget.X - currentPos.X, 0, desiredTarget.Z - currentPos.Z)
	if delta.Magnitude < 0.5 then
		return currentPos
	end
	local dir = delta.Unit
	local anglesDeg = { 0, 35, -35, 70, -70, 105, -105 }
	local curBx, curBy, curBz = McConstants.studToBlock(currentPos.X, currentPos.Y, currentPos.Z)
	local probeLen = math.min(delta.Magnitude, stepStuds)

	for _, yawDeg in ipairs(anglesDeg) do
		local sx, _, sz = CombatEngine.rotateDirectionYawDeg(dir.X, 0, dir.Z, yawDeg)
		local candDir = Vector3.new(sx, 0, sz).Unit
		local okAll = true
		for frac = 0.5, 1.0, 0.5 do
			local pPos = currentPos + candDir * (probeLen * frac)
			local bx, _, bz = McConstants.studToBlock(pPos.X, currentPos.Y, pPos.Z)
			if bx ~= curBx or bz ~= curBz then
				if not isColumnSafe(bx, curBy, bz, fireImmune, canWalkLava, maxDrop) then
					okAll = false
					break
				end
			end
		end
		if okAll then
			if yawDeg == 0 then
				return desiredTarget
			end
			return currentPos + candDir * probeLen
		end
	end
	return currentPos
end

-- 2d) Light & Biome / Height Natural Spawning Filters
function MobAIService.getLightLevelAt(bx: number, by: number, bz: number): number
	local wApi: any = WorldApi
	if type(wApi.getLightLevel) == "function" then
		return tonumber(wApi.getLightLevel(bx, by, bz)) or 0
	end
	if type(wApi.getBlockLight) == "function" then
		return tonumber(wApi.getBlockLight(bx, by, bz)) or 0
	end

	-- Compute skylight from Lighting.ClockTime & roof obstruction
	local t = Lighting.ClockTime
	local skyMax = if t >= 6.5 and t <= 17.5
		then 15
		elseif t >= 5.0 and t < 6.5 then math.floor(4 + ((t - 5.0) / 1.5) * 11)
		elseif t > 17.5 and t <= 19.0 then math.floor(15 - ((t - 17.5) / 1.5) * 11)
		else 4
	if workspace:GetAttribute("IsThundering") == true or workspace:GetAttribute("Weather") == "thunder" then
		skyMax = math.min(skyMax, 4)
	end
	local topSolidY = WorldApi.getHighestSolidY(bx, bz)
	local skyLight = if by > topSolidY then skyMax else 0

	local blockLight = 0
	for dx = -4, 4 do
		for dy = -3, 3 do
			for dz = -4, 4 do
				local dist = math.abs(dx) + math.abs(dy) + math.abs(dz)
				if dist <= 6 then
					local cy = by + dy
					if cy >= 0 and cy < McConstants.CHUNK_HEIGHT then
						local bid = WorldApi.getBlock(bx + dx, cy, bz + dz)
						local bdef = BlockData.get(bid)
						local emit = if bdef then (bdef.light or 0) else 0
						if emit > 0 and WorldApi.isBlockLit(bx + dx, cy, bz + dz) then
							blockLight = math.max(blockLight, emit - dist)
						end
					end
				end
			end
		end
	end

	return math.max(skyLight, blockLight)
end

function MobAIService.inferBiomeAt(bx: number, topY: number, bz: number): string
	local wApi: any = WorldApi
	if type(wApi.getBiomeAt) == "function" then
		local b = wApi.getBiomeAt(bx, bz)
		if type(b) == "string" and b ~= "" then
			return string.lower(b)
		end
	end
	local topId = WorldApi.getBlock(bx, topY, bz)
	if topId == BlockData.NETHERRACK or topId == CRIMSON_NYLIUM_ID or topId == WARPED_NYLIUM_ID or topId == SOUL_SAND_ID or topId == SOUL_SOIL_ID then
		return "nether"
	end
	if topId == END_STONE_ID then
		return "end"
	end
	if topId == BlockData.WATER or topY <= SEA_LEVEL then
		return "ocean"
	end
	if topId == SNOW_BLOCK_ID or topId == SNOW_ID or topId == ICE_ID or topY >= SEA_LEVEL + 18 then
		return "snowy"
	end
	if topId == BlockData.SAND or topId == BlockData.SANDSTONE then
		return "desert"
	end
	return "plains"
end

function MobAIService.canNaturalSpawnAt(mobKind: string, isHostile: boolean, bx: number, by: number, bz: number): boolean
	if by <= 1 or by >= McConstants.CHUNK_HEIGHT - 2 then
		return false
	end
	local floorId = WorldApi.getBlock(bx, by - 1, bz)
	local bodyId = WorldApi.getBlock(bx, by, bz)
	local headId = WorldApi.getBlock(bx, math.min(McConstants.CHUNK_HEIGHT - 1, by + 1), bz)
	if isHostile then
		local light = MobAIService.getLightLevelAt(bx, by, bz)
		if light > 7 then
			return false
		end
	end
	if MobAIService.isBlockHazard(floorId, false, mobKind == "Strider") or bodyId ~= 0 or headId ~= 0 then
		if not CombatEngine.isAquatic(mobKind) then
			return false
		end
	end
	return floorId ~= 0
end

function MobAIService.pickNaturalSpawnMob(isHostile: boolean, bx: number, by: number, bz: number): string?
	local topY = WorldApi.getHighestSolidY(bx, bz)
	local biome = MobAIService.inferBiomeAt(bx, topY, bz)
	if isHostile then
		local light = MobAIService.getLightLevelAt(bx, by, bz)
		if light > 7 then
			return nil
		end
		if biome == "nether" then
			local pool = { "Piglin", "ZombifiedPiglin", "Blaze", "Ghast", "MagmaCube", "WitherSkeleton", "Hoglin" }
			return pool[math.random(1, #pool)]
		elseif biome == "end" then
			return "Enderman"
		elseif biome == "ocean" then
			return if math.random() < 0.7 then "Drowned" else "Guardian"
		elseif biome == "desert" then
			local pool = { "Husk", "Skeleton", "Spider", "Creeper" }
			return pool[math.random(1, #pool)]
		elseif biome == "snowy" then
			local pool = { "Stray", "Skeleton", "Creeper", "Zombie" }
			return pool[math.random(1, #pool)]
		end
		if by < SEA_LEVEL - 4 then
			local pool = { "Zombie", "Skeleton", "Creeper", "Spider", "Slime" }
			return pool[math.random(1, #pool)]
		end
		local r = math.random()
		if r < 0.35 then return "Zombie"
		elseif r < 0.6 then return "Skeleton"
		elseif r < 0.8 then return "Creeper"
		elseif r < 0.92 then return "Spider"
		elseif r < 0.97 then return "Enderman"
		else return "Witch" end
	else
		if biome == "nether" then
			return "Strider"
		elseif biome == "ocean" then
			local pool = { "Squid", "Cod", "Salmon", "Dolphin", "Turtle" }
			return pool[math.random(1, #pool)]
		elseif biome == "desert" then
			return if math.random() < 0.65 then "Rabbit" else "Camel"
		elseif biome == "snowy" then
			local pool = { "PolarBear", "Fox", "Rabbit", "Goat" }
			return pool[math.random(1, #pool)]
		end
		local pool = { "Pig", "Cow", "Sheep", "Chicken", "Horse", "Wolf" }
		return pool[math.random(1, #pool)]
	end
end

-- 2a) Ranged & Special Hostile AI
local function shootArrowLike(m: Model, root: BasePart, targetPos: Vector3, kind: string, speedStuds: number, damage: number, color: Color3)
	local fromPos = root.Position + Vector3.new(0, 1.4, 0)
	local dir = (targetPos + Vector3.new(0, 1.0, 0) - fromPos)
	if dir.Magnitude < 0.1 then return end
	local part = makeProjPart("Mob_" .. kind, Vector3.new(0.25, 0.25, 2.0), color, Enum.Material.SmoothPlastic)
	spawnMobProjectile({
		kind = kind,
		ownerMob = m,
		pos = fromPos + dir.Unit * 1.5,
		vel = dir.Unit * speedStuds,
		damage = damage,
		spawnedAt = os.clock(),
		maxAge = 8.0,
		part = part,
	})
end

local function isPlayerLookingAtEnderman(player: Player, mobRoot: BasePart): boolean
	local char = player.Character
	local pRoot = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not pRoot then return false end
	local delta = mobRoot.Position - pRoot.Position
	local dist = delta.Magnitude
	if dist > 64 * BSIZE or dist < 2 then return false end
	local head = char and char:FindFirstChild("Head") :: BasePart?
	local look = if head then head.CFrame.LookVector else pRoot.CFrame.LookVector
	return look:Dot(delta.Unit) > 0.96 and hasLineOfSight(pRoot.Position + Vector3.new(0, 1.5, 0), mobRoot.Position + Vector3.new(0, 1.5, 0), nil)
end

function MobAIService.teleportEndermanRandomly(m: Model, root: BasePart): boolean
	local pos = root.Position
	for _ = 1, 10 do
		local tx = pos.X + (math.random() * 2 - 1) * 16 * BSIZE
		local tz = pos.Z + (math.random() * 2 - 1) * 16 * BSIZE
		if isLoadedXZ(tx, tz) then
			local bx, _, bz = McConstants.studToBlock(tx, pos.Y, tz)
			local topY = WorldApi.getHighestSolidY(bx, bz)
			local floorId = WorldApi.getBlock(bx, topY, bz)
			if floorId ~= 0 and floorId ~= BlockData.WATER and floorId ~= BlockData.LAVA then
				local dest = Vector3.new(bx * BSIZE + 1.5, (topY + 1) * BSIZE + root.Size.Y * 0.5 + 0.5, bz * BSIZE + 1.5)
				m:PivotTo(CFrame.new(dest))
				Remotes.ProjectileAction:FireAllClients("Hit", "EnderPearl", dest)
				return true
			end
		end
	end
	return false
end

local function triggerWardenSonicBoom(m: Model, root: BasePart, target: Player, tRoot: BasePart)
	local chestPos = root.Position + Vector3.new(0, 1.2, 0)
	local targetPos = tRoot.Position + Vector3.new(0, 1.0, 0)
	local delta = targetPos - chestPos
	local dist = delta.Magnitude
	if dist > 20 * BSIZE then return end
	local dir = if dist > 0.01 then delta.Unit else Vector3.zAxis

	-- Visual sonic beam
	local beam = makeProjPart("WardenSonicBoom", Vector3.new(1.2, 1.2, dist), rgb(48, 224, 218), Enum.Material.Neon)
	beam.Transparency = 0.25
	beam.CFrame = CFrame.lookAt(chestPos:Lerp(targetPos, 0.5), targetPos)
	beam.Parent = projFolder
	task.delay(0.35, function()
		if beam.Parent then beam:Destroy() end
	end)

	-- 10 damage bypassing armor/enchantments/shield (SonicBoom.java:80)
	PlayerStats.applyDamage(target, 10.0, true, chestPos, "sonic_boom", { ignoreShield = true })
	local kbRes = tonumber(target:GetAttribute("KnockbackResistance")) or 0
	tRoot.AssemblyLinearVelocity = Vector3.new(dir.X * 2.5 * 18 * (1 - kbRes), 0.5 * 28 * (1 - kbRes), dir.Z * 2.5 * 18 * (1 - kbRes))
end

local function summonEvokerFangs(m: Model, root: BasePart, targetPos: Vector3)
	local dir = Vector3.new(targetPos.X - root.Position.X, 0, targetPos.Z - root.Position.Z)
	local unit = if dir.Magnitude > 0.1 then dir.Unit else root.CFrame.LookVector
	local distBlocks = math.clamp(math.floor(dir.Magnitude / BSIZE), 3, 12)
	for step = 1, distBlocks do
		local delaySec = step * 0.08
		local spawnAt = root.Position + unit * (step * BSIZE)
		task.delay(delaySec, function()
			if not m.Parent then return end
			local fang = makeProjPart("EvokerFangs", Vector3.new(1.5, 2.8, 1.5), rgb(135, 118, 92), Enum.Material.SmoothPlastic)
			fang.CFrame = CFrame.new(spawnAt)
			fang.Parent = projFolder
			task.delay(0.45, function()
				if fang.Parent then fang:Destroy() end
			end)
			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				local pr = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if pr and (pr.Position - spawnAt).Magnitude <= 3.5 then
					PlayerStats.applyDamage(p, 6.0, false, spawnAt, "evoker_fangs")
				end
			end
		end)
	end
end

function MobAIService.stepSpecialHostileAI(
	m: Model,
	kind: string,
	hum: Humanoid,
	root: BasePart,
	baseSpeed: number,
	dmg: number,
	now: number,
	serverNow: number,
	speedScale: number
): boolean
	if kind == "Skeleton" or kind == "Stray" or kind == "Bogged" or kind == "Pillager" then
		hum.WalkSpeed = baseSpeed * speedScale
		local target, tRoot, dist = nearestPlayer(root.Position, 24 * BSIZE)
		if target and tRoot then
			local los = hasLineOfSight(root.Position + Vector3.new(0, 1.4, 0), tRoot.Position + Vector3.new(0, 1.2, 0), m)
			if dist > 11 * BSIZE or not los then
				local safePos = MobAIService.computeSafeMoveTarget(m, root.Position, tRoot.Position)
				hum:MoveTo(safePos)
			elseif dist < 5 * BSIZE then
				local away = root.Position + (root.Position - tRoot.Position).Unit * 6
				hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, away))
			else
				hum:MoveTo(root.Position)
				root.CFrame = CFrame.lookAt(root.Position, Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z))
			end
			if kind == "Pillager" and los and dist <= 16 * BSIZE then
				m:SetAttribute("ChargingCrossbow", now - (mobAttackAt[m] or 0) > 1.2)
			else
				m:SetAttribute("ChargingCrossbow", false)
			end
			if los and dist <= 18 * BSIZE and now - (mobAttackAt[m] or 0) >= 2.1 then
				mobAttackAt[m] = now
				local pKind = if kind == "Stray" then "stray_arrow" elseif kind == "Bogged" then "bogged_arrow" else "arrow"
				local col = if kind == "Stray" then rgb(175, 225, 255) elseif kind == "Bogged" then rgb(125, 196, 86) else rgb(210, 190, 145)
				shootArrowLike(m, root, tRoot.Position, pKind, 96, math.max(3, dmg + 1), col)
			end
		end
		return true

	elseif kind == "Blaze" then
		local target, tRoot, dist = nearestPlayer(root.Position, 32 * BSIZE)
		if target and tRoot and hasLineOfSight(root.Position, tRoot.Position, m) and dist <= 24 * BSIZE then
			local left = blazeBurstLeft[m] or 0
			if left <= 0 and now - (mobAttackAt[m] or 0) >= 4.0 then
				blazeBurstLeft[m] = 3
				blazeNextShotAt[m] = now
				mobAttackAt[m] = now
				m:SetAttribute("BlazeOnFire", true)
			end
			left = blazeBurstLeft[m] or 0
			if left > 0 and now >= (blazeNextShotAt[m] or 0) then
				blazeBurstLeft[m] = left - 1
				blazeNextShotAt[m] = now + 0.3
				local spread = Vector3.new((math.random() - 0.5) * 3, 0.8, (math.random() - 0.5) * 3)
				local fromPos = root.Position + Vector3.new(0, 1.5, 0)
				local dir = (tRoot.Position + spread - fromPos).Unit
				local part = makeProjPart("BlazeFireball", Vector3.one * 0.85, rgb(255, 140, 28), Enum.Material.Neon)
				spawnMobProjectile({
					kind = "blaze_fireball",
					ownerMob = m,
					pos = fromPos + dir * 2.0,
					vel = dir * 68,
					damage = 5.0,
					spawnedAt = now,
					maxAge = 6.0,
					part = part,
				})
				if left - 1 <= 0 then
					m:SetAttribute("BlazeOnFire", false)
				end
			end
		end
		return false -- keep flying movement

	elseif kind == "Ghast" then
		local target, tRoot, dist = nearestPlayer(root.Position, 48 * BSIZE)
		if target and tRoot and dist <= 40 * BSIZE and now - (mobAttackAt[m] or 0) >= 3.6 then
			if hasLineOfSight(root.Position, tRoot.Position, m) then
				mobAttackAt[m] = now
				local fromPos = root.Position + Vector3.new(0, -1.0, 0)
				local dir = (tRoot.Position + Vector3.new(0, 1.0, 0) - fromPos).Unit
				local part = makeProjPart("GhastFireball", Vector3.one * 2.4, rgb(255, 118, 42), Enum.Material.Neon)
				part.CanQuery = true
				part:SetAttribute("DeflectableProjectile", true)
				spawnMobProjectile({
					kind = "ghast_fireball",
					ownerMob = m,
					pos = fromPos + dir * 4.5,
					vel = dir * 44,
					damage = 17.0,
					explodePower = 1.0,
					spawnedAt = now,
					maxAge = 10.0,
					part = part,
				})
			end
		end
		return false -- keep flying movement

	elseif kind == "Witch" then
		hum.WalkSpeed = baseSpeed * speedScale * (if now < (witchDrinkUntil[m] or 0) then 0.5 else 1.0)
		if now >= (witchDrinkUntil[m] or 0) and now - (mobAttackAt[m] or 0) >= 1.5 then
			local inWater = WorldApi.isWaterAtWorldPos(root.Position)
			local onFire = m:GetAttribute("OnFire") == true
			if inWater and (tonumber(m:GetAttribute("Effect_water_breathing")) or 0) < serverNow then
				witchDrinkUntil[m] = now + 1.6
				mobAttackAt[m] = now
				m:SetAttribute("Effect_water_breathing", serverNow + 180)
				return true
			elseif onFire and (tonumber(m:GetAttribute("Effect_fire_resistance")) or 0) < serverNow then
				witchDrinkUntil[m] = now + 1.6
				mobAttackAt[m] = now
				m:SetAttribute("Effect_fire_resistance", serverNow + 180)
				m:SetAttribute("OnFire", false)
				return true
			elseif hum.Health < hum.MaxHealth * 0.55 then
				witchDrinkUntil[m] = now + 1.6
				mobAttackAt[m] = now
				hum.Health = math.min(hum.MaxHealth, hum.Health + 6)
				return true
			end
		end

		local target, tRoot, dist = nearestPlayer(root.Position, 20 * BSIZE)
		if target and tRoot then
			if dist > 10 * BSIZE then
				hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, tRoot.Position))
			else
				hum:MoveTo(root.Position)
			end
			if now >= (witchDrinkUntil[m] or 0) and now - (mobAttackAt[m] or 0) >= 3.0 then
				mobAttackAt[m] = now
				local tChar = target.Character
				local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
				local potId = "harming"
				if dist >= 8 * BSIZE then
					potId = "slowness"
				elseif tHum and tHum.Health >= 8 and (tonumber(target:GetAttribute("Effect_poison")) or 0) < serverNow then
					potId = "poison"
				elseif dist <= 3.5 * BSIZE and (tonumber(target:GetAttribute("Effect_weakness")) or 0) < serverNow then
					potId = "weakness"
				end
				local fromPos = root.Position + Vector3.new(0, 1.5, 0)
				local dir = (tRoot.Position + Vector3.new(0, 2.0, 0) - fromPos).Unit
				local col = if potId == "poison" then rgb(78, 147, 49) elseif potId == "slowness" then rgb(90, 108, 129) else rgb(169, 101, 106)
				local part = makeProjPart("WitchPotion", Vector3.one * 0.9, col, Enum.Material.Glass)
				spawnMobProjectile({
					kind = "witch_potion",
					ownerMob = m,
					potionId = potId,
					pos = fromPos + dir * 1.5,
					vel = dir * 48 + Vector3.new(0, 8, 0),
					damage = 0,
					spawnedAt = now,
					maxAge = 5.0,
					part = part,
				})
			end
		end
		return true

	elseif kind == "Enderman" then
		-- Hurt by water -> teleport away; dodge incoming projectiles
		local inWater = WorldApi.isWaterAtWorldPos(root.Position)
		local needDodge = m:GetAttribute("NeedProjectileTeleport") == true
		if not needDodge and projFolder then
			for _, pChild in ipairs(projFolder:GetChildren()) do
				local pp = if pChild:IsA("BasePart") then pChild.Position elseif pChild:IsA("Model") and pChild.PrimaryPart then pChild.PrimaryPart.Position else nil
				if pp and (pp - root.Position).Magnitude <= 3.5 * BSIZE then
					needDodge = true
					break
				end
			end
		end
		if inWater or needDodge then
			m:SetAttribute("NeedProjectileTeleport", false)
			if inWater then
				hum:TakeDamage(1)
			end
			if now - (endermanTeleportAt[m] or 0) > 0.35 then
				endermanTeleportAt[m] = now
				MobAIService.teleportEndermanRandomly(m, root)
			end
			return true
		end
		local aggroUntil = tonumber(m:GetAttribute("AggroUntil")) or 0
		local hurtTime = tonumber(m:GetAttribute("LastHurtTime")) or 0
		local angry = (serverNow - hurtTime) < 20 or serverNow < aggroUntil
		local target: Player? = nil
		local tRoot: BasePart? = nil
		local dist = 9999
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("GameMode") == "Playing" and not AdminConfig.isVerifiedCreative(p) then
				local ch = p.Character
				local pr = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
				local ph = ch and ch:FindFirstChildOfClass("Humanoid")
				if pr and ph and ph.Health > 0 then
					if isPlayerLookingAtEnderman(p, root) then
						m:SetAttribute("AggroUntil", serverNow + 25)
						angry = true
					end
					local d = (pr.Position - root.Position).Magnitude
					if angry and d < dist then
						dist = d
						target = p
						tRoot = pr
					end
				end
			end
		end
		m:SetAttribute("IsAngry", angry)
		if angry and target and tRoot then
			hum.WalkSpeed = 20 * speedScale
			if dist > 16 * BSIZE and now - (endermanTeleportAt[m] or 0) > 2.5 then
				endermanTeleportAt[m] = now
				local behind = tRoot.Position - tRoot.CFrame.LookVector * 6
				m:PivotTo(CFrame.new(behind + Vector3.new(0, 3, 0)))
			else
				hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, tRoot.Position))
				if dist <= 6.0 and now - (mobAttackAt[m] or 0) >= 0.9 then
					mobAttackAt[m] = now
					PlayerStats.applyDamage(target, dmg, false, root.Position)
				end
			end
		else
			hum.WalkSpeed = baseSpeed * speedScale
			-- Pick up / carry grass/dirt block occasionally
			if now - (endermanBlockAt[m] or 0) > 12 then
				endermanBlockAt[m] = now
				local bx, by, bz = McConstants.studToBlock(root.Position.X, root.Position.Y, root.Position.Z)
				local carried = tonumber(m:GetAttribute("CarriedBlockId")) or 0
				if carried == 0 then
					local below = WorldApi.getBlock(bx, by - 1, bz)
					if below == BlockData.GRASS_BLOCK or below == BlockData.DIRT or below == BlockData.SAND then
						m:SetAttribute("CarriedBlockId", below)
						WorldApi.setBlock(bx, by - 1, bz, BlockData.AIR)
					end
				elseif WorldApi.getBlock(bx, by, bz) == 0 and WorldApi.getBlock(bx, by - 1, bz) ~= 0 then
					WorldApi.setBlock(bx, by, bz, carried)
					m:SetAttribute("CarriedBlockId", 0)
				end
			end
			return false -- let standard wander run
		end
		return true

	elseif kind == "Breeze" then
		hum.WalkSpeed = baseSpeed * speedScale
		local target, tRoot, dist = nearestPlayer(root.Position, 24 * BSIZE)
		if target and tRoot then
			if now - (breezeJumpAt[m] or 0) >= 2.2 then
				breezeJumpAt[m] = now
				local toP = Vector3.new(tRoot.Position.X - root.Position.X, 0, tRoot.Position.Z - root.Position.Z)
				local jumpDir = if toP.Magnitude > 0.1 then toP.Unit else root.CFrame.LookVector
				local strafe = if math.random() < 0.5 then jumpDir else Vector3.new(-jumpDir.Z, 0, jumpDir.X)
				root.AssemblyLinearVelocity = strafe * 26 + Vector3.new(0, 38, 0)
			end
			hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, tRoot.Position))
			if dist <= 20 * BSIZE and now - (mobAttackAt[m] or 0) >= 2.0 then
				mobAttackAt[m] = now
				local fromPos = root.Position + Vector3.new(0, 1.2, 0)
				local dir = (tRoot.Position + Vector3.new(0, 1.0, 0) - fromPos).Unit
				local part = makeProjPart("BreezeWindCharge", Vector3.one * 1.1, rgb(210, 224, 255), Enum.Material.Neon)
				part.Shape = Enum.PartType.Ball
				spawnMobProjectile({
					kind = "wind_charge",
					ownerMob = m,
					pos = fromPos + dir * 2.0,
					vel = dir * 72,
					damage = 2.0,
					spawnedAt = now,
					maxAge = 4.0,
					part = part,
				})
			end
		end
		return true

	elseif kind == "Shulker" then
		hum.WalkSpeed = 0
		local target, tRoot, dist = nearestPlayer(root.Position, 16 * BSIZE)
		local isOpen = m:GetAttribute("ShulkerClosed") == false
		if isOpen and (not target or now >= (shulkerOpenUntil[m] or 0)) then
			shulkerOpenUntil[m] = nil
			m:SetAttribute("ShulkerClosed", true)
			m:SetAttribute("Armor", 20)
			isOpen = false
		elseif not isOpen and target and now >= (shulkerNextToggle[m] or 0) then
			shulkerOpenUntil[m] = now + 2.2
			shulkerNextToggle[m] = now + 4.2 + math.random() * 2.0
			m:SetAttribute("ShulkerClosed", false)
			m:SetAttribute("Armor", 0)
			isOpen = true
		elseif not target and m:GetAttribute("ShulkerClosed") ~= true then
			m:SetAttribute("ShulkerClosed", true)
			m:SetAttribute("Armor", 20)
		end
		if target and tRoot and isOpen and dist <= 16 * BSIZE and now - (mobAttackAt[m] or 0) >= 2.0 then
			mobAttackAt[m] = now
			local fromPos = root.Position + Vector3.new(0, 1.8, 0)
			local dir = (tRoot.Position - fromPos).Unit
			local part = makeProjPart("ShulkerBullet", Vector3.one * 0.9, rgb(235, 225, 195), Enum.Material.Neon)
			spawnMobProjectile({
				kind = "shulker_bullet",
				ownerMob = m,
				pos = fromPos + dir * 2.0,
				vel = dir * 18,
				damage = 4.0,
				spawnedAt = now,
				maxAge = 12.0,
				part = part,
				homingTarget = target.Character,
			})
		end
		return true

	elseif kind == "Warden" then
		local angerMap = wardenAnger[m]
		if not angerMap then
			angerMap = {}
			wardenAnger[m] = angerMap
		end
		-- Decay & vibration sensing
		local doDecay = now - (wardenDecayAt[m] or 0) >= 1.0
		if doDecay then wardenDecayAt[m] = now end
		local hurtAttUser = tonumber(m:GetAttribute("LastAttackerUserId")) or 0

		local bestP: Player? = nil
		local bestAnger = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("GameMode") == "Playing" and not AdminConfig.isVerifiedCreative(p) then
				local char = p.Character
				local pr = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local ph = char and char:FindFirstChildOfClass("Humanoid")
				if pr and ph and ph.Health > 0 then
					local d = (pr.Position - root.Position).Magnitude
					local cur = angerMap[p] or 0
					if doDecay and cur > 0 then
						cur = math.max(0, cur - 1)
					end
					if hurtAttUser == p.UserId and (serverNow - (tonumber(m:GetAttribute("LastHurtTime")) or 0)) < 0.25 then
						cur = math.min(150, cur + 35)
					elseif d <= 16 * BSIZE then
						local spd = pr.AssemblyLinearVelocity.Magnitude
						if spd > 14 or p:GetAttribute("Sprinting") == true then
							cur = math.min(150, cur + 3)
						elseif spd > 5 and p:GetAttribute("Sneaking") ~= true then
							cur = math.min(150, cur + 1)
						end
					end
					angerMap[p] = cur
					if cur > bestAnger then
						bestAnger = cur
						bestP = p
					end
				end
			else
				angerMap[p] = nil
			end
		end
		m:SetAttribute("Anger", bestAnger)

		if bestP and bestAnger >= 80 then
			local tChar = bestP.Character
			local tRoot = tChar and tChar:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tRoot then
				local dist = (tRoot.Position - root.Position).Magnitude
				hum.WalkSpeed = (if dist < 18 then 16 else baseSpeed) * speedScale
				hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, tRoot.Position))
				if dist <= 6.5 and now - (mobAttackAt[m] or 0) >= 1.2 then
					mobAttackAt[m] = now
					PlayerStats.applyDamage(bestP, math.max(15, dmg), false, root.Position)
				elseif dist <= 20 * BSIZE and dist > 5.0 then
					local chargeAt = wardenSonicChargeAt[m]
					if chargeAt then
						if now >= chargeAt then
							wardenSonicChargeAt[m] = nil
							mobAttackAt[m] = now
							triggerWardenSonicBoom(m, root, bestP, tRoot)
						end
					elseif now - (mobAttackAt[m] or 0) >= 2.5 then
						wardenSonicChargeAt[m] = now + 1.5
						wardenSonicTarget[m] = bestP
						m:SetAttribute("SonicCharging", true)
					end
				end
				return true
			end
		end
		m:SetAttribute("SonicCharging", false)
		return false -- fall back to wander

	elseif kind == "Evoker" then
		hum.WalkSpeed = baseSpeed * speedScale
		local target, tRoot, dist = nearestPlayer(root.Position, 24 * BSIZE)
		if target and tRoot then
			if dist < 8 * BSIZE then
				local away = root.Position + (root.Position - tRoot.Position).Unit * 8
				hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, away))
			else
				hum:MoveTo(root.Position)
			end
			if now - (evokerSpellAt[m] or 0) >= 4.2 then
				evokerSpellAt[m] = now
				local toggle = (evokerSpellToggle[m] or 0) + 1
				evokerSpellToggle[m] = toggle
				if toggle % 2 == 1 or dist <= 7 * BSIZE then
					m:SetAttribute("EvokerSpell", "fangs")
					summonEvokerFangs(m, root, tRoot.Position)
				else
					m:SetAttribute("EvokerSpell", "summon_vex")
					local vexCount = 0
					local mobsFolder = workspace:FindFirstChild("Mobs")
					if mobsFolder then
						for _, child in ipairs(mobsFolder:GetChildren()) do
							if child:GetAttribute("MobKind") == "Vex" then
								local vr = child:FindFirstChild("HumanoidRootPart") :: BasePart?
								if vr and (vr.Position - root.Position).Magnitude <= 20 * BSIZE then
									vexCount += 1
								end
							end
						end
					end
					if vexCount < 3 and spawnMobCallback then
						for _ = 1, 2 do
							spawnMobCallback("Vex", root.Position + Vector3.new((math.random() - 0.5) * 6, 4, (math.random() - 0.5) * 6))
						end
					end
				end
			end
		end
		return true

	elseif kind == "Guardian" or kind == "ElderGuardian" then
		local isElder = kind == "ElderGuardian"
		if isElder and now - (elderFatigueAt[m] or 0) >= 15.0 then
			elderFatigueAt[m] = now
			for _, p in ipairs(Players:GetPlayers()) do
				if p:GetAttribute("GameMode") == "Playing" then
					local pr = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if pr and (pr.Position - root.Position).Magnitude <= 50 * BSIZE then
						local exp = serverNow + 300.0
						p:SetAttribute("Effect_mining_fatigue", exp)
						p:SetAttribute("Effect_mining_fatigue_amp", 2)
						if p.Character then
							p.Character:SetAttribute("Effect_mining_fatigue", exp)
							p.Character:SetAttribute("Effect_mining_fatigue_amp", 2)
						end
					end
				end
			end
		end

		local target, tRoot, dist = nearestPlayer(root.Position, 16 * BSIZE)
		if target and tRoot and hasLineOfSight(root.Position, tRoot.Position, m) then
			if guardianBeamTarget[m] ~= target then
				guardianBeamTarget[m] = target
				guardianBeamStart[m] = now
			end
			local elapsed = now - (guardianBeamStart[m] or now)
			local chargeTime = if isElder then 3.0 else 3.5
			local beam = guardianBeamPart[m]
			if not beam or not beam.Parent then
				beam = makeProjPart("GuardianLaser", Vector3.new(0.25, 0.25, 1), rgb(165, 90, 255), Enum.Material.Neon)
				beam.Parent = projFolder
				guardianBeamPart[m] = beam
			end
			local fromP = root.Position
			local toP = tRoot.Position + Vector3.new(0, 1.0, 0)
			local len = math.max(0.5, (toP - fromP).Magnitude)
			beam.Size = Vector3.new(0.28, 0.28, len)
			beam.CFrame = CFrame.lookAt(fromP:Lerp(toP, 0.5), toP)
			local tRatio = math.clamp(elapsed / chargeTime, 0, 1)
			beam.Color = rgb(160 + math.floor(95 * tRatio), 70 + math.floor(155 * tRatio), 240 - math.floor(180 * tRatio))
			if elapsed >= chargeTime then
				guardianBeamStart[m] = now
				PlayerStats.applyDamage(target, if isElder then 8.0 else 6.0, false, fromP, "magic")
			end
		else
			guardianBeamTarget[m] = nil
			local beam = guardianBeamPart[m]
			if beam and beam.Parent then
				beam:Destroy()
				guardianBeamPart[m] = nil
			end
		end
		hum.WalkSpeed = baseSpeed * speedScale
		return true
	end

	return false
end

-- 2b) Boss State Machines (EnderDragon & Wither)
local function findNearestEndCrystalPos(origin: Vector3): (Vector3?, Instance?)
	local bestPos: Vector3? = nil
	local bestInst: Instance? = nil
	local bestDist = 48 * BSIZE
	local ecFolder = workspace:FindFirstChild("EndCrystals")
	if ecFolder then
		for _, child in ipairs(ecFolder:GetChildren()) do
			local p = if child:IsA("BasePart") then child.Position elseif child:IsA("Model") and child.PrimaryPart then child.PrimaryPart.Position else nil
			if p and (p - origin).Magnitude < bestDist then
				bestDist = (p - origin).Magnitude
				bestPos = p
				bestInst = child
			end
		end
	end
	return bestPos, bestInst
end

local function updateBossBar(kind: string, title: string, hp: number, maxHp: number, active: boolean, extraAttr: string?, extraVal: any?)
	local prefix = "BossBar_" .. kind .. "_"
	workspace:SetAttribute(prefix .. "Title", title)
	workspace:SetAttribute(prefix .. "Health", math.max(0, hp))
	workspace:SetAttribute(prefix .. "MaxHealth", maxHp)
	workspace:SetAttribute(prefix .. "Active", active)
	if extraAttr then
		workspace:SetAttribute(prefix .. extraAttr, extraVal)
	end
end

function MobAIService.stepBossAI(
	m: Model,
	kind: string,
	hum: Humanoid,
	root: BasePart,
	flyVel: LinearVelocity?,
	baseSpeed: number,
	now: number,
	serverNow: number
): boolean
	if kind == "EnderDragon" then
		local phase = dragonPhase[m] or "circling"
		if not dragonPhase[m] then
			dragonPhase[m] = "circling"
			dragonPhaseUntil[m] = now + 8.0
			dragonOrbitAngle[m] = math.random() * math.pi * 2
		end

		if now >= (dragonPhaseUntil[m] or 0) then
			if phase == "circling" then
				phase = "charging"
				dragonPhaseUntil[m] = now + 4.5
			elseif phase == "charging" then
				phase = "perching"
				dragonPhaseUntil[m] = now + 5.5
			else
				phase = "circling"
				dragonPhaseUntil[m] = now + 9.0
			end
			dragonPhase[m] = phase
		end
		m:SetAttribute("DragonPhase", phase)

		-- Heal from nearest EndCrystal
		if now - (dragonCrystalHealAt[m] or 0) >= 0.5 then
			dragonCrystalHealAt[m] = now
			local cPos = findNearestEndCrystalPos(root.Position)
			if cPos then
				hum.Health = math.min(hum.MaxHealth, hum.Health + 1.0)
				m:SetAttribute("HealingCrystalPos", cPos)
			else
				m:SetAttribute("HealingCrystalPos", nil)
			end
		end

		local anchor = m:GetAttribute("ArenaAnchor")
		local center = if typeof(anchor) == "Vector3" then anchor else Vector3.new(0, math.max(root.Position.Y, 60), 0)
		if not anchor then
			m:SetAttribute("ArenaAnchor", center)
		end

		local target, tRoot, dist = nearestPlayer(root.Position, 64 * BSIZE)
		local goal = center
		if phase == "circling" then
			local ang = (dragonOrbitAngle[m] or 0) + 0.08
			dragonOrbitAngle[m] = ang
			goal = center + Vector3.new(math.cos(ang) * 42, 22, math.sin(ang) * 42)
		elseif phase == "charging" and target and tRoot then
			goal = tRoot.Position + Vector3.new(0, 2, 0)
			if dist <= 10.0 and now - (mobAttackAt[m] or 0) >= 1.0 then
				mobAttackAt[m] = now
				PlayerStats.applyDamage(target, 10.0, false, root.Position, "dragon_charge")
			end
		elseif phase == "perching" then
			local floorY = WorldApi.getHighestSolidY(math.floor(center.X / BSIZE), math.floor(center.Z / BSIZE)) * BSIZE + 5
			goal = Vector3.new(center.X, math.max(floorY, center.Y - 12), center.Z)
			if now - (dragonBreathAt[m] or 0) >= 0.8 then
				dragonBreathAt[m] = now
				local breathPos = root.Position + root.CFrame.LookVector * 8 - Vector3.new(0, 2, 0)
				local breathPart = makeProjPart("DragonBreathCloud", Vector3.new(12, 1.2, 12), rgb(196, 56, 224), Enum.Material.Neon)
				breathPart.Shape = Enum.PartType.Cylinder
				breathPart.CFrame = CFrame.new(breathPos) * CFrame.Angles(0, 0, math.pi * 0.5)
				breathPart.Transparency = 0.55
				breathPart.Parent = projFolder
				task.delay(2.5, function()
					if breathPart.Parent then breathPart:Destroy() end
				end)
				for _, p in ipairs(Players:GetPlayers()) do
					local pr = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if pr and (pr.Position - breathPos).Magnitude <= 9.0 then
						PlayerStats.applyDamage(p, 3.0, false, breathPos, "dragon_breath")
					end
				end
			end
		end

		if flyVel then
			hum.PlatformStand = true
			flyVel.Enabled = true
			local antiGrav = root:FindFirstChild("FlyAntiGravity") :: VectorForce?
			if antiGrav then
				antiGrav.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity, 0)
			end
			local diff = goal - root.Position
			local spd = if phase == "charging" then baseSpeed * 1.6 elseif phase == "perching" then baseSpeed * 0.7 else baseSpeed
			flyVel.VectorVelocity = if diff.Magnitude > 1.5 then diff.Unit * spd else Vector3.zero
			local flyAlign = root:FindFirstChild("FlyAlign") :: AlignOrientation?
			local flat = Vector3.new(diff.X, 0, diff.Z)
			if flyAlign and flat.Magnitude > 0.2 then
				flyAlign.CFrame = CFrame.lookAt(Vector3.zero, flat.Unit)
			end
		end

		updateBossBar("EnderDragon", "Ender Dragon", hum.Health, hum.MaxHealth, hum.Health > 0, "Phase", phase)
		return true

	elseif kind == "Wither" then
		-- Regen 1 HP/s (WitherBoss.java:341)
		if now - (witherRegenAt[m] or 0) >= 1.0 then
			witherRegenAt[m] = now
			hum.Health = math.min(hum.MaxHealth, hum.Health + 1.0)
		end

		local armored = hum.Health <= hum.MaxHealth * 0.5
		m:SetAttribute("WitherArmor", armored)

		local target, tRoot, dist = nearestPlayer(root.Position, 48 * BSIZE)
		if target and tRoot and now - (mobAttackAt[m] or 0) >= 1.6 then
			mobAttackAt[m] = now
			local fromPos = root.Position + Vector3.new(0, 2.2, 0)
			local dir = (tRoot.Position + Vector3.new(0, 1.0, 0) - fromPos).Unit
			local isBlue = math.random() < 0.08
			local part = makeProjPart("WitherSkull", Vector3.one * 1.4, if isBlue then rgb(76, 152, 240) else rgb(36, 36, 44), Enum.Material.Neon)
			spawnMobProjectile({
				kind = "wither_skull",
				ownerMob = m,
				pos = fromPos + dir * 2.5,
				vel = dir * (if isBlue then 46 else 68),
				damage = 8.0,
				explodePower = 1.0,
				spawnedAt = now,
				maxAge = 8.0,
				part = part,
			})
		end

		if flyVel then
			hum.PlatformStand = true
			flyVel.Enabled = true
			local antiGrav = root:FindFirstChild("FlyAntiGravity") :: VectorForce?
			if antiGrav then
				antiGrav.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity, 0)
			end
			if target and tRoot then
				local hoverGoal = tRoot.Position + Vector3.new(0, if armored then 8 else 14, 0)
				local diff = hoverGoal - root.Position
				local keepDist = if armored then 4.5 * BSIZE else 8 * BSIZE
				flyVel.VectorVelocity = if dist > keepDist then diff.Unit * baseSpeed else Vector3.new(0, math.sin(now * 2) * 3, 0)
				local flyAlign = root:FindFirstChild("FlyAlign") :: AlignOrientation?
				local flat = Vector3.new(diff.X, 0, diff.Z)
				if flyAlign and flat.Magnitude > 0.2 then
					flyAlign.CFrame = CFrame.lookAt(Vector3.zero, flat.Unit)
				end
			end
		end

		updateBossBar("Wither", "Wither", hum.Health, hum.MaxHealth, hum.Health > 0, "Armor", armored)
		return true
	end

	return false
end

function MobAIService.onBossDied(kind: string, pos: Vector3)
	if kind == "Wither" then
		updateBossBar("Wither", "Wither", 0, 300, false, "Armor", false)
		ServerInventory.spawnDrop(pos, ID_NETHER_STAR, 1)
		ServerInventory.spawnXpOrb(pos, 50)
	elseif kind == "EnderDragon" then
		updateBossBar("EnderDragon", "Ender Dragon", 0, 200, false, "Phase", "dead")
		ServerInventory.spawnXpOrb(pos, 500)
		for _, p in Players:GetPlayers() do
			local pDim = WorldApi.getPlayerDimension and WorldApi.getPlayerDimension(p)
			local char = p.Character
			local root = char and char.PrimaryPart
			if pDim == "the_end" or (root and (root.Position - pos).Magnitude <= 500) then
				AchievementsService.recordProgress(p, "free_the_end", 1)
			end
		end
	end
end

-- 2c) Passive Interactions: Breeding, Taming, Shearing, Milking, Riding, Trading, Bartering
local BREED_FOOD_BY_KIND: { [string]: { [number]: boolean } } = {
	Cow = { [ID_WHEAT] = true },
	Mooshroom = { [ID_WHEAT] = true },
	Sheep = { [ID_WHEAT] = true },
	Goat = { [ID_WHEAT] = true },
	Pig = { [ID_CARROT] = true, [ID_POTATO] = true, [ID_BEETROOT] = true },
	Chicken = { [ID_WHEAT_SEEDS] = true },
	Wolf = { [itemId("beef", 211)] = true, [itemId("cooked_beef", 212)] = true, [itemId("porkchop", 213)] = true, [itemId("cooked_porkchop", 214)] = true, [itemId("rotten_flesh", 216)] = true },
	Cat = { [ID_COD] = true, [ID_SALMON] = true },
	Ocelot = { [ID_COD] = true, [ID_SALMON] = true },
	Horse = { [ID_GOLDEN_APPLE] = true, [ID_GOLDEN_CARROT] = true },
	Donkey = { [ID_GOLDEN_APPLE] = true, [ID_GOLDEN_CARROT] = true },
	Rabbit = { [ID_CARROT] = true, [ID_GOLDEN_CARROT] = true },
	Fox = { [ID_SWEET_BERRIES] = true },
	Camel = { [itemId("cactus", CACTUS_ID)] = true },
}

local VILLAGER_OFFERS = {
	{ costId = ID_EMERALD, costCount = 1, rewardId = ID_BREAD, rewardCount = 6, xp = 2 },
	{ costId = ID_EMERALD, costCount = 1, rewardId = ID_ARROW, rewardCount = 16, xp = 2 },
	{ costId = ID_EMERALD, costCount = 3, rewardId = ID_GOLDEN_CARROT, rewardCount = 3, xp = 4 },
	{ costId = ID_EMERALD, costCount = 5, rewardId = itemId("shield", 3273), rewardCount = 1, xp = 5 },
}

local PIGLIN_BARTER_POOL: { { id: number, min: number, max: number, w: number } } = {
	{ id = ID_ENDER_PEARL, min = 2, max = 4, w = 10 },
	{ id = ID_OBSIDIAN, min = 1, max = 1, w = 20 },
	{ id = ID_CRYING_OBSIDIAN, min = 1, max = 3, w = 20 },
	{ id = ID_FIRE_CHARGE, min = 1, max = 1, w = 20 },
	{ id = ID_QUARTZ, min = 5, max = 12, w = 20 },
	{ id = ID_GLOWSTONE_DUST, min = 5, max = 12, w = 20 },
	{ id = ID_MAGMA_CREAM, min = 2, max = 6, w = 20 },
	{ id = ID_SPECTRAL_ARROW, min = 6, max = 12, w = 20 },
	{ id = ID_STRING, min = 3, max = 9, w = 20 },
	{ id = ID_LEATHER, min = 2, max = 4, w = 20 },
}

local function rollBarterDrop(): (number, number)
	local totalW = 0
	for _, entry in ipairs(PIGLIN_BARTER_POOL) do
		totalW += entry.w
	end
	local roll = math.random() * totalW
	local acc = 0
	for _, entry in ipairs(PIGLIN_BARTER_POOL) do
		acc += entry.w
		if roll <= acc then
			return entry.id, math.random(entry.min, entry.max)
		end
	end
	return ID_ENDER_PEARL, 2
end

local function makeBabyMob(parentA: Model, pos: Vector3)
	if not spawnMobCallback then return end
	local kindAttr = parentA:GetAttribute("MobKind")
	local kind = if type(kindAttr) == "string" then kindAttr else nil
	if not kind then return end
	local baby = spawnMobCallback(kind, pos)
	if not baby then return end
	baby:SetAttribute("IsBaby", true)
	baby:SetAttribute("BabyUntil", workspace:GetServerTimeNow() + 1200.0)
	local origScale = tonumber(baby:GetAttribute("Scale")) or 1.0
	baby:SetAttribute("Scale", origScale * 0.5)
	for _, desc in ipairs(baby:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Size *= 0.5
		end
	end
	local hum = baby:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.HipHeight *= 0.5
	end
end

local function findLovePartner(mobModel: Model, kind: string, now: number): Model?
	local mobsFolder = workspace:FindFirstChild("Mobs")
	local root = mobModel.PrimaryPart or mobModel:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not mobsFolder or not root then return nil end
	for _, other in ipairs(mobsFolder:GetChildren()) do
		if other:IsA("Model") and other ~= mobModel and other:GetAttribute("MobKind") == kind then
			if (tonumber(other:GetAttribute("LoveUntil")) or 0) > now and other:GetAttribute("IsBaby") ~= true then
				local oRoot = other.PrimaryPart or other:FindFirstChild("HumanoidRootPart") :: BasePart?
				if oRoot and (oRoot.Position - root.Position).Magnitude <= 8 * BSIZE then
					return other
				end
			end
		end
	end
	return nil
end

local function giveOrDropItem(player: Player, pos: Vector3, id: number, count: number)
	if ServerInventory.canFit(player, id, count) then
		ServerInventory.giveItem(player, id, count)
	else
		ServerInventory.spawnDrop(pos, id, count)
	end
end

local function consumeHeldOrSelected(player: Player, state: any, isCreative: boolean)
	if not isCreative and state then
		ServerInventory.consumeSlot(player, state.selected, 1)
	end
end

local function mountPlayerOnMob(player: Player, mobModel: Model, root: BasePart)
	local char = player.Character
	local pRoot = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not pRoot then return end
	local currentRider = tonumber(mobModel:GetAttribute("RiderUserId")) or 0
	if currentRider == player.UserId then
		mobModel:SetAttribute("RiderUserId", 0)
		player:SetAttribute("RidingMob", "")
		local oldWeld = root:FindFirstChild("MobRiderWeld")
		if oldWeld then oldWeld:Destroy() end
		return
	elseif currentRider ~= 0 then
		return
	end
	mobModel:SetAttribute("RiderUserId", player.UserId)
	player:SetAttribute("RidingMob", mobModel.Name)
	local existing = root:FindFirstChild("MobRiderWeld")
	if existing then existing:Destroy() end
	pRoot.CFrame = root.CFrame * CFrame.new(0, root.Size.Y * 0.5 + 2.2, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Name = "MobRiderWeld"
	weld.Part0 = root
	weld.Part1 = pRoot
	weld.Parent = root
end

function MobAIService.interactWithMob(player: Player, mobModel: Model): (boolean, string?)
	if not mobModel.Parent then
		return false, "invalid_mob"
	end
	local root, hum = getMobRootAndHum(mobModel)
	if not (root and hum) or hum.Health <= 0 then
		return false, "dead"
	end

	local kindAttr = mobModel:GetAttribute("MobKind")
	local kind = if type(kindAttr) == "string" then kindAttr else ""
	local now = workspace:GetServerTimeNow()
	local isCreative = AdminConfig.isVerifiedCreative(player)
	local state = ServerInventory.getState(player)
	local held = if state then state.slots[state.selected] else nil
	local heldId = if held then held.itemId else 0

	-- 1. Shearing Sheep with Shears (1..3 wool drops)
	if kind == "Sheep" and heldId == ID_SHEARS then
		if mobModel:GetAttribute("Sheared") ~= true and mobModel:GetAttribute("IsBaby") ~= true then
			mobModel:SetAttribute("Sheared", true)
			local woolId = tonumber(mobModel:GetAttribute("WoolItemId")) or ID_WHITE_WOOL
			ServerInventory.spawnDrop(root.Position + Vector3.new(0, 1.5, 0), woolId, math.random(1, 3))
			if not isCreative and state then
				ServerInventory.damageTool(player, state.selected, 1)
			end
			return true, "sheared"
		end
	end

	-- 2. Milking Cow/Goat (bucket -> milk_bucket) & Mooshroom (bowl -> mushroom_stew)
	if (kind == "Cow" or kind == "Goat" or kind == "Mooshroom") and heldId == ID_BUCKET then
		if mobModel:GetAttribute("IsBaby") ~= true then
			consumeHeldOrSelected(player, state, isCreative)
			giveOrDropItem(player, root.Position, ID_MILK_BUCKET, 1)
			return true, "milked"
		end
	end
	if kind == "Mooshroom" and heldId == ID_BOWL then
		if mobModel:GetAttribute("IsBaby") ~= true then
			consumeHeldOrSelected(player, state, isCreative)
			giveOrDropItem(player, root.Position, ID_MUSHROOM_STEW, 1)
			return true, "mushroom_stew"
		end
	end

	-- 3. Taming Wolf (Bone), Cat (Cod/Salmon), Horse/Camel/Llama
	if kind == "Wolf" and heldId == ID_BONE and mobModel:GetAttribute("Tamed") ~= true then
		consumeHeldOrSelected(player, state, isCreative)
		if math.random(1, 3) == 1 then
			mobModel:SetAttribute("Tamed", true)
			mobModel:SetAttribute("OwnerUserId", player.UserId)
			mobModel:SetAttribute("IsSitting", true)
			hum.MaxHealth = 20
			hum.Health = 20
			return true, "tamed"
		end
		return true, "tame_attempt"
	end
	if kind == "Cat" and (heldId == ID_COD or heldId == ID_SALMON) and mobModel:GetAttribute("Tamed") ~= true then
		consumeHeldOrSelected(player, state, isCreative)
		if math.random(1, 3) == 1 then
			mobModel:SetAttribute("Tamed", true)
			mobModel:SetAttribute("OwnerUserId", player.UserId)
			mobModel:SetAttribute("IsSitting", true)
			return true, "tamed"
		end
		return true, "tame_attempt"
	end
	if (kind == "Horse" or kind == "Camel" or kind == "Llama" or kind == "Donkey" or kind == "Mule") and mobModel:GetAttribute("Tamed") ~= true then
		local isHorseFood = heldId == ID_WHEAT or heldId == ID_SUGAR or heldId == ID_APPLE or heldId == ID_GOLDEN_CARROT or heldId == ID_GOLDEN_APPLE
		if isHorseFood then
			consumeHeldOrSelected(player, state, isCreative)
			local temper = (tonumber(mobModel:GetAttribute("Temper")) or 0) + 35
			mobModel:SetAttribute("Temper", temper)
			if temper >= 100 then
				mobModel:SetAttribute("Tamed", true)
				mobModel:SetAttribute("OwnerUserId", player.UserId)
				return true, "tamed"
			end
			return true, "temper_up"
		elseif heldId == 0 then
			local temper = (tonumber(mobModel:GetAttribute("Temper")) or 0) + 50
			mobModel:SetAttribute("Temper", temper)
			if temper >= 100 then
				mobModel:SetAttribute("Tamed", true)
				mobModel:SetAttribute("OwnerUserId", player.UserId)
				return true, "tamed"
			end
			mountPlayerOnMob(player, mobModel, root)
			return true, "tame_mount"
		end
	end

	-- 4. Breeding with favorite food
	local favMap = BREED_FOOD_BY_KIND[kind]
	if favMap and favMap[heldId] then
		local tamedRequired = (kind == "Wolf" or kind == "Cat" or kind == "Horse" or kind == "Donkey")
		if (not tamedRequired or mobModel:GetAttribute("Tamed") == true)
			and mobModel:GetAttribute("IsBaby") ~= true
			and now >= (tonumber(mobModel:GetAttribute("BreedCooldownUntil")) or 0)
			and now >= (tonumber(mobModel:GetAttribute("LoveUntil")) or 0)
		then
			-- Heal tamed wolf before breeding if hurt
			if kind == "Wolf" and hum.Health < hum.MaxHealth then
				consumeHeldOrSelected(player, state, isCreative)
				hum.Health = math.min(hum.MaxHealth, hum.Health + 4)
				return true, "healed"
			end
			consumeHeldOrSelected(player, state, isCreative)
			mobModel:SetAttribute("LoveUntil", now + 30.0)
			local partner = findLovePartner(mobModel, kind, now)
			if partner then
				mobModel:SetAttribute("LoveUntil", 0)
				partner:SetAttribute("LoveUntil", 0)
				mobModel:SetAttribute("BreedCooldownUntil", now + 300.0)
				partner:SetAttribute("BreedCooldownUntil", now + 300.0)
				makeBabyMob(mobModel, root.Position + Vector3.new(1.5, 0, 1.5))
				ServerInventory.spawnXpOrb(root.Position, math.random(1, 7))
				return true, "bred"
			end
			return true, "in_love"
		end
	end

	-- 5. Saddle & Riding (Pig / Horse / Strider / Camel / Donkey / Mule)
	local rideable = kind == "Pig" or kind == "Horse" or kind == "Strider" or kind == "Camel" or kind == "Donkey" or kind == "Mule"
	if rideable and heldId == ID_SADDLE and mobModel:GetAttribute("Saddled") ~= true then
		local needsTame = kind == "Horse" or kind == "Camel" or kind == "Donkey" or kind == "Mule"
		if (not needsTame or mobModel:GetAttribute("Tamed") == true) and mobModel:GetAttribute("IsBaby") ~= true then
			consumeHeldOrSelected(player, state, isCreative)
			mobModel:SetAttribute("Saddled", true)
			return true, "saddled"
		end
	end
	if rideable and mobModel:GetAttribute("Saddled") == true then
		mountPlayerOnMob(player, mobModel, root)
		return true, "mounted"
	end

	-- 6. Sitting toggle for owned Wolf/Cat
	if (kind == "Wolf" or kind == "Cat") and mobModel:GetAttribute("Tamed") == true
		and tonumber(mobModel:GetAttribute("OwnerUserId")) == player.UserId
	then
		local sitting = mobModel:GetAttribute("IsSitting") == true
		mobModel:SetAttribute("IsSitting", not sitting)
		return true, if not sitting then "sitting" else "following"
	end

	-- 7. Villager / Wandering Trader Merchant GUI & Piglin Bartering (Gold Ingot)
	if (kind == "Villager" or kind == "WanderingTrader") and mobModel:GetAttribute("IsBaby") ~= true then
		if openMerchantFn ~= nil then
			openMerchantFn(player, mobModel)
			return true, "merchant_opened"
		end
		local offerIdx = ((tonumber(mobModel:GetAttribute("TradeIndex")) or 0) % #VILLAGER_OFFERS) + 1
		local offer = VILLAGER_OFFERS[offerIdx]
		if heldId == ID_EMERALD and (isCreative or (held and held.count >= offer.costCount)) then
			if not isCreative and state then
				ServerInventory.consumeSlot(player, state.selected, offer.costCount)
			end
			giveOrDropItem(player, root.Position, offer.rewardId, offer.rewardCount)
			ServerInventory.spawnXpOrb(root.Position, offer.xp)
			mobModel:SetAttribute("VillagerXp", (tonumber(mobModel:GetAttribute("VillagerXp")) or 0) + offer.xp)
			return true, "traded"
		else
			mobModel:SetAttribute("TradeIndex", offerIdx)
			return true, "offer_cycled"
		end
	end

	if kind == "Piglin" and heldId == ID_GOLD_INGOT and mobModel:GetAttribute("IsBaby") ~= true then
		consumeHeldOrSelected(player, state, isCreative)
		mobModel:SetAttribute("AdmiringUntil", now + 4.0)
		local dropId, dropCount = rollBarterDrop()
		ServerInventory.spawnDrop(root.Position + root.CFrame.LookVector * 3 + Vector3.new(0, 1.5, 0), dropId, dropCount)
		return true, "bartered"
	end

	return false, "no_action"
end

-- Tamed Pet & Rider & Passive Regrowth / Status Ticks
function MobAIService.stepTamedOrSpecialPassive(m: Model, kind: string, hum: Humanoid, root: BasePart, baseSpeed: number, now: number, serverNow: number, speedScale: number): boolean
	-- Baby grow-up check
	if m:GetAttribute("IsBaby") == true then
		local untilGrow = tonumber(m:GetAttribute("BabyUntil")) or 0
		if untilGrow > 0 and serverNow >= untilGrow then
			m:SetAttribute("IsBaby", false)
		end
	end

	-- Sheep wool regrowth when eating grass block
	if kind == "Sheep" and m:GetAttribute("Sheared") == true and math.random() < 0.008 then
		local bx, by, bz = McConstants.studToBlock(root.Position.X, root.Position.Y, root.Position.Z)
		if WorldApi.getBlock(bx, by - 1, bz) == BlockData.GRASS_BLOCK then
			WorldApi.setBlock(bx, by - 1, bz, BlockData.DIRT)
			m:SetAttribute("Sheared", false)
		end
	end

	-- Mounted Rider control
	local riderId = tonumber(m:GetAttribute("RiderUserId")) or 0
	if riderId ~= 0 then
		local rider = Players:GetPlayerByUserId(riderId)
		local rChar = rider and rider.Character
		local rHum = rChar and rChar:FindFirstChildOfClass("Humanoid")
		local rRoot = rChar and rChar:FindFirstChild("HumanoidRootPart") :: BasePart?
		if rider and rRoot and rHum and rHum.Health > 0 then
			hum.WalkSpeed = math.max(baseSpeed, 14) * speedScale
			if rHum.MoveDirection.Magnitude > 0.05 then
				local targetPos = root.Position + rHum.MoveDirection * 8
				hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, targetPos, { canWalkLava = kind == "Strider" }))
			else
				hum:MoveTo(root.Position)
			end
			if rHum.Jump then
				hum.Jump = true
			end
			return true
		else
			m:SetAttribute("RiderUserId", 0)
			local oldWeld = root:FindFirstChild("MobRiderWeld")
			if oldWeld then oldWeld:Destroy() end
		end
	end

	-- Tamed Wolf / Cat Sit, Follow & Defend Owner
	if (kind == "Wolf" or kind == "Cat") and m:GetAttribute("Tamed") == true then
		if m:GetAttribute("IsSitting") == true then
			hum:MoveTo(root.Position)
			return true
		end
		local ownerId = tonumber(m:GetAttribute("OwnerUserId")) or 0
		local owner = Players:GetPlayerByUserId(ownerId)
		local oChar = owner and owner.Character
		local oRoot = oChar and oChar:FindFirstChild("HumanoidRootPart") :: BasePart?
		if owner and oRoot then
			-- Wolf defends owner against nearby hostile mobs
			if kind == "Wolf" then
				local mobsFolder = workspace:FindFirstChild("Mobs")
				if mobsFolder then
					for _, other in ipairs(mobsFolder:GetChildren()) do
						if other:IsA("Model") and other ~= m and other:GetAttribute("IsHostile") == true then
							local oroot, ohum = getMobRootAndHum(other)
							if oroot and ohum and ohum.Health > 0 and (oroot.Position - oRoot.Position).Magnitude <= 14 * BSIZE then
								hum.WalkSpeed = math.max(baseSpeed, 16) * speedScale
								hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, oroot.Position))
								if (oroot.Position - root.Position).Magnitude <= 5.5 and now - (mobAttackAt[m] or 0) >= 0.9 then
									mobAttackAt[m] = now
									ohum:TakeDamage(4.0)
								end
								return true
							end
						end
					end
				end
			end
			local d = (oRoot.Position - root.Position).Magnitude
			if d > 18 * BSIZE then
				m:PivotTo(CFrame.new(oRoot.Position + Vector3.new(3, 2, 3)))
			elseif d > 4 * BSIZE then
				hum.WalkSpeed = math.max(baseSpeed, 14) * speedScale
				hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, oRoot.Position))
				return true
			end
		end
	end
	return false
end

-- Step active mob projectiles & extra status effects (wither, levitation)
function MobAIService.stepGlobal(now: number, serverNow: number, dt: number)
	-- Step hostile projectiles
	for i = #mobProjectiles, 1, -1 do
		local p = mobProjectiles[i]
		if not p.part.Parent or now - p.spawnedAt >= p.maxAge then
			if p.part.Parent then p.part:Destroy() end
			table.remove(mobProjectiles, i)
			continue
		end

		-- Check Ghast fireball deflection by PlayerAttack
		if p.kind == "ghast_fireball" then
			local defDir = p.part:GetAttribute("DeflectDir")
			if typeof(defDir) == "Vector3" and defDir.Magnitude > 0.1 then
				p.part:SetAttribute("DeflectDir", nil)
				p.vel = defDir.Unit * 56
				local uid = tonumber(p.part:GetAttribute("DeflectOwnerUserId"))
				p.deflectedBy = if uid then Players:GetPlayerByUserId(uid) else nil
			end
		end

		-- Homing for Shulker bullet
		if p.kind == "shulker_bullet" and p.homingTarget and p.homingTarget.Parent then
			local hr = p.homingTarget:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hr then
				local toH = (hr.Position + Vector3.new(0, 1.0, 0) - p.pos)
				if toH.Magnitude > 0.1 then
					p.vel = p.vel:Lerp(toH.Unit * 18, math.clamp(dt * 3.5, 0, 1))
				end
			end
		end

		if p.kind == "witch_potion" then
			p.vel += Vector3.new(0, -32 * dt, 0)
		end

		local nextPos = p.pos + p.vel * dt
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local excl: { Instance } = { projFolder }
		if p.ownerMob and p.ownerMob.Parent and p.deflectedBy == nil then
			table.insert(excl, p.ownerMob)
		end
		params.FilterDescendantsInstances = excl
		local hit = workspace:Raycast(p.pos, nextPos - p.pos, params)
		if hit then
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			local hitPlayer = if model then Players:GetPlayerFromCharacter(model) else nil
			if hitPlayer then
				local cause = if p.kind == "ghast_fireball" then "ghast_fireball"
					elseif p.kind == "blaze_fireball" then "blaze_fireball"
					elseif p.kind == "wind_charge" then "wind_charge"
					elseif p.kind == "wither_skull" then "wither_skull"
					elseif p.kind == "shulker_bullet" then "shulker_bullet"
					else "arrow"
				if p.kind == "witch_potion" then
					if p.potionId == "harming" then
						PlayerStats.applyDamage(hitPlayer, 6.0, true, hit.Position, "magic")
					elseif p.potionId then
						StatusEffects.apply(model :: Model, p.potionId, 15.0)
					end
				else
					PlayerStats.applyDamage(hitPlayer, p.damage, false, p.pos, cause)
					if p.kind == "stray_arrow" then
						StatusEffects.apply(model :: Model, "slowness", 30.0)
					elseif p.kind == "bogged_arrow" then
						StatusEffects.apply(model :: Model, "poison", 5.0)
					elseif p.kind == "blaze_fireball" then
						hitPlayer:SetAttribute("OnFire", true)
						hitPlayer:SetAttribute("FireUntil", now + 5.0)
					elseif p.kind == "shulker_bullet" then
						local exp = serverNow + 10.0
						hitPlayer:SetAttribute("Effect_levitation", exp)
						if model then model:SetAttribute("Effect_levitation", exp) end
					elseif p.kind == "wither_skull" then
						local exp = serverNow + 10.0
						hitPlayer:SetAttribute("Effect_wither", exp)
						if model then model:SetAttribute("Effect_wither", exp) end
					elseif p.kind == "wind_charge" then
						local pr = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
						if pr then
							pr.AssemblyLinearVelocity = Vector3.new(p.vel.X * 0.4, 34, p.vel.Z * 0.4)
						end
					end
				end
			elseif model and p.deflectedBy and model:GetAttribute("MobKind") == "Ghast" then
				local gHum = model:FindFirstChildOfClass("Humanoid")
				if gHum then gHum:TakeDamage(1000) end
			end
			if p.explodePower and p.explodePower > 0 then
				WorldApi.explode(hit.Position, p.explodePower)
			end
			p.part:Destroy()
			table.remove(mobProjectiles, i)
			continue
		end

		p.pos = nextPos
		p.part.CFrame = CFrame.lookAt(p.pos, p.pos + (if p.vel.Magnitude > 0.1 then p.vel.Unit else Vector3.zAxis))
	end

	-- Tick custom status effects (wither + levitation) on players
	for _, pl in ipairs(Players:GetPlayers()) do
		local char = pl.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			local witherExp = tonumber(pl:GetAttribute("Effect_wither")) or 0
			if witherExp > serverNow and now - (statusTickAt[pl] or 0) >= 2.0 then
				statusTickAt[pl] = now
				PlayerStats.applyDamage(pl, 1.0, true, nil, "wither")
			end
			local levExp = tonumber(pl:GetAttribute("Effect_levitation")) or 0
			if levExp > serverNow then
				local v = root.AssemblyLinearVelocity
				root.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 3.0), v.Z)
			end
		end
	end
end

function MobAIService.cleanupMob(m: Model)
	mobAttackAt[m] = nil
	blazeBurstLeft[m] = nil
	blazeNextShotAt[m] = nil
	breezeJumpAt[m] = nil
	shulkerOpenUntil[m] = nil
	shulkerNextToggle[m] = nil
	wardenAnger[m] = nil
	wardenSonicChargeAt[m] = nil
	wardenSonicTarget[m] = nil
	wardenDecayAt[m] = nil
	evokerSpellAt[m] = nil
	evokerSpellToggle[m] = nil
	guardianBeamStart[m] = nil
	guardianBeamTarget[m] = nil
	local beam = guardianBeamPart[m]
	if beam and beam.Parent then beam:Destroy() end
	guardianBeamPart[m] = nil
	elderFatigueAt[m] = nil
	witchDrinkUntil[m] = nil
	endermanTeleportAt[m] = nil
	endermanBlockAt[m] = nil
	dragonPhase[m] = nil
	dragonPhaseUntil[m] = nil
	dragonOrbitAngle[m] = nil
	dragonBreathAt[m] = nil
	dragonCrystalHealAt[m] = nil
	witherRegenAt[m] = nil
end

return MobAIService
