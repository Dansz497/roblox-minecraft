--!strict
-- Authoritative voxel chunk world, hidden-face Part culling, break/place, furnaces, explosions.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local BeaconData = require(ReplicatedStorage.Shared.data.BeaconData)
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local BlockShapeUtil = require(ReplicatedStorage.Shared.data.BlockShapeUtil)
local ChestLid = require(ReplicatedStorage.Shared.data.ChestLid)
local FlammabilityData = require(ReplicatedStorage.Shared.data.FlammabilityData)
local TexPackBlockShapes = require(ReplicatedStorage.Shared.data.generated.TexPackBlockShapes)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local RecipeData = require(ReplicatedStorage.Shared.data.RecipeData)
local FluidGeometry = require(ReplicatedStorage.Shared.world.FluidGeometry)
local StructureGen = require(ReplicatedStorage.Shared.world.StructureGen)
local WorldGen = require(ReplicatedStorage.Shared.world.WorldGen)
local TreeDecoratorService = require(script.Parent.TreeDecoratorService)
local WorldPhysicsService = require(script.Parent.WorldPhysicsService)
local WorldSystemTypes = require(ReplicatedStorage.Shared.types.WorldSystemTypes)
local PlayerStats = require(script.Parent.Parent.players.PlayerStats)
local AchievementsService = require(script.Parent.Parent.systems.AchievementsService)
local Remotes = require(script.Parent.Parent.network.Remotes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)
local BeaconService = require(script.Parent.BeaconService)
local FireSystem = require(script.Parent.FireSystem)
local FishingService = require(script.Parent.Parent.gameplay.FishingService)
local MapService = require(script.Parent.Parent.systems.MapService)
local VehicleService = require(script.Parent.Parent.gameplay.VehicleService)
local WorkstationService = require(script.Parent.Parent.systems.WorkstationService)
local WorldAccessService = require(script.Parent.WorldAccessService)

local CHUNK_SIZE = McConstants.CHUNK_SIZE
local HEIGHT = McConstants.CHUNK_HEIGHT
local BSIZE = McConstants.BLOCK_SIZE
local SLOT_CHUNKS = WorldSystemTypes.SKYBLOCK_SLOT_CHUNKS

export type LoadedWorld = {
	worldId: string,
	name: string,
	seed: number,
	format: string,
	slotIndex: number,
	originCX: number,
	originCZ: number,
	originBX: number,
	originBZ: number,
	dirtyBlocks: { [string]: number },
	dirty: boolean,
}

export type FurnaceState = {
	key: string,
	kind: ("furnace" | "smoker" | "blast_furnace")?,
	input: InventoryTypes.ItemStack?,
	fuel: InventoryTypes.ItemStack?,
	output: InventoryTypes.ItemStack?,
	burnTime: number,
	burnTotal: number,
	cookTime: number,
	cookTotal: number,
	pendingXp: number,
	viewers: { [Player]: boolean },
}

export type ChestState = {
	key: string,
	bx: number,
	by: number,
	bz: number,
	title: string?,
	slots: { [number]: InventoryTypes.ItemStack },
	viewers: { [Player]: boolean },
}

export type SpawnerState = {
	key: string,
	bx: number,
	by: number,
	bz: number,
	mobKind: string?,
	delay: number,
	minDelay: number,
	maxDelay: number,
	spawnCount: number,
	maxNearby: number,
	playerRange: number,
	spawnRange: number,
}

local WorldApi = {}

local worldFolder = workspace:FindFirstChild("World") :: Folder?
if not worldFolder then
	worldFolder = Instance.new("Folder")
	worldFolder.Name = "World"
	worldFolder.Parent = workspace
end

local gen = WorldGen.createGenerator(133742)
local genBySeed: { [number]: any } = {}
local function getGenForWorld(lw: LoadedWorld?)
	if not lw then return gen end
	local s = lw.seed
	if not genBySeed[s] then
		genBySeed[s] = WorldGen.createGenerator(s)
	end
	return genBySeed[s]
end
local campfires: { [string]: { bx: number, by: number, bz: number, slots: { { stack: InventoryTypes.ItemStack, ticksLeft: number }? } } } = {}
local portalCooldownUntil: { [Player]: number } = {}
local overworldReturnPos: { [Player]: { worldId: string, pos: Vector3 } } = {}
local chunks: { [string]: buffer } = {}
local chunkFolders: { [string]: Folder } = {}
local chunkParts: { [string]: { [number]: Part } } = {}
local furnaces: { [string]: FurnaceState } = {}
local chests: { [string]: ChestState } = {}
type ChestLidViewer = { bx: number, by: number, bz: number, id: number, open: boolean }
local chestLidViewers: { [Player]: ChestLidViewer } = {}
local spawners: { [string]: SpawnerState } = {}
local endPortalEyes: { [string]: boolean } = {}
local endPortalFrames: { [string]: { bx: number, by: number, bz: number } } = {}

export type BedHalf = "head" | "foot"
export type BedState = {
	key: string,
	bx: number,
	by: number,
	bz: number,
	facing: string,
	part: BedHalf,
	occupiedBy: Player?,
}
export type SavedBedEntry = {
	facing: string,
	part: string,
}
export type RespawnPoint = {
	bx: number,
	by: number,
	bz: number,
}
type SleepingInfo = {
	player: Player,
	worldId: string,
	hx: number,
	hy: number,
	hz: number,
	facing: string,
	ticks: number,
}

local SLEEP_TIME_MIN = 12541
local SLEEP_TIME_MAX = 23460
local SLEEP_WAKE_TICKS = 100
local dayTime: number = 2000

local FACING_DIRS: { [string]: { number } } = {
	north = { 0, -1 },
	east = { 1, 0 },
	south = { 0, 1 },
	west = { -1, 0 },
}
local BED_YAW: { [string]: number } = {
	north = 0,
	east = -math.pi * 0.5,
	south = math.pi,
	west = math.pi * 0.5,
}

export type BlockMeta = {
	facing: string?,
	half: string?,
	face: string?,
	axis: string?,
	persistent: boolean?,
	stage: number?,
	age: number?,
	moisture: number?,
	powered: boolean?,
	power: number?,
	delay: number?,
	locked: boolean?,
	mode: string?,
	inverted: boolean?,
	extended: boolean?,
	lit: boolean?,
	waterlogged: boolean?,
	open: boolean?,
	layers: number?,
	note: number?,
	beeCount: number?,
	honeyLevel: number?,
	hanging: boolean?,
	verticalDir: string?,
	sticky: boolean?,
}

local OPPOSITE_FACING: { [string]: string } = {
	north = "south",
	south = "north",
	east = "west",
	west = "east",
}

local beds: { [string]: BedState } = {}
local blockMeta: { [string]: BlockMeta } = {}
local bedRespawns: { [string]: { [number]: RespawnPoint } } = {}
local sleepingPlayers: { [Player]: SleepingInfo } = {}
local bedRemovingPair = false
local saplingCoords: { [string]: { bx: number, by: number, bz: number } } = {}
local pendingLeafChecks: { [string]: { bx: number, by: number, bz: number } } = {}
local treeGenerating = false
local onPhysicsVisualSync: ((bx: number, by: number, bz: number) -> ())? = nil
local lastSetOldId = 0

local function computeConnectMask(bx: number, by: number, bz: number, id: number): number
	local shape = TexPackBlockShapes.SHAPES[id]
	local def = BlockData.get(id)
	if not (shape and shape.side and def) then
		return 0
	end
	local bname = def.name
	local isWall = bname:find("wall") ~= nil
	local isFence = bname:find("fence") ~= nil
	local mask = 0
	for _, sb in { { 1, 0, -1 }, { 2, 1, 0 }, { 4, 0, 1 }, { 8, -1, 0 } } do
		local nid = WorldApi.getBlock(bx + sb[2], by, bz + sb[3])
		if nid ~= BlockData.AIR then
			local ndef = BlockData.get(nid)
			if ndef and not ndef.fluid then
				local nShape = TexPackBlockShapes.SHAPES[nid]
				local nname = ndef.name
				local connects = false
				if (not nShape and ndef.solid and not ndef.transparent) or nid == BlockData.GLASS then
					connects = true
				elseif nShape and nShape.side then
					local nWall = nname:find("wall") ~= nil
					local nFence = nname:find("fence") ~= nil
					connects = (isWall and nWall) or (isFence and nFence) or (not isWall and not isFence and not nWall and not nFence)
				elseif (isWall or isFence) and nname:find("fence_gate") then
					connects = true
				end
				if connects then
					mask += sb[1]
				end
			end
		end
	end
	return mask
end

local function facesPlayerOnPlace(name: string): boolean
	return name == "chest"
		or name == "trapped_chest"
		or name == "ender_chest"
		or name == "decorated_pot"
		or name == "lectern"
		or name == "stonecutter"
		or name:find("_shulker_box") ~= nil
		or name == "shulker_box"
		or name:find("_banner") ~= nil
		or name:find("_sign") ~= nil
		or name:find("_skull") ~= nil
		or name:find("_head") ~= nil
end

local function computePlacementMeta(blockId: number, extra: any): BlockMeta?
	local shape = TexPackBlockShapes.SHAPES[blockId]
	local def = BlockData.get(blockId)
	if not shape or type(extra) ~= "table" then
		return nil
	end
	local lookFacing = if type(extra.facing) == "string" and FACING_DIRS[extra.facing] then extra.facing else "north"
	local wallFacing = if type(extra.wallFacing) == "string" and FACING_DIRS[extra.wallFacing] then extra.wallFacing else nil
	local rawFace = if type(extra.face) == "string" then extra.face else "floor"
	local rawHalf = if type(extra.half) == "string" then extra.half else "bottom"
	local rawAxis = if type(extra.axis) == "string" then extra.axis else "y"

	local bname = if def then def.name else ""
	if shape.wt then
		-- Torches use wall_torch when placed on a vertical wall
		if rawFace == "wall" and wallFacing then
			return { face = "wall", facing = wallFacing }
		end
		return nil
	end

	local kind = shape.k
	if kind == "6dir" then
		if rawFace == "floor" then
			return { facing = "up" }
		elseif rawFace == "ceiling" then
			return { facing = "down" }
		end
		return { facing = wallFacing or lookFacing }
	elseif kind == "axis" then
		return { axis = rawAxis }
	elseif kind == "face" then
		return {
			face = rawFace,
			facing = if rawFace == "wall" then (wallFacing or lookFacing) else lookFacing,
		}
	elseif kind == "half" then
		return { half = rawHalf }
	elseif kind == "half_horiz" then
		return { facing = lookFacing, half = rawHalf }
	elseif kind == "horiz" then
		local outFacing = lookFacing
		if facesPlayerOnPlace(bname) then
			outFacing = OPPOSITE_FACING[lookFacing] or lookFacing
		elseif bname == "ladder" or bname:find("wall_torch") or bname == "hopper" then
			outFacing = wallFacing or lookFacing
		end
		return { facing = outFacing }
	end
	return nil
end

local function resolveHeadCoord(bx: number, by: number, bz: number): (number, number, number, BedState?)
	local b = beds[string.format("%d,%d,%d", bx, by, bz)]
	if not b then
		return bx, by, bz, nil
	end
	if b.part == "head" then
		return bx, by, bz, b
	end
	local d = FACING_DIRS[b.facing] or FACING_DIRS.north
	local hx, hz = bx + d[1], bz + d[2]
	return hx, by, hz, beds[string.format("%d,%d,%d", hx, by, hz)] or b
end

local function partnerCoordFor(b: BedState): (number, number, number)
	local d = FACING_DIRS[b.facing] or FACING_DIRS.north
	local sign = if b.part == "foot" then 1 else -1
	return b.bx + d[1] * sign, b.by, b.bz + d[2] * sign
end

local function isBlockSolidAt(bx: number, by: number, bz: number): boolean
	local def = BlockData.get(WorldApi.getBlock(bx, by, bz))
	return def ~= nil and def.solid
end

local function isStandSpotSafe(bx: number, by: number, bz: number, allowBedSupport: boolean): boolean
	if by < 1 or by + 1 >= HEIGHT then
		return false
	end
	local feetId = WorldApi.getBlock(bx, by, bz)
	local headId = WorldApi.getBlock(bx, by + 1, bz)
	local feetDef = BlockData.get(feetId)
	local headDef = BlockData.get(headId)
	if (feetDef and feetDef.solid) or (headDef and headDef.solid) then
		return false
	end
	if feetId == BlockData.LAVA or headId == BlockData.LAVA then
		return false
	end
	local belowId = WorldApi.getBlock(bx, by - 1, bz)
	if allowBedSupport and BlockData.isBed(belowId) then
		return true
	end
	local belowDef = BlockData.get(belowId)
	return belowDef ~= nil and belowDef.solid
end

-- BedBlock.java:244 findStandUpPosition
local function findBedStandUpPos(hx: number, hy: number, hz: number, facing: string): Vector3?
	local d = FACING_DIRS[facing] or FACING_DIRS.north
	local dx, dz = d[1], d[2]
	local sides = { { -dz, dx }, { dz, -dx } }
	for _, s in sides do
		local sx, sz = s[1], s[2]
		local offsets = {
			{ sx, sz },
			{ sx - dx, sz - dz },
			{ sx - dx * 2, sz - dz * 2 },
			{ -dx * 2, -dz * 2 },
			{ -sx - dx * 2, -sz - dz * 2 },
			{ -sx - dx, -sz - dz },
			{ -sx, -sz },
			{ -sx + dx, -sz + dz },
			{ dx, dz },
			{ sx + dx, sz + dz },
		}
		for _, off in offsets do
			local cx, cz = hx + off[1], hz + off[2]
			for _, cy in { hy, hy - 1 } do
				if isStandSpotSafe(cx, cy, cz, false) then
					local px, _, pz = McConstants.blockToStud(cx, cy, cz)
					return Vector3.new(px, cy * BSIZE + 3.5, pz)
				end
			end
		end
	end
	for _, off in { { 0, 0 }, { -dx, -dz } } do
		local cx, cz = hx + off[1], hz + off[2]
		if isStandSpotSafe(cx, hy + 1, cz, true) then
			local px, _, pz = McConstants.blockToStud(cx, hy + 1, cz)
			return Vector3.new(px, (hy + 1) * BSIZE + 3.5, pz)
		end
	end
	return nil
end

local function buildLyingCFrame(hx: number, hy: number, hz: number, facing: string, root: BasePart): CFrame
	local d = FACING_DIRS[facing] or FACING_DIRS.north
	local hsx, hsy, hsz = McConstants.blockToStud(hx, hy, hz)
	local fsx, _, fsz = McConstants.blockToStud(hx - d[1], hy, hz - d[2])
	local midX = (hsx + fsx) * 0.5 + d[1] * (BSIZE * 0.1)
	local midZ = (hsz + fsz) * 0.5 + d[2] * (BSIZE * 0.1)
	local mattressTopY = hsy + BSIZE * 0.0625
	local halfThick = math.min(root.Size.Z * 0.5, 0.65)
	local upVec = Vector3.new(d[1], 0, d[2]) -- head points along facing toward pillow
	local lookUp = Vector3.new(0, 1, 0) -- face looks toward sky
	local rightVec = lookUp:Cross(upVec)
	return CFrame.fromMatrix(Vector3.new(midX, mattressTopY + halfThick + 0.12, midZ), rightVec, upVec)
end

-- BaseSpawner.java default spawn parameters (ticks / blocks)
local SPAWNER_INIT_DELAY = 20
local SPAWNER_MIN_DELAY = 200
local SPAWNER_MAX_DELAY = 800
local SPAWNER_SPAWN_COUNT = 4
local SPAWNER_MAX_NEARBY = 6
local SPAWNER_PLAYER_RANGE = 16
local SPAWNER_SPAWN_RANGE = 4
local lastBreakTick: { [Player]: number } = {}
local loadedByWorldId: { [string]: LoadedWorld } = {}
local loadedBySlot: { [number]: LoadedWorld } = {}
local nextSlotIndex = 0
local fluidLevels: { [string]: number } = {}
local fluidPending: { [string]: { bx: number, by: number, bz: number, dueTick: number } } = {}
local fluidTick = 0
local onBlockChangedForFluids: ((bx: number, by: number, bz: number, newId: number) -> ())? = nil

local WATER_TICK_DELAY = 5
local WATER_DROP_OFF = 1
local WATER_SLOPE_DIST = 4
local LAVA_TICK_DELAY = 30
local LAVA_DROP_OFF = 2
local LAVA_SLOPE_DIST = 2

local function slotForChunk(cx: number): number
	return math.floor((cx + 32) / SLOT_CHUNKS)
end

local function worldForChunk(cx: number): LoadedWorld?
	return loadedBySlot[slotForChunk(cx)]
end

local function chunkKey(cx: number, cz: number): string
	return string.format("%d,%d", cx, cz)
end

local function blockCoordKey(bx: number, by: number, bz: number): string
	return string.format("%d,%d,%d", bx, by, bz)
end

local function toChunkLocal(bx: number, bz: number): (number, number, number, number)
	local cx = math.floor(bx / CHUNK_SIZE)
	local cz = math.floor(bz / CHUNK_SIZE)
	return cx, cz, bx - cx * CHUNK_SIZE, bz - cz * CHUNK_SIZE
end

local function getRenderedBlockPart(bx: number, by: number, bz: number): Part?
	local cx, cz, lx, lz = toChunkLocal(bx, bz)
	local parts = chunkParts[chunkKey(cx, cz)]
	return if parts then parts[WorldGen.index(lx, by, lz)] else nil
end

local function syncChestLid(part: Part?, bx: number, by: number, bz: number)
	if not part then return end
	local id = part:GetAttribute("BlockId")
	for _, viewer in chestLidViewers do
		if viewer.open and viewer.id == id and viewer.bx == bx and viewer.by == by and viewer.bz == bz then
			part:SetAttribute("ChestLidOpen", true)
			return
		end
	end
	part:SetAttribute("ChestLidOpen", nil)
end

local function clearChestLidViewer(player: Player)
	local viewer = chestLidViewers[player]
	if not viewer then return end
	chestLidViewers[player] = nil
	syncChestLid(getRenderedBlockPart(viewer.bx, viewer.by, viewer.bz), viewer.bx, viewer.by, viewer.bz)
end

function WorldApi.hasChunk(cx: number, cz: number): boolean
	return chunks[chunkKey(cx, cz)] ~= nil
end

function WorldApi.getBlock(bx: number, by: number, bz: number): number
	local cx, cz, lx, lz = toChunkLocal(bx, bz)
	local lw = worldForChunk(cx)
	if by < 0 then
		return if lw and lw.format == "skyblock" then BlockData.AIR else BlockData.BEDROCK
	end
	if by >= HEIGHT then return BlockData.AIR end
	local buf = chunks[chunkKey(cx, cz)]
	if not buf then
		return if lw and lw.format == "skyblock" then BlockData.AIR else BlockData.STONE
	end
	return buffer.readu16(buf, WorldGen.index(lx, by, lz))
end

local function isNeighborTransparent(bx: number, by: number, bz: number): boolean
	local cx, cz, lx, lz = toChunkLocal(bx, bz)
	local lw = worldForChunk(cx)
	if by < 0 then
		return lw ~= nil and lw.format == "skyblock"
	end
	if by >= HEIGHT then return true end
	local buf = chunks[chunkKey(cx, cz)]
	if not buf then
		return lw ~= nil and lw.format == "skyblock"
	end
	local id = buffer.readu16(buf, WorldGen.index(lx, by, lz))
	local def = BlockData.get(id)
	return def ~= nil and def.transparent
end

local function getFluidLevel(bx: number, by: number, bz: number): number
	return fluidLevels[blockCoordKey(bx, by, bz)] or 0
end

local function shouldRender(bx: number, by: number, bz: number, id: number): boolean
	if id == BlockData.AIR then return false end
	if BlockData.isFluid(id) then
		if WorldApi.getBlock(bx, by + 1, bz) ~= id then
			return true
		end
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local nb = WorldApi.getBlock(bx + d[1], by, bz + d[2])
			if nb == BlockData.AIR or (nb ~= id and isNeighborTransparent(bx + d[1], by, bz + d[2])) then
				return true
			end
		end
		return false
	end
	return isNeighborTransparent(bx + 1, by, bz)
		or isNeighborTransparent(bx - 1, by, bz)
		or isNeighborTransparent(bx, by + 1, bz)
		or isNeighborTransparent(bx, by - 1, bz)
		or isNeighborTransparent(bx, by, bz + 1)
		or isNeighborTransparent(bx, by, bz - 1)
end

local activeCellLights: { [string]: Part } = {}

type LightSpec = {
	tag: string,
	cellSize: number,
	range: number,
	brightness: number,
	color: Color3,
}

local function getLightSpec(id: number, def: BlockData.BlockDef, bx: number, by: number, bz: number): LightSpec?
	if FlammabilityData.isCampfire(id) then
		if not FireSystem.isBlockLit(bx, by, bz, id) then
			return nil
		end
	elseif FlammabilityData.isCandle(id) then
		if FireSystem.isBlockLit(bx, by, bz, id) then
			return {
				tag = "S",
				cellSize = 2,
				range = 10,
				brightness = 0.45,
				color = Color3.fromRGB(255, 200, 120),
			}
		end
		return nil
	end
	if id == BlockData.TORCH then
		return {
			tag = "S",
			cellSize = 2,
			range = 16,
			brightness = 0.8,
			color = Color3.fromRGB(255, 206, 128),
		}
	end
	if not def.light or def.light <= 0 then
		return nil
	end
	if def.fluid then
		return {
			tag = "F",
			cellSize = 3,
			range = math.clamp(def.light * 1.05, 8, 16),
			brightness = math.clamp(def.light / 27, 0.25, 0.55),
			color = if id == BlockData.LAVA then Color3.fromRGB(255, 130, 48) else def.color,
		}
	end
	return {
		tag = "S",
		cellSize = 2,
		range = math.clamp(def.light * 1.1, 6, 17),
		brightness = math.clamp(def.light / 20, 0.25, 0.75),
		color = def.color,
	}
end

local function lightCellKey(tag: string, bx: number, by: number, bz: number, cellSize: number): (string, number, number, number)
	local lcx = math.floor(bx / cellSize)
	local lcy = math.floor(by / cellSize)
	local lcz = math.floor(bz / cellSize)
	return string.format("%s:%d,%d,%d", tag, lcx, lcy, lcz), lcx, lcy, lcz
end

local function tryAttachBlockLight(part: Part, bx: number, by: number, bz: number, id: number, def: BlockData.BlockDef)
	local spec = getLightSpec(id, def, bx, by, bz)
	if not spec then return end
	local ck = lightCellKey(spec.tag, bx, by, bz, spec.cellSize)
	local existing = activeCellLights[ck]
	if existing and existing ~= part and existing.Parent ~= nil then
		return
	end
	local light = part:FindFirstChildOfClass("PointLight") or Instance.new("PointLight")
	light.Range = spec.range
	light.Brightness = spec.brightness
	light.Color = spec.color
	light.Shadows = false
	light.Parent = part
	activeCellLights[ck] = part
	part:SetAttribute("_LightCellKey", ck)
	part:SetAttribute("_LightCellSize", spec.cellSize)
	part:SetAttribute("_LightCellTag", spec.tag)
end

local function destroyBlockPart(part: Part, bx: number, by: number, bz: number)
	local ck = part:GetAttribute("_LightCellKey")
	local cellSize = part:GetAttribute("_LightCellSize")
	local tag = part:GetAttribute("_LightCellTag")
	part:Destroy()
	if type(ck) ~= "string" or type(cellSize) ~= "number" or type(tag) ~= "string" then
		return
	end
	if activeCellLights[ck] == part then
		activeCellLights[ck] = nil
	end
	local _, lcx, lcy, lcz = lightCellKey(tag, bx, by, bz, cellSize)
	local baseX, baseY, baseZ = lcx * cellSize, lcy * cellSize, lcz * cellSize
	for dy = 0, cellSize - 1 do
		local ny = baseY + dy
		if ny < 0 or ny >= HEIGHT then continue end
		for dz = 0, cellSize - 1 do
			local nz = baseZ + dz
			for dx = 0, cellSize - 1 do
				local nx = baseX + dx
				if nx == bx and ny == by and nz == bz then continue end
				local cx, cz, lx, lz = toChunkLocal(nx, nz)
				local parts = chunkParts[chunkKey(cx, cz)]
				local nbPart = parts and parts[WorldGen.index(lx, ny, lz)]
				if nbPart and nbPart.Parent then
					local bid = nbPart:GetAttribute("BlockId")
					local bdef = if type(bid) == "number" then BlockData.get(bid) else nil
					local spec = if bdef then getLightSpec(bid :: number, bdef, nx, ny, nz) else nil
					if spec and spec.tag == tag then
						tryAttachBlockLight(nbPart, nx, ny, nz, bid :: number, bdef :: BlockData.BlockDef)
						return
					end
				end
			end
		end
	end
end

local function getFluidAtForGeom(bx: number, by: number, bz: number): (number, number)
	local id = WorldApi.getBlock(bx, by, bz)
	if BlockData.isFluid(id) then
		return id, getFluidLevel(bx, by, bz)
	end
	return id, 0
end

local function isSolidForGeom(bx: number, by: number, bz: number): boolean
	local id = WorldApi.getBlock(bx, by, bz)
	local def = BlockData.get(id)
	return def ~= nil and def.solid
end

local function applyFluidPartGeometry(part: Part, bx: number, by: number, bz: number, id: number)
	local lvl = getFluidLevel(bx, by, bz)
	local hNW, hNE, hSW, hSE = FluidGeometry.computeCornerHeights(id, getFluidAtForGeom, isSolidForGeom, bx, by, bz)
	local fx, fy, fz = FluidGeometry.computeFlowVector(id, lvl, getFluidAtForGeom, isSolidForGeom, bx, by, bz)
	local maxH = math.max(FluidGeometry.getOwnHeight(lvl), hNW, hNE, hSW, hSE)
	local h = math.max(BSIZE / 9, BSIZE * math.clamp(maxH, 1 / 9, 1))
	local sx, sy, sz = McConstants.blockToStud(bx, by, bz)

	part.Size = Vector3.new(BSIZE, h, BSIZE)
	part.Position = Vector3.new(sx, sy - (BSIZE - h) * 0.5, sz)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = if id == BlockData.WATER then 0.42 else 0.15
	part:SetAttribute("FluidLevel", lvl)
	part:SetAttribute("HNW", math.round(hNW * 1000) / 1000)
	part:SetAttribute("HNE", math.round(hNE * 1000) / 1000)
	part:SetAttribute("HSW", math.round(hSW * 1000) / 1000)
	part:SetAttribute("HSE", math.round(hSE * 1000) / 1000)
	part:SetAttribute("FlowX", math.round(fx * 1000) / 1000)
	part:SetAttribute("FlowY", math.round(fy * 1000) / 1000)
	part:SetAttribute("FlowZ", math.round(fz * 1000) / 1000)
end

local function attachEndEyeCap(part: Part, bx: number, by: number, bz: number)
	part:SetAttribute("HasEye", true)
	if part:FindFirstChild("EyeOfEnderCap") then
		return
	end
	local sx, sy, sz = McConstants.blockToStud(bx, by, bz)
	local eye = Instance.new("Part")
	eye.Name = "EyeOfEnderCap"
	eye.Anchored = true
	eye.CanCollide = false
	eye.CanQuery = false
	eye.CanTouch = false
	eye.CastShadow = false
	eye.Material = Enum.Material.SmoothPlastic
	eye.Color = Color3.fromRGB(41, 85, 82)
	eye.Size = Vector3.new(BSIZE * 0.5, BSIZE * 0.1875, BSIZE * 0.5)
	eye.Position = Vector3.new(sx, sy + BSIZE * 0.40625, sz)
	eye:SetAttribute("EndPortalEye", true)
	eye.Parent = part
end

local function isPortalFrameOrPane(id: number): boolean
	return id == BlockData.NETHER_PORTAL or id == BlockData.OBSIDIAN
end

local function getNetherPortalAxis(bx: number, by: number, bz: number): string
	local paneX = WorldApi.getBlock(bx - 1, by, bz) == BlockData.NETHER_PORTAL
		or WorldApi.getBlock(bx + 1, by, bz) == BlockData.NETHER_PORTAL
	local paneZ = WorldApi.getBlock(bx, by, bz - 1) == BlockData.NETHER_PORTAL
		or WorldApi.getBlock(bx, by, bz + 1) == BlockData.NETHER_PORTAL
	if paneX and not paneZ then
		return "x"
	elseif paneZ and not paneX then
		return "z"
	end
	local hasXNeg = isPortalFrameOrPane(WorldApi.getBlock(bx - 1, by, bz))
	local hasXPos = isPortalFrameOrPane(WorldApi.getBlock(bx + 1, by, bz))
	local hasZNeg = isPortalFrameOrPane(WorldApi.getBlock(bx, by, bz - 1))
	local hasZPos = isPortalFrameOrPane(WorldApi.getBlock(bx, by, bz + 1))
	if hasZNeg and hasZPos and not (hasXNeg and hasXPos) then
		return "z"
	elseif hasXNeg and hasXPos and not (hasZNeg and hasZPos) then
		return "x"
	end
	if (hasZNeg or hasZPos) and not (hasXNeg or hasXPos) then
		return "z"
	end
	return "x"
end

local function attachFlame(part: Part, size: number, heat: number, isSoul: boolean)
	local flame = Instance.new("Fire")
	flame.Size = size
	flame.Heat = heat
	if isSoul then
		flame.Color = Color3.fromRGB(70, 225, 255)
		flame.SecondaryColor = Color3.fromRGB(28, 120, 255)
	end
	flame.Parent = part
end

local function makeBlockPart(bx: number, by: number, bz: number, id: number, parent: Instance): Part
	local def = BlockData.get(id) :: BlockData.BlockDef
	local part = Instance.new("Part")
	part.Name = def.name
	part.Anchored = true
	part.Material = if def.material == Enum.Material.Neon then Enum.Material.SmoothPlastic else def.material
	part.Color = def.topColor or def.color
	part.Reflectance = 0

	local sx, sy, sz = McConstants.blockToStud(bx, by, bz)
	local blockShape = TexPackBlockShapes.SHAPES[id]
	if id == BlockData.FIRE or id == BlockData.SOUL_FIRE then
		local isSoul = id == BlockData.SOUL_FIRE
		part.Size = Vector3.new(BSIZE * 0.85, BSIZE * 0.72, BSIZE * 0.85)
		part.Position = Vector3.new(sx, sy - BSIZE * 0.14, sz)
		part.Material = Enum.Material.Neon
		part.Color = if isSoul then Color3.fromRGB(64, 212, 245) else def.color
		part.Transparency = 0.55
		part.CanCollide = false
		part.CastShadow = false
		attachFlame(part, 3.5, 6, isSoul)
	elseif id == BlockData.NETHER_PORTAL then
		local axis = getNetherPortalAxis(bx, by, bz)
		part.Size = if axis == "z"
			then Vector3.new(BSIZE * 0.25, BSIZE, BSIZE)
			else Vector3.new(BSIZE, BSIZE, BSIZE * 0.25)
		part.Position = Vector3.new(sx, sy, sz)
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(132, 34, 232)
		part.Transparency = 0.25
		part.CanCollide = false
		part.CastShadow = false
		part:SetAttribute("PortalAxis", axis)
	elseif id == BlockData.END_PORTAL then
		part.Size = Vector3.new(BSIZE, BSIZE * 0.375, BSIZE)
		part.Position = Vector3.new(sx, sy + BSIZE * 0.0625, sz)
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(5, 19, 25)
		part.CanCollide = false
		part.CastShadow = false
	elseif id == BlockData.END_PORTAL_FRAME then
		part.Size = Vector3.new(BSIZE, BSIZE * 0.8125, BSIZE)
		part.Position = Vector3.new(sx, sy - BSIZE * 0.09375, sz)
	elseif BlockData.isBed(id) then
		local bed = beds[blockCoordKey(bx, by, bz)]
		local facing = if bed then bed.facing else "north"
		local bedPart = if bed then bed.part else "foot"
		local yaw = BED_YAW[facing] or 0
		part.Size = Vector3.new(BSIZE, BSIZE * 0.375, BSIZE)
		part.CFrame = CFrame.new(sx, sy - BSIZE * 0.125, sz) * CFrame.Angles(0, yaw, 0)
		part.Material = Enum.Material.SmoothPlastic
		part:SetAttribute("BedFacing", facing)
		part:SetAttribute("BedPart", bedPart)
		part:SetAttribute("BedOccupied", bed ~= nil and bed.occupiedBy ~= nil)
	elseif id == BlockData.GLASS or BlockData.isLeaves(id) then
		part.Size = Vector3.new(BSIZE, BSIZE, BSIZE)
		part.Position = Vector3.new(sx, sy, sz)
		part.Transparency = if id == BlockData.GLASS then 0.65 else 0.1
	elseif def.fluid then
		applyFluidPartGeometry(part, bx, by, bz, id)
	elseif blockShape then
		local meta = blockMeta[blockCoordKey(bx, by, bz)]
		local facing = if meta then meta.facing else nil
		local half = if meta then meta.half else nil
		local face = if meta then meta.face else nil
		local axis = if meta then meta.axis else nil
		local lit = FireSystem.isBlockLit(bx, by, bz, id)
		local connMask = if blockShape.side then computeConnectMask(bx, by, bz, id) else 0
		local colSize, colOffset = BlockShapeUtil.computeWorldCollider(id, facing, half, face, axis, lit, connMask)
		part.Size = colSize
		part.Position = Vector3.new(sx, sy, sz) + colOffset
		part.Transparency = 1
		if not def.solid then
			part.CanCollide = false
			part.CastShadow = false
		else
			local colBoxes = BlockShapeUtil.computeWorldCollisionBoxes(id, facing, half, face, axis, lit, connMask)
			if #colBoxes > 1 then
				part.CanCollide = false
				part.CanQuery = false
				part.CastShadow = false
				for i, cb in colBoxes do
					local col = Instance.new("Part")
					col.Name = "_McCol_" .. i
					col.Anchored = true
					col.CanCollide = true
					col.CanQuery = true
					col.CanTouch = true
					col.CastShadow = false
					col.Transparency = 1
					col.Material = part.Material
					col.Size = cb.size
					col.CFrame = CFrame.new(sx, sy, sz) * cb.cframe
					col.Parent = part
				end
			end
		end
		if FlammabilityData.isCampfire(id) then
			if lit then
				attachFlame(part, 2.6, 5, id == BlockData.SOUL_CAMPFIRE)
			end
		elseif FlammabilityData.isCandle(id) then
			if lit then
				attachFlame(part, 1.1, 2, false)
			end
		end
		if facing then part:SetAttribute("BlockFacing", facing) end
		if half then part:SetAttribute("BlockHalf", half) end
		if face then part:SetAttribute("BlockFace", face) end
		if axis then part:SetAttribute("BlockAxis", axis) end
		if blockShape.side then part:SetAttribute("ConnectMask", connMask) end
		if blockShape.ul then part:SetAttribute("BlockLit", lit) end
	elseif not def.solid then
		part.Size = Vector3.new(BSIZE * 0.65, BSIZE * 0.65, BSIZE * 0.65)
		part.Position = Vector3.new(sx, sy - BSIZE * 0.175, sz)
		part.CanCollide = false
		part.CastShadow = false
	else
		part.Size = Vector3.new(BSIZE, BSIZE, BSIZE)
		part.Position = Vector3.new(sx, sy, sz)
	end

	tryAttachBlockLight(part, bx, by, bz, id, def)

	part:SetAttribute("BX", bx)
	part:SetAttribute("BY", by)
	part:SetAttribute("BZ", bz)
	part:SetAttribute("BlockId", id)
	if id == BlockData.SPAWNER then
		local sp = spawners[blockCoordKey(bx, by, bz)]
		if sp and sp.mobKind then
			part:SetAttribute("SpawnerMob", sp.mobKind)
		end
	elseif id == BlockData.END_PORTAL_FRAME and endPortalEyes[blockCoordKey(bx, by, bz)] then
		attachEndEyeCap(part, bx, by, bz)
	elseif id == BlockData.BEACON then
		BeaconService.ensureBeacon(bx, by, bz)
		BeaconService.syncPart(part, bx, by, bz)
	elseif ChestLid.supports(id) then
		syncChestLid(part, bx, by, bz)
	end
	part.Parent = parent
	return part
end

local function syncSpawnerPartAttr(bx: number, by: number, bz: number, mobKind: string?)
	if by < 0 or by >= HEIGHT then return end
	local cx, cz, lx, lz = toChunkLocal(bx, bz)
	local parts = chunkParts[chunkKey(cx, cz)]
	local part = parts and parts[WorldGen.index(lx, by, lz)]
	if part and part:GetAttribute("BlockId") == BlockData.SPAWNER then
		part:SetAttribute("SpawnerMob", mobKind)
	end
end

local function setBedOccupied(hx: number, hy: number, hz: number, facing: string, occupiedBy: Player?)
	local d = FACING_DIRS[facing] or FACING_DIRS.north
	local coords = { { hx, hy, hz }, { hx - d[1], hy, hz - d[2] } }
	for _, c in coords do
		local cKey = blockCoordKey(c[1], c[2], c[3])
		local st = beds[cKey]
		if st then
			st.occupiedBy = occupiedBy
		end
		if c[2] >= 0 and c[2] < HEIGHT then
			local cx, cz, lx, lz = toChunkLocal(c[1], c[3])
			local parts = chunkParts[chunkKey(cx, cz)]
			local part = parts and parts[WorldGen.index(lx, c[2], lz)]
			if part and BlockData.isBed(tonumber(part:GetAttribute("BlockId")) or 0) then
				part:SetAttribute("BedOccupied", occupiedBy ~= nil)
			end
		end
	end
end

local function broadcastWorldSleepCounts(worldId: string)
	local sleeping, total = 0, 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("ActiveWorldId") == worldId then
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				total += 1
				if sleepingPlayers[p] then
					sleeping += 1
				end
			end
		end
	end
	for p, info in sleepingPlayers do
		if info.worldId == worldId and p.Parent then
			Remotes.WorldAction:FireClient(p, "SleepState", true, sleeping, total, math.clamp(info.ticks / SLEEP_WAKE_TICKS, 0, 1))
		end
	end
end

function WorldApi.getDayTime(): number
	return dayTime
end

function WorldApi.setDayTime(ticks: number)
	dayTime = math.floor(ticks) % McConstants.DAY_TICKS
end

function WorldApi.stepDayTime()
	dayTime = (dayTime + 1) % McConstants.DAY_TICKS
end

function WorldApi.isSleepTime(): boolean
	return dayTime >= SLEEP_TIME_MIN and dayTime < SLEEP_TIME_MAX
end

function WorldApi.isPlayerSleeping(player: Player): boolean
	return sleepingPlayers[player] ~= nil
end

function WorldApi.wakePlayer(player: Player, moveToSafeStand: boolean?, reasonMsg: string?)
	local info = sleepingPlayers[player]
	if not info then
		if player:GetAttribute("IsSleeping") then
			player:SetAttribute("IsSleeping", false)
		end
		return
	end
	sleepingPlayers[player] = nil
	player:SetAttribute("IsSleeping", false)
	setBedOccupied(info.hx, info.hy, info.hz, info.facing, nil)

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = false
		if moveToSafeStand ~= false and hum and hum.Health > 0 then
			local standPos = findBedStandUpPos(info.hx, info.hy, info.hz, info.facing)
			if standPos then
				root.CFrame = CFrame.new(standPos)
			else
				local hx, _, hz = McConstants.blockToStud(info.hx, info.hy, info.hz)
				root.CFrame = CFrame.new(hx, (info.hy + 1) * BSIZE + 3.5, hz)
			end
		end
	end
	if hum then
		hum.PlatformStand = false
		if hum.Health > 0 then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end

	if player.Parent then
		Remotes.WorldAction:FireClient(player, "SleepState", false, 0, 0, 0)
		if reasonMsg and reasonMsg ~= "" then
			Remotes.WorldAction:FireClient(player, "BedStatus", reasonMsg)
		end
	end
	broadcastWorldSleepCounts(info.worldId)
end

PlayerStats.setSleepWaker(function(p: Player)
	WorldApi.wakePlayer(p, true, nil)
end)

local function refreshFluidPartAt(bx: number, by: number, bz: number)
	if by < 0 or by >= HEIGHT then return end
	local cx, cz, lx, lz = toChunkLocal(bx, bz)
	local key = chunkKey(cx, cz)
	local buf = chunks[key]
	local parts = chunkParts[key]
	if not (buf and parts) then return end
	local idx = WorldGen.index(lx, by, lz)
	local id = buffer.readu16(buf, idx)
	if not BlockData.isFluid(id) then return end
	local existing = parts[idx]
	if existing and existing:GetAttribute("BlockId") == id then
		applyFluidPartGeometry(existing, bx, by, bz, id)
	end
end

local function refreshFluidRing(bx: number, by: number, bz: number)
	for dy = -1, 1 do
		local ny = by + dy
		if ny >= 0 and ny < HEIGHT then
			for dz = -1, 1 do
				for dx = -1, 1 do
					refreshFluidPartAt(bx + dx, ny, bz + dz)
				end
			end
		end
	end
end

local function syncBlockVisual(bx: number, by: number, bz: number)
	if by < 0 or by >= HEIGHT then return end
	local cx, cz, lx, lz = toChunkLocal(bx, bz)
	local key = chunkKey(cx, cz)
	local buf = chunks[key]
	local folder = chunkFolders[key]
	local parts = chunkParts[key]
	if not (buf and folder and parts) then return end

	local idx = WorldGen.index(lx, by, lz)
	local id = buffer.readu16(buf, idx)
	local existing = parts[idx]
	local visible = shouldRender(bx, by, bz, id)

	if visible then
		if existing then
			local portalAxisMismatch = id == BlockData.NETHER_PORTAL
				and existing:GetAttribute("PortalAxis") ~= getNetherPortalAxis(bx, by, bz)
			local bState = if BlockData.isBed(id) then beds[blockCoordKey(bx, by, bz)] else nil
			local bedMismatch = bState ~= nil and (
				existing:GetAttribute("BedFacing") ~= bState.facing
				or existing:GetAttribute("BedPart") ~= bState.part
			)
			local bShape = TexPackBlockShapes.SHAPES[id]
			local connMismatch = bShape ~= nil and bShape.side ~= nil
				and existing:GetAttribute("ConnectMask") ~= computeConnectMask(bx, by, bz, id)
			local litMismatch = bShape ~= nil and bShape.ul ~= nil
				and existing:GetAttribute("BlockLit") ~= FireSystem.isBlockLit(bx, by, bz, id)
			local meta = blockMeta[blockCoordKey(bx, by, bz)]
			local metaMismatch = bShape ~= nil and (
				existing:GetAttribute("BlockFacing") ~= (if meta then meta.facing else nil)
				or existing:GetAttribute("BlockHalf") ~= (if meta then meta.half else nil)
				or existing:GetAttribute("BlockFace") ~= (if meta then meta.face else nil)
				or existing:GetAttribute("BlockAxis") ~= (if meta then meta.axis else nil)
			)
			if existing:GetAttribute("BlockId") ~= id or portalAxisMismatch or bedMismatch or connMismatch or litMismatch or metaMismatch or FlammabilityData.isCampfire(id) or FlammabilityData.isCandle(id) then
				destroyBlockPart(existing, bx, by, bz)
				parts[idx] = makeBlockPart(bx, by, bz, id, folder)
			elseif bState then
				existing:SetAttribute("BedOccupied", bState.occupiedBy ~= nil)
			elseif BlockData.isFluid(id) then
				applyFluidPartGeometry(existing, bx, by, bz, id)
			end
		else
			parts[idx] = makeBlockPart(bx, by, bz, id, folder)
		end
	elseif existing then
		destroyBlockPart(existing, bx, by, bz)
		parts[idx] = nil
	end
end

local DIRS = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }

function WorldApi.setBlock(bx: number, by: number, bz: number, newId: number, newMeta: BlockMeta?)
	if by < 0 or by >= HEIGHT then return end
	local cx, cz, lx, lz = toChunkLocal(bx, bz)
	local key = chunkKey(cx, cz)
	local buf = chunks[key]
	if not buf then return end

	local idx = WorldGen.index(lx, by, lz)
	local oldId = buffer.readu16(buf, idx)
	if oldId == newId and newMeta == nil then return end
	buffer.writeu16(buf, idx, newId)
	if oldId ~= newId and ChestLid.supports(oldId) then
		for player, viewer in chestLidViewers do
			if viewer.bx == bx and viewer.by == by and viewer.bz == bz then
				WorldApi.closeFurnaceViewer(player)
				if viewer.open and player.Parent then Remotes.OpenContainer:FireClient(player, "None", nil, nil) end
			end
		end
	end
	local coordK = blockCoordKey(bx, by, bz)
	blockMeta[coordK] = newMeta
	if not BlockData.isFluid(newId) then
		fluidLevels[coordK] = nil
	end

	local lw = worldForChunk(cx)
	if lw then
		lw.dirtyBlocks[blockCoordKey(bx - lw.originBX, by, bz - lw.originBZ)] = newId
		lw.dirty = true
	end

	if oldId == BlockData.FURNACE or oldId == 1755 or oldId == 1756 then
		local fKey = blockCoordKey(bx, by, bz)
		local f = furnaces[fKey]
		if f then
			local dropPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
			for _, st in { f.input, f.fuel, f.output } do
				if st then ServerInventory.spawnDrop(dropPos, st.itemId, st.count, st.durability, { metaStack = st }) end
			end
			for p in f.viewers do
				if p.Parent then Remotes.OpenContainer:FireClient(p, "None", nil, nil) end
			end
			furnaces[fKey] = nil
		end
	elseif oldId == BlockData.CHEST or oldId == 1391 or oldId == 1754 then
		local cKey = blockCoordKey(bx, by, bz)
		local c = chests[cKey]
		if c then
			local dropPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
			for i = 1, 27 do
				local st = c.slots[i]
				if st then
					ServerInventory.spawnDrop(dropPos, st.itemId, st.count, st.durability, { metaStack = st })
				end
			end
			for p in c.viewers do
				if p.Parent then Remotes.OpenContainer:FireClient(p, "None", nil, nil) end
			end
			chests[cKey] = nil
		end
	elseif BlockData.isShulkerBox(oldId) then
		local cKey = blockCoordKey(bx, by, bz)
		local c = chests[cKey]
		if c then
			for p in c.viewers do
				if p.Parent then Remotes.OpenContainer:FireClient(p, "None", nil, nil) end
			end
			chests[cKey] = nil
		end
	elseif oldId == 1766 or oldId == 1767 then
		local cfKey = blockCoordKey(bx, by, bz)
		local cf = campfires[cfKey]
		if cf then
			local dropPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
			for i = 1, 4 do
				local slot = cf.slots[i]
				if slot and slot.stack then
					ServerInventory.spawnDrop(dropPos, slot.stack.itemId, slot.stack.count)
				end
			end
			campfires[cfKey] = nil
		end
	elseif oldId == BlockData.SPAWNER then
		spawners[blockCoordKey(bx, by, bz)] = nil
	elseif oldId == BlockData.END_PORTAL_FRAME then
		local eKey = blockCoordKey(bx, by, bz)
		endPortalEyes[eKey] = nil
		endPortalFrames[eKey] = nil
	elseif BlockData.isBed(oldId) then
		local bKey = blockCoordKey(bx, by, bz)
		local bState = beds[bKey]
		beds[bKey] = nil
		local pxPartner, pyPartner, pzPartner = bx, by, bz
		if bState then
			pxPartner, pyPartner, pzPartner = partnerCoordFor(bState)
		end
		for p, info in sleepingPlayers do
			if (info.hx == bx and info.hy == by and info.hz == bz)
				or (bState and info.hx == pxPartner and info.hy == pyPartner and info.hz == pzPartner) then
				WorldApi.wakePlayer(p, true, nil)
			end
		end
		if bState and not bedRemovingPair and not BlockData.isBed(newId) then
			local pKey = blockCoordKey(pxPartner, pyPartner, pzPartner)
			local partner = beds[pKey]
			if partner then
				beds[pKey] = nil
				bedRemovingPair = true
				WorldApi.setBlock(pxPartner, pyPartner, pzPartner, BlockData.AIR)
				bedRemovingPair = false
			end
		end
	end
	if newId == BlockData.END_PORTAL_FRAME then
		endPortalFrames[blockCoordKey(bx, by, bz)] = { bx = bx, by = by, bz = bz }
	end
	if BlockData.isSapling(oldId) and not BlockData.isSapling(newId) then
		saplingCoords[coordK] = nil
	end
	if BlockData.isSapling(newId) then
		saplingCoords[coordK] = { bx = bx, by = by, bz = bz }
	end

	syncBlockVisual(bx, by, bz)
	if onPhysicsVisualSync then
		onPhysicsVisualSync(bx, by, bz)
	end
	for _, d in DIRS do
		syncBlockVisual(bx + d[1], by + d[2], bz + d[3])
	end
	refreshFluidRing(bx, by, bz)

	if onBlockChangedForFluids then
		onBlockChangedForFluids(bx, by, bz, newId)
	end
	FireSystem.onBlockChanged(bx, by, bz, newId)
	BeaconService.onBlockChanged(bx, by, bz, oldId, newId)
	local wsDrops = WorkstationService.onBlockBroken(bx, by, bz)
	if #wsDrops > 0 then
		local wsPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
		for _, st in wsDrops do
			if st and st.count > 0 then
				ServerInventory.spawnDrop(wsPos, st.itemId, st.count, st.durability, { metaStack = st })
			end
		end
	end

	if not treeGenerating then
		-- BushBlock.canSurvive: if soil below a sapling is removed, pop the sapling into a drop
		if by + 1 < HEIGHT and not BlockData.isValidSaplingSoil(newId) then
			local aboveId = WorldApi.getBlock(bx, by + 1, bz)
			if BlockData.isSapling(aboveId) then
				WorldApi.setBlock(bx, by + 1, bz, BlockData.AIR)
				local sx, sy, sz = McConstants.blockToStud(bx, by + 1, bz)
				ServerInventory.spawnDrop(Vector3.new(sx, sy, sz), aboveId, 1)
			end
		end
		-- LeavesBlock.updateDistance: when a log or leaf is removed, queue nearby non-persistent leaves for decay check
		if (BlockData.isLogOrWood(oldId) or BlockData.isLeaves(oldId))
			and not (BlockData.isLogOrWood(newId) or BlockData.isLeaves(newId)) then
			for dy = -6, 6 do
				local ny = by + dy
				if ny >= 0 and ny < HEIGHT then
					local remY = 6 - math.abs(dy)
					for dz = -remY, remY do
						local remZ = remY - math.abs(dz)
						for dx = -remZ, remZ do
							local lx2, lz2 = bx + dx, bz + dz
							local lid = WorldApi.getBlock(lx2, ny, lz2)
							if BlockData.isLeaves(lid) then
								local lk = blockCoordKey(lx2, ny, lz2)
								local lmeta = blockMeta[lk]
								if not (lmeta and lmeta.persistent == true) then
									pendingLeafChecks[lk] = { bx = lx2, by = ny, bz = lz2 }
								end
							end
						end
					end
				end
			end
		end
	end

	WorldPhysicsService.onBlockChanged(bx, by, bz, oldId, newId)
end

local SPAWNER_KIND_CASE: { [string]: string } = {
	zombie = "Zombie",
	skeleton = "Skeleton",
	spider = "Spider",
	cave_spider = "CaveSpider",
	blaze = "Blaze",
	silverfish = "Silverfish",
	breeze = "Breeze",
	bogged = "Bogged",
	magma_cube = "MagmaCube",
}

local LOOT_POOLS: { [string]: { { id: number, min: number, max: number } } } = {
	stronghold_library = { { id = 3091, min = 3, max = 8 }, { id = 3092, min = 1, max = 3 }, { id = 3244, min = 1, max = 1 }, { id = 3130, min = 1, max = 1 } },
	end_city_treasure = { { id = 3034, min = 1, max = 4 }, { id = 3036, min = 2, max = 6 }, { id = 3035, min = 4, max = 8 }, { id = 3008, min = 1, max = 1 }, { id = 3000, min = 1, max = 1 } },
	nether_bridge = { { id = 3034, min = 1, max = 3 }, { id = 3035, min = 2, max = 6 }, { id = 3142, min = 2, max = 5 }, { id = 3000, min = 1, max = 1 }, { id = 1154, min = 2, max = 4 } },
	bastion_treasure = { { id = 3035, min = 4, max = 10 }, { id = 3318, min = 1, max = 2 }, { id = 3034, min = 1, max = 3 }, { id = 1147, min = 1, max = 2 } },
	ancient_city = { { id = 3244, min = 1, max = 1 }, { id = 3034, min = 1, max = 3 }, { id = 3022, min = 2, max = 6 }, { id = 3279, min = 1, max = 1 } },
	trial_chambers_reward = { { id = 3036, min = 3, max = 8 }, { id = 3360, min = 1, max = 2 }, { id = 3363, min = 1, max = 3 }, { id = 3034, min = 1, max = 3 } },
	village_weaponsmith = { { id = 3035, min = 2, max = 6 }, { id = 3034, min = 1, max = 2 }, { id = 3042, min = 3, max = 6 }, { id = 1154, min = 1, max = 3 } },
	default = { { id = 3035, min = 1, max = 4 }, { id = 3042, min = 2, max = 6 }, { id = 3036, min = 1, max = 3 }, { id = 3127, min = 2, max = 5 } },
}

local function seedStructureChest(cKey: string, bx: number, by: number, bz: number, lootTable: string, worldSeed: number)
	if chests[cKey] then return end
	local slots: { [number]: InventoryTypes.ItemStack } = {}
	local pool = LOOT_POOLS[lootTable] or LOOT_POOLS.default
	local h = math.abs((bx * 73856093 + by * 19349663 + bz * 83492791 + worldSeed) % 2147483647)
	local rolls = 3 + (h % 4)
	for r = 1, rolls do
		h = (h * 48271 + r * 97) % 2147483647
		local entry = pool[(h % #pool) + 1]
		local slotIdx = ((math.floor(h / 7) + r * 5) % 27) + 1
		if not slots[slotIdx] and InventoryTypes.Items[entry.id] then
			local cnt = entry.min + (h % math.max(1, entry.max - entry.min + 1))
			local st: InventoryTypes.ItemStack = { itemId = entry.id, count = cnt }
			if entry.id == 3244 then
				st.storedEnchants = { sharpness = 3 }
			end
			slots[slotIdx] = st
		end
	end
	chests[cKey] = { key = cKey, bx = bx, by = by, bz = bz, title = "Chest", slots = slots, viewers = {} }
end

function WorldApi.ensureChunk(cx: number, cz: number)
	local key = chunkKey(cx, cz)
	if chunks[key] then return end

	local lw = worldForChunk(cx)
	local wGen = getGenForWorld(lw)
	local buf: buffer
	if lw and lw.format == "skyblock" then
		buf = WorldGen.generateSkyblockChunk(lw.originCX, lw.originCZ, cx, cz)
		for k, bid in lw.dirtyBlocks do
			local sx, sy, sz = string.match(k, "^(%-?%d+),(%-?%d+),(%-?%d+)$")
			if sx and sy and sz then
				local rx = tonumber(sx) :: number + lw.originBX
				local ry = tonumber(sy) :: number
				local rz = tonumber(sz) :: number + lw.originBZ
				local dcx, dcz, dlx, dlz = toChunkLocal(rx, rz)
				if dcx == cx and dcz == cz and ry >= 0 and ry < HEIGHT then
					buffer.writeu16(buf, WorldGen.index(dlx, ry, dlz), bid)
				end
			end
		end
	elseif lw and lw.format == "nether" then
		buf = WorldGen.generateNetherChunk(wGen, cx, cz, lw.originCX, lw.originCZ)
	elseif lw and (lw.format == "end" or lw.format == "the_end") then
		buf = WorldGen.generateEndChunk(wGen, cx, cz, lw.originCX, lw.originCZ)
	else
		local oCX = if lw then lw.originCX else 0
		local oCZ = if lw then lw.originCZ else 0
		buf = WorldGen.generateChunk(wGen, cx, cz, oCX, oCZ)
	end
	chunks[key] = buf

	if lw and lw.format ~= "skyblock" then
		local dimName = if lw.format == "nether" then "nether" elseif (lw.format == "end" or lw.format == "the_end") then "the_end" else "overworld"
		for _, sp in StructureGen.getChunkSpawners(lw.seed, dimName, cx, cz, lw.originCX, lw.originCZ) do
			local sk = blockCoordKey(sp.bx, sp.by, sp.bz)
			if not spawners[sk] then
				local mKind = SPAWNER_KIND_CASE[string.lower(sp.mobKind)] or sp.mobKind
				spawners[sk] = createSpawnerState(sp.bx, sp.by, sp.bz, mKind)
			end
		end
		for _, ch in StructureGen.getChunkChests(lw.seed, dimName, cx, cz, lw.originCX, lw.originCZ) do
			seedStructureChest(blockCoordKey(ch.bx, ch.by, ch.bz), ch.bx, ch.by, ch.bz, ch.lootTable, lw.seed)
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = "Chunk_" .. key
	local parts: { [number]: Part } = {}
	chunkFolders[key] = folder
	chunkParts[key] = parts

	local baseX = cx * CHUNK_SIZE
	local baseZ = cz * CHUNK_SIZE
	for y = 0, HEIGHT - 1 do
		for lz = 0, CHUNK_SIZE - 1 do
			for lx = 0, CHUNK_SIZE - 1 do
				local idx = WorldGen.index(lx, y, lz)
				local id = buffer.readu16(buf, idx)
				if id == BlockData.END_PORTAL_FRAME then
					endPortalFrames[blockCoordKey(baseX + lx, y, baseZ + lz)] = { bx = baseX + lx, by = y, bz = baseZ + lz }
				elseif id == BlockData.FIRE then
					FireSystem.onBlockChanged(baseX + lx, y, baseZ + lz, id)
				elseif BlockData.isSapling(id) then
					saplingCoords[blockCoordKey(baseX + lx, y, baseZ + lz)] = { bx = baseX + lx, by = y, bz = baseZ + lz }
				elseif id == BlockData.BEACON then
					BeaconService.ensureBeacon(baseX + lx, y, baseZ + lz)
				end
				if shouldRender(baseX + lx, y, baseZ + lz, id) then
					parts[idx] = makeBlockPart(baseX + lx, y, baseZ + lz, id, folder)
				end
			end
		end
	end

	if lw and (lw.format == "end" or lw.format == "the_end") then
		for _, ec in WorldGen.getEndCrystalsInChunk(cx, cz, lw.originCX, lw.originCZ) do
			local cp = Instance.new("Part")
			cp.Name = string.format("EndCrystal_%d_%d_%d", ec.bx, ec.by, ec.bz)
			cp.Anchored = true
			cp.CanCollide = false
			cp.Material = Enum.Material.Neon
			cp.Color = Color3.fromRGB(255, 110, 240)
			cp.Size = Vector3.new(BSIZE * 0.65, BSIZE * 0.9, BSIZE * 0.65)
			cp.CFrame = CFrame.new(McConstants.blockToStud(ec.bx, ec.by, ec.bz)) * CFrame.Angles(0.3, 0.5, 0.2)
			cp:SetAttribute("IsEndCrystal", true)
			cp:SetAttribute("BX", ec.bx)
			cp:SetAttribute("BY", ec.by)
			cp:SetAttribute("BZ", ec.bz)
			cp.Parent = folder
		end
	end

	folder.Parent = worldFolder

	-- Refresh chunk edge blocks of neighboring loaded chunks so seam faces update
	local neighbors = {
		{ cx - 1, cz, CHUNK_SIZE - 1, CHUNK_SIZE - 1, 0, CHUNK_SIZE - 1 },
		{ cx + 1, cz, 0, 0, 0, CHUNK_SIZE - 1 },
		{ cx, cz - 1, 0, CHUNK_SIZE - 1, CHUNK_SIZE - 1, CHUNK_SIZE - 1 },
		{ cx, cz + 1, 0, CHUNK_SIZE - 1, 0, 0 },
	}
	for _, n in neighbors do
		if chunks[chunkKey(n[1], n[2])] then
			local nx0, nz0 = n[1] * CHUNK_SIZE, n[2] * CHUNK_SIZE
			for y = 0, HEIGHT - 1 do
				for lz = n[5], n[6] do
					for lx = n[3], n[4] do
						syncBlockVisual(nx0 + lx, y, nz0 + lz)
					end
				end
			end
		end
	end
end

local function seedSkyblockStarterChest(lw: LoadedWorld)
	local bx = lw.originBX + 4
	local by = 23
	local bz = lw.originBZ + 7
	local cKey = blockCoordKey(bx, by, bz)
	chests[cKey] = {
		key = cKey,
		bx = bx,
		by = by,
		bz = bz,
		slots = {
			[1] = { itemId = 3080, count = 1 }, -- lava_bucket
			[2] = { itemId = 3079, count = 1 }, -- water_bucket
			[3] = { itemId = 1228, count = 2 }, -- ice
			[4] = { itemId = 1017, count = 1 }, -- oak_sapling
			[5] = { itemId = 3132, count = 2 }, -- melon_slice
			[6] = { itemId = 1232, count = 1 }, -- sugar_cane
			[7] = { itemId = 1230, count = 1 }, -- cactus
			[8] = { itemId = 3127, count = 2 }, -- bone
		},
		viewers = {},
	}
end

local function createSpawnerState(bx: number, by: number, bz: number, mobKind: string?): SpawnerState
	local sKey = blockCoordKey(bx, by, bz)
	return {
		key = sKey,
		bx = bx,
		by = by,
		bz = bz,
		mobKind = mobKind,
		delay = SPAWNER_INIT_DELAY,
		minDelay = SPAWNER_MIN_DELAY,
		maxDelay = SPAWNER_MAX_DELAY,
		spawnCount = SPAWNER_SPAWN_COUNT,
		maxNearby = SPAWNER_MAX_NEARBY,
		playerRange = SPAWNER_PLAYER_RANGE,
		spawnRange = SPAWNER_SPAWN_RANGE,
	}
end

function WorldApi.ensureWorldLoaded(
	worldId: string,
	name: string,
	seed: number,
	format: string,
	savedBlocks: { [string]: number }?,
	savedChests: { [string]: { [string]: InventoryTypes.ItemStack } }?,
	savedSpawners: { [string]: string }?,
	savedBeds: { [string]: SavedBedEntry }?,
	savedRespawns: { [string]: RespawnPoint }?,
	savedBeacons: { [string]: any }?
): LoadedWorld
	local existing = loadedByWorldId[worldId]
	if existing then
		WorldApi.ensureChunk(existing.originCX, existing.originCZ)
		return existing
	end
	local slotIdx = nextSlotIndex
	nextSlotIndex += 1
	local originCX = slotIdx * SLOT_CHUNKS
	local blocksCopy: { [string]: number } = {}
	if savedBlocks then
		for k, v in savedBlocks do
			blocksCopy[k] = v
		end
	end
	local lw: LoadedWorld = {
		worldId = worldId,
		name = name,
		seed = seed,
		format = format,
		slotIndex = slotIdx,
		originCX = originCX,
		originCZ = 0,
		originBX = originCX * CHUNK_SIZE,
		originBZ = 0,
		dirtyBlocks = blocksCopy,
		dirty = false,
	}
	loadedByWorldId[worldId] = lw
	loadedBySlot[slotIdx] = lw

	if type(savedChests) == "table" then
		for relKey, rawSlots in savedChests do
			local sx, sy, sz = string.match(relKey, "^(%-?%d+),(%-?%d+),(%-?%d+)$")
			if sx and sy and sz and type(rawSlots) == "table" then
				local rx = (tonumber(sx) :: number) + lw.originBX
				local ry = tonumber(sy) :: number
				local rz = (tonumber(sz) :: number) + lw.originBZ
				local cKey = blockCoordKey(rx, ry, rz)
				local parsed: { [number]: InventoryTypes.ItemStack } = {}
				for idxStr, st in rawSlots do
					local idx = tonumber(idxStr)
					if idx and idx >= 1 and idx <= 27 and type(st) == "table" and type(st.itemId) == "number" and type(st.count) == "number" and st.count > 0 then
						parsed[idx] = { itemId = st.itemId, count = st.count, durability = st.durability }
					end
				end
				chests[cKey] = { key = cKey, bx = rx, by = ry, bz = rz, slots = parsed, viewers = {} }
			end
		end
	elseif format == "skyblock" then
		seedSkyblockStarterChest(lw)
		lw.dirty = true
	end

	if type(savedBeds) == "table" then
		for relKey, rawBed in savedBeds do
			local sx, sy, sz = string.match(relKey, "^(%-?%d+),(%-?%d+),(%-?%d+)$")
			if sx and sy and sz and type(rawBed) == "table" and FACING_DIRS[rawBed.facing] and (rawBed.part == "head" or rawBed.part == "foot") then
				local rx = (tonumber(sx) :: number) + lw.originBX
				local ry = tonumber(sy) :: number
				local rz = (tonumber(sz) :: number) + lw.originBZ
				local bKey = blockCoordKey(rx, ry, rz)
				beds[bKey] = {
					key = bKey,
					bx = rx,
					by = ry,
					bz = rz,
					facing = rawBed.facing,
					part = rawBed.part :: BedHalf,
					occupiedBy = nil,
				}
			end
		end
	end

	if type(savedRespawns) == "table" then
		local parsedResp: { [number]: RespawnPoint } = {}
		for uidStr, rp in savedRespawns do
			local uid = tonumber(uidStr)
			if uid and type(rp) == "table" and type(rp.bx) == "number" and type(rp.by) == "number" and type(rp.bz) == "number" then
				parsedResp[uid] = {
					bx = rp.bx + lw.originBX,
					by = rp.by,
					bz = rp.bz + lw.originBZ,
				}
			end
		end
		bedRespawns[worldId] = parsedResp
	end

	if type(savedSpawners) == "table" then
		for relKey, mobKind in savedSpawners do
			local sx, sy, sz = string.match(relKey, "^(%-?%d+),(%-?%d+),(%-?%d+)$")
			if sx and sy and sz and type(mobKind) == "string" and mobKind ~= "" then
				local rx = (tonumber(sx) :: number) + lw.originBX
				local ry = tonumber(sy) :: number
				local rz = (tonumber(sz) :: number) + lw.originBZ
				local st = createSpawnerState(rx, ry, rz, mobKind)
				spawners[st.key] = st
			end
		end
	end
	BeaconService.loadWorldBeacons(lw, savedBeacons)

	WorldApi.ensureChunk(lw.originCX, lw.originCZ)
	return lw
end

function WorldApi.exportWorldChests(worldId: string): { [string]: { [string]: InventoryTypes.ItemStack } }?
	local lw = loadedByWorldId[worldId]
	if not lw then
		return nil
	end
	local out: { [string]: { [string]: InventoryTypes.ItemStack } } = {}
	for _, c in chests do
		if slotForChunk(math.floor(c.bx / CHUNK_SIZE)) == lw.slotIndex then
			local relKey = blockCoordKey(c.bx - lw.originBX, c.by, c.bz - lw.originBZ)
			local slotMap: { [string]: InventoryTypes.ItemStack } = {}
			for idx = 1, 27 do
				local st = c.slots[idx]
				if st and st.count > 0 then
					slotMap[tostring(idx)] = { itemId = st.itemId, count = st.count, durability = st.durability }
				end
			end
			out[relKey] = slotMap
		end
	end
	return out
end

function WorldApi.exportWorldSpawners(worldId: string): { [string]: string }?
	local lw = loadedByWorldId[worldId]
	if not lw then
		return nil
	end
	local out: { [string]: string } = {}
	for _, sp in spawners do
		if sp.mobKind and slotForChunk(math.floor(sp.bx / CHUNK_SIZE)) == lw.slotIndex then
			local relKey = blockCoordKey(sp.bx - lw.originBX, sp.by, sp.bz - lw.originBZ)
			out[relKey] = sp.mobKind
		end
	end
	return out
end

function WorldApi.getLoadedWorld(worldId: string): LoadedWorld?
	return loadedByWorldId[worldId]
end

function WorldApi.getWorldSpawnStud(worldId: string): Vector3
	local lw = loadedByWorldId[worldId]
	if not lw then
		return Vector3.new(0, (McConstants.SEA_LEVEL + 3) * BSIZE, 0)
	end
	WorldApi.ensureChunk(lw.originCX, lw.originCZ)
	local bx = lw.originBX + WorldGen.SKYBLOCK_SPAWN_LX
	local bz = lw.originBZ + WorldGen.SKYBLOCK_SPAWN_LZ
	local topY = WorldApi.getHighestSolidY(bx, bz)
	local sx, sy, sz = McConstants.blockToStud(bx, topY + 1, bz)
	return Vector3.new(sx, sy + 2.5, sz)
end

function WorldApi.markWorldSaved(worldId: string)
	local lw = loadedByWorldId[worldId]
	if lw then
		lw.dirty = false
	end
end

function WorldApi.exportWorldBeds(worldId: string): { [string]: SavedBedEntry }
	local lw = loadedByWorldId[worldId]
	local out: { [string]: SavedBedEntry } = {}
	if not lw then return out end
	for _, b in beds do
		if slotForChunk(math.floor(b.bx / CHUNK_SIZE)) == lw.slotIndex then
			local relKey = blockCoordKey(b.bx - lw.originBX, b.by, b.bz - lw.originBZ)
			out[relKey] = { facing = b.facing, part = b.part }
		end
	end
	return out
end

function WorldApi.exportWorldRespawns(worldId: string): { [string]: RespawnPoint }
	local lw = loadedByWorldId[worldId]
	local out: { [string]: RespawnPoint } = {}
	if not lw then return out end
	local map = bedRespawns[worldId]
	if map then
		for uid, rp in map do
			out[tostring(uid)] = {
				bx = rp.bx - lw.originBX,
				by = rp.by,
				bz = rp.bz - lw.originBZ,
			}
		end
	end
	return out
end

function WorldApi.getPlayerRespawnStud(player: Player, worldId: string): (Vector3?, boolean)
	local map = bedRespawns[worldId]
	local rp = map and map[player.UserId]
	if not rp then
		return nil, false
	end
	WorldApi.ensureChunk(math.floor(rp.bx / CHUNK_SIZE), math.floor(rp.bz / CHUNK_SIZE))
	local id = WorldApi.getBlock(rp.bx, rp.by, rp.bz)
	if BlockData.isBed(id) then
		local hx, hy, hz, bed = resolveHeadCoord(rp.bx, rp.by, rp.bz)
		local facing = if bed then bed.facing else "north"
		local stand = findBedStandUpPos(hx, hy, hz, facing)
		if stand then
			return stand, false
		end
	elseif id == 1823 then
		local rKey = blockCoordKey(rp.bx, rp.by, rp.bz)
		local meta = blockMeta[rKey]
		local charges = if meta then (tonumber(meta.charges) or 0) else 0
		if charges > 0 then
			meta = meta or {}
			meta.charges = charges - 1
			blockMeta[rKey] = meta
			syncBlockVisual(rp.bx, rp.by, rp.bz)
			return Vector3.new(McConstants.blockToStud(rp.bx, rp.by + 1, rp.bz)), false
		end
	end
	Remotes.WorldAction:FireClient(player, "BedStatus", "Your home bed or respawn anchor was missing or obstructed")
	return nil, true
end

function WorldApi.tickSleep()
	if next(sleepingPlayers) == nil then return end
	local wakeList: { Player } = {}
	local worldGroups: { [string]: { SleepingInfo } } = {}
	for p, info in sleepingPlayers do
		local char = p.Parent and p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local alive = hum ~= nil and hum.Health > 0
		local bedHere = BlockData.isBed(WorldApi.getBlock(info.hx, info.hy, info.hz))
		if not p.Parent or not alive or not bedHere or not WorldApi.isSleepTime() then
			table.insert(wakeList, p)
		else
			info.ticks += 1
			local grp = worldGroups[info.worldId]
			if not grp then
				grp = {}
				worldGroups[info.worldId] = grp
			end
			table.insert(grp, info)
		end
	end
	for _, p in wakeList do
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		WorldApi.wakePlayer(p, hum ~= nil and hum.Health > 0, nil)
	end

	for wid, grp in worldGroups do
		local totalAlive = 0
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("ActiveWorldId") == wid then
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					totalAlive += 1
				end
			end
		end
		local allDeep = totalAlive > 0 and #grp >= totalAlive
		if allDeep then
			for _, info in grp do
				if info.ticks < SLEEP_WAKE_TICKS then
					allDeep = false
					break
				end
			end
		end
		if allDeep then
			dayTime = 0
			for _, info in grp do
				WorldApi.wakePlayer(info.player, true, nil)
			end
		else
			for _, info in grp do
				if info.ticks % 5 == 1 or info.ticks >= SLEEP_WAKE_TICKS then
					Remotes.WorldAction:FireClient(info.player, "SleepState", true, #grp, totalAlive, math.clamp(info.ticks / SLEEP_WAKE_TICKS, 0, 1))
				end
			end
		end
	end
end

function WorldApi.unloadWorld(worldId: string): boolean
	if not string.find(worldId, "::", 1, true) then
		WorldApi.unloadWorld(worldId .. "::nether")
		WorldApi.unloadWorld(worldId .. "::the_end")
	end
	local lw = loadedByWorldId[worldId]
	if not lw then
		return false
	end
	local targetSlot = lw.slotIndex
	for player, viewer in chestLidViewers do
		if slotForChunk(math.floor(viewer.bx / CHUNK_SIZE)) == targetSlot then
			WorldApi.closeFurnaceViewer(player)
			if viewer.open and player.Parent then Remotes.OpenContainer:FireClient(player, "None", nil, nil) end
		end
	end
	loadedByWorldId[worldId] = nil
	loadedBySlot[targetSlot] = nil

	local chunkKeysToDrop: { string } = {}
	for key in chunks do
		local scx = string.match(key, "^(%-?%d+),")
		local cx = if scx then tonumber(scx) else nil
		if cx and slotForChunk(cx) == targetSlot then
			table.insert(chunkKeysToDrop, key)
		end
	end
	for key in chunkFolders do
		if not chunks[key] then
			local scx = string.match(key, "^(%-?%d+),")
			local cx = if scx then tonumber(scx) else nil
			if cx and slotForChunk(cx) == targetSlot then
				table.insert(chunkKeysToDrop, key)
			end
		end
	end

	for _, key in chunkKeysToDrop do
		local folder = chunkFolders[key]
		if folder then
			folder:Destroy()
		end
		chunkFolders[key] = nil
		chunkParts[key] = nil
		chunks[key] = nil
	end

	for ck, lightPart in activeCellLights do
		if not lightPart.Parent then
			activeCellLights[ck] = nil
		end
	end

	local function pruneCoordMap(map: { [string]: any }, isFurnace: boolean?)
		local dropKeys: { string } = {}
		for k in map do
			local sbx = string.match(k, "^(%-?%d+),")
			local bx = if sbx then tonumber(sbx) else nil
			if bx and slotForChunk(math.floor(bx / CHUNK_SIZE)) == targetSlot then
				table.insert(dropKeys, k)
			end
		end
		for _, k in dropKeys do
			if isFurnace and type(map[k]) == "table" and type(map[k].viewers) == "table" then
				table.clear(map[k].viewers)
			end
			map[k] = nil
		end
	end

	pruneCoordMap(fluidLevels)
	pruneCoordMap(fluidPending)
	pruneCoordMap(furnaces, true)
	pruneCoordMap(chests, true)
	pruneCoordMap(spawners)
	pruneCoordMap(beds)
	pruneCoordMap(saplingCoords)
	pruneCoordMap(pendingLeafChecks)
	pruneCoordMap(blockMeta)
	pruneCoordMap(campfires)
	local sleepDrop: { Player } = {}
	for p, info in sleepingPlayers do
		if info.worldId == worldId then
			table.insert(sleepDrop, p)
		end
	end
	for _, p in sleepDrop do
		WorldApi.wakePlayer(p, false, nil)
	end
	bedRespawns[worldId] = nil
	FireSystem.pruneSlot(targetSlot, slotForChunk)
	WorldPhysicsService.pruneSlot(targetSlot, slotForChunk)
	BeaconService.pruneSlot(targetSlot, slotForChunk)

	return true
end

function WorldApi.isPosOnBed(pos: Vector3): boolean
	if not worldFolder then return false end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { worldFolder }
	local hit = workspace:Raycast(pos, Vector3.new(0, -6.0, 0), params)
	if hit and hit.Instance then
		local bid = tonumber(hit.Instance:GetAttribute("BlockId")) or 0
		return BlockData.isBed(bid)
	end
	return false
end

function WorldApi.getHighestSolidY(bx: number, bz: number): number
	for y = HEIGHT - 1, 0, -1 do
		local id = WorldApi.getBlock(bx, y, bz)
		local def = BlockData.get(id)
		if def and def.solid then
			return y
		end
	end
	return McConstants.SEA_LEVEL
end

function WorldApi.isFluidAtWorldPos(pos: Vector3, fluidId: number): boolean
	local bx, by, bz = McConstants.studToBlock(pos.X, pos.Y, pos.Z)
	return WorldApi.getBlock(bx, by, bz) == fluidId
end

function WorldApi.isWaterAtWorldPos(pos: Vector3): boolean
	return WorldApi.isFluidAtWorldPos(pos, BlockData.WATER)
end

function WorldApi.isLavaAtWorldPos(pos: Vector3): boolean
	return WorldApi.isFluidAtWorldPos(pos, BlockData.LAVA)
end

function WorldApi.getFluidFlowAtWorldPos(pos: Vector3): Vector3
	local bx, by, bz = McConstants.studToBlock(pos.X, pos.Y, pos.Z)
	local id = WorldApi.getBlock(bx, by, bz)
	if not BlockData.isFluid(id) then
		return Vector3.zero
	end
	local lvl = getFluidLevel(bx, by, bz)
	local fx, fy, fz = FluidGeometry.computeFlowVector(id, lvl, getFluidAtForGeom, isSolidForGeom, bx, by, bz)
	return Vector3.new(fx, fy, fz)
end

local HORIZ_DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function isChunkLoadedForBlock(bx: number, bz: number): boolean
	local cx, cz = toChunkLocal(bx, bz)
	return WorldApi.hasChunk(cx, cz)
end

local function fluidAmountFromLevel(lvl: number): number
	if lvl == 0 or lvl >= 8 then
		return 8
	end
	return math.max(0, 8 - lvl)
end

local function isFluidReplaceable(id: number): boolean
	if id == BlockData.AIR or BlockData.isFluid(id) then
		return true
	end
	local def = BlockData.get(id)
	return def ~= nil and not def.solid and def.interact == nil and (def.light or 0) == 0
end

local function popReplaceableDrop(bx: number, by: number, bz: number, id: number)
	if id == BlockData.AIR or BlockData.isFluid(id) then return end
	local def = BlockData.get(id)
	if def and def.dropItemId then
		local sx, sy, sz = McConstants.blockToStud(bx, by, bz)
		ServerInventory.spawnDrop(Vector3.new(sx, sy, sz), def.dropItemId, def.dropCount or 1)
	end
end

local function scheduleFluidCell(bx: number, by: number, bz: number)
	if by < 1 or by >= HEIGHT or not isChunkLoadedForBlock(bx, bz) then return end
	local id = WorldApi.getBlock(bx, by, bz)
	if not BlockData.isFluid(id) then return end
	local delay = if id == BlockData.LAVA then LAVA_TICK_DELAY else WATER_TICK_DELAY
	local due = fluidTick + delay
	local k = blockCoordKey(bx, by, bz)
	local cur = fluidPending[k]
	if not cur or due < cur.dueTick then
		fluidPending[k] = { bx = bx, by = by, bz = bz, dueTick = due }
	end
end

local function scheduleFluidAndNeighbors(bx: number, by: number, bz: number)
	scheduleFluidCell(bx, by, bz)
	for _, d in DIRS do
		scheduleFluidCell(bx + d[1], by + d[2], bz + d[3])
	end
end

local function checkLavaWaterReactionAt(bx: number, by: number, bz: number): boolean
	if WorldApi.getBlock(bx, by, bz) ~= BlockData.LAVA then
		return false
	end
	-- LiquidBlock.shouldSpreadLiquid: UP and horizontal water contact turns source -> Obsidian, flowing -> Cobblestone
	for _, d in { { 0, 1, 0 }, { 1, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 }, { 0, 0, -1 } } do
		if WorldApi.getBlock(bx + d[1], by + d[2], bz + d[3]) == BlockData.WATER then
			local outId = if getFluidLevel(bx, by, bz) == 0 then BlockData.OBSIDIAN else BlockData.COBBLESTONE
			WorldApi.setBlock(bx, by, bz, outId)
			return true
		end
	end
	return false
end

local function setFluidBlock(bx: number, by: number, bz: number, id: number, level: number)
	if by < 1 or by >= HEIGHT or not isChunkLoadedForBlock(bx, bz) then return end
	local oldId = WorldApi.getBlock(bx, by, bz)
	local oldLvl = getFluidLevel(bx, by, bz)
	local cleanLevel = if BlockData.isFluid(id) then math.clamp(level, 0, 8) else 0
	if oldId == id and (not BlockData.isFluid(id) or oldLvl == cleanLevel) then
		return
	end

	local k = blockCoordKey(bx, by, bz)
	fluidLevels[k] = if BlockData.isFluid(id) and cleanLevel > 0 then cleanLevel else nil
	if oldId ~= id then
		popReplaceableDrop(bx, by, bz, oldId)
		WorldApi.setBlock(bx, by, bz, id)
	else
		syncBlockVisual(bx, by, bz)
		refreshFluidRing(bx, by, bz)
		scheduleFluidAndNeighbors(bx, by, bz)
	end
end

onBlockChangedForFluids = function(bx: number, by: number, bz: number, newId: number)
	if newId == BlockData.WATER or newId == BlockData.LAVA then
		checkLavaWaterReactionAt(bx, by, bz)
	end
	for _, d in DIRS do
		local nx, ny, nz = bx + d[1], by + d[2], bz + d[3]
		if WorldApi.getBlock(nx, ny, nz) == BlockData.LAVA then
			checkLavaWaterReactionAt(nx, ny, nz)
		end
	end
	scheduleFluidAndNeighbors(bx, by, bz)
end

local function canFluidSpreadInto(id: number): boolean
	return not BlockData.isFluid(id) and isFluidReplaceable(id)
end

local function isWaterHole(fluidId: number, x: number, y: number, z: number): boolean
	if y <= 1 or not isChunkLoadedForBlock(x, z) then return false end
	local bid = WorldApi.getBlock(x, y - 1, z)
	return bid == fluidId or canFluidSpreadInto(bid)
end

local function slopeDistanceToHole(fluidId: number, sx: number, sy: number, sz: number, maxDist: number, prevDx: number, prevDz: number, depth: number): number
	local best = 1000
	for _, d in HORIZ_DIRS do
		if d[1] == -prevDx and d[2] == -prevDz then continue end
		local nx, nz = sx + d[1], sz + d[2]
		if not isChunkLoadedForBlock(nx, nz) then continue end
		local nid = WorldApi.getBlock(nx, sy, nz)
		if nid ~= fluidId and not canFluidSpreadInto(nid) then continue end
		if isWaterHole(fluidId, nx, sy, nz) then
			return depth
		end
		if depth < maxDist then
			local sub = slopeDistanceToHole(fluidId, nx, sy, nz, maxDist, d[1], d[2], depth + 1)
			if sub < best then best = sub end
		end
	end
	return best
end

local function processFluidCell(bx: number, by: number, bz: number)
	if by < 1 or by >= HEIGHT or not isChunkLoadedForBlock(bx, bz) then return end
	local id = WorldApi.getBlock(bx, by, bz)
	if not BlockData.isFluid(id) then return end
	if checkLavaWaterReactionAt(bx, by, bz) then return end

	local dropOff = if id == BlockData.LAVA then LAVA_DROP_OFF else WATER_DROP_OFF
	local slopeDist = if id == BlockData.LAVA then LAVA_SLOPE_DIST else WATER_SLOPE_DIST
	local lvl = getFluidLevel(bx, by, bz)

	local sourceNeighbors = 0
	if lvl > 0 then
		-- FlowingFluid.getNewLiquid
		local maxAmount = 0
		for _, d in HORIZ_DIRS do
			local nx, nz = bx + d[1], bz + d[2]
			if WorldApi.getBlock(nx, by, nz) == id then
				local nl = getFluidLevel(nx, by, nz)
				if nl == 0 then
					sourceNeighbors += 1
				end
				local amt = fluidAmountFromLevel(nl)
				if amt > maxAmount then maxAmount = amt end
			end
		end

		local expectedLvl: number? = nil
		if id == BlockData.WATER and sourceNeighbors >= 2 then
			local belowId = WorldApi.getBlock(bx, by - 1, bz)
			local belowDef = BlockData.get(belowId)
			if (belowDef and belowDef.solid) or (belowId == BlockData.WATER and getFluidLevel(bx, by - 1, bz) == 0) then
				expectedLvl = 0
			end
		end
		if expectedLvl == nil then
			if WorldApi.getBlock(bx, by + 1, bz) == id then
				expectedLvl = 8
			else
				local decAmt = maxAmount - dropOff
				if decAmt > 0 then
					expectedLvl = 8 - decAmt
				end
			end
		end

		if expectedLvl == nil then
			setFluidBlock(bx, by, bz, BlockData.AIR, 0)
			return
		elseif expectedLvl ~= lvl then
			setFluidBlock(bx, by, bz, id, expectedLvl)
			if expectedLvl > 0 and expectedLvl > lvl then
				return
			end
			lvl = expectedLvl
		end
	else
		for _, d in HORIZ_DIRS do
			if WorldApi.getBlock(bx + d[1], by, bz + d[2]) == id and getFluidLevel(bx + d[1], by, bz + d[2]) == 0 then
				sourceNeighbors += 1
			end
		end
	end

	-- Vertical drop (FlowingFluid.spread)
	local spreadSide = true
	if by > 1 then
		local belowId = WorldApi.getBlock(bx, by - 1, bz)
		if id == BlockData.LAVA and belowId == BlockData.WATER then
			setFluidBlock(bx, by - 1, bz, BlockData.STONE, 0)
			return
		elseif id == BlockData.WATER and belowId == BlockData.LAVA then
			checkLavaWaterReactionAt(bx, by - 1, bz)
		elseif canFluidSpreadInto(belowId) then
			setFluidBlock(bx, by - 1, bz, id, 8)
			if sourceNeighbors < 3 and belowId ~= id then
				spreadSide = false
			elseif belowId == id and getFluidLevel(bx, by - 1, bz) == 8 then
				-- Flowing down continuously onto falling column: wait until floor is hit unless source
				if lvl > 0 then spreadSide = false end
			end
		elseif belowId == id then
			if sourceNeighbors < 3 and getFluidLevel(bx, by - 1, bz) == 8 and lvl > 0 then
				spreadSide = false
			end
		end
	end

	if not spreadSide then return end

	local nextAmt = fluidAmountFromLevel(lvl) - dropOff
	if nextAmt <= 0 then return end
	local nextLvl = 8 - nextAmt

	-- Slope distance pathing toward drops
	local dirDist: { number } = table.create(4, 1000)
	local minDist = 1000
	for i, d in HORIZ_DIRS do
		local nx, nz = bx + d[1], bz + d[2]
		if not isChunkLoadedForBlock(nx, nz) then continue end
		local nid = WorldApi.getBlock(nx, by, nz)
		if id == BlockData.WATER and nid == BlockData.LAVA then
			checkLavaWaterReactionAt(nx, by, nz)
			continue
		elseif nid ~= id and not canFluidSpreadInto(nid) then
			continue
		elseif isWaterHole(id, nx, by, nz) then
			dirDist[i] = 0
			minDist = 0
		else
			local dist = slopeDistanceToHole(id, nx, by, nz, slopeDist, d[1], d[2], 1)
			dirDist[i] = dist
			if dist < minDist then minDist = dist end
		end
	end

	for i, d in HORIZ_DIRS do
		if dirDist[i] <= minDist then
			local nx, nz = bx + d[1], bz + d[2]
			if not isChunkLoadedForBlock(nx, nz) then continue end
			local nid = WorldApi.getBlock(nx, by, nz)
			if canFluidSpreadInto(nid) or (nid == id and getFluidLevel(nx, by, nz) > nextLvl and getFluidLevel(nx, by, nz) ~= 8) then
				setFluidBlock(nx, by, nz, id, nextLvl)
			end
		end
	end
end

function WorldApi.tickFluids()
	fluidTick += 1
	local dueKeys: { string } = {}
	for k, entry in fluidPending do
		if entry.dueTick <= fluidTick then
			table.insert(dueKeys, k)
			if #dueKeys >= 128 then
				break
			end
		end
	end
	if #dueKeys == 0 then return end
	local batch: { { bx: number, by: number, bz: number } } = table.create(#dueKeys)
	for _, k in dueKeys do
		local entry = fluidPending[k]
		fluidPending[k] = nil
		if entry then
			table.insert(batch, entry)
		end
	end
	for _, entry in batch do
		processFluidCell(entry.bx, entry.by, entry.bz)
	end
end

function WorldApi.raycastVoxel(origin: Vector3, dir: Vector3, maxStuds: number, sourceFluidsOnly: boolean): { bx: number, by: number, bz: number, id: number, nx: number, ny: number, nz: number }?
	if dir.Magnitude < 1e-4 then return nil end
	local u = dir.Unit
	local ox, oy, oz = origin.X / BSIZE, origin.Y / BSIZE, origin.Z / BSIZE
	local bx, by, bz = math.floor(ox), math.floor(oy), math.floor(oz)

	if sourceFluidsOnly then
		local sid = WorldApi.getBlock(bx, by, bz)
		if BlockData.isFluid(sid) and getFluidLevel(bx, by, bz) == 0 then
			return { bx = bx, by = by, bz = bz, id = sid, nx = 0, ny = 1, nz = 0 }
		end
	end

	local stepX = if u.X > 0 then 1 elseif u.X < 0 then -1 else 0
	local stepY = if u.Y > 0 then 1 elseif u.Y < 0 then -1 else 0
	local stepZ = if u.Z > 0 then 1 elseif u.Z < 0 then -1 else 0
	local tDeltaX = if stepX ~= 0 then math.abs(1 / u.X) else math.huge
	local tDeltaY = if stepY ~= 0 then math.abs(1 / u.Y) else math.huge
	local tDeltaZ = if stepZ ~= 0 then math.abs(1 / u.Z) else math.huge
	local tMaxX = if stepX > 0 then (bx + 1 - ox) * tDeltaX elseif stepX < 0 then (ox - bx) * tDeltaX else math.huge
	local tMaxY = if stepY > 0 then (by + 1 - oy) * tDeltaY elseif stepY < 0 then (oy - by) * tDeltaY else math.huge
	local tMaxZ = if stepZ > 0 then (bz + 1 - oz) * tDeltaZ elseif stepZ < 0 then (oz - bz) * tDeltaZ else math.huge

	local maxBlocks = maxStuds / BSIZE
	local t = 0
	local nx, ny, nz = 0, 1, 0
	for _ = 1, 64 do
		if tMaxX <= tMaxY and tMaxX <= tMaxZ then
			t = tMaxX
			tMaxX += tDeltaX
			bx += stepX
			nx, ny, nz = -stepX, 0, 0
		elseif tMaxY <= tMaxZ then
			t = tMaxY
			tMaxY += tDeltaY
			by += stepY
			nx, ny, nz = 0, -stepY, 0
		else
			t = tMaxZ
			tMaxZ += tDeltaZ
			bz += stepZ
			nx, ny, nz = 0, 0, -stepZ
		end
		if t > maxBlocks then break end
		local id = WorldApi.getBlock(bx, by, bz)
		if sourceFluidsOnly then
			if BlockData.isFluid(id) then
				if getFluidLevel(bx, by, bz) == 0 then
					return { bx = bx, by = by, bz = bz, id = id, nx = nx, ny = ny, nz = nz }
				end
			elseif id ~= BlockData.AIR then
				return nil
			end
		elseif id ~= BlockData.AIR and not BlockData.isFluid(id) then
			return { bx = bx, by = by, bz = bz, id = id, nx = nx, ny = ny, nz = nz }
		end
	end
	return nil
end

local function canReach(player: Player, bx: number, by: number, bz: number): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return false end
	local sx, sy, sz = McConstants.blockToStud(bx, by, bz)
	local reach = (McConstants.BLOCK_REACH_BLOCKS + 1.5) * BSIZE
	return (root.Position - Vector3.new(sx, sy, sz)).Magnitude <= reach
end

local function isInsidePlayerBody(player: Player, bx: number, by: number, bz: number): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return false end
	local sx, sy, sz = McConstants.blockToStud(bx, by, bz)
	local dx = math.abs(root.Position.X - sx)
	local dy = math.abs(root.Position.Y - sy)
	local dz = math.abs(root.Position.Z - sz)
	return dx < BSIZE * 0.72 and dz < BSIZE * 0.72 and dy < BSIZE * 1.15
end

local function sendFurnaceUpdate(f: FurnaceState)
	local kind = f.kind or "furnace"
	local title = if kind == "smoker" then "Smoker" elseif kind == "blast_furnace" then "Blast Furnace" else "Furnace"
	local payload = {
		key = f.key,
		kind = kind,
		title = title,
		input = f.input,
		fuel = f.fuel,
		output = f.output,
		burnTime = f.burnTime,
		burnTotal = f.burnTotal,
		cookTime = f.cookTime,
		cookTotal = f.cookTotal,
	}
	for p in f.viewers do
		if p.Parent then
			Remotes.OpenContainer:FireClient(p, "Furnace", f.key, payload)
		else
			f.viewers[p] = nil
		end
	end
end

local function getOrCreateFurnace(bx: number, by: number, bz: number, kindOverride: ("furnace" | "smoker" | "blast_furnace")?): FurnaceState
	local key = blockCoordKey(bx, by, bz)
	local f = furnaces[key]
	local bid = WorldApi.getBlock(bx, by, bz)
	local detectedKind: "furnace" | "smoker" | "blast_furnace" = kindOverride
		or (if bid == 1755 then "smoker" elseif bid == 1756 then "blast_furnace" else "furnace")
	if not f then
		f = {
			key = key,
			kind = detectedKind,
			input = nil,
			fuel = nil,
			output = nil,
			burnTime = 0,
			burnTotal = 0,
			cookTime = 0,
			cookTotal = if detectedKind == "furnace" then 200 else 100,
			pendingXp = 0,
			viewers = {},
		}
		furnaces[key] = f
	elseif not f.kind then
		f.kind = detectedKind
	end
	return f
end

function WorldApi.handleFurnaceSlot(player: Player, fKey: string, slotKind: string, button: number)
	if not WorldAccessService.checkModifyOrNotify(player) then
		return
	end
	local f = furnaces[fKey]
	local state = ServerInventory.getState(player)
	if not (f and state) then return end

	local cur = if slotKind == "input" then f.input elseif slotKind == "fuel" then f.fuel else f.output
	local carried = state.carried

	if slotKind == "output" then
		if cur then
			local took = false
			if not carried then
				state.carried = cur
				f.output = nil
				took = true
			elseif carried.itemId == cur.itemId then
				local def = InventoryTypes.Items[cur.itemId]
				local space = (def and def.maxStack or 64) - carried.count
				local take = math.min(space, cur.count)
				if take > 0 then
					carried.count += take
					cur.count -= take
					if cur.count <= 0 then f.output = nil end
					took = true
				end
			end
			if took and f.pendingXp > 0 then
				local whole = math.floor(f.pendingXp)
				local xp = whole + (if math.random() < (f.pendingXp - whole) then 1 else 0)
				f.pendingXp = 0
				if xp > 0 then
					PlayerStats.giveXp(player, xp)
				end
			end
			if took then
				AchievementsService.recordProgress(player, "smelt_item", 1)
			end
			ServerInventory.sync(player)
			sendFurnaceUpdate(f)
		end
		return
	end

	-- Input or Fuel slots
	local function setTarget(v: InventoryTypes.ItemStack?)
		if slotKind == "input" then
			f.input = v
		else
			f.fuel = v
		end
	end

	if button == 1 then
		if not carried and cur then
			local take = math.ceil(cur.count / 2)
			local copy = InventoryTypes.cloneStack(cur) :: InventoryTypes.ItemStack
			copy.count = take
			state.carried = copy
			cur.count -= take
			if cur.count <= 0 then setTarget(nil) end
		elseif carried then
			if slotKind == "fuel" and not RecipeData.FuelTicks[carried.itemId] then return end
			if not cur then
				local one = InventoryTypes.cloneStack(carried) :: InventoryTypes.ItemStack
				one.count = 1
				setTarget(one)
				carried.count -= 1
				if carried.count <= 0 then state.carried = nil end
			elseif InventoryTypes.canMergeStacks(cur, carried) then
				local def = InventoryTypes.Items[cur.itemId]
				if def and cur.count < def.maxStack then
					cur.count += 1
					carried.count -= 1
					if carried.count <= 0 then state.carried = nil end
				end
			end
		end
	else
		if not carried and cur then
			state.carried = cur
			setTarget(nil)
		elseif carried then
			if slotKind == "fuel" and not RecipeData.FuelTicks[carried.itemId] then return end
			if not cur then
				setTarget(carried)
				state.carried = nil
			elseif InventoryTypes.canMergeStacks(cur, carried) then
				local def = InventoryTypes.Items[cur.itemId]
				local space = (def and def.maxStack or 64) - cur.count
				local add = math.min(space, carried.count)
				cur.count += add
				carried.count -= add
				if carried.count <= 0 then state.carried = nil end
			else
				setTarget(carried)
				state.carried = cur
			end
		end
	end

	ServerInventory.sync(player)
	sendFurnaceUpdate(f)
end

local function sendChestUpdate(c: ChestState)
	local payloadSlots: { [string]: InventoryTypes.ItemStack } = {}
	for i = 1, 27 do
		local st = c.slots[i]
		if st and st.count > 0 then
			payloadSlots[tostring(i)] = st
		end
	end
	local payload = { key = c.key, title = c.title or "Chest", slots = payloadSlots }
	for p in c.viewers do
		if p.Parent then
			Remotes.OpenContainer:FireClient(p, "Chest", c.key, payload)
		else
			c.viewers[p] = nil
		end
	end
end

local function getOrCreateChest(bx: number, by: number, bz: number, title: string?): ChestState
	local key = blockCoordKey(bx, by, bz)
	local c = chests[key]
	if not c then
		c = { key = key, bx = bx, by = by, bz = bz, title = title or "Chest", slots = {}, viewers = {} }
		chests[key] = c
	elseif title and not c.title then
		c.title = title
	end
	return c
end

local function cloneStack(st: InventoryTypes.ItemStack): InventoryTypes.ItemStack
	return InventoryTypes.cloneStack(st) :: InventoryTypes.ItemStack
end

local function canStacksMerge(a: InventoryTypes.ItemStack, b: InventoryTypes.ItemStack): boolean
	return InventoryTypes.canMergeStacks(a, b)
end

local function depositIntoRange(slotsMap: { [number]: InventoryTypes.ItemStack }, minIdx: number, maxIdx: number, stack: InventoryTypes.ItemStack): boolean
	local def = InventoryTypes.Items[stack.itemId]
	local maxStack = (def and def.maxStack) or 64
	if stack.durability == nil then
		for i = minIdx, maxIdx do
			local cur = slotsMap[i]
			if cur and canStacksMerge(cur, stack) and cur.count < maxStack then
				local move = math.min(maxStack - cur.count, stack.count)
				cur.count += move
				stack.count -= move
				if stack.count <= 0 then return true end
			end
		end
	end
	for i = minIdx, maxIdx do
		if not slotsMap[i] then
			slotsMap[i] = cloneStack(stack)
			stack.count = 0
			return true
		end
	end
	return false
end

function WorldApi.handleChestSlot(player: Player, cKey: string, slotIndex: number, button: number, shift: boolean?)
	local c = chests[cKey]
	if not c or not c.viewers[player] then return end
	if not WorldAccessService.checkModifyOrNotify(player) then
		c.viewers[player] = nil
		return
	end
	if slotIndex < 1 or slotIndex > 27 then return end
	local state = ServerInventory.getState(player)
	if not state then return end

	local cur = c.slots[slotIndex]
	if shift and cur then
		-- Quick move Chest -> Player inventory (10..36 then 1..9)
		local moving = cloneStack(cur)
		depositIntoRange(state.slots, 10, 36, moving)
		if moving.count > 0 then
			depositIntoRange(state.slots, 1, 9, moving)
		end
		if moving.count <= 0 then
			c.slots[slotIndex] = nil
		else
			c.slots[slotIndex] = moving
		end
	else
		local carried = state.carried
		if button == 1 then
			if not carried and cur then
				local take = math.ceil(cur.count / 2)
				local copy = cloneStack(cur)
				copy.count = take
				state.carried = copy
				cur.count -= take
				if cur.count <= 0 then c.slots[slotIndex] = nil end
			elseif carried then
				if not cur then
					local one = cloneStack(carried)
					one.count = 1
					c.slots[slotIndex] = one
					carried.count -= 1
					if carried.count <= 0 then state.carried = nil end
				elseif canStacksMerge(cur, carried) then
					local def = InventoryTypes.Items[cur.itemId]
					if def and cur.count < def.maxStack then
						cur.count += 1
						carried.count -= 1
						if carried.count <= 0 then state.carried = nil end
					end
				else
					c.slots[slotIndex] = carried
					state.carried = cur
				end
			end
		else
			if not carried and cur then
				state.carried = cur
				c.slots[slotIndex] = nil
			elseif carried then
				if not cur then
					c.slots[slotIndex] = carried
					state.carried = nil
				elseif canStacksMerge(cur, carried) then
					local def = InventoryTypes.Items[cur.itemId]
					local space = (def and def.maxStack or 64) - cur.count
					local add = math.min(space, carried.count)
					cur.count += add
					carried.count -= add
					if carried.count <= 0 then state.carried = nil end
				else
					c.slots[slotIndex] = carried
					state.carried = cur
				end
			end
		end
	end

	local lw = worldForChunk(math.floor(c.bx / CHUNK_SIZE))
	if lw then lw.dirty = true end
	ServerInventory.sync(player)
	sendChestUpdate(c)
end

function WorldApi.quickCraftContainer(
	player: Player,
	containerKind: string,
	containerKey: string,
	mode: number,
	targets: { { kind: string, key: any } }
)
	if mode ~= 0 and mode ~= 1 then return end
	if type(targets) ~= "table" or #targets == 0 then return end
	local state = ServerInventory.getState(player)
	if not state or not state.carried or state.carried.count <= 0 then return end

	local c: ChestState? = nil
	local f: FurnaceState? = nil
	if containerKind == "Chest" then
		c = chests[containerKey]
		if not c or not c.viewers[player] then return end
		if not WorldAccessService.checkModifyOrNotify(player) then
			c.viewers[player] = nil
			return
		end
	elseif containerKind == "Furnace" then
		f = furnaces[containerKey]
		if not f or not f.viewers[player] then return end
		if not WorldAccessService.checkModifyOrNotify(player) then
			f.viewers[player] = nil
			return
		end
	else
		return
	end

	local carried = state.carried
	local def = InventoryTypes.Items[carried.itemId]
	local maxStack = (def and def.maxStack) or 64

	local seen: { [string]: boolean } = {}
	type TargetEntry = { kind: string, key: any, cur: InventoryTypes.ItemStack? }
	local valid: { TargetEntry } = {}

	local function isEligible(cur: InventoryTypes.ItemStack?): boolean
		if not cur then return true end
		if cur.durability ~= nil or carried.durability ~= nil then return false end
		return canStacksMerge(cur, carried) and cur.count < maxStack
	end

	for _, raw in targets do
		if type(raw) ~= "table" then continue end
		local tKind = raw.kind
		local tKey = raw.key
		local uid = tostring(tKind) .. ":" .. tostring(tKey)
		if seen[uid] then continue end

		if tKind == "inv" and type(tKey) == "number" then
			local slot = math.floor(tKey)
			if slot == tKey and slot >= 1 and slot <= 36 then
				local cur = state.slots[slot]
				if isEligible(cur) then
					seen[uid] = true
					table.insert(valid, { kind = "inv", key = slot, cur = cur })
				end
			end
		elseif tKind == "chest" and c and type(tKey) == "number" then
			local slot = math.floor(tKey)
			if slot == tKey and slot >= 1 and slot <= 27 then
				local cur = c.slots[slot]
				if isEligible(cur) then
					seen[uid] = true
					table.insert(valid, { kind = "chest", key = slot, cur = cur })
				end
			end
		elseif tKind == "furnace" and f and (tKey == "input" or tKey == "fuel") then
			if tKey == "fuel" and not RecipeData.FuelTicks[carried.itemId] then continue end
			local cur = if tKey == "input" then f.input else f.fuel
			if isEligible(cur) then
				seen[uid] = true
				table.insert(valid, { kind = "furnace", key = tKey, cur = cur })
			end
		end

		if #valid >= carried.count or #valid >= 63 then
			break
		end
	end

	if #valid == 0 then return end
	local perSlot = if mode == 0 then math.max(1, math.floor(carried.count / #valid)) else 1
	local chestChanged = false
	local furnaceChanged = false

	for _, entry in valid do
		if carried.count <= 0 then break end
		local cur = entry.cur
		local curCount = if cur then cur.count else 0
		local add = math.min(perSlot, maxStack - curCount, carried.count)
		if add > 0 then
			if cur then
				cur.count += add
			else
				local newStack = cloneStack({ itemId = carried.itemId, count = add, durability = carried.durability, potionId = carried.potionId })
				if entry.kind == "inv" then
					state.slots[entry.key :: number] = newStack
				elseif entry.kind == "chest" and c then
					c.slots[entry.key :: number] = newStack
				elseif entry.kind == "furnace" and f then
					if entry.key == "input" then f.input = newStack else f.fuel = newStack end
				end
			end
			if entry.kind == "chest" then chestChanged = true end
			if entry.kind == "furnace" then furnaceChanged = true end
			carried.count -= add
		end
	end

	if carried.count <= 0 then state.carried = nil end
	if chestChanged and c then
		local lw = worldForChunk(math.floor(c.bx / CHUNK_SIZE))
		if lw then lw.dirty = true end
		sendChestUpdate(c)
	end
	if furnaceChanged and f then
		sendFurnaceUpdate(f)
	end
	ServerInventory.sync(player)
end

function WorldApi.pickupAllContainer(player: Player, containerKind: string, containerKey: string)
	local state = ServerInventory.getState(player)
	if not state or not state.carried then return end
	local carried = state.carried
	if carried.count <= 0 or carried.durability ~= nil then return end
	local def = InventoryTypes.Items[carried.itemId]
	local maxStack = (def and def.maxStack) or 64
	if maxStack <= 1 or carried.count >= maxStack then return end

	local c: ChestState? = nil
	if containerKind == "Chest" then
		c = chests[containerKey]
		if not c or not c.viewers[player] then return end
		if not WorldAccessService.checkModifyOrNotify(player) then
			c.viewers[player] = nil
			return
		end
	elseif containerKind ~= "Furnace" then
		return
	end

	local chestChanged = false
	for pass = 1, 2 do
		local partialOnly = (pass == 1)
		if c then
			for i = 1, 27 do
				if carried.count >= maxStack then break end
				local cur = c.slots[i]
				if cur and cur.count > 0 and canStacksMerge(cur, carried) and (not partialOnly or cur.count < maxStack) then
					local take = math.min(maxStack - carried.count, cur.count)
					if take > 0 then
						carried.count += take
						cur.count -= take
						if cur.count <= 0 then c.slots[i] = nil end
						chestChanged = true
					end
				end
			end
		end
		for i = 1, 36 do
			if carried.count >= maxStack then break end
			local cur = state.slots[i]
			if cur and cur.count > 0 and canStacksMerge(cur, carried) and (not partialOnly or cur.count < maxStack) then
				local take = math.min(maxStack - carried.count, cur.count)
				if take > 0 then
					carried.count += take
					cur.count -= take
					if cur.count <= 0 then state.slots[i] = nil end
				end
			end
		end
	end

	if chestChanged and c then
		local lw = worldForChunk(math.floor(c.bx / CHUNK_SIZE))
		if lw then lw.dirty = true end
		sendChestUpdate(c)
	end
	ServerInventory.sync(player)
end

function WorldApi.quickMoveMatchingChest(player: Player, cKey: string, itemId: number, potionId: string?, fromChest: boolean)
	local c = chests[cKey]
	if not c or not c.viewers[player] then return end
	if not WorldAccessService.checkModifyOrNotify(player) then
		c.viewers[player] = nil
		return
	end
	local state = ServerInventory.getState(player)
	if not state then return end

	local changed = false
	if fromChest then
		for i = 1, 27 do
			local cur = c.slots[i]
			if cur and cur.count > 0 and cur.itemId == itemId and cur.potionId == potionId then
				local moving = cloneStack(cur)
				depositIntoRange(state.slots, 10, 36, moving)
				if moving.count > 0 then
					depositIntoRange(state.slots, 1, 9, moving)
				end
				c.slots[i] = if moving.count <= 0 then nil else moving
				changed = true
			end
		end
	else
		for i = 1, 36 do
			local cur = state.slots[i]
			if cur and cur.count > 0 and cur.itemId == itemId and cur.potionId == potionId then
				local moving = cloneStack(cur)
				depositIntoRange(c.slots, 1, 27, moving)
				state.slots[i] = if moving.count <= 0 then nil else moving
				changed = true
			end
		end
	end

	if changed then
		local lw = worldForChunk(math.floor(c.bx / CHUNK_SIZE))
		if lw then lw.dirty = true end
		ServerInventory.sync(player)
		sendChestUpdate(c)
	end
end

function WorldApi.swapSlotWithHotbarContainer(
	player: Player,
	containerKind: string,
	containerKey: string,
	targetKind: string,
	targetKey: any,
	hotbarSlot: number
)
	if hotbarSlot ~= math.floor(hotbarSlot) or hotbarSlot < 1 or hotbarSlot > 9 then return end
	local state = ServerInventory.getState(player)
	if not state then return end

	if targetKind == "chest" and containerKind == "Chest" and type(targetKey) == "number" then
		local c = chests[containerKey]
		local slotIdx = math.floor(targetKey)
		if not c or not c.viewers[player] or slotIdx ~= targetKey or slotIdx < 1 or slotIdx > 27 then return end
		if not WorldAccessService.checkModifyOrNotify(player) then
			c.viewers[player] = nil
			return
		end
		local hotItem = state.slots[hotbarSlot]
		state.slots[hotbarSlot] = c.slots[slotIdx]
		c.slots[slotIdx] = hotItem
		local lw = worldForChunk(math.floor(c.bx / CHUNK_SIZE))
		if lw then lw.dirty = true end
		ServerInventory.sync(player)
		sendChestUpdate(c)
	elseif targetKind == "furnace" and containerKind == "Furnace" and (targetKey == "input" or targetKey == "fuel") then
		local f = furnaces[containerKey]
		if not f or not f.viewers[player] then return end
		if not WorldAccessService.checkModifyOrNotify(player) then
			f.viewers[player] = nil
			return
		end
		local hotItem = state.slots[hotbarSlot]
		if targetKey == "fuel" and hotItem and not RecipeData.FuelTicks[hotItem.itemId] then
			return
		end
		if targetKey == "input" then
			state.slots[hotbarSlot] = f.input
			f.input = hotItem
		else
			state.slots[hotbarSlot] = f.fuel
			f.fuel = hotItem
		end
		ServerInventory.sync(player)
		sendFurnaceUpdate(f)
	end
end

function WorldApi.dropChestSlot(player: Player, cKey: string, slotIndex: number, dropAll: boolean, aimDir: Vector3?)
	local c = chests[cKey]
	if not c or not c.viewers[player] then return end
	if not WorldAccessService.checkModifyOrNotify(player) then
		c.viewers[player] = nil
		return
	end
	if slotIndex ~= math.floor(slotIndex) or slotIndex < 1 or slotIndex > 27 then return end
	local cur = c.slots[slotIndex]
	if not cur or cur.count <= 0 then return end
	local dropCount = if dropAll then cur.count else 1
	local itemId, dur, potId = cur.itemId, cur.durability, cur.potionId
	cur.count -= dropCount
	if cur.count <= 0 then
		c.slots[slotIndex] = nil
	end
	local lw = worldForChunk(math.floor(c.bx / CHUNK_SIZE))
	if lw then lw.dirty = true end
	sendChestUpdate(c)
	ServerInventory.throwDrop(player, itemId, dropCount, dur, aimDir, potId)
end

function WorldApi.splitContainerSlotToCarried(
	player: Player,
	containerKind: string,
	containerKey: string,
	slotKey: any,
	splitCount: number
)
	local state = ServerInventory.getState(player)
	if not state or state.carried ~= nil then return end
	if type(splitCount) ~= "number" or splitCount ~= math.floor(splitCount) or splitCount < 1 then return end

	if containerKind == "Chest" and type(slotKey) == "number" then
		local c = chests[containerKey]
		local slotIdx = math.floor(slotKey)
		if not c or not c.viewers[player] or slotIdx ~= slotKey or slotIdx < 1 or slotIdx > 27 then return end
		if not WorldAccessService.checkModifyOrNotify(player) then
			c.viewers[player] = nil
			return
		end
		local cur = c.slots[slotIdx]
		if not cur or cur.count <= 0 then return end
		local take = math.clamp(splitCount, 1, cur.count)
		state.carried = { itemId = cur.itemId, count = take, durability = cur.durability, potionId = cur.potionId }
		cur.count -= take
		if cur.count <= 0 then
			c.slots[slotIdx] = nil
		end
		local lw = worldForChunk(math.floor(c.bx / CHUNK_SIZE))
		if lw then lw.dirty = true end
		ServerInventory.sync(player)
		sendChestUpdate(c)
	elseif containerKind == "Furnace" and (slotKey == "input" or slotKey == "fuel") then
		local f = furnaces[containerKey]
		if not f or not f.viewers[player] then return end
		if not WorldAccessService.checkModifyOrNotify(player) then
			f.viewers[player] = nil
			return
		end
		local cur = if slotKey == "input" then f.input else f.fuel
		if not cur or cur.count <= 0 then return end
		local take = math.clamp(splitCount, 1, cur.count)
		state.carried = { itemId = cur.itemId, count = take, durability = cur.durability, potionId = cur.potionId }
		cur.count -= take
		if cur.count <= 0 then
			if slotKey == "input" then f.input = nil else f.fuel = nil end
		end
		ServerInventory.sync(player)
		sendFurnaceUpdate(f)
	end
end

function WorldApi.moveOrSwapContainerSlots(
	player: Player,
	containerKind: string,
	containerKey: string,
	fromKind: string,
	fromKey: any,
	toKind: string,
	toKey: any
)
	if fromKind == toKind and fromKey == toKey then return end
	local state = ServerInventory.getState(player)
	if not state then return end

	local c: ChestState? = nil
	local f: FurnaceState? = nil
	if containerKind == "Chest" then
		c = chests[containerKey]
		if not c or not c.viewers[player] then return end
		if not WorldAccessService.checkModifyOrNotify(player) then
			c.viewers[player] = nil
			return
		end
	elseif containerKind == "Furnace" then
		f = furnaces[containerKey]
		if not f or not f.viewers[player] then return end
		if not WorldAccessService.checkModifyOrNotify(player) then
			f.viewers[player] = nil
			return
		end
	else
		return
	end

	local function isValidRef(kind: string, key: any): boolean
		if kind == "inv" then
			return type(key) == "number" and key == math.floor(key) and key >= 1 and key <= 40
		elseif kind == "chest" then
			return c ~= nil and type(key) == "number" and key == math.floor(key) and key >= 1 and key <= 27
		elseif kind == "furnace" then
			return f ~= nil and (key == "input" or key == "fuel" or key == "output")
		end
		return false
	end

	if not isValidRef(fromKind, fromKey) or not isValidRef(toKind, toKey) then return end

	local function getSlot(kind: string, key: any): InventoryTypes.ItemStack?
		if kind == "inv" then
			return state.slots[key :: number]
		elseif kind == "chest" and c then
			return c.slots[key :: number]
		elseif kind == "furnace" and f then
			if key == "input" then return f.input
			elseif key == "fuel" then return f.fuel
			elseif key == "output" then return f.output
			end
		end
		return nil
	end

	local function setSlot(kind: string, key: any, stack: InventoryTypes.ItemStack?)
		if kind == "inv" then
			state.slots[key :: number] = stack
		elseif kind == "chest" and c then
			c.slots[key :: number] = stack
		elseif kind == "furnace" and f then
			if key == "input" then f.input = stack
			elseif key == "fuel" then f.fuel = stack
			elseif key == "output" then f.output = stack
			end
		end
	end

	local function canAccept(kind: string, key: any, stack: InventoryTypes.ItemStack?): boolean
		if not stack then return true end
		if kind == "inv" then
			local idx = key :: number
			if idx >= 37 and idx <= 40 then
				return stack.count == 1 and InventoryTypes.isArmorAllowedInSlot(stack.itemId, idx)
			end
			return true
		elseif kind == "chest" then
			return c ~= nil
		elseif kind == "furnace" then
			if key == "output" then return false end
			if key == "fuel" then
				return RecipeData.FuelTicks[stack.itemId] ~= nil
			end
			return key == "input"
		end
		return false
	end

	local src = getSlot(fromKind, fromKey)
	if not src or src.count <= 0 then return end
	local dst = getSlot(toKind, toKey)

	if not dst then
		if toKind == "inv" and (toKey :: number) >= 37 and (toKey :: number) <= 40 then
			if not InventoryTypes.isArmorAllowedInSlot(src.itemId, toKey :: number) then
				return
			end
			if src.count > 1 then
				setSlot(toKind, toKey, { itemId = src.itemId, count = 1, durability = src.durability, potionId = src.potionId })
				src.count -= 1
			else
				setSlot(toKind, toKey, src)
				setSlot(fromKind, fromKey, nil)
			end
		else
			if not canAccept(toKind, toKey, src) then return end
			setSlot(toKind, toKey, src)
			setSlot(fromKind, fromKey, nil)
		end
	elseif canStacksMerge(dst, src) and dst.durability == nil and src.durability == nil and toKind ~= "furnace" or (toKind == "furnace" and toKey ~= "output" and canStacksMerge(dst, src) and dst.durability == nil and src.durability == nil) then
		if not canAccept(toKind, toKey, src) then return end
		local def = InventoryTypes.Items[dst.itemId]
		local maxStack = (def and def.maxStack) or 64
		local space = maxStack - dst.count
		if space > 0 then
			local add = math.min(space, src.count)
			dst.count += add
			src.count -= add
			if src.count <= 0 then
				setSlot(fromKind, fromKey, nil)
			end
		end
	else
		if not canAccept(toKind, toKey, src) or not canAccept(fromKind, fromKey, dst) then
			return
		end
		setSlot(toKind, toKey, src)
		setSlot(fromKind, fromKey, dst)
	end

	if c then
		local lw = worldForChunk(math.floor(c.bx / CHUNK_SIZE))
		if lw then lw.dirty = true end
		sendChestUpdate(c)
	end
	if f then
		sendFurnaceUpdate(f)
	end
	ServerInventory.sync(player)
end

function WorldApi.closeFurnaceViewer(player: Player)
	clearChestLidViewer(player)
	for _, f in furnaces do
		f.viewers[player] = nil
	end
	for _, c in chests do
		c.viewers[player] = nil
	end
	BeaconService.closeViewer(player)
	WorkstationService.closeViewer(player)
end

function WorldApi.tickChestLids()
	for player, viewer in chestLidViewers do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not player.Parent or not humanoid or humanoid.Health <= 0 or not canReach(player, viewer.bx, viewer.by, viewer.bz) then
			WorldApi.closeFurnaceViewer(player)
			if viewer.open and player.Parent then Remotes.OpenContainer:FireClient(player, "None", nil, nil) end
		end
	end
end

local function matchFurnaceRecipe(f: FurnaceState): RecipeData.SmeltRecipe?
	if not f.input then return nil end
	local kind = f.kind or "furnace"
	if kind == "smoker" then
		return RecipeData.matchSmoking(f.input.itemId)
	elseif kind == "blast_furnace" then
		return RecipeData.matchBlasting(f.input.itemId)
	end
	return RecipeData.Smelting[f.input.itemId]
end

function WorldApi.tickFurnaces()
	for _, f in furnaces do
		local changed = false
		if f.burnTime > 0 then
			f.burnTime -= 1
			changed = true
		end

		local smelt = matchFurnaceRecipe(f)
		local canOutput = smelt ~= nil and (
			not f.output
			or (f.output.itemId == smelt.resultId and f.output.count < 64)
		)

		if f.burnTime == 0 and canOutput and f.fuel then
			local ticks = RecipeData.FuelTicks[f.fuel.itemId]
			if ticks then
				local burnMult = if (f.kind or "furnace") == "furnace" then 1 else 0.5
				local scaledTicks = math.max(1, math.floor(ticks * burnMult))
				f.burnTime = scaledTicks
				f.burnTotal = scaledTicks
				f.fuel.count -= 1
				if f.fuel.count <= 0 then f.fuel = nil end
				changed = true
			end
		end

		if f.burnTime > 0 and canOutput and smelt and f.input then
			local targetCook = smelt.cookTime or (if (f.kind or "furnace") == "furnace" then 200 else 100)
			f.cookTime += 1
			f.cookTotal = targetCook
			if f.cookTime >= targetCook then
				f.cookTime = 0
				f.input.count -= 1
				if f.input.count <= 0 then f.input = nil end
				if f.output then
					f.output.count += 1
				else
					f.output = { itemId = smelt.resultId, count = 1 }
				end
				f.pendingXp += smelt.xp
			end
			changed = true
		elseif f.cookTime > 0 then
			f.cookTime = math.max(f.cookTime - 2, 0) -- AbstractFurnaceBlockEntity BURN_COOL_SPEED = 2
			changed = true
		end

		if changed and next(f.viewers) ~= nil then
			sendFurnaceUpdate(f)
		end
	end
end

local function isPlayerNearSpawner(sp: SpawnerState): boolean
	local sx, sy, sz = McConstants.blockToStud(sp.bx, sp.by, sp.bz)
	local center = Vector3.new(sx, sy, sz)
	local maxDist = sp.playerRange * BSIZE
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and hum.Health > 0 and root and (root.Position - center).Magnitude <= maxDist then
			return true
		end
	end
	return false
end

local function countMatchingMobsInRange(mobsFolder: Instance?, sp: SpawnerState, mobKind: string): number
	if not mobsFolder then
		return 0
	end
	local minX = (sp.bx - sp.spawnRange) * BSIZE
	local maxX = (sp.bx + 1 + sp.spawnRange) * BSIZE
	local minY = (sp.by - 1) * BSIZE
	local maxY = (sp.by + 2) * BSIZE
	local minZ = (sp.bz - sp.spawnRange) * BSIZE
	local maxZ = (sp.bz + 1 + sp.spawnRange) * BSIZE
	local count = 0
	for _, m in mobsFolder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("MobKind") == mobKind then
			local hum = m:FindFirstChildOfClass("Humanoid")
			local root = m.PrimaryPart
			if hum and hum.Health > 0 and root then
				local p = root.Position
				if p.X >= minX and p.X <= maxX and p.Y >= minY and p.Y <= maxY and p.Z >= minZ and p.Z <= maxZ then
					count += 1
				end
			end
		end
	end
	return count
end

local function canMobSpawnAt(tx: number, ty: number, tz: number): boolean
	if ty < 1 or ty >= HEIGHT - 1 then
		return false
	end
	local b1 = WorldApi.getBlock(tx, ty, tz)
	local b2 = WorldApi.getBlock(tx, ty + 1, tz)
	local d1 = BlockData.get(b1)
	local d2 = BlockData.get(b2)
	if (d1 and d1.solid) or (d2 and d2.solid) then
		return false
	end
	return b1 ~= BlockData.LAVA and b2 ~= BlockData.LAVA
end

function WorldApi.setSpawnerMob(bx: number, by: number, bz: number, mobKind: string): boolean
	if WorldApi.getBlock(bx, by, bz) ~= BlockData.SPAWNER or mobKind == "" then
		return false
	end
	local sKey = blockCoordKey(bx, by, bz)
	local sp = spawners[sKey]
	if sp then
		sp.mobKind = mobKind
		sp.delay = SPAWNER_INIT_DELAY
	else
		spawners[sKey] = createSpawnerState(bx, by, bz, mobKind)
	end
	local lw = worldForChunk(math.floor(bx / CHUNK_SIZE))
	if lw then
		lw.dirty = true
	end
	syncSpawnerPartAttr(bx, by, bz, mobKind)
	return true
end

function WorldApi.getSpawnerMob(bx: number, by: number, bz: number): string?
	local sp = spawners[blockCoordKey(bx, by, bz)]
	return if sp then sp.mobKind else nil
end

local END_RING_OFFSETS = {
	{ -1, -2 }, { 0, -2 }, { 1, -2 },
	{ -1, 2 }, { 0, 2 }, { 1, 2 },
	{ -2, -1 }, { -2, 0 }, { -2, 1 },
	{ 2, -1 }, { 2, 0 }, { 2, 1 },
}

local function tryActivateEndPortalAtCenter(cx: number, by: number, cz: number): boolean
	for _, d in END_RING_OFFSETS do
		local fx, fz = cx + d[1], cz + d[2]
		if WorldApi.getBlock(fx, by, fz) ~= BlockData.END_PORTAL_FRAME or not endPortalEyes[blockCoordKey(fx, by, fz)] then
			return false
		end
	end
	for dx = -1, 1 do
		for dz = -1, 1 do
			local cur = WorldApi.getBlock(cx + dx, by, cz + dz)
			if cur == BlockData.AIR or cur == BlockData.END_PORTAL then
				WorldApi.setBlock(cx + dx, by, cz + dz, BlockData.END_PORTAL)
			end
		end
	end
	return true
end

function WorldApi.insertEndPortalEye(bx: number, by: number, bz: number): boolean
	if WorldApi.getBlock(bx, by, bz) ~= BlockData.END_PORTAL_FRAME then
		return false
	end
	local eKey = blockCoordKey(bx, by, bz)
	if endPortalEyes[eKey] then
		return false
	end
	endPortalEyes[eKey] = true
	endPortalFrames[eKey] = { bx = bx, by = by, bz = bz }
	if by >= 0 and by < HEIGHT then
		local cx, cz, lx, lz = toChunkLocal(bx, bz)
		local parts = chunkParts[chunkKey(cx, cz)]
		local part = parts and parts[WorldGen.index(lx, by, lz)]
		if part and part:GetAttribute("BlockId") == BlockData.END_PORTAL_FRAME then
			attachEndEyeCap(part, bx, by, bz)
		end
	end
	for dcx = -2, 2 do
		for dcz = -2, 2 do
			tryActivateEndPortalAtCenter(bx + dcx, by, bz + dcz)
		end
	end
	return true
end

function WorldApi.findNearestEndTarget(originPos: Vector3): Vector3
	local bestPos: Vector3? = nil
	local bestDistSq = math.huge
	for _, coord in endPortalFrames do
		local wp = Vector3.new(McConstants.blockToStud(coord.bx, coord.by, coord.bz))
		local dSq = (wp - originPos).Magnitude
		if dSq < bestDistSq then
			bestDistSq = dSq
			bestPos = wp
		end
	end
	if bestPos then
		return bestPos
	end
	-- Deterministic Stronghold End Portal room coordinates via StructureGen
	local obx, _, obz = McConstants.studToBlock(originPos.X, originPos.Y, originPos.Z)
	local lw = worldForChunk(math.floor(obx / CHUNK_SIZE))
	if lw then
		local portalPos = StructureGen.getEndPortalRoomPos(lw.seed, lw.originBX, lw.originBZ)
		return Vector3.new(McConstants.blockToStud(portalPos.x, portalPos.y, portalPos.z))
	end
	local fallback = StructureGen.getEndPortalRoomPos(gen.seed, 0, 0)
	return Vector3.new(McConstants.blockToStud(fallback.x, fallback.y, fallback.z))
end

function WorldApi.extinguishFireNear(worldPos: Vector3, radiusBlocks: number)
	local cbx, cby, cbz = McConstants.studToBlock(worldPos.X, worldPos.Y, worldPos.Z)
	FireSystem.extinguishNear(cbx, cby, cbz, radiusBlocks)
end

function WorldApi.tickSpawners(spawnMobFn: (mobKind: string, floorSurfacePos: Vector3) -> Model?)
	local mobsFolder = workspace:FindFirstChild("Mobs")
	for _, sp in spawners do
		local mobKind = sp.mobKind
		if not mobKind or WorldApi.getBlock(sp.bx, sp.by, sp.bz) ~= BlockData.SPAWNER then
			continue
		end
		if not isPlayerNearSpawner(sp) then
			continue
		end
		if sp.delay > 0 then
			sp.delay -= 1
			if sp.delay > 0 then
				continue
			end
		end

		local nearby = countMatchingMobsInRange(mobsFolder, sp, mobKind)
		for _ = 1, sp.spawnCount do
			if nearby >= sp.maxNearby then
				break
			end
			local rx = sp.bx + (math.random() - math.random()) * sp.spawnRange + 0.5
			local ry = sp.by + math.random(-1, 1)
			local rz = sp.bz + (math.random() - math.random()) * sp.spawnRange + 0.5
			local tx, ty, tz = math.floor(rx), ry, math.floor(rz)
			if WorldApi.hasChunk(math.floor(tx / CHUNK_SIZE), math.floor(tz / CHUNK_SIZE)) and canMobSpawnAt(tx, ty, tz) then
				if spawnMobFn(mobKind, Vector3.new(rx * BSIZE, ry * BSIZE, rz * BSIZE)) then
					nearby += 1
				end
			end
		end

		sp.delay = math.random(sp.minDelay, sp.maxDelay)
	end
end

function WorldApi.explode(centerWorldPos: Vector3, radiusBlocks: number)
	local cx, cy, cz = McConstants.studToBlock(centerWorldPos.X, centerWorldPos.Y, centerWorldPos.Z)
	local rInt = math.ceil(radiusBlocks)
	for dy = -rInt, rInt do
		for dz = -rInt, rInt do
			for dx = -rInt, rInt do
				if dx * dx + dy * dy + dz * dz <= radiusBlocks * radiusBlocks then
					local bx, by, bz = cx + dx, cy + dy, cz + dz
					local id = WorldApi.getBlock(bx, by, bz)
					local def = BlockData.get(id)
					if id ~= BlockData.AIR and def and def.hardness >= 0 then
						WorldApi.setBlock(bx, by, bz, BlockData.AIR)
						if id == BlockData.TNT then
							FireSystem.spawnPrimedTnt(bx, by, bz, math.random(10, 29), false)
						elseif def.dropItemId and math.random() < 0.3 then
							ServerInventory.spawnDrop(Vector3.new(McConstants.blockToStud(bx, by, bz)), def.dropItemId, 1)
						end
					end
				end
			end
		end
	end

	-- Explosion entity damage + knockback (Explosion.java falloff)
	local diameter = radiusBlocks * 2 * BSIZE
	local function applyBlastToTarget(root: BasePart, hum: Humanoid): (number?, Vector3?)
		if hum.Health <= 0 then return nil, nil end
		local dist = (root.Position - centerWorldPos).Magnitude
		if dist > diameter then return nil, nil end
		local impact = 1 - dist / diameter
		local dmg = math.floor((impact * impact + impact) / 2 * 7 * radiusBlocks * 2 + 1)
		local dir = if dist > 0.1 then (root.Position - centerWorldPos).Unit else Vector3.yAxis
		return dmg, dir * (impact * 45) + Vector3.new(0, 18 * impact, 0)
	end

	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if root and hum then
			local dmg, impulse = applyBlastToTarget(root, hum)
			if dmg and impulse then
				PlayerStats.applyDamage(player, dmg, false)
				root.AssemblyLinearVelocity += impulse
			end
		end
	end

	local mobsFolder = workspace:FindFirstChild("Mobs")
	if mobsFolder then
		local now = os.clock()
		local serverNow = workspace:GetServerTimeNow()
		for _, m in mobsFolder:GetChildren() do
			if m:IsA("Model") then
				local root = (m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")) :: BasePart?
				local hum = m:FindFirstChildOfClass("Humanoid")
				if root and hum then
					local dmg, impulse = applyBlastToTarget(root, hum)
					if dmg and impulse then
						m:SetAttribute("KnockbackUntil", now + 0.3)
						m:SetAttribute("LastHurtCause", "generic")
						m:SetAttribute("LastHurtTime", serverNow)
						hum:TakeDamage(dmg)
						if hum.Health <= 0 then
							m:SetAttribute("LastDeathTime", serverNow)
						end
						root.AssemblyLinearVelocity += impulse
					end
				end
			end
		end
	end
end

WorldApi.tickFire = FireSystem.tick
WorldApi.isBlockLit = FireSystem.isBlockLit

-- BlockLootSubProvider.java createLeavesDrops / createOakLeavesDrops / createMangroveLeavesDrops
function WorldApi.rollLeafDrops(leafId: number, usedShears: boolean): { { itemId: number, count: number } }
	if usedShears then
		return { { itemId = leafId, count = 1 } }
	end
	local drops: { { itemId: number, count: number } } = {}
	local spec = BlockData.LEAF_SAPLING_DROP[leafId]
	-- 1) Sapling roll (5% normal leaves, 2.5% jungle leaves, 0% mangrove leaves)
	if spec and spec.saplingId > 0 and spec.chance > 0 and math.random() < spec.chance then
		table.insert(drops, { itemId = spec.saplingId, count = 1 })
	end
	-- 2) Sticks roll (NORMAL_LEAVES_STICK_CHANCES = 2% for 1..2 sticks)
	if math.random() < 0.02 then
		table.insert(drops, { itemId = 201, count = math.random(1, 2) })
	end
	-- 3) Apple roll (0.5% on Oak Leaves 7 and Dark Oak Leaves 1074)
	if spec and spec.hasApple and math.random() < 0.005 then
		table.insert(drops, { itemId = 210, count = 1 })
	end
	return drops
end

local function spawnLeafDrops(bx: number, by: number, bz: number, leafId: number, usedShears: boolean)
	local drops = WorldApi.rollLeafDrops(leafId, usedShears)
	if #drops == 0 then return end
	local dropPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
	for _, d in drops do
		ServerInventory.spawnDrop(dropPos, d.itemId, d.count)
	end
end

-- LeavesBlock.java DECAY_DISTANCE = 7 (supported if Manhattan leaf path distance <= 6 to any log/wood)
function WorldApi.getLeafDistance(bx: number, by: number, bz: number): number
	local rootId = WorldApi.getBlock(bx, by, bz)
	if not BlockData.isLeaves(rootId) then
		return 7
	end
	local visited: { [string]: boolean } = { [blockCoordKey(bx, by, bz)] = true }
	local frontier: { { number } } = { { bx, by, bz } }
	for dist = 1, 6 do
		local nextFrontier: { { number } } = {}
		for _, node in frontier do
			local x, y, z = node[1], node[2], node[3]
			for _, d in DIRS do
				local nx, ny, nz = x + d[1], y + d[2], z + d[3]
				if ny >= 0 and ny < HEIGHT then
					if not isChunkLoadedForBlock(nx, nz) then
						return 1
					end
					local nid = WorldApi.getBlock(nx, ny, nz)
					if BlockData.isLogOrWood(nid) then
						return dist
					elseif dist < 6 and BlockData.isLeaves(nid) then
						local nk = blockCoordKey(nx, ny, nz)
						if not visited[nk] then
							visited[nk] = true
							table.insert(nextFrontier, { nx, ny, nz })
						end
					end
				end
			end
		end
		if #nextFrontier == 0 then
			break
		end
		frontier = nextFrontier
	end
	return 7
end

function WorldApi.isLeafSupported(bx: number, by: number, bz: number): boolean
	local meta = blockMeta[blockCoordKey(bx, by, bz)]
	if meta and meta.persistent == true then
		return true
	end
	return WorldApi.getLeafDistance(bx, by, bz) < 7
end

function WorldApi.isLeafPersistent(bx: number, by: number, bz: number): boolean
	local meta = blockMeta[blockCoordKey(bx, by, bz)]
	return meta ~= nil and meta.persistent == true
end

local function canReplaceByTree(id: number): boolean
	return id == BlockData.AIR
		or BlockData.isLeaves(id)
		or BlockData.isSapling(id)
		or id == 1107
		or id == 1108
		or (id >= 1131 and id <= 1144)
end

local function find2x2SaplingOrigin(bx: number, by: number, bz: number, saplingId: number): (number?, number?)
	for ox = bx - 1, bx do
		for oz = bz - 1, bz do
			if WorldApi.getBlock(ox, by, oz) == saplingId
				and WorldApi.getBlock(ox + 1, by, oz) == saplingId
				and WorldApi.getBlock(ox, by, oz + 1) == saplingId
				and WorldApi.getBlock(ox + 1, by, oz + 1) == saplingId then
				return ox, oz
			end
		end
	end
	return nil, nil
end

-- TreeGrower.java + TrunkPlacer / FoliagePlacer species implementations
function WorldApi.growTreeAt(bx: number, by: number, bz: number, saplingId: number?): boolean
	local sid = saplingId or WorldApi.getBlock(bx, by, bz)
	if not BlockData.isSapling(sid) then
		return false
	end
	if by < 1 or by + 8 >= HEIGHT then
		return false
	end
	if not BlockData.isValidSaplingSoil(WorldApi.getBlock(bx, by - 1, bz)) then
		return false
	end
	for dy = 1, 5 do
		if not canReplaceByTree(WorldApi.getBlock(bx, by + dy, bz)) then
			return false
		end
	end

	local cx, cz = math.floor(bx / CHUNK_SIZE), math.floor(bz / CHUNK_SIZE)
	for dcz = -1, 1 do
		for dcx = -1, 1 do
			WorldApi.ensureChunk(cx + dcx, cz + dcz)
		end
	end

	local function placeLog(x: number, y: number, z: number, logId: number, axis: string?)
		if y < 1 or y >= HEIGHT then return end
		if canReplaceByTree(WorldApi.getBlock(x, y, z)) then
			WorldApi.setBlock(x, y, z, logId, if axis and axis ~= "y" then { axis = axis } else nil)
		end
	end

	local function placeLeaf(x: number, y: number, z: number, leafId: number)
		if y < 1 or y >= HEIGHT then return end
		local cur = WorldApi.getBlock(x, y, z)
		if cur == BlockData.AIR or BlockData.isSapling(cur) or cur == 1107 or cur == 1108 or (cur >= 1131 and cur <= 1144) then
			WorldApi.setBlock(x, y, z, leafId, nil)
		end
	end

	local function placeBlobCanopy(tx: number, topY: number, tz: number, leafId: number, flowerLeafId: number?)
		for dy = -2, 1 do
			local r = if dy <= -1 then 2 else 1
			for dz = -r, r do
				for dx = -r, r do
					local isCorner = math.abs(dx) == r and math.abs(dz) == r
					if not isCorner or (dy == -1 and math.random() < 0.5) or (dy == 0 and math.random() < 0.35) then
						local lid = if flowerLeafId and math.random() < 0.25 then flowerLeafId else leafId
						placeLeaf(tx + dx, topY + dy, tz + dz, lid)
					end
				end
			end
		end
	end

	local function setDirtUnder(x: number, y: number, z: number, dirtId: number?)
		if y >= 1 and WorldApi.getBlock(x, y, z) == BlockData.GRASS_BLOCK then
			WorldApi.setBlock(x, y, z, dirtId or BlockData.DIRT)
		end
	end

	treeGenerating = true
	if sid == 1017 or sid == 1992 or sid == 1993 then
		-- Oak (90% Standard Blob Oak, 10% Fancy Branched Oak) & Azalea Tree
		local isAzalea = (sid == 1992 or sid == 1993)
		local leafId = if isAzalea then 1076 else 7
		local flowerLeafId = if isAzalea then 1077 else nil
		setDirtUnder(bx, by - 1, bz, if isAzalea then 2001 else BlockData.DIRT)
		if not isAzalea and math.random() < 0.10 and by + 11 < HEIGHT then
			local h = math.random(7, 9)
			for dy = 0, h - 1 do
				placeLog(bx, by + dy, bz, 6)
			end
			local topY = by + h - 1
			placeBlobCanopy(bx, topY, bz, 7, nil)
			for _, bdir in { { 1, 0, "x" }, { -1, 0, "x" }, { 0, 1, "z" }, { 0, -1, "z" } } do
				if math.random() < 0.65 then
					local byBranch = by + math.random(3, h - 2)
					local bx2 = bx + (bdir[1] :: number) * 2
					local bz2 = bz + (bdir[2] :: number) * 2
					placeLog(bx + (bdir[1] :: number), byBranch, bz + (bdir[2] :: number), 6, bdir[3] :: string)
					placeLog(bx2, byBranch, bz2, 6, bdir[3] :: string)
					for dz = -1, 1 do
						for dx = -1, 1 do
							for dy = -1, 1 do
								if math.abs(dx) + math.abs(dy) + math.abs(dz) <= 2 then
									placeLeaf(bx2 + dx, byBranch + dy, bz2 + dz, 7)
								end
							end
						end
					end
				end
			end
		else
			local h = math.random(4, 6)
			for dy = 0, h - 1 do
				placeLog(bx, by + dy, bz, 6)
			end
			placeBlobCanopy(bx, by + h - 1, bz, leafId, flowerLeafId)
		end
	elseif sid == 1018 then
		-- Spruce (2x2 Mega Spruce or 1x1 Conical Spruce)
		local ox, oz = find2x2SaplingOrigin(bx, by, bz, 1018)
		if ox and oz and by + 16 < HEIGHT then
			local h = math.random(11, 14)
			for dz = 0, 1 do
				for dx = 0, 1 do
					setDirtUnder(ox + dx, by - 1, oz + dz)
					for dy = 0, h - 1 do
						placeLog(ox + dx, by + dy, oz + dz, 1034)
					end
				end
			end
			local topY = by + h - 1
			for layer = 0, 7 do
				local y = topY + 1 - layer
				local r = if layer == 0 then 0 elseif layer <= 2 then 1 elseif layer <= 5 then 2 else 3
				for dz = -r, r + 1 do
					for dx = -r, r + 1 do
						local cxDist = math.max(math.abs(dx - 0.5), math.abs(dz - 0.5))
						if cxDist <= r + 0.5 and not (math.abs(dx - 0.5) == r + 0.5 and math.abs(dz - 0.5) == r + 0.5) then
							placeLeaf(ox + dx, y, oz + dz, 1069)
						end
					end
				end
			end
		else
			setDirtUnder(bx, by - 1, bz)
			local h = math.random(6, 8)
			for dy = 0, h - 1 do
				placeLog(bx, by + dy, bz, 1034)
			end
			local topY = by + h - 1
			placeLeaf(bx, topY + 1, bz, 1069)
			local radii = { 1, 2, 1, 2, 3, 1 }
			for i, r in radii do
				local ly = topY + 1 - i
				if ly >= by + 2 then
					for dz = -r, r do
						for dx = -r, r do
							if not (math.abs(dx) == r and math.abs(dz) == r and r > 0) then
								placeLeaf(bx + dx, ly, bz + dz, 1069)
							end
						end
					end
				end
			end
		end
	elseif sid == 1019 then
		-- Birch (StraightTrunkPlacer 5..7 + BlobFoliagePlacer)
		setDirtUnder(bx, by - 1, bz)
		local h = math.random(5, 7)
		for dy = 0, h - 1 do
			placeLog(bx, by + dy, bz, 1035)
		end
		placeBlobCanopy(bx, by + h - 1, bz, 1070, nil)
	elseif sid == 1020 then
		-- Jungle (2x2 Mega Jungle or 1x1 Single Jungle)
		local ox, oz = find2x2SaplingOrigin(bx, by, bz, 1020)
		if ox and oz and by + 16 < HEIGHT then
			local h = math.random(10, 13)
			for dz = 0, 1 do
				for dx = 0, 1 do
					setDirtUnder(ox + dx, by - 1, oz + dz)
					for dy = 0, h - 1 do
						placeLog(ox + dx, by + dy, oz + dz, 1036)
					end
				end
			end
			local topY = by + h - 1
			for dy = -1, 1 do
				local r = if dy < 1 then 3 else 2
				for dz = -r, r + 1 do
					for dx = -r, r + 1 do
						if (dx - 0.5) * (dx - 0.5) + (dz - 0.5) * (dz - 0.5) <= (r + 0.6) * (r + 0.6) then
							placeLeaf(ox + dx, topY + dy, oz + dz, 1071)
						end
					end
				end
			end
		else
			setDirtUnder(bx, by - 1, bz)
			local h = math.random(5, 8)
			for dy = 0, h - 1 do
				placeLog(bx, by + dy, bz, 1036)
			end
			placeBlobCanopy(bx, by + h - 1, bz, 1071, nil)
		end
	elseif sid == 1021 then
		-- Acacia (ForkingTrunkPlacer + flat umbrella AcaciaFoliagePlacer)
		setDirtUnder(bx, by - 1, bz)
		local h = math.random(5, 6)
		local bendY = math.random(2, 3)
		local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
		local d1 = dirs[math.random(1, 4)]
		local cx1, cz1 = bx, bz
		for dy = 0, h - 1 do
			if dy >= bendY then
				cx1 += d1[1]
				cz1 += d1[2]
			end
			placeLog(cx1, by + dy, cz1, 1037)
		end
		local topY = by + h - 1
		for dz = -3, 3 do
			for dx = -3, 3 do
				if math.abs(dx) + math.abs(dz) <= 4 then
					placeLeaf(cx1 + dx, topY, cz1 + dz, 1072)
				end
				if math.abs(dx) <= 2 and math.abs(dz) <= 1 or (math.abs(dx) <= 1 and math.abs(dz) <= 2) then
					placeLeaf(cx1 + dx, topY + 1, cz1 + dz, 1072)
				end
			end
		end
		-- Secondary fork
		local d2 = dirs[(math.random(1, 3)) % 4 + 1]
		if d2[1] == d1[1] and d2[2] == d1[2] then
			d2 = { -d1[1], -d1[2] }
		end
		local cx2, cz2 = bx + d2[1], bz + d2[2]
		local forkY = by + bendY + 1
		placeLog(cx2, forkY, cz2, 1037)
		cx2 += d2[1]
		cz2 += d2[2]
		placeLog(cx2, forkY + 1, cz2, 1037)
		for dz = -2, 2 do
			for dx = -2, 2 do
				if math.abs(dx) + math.abs(dz) <= 3 then
					placeLeaf(cx2 + dx, forkY + 1, cz2 + dz, 1072)
				end
				if math.abs(dx) + math.abs(dz) <= 1 then
					placeLeaf(cx2 + dx, forkY + 2, cz2 + dz, 1072)
				end
			end
		end
	elseif sid == 1022 then
		-- Cherry (CherryTrunkPlacer + CherryFoliagePlacer with pink hanging canopy)
		setDirtUnder(bx, by - 1, bz)
		local h = math.random(5, 6)
		for dy = 0, h - 1 do
			placeLog(bx, by + dy, bz, 1038)
		end
		local topY = by + h - 1
		local centers = { { bx, topY, bz } }
		for _, bdir in { { 1, 0, "x" }, { -1, 0, "x" } } do
			local byB = by + h - 2
			placeLog(bx + (bdir[1] :: number), byB, bz, 1038, bdir[3] :: string)
			placeLog(bx + (bdir[1] :: number) * 2, byB + 1, bz, 1038)
			table.insert(centers, { bx + (bdir[1] :: number) * 2, byB + 1, bz })
		end
		for _, c in centers do
			local cx0, cy0, cz0 = c[1], c[2], c[3]
			for dy = -1, 1 do
				local r = if dy == 1 then 1 else 2
				for dz = -r, r do
					for dx = -r, r do
						if math.abs(dx) + math.abs(dz) <= r + 1 then
							placeLeaf(cx0 + dx, cy0 + dy, cz0 + dz, 1073)
							if dy == -1 and (math.abs(dx) == r or math.abs(dz) == r) and math.random() < 0.35 then
								placeLeaf(cx0 + dx, cy0 - 2, cz0 + dz, 1073)
							end
						end
					end
				end
			end
		end
	elseif sid == 1023 then
		-- Dark Oak (2x2 thick trunk + dome canopy, with 1x1 fallback)
		local ox, oz = find2x2SaplingOrigin(bx, by, bz, 1023)
		local h = math.random(6, 7)
		if ox and oz then
			for dz = 0, 1 do
				for dx = 0, 1 do
					setDirtUnder(ox + dx, by - 1, oz + dz)
					for dy = 0, h - 1 do
						placeLog(ox + dx, by + dy, oz + dz, 1039)
					end
				end
			end
		else
			ox, oz = bx, bz
			setDirtUnder(bx, by - 1, bz)
			for dy = 0, h - 1 do
				placeLog(bx, by + dy, bz, 1039)
			end
		end
		local topY = by + h - 1
		for dy = -1, 1 do
			local r = if dy == 1 then 2 else 3
			for dz = -r, r do
				for dx = -r, r do
					if dx * dx + dz * dz <= r * r + 1 then
						placeLeaf((ox :: number) + dx, topY + dy, (oz :: number) + dz, 1074)
					end
				end
			end
		end
	elseif sid == 1024 then
		-- Mangrove (mangrove_roots 1041 base + mangrove_log 1040 trunk + mangrove_leaves 1075 canopy)
		local rootH = 2
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			for ry = 0, rootH - 1 do
				placeLog(bx + d[1], by + ry, bz + d[2], 1041)
			end
		end
		local h = math.random(5, 7)
		for dy = 0, h - 1 do
			placeLog(bx, by + dy, bz, if dy == 0 then 1041 else 1040)
		end
		placeBlobCanopy(bx, by + h - 1, bz, 1075, nil)
	end
	treeGenerating = false
	return true
end

-- SaplingBlock.advanceTree: stage 0 -> stage 1 -> growTreeAt
local baseGrowTreeAt = WorldApi.growTreeAt
WorldApi.growTreeAt = function(bx: number, by: number, bz: number, saplingId: number?): boolean
	local sid = saplingId or WorldApi.getBlock(bx, by, bz)
	local treeOps: TreeDecoratorService.WorldOps = {
		getBlock = WorldApi.getBlock,
		setBlock = function(x: number, y: number, z: number, id: number, meta: any?)
			WorldApi.setBlock(x, y, z, id, meta)
		end,
		getMeta = function(x: number, y: number, z: number)
			return blockMeta[blockCoordKey(x, y, z)]
		end,
		maxHeight = HEIGHT,
	}

	if sid == 1145 or sid == 1146 then
		return TreeDecoratorService.growHugeMushroom(treeOps, bx, by, bz, sid == 1146)
	elseif sid == 1783 or sid == 1774 then
		return TreeDecoratorService.growHugeFungus(treeOps, bx, by, bz, sid == 1774)
	elseif sid == 1018 then
		local offX, offZ: number? = nil, nil
		for _, cand in { { 0, 0 }, { -1, 0 }, { 0, -1 }, { -1, -1 } } do
			local ox, oz = bx + cand[1], bz + cand[2]
			if WorldApi.getBlock(ox, by, oz) == 1018
				and WorldApi.getBlock(ox + 1, by, oz) == 1018
				and WorldApi.getBlock(ox, by, oz + 1) == 1018
				and WorldApi.getBlock(ox + 1, by, oz + 1) == 1018
			then
				offX, offZ = ox, oz
				break
			end
		end
		if offX and offZ then
			return TreeDecoratorService.growMegaPine(treeOps, offX, by, offZ, true)
		end
	elseif sid == 1024 then
		return TreeDecoratorService.growMangrove(treeOps, bx, by, bz)
	elseif sid == 1017 then
		local nearWater = false
		for dx = -2, 2 do
			for dz = -2, 2 do
				local nid = WorldApi.getBlock(bx + dx, by - 1, bz + dz)
				if nid == BlockData.WATER or nid == 2002 then
					nearWater = true
					break
				end
			end
			if nearWater then break end
		end
		if nearWater then
			return TreeDecoratorService.growSwampOak(treeOps, bx, by, bz)
		end
	end

	local ok = baseGrowTreeAt(bx, by, bz, saplingId)
	if not ok then
		return false
	end

	local kind = if sid == 1020 then "jungle"
		elseif sid == 1017 then "oak"
		elseif sid == 1019 then "birch"
		elseif sid == 1022 then "cherry"
		elseif sid == 1992 or sid == 1993 then "azalea"
		else nil

	if kind then
		local logs: { TreeDecoratorService.BlockPos } = {}
		local leaves: { TreeDecoratorService.BlockPos } = {}
		for dy = 0, 16 do
			local py = by + dy
			if py >= HEIGHT then break end
			for dx = -5, 5 do
				for dz = -5, 5 do
					local bid = WorldApi.getBlock(bx + dx, py, bz + dz)
					if BlockData.isLogOrWood(bid) then
						table.insert(logs, { x = bx + dx, y = py, z = bz + dz })
					elseif BlockData.isLeaves(bid) then
						table.insert(leaves, { x = bx + dx, y = py, z = bz + dz })
					end
				end
			end
		end
		TreeDecoratorService.decorateTree(kind, {
			ops = treeOps,
			logs = logs,
			leaves = leaves,
			roots = {},
		}, { x = bx, y = by, z = bz })
	end

	return true
end

function WorldApi.advanceSapling(bx: number, by: number, bz: number): boolean
	local id = WorldApi.getBlock(bx, by, bz)
	if not BlockData.isSapling(id) then
		return false
	end
	local coordK = blockCoordKey(bx, by, bz)
	local meta = blockMeta[coordK]
	local stage = if meta and type(meta.stage) == "number" then meta.stage else 0
	if stage == 0 then
		blockMeta[coordK] = { stage = 1 }
		return false
	end
	return WorldApi.growTreeAt(bx, by, bz, id)
end

function WorldApi.getSaplingStage(bx: number, by: number, bz: number): number
	local meta = blockMeta[blockCoordKey(bx, by, bz)]
	return if meta and type(meta.stage) == "number" then meta.stage else 0
end

local treeTickCounter = 0

function WorldApi.stepLeafDecayNow(maxChecks: number?): number
	local budget = maxChecks or 512
	local decayed = 0
	local keys: { string } = {}
	for k in pendingLeafChecks do
		table.insert(keys, k)
		if #keys >= budget then
			break
		end
	end
	for _, k in keys do
		local c = pendingLeafChecks[k]
		pendingLeafChecks[k] = nil
		if c then
			local id = WorldApi.getBlock(c.bx, c.by, c.bz)
			if BlockData.isLeaves(id) and not WorldApi.isLeafSupported(c.bx, c.by, c.bz) then
				WorldApi.setBlock(c.bx, c.by, c.bz, BlockData.AIR)
				spawnLeafDrops(c.bx, c.by, c.bz, id, false)
				decayed += 1
			end
		end
	end
	return decayed
end

function WorldApi.tickTrees()
	treeTickCounter += 1
	-- Process queued leaf decay checks (LeavesBlock.randomTick / tick)
	if next(pendingLeafChecks) ~= nil then
		local checked = 0
		for k, c in pendingLeafChecks do
			checked += 1
			if checked > 20 then
				break
			end
			local id = WorldApi.getBlock(c.bx, c.by, c.bz)
			if not BlockData.isLeaves(id) or WorldApi.isLeafSupported(c.bx, c.by, c.bz) then
				pendingLeafChecks[k] = nil
			elseif math.random() < 0.35 then
				pendingLeafChecks[k] = nil
				WorldApi.setBlock(c.bx, c.by, c.bz, BlockData.AIR)
				spawnLeafDrops(c.bx, c.by, c.bz, id, false)
			end
		end
	end

	-- SaplingBlock.randomTick: natural sapling growth in daylight (1/7 chance per random tick)
	if treeTickCounter % 20 == 0 and not WorldApi.isSleepTime() and next(saplingCoords) ~= nil then
		local sapList: { { bx: number, by: number, bz: number } } = {}
		for k, s in saplingCoords do
			if BlockData.isSapling(WorldApi.getBlock(s.bx, s.by, s.bz)) then
				table.insert(sapList, s)
			else
				saplingCoords[k] = nil
			end
		end
		for _, s in sapList do
			if math.random(1, 20) == 1 and math.random(1, 7) == 1 then
				WorldApi.advanceSapling(s.bx, s.by, s.bz)
			end
		end
	end
end

FireSystem.init({
	getBlock = WorldApi.getBlock,
	setBlock = WorldApi.setBlock,
	isChunkLoadedForBlock = function(bx: number, bz: number): boolean
		local cx, cz = toChunkLocal(bx, bz)
		return WorldApi.hasChunk(cx, cz)
	end,
	syncBlockVisual = syncBlockVisual,
	explode = WorldApi.explode,
	onTntExplode = function(pos: Vector3)
		Remotes.ProjectileAction:FireAllClients("Hit", "TntExplode", pos)
	end,
})

onPhysicsVisualSync = function(bx: number, by: number, bz: number)
	syncBlockVisual(bx, by, bz)
	local cx, cz, lx, lz = toChunkLocal(bx, bz)
	local parts = chunkParts[chunkKey(cx, cz)]
	local part = parts and parts[WorldGen.index(lx, by, lz)]
	if not part then return end
	local m = blockMeta[blockCoordKey(bx, by, bz)]
	if not m then
		part:SetAttribute("BlockWaterlogged", nil)
		part:SetAttribute("BlockPower", nil)
		part:SetAttribute("BlockPowered", nil)
		part:SetAttribute("BlockOpen", nil)
		part:SetAttribute("BlockAge", nil)
		part:SetAttribute("BlockMoisture", nil)
		return
	end
	part:SetAttribute("BlockWaterlogged", if m.waterlogged then true else nil)
	part:SetAttribute("BlockPower", m.power)
	part:SetAttribute("BlockPowered", if m.powered then true else nil)
	part:SetAttribute("BlockOpen", if m.open then true else nil)
	part:SetAttribute("BlockAge", m.age)
	part:SetAttribute("BlockMoisture", m.moisture)
	if m.lit ~= nil then
		part:SetAttribute("BlockLit", m.lit == true)
	end
	if m.open ~= nil then
		local bid = WorldApi.getBlock(bx, by, bz)
		local bdef = BlockData.get(bid)
		if bdef and (string.find(bdef.name, "_door$") or string.find(bdef.name, "_trapdoor$") or string.find(bdef.name, "_fence_gate$")) then
			part.CanCollide = not (m.open == true)
		end
	end
end

WorldPhysicsService.init({
	getBlock = WorldApi.getBlock,
	setBlock = function(bx: number, by: number, bz: number, id: number, meta: any?)
		WorldApi.setBlock(bx, by, bz, id, meta)
	end,
	getMeta = function(bx: number, by: number, bz: number)
		return blockMeta[blockCoordKey(bx, by, bz)]
	end,
	setMeta = function(bx: number, by: number, bz: number, meta: any?)
		blockMeta[blockCoordKey(bx, by, bz)] = meta
	end,
	syncVisual = onPhysicsVisualSync,
	getBlockInfo = function(id: number)
		local d = BlockData.get(id)
		if not d then return nil end
		return {
			name = d.name,
			solid = d.solid,
			transparent = d.transparent,
			fluid = d.fluid,
			light = d.light,
			dropItemId = d.dropItemId,
			dropCount = d.dropCount,
		}
	end,
	getDayTime = WorldApi.getDayTime,
	spawnDrop = function(bx: number, by: number, bz: number, itemId: number, count: number, dur: number?, pot: string?)
		ServerInventory.spawnDrop(Vector3.new(McConstants.blockToStud(bx, by, bz)), itemId, count, dur, pot)
	end,
	damageEntitiesAt = function(bx: number, by: number, bz: number, radiusBlocks: number, damage: number, cause: string): boolean
		local center = Vector3.new(McConstants.blockToStud(bx, by, bz))
		local maxDist = radiusBlocks * BSIZE
		local hitAny = false
		for _, p in Players:GetPlayers() do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and (root.Position - center).Magnitude <= maxDist then
				PlayerStats.applyDamage(p, damage, false, center, cause)
				hitAny = true
			end
		end
		local mobsFolder = workspace:FindFirstChild("Mobs")
		if mobsFolder then
			for _, m in mobsFolder:GetChildren() do
				if m:IsA("Model") then
					local root = (m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")) :: BasePart?
					local hum = m:FindFirstChildOfClass("Humanoid")
					if root and hum and hum.Health > 0 and (root.Position - center).Magnitude <= maxDist then
						m:SetAttribute("LastHurtCause", cause)
						m:SetAttribute("LastHurtTime", workspace:GetServerTimeNow())
						hum:TakeDamage(damage)
						hitAny = true
					end
				end
			end
		end
		return hitAny
	end,
	countEntitiesAt = function(bx: number, by: number, bz: number): number
		local center = Vector3.new(McConstants.blockToStud(bx, by + 0.5, bz))
		local maxDist = 0.85 * BSIZE
		local count = 0
		for _, p in Players:GetPlayers() do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and (root.Position - center).Magnitude <= maxDist then
				count += 1
			end
		end
		local mobsFolder = workspace:FindFirstChild("Mobs")
		if mobsFolder then
			for _, m in mobsFolder:GetChildren() do
				if m:IsA("Model") then
					local root = (m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")) :: BasePart?
					if root and (root.Position - center).Magnitude <= maxDist then
						count += 1
					end
				end
			end
		end
		return count
	end,
	playEffect = function(kind: string, bx: number, by: number, bz: number, _extra: any?)
		local pos = Vector3.new(McConstants.blockToStud(bx, by, bz))
		Remotes.ProjectileAction:FireAllClients("Hit", kind, pos)
		if kind == "Lightning" then
			local bolt = Instance.new("Part")
			bolt.Name = "LightningBoltFX"
			bolt.Anchored = true
			bolt.CanCollide = false
			bolt.Material = Enum.Material.Neon
			bolt.Color = Color3.fromRGB(210, 235, 255)
			bolt.Size = Vector3.new(BSIZE * 0.45, HEIGHT * BSIZE * 0.6, BSIZE * 0.45)
			bolt.CFrame = CFrame.new(pos + Vector3.new(0, HEIGHT * BSIZE * 0.3, 0))
			bolt.Parent = workspace
			task.delay(0.25, function()
				bolt:Destroy()
			end)
		end
	end,
	igniteTnt = function(bx: number, by: number, bz: number)
		FireSystem.spawnPrimedTnt(bx, by, bz, 80, true)
	end,
	extinguishFireNear = function(bx: number, by: number, bz: number, radiusBlocks: number)
		FireSystem.extinguishNear(bx, by, bz, radiusBlocks)
	end,
	placeFireAt = function(bx: number, by: number, bz: number): boolean
		if WorldApi.getBlock(bx, by, bz) == BlockData.AIR then
			WorldApi.setBlock(bx, by, bz, BlockData.FIRE)
			return true
		end
		return false
	end,
	isFireAt = function(bx: number, by: number, bz: number): boolean
		return WorldApi.getBlock(bx, by, bz) == BlockData.FIRE
	end,
	getChestSlots = function(bx: number, by: number, bz: number)
		local bid = WorldApi.getBlock(bx, by, bz)
		if bid == BlockData.CHEST or bid == 1391 or bid == 1754 or BlockData.isShulkerBox(bid) then
			return getOrCreateChest(bx, by, bz).slots
		end
		return nil
	end,
	getFurnaceState = function(bx: number, by: number, bz: number)
		local bid = WorldApi.getBlock(bx, by, bz)
		if bid == BlockData.FURNACE or bid == 1755 or bid == 1756 then
			return getOrCreateFurnace(bx, by, bz)
		end
		return nil
	end,
	syncChestAt = function(bx: number, by: number, bz: number)
		local c = chests[blockCoordKey(bx, by, bz)]
		if c then sendChestUpdate(c) end
	end,
	syncFurnaceAt = function(bx: number, by: number, bz: number)
		local f = furnaces[blockCoordKey(bx, by, bz)]
		if f then sendFurnaceUpdate(f) end
	end,
	getFluidLevel = getFluidLevel,
	setFluidBlock = setFluidBlock,
	scheduleFluidNeighbors = scheduleFluidAndNeighbors,
	sampleLoadedChunks = function()
		local out: { { cx: number, cz: number } } = {}
		local picked = 0
		for key, _ in chunks do
			local scx, scz = string.match(key, "^(%-?%d+),(%-?%d+)$")
			if scx and scz then
				table.insert(out, { cx = tonumber(scx) :: number, cz = tonumber(scz) :: number })
				picked += 1
				if picked >= 16 then
					break
				end
			end
		end
		return out
	end,
	isUltraWarm = function(bx: number, _bz: number): boolean
		local lw = worldForChunk(math.floor(bx / CHUNK_SIZE))
		return lw ~= nil and lw.format == "nether"
	end,
	onWeatherChanged = function(state, rLvl, tLvl)
		workspace:SetAttribute("WeatherState", state)
		workspace:SetAttribute("RainLevel", rLvl)
		workspace:SetAttribute("ThunderLevel", tLvl)
		local lighting = game:GetService("Lighting")
		if state == "thunder" then
			lighting.FogEnd = 160
		elseif state == "rain" then
			lighting.FogEnd = 240
		else
			lighting.FogEnd = 1000
		end
	end,
	createFallingVisual = function(id: number, bx: number, by: number, bz: number): any
		local folder = workspace:FindFirstChild("FallingBlocks") :: Folder?
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "FallingBlocks"
			folder.Parent = workspace
		end
		local bdef = BlockData.get(id)
		local p = Instance.new("Part")
		p.Name = "FallingBlock_" .. tostring(id)
		p.Anchored = true
		p.CanCollide = false
		p.Size = Vector3.new(BSIZE, BSIZE, BSIZE)
		p.Color = if bdef and bdef.color then bdef.color else Color3.fromRGB(210, 195, 145)
		p.Material = Enum.Material.SmoothPlastic
		p.CFrame = CFrame.new(McConstants.blockToStud(bx, by, bz))
		p:SetAttribute("BlockId", id)
		p.Parent = folder
		return p
	end,
	updateFallingVisual = function(handle: any, x: number, y: number, z: number)
		if typeof(handle) == "Instance" and handle:IsA("BasePart") then
			handle.CFrame = CFrame.new(McConstants.blockToStud(x, y, z))
		end
	end,
	destroyFallingVisual = function(handle: any)
		if typeof(handle) == "Instance" then
			handle:Destroy()
		end
	end,
	maxHeight = HEIGHT,
	isDetectorRailActive = VehicleService.isDetectorRailPowered,
})

BeaconService.init({
	getBlock = WorldApi.getBlock,
	isChunkLoaded = WorldApi.hasChunk,
	getBlockPart = getRenderedBlockPart,
	worldIdForBlock = function(bx: number, bz: number): string?
		local lw = worldForChunk(math.floor(bx / CHUNK_SIZE))
		return if lw then lw.worldId else nil
	end,
	getLoadedWorld = function(worldId: string)
		return loadedByWorldId[worldId]
	end,
	markWorldDirty = function(worldId: string)
		local lw = loadedByWorldId[worldId]
		if lw then
			lw.dirty = true
		end
	end,
	slotForChunk = slotForChunk,
	canReach = canReach,
	closeOtherContainers = function(player: Player)
		clearChestLidViewer(player)
		for _, f in furnaces do
			f.viewers[player] = nil
		end
		for _, c in chests do
			c.viewers[player] = nil
		end
	end,
})

WorldApi.tickFallingBlocks = WorldPhysicsService.tickFallingBlocks
WorldApi.tickRedstone = WorldPhysicsService.tickRedstone
WorldApi.tickRandomBlocks = WorldPhysicsService.tickRandomBlocks
WorldApi.tickWeather = WorldPhysicsService.tickWeather
WorldApi.getWeather = WorldPhysicsService.getWeather
WorldApi.setWeather = WorldPhysicsService.setWeather
WorldApi.isWaterOrWaterlogged = WorldPhysicsService.isWaterOrWaterlogged
WorldApi.tickBeacons = BeaconService.tick
WorldApi.exportWorldBeacons = BeaconService.exportWorldBeacons
WorldApi.handleBeaconClick = BeaconService.handlePaymentClick
WorldApi.handleBeaconShiftFromInv = BeaconService.handleQuickMoveFromInventory
WorldApi.handleBeaconConfirm = BeaconService.handleSetPowers
WorldApi.physics = WorldPhysicsService
WorldApi.trees = TreeDecoratorService

MapService.init({
	getTopSurfaceColorAt = function(worldId: string, wx: number, wz: number): (Color3?, number?)
		local lw = loadedByWorldId[worldId]
		if not lw then
			return nil, nil
		end
		local wGen = getGenForWorld(lw)
		local dim = if lw.format == "nether" then "nether" elseif (lw.format == "end" or lw.format == "the_end") then "the_end" else "overworld"
		local relX = wx - lw.originBX
		local relZ = wz - lw.originBZ
		local r, g, b = WorldGen.getTopSurfaceColor(wGen, relX, relZ, dim)
		local sy = if dim == "overworld" then StructureGen.sampleOverworldSurfaceY(wGen, relX, relZ, 0, 0) else McConstants.SEA_LEVEL
		return Color3.fromRGB(r, g, b), sy
	end,
})

FishingService.init({
	isWaterBlock = function(bx: number, by: number, bz: number): boolean
		return WorldApi.getBlock(bx, by, bz) == BlockData.WATER or WorldPhysicsService.isWaterlogged(bx, by, bz)
	end,
	isRainingAt = function(_bx: number, _by: number, _bz: number): boolean
		local st = WorldPhysicsService.getWeather()
		return st == "rain" or st == "thunder"
	end,
	giveOrDrop = function(player: Player, stack: InventoryTypes.ItemStack, worldPos: Vector3)
		local rem = ServerInventory.giveStack(player, stack)
		if rem > 0 then
			local copy = cloneStack(stack)
			copy.count = rem
			ServerInventory.spawnDrop(worldPos, copy.itemId, rem, copy.durability, { metaStack = copy })
		end
	end,
	spawnXpOrb = ServerInventory.spawnXpOrb,
	damageSlot = ServerInventory.damageTool,
	notifySound = function(pos: Vector3, kind: string)
		Remotes.ProjectileAction:FireAllClients("Hit", "Fish_" .. kind, pos)
	end,
	isSolidBlock = function(bx: number, by: number, bz: number): boolean
		local def = BlockData.get(WorldApi.getBlock(bx, by, bz))
		return def ~= nil and def.solid
	end,
	isJungleBiome = function(bx: number, bz: number): boolean
		local lw = worldForChunk(math.floor(bx / CHUNK_SIZE))
		if not lw or lw.format ~= "overworld" then
			return false
		end
		local b = WorldGen.getBiomeAt(getGenForWorld(lw), bx - lw.originBX, bz - lw.originBZ, "overworld")
		return b == "jungle" or b == "bamboo_jungle" or b == "sparse_jungle"
	end,
})

WorkstationService.init({
	getBlock = WorldApi.getBlock,
	setBlock = function(bx: number, by: number, bz: number, id: number)
		WorldApi.setBlock(bx, by, bz, id)
	end,
	spendXpLevels = PlayerStats.spendXpLevels,
	addXpPoints = function(player: Player, points: number)
		PlayerStats.giveXp(player, points)
	end,
	recordAchievement = function(player: Player, id: string)
		AchievementsService.recordProgress(player, id, 1)
	end,
	playBlockSound = function(bx: number, by: number, bz: number, kind: string)
		Remotes.ProjectileAction:FireAllClients("Hit", "WS_" .. kind, Vector3.new(McConstants.blockToStud(bx, by, bz)))
	end,
	triggerLecternPulse = function(bx: number, by: number, bz: number)
		local ck = blockCoordKey(bx, by, bz)
		local m = blockMeta[ck] or {}
		m.powered = true
		blockMeta[ck] = m
		WorldPhysicsService.onBlockChanged(bx, by, bz, 1760, 1760)
		task.delay(0.15, function()
			local m2 = blockMeta[ck]
			if m2 then
				m2.powered = false
			end
		end)
	end,
	zoomMap = MapService.zoomMap,
	lockMap = MapService.lockMap,
	createMapClone = function(src: InventoryTypes.ItemStack): InventoryTypes.ItemStack?
		local copy = InventoryTypes.cloneStack(src)
		if copy then
			copy.count = 1
		end
		return copy
	end,
})

VehicleService.init({
	getBlock = WorldApi.getBlock,
	setBlock = function(bx: number, by: number, bz: number, id: number)
		WorldApi.setBlock(bx, by, bz, id)
	end,
	getSignalAt = WorldPhysicsService.getSignalAt,
	spawnDrop = ServerInventory.spawnDrop,
	explode = WorldApi.explode,
	openChestContainer = function(player: Player, containerKey: string, slots: { [number]: InventoryTypes.ItemStack }, title: string)
		WorldApi.closeFurnaceViewer(player)
		local c = chests[containerKey]
		if not c then
			c = { key = containerKey, bx = 0, by = 0, bz = 0, title = title, slots = slots, viewers = {} }
			chests[containerKey] = c
		else
			c.slots = slots
			c.title = title
		end
		c.viewers[player] = true
		sendChestUpdate(c)
	end,
})

WorldApi.openMerchant = WorkstationService.openMerchant

function WorldApi.getPlayerDimension(player: Player): string
	local d = player:GetAttribute("Dimension")
	if d == "nether" or d == "the_end" then
		return d :: string
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local bx = select(1, McConstants.studToBlock(root.Position.X, root.Position.Y, root.Position.Z))
		local lw = worldForChunk(math.floor(bx / CHUNK_SIZE))
		if lw then
			if lw.format == "nether" then return "nether" end
			if lw.format == "end" or lw.format == "the_end" then return "the_end" end
		end
	end
	return "overworld"
end

local function ensureCompanionDimension(parentWorldId: string, dim: string): LoadedWorld?
	local base = loadedByWorldId[parentWorldId]
	if not base then
		return nil
	end
	if dim == "overworld" then
		return base
	end
	local compId = parentWorldId .. "::" .. dim
	return WorldApi.ensureWorldLoaded(compId, base.name .. " " .. dim, base.seed, dim)
end

local function buildReturnNetherPortal(cxBx: number, baseY: number, czBz: number): (number, number, number)
	local y0 = math.clamp(baseY, 12, HEIGHT - 8)
	for dx = -1, 2 do
		for dz = -1, 1 do
			WorldApi.setBlock(cxBx + dx, y0 - 1, czBz + dz, BlockData.OBSIDIAN)
			for dy = 0, 3 do
				WorldApi.setBlock(cxBx + dx, y0 + dy, czBz + dz, BlockData.AIR)
			end
		end
	end
	for dy = 0, 4 do
		WorldApi.setBlock(cxBx - 1, y0 + dy, czBz, BlockData.OBSIDIAN)
		WorldApi.setBlock(cxBx + 2, y0 + dy, czBz, BlockData.OBSIDIAN)
	end
	for dx = 0, 1 do
		WorldApi.setBlock(cxBx + dx, y0, czBz, BlockData.OBSIDIAN)
		WorldApi.setBlock(cxBx + dx, y0 + 4, czBz, BlockData.OBSIDIAN)
		for dy = 1, 3 do
			WorldApi.setBlock(cxBx + dx, y0 + dy, czBz, BlockData.NETHER_PORTAL)
		end
	end
	return cxBx, y0 + 1, czBz
end

local function teleportPlayerToDimension(player: Player, parentWorldId: string, targetDim: string, relX: number, relY: number, relZ: number, kind: string)
	local dstLw = ensureCompanionDimension(parentWorldId, targetDim)
	if not dstLw then
		return
	end
	local char = player.Character
	if not char then
		return
	end

	local destBX = dstLw.originBX + relX
	local destBZ = dstLw.originBZ + relZ
	local destCX = math.floor(destBX / CHUNK_SIZE)
	local destCZ = math.floor(destBZ / CHUNK_SIZE)
	for dz = -1, 1 do
		for dx = -1, 1 do
			WorldApi.ensureChunk(destCX + dx, destCZ + dz)
		end
	end

	local standBX, standBY, standBZ = destBX, math.clamp(relY, 16, HEIGHT - 6), destBZ
	if kind == "nether" then
		local found = false
		for dy = -6, 6 do
			local sy = standBY + dy
			if sy >= 4 and sy < HEIGHT - 2 then
				for dz = -8, 8 do
					for dx = -8, 8 do
						if WorldApi.getBlock(destBX + dx, sy, destBZ + dz) == BlockData.NETHER_PORTAL then
							standBX, standBY, standBZ = destBX + dx, sy, destBZ + dz
							found = true
							break
						end
					end
					if found then break end
				end
			end
			if found then break end
		end
		if not found then
			standBX, standBY, standBZ = buildReturnNetherPortal(destBX, standBY, destBZ)
		end
		AchievementsService.recordProgress(player, "nether_portal", 1)
	elseif targetDim == "the_end" then
		local pbx = dstLw.originBX + 100
		local pbz = dstLw.originBZ
		for dz = -2, 2 do
			for dx = -2, 2 do
				WorldApi.setBlock(pbx + dx, 48, pbz + dz, BlockData.OBSIDIAN)
				for dy = 49, 51 do
					WorldApi.setBlock(pbx + dx, dy, pbz + dz, BlockData.AIR)
				end
			end
		end
		standBX, standBY, standBZ = pbx, 49, pbz
		AchievementsService.recordProgress(player, "end_portal", 1)
	end

	portalCooldownUntil[player] = os.clock() + 4.0
	player:SetAttribute("Dimension", targetDim)
	player:SetAttribute("ClearFallPeak", true)
	local targetStud: Vector3
	if targetDim == "overworld" and kind == "end" then
		local spawnStud = WorldApi.getPlayerRespawnStud(player, parentWorldId)
		if spawnStud then
			targetStud = spawnStud
		elseif overworldReturnPos[player] and overworldReturnPos[player].worldId == parentWorldId then
			targetStud = overworldReturnPos[player].pos
		else
			local gy = WorldApi.getHighestSolidY(dstLw.originBX, dstLw.originBZ) + 2
			targetStud = Vector3.new(McConstants.blockToStud(dstLw.originBX, gy, dstLw.originBZ))
		end
		overworldReturnPos[player] = nil
	else
		targetStud = Vector3.new(McConstants.blockToStud(standBX, standBY, standBZ))
	end
	char:PivotTo(CFrame.new(targetStud + Vector3.new(0, BSIZE * 0.5, 0)))
	Remotes.WorldAction:FireClient(player, "DimensionChange", targetDim, kind)
end

function WorldApi.stepPlayerPortalCheck(player: Player, footId: number, bodyId: number, bodyBX: number, bodyBY: number, bodyBZ: number)
	if (portalCooldownUntil[player] or 0) > os.clock() then
		return
	end
	local inNetherPortal = footId == BlockData.NETHER_PORTAL or bodyId == BlockData.NETHER_PORTAL
	local inEndPortal = footId == BlockData.END_PORTAL or bodyId == BlockData.END_PORTAL
	if not inNetherPortal and not inEndPortal then
		return
	end
	local parentId = player:GetAttribute("ActiveWorldId")
	if type(parentId) ~= "string" or parentId == "" then
		return
	end
	local srcLw = worldForChunk(math.floor(bodyBX / CHUNK_SIZE))
	if not srcLw then
		return
	end
	local curDim = WorldApi.getPlayerDimension(player)
	local relX = bodyBX - srcLw.originBX
	local relZ = bodyBZ - srcLw.originBZ

	if inNetherPortal then
		if curDim == "overworld" then
			teleportPlayerToDimension(player, parentId, "nether", math.floor(relX / 8), math.clamp(bodyBY, 14, 48), math.floor(relZ / 8), "nether")
		elseif curDim == "nether" then
			teleportPlayerToDimension(player, parentId, "overworld", relX * 8, math.clamp(bodyBY, 24, 64), relZ * 8, "nether")
		end
	elseif inEndPortal then
		if curDim == "overworld" then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				overworldReturnPos[player] = { worldId = parentId, pos = root.Position }
			end
			teleportPlayerToDimension(player, parentId, "the_end", 100, 49, 0, "end")
		elseif curDim == "the_end" then
			teleportPlayerToDimension(player, parentId, "overworld", 0, 64, 0, "end")
		end
	end
end

function WorldApi.locateStructureOrBiome(player: Player, targetType: string, targetName: string): (boolean, string)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false, "No active character position."
	end
	local obx, _, obz = McConstants.studToBlock(root.Position.X, root.Position.Y, root.Position.Z)
	local lw = worldForChunk(math.floor(obx / CHUNK_SIZE))
	if not lw then
		return false, "World chunk not loaded."
	end
	local dim = WorldApi.getPlayerDimension(player)
	if targetType == "biome" then
		local res = WorldGen.locateNearestBiome(getGenForWorld(lw), obx - lw.originBX, obz - lw.originBZ, targetName, dim)
		if not res then
			return false, "Could not find biome: " .. targetName
		end
		local dx = res.x - (obx - lw.originBX)
		local dz = res.z - (obz - lw.originBZ)
		local dist = math.floor(math.sqrt(dx * dx + dz * dz))
		return true, string.format("The nearest %s is at [%d, %d, %d] (%d blocks away)", targetName, lw.originBX + res.x, res.y, lw.originBZ + res.z, dist)
	end
	local found = StructureGen.locateNearest(lw.seed, dim, targetName, obx, obz, lw.originBX, lw.originBZ)
	if not found then
		return false, "Could not find structure: " .. targetName
	end
	local dist = math.floor(math.sqrt((found.x - obx) ^ 2 + (found.z - obz) ^ 2))
	return true, string.format("The nearest %s is at [%d, %d, %d] (%d blocks away)", found.kind, found.x, found.y, found.z, dist)
end

local mapRefreshTick = 0
function WorldApi.tickWorkstationsAndWorldEntities(dt: number)
	WorkstationService.tick()
	FishingService.step(dt)
	VehicleService.step(dt)

	for _, cf in campfires do
		for i = 1, 4 do
			local slot = cf.slots[i]
			if slot then
				slot.ticksLeft -= 1
				if slot.ticksLeft <= 0 then
					local rec = RecipeData.matchCampfireCooking(slot.stack.itemId)
					if rec then
						local dropPos = Vector3.new(McConstants.blockToStud(cf.bx, cf.by + 1, cf.bz))
						ServerInventory.spawnDrop(dropPos, rec.resultId, 1)
					end
					cf.slots[i] = nil
				end
			end
		end
	end

	mapRefreshTick += 1
	if mapRefreshTick % 5 == 0 then
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local _, yaw = root.CFrame:ToEulerAnglesYXZ()
				local yawDeg = math.deg(yaw)
				local bx, _, bz = McConstants.studToBlock(root.Position.X, root.Position.Y, root.Position.Z)
				local sel = ServerInventory.getSelectedItem(p)
				local off = ServerInventory.getOffhandItem(p)
				if sel and sel.itemId == 3130 and sel.mapId then
					MapService.refreshForPlayer(p, sel.mapId, bx, bz, yawDeg)
				end
				if off and off.itemId == 3130 and off.mapId and (not sel or off.mapId ~= sel.mapId) then
					MapService.refreshForPlayer(p, off.mapId, bx, bz, yawDeg)
				end
			end
		end
	end
end

local BUCKET_FLUID_BY_NAME: { [string]: number } = {
	water_bucket = BlockData.WATER,
	lava_bucket = BlockData.LAVA,
	cod_bucket = BlockData.WATER,
	salmon_bucket = BlockData.WATER,
	pufferfish_bucket = BlockData.WATER,
	tropical_fish_bucket = BlockData.WATER,
	axolotl_bucket = BlockData.WATER,
	tadpole_bucket = BlockData.WATER,
}

local function handleUseBucket(player: Player, ox: number, oy: number, oz: number, dx: any, dy: any, dz: any)
	if not WorldAccessService.checkModifyOrNotify(player) then return end
	if type(dx) ~= "number" or type(dy) ~= "number" or type(dz) ~= "number" then return end
	if not (math.isfinite(dx) and math.isfinite(dy) and math.isfinite(dz)) then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end

	local origin = Vector3.new(ox, oy, oz)
	local dir = Vector3.new(dx, dy, dz)
	if dir.Magnitude < 1e-4 or (origin - root.Position).Magnitude > 8 * BSIZE then
		return
	end

	local held = ServerInventory.getSelectedItem(player)
	local itemDef = held and InventoryTypes.Items[held.itemId]
	if not held or not itemDef then return end

	local creative = AdminConfig.isVerifiedCreative(player)
	local reachStuds = (McConstants.BLOCK_REACH_BLOCKS + 1) * BSIZE

	if held.itemId == 3078 or itemDef.name == "bucket" then
		local hit = WorldApi.raycastVoxel(origin, dir, reachStuds, true)
		if hit and canReach(player, hit.bx, hit.by, hit.bz) and BlockData.isFluid(hit.id) and getFluidLevel(hit.bx, hit.by, hit.bz) == 0 then
			local filledId = if hit.id == BlockData.LAVA then 3080 else 3079
			setFluidBlock(hit.bx, hit.by, hit.bz, BlockData.AIR, 0)
			if creative then
				if not ServerInventory.hasItem(player, filledId) then
					ServerInventory.giveItem(player, filledId, 1)
				end
			else
				ServerInventory.replaceSelected(player, filledId)
			end
			return
		end
		local wHit = WorldApi.raycastVoxel(origin, dir, reachStuds, false)
		if wHit and canReach(player, wHit.bx, wHit.by, wHit.bz) and WorldPhysicsService.isWaterlogged(wHit.bx, wHit.by, wHit.bz) then
			if WorldPhysicsService.setWaterlogged(wHit.bx, wHit.by, wHit.bz, false) then
				if creative then
					if not ServerInventory.hasItem(player, 3079) then
						ServerInventory.giveItem(player, 3079, 1)
					end
				else
					ServerInventory.replaceSelected(player, 3079)
				end
			end
		end
		return
	end

	local fluidId = BUCKET_FLUID_BY_NAME[itemDef.name]
	if not fluidId then return end

	local hit = WorldApi.raycastVoxel(origin, dir, reachStuds, false)
	if not hit then return end
	if fluidId == BlockData.WATER and canReach(player, hit.bx, hit.by, hit.bz) and WorldPhysicsService.setWaterlogged(hit.bx, hit.by, hit.bz, true) then
		if not creative then
			ServerInventory.replaceSelected(player, 3078)
		end
		return
	end
	local hitDef = BlockData.get(hit.id)
	local tx, ty, tz = hit.bx + hit.nx, hit.by + hit.ny, hit.bz + hit.nz
	if hitDef and not hitDef.solid and hitDef.interact == nil and isFluidReplaceable(hit.id) then
		tx, ty, tz = hit.bx, hit.by, hit.bz
	end
	if ty < 1 or ty >= HEIGHT or not canReach(player, tx, ty, tz) then return end

	WorldApi.ensureChunk(math.floor(tx / CHUNK_SIZE), math.floor(tz / CHUNK_SIZE))
	local curId = WorldApi.getBlock(tx, ty, tz)
	if curId ~= BlockData.AIR and not isFluidReplaceable(curId) then return end
	if curId == fluidId and getFluidLevel(tx, ty, tz) == 0 then return end

	if not creative then
		if not ServerInventory.replaceSelected(player, 3078) then return end
	end

	if curId == BlockData.LAVA and fluidId == BlockData.WATER then
		setFluidBlock(tx, ty, tz, if getFluidLevel(tx, ty, tz) == 0 then BlockData.OBSIDIAN else BlockData.COBBLESTONE, 0)
	else
		setFluidBlock(tx, ty, tz, fluidId, 0)
		scheduleFluidAndNeighbors(tx, ty, tz)
	end
end

local function tryInteractBed(player: Player, bx: number, by: number, bz: number)
	local id = WorldApi.getBlock(bx, by, bz)
	if not BlockData.isBed(id) then return end
	local lwCheck = worldForChunk(math.floor(bx / CHUNK_SIZE))
	if lwCheck and (lwCheck.format == "nether" or lwCheck.format == "end" or lwCheck.format == "the_end") then
		WorldApi.setBlock(bx, by, bz, BlockData.AIR)
		WorldApi.explode(Vector3.new(McConstants.blockToStud(bx, by, bz)), 5)
		return
	end
	local hx, hy, hz, bed = resolveHeadCoord(bx, by, bz)
	if not bed then return end

	local activeWorldId = player:GetAttribute("ActiveWorldId")
	if type(activeWorldId) ~= "string" or activeWorldId == "" then return end

	local map = bedRespawns[activeWorldId]
	if not map then
		map = {}
		bedRespawns[activeWorldId] = map
	end
	local prev = map[player.UserId]
	local spawnChanged = not prev or prev.bx ~= hx or prev.by ~= hy or prev.bz ~= hz
	map[player.UserId] = { bx = hx, by = hy, bz = hz }
	local lw = loadedByWorldId[activeWorldId]
	if lw then lw.dirty = true end

	if bed.occupiedBy and bed.occupiedBy ~= player then
		if bed.occupiedBy.Parent and sleepingPlayers[bed.occupiedBy] then
			Remotes.WorldAction:FireClient(player, "BedStatus", "This bed is occupied")
			return
		end
		setBedOccupied(hx, hy, hz, bed.facing, nil)
	end

	if not WorldApi.isSleepTime() then
		Remotes.WorldAction:FireClient(player, "BedStatus", if spawnChanged then "Respawn point set — You can sleep only at night" else "You can sleep only at night")
		return
	end

	if isBlockSolidAt(hx, hy + 1, hz) or not findBedStandUpPos(hx, hy, hz, bed.facing) then
		Remotes.WorldAction:FireClient(player, "BedStatus", "This bed is obstructed")
		return
	end

	local creative = AdminConfig.isVerifiedCreative(player)
	if not creative then
		local mobsFolder = workspace:FindFirstChild("Mobs")
		if mobsFolder then
			local bedX, bedY, bedZ = hx * BSIZE + BSIZE * 0.5, hy * BSIZE, hz * BSIZE + BSIZE * 0.5
			for _, m in mobsFolder:GetChildren() do
				if m:IsA("Model") and m:GetAttribute("IsHostile") == true then
					local mHum = m:FindFirstChildOfClass("Humanoid")
					local mRoot = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") :: BasePart?
					if mHum and mHum.Health > 0 and mRoot then
						local pPos = mRoot.Position
						if math.abs(pPos.X - bedX) <= 8 * BSIZE
							and math.abs(pPos.Y - bedY) <= 5 * BSIZE
							and math.abs(pPos.Z - bedZ) <= 8 * BSIZE then
							Remotes.WorldAction:FireClient(player, "BedStatus", "You may not rest now, there are monsters nearby")
							return
						end
					end
				end
			end
		end
	end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (hum and hum.Health > 0 and root) then return end

	if sleepingPlayers[player] then
		WorldApi.wakePlayer(player, false, nil)
	end

	hum.PlatformStand = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = buildLyingCFrame(hx, hy, hz, bed.facing, root)
	root.Anchored = true

	sleepingPlayers[player] = {
		player = player,
		worldId = activeWorldId,
		hx = hx,
		hy = hy,
		hz = hz,
		facing = bed.facing,
		ticks = 0,
	}
	player:SetAttribute("IsSleeping", true)
	setBedOccupied(hx, hy, hz, bed.facing, player)
	if spawnChanged then
		Remotes.WorldAction:FireClient(player, "BedStatus", "Respawn point set")
	end
	broadcastWorldSleepCounts(activeWorldId)
end

-- WorldAction remote handler (Break, Place, Interact, UseBucket, WakeUp)
Remotes.WorldAction.OnServerEvent:Connect(function(player: Player, action: any, bx: any, by: any, bz: any, px: any, py: any, pz: any, extra: any)
	if type(action) ~= "string" then return end
	if action == "WakeUp" then
		WorldApi.wakePlayer(player, true, nil)
		return
	end
	if sleepingPlayers[player] then return end
	if type(bx) ~= "number" or type(by) ~= "number" or type(bz) ~= "number" then return end
	if not (math.isfinite(bx) and math.isfinite(by) and math.isfinite(bz)) then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end

	if action == "UseBucket" then
		handleUseBucket(player, bx, by, bz, px, py, pz)
		return
	elseif action == "FishCast" then
		if type(px) ~= "number" or type(py) ~= "number" or type(pz) ~= "number" then return end
		if not (math.isfinite(px) and math.isfinite(py) and math.isfinite(pz)) then return end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then return end
		local st = ServerInventory.getState(player)
		local held = ServerInventory.getSelectedItem(player)
		local slotIdx: number? = if st then st.selected else nil
		if not held or held.itemId ~= 3098 then
			local off = ServerInventory.getOffhandItem(player)
			if off and off.itemId == 3098 then
				held = off
				slotIdx = 40
			elseif not FishingService.hasActiveBobber(player) then
				return
			else
				held = nil
			end
		end
		FishingService.castOrReel(player, Vector3.new(bx, by, bz), Vector3.new(px, py, pz), held, slotIdx)
		return
	elseif action == "CreateMap" then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then return end
		local held = ServerInventory.getSelectedItem(player)
		local useOff = false
		if not held or held.itemId ~= 3238 then
			local off = ServerInventory.getOffhandItem(player)
			if off and off.itemId == 3238 then
				held = off
				useOff = true
			else
				return
			end
		end
		local mbx, _, mbz = McConstants.studToBlock(root.Position.X, root.Position.Y, root.Position.Z)
		local lw = worldForChunk(math.floor(mbx / CHUNK_SIZE))
		local worldId = if lw then lw.worldId else (tostring(player:GetAttribute("ActiveWorldId") or "default"))
		local dim = WorldApi.getPlayerDimension(player)
		local _, filledStack = MapService.createFilledMap(worldId, dim, mbx, mbz, 0)
		local creative = AdminConfig.isVerifiedCreative(player)
		if not creative then
			local consumed = if useOff then ServerInventory.consumeOffhand(player, 1) else ServerInventory.consumeSelected(player, 1)
			if not consumed then return end
		end
		local rem = ServerInventory.giveStack(player, filledStack)
		if rem > 0 then
			ServerInventory.spawnDrop(root.Position + Vector3.new(0, 1, 0), filledStack.itemId, rem, nil, { metaStack = filledStack })
		end
		if filledStack.mapId then
			local _, yaw = root.CFrame:ToEulerAnglesYXZ()
			MapService.refreshForPlayer(player, filledStack.mapId, mbx, mbz, math.deg(yaw))
		end
		return
	elseif action == "VehicleInteract" or action == "VehicleAttack" then
		if type(extra) ~= "table" then return end
		local vehiclesFolder = workspace:FindFirstChild("Vehicles")
		if not vehiclesFolder then return end
		local targetModel: Model? = nil
		if typeof(extra.model) == "Instance" and (extra.model :: Instance):IsA("Model") and (extra.model :: Instance):IsDescendantOf(vehiclesFolder) then
			targetModel = extra.model :: Model
		elseif type(extra.vehicleId) == "string" then
			for _, m in vehiclesFolder:GetChildren() do
				if m:IsA("Model") and m:GetAttribute("VehicleId") == extra.vehicleId then
					targetModel = m
					break
				end
			end
		end
		if not targetModel then return end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local mPart = targetModel.PrimaryPart or targetModel:FindFirstChildWhichIsA("BasePart")
		if not root or not mPart or (mPart.Position - root.Position).Magnitude > (McConstants.BLOCK_REACH_BLOCKS + 2) * BSIZE then
			return
		end
		if action == "VehicleInteract" then
			VehicleService.interactVehicle(player, targetModel, extra.shift == true)
		else
			VehicleService.attackVehicle(player, targetModel, AdminConfig.isVerifiedCreative(player))
		end
		return
	end

	bx, by, bz = math.floor(bx), math.floor(by), math.floor(bz)
	if not canReach(player, bx, by, bz) then return end

	if action == "PlaceVehicle" then
		if not WorldAccessService.checkModifyOrNotify(player) then return end
		WorldApi.ensureChunk(math.floor(bx / CHUNK_SIZE), math.floor(bz / CHUNK_SIZE))
		local held = ServerInventory.getSelectedItem(player)
		if not held then return end
		if VehicleService.tryPlaceFromItem(player, held.itemId, bx, by, bz) then
			if not AdminConfig.isVerifiedCreative(player) then
				ServerInventory.consumeSelected(player, 1)
			end
		end
		return
	end

	if action == "Break" then
		if not WorldAccessService.checkModifyOrNotify(player) then return end
		local id = WorldApi.getBlock(bx, by, bz)
		local def = BlockData.get(id)
		local creative = AdminConfig.isVerifiedCreative(player)
		if not def or id == BlockData.AIR or (def.hardness < 0 and not creative) then return end

		if creative then
			WorldApi.setBlock(bx, by, bz, BlockData.AIR)
			return
		end

		local held = ServerInventory.getSelectedItem(player)
		local itemDef = held and InventoryTypes.Items[held.itemId]
		local usedShears = itemDef ~= nil and itemDef.toolType == "shears"
		local isRightTool = itemDef ~= nil and itemDef.toolType == def.toolType
		local tier = (if isRightTool and itemDef then itemDef.tier else 0) or 0
		local harvestTier = (if isRightTool and itemDef then (itemDef.harvestTier or itemDef.tier) else 0) or 0
		local speed = if isRightTool and tier > 0 then (McConstants.TOOL_SPEED[tier] or 1) else 1
		local canHarvest = not def.requiresTool or (isRightTool and harvestTier >= def.minTier)
		if usedShears then
			if BlockData.isLeaves(id) or id == 1106 then
				speed = 15
				canHarvest = true
			elseif id >= 1114 and id <= 1129 then
				speed = 5
			end
		end

		local serverNow = workspace:GetServerTimeNow()
		local hasteAmp: number? = if (tonumber(player:GetAttribute("Effect_haste")) or 0) > serverNow
			then math.max(0, tonumber(player:GetAttribute("Effect_haste_amp")) or 0)
			else nil
		local fatigueAmp: number? = if (tonumber(player:GetAttribute("Effect_mining_fatigue")) or 0) > serverNow
			then math.max(0, tonumber(player:GetAttribute("Effect_mining_fatigue_amp")) or 0)
			else nil
		if hasteAmp or fatigueAmp then
			speed *= BeaconData.computeMiningSpeedMultiplier(hasteAmp, fatigueAmp)
		end

		local ench = if held then held.enchants else nil
		local effLevel = if isRightTool and ench then (ench.efficiency or 0) else 0
		if effLevel > 0 then
			speed += effLevel * effLevel + 1
		end
		local silkLevel = if ench then (ench.silk_touch or 0) else 0
		local fortuneLevel = if ench then (ench.fortune or 0) else 0

		local perTick = McConstants.destroyProgressPerTick(def.hardness, speed, canHarvest)
		local minBreakSec = if perTick >= 1 then 0 else math.max(0.05, (1 / perTick) * McConstants.TICK_DURATION * 0.75)
		local now = os.clock()
		if lastBreakTick[player] and now - lastBreakTick[player] < math.min(minBreakSec, 0.04) then
			return
		end
		lastBreakTick[player] = now

		local shulkerMetaStack: InventoryTypes.ItemStack? = nil
		if BlockData.isShulkerBox(id) then
			local c = chests[blockCoordKey(bx, by, bz)]
			local copiedSlots: { [number]: InventoryTypes.ItemStack } = {}
			if c then
				for si = 1, 27 do
					local st = c.slots[si]
					if st and st.count > 0 then
						copiedSlots[si] = cloneStack(st)
					end
				end
			end
			shulkerMetaStack = { itemId = id, count = 1, shulkerSlots = if next(copiedSlots) ~= nil then copiedSlots else nil }
		end

		WorldApi.setBlock(bx, by, bz, BlockData.AIR)
		PlayerStats.addExhaustion(player, 0.005)
		AchievementsService.recordProgress(player, "break_10", 1)
		AchievementsService.recordProgress(player, "break_100", 1)
		local dropPos = Vector3.new(McConstants.blockToStud(bx, by, bz))

		if shulkerMetaStack then
			ServerInventory.spawnDrop(dropPos, id, 1, nil, { metaStack = shulkerMetaStack })
		elseif canHarvest then
			if BlockData.isLeaves(id) then
				spawnLeafDrops(bx, by, bz, id, usedShears or silkLevel > 0)
			elseif silkLevel > 0 and def.xpMax and def.xpMax > 0 then
				ServerInventory.spawnDrop(dropPos, id, 1)
			elseif silkLevel > 0 and (id == BlockData.GLASS or id == BlockData.ICE or id == BlockData.GRASS_BLOCK or id == BlockData.STONE or id == BlockData.MYCELIUM or id == BlockData.PODZOL) then
				ServerInventory.spawnDrop(dropPos, id, 1)
			elseif def.dropItemId then
				local cnt = def.dropCount or 1
				if fortuneLevel > 0 and def.dropItemId ~= id and def.xpMax and def.xpMax > 0 then
					local roll = math.random(0, fortuneLevel + 1)
					cnt = cnt * math.max(1, roll)
				end
				ServerInventory.spawnDrop(dropPos, def.dropItemId, cnt)
			end
			if id == BlockData.SPAWNER then
				ServerInventory.spawnXpOrb(dropPos, 15 + math.random(0, 14) + math.random(0, 14))
			elseif silkLevel <= 0 and def.xpMax and def.xpMax > 0 then
				local xp = math.random(def.xpMin or 0, def.xpMax)
				if xp > 0 then ServerInventory.spawnXpOrb(dropPos, xp) end
			end
		end

		if held and itemDef and itemDef.maxDurability then
			local state = ServerInventory.getState(player)
			if state then
				ServerInventory.damageTool(player, state.selected, 1)
			end
		end

	elseif action == "Place" then
		if not WorldAccessService.checkModifyOrNotify(player) then return end
		if type(px) ~= "number" or type(py) ~= "number" or type(pz) ~= "number" then return end
		if not (math.isfinite(px) and math.isfinite(py) and math.isfinite(pz)) then return end
		px, py, pz = math.floor(px), math.floor(py), math.floor(pz)
		if py < 1 or py >= HEIGHT or not canReach(player, px, py, pz) then return end

		WorldApi.ensureChunk(math.floor(px / CHUNK_SIZE), math.floor(pz / CHUNK_SIZE))
		local targetId = WorldApi.getBlock(px, py, pz)
		local targetDef = BlockData.get(targetId)
		if targetId ~= BlockData.AIR and targetId ~= BlockData.WATER and not (targetDef and targetDef.fluid) then return end

		local useOffhand = type(extra) == "table" and extra.useOffhand == true
		local held = if useOffhand then ServerInventory.getOffhandItem(player) else ServerInventory.getSelectedItem(player)
		local itemDef = held and InventoryTypes.Items[held.itemId]
		local usingOffhand = useOffhand
		if (not itemDef or not itemDef.blockId) and not useOffhand then
			held = ServerInventory.getOffhandItem(player)
			itemDef = held and InventoryTypes.Items[held.itemId]
			usingOffhand = true
		end
		if not itemDef or not itemDef.blockId then return end
		local placeBlockDef = BlockData.get(itemDef.blockId)
		if placeBlockDef and placeBlockDef.solid and isInsidePlayerBody(player, px, py, pz) then
			return
		end
		if BlockData.isSapling(itemDef.blockId) and not BlockData.isValidSaplingSoil(WorldApi.getBlock(px, py - 1, pz)) then
			return
		end

		local function consumePlacedItem(): boolean
			return if usingOffhand then ServerInventory.consumeOffhand(player, 1) else ServerInventory.consumeSelected(player, 1)
		end

		local creative = AdminConfig.isVerifiedCreative(player)
		if BlockData.isBed(itemDef.blockId) then
			local facing = "north"
			if type(extra) == "string" and FACING_DIRS[extra] then
				facing = extra
			elseif type(extra) == "table" and type(extra.facing) == "string" and FACING_DIRS[extra.facing] then
				facing = extra.facing
			else
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					local lv = root.CFrame.LookVector
					if math.abs(lv.X) > math.abs(lv.Z) then
						facing = if lv.X > 0 then "east" else "west"
					else
						facing = if lv.Z > 0 then "south" else "north"
					end
				end
			end
			local d = FACING_DIRS[facing]
			local hx, hy, hz = px + d[1], py, pz + d[2]
			WorldApi.ensureChunk(math.floor(hx / CHUNK_SIZE), math.floor(hz / CHUNK_SIZE))
			local headId = WorldApi.getBlock(hx, hy, hz)
			local headDef = BlockData.get(headId)
			if headId ~= BlockData.AIR and headId ~= BlockData.WATER and not (headDef and headDef.fluid) then
				return
			end
			if isInsidePlayerBody(player, px, py, pz) or isInsidePlayerBody(player, hx, hy, hz) then
				return
			end
			if creative or consumePlacedItem() then
				local footKey = blockCoordKey(px, py, pz)
				local headKey = blockCoordKey(hx, hy, hz)
				beds[footKey] = { key = footKey, bx = px, by = py, bz = pz, facing = facing, part = "foot", occupiedBy = nil }
				beds[headKey] = { key = headKey, bx = hx, by = hy, bz = hz, facing = facing, part = "head", occupiedBy = nil }
				WorldApi.setBlock(px, py, pz, itemDef.blockId)
				WorldApi.setBlock(hx, hy, hz, itemDef.blockId)
				AchievementsService.recordProgress(player, "place_25", 1)
			end
			return
		end

		local placedShulkerSlots: { [number]: InventoryTypes.ItemStack }? = nil
		if BlockData.isShulkerBox(itemDef.blockId) and held and held.shulkerSlots then
			placedShulkerSlots = {}
			for si, st in held.shulkerSlots do
				local idxNum = tonumber(si)
				if idxNum and st and st.count > 0 then
					placedShulkerSlots[idxNum] = cloneStack(st)
				end
			end
		end

		if creative or consumePlacedItem() then
			local meta: BlockMeta? = computePlacementMeta(itemDef.blockId, extra)
			if BlockData.isLeaves(itemDef.blockId) then
				local lmeta: BlockMeta = meta or {}
				lmeta.persistent = true
				meta = lmeta
			elseif BlockData.isSapling(itemDef.blockId) then
				local smeta: BlockMeta = meta or {}
				smeta.stage = 0
				meta = smeta
			end
			WorldApi.setBlock(px, py, pz, itemDef.blockId, meta)
			if placedShulkerSlots then
				local sc = getOrCreateChest(px, py, pz, "Shulker Box")
				sc.slots = placedShulkerSlots
			end
			AchievementsService.recordProgress(player, "place_25", 1)
		end

	elseif action == "UseOnBlock" then
		if not WorldAccessService.checkModifyOrNotify(player) then return end
		local held = ServerInventory.getSelectedItem(player)
		local itemDef = held and InventoryTypes.Items[held.itemId]
		if not itemDef then return end
		local creative = AdminConfig.isVerifiedCreative(player)
		if itemDef.name == "bone_meal" then
			WorldApi.ensureChunk(math.floor(bx / CHUNK_SIZE), math.floor(bz / CHUNK_SIZE))
			local targetId = WorldApi.getBlock(bx, by, bz)
			if BlockData.isSapling(targetId) then
				if not creative and not ServerInventory.consumeSelected(player, 1) then
					return
				end
				local pPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
				Remotes.ProjectileAction:FireAllClients("Hit", "BoneMeal", pPos)
				-- SaplingBlock.isBonemealSuccess: 45% chance per Bone Meal application
				if math.random() < 0.45 then
					WorldApi.advanceSapling(bx, by, bz)
				end
			elseif targetId == BlockData.GRASS_BLOCK and by + 1 < HEIGHT and WorldApi.getBlock(bx, by + 1, bz) == BlockData.AIR then
				if not creative and not ServerInventory.consumeSelected(player, 1) then
					return
				end
				local pPos = Vector3.new(McConstants.blockToStud(bx, by + 1, bz))
				Remotes.ProjectileAction:FireAllClients("Hit", "BoneMeal", pPos)
				local flowers = { 1131, 1132, 1134, 1135, 1140, 1141 }
				for _ = 1, 16 do
					local gx = bx + math.random(-2, 2)
					local gy = by + math.random(-1, 1)
					local gz = bz + math.random(-2, 2)
					if gy >= 1 and gy + 1 < HEIGHT and WorldApi.getBlock(gx, gy, gz) == BlockData.GRASS_BLOCK and WorldApi.getBlock(gx, gy + 1, gz) == BlockData.AIR then
						local plantId = if math.random() < 0.15 then flowers[math.random(1, #flowers)] elseif math.random() < 0.2 then 1108 else 1107
						WorldApi.setBlock(gx, gy + 1, gz, plantId)
					end
				end
			elseif targetId == 1145 or targetId == 1146 or targetId == 1783 or targetId == 1774 then
				if not creative and not ServerInventory.consumeSelected(player, 1) then
					return
				end
				local pPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
				Remotes.ProjectileAction:FireAllClients("Hit", "BoneMeal", pPos)
				if math.random() < 0.40 then
					WorldApi.growTreeAt(bx, by, bz, targetId)
				end
			elseif held and held.count > 0 and WorldPhysicsService.applyBoneMeal(bx, by, bz) then
				if not creative then
					ServerInventory.consumeSelected(player, 1)
				end
				local pPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
				Remotes.ProjectileAction:FireAllClients("Hit", "BoneMeal", pPos)
			end
		elseif itemDef.name == "honeycomb" then
			WorldApi.ensureChunk(math.floor(bx / CHUNK_SIZE), math.floor(bz / CHUNK_SIZE))
			local waxed = WorldPhysicsService.handleCopperUse(bx, by, bz, "honeycomb")
			if waxed then
				if not creative then
					ServerInventory.consumeSelected(player, 1)
				end
				local pPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
				Remotes.ProjectileAction:FireAllClients("Hit", "WaxOn", pPos)
			end
		elseif itemDef.toolType == "axe" then
			WorldApi.ensureChunk(math.floor(bx / CHUNK_SIZE), math.floor(bz / CHUNK_SIZE))
			local targetId = WorldApi.getBlock(bx, by, bz)
			local copperChanged = WorldPhysicsService.handleCopperUse(bx, by, bz, "axe")
			if copperChanged then
				if not creative and held and itemDef.maxDurability then
					local state = ServerInventory.getState(player)
					if state then
						ServerInventory.damageTool(player, state.selected, 1)
					end
				end
				local pPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
				Remotes.ProjectileAction:FireAllClients("Hit", "AxeScrape", pPos)
				return
			end
			local strippedId = BlockData.STRIPPABLE_BLOCKS[targetId]
			if strippedId then
				local curMeta = blockMeta[blockCoordKey(bx, by, bz)]
				WorldApi.setBlock(bx, by, bz, strippedId, curMeta)
				if not creative and held and itemDef.maxDurability then
					local state = ServerInventory.getState(player)
					if state then
						ServerInventory.damageTool(player, state.selected, 1)
					end
				end
				local pPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
				Remotes.ProjectileAction:FireAllClients("Hit", "AxeStrip", pPos)
			end
		elseif itemDef.name == "fire_charge" or itemDef.name == "flint_and_steel" then
			if type(px) ~= "number" or type(py) ~= "number" or type(pz) ~= "number" then return end
			if not (math.isfinite(px) and math.isfinite(py) and math.isfinite(pz)) then return end
			local isFlint = itemDef.name == "flint_and_steel"
			if not held or held.count <= 0 then return end
			if isFlint and not creative and (held.durability or itemDef.maxDurability or 0) <= 0 then return end
			px, py, pz = math.floor(px), math.floor(py), math.floor(pz)
			if by < 1 or by >= HEIGHT then return end
			WorldApi.ensureChunk(math.floor(bx / CHUNK_SIZE), math.floor(bz / CHUNK_SIZE))
			WorldApi.ensureChunk(math.floor(px / CHUNK_SIZE), math.floor(pz / CHUNK_SIZE))
			local effectKind = if isFlint then "FlintAndSteel" else "FireCharge"
			local used, hitKind, hitPos = FireSystem.tryIgniteTarget(bx, by, bz, px, py, pz, effectKind)
			if used and hitKind and hitPos then
				local paid = creative
				if not paid then
					if isFlint then
						local state = ServerInventory.getState(player)
						if state then
							if not held.durability and itemDef.maxDurability then
								held.durability = itemDef.maxDurability
							end
							ServerInventory.damageTool(player, state.selected, 1)
							paid = true
						end
					else
						paid = ServerInventory.consumeSelected(player, 1)
					end
				end
				if paid then
					Remotes.ProjectileAction:FireAllClients("Hit", hitKind, hitPos)
				end
			end
		elseif itemDef.name == "ender_eye" then
			if WorldApi.getBlock(bx, by, bz) == BlockData.END_PORTAL_FRAME then
				if WorldApi.insertEndPortalEye(bx, by, bz) then
					if not creative then
						ServerInventory.consumeSelected(player, 1)
					end
					local pPos = Vector3.new(McConstants.blockToStud(bx, by, bz))
					Remotes.ProjectileAction:FireAllClients("Hit", "EyeInsert", pPos)
				end
			end
		else
			WorldApi.ensureChunk(math.floor(bx / CHUNK_SIZE), math.floor(bz / CHUNK_SIZE))
			local optPx = if type(px) == "number" then math.floor(px) else nil
			local optPy = if type(py) == "number" then math.floor(py) else nil
			local optPz = if type(pz) == "number" then math.floor(pz) else nil
			if WorldPhysicsService.handlePlantOrTillUse(bx, by, bz, itemDef.name, optPx, optPy, optPz) then
				if itemDef.toolType == "hoe" then
					if not creative and held and itemDef.maxDurability then
						local state = ServerInventory.getState(player)
						if state then
							ServerInventory.damageTool(player, state.selected, 1)
						end
					end
				elseif not creative then
					ServerInventory.consumeSelected(player, 1)
				end
			end
		end

	elseif action == "Interact" then
		WorldApi.ensureChunk(math.floor(bx / CHUNK_SIZE), math.floor(bz / CHUNK_SIZE))
		if WorldPhysicsService.tryHarvestSweetBerry(bx, by, bz) > 0 then
			return
		end
		if WorldPhysicsService.handleRedstoneInteract(player, bx, by, bz) then
			return
		end
		local WS_MODE_BY_INTERACT: { [string]: string } = {
			anvil = "Anvil",
			enchanting = "Enchanting",
			brewing = "Brewing",
			smithing = "Smithing",
			stonecutter = "Stonecutter",
			grindstone = "Grindstone",
			loom = "Loom",
			cartography = "Cartography",
			lectern = "Lectern",
		}
		local id = WorldApi.getBlock(bx, by, bz)
		local def = BlockData.get(id)
		if not def or not def.interact then return end
		if def.interact == "crafting" then
			WorldApi.closeFurnaceViewer(player)
			Remotes.OpenContainer:FireClient(player, "Crafting", nil, nil)
		elseif def.interact == "furnace" or def.interact == "smoker" or def.interact == "blast_furnace" then
			if not WorldAccessService.checkModifyOrNotify(player) then return end
			WorldApi.closeFurnaceViewer(player)
			local f = getOrCreateFurnace(bx, by, bz, def.interact :: any)
			f.viewers[player] = true
			sendFurnaceUpdate(f)
		elseif def.interact == "chest" or def.interact == "barrel" or def.interact == "shulker_box" then
			if not WorldAccessService.checkModifyOrNotify(player) then return end
			WorldApi.closeFurnaceViewer(player)
			local title = if def.interact == "barrel" then "Barrel" elseif def.interact == "shulker_box" then "Shulker Box" else "Chest"
			local c = getOrCreateChest(bx, by, bz, title)
			c.viewers[player] = true
			if ChestLid.supports(id) then
				chestLidViewers[player] = { bx = bx, by = by, bz = bz, id = id, open = true }
				syncChestLid(getRenderedBlockPart(bx, by, bz), bx, by, bz)
			end
			sendChestUpdate(c)
		elseif def.interact == "ender_chest" then
			WorldApi.closeFurnaceViewer(player)
			local viewer: ChestLidViewer = { bx = bx, by = by, bz = bz, id = id, open = false }
			chestLidViewers[player] = viewer
			local eKey = "ender_" .. tostring(player.UserId)
			local eSlots = WorkstationService.getEnderChestSlots(player)
			if chestLidViewers[player] ~= viewer then return end
			local ec = chests[eKey]
			if not ec then
				ec = { key = eKey, bx = 0, by = 0, bz = 0, title = "Ender Chest", slots = eSlots, viewers = {} }
				chests[eKey] = ec
			else
				ec.slots = eSlots
			end
			ec.viewers[player] = true
			viewer.open = true
			syncChestLid(getRenderedBlockPart(bx, by, bz), bx, by, bz)
			sendChestUpdate(ec)
		elseif WS_MODE_BY_INTERACT[def.interact] then
			if not WorldAccessService.checkModifyOrNotify(player) then return end
			WorldApi.closeFurnaceViewer(player)
			WorkstationService.openBlockStation(player, WS_MODE_BY_INTERACT[def.interact], bx, by, bz)
		elseif def.interact == "beacon" then
			if not WorldAccessService.checkModifyOrNotify(player) then return end
			WorldApi.closeFurnaceViewer(player)
			BeaconService.openBeacon(player, bx, by, bz)
		elseif def.interact == "bed" then
			if not WorldAccessService.checkModifyOrNotify(player) then return end
			tryInteractBed(player, bx, by, bz)
		elseif def.interact == "campfire" then
			if not WorldAccessService.checkModifyOrNotify(player) then return end
			local held = ServerInventory.getSelectedItem(player)
			local rec = if held then RecipeData.matchCampfireCooking(held.itemId) else nil
			if held and rec then
				local ck = blockCoordKey(bx, by, bz)
				local cf = campfires[ck]
				if not cf then
					cf = { bx = bx, by = by, bz = bz, slots = {} }
					campfires[ck] = cf
				end
				for sIdx = 1, 4 do
					if not cf.slots[sIdx] then
						if AdminConfig.isVerifiedCreative(player) or ServerInventory.consumeSelected(player, 1) then
							cf.slots[sIdx] = { stack = { itemId = held.itemId, count = 1 }, ticksLeft = rec.cookTime or 600 }
						end
						break
					end
				end
			end
		elseif def.interact == "composter" then
			if not WorldAccessService.checkModifyOrNotify(player) then return end
			local ck = blockCoordKey(bx, by, bz)
			local m = blockMeta[ck] or {}
			local lvl = tonumber(m.level) or 0
			if lvl >= 7 then
				m.level = 0
				blockMeta[ck] = m
				ServerInventory.spawnDrop(Vector3.new(McConstants.blockToStud(bx, by + 1, bz)), 3126, 1)
			else
				local held = ServerInventory.getSelectedItem(player)
				local hDef = if held then InventoryTypes.Items[held.itemId] else nil
				if held and hDef and (hDef.category == "food" or BlockData.isSapling(held.itemId) or BlockData.isLeaves(held.itemId) or held.itemId == 1164 or held.itemId == 3364 or held.itemId == 3365 or held.itemId == 1230 or held.itemId == 1232) then
					if AdminConfig.isVerifiedCreative(player) or ServerInventory.consumeSelected(player, 1) then
						m.level = lvl + 1
						blockMeta[ck] = m
					end
				end
			end
		elseif def.interact == "cauldron" then
			if not WorldAccessService.checkModifyOrNotify(player) then return end
			local ck = blockCoordKey(bx, by, bz)
			local m = blockMeta[ck] or {}
			local lvl = if id == 1312 then (tonumber(m.level) or 3) else 0
			local held = ServerInventory.getSelectedItem(player)
			if held and held.itemId == 3079 and id ~= 1312 then -- water bucket fills cauldron
				m.level = 3
				WorldApi.setBlock(bx, by, bz, 1312, m)
				if not AdminConfig.isVerifiedCreative(player) then ServerInventory.replaceSelected(player, 3078) end
			elseif held and held.itemId == 3078 and id == 1312 and lvl >= 3 then -- empty bucket drains
				WorldApi.setBlock(bx, by, bz, 1311, nil)
				if not AdminConfig.isVerifiedCreative(player) then ServerInventory.replaceSelected(player, 3079) end
			elseif held and held.itemId == 3235 and id == 1312 and lvl > 0 then -- glass_bottle fills water
				local newLvl = lvl - 1
				if newLvl <= 0 then
					WorldApi.setBlock(bx, by, bz, 1311, nil)
				else
					m.level = newLvl
					blockMeta[ck] = m
				end
				if not AdminConfig.isVerifiedCreative(player) then
					ServerInventory.consumeSelected(player, 1)
					ServerInventory.giveStack(player, { itemId = 3236, count = 1, potionId = "water" })
				end
			end
		elseif def.interact == "jukebox" then
			if not WorldAccessService.checkModifyOrNotify(player) then return end
			local ck = blockCoordKey(bx, by, bz)
			local m = blockMeta[ck] or {}
			if type(m.discId) == "number" then
				ServerInventory.spawnDrop(Vector3.new(McConstants.blockToStud(bx, by + 1, bz)), m.discId, 1)
				m.discId = nil
				blockMeta[ck] = m
				Remotes.ProjectileAction:FireAllClients("Hit", "JukeboxStop", Vector3.new(McConstants.blockToStud(bx, by, bz)))
			else
				local held = ServerInventory.getSelectedItem(player)
				if held and held.itemId >= 3279 and held.itemId <= 3296 then
					if AdminConfig.isVerifiedCreative(player) or ServerInventory.consumeSelected(player, 1) then
						m.discId = held.itemId
						blockMeta[ck] = m
						Remotes.ProjectileAction:FireAllClients("Hit", "JukeboxPlay", Vector3.new(McConstants.blockToStud(bx, by, bz)))
					end
				end
			end
		elseif def.interact == "respawn_anchor" then
			if not WorldAccessService.checkModifyOrNotify(player) then return end
			local ck = blockCoordKey(bx, by, bz)
			local m = blockMeta[ck] or {}
			local charges = tonumber(m.charges) or 0
			local held = ServerInventory.getSelectedItem(player)
			if held and held.itemId == 1242 and charges < 4 then
				if AdminConfig.isVerifiedCreative(player) or ServerInventory.consumeSelected(player, 1) then
					m.charges = charges + 1
					blockMeta[ck] = m
				end
			elseif charges > 0 then
				local lw = worldForChunk(math.floor(bx / CHUNK_SIZE))
				if lw and lw.format == "nether" then
					local activeWorldId = player:GetAttribute("ActiveWorldId")
					if type(activeWorldId) == "string" and activeWorldId ~= "" then
						local map = bedRespawns[activeWorldId] or {}
						bedRespawns[activeWorldId] = map
						map[player.UserId] = { bx = bx, by = by, bz = bz }
						Remotes.WorldAction:FireClient(player, "BedStatus", "Respawn point set")
					end
				else
					WorldApi.setBlock(bx, by, bz, BlockData.AIR)
					WorldApi.explode(Vector3.new(McConstants.blockToStud(bx, by, bz)), 5)
				end
			end
		elseif def.interact == "trial_spawner" then
			local ck = blockCoordKey(bx, by, bz)
			local m = blockMeta[ck] or {}
			local now = os.clock()
			if (tonumber(m.cooldownUntil) or 0) <= now then
				m.cooldownUntil = now + 30
				blockMeta[ck] = m
				if not spawners[ck] then
					spawners[ck] = createSpawnerState(bx, by, bz, "Breeze")
				end
				ServerInventory.spawnDrop(Vector3.new(McConstants.blockToStud(bx, by + 1, bz)), 3360, 1)
			end
		elseif def.interact == "vault" then
			local held = ServerInventory.getSelectedItem(player)
			if held and held.itemId == 3360 then
				local ck = blockCoordKey(bx, by, bz)
				local m = blockMeta[ck] or {}
				m.openedBy = m.openedBy or {}
				if not m.openedBy[player.UserId] then
					if AdminConfig.isVerifiedCreative(player) or ServerInventory.consumeSelected(player, 1) then
						m.openedBy[player.UserId] = true
						blockMeta[ck] = m
						local dropPos = Vector3.new(McConstants.blockToStud(bx, by + 1, bz))
						local rewardId = if math.random() < 0.15 then 2039 elseif math.random() < 0.4 then 3244 elseif math.random() < 0.7 then 3034 else 3036
						local rStack: InventoryTypes.ItemStack = { itemId = rewardId, count = if rewardId == 3036 then 4 else 1 }
						if rewardId == 3244 then
							rStack.storedEnchants = { density = 3, wind_burst = 1 }
						end
						ServerInventory.spawnDrop(dropPos, rewardId, rStack.count, nil, { metaStack = rStack })
						AchievementsService.recordProgress(player, "trial_vault", 1)
					end
				end
			end
		elseif def.interact == "bell" then
			Remotes.ProjectileAction:FireAllClients("Hit", "BellRing", Vector3.new(McConstants.blockToStud(bx, by, bz)))
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastBreakTick[player] = nil
	portalCooldownUntil[player] = nil
	overworldReturnPos[player] = nil
	FishingService.clearPlayer(player)
	WorldApi.wakePlayer(player, false, nil)
	WorldApi.closeFurnaceViewer(player)
end)

return WorldApi
