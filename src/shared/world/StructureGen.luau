--!strict
-- Deterministic Minecraft 1.21.1 chunk-intersecting structure generator and shared climate/surface sampler.
local ImprovedNoise = require(script.Parent.ImprovedNoise)
local McConstants = require(script.Parent.Parent.config.McConstants)

local CHUNK_SIZE = McConstants.CHUNK_SIZE
local HEIGHT = McConstants.CHUNK_HEIGHT
local SEA = McConstants.SEA_LEVEL

local ID = {
	AIR = 0,
	STONE = 1,
	GRASS_BLOCK = 2,
	DIRT = 3,
	OAK_PLANKS = 4,
	COBBLESTONE = 5,
	OAK_LOG = 6,
	OAK_LEAVES = 7,
	SAND = 8,
	GRAVEL = 9,
	BEDROCK = 10,
	COAL_ORE = 11,
	IRON_ORE = 12,
	DIAMOND_ORE = 13,
	GLASS = 14,
	CRAFTING_TABLE = 15,
	FURNACE = 16,
	TORCH = 17,
	WATER = 18,
	SANDSTONE = 19,
	SPRUCE_PLANKS = 1008,
	BIRCH_PLANKS = 1009,
	DARK_OAK_PLANKS = 1013,
	LAVA = 1025,
	SPRUCE_LOG = 1034,
	BIRCH_LOG = 1035,
	DARK_OAK_LOG = 1039,
	WET_SPONGE = 1079,
	CHISELED_SANDSTONE = 1084,
	CUT_SANDSTONE = 1085,
	COBWEB = 1106,
	SHORT_GRASS = 1107,
	FERN = 1108,
	WHITE_WOOL = 1114,
	BLUE_WOOL = 1125,
	RED_WOOL = 1128,
	BLACK_WOOL = 1129,
	BROWN_MUSHROOM = 1145,
	RED_MUSHROOM = 1146,
	GOLD_BLOCK = 1147,
	TNT = 1150,
	BOOKSHELF = 1151,
	MOSSY_COBBLESTONE = 1153,
	OBSIDIAN = 1154,
	FIRE = 1156,
	SOUL_FIRE = 1157,
	SPAWNER = 1158,
	OAK_STAIRS = 1159,
	CHEST = 1160,
	WHEAT = 1164,
	FARMLAND = 1165,
	OAK_DOOR = 1175,
	LADDER = 1176,
	RAIL = 1177,
	COBBLESTONE_STAIRS = 1178,
	SNOW = 1227,
	ICE = 1228,
	SNOW_BLOCK = 1229,
	OAK_FENCE = 1234,
	NETHERRACK = 1235,
	SOUL_SAND = 1236,
	SOUL_SOIL = 1237,
	BASALT = 1238,
	GLOWSTONE = 1242,
	MAGENTA_STAINED_GLASS = 1250,
	PURPLE_STAINED_GLASS = 1258,
	STONE_BRICKS = 1273,
	MOSSY_STONE_BRICKS = 1274,
	CRACKED_STONE_BRICKS = 1275,
	CHISELED_STONE_BRICKS = 1276,
	PACKED_MUD = 1277,
	INFESTED_STONE_BRICKS = 1281,
	IRON_BARS = 1288,
	GLASS_PANE = 1290,
	VINE = 1297,
	STONE_BRICK_STAIRS = 1301,
	NETHER_BRICKS = 1305,
	NETHER_BRICK_FENCE = 1306,
	NETHER_WART = 1308,
	BREWING_STAND = 1310,
	CAULDRON = 1311,
	END_PORTAL_FRAME = 1316,
	END_STONE = 1317,
	ENDER_CHEST = 1324,
	EMERALD_BLOCK = 1327,
	COBBLESTONE_WALL = 1333,
	ANVIL = 1388,
	REDSTONE_BLOCK = 1396,
	ORANGE_TERRACOTTA = 1406,
	BLUE_TERRACOTTA = 1416,
	PRISMARINE = 1447,
	PRISMARINE_BRICKS = 1448,
	DARK_PRISMARINE = 1449,
	SEA_LANTERN = 1456,
	HAY_BLOCK = 1457,
	PACKED_ICE = 1476,
	OAK_SLAB = 1519,
	STONE_BRICK_SLAB = 1536,
	SMOOTH_SANDSTONE = 1544,
	SPRUCE_FENCE = 1555,
	DARK_OAK_FENCE = 1560,
	SPRUCE_DOOR = 1563,
	DARK_OAK_DOOR = 1568,
	END_ROD = 1571,
	PURPUR_BLOCK = 1574,
	PURPUR_PILLAR = 1575,
	END_STONE_BRICKS = 1577,
	MAGMA_BLOCK = 1587,
	RED_NETHER_BRICKS = 1589,
	SHULKER_BOX = 1593,
	BARREL = 1754,
	GRINDSTONE = 1759,
	LECTERN = 1760,
	BELL = 1763,
	LANTERN = 1764,
	SOUL_LANTERN = 1765,
	COMPOSTER = 1814,
	CRYING_OBSIDIAN = 1822,
	BLACKSTONE = 1829,
	POLISHED_BLACKSTONE = 1833,
	POLISHED_BLACKSTONE_BRICKS = 1834,
	GILDED_BLACKSTONE = 1840,
	AMETHYST_BLOCK = 1883,
	BUDDING_AMETHYST = 1884,
	AMETHYST_CLUSTER = 1885,
	TUFF = 1889,
	POLISHED_TUFF = 1893,
	CHISELED_TUFF = 1897,
	TUFF_BRICKS = 1898,
	CALCITE = 1903,
	SCULK_SENSOR = 1906,
	SCULK = 1908,
	SCULK_CATALYST = 1910,
	SCULK_SHRIEKER = 1911,
	COPPER_BLOCK = 1912,
	OXIDIZED_COPPER = 1915,
	OXIDIZED_CUT_COPPER = 1918,
	CUT_COPPER = 1921,
	COPPER_BULB = 1978,
	MOSS_BLOCK = 1996,
	DEEPSLATE = 2003,
	DEEPSLATE_BRICKS = 2016,
	CHISELED_DEEPSLATE = 2020,
	CRACKED_DEEPSLATE_BRICKS = 2021,
	SMOOTH_BASALT = 2024,
	REINFORCED_DEEPSLATE = 2034,
	TRIAL_SPAWNER = 2037,
	VAULT = 2038,
}

export type NoiseBundle = {
	seed: number,
	heightNoise: ImprovedNoise.NoiseSampler,
	detailNoise: ImprovedNoise.NoiseSampler,
	biomeNoise: ImprovedNoise.NoiseSampler,
	caveNoise: ImprovedNoise.NoiseSampler,
	oreNoise: ImprovedNoise.NoiseSampler,
	humidityNoise: ImprovedNoise.NoiseSampler,
	erosionNoise: ImprovedNoise.NoiseSampler,
	weirdnessNoise: ImprovedNoise.NoiseSampler,
}

export type SpawnerPlacement = {
	bx: number,
	by: number,
	bz: number,
	mobKind: string,
}

export type ChestPlacement = {
	bx: number,
	by: number,
	bz: number,
	lootTable: string,
}

export type StructureLocateResult = {
	kind: string,
	x: number,
	y: number,
	z: number,
}

type StructurePlacement = {
	kind: string,
	ax: number,
	ay: number,
	az: number,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	subSeed: number,
	biome: string,
}

type Writer = {
	buf: buffer?,
	baseX: number,
	baseZ: number,
	minY: number,
	maxY: number,
	spawners: { SpawnerPlacement }?,
	chests: { ChestPlacement }?,
}

local StructureGen = {}

-- Cached noise bundles for standalone StructureGen calls (max 8 recent seeds).
local bundleCache: { [number]: NoiseBundle } = {}
local bundleOrder: { number } = {}

local function getNoiseBundle(seed: number): NoiseBundle
	local existing = bundleCache[seed]
	if existing then
		return existing
	end
	local b: NoiseBundle = {
		seed = seed,
		heightNoise = ImprovedNoise.new(seed),
		detailNoise = ImprovedNoise.new(seed + 101),
		biomeNoise = ImprovedNoise.new(seed + 202),
		caveNoise = ImprovedNoise.new(seed + 303),
		oreNoise = ImprovedNoise.new(seed + 404),
		humidityNoise = ImprovedNoise.new(seed + 505),
		erosionNoise = ImprovedNoise.new(seed + 606),
		weirdnessNoise = ImprovedNoise.new(seed + 707),
	}
	bundleCache[seed] = b
	table.insert(bundleOrder, seed)
	if #bundleOrder > 8 then
		local oldest = table.remove(bundleOrder, 1)
		if oldest ~= nil then
			bundleCache[oldest] = nil
		end
	end
	return b
end

local function hashInt(a: number, b: number, c: number, seed: number): number
	local x = math.floor(a)
	local y = math.floor(b)
	local z = math.floor(c)
	local s = math.floor(seed)
	local h = bit32.bxor(x * 374761393, y * 668265263, z * 1442695041, s * 1597334677)
	h = bit32.bxor(h, bit32.rshift(h, 13))
	h = (h * 1274126177) % 4294967296
	h = bit32.bxor(h, bit32.rshift(h, 16))
	return h
end

local function sampleClimate(bundle: NoiseBundle, wx: number, wz: number): (number, number, number, number, number)
	local cont = bundle.heightNoise:fractal2D(wx * 0.0055, wz * 0.0055, 3, 0.5, 2.0)
	local temp = bundle.biomeNoise:fractal2D(wx * 0.0045, wz * 0.0045, 2, 0.5, 2.0)
	local humidNoise: ImprovedNoise.NoiseSampler = bundle.humidityNoise or bundle.biomeNoise
	local erosionNoise: ImprovedNoise.NoiseSampler = bundle.erosionNoise or bundle.detailNoise
	local weirdNoise: ImprovedNoise.NoiseSampler = bundle.weirdnessNoise or bundle.heightNoise
	local humid = humidNoise:fractal2D((wx + 311) * 0.0048, (wz - 577) * 0.0048, 2, 0.5, 2.0)
	local erosion = erosionNoise:fractal2D((wx - 919) * 0.0055, (wz + 431) * 0.0055, 2, 0.5, 2.0)
	local weird = weirdNoise:fractal2D((wx + 1237) * 0.0068, (wz + 853) * 0.0068, 2, 0.5, 2.0)
	return cont, temp, humid, erosion, weird
end

-- Shared Overworld biome classifier used by both WorldGen and StructureGen.
function StructureGen.sampleOverworldBiome(bundle: NoiseBundle, wx: number, wz: number, wy: number?): string
	local cont, temp, humid, erosion, weird = sampleClimate(bundle, wx, wz)
	if wy ~= nil then
		if wy <= 13 and erosion < -0.10 then
			return "deep_dark"
		elseif wy <= 19 and humid > 0.14 then
			return "lush_caves"
		elseif wy <= 19 and humid < -0.14 then
			return "dripstone_caves"
		end
	end

	if cont < -0.22 then
		if weird > 0.16 and humid > 0.02 then
			return "mushroom_fields"
		end
		return "deep_ocean"
	elseif cont < -0.10 then
		if weird > 0.24 and humid > 0.08 then
			return "mushroom_fields"
		end
		return "ocean"
	end

	-- Surface-exposed cave sinkhole/karst pockets (kept clear of spawn 0,0)
	if cont >= -0.05 and (wx * wx + wz * wz) > 1024 then
		if erosion < -0.18 and weird > 0.14 then
			return "deep_dark"
		elseif humid > 0.16 and weird < -0.15 then
			return "lush_caves"
		elseif humid < -0.16 and weird < -0.15 then
			return "dripstone_caves"
		end
	end

	if temp < -0.14 then
		return if humid < 0.0 then "snowy_plains" else "snowy_taiga"
	elseif temp < -0.03 then
		if weird > 0.12 and cont > 0.06 then
			return "cherry_grove"
		end
		return if humid >= 0.02 then "taiga" else "birch_forest"
	elseif temp < 0.13 then
		if erosion > 0.14 and humid > 0.02 then
			return "swamp"
		elseif humid >= 0.15 then
			return "dark_forest"
		elseif humid >= 0.02 then
			return if weird > 0.08 then "flower_forest" else "forest"
		elseif weird > 0.16 then
			return "cherry_grove"
		elseif weird < -0.15 then
			return "birch_forest"
		else
			return "plains"
		end
	else
		if humid >= 0.14 then
			return if erosion > 0.08 then "mangrove_swamp" else "jungle"
		elseif humid >= -0.02 then
			return "savanna"
		elseif cont > 0.12 or weird > 0.10 then
			return "badlands"
		else
			return "desert"
		end
	end
end

-- Shared Overworld terrain surface height matching WorldGen column shaping.
function StructureGen.sampleOverworldSurfaceY(
	bundle: NoiseBundle,
	wx: number,
	wz: number,
	originBX: number?,
	originBZ: number?
): (number, string)
	local oX = originBX or 0
	local oZ = originBZ or 0
	local relX = wx - oX
	local relZ = wz - oZ
	local spawnDist = math.sqrt(relX * relX + relZ * relZ)

	local biome = StructureGen.sampleOverworldBiome(bundle, wx, wz, nil)
	local hills = bundle.detailNoise:fractal2D(wx * 0.045, wz * 0.045, 3, 0.45, 2.0)
	local cont, _, _, erosion, weird = sampleClimate(bundle, wx, wz)

	local hFloat = 24 + cont * 16 + hills * 7
	if biome == "deep_ocean" then
		hFloat = 9 + hills * 4
	elseif biome == "ocean" then
		hFloat = 14 + hills * 4.5
	elseif biome == "swamp" or biome == "mangrove_swamp" then
		hFloat = SEA + 0.5 + hills * 3.2
	elseif biome == "plains" or biome == "desert" or biome == "snowy_plains" then
		hFloat = 22.5 + cont * 5 + hills * 3.5
	elseif biome == "savanna" then
		hFloat = 23.5 + cont * 7 + hills * 4.0
	elseif biome == "badlands" then
		local plateau = math.floor(math.max(0, cont * 18 + weird * 12) / 3) * 3
		hFloat = 24 + plateau + hills * 2.5
	elseif biome == "cherry_grove" then
		hFloat = 28 + math.max(0, cont) * 14 + hills * 6.5
	elseif biome == "mushroom_fields" then
		hFloat = 23 + math.abs(weird) * 6 + hills * 3.5
	elseif biome == "deep_dark" then
		hFloat = 15 + hills * 3.0
	elseif biome == "lush_caves" or biome == "dripstone_caves" then
		hFloat = 17 + hills * 3.5
	elseif erosion < -0.15 then
		hFloat += math.abs(erosion + 0.15) * 18
	end

	-- Keep spawn plateau walkable at y~23 within 14 blocks of world slot origin.
	if spawnDist < 14 then
		hFloat = 23 + hills * 1.1
		if biome == "ocean" or biome == "deep_ocean" or biome == "deep_dark" or biome == "lush_caves" or biome == "dripstone_caves" then
			biome = "plains"
		end
	elseif spawnDist < 24 then
		local t = (spawnDist - 14) / 10
		local safeH = 23 + hills * 1.1
		hFloat = safeH + (hFloat - safeH) * t
	end

	local surfaceY = math.clamp(math.floor(hFloat), 6, HEIGHT - 10)
	return surfaceY, biome
end

function StructureGen.sampleNetherBiome(bundle: NoiseBundle, wx: number, wz: number): string
	local biomeVal = bundle.biomeNoise:fractal2D((wx + 4096) * 0.008, (wz - 4096) * 0.008, 2, 0.5, 2.0)
	if biomeVal < -0.25 then
		return "soul_sand_valley"
	elseif biomeVal < -0.05 then
		return "basalt_deltas"
	elseif biomeVal >= 0.45 then
		return "warped_forest"
	elseif biomeVal >= 0.20 then
		return "crimson_forest"
	end
	return "nether_wastes"
end

-- Low-level writer helpers
local function setBlock(w: Writer, wx: number, wy: number, wz: number, id: number)
	if not w.buf or wy < w.minY or wy > w.maxY then
		return
	end
	local lx = wx - w.baseX
	local lz = wz - w.baseZ
	if lx >= 0 and lx < CHUNK_SIZE and lz >= 0 and lz < CHUNK_SIZE then
		buffer.writeu16(w.buf, ((wy * CHUNK_SIZE + lz) * CHUNK_SIZE + lx) * 2, id)
	end
end

local function getBlock(w: Writer, wx: number, wy: number, wz: number): number
	if not w.buf or wy < 0 or wy >= HEIGHT then
		return 0
	end
	local lx = wx - w.baseX
	local lz = wz - w.baseZ
	if lx >= 0 and lx < CHUNK_SIZE and lz >= 0 and lz < CHUNK_SIZE then
		return buffer.readu16(w.buf, ((wy * CHUNK_SIZE + lz) * CHUNK_SIZE + lx) * 2)
	end
	return 0
end

local function addSpawner(w: Writer, wx: number, wy: number, wz: number, mobKind: string, blockId: number?)
	setBlock(w, wx, wy, wz, blockId or ID.SPAWNER)
	if w.spawners and wy >= w.minY and wy <= w.maxY then
		local lx = wx - w.baseX
		local lz = wz - w.baseZ
		if lx >= 0 and lx < CHUNK_SIZE and lz >= 0 and lz < CHUNK_SIZE then
			table.insert(w.spawners, { bx = wx, by = wy, bz = wz, mobKind = mobKind })
		end
	end
end

local function addChest(w: Writer, wx: number, wy: number, wz: number, lootTable: string)
	setBlock(w, wx, wy, wz, ID.CHEST)
	if w.chests and wy >= w.minY and wy <= w.maxY then
		local lx = wx - w.baseX
		local lz = wz - w.baseZ
		if lx >= 0 and lx < CHUNK_SIZE and lz >= 0 and lz < CHUNK_SIZE then
			table.insert(w.chests, { bx = wx, by = wy, bz = wz, lootTable = lootTable })
		end
	end
end

local function fillBox(w: Writer, x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, id: number)
	local minX = math.max(math.min(x1, x2), w.baseX)
	local maxX = math.min(math.max(x1, x2), w.baseX + CHUNK_SIZE - 1)
	if minX > maxX then return end
	local minZ = math.max(math.min(z1, z2), w.baseZ)
	local maxZ = math.min(math.max(z1, z2), w.baseZ + CHUNK_SIZE - 1)
	if minZ > maxZ then return end
	local minY = math.max(math.min(y1, y2), w.minY)
	local maxY = math.min(math.max(y1, y2), w.maxY)
	for y = minY, maxY do
		for z = minZ, maxZ do
			for x = minX, maxX do
				setBlock(w, x, y, z, id)
			end
		end
	end
end

local function hollowRoom(
	w: Writer,
	x1: number,
	y1: number,
	z1: number,
	x2: number,
	y2: number,
	z2: number,
	wallId: number,
	floorId: number?,
	ceilId: number?,
	interiorId: number?
)
	local lx1, lx2 = math.min(x1, x2), math.max(x1, x2)
	local ly1, ly2 = math.min(y1, y2), math.max(y1, y2)
	local lz1, lz2 = math.min(z1, z2), math.max(z1, z2)
	local cMinX = math.max(lx1, w.baseX)
	local cMaxX = math.min(lx2, w.baseX + CHUNK_SIZE - 1)
	local cMinZ = math.max(lz1, w.baseZ)
	local cMaxZ = math.min(lz2, w.baseZ + CHUNK_SIZE - 1)
	if cMinX > cMaxX or cMinZ > cMaxZ then return end
	local fId = floorId or wallId
	local cId = ceilId or wallId
	local inId = interiorId or ID.AIR
	local cMinY = math.max(ly1, w.minY)
	local cMaxY = math.min(ly2, w.maxY)
	for y = cMinY, cMaxY do
		for z = cMinZ, cMaxZ do
			for x = cMinX, cMaxX do
				local isWall = x == lx1 or x == lx2 or z == lz1 or z == lz2
				if y == ly1 then
					setBlock(w, x, y, z, fId)
				elseif y == ly2 then
					setBlock(w, x, y, z, cId)
				elseif isWall then
					setBlock(w, x, y, z, wallId)
				else
					setBlock(w, x, y, z, inId)
				end
			end
		end
	end
end

local function isSoftGround(id: number): boolean
	return id == ID.AIR
		or id == ID.WATER
		or id == ID.LAVA
		or id == ID.SHORT_GRASS
		or id == ID.FERN
		or id == ID.SNOW
		or id == ID.OAK_LEAVES
end

local function fillFoundation(w: Writer, x1: number, yFloor: number, z1: number, x2: number, z2: number, id: number, maxDepth: number)
	if not w.buf then return end
	local minX = math.max(math.min(x1, x2), w.baseX)
	local maxX = math.min(math.max(x1, x2), w.baseX + CHUNK_SIZE - 1)
	local minZ = math.max(math.min(z1, z2), w.baseZ)
	local maxZ = math.min(math.max(z1, z2), w.baseZ + CHUNK_SIZE - 1)
	for z = minZ, maxZ do
		for x = minX, maxX do
			for dy = 1, maxDepth do
				local py = yFloor - dy
				if py < w.minY then break end
				if isSoftGround(getBlock(w, x, py, z)) then
					setBlock(w, x, py, z, id)
				else
					break
				end
			end
		end
	end
end

local function stoneBrickVariant(x: number, y: number, z: number, subSeed: number): number
	local r = hashInt(x, y, z, subSeed) % 10
	if r == 0 then return ID.MOSSY_STONE_BRICKS
	elseif r == 1 then return ID.CRACKED_STONE_BRICKS
	elseif r == 2 then return ID.INFESTED_STONE_BRICKS end
	return ID.STONE_BRICKS
end

-- ============================================================================
-- Individual Structure Builders
-- ============================================================================

local END_RING_OFFSETS: { { number } } = {
	{ -1, -2 }, { 0, -2 }, { 1, -2 },
	{ -1, 2 }, { 0, 2 }, { 1, 2 },
	{ -2, -1 }, { -2, 0 }, { -2, 1 },
	{ 2, -1 }, { 2, 0 }, { 2, 1 },
}

local function buildStronghold(w: Writer, p: StructurePlacement)
	local px, py, pz = p.ax, p.ay, p.az
	local s = p.subSeed

	-- 1. End Portal Room (9x7x10 centered around px, py, pz)
	hollowRoom(w, px - 4, py - 1, pz - 4, px + 4, py + 5, pz + 5, ID.STONE_BRICKS, ID.STONE_BRICKS, ID.STONE_BRICKS)
	-- Cracked/mossy stone brick accents on walls
	for y = py, py + 4 do
		for x = px - 4, px + 4 do
			if hashInt(x, y, pz - 4, s) % 4 == 0 then
				setBlock(w, x, y, pz - 4, stoneBrickVariant(x, y, pz - 4, s))
			end
		end
	end
	-- Iron bar windows on east/west portal room walls
	for dz = -1, 1 do
		for dy = 2, 3 do
			setBlock(w, px - 4, py + dy, pz + dz, ID.IRON_BARS)
			setBlock(w, px + 4, py + dy, pz + dz, ID.IRON_BARS)
		end
	end
	-- 3x3 Lava pit at py under the portal + 12 END_PORTAL_FRAME at py+1
	for dx = -1, 1 do
		for dz = -1, 1 do
			setBlock(w, px + dx, py - 1, pz + dz, ID.STONE_BRICKS)
			setBlock(w, px + dx, py, pz + dz, ID.LAVA)
			setBlock(w, px + dx, py + 1, pz + dz, ID.AIR)
		end
	end
	for _, off in END_RING_OFFSETS do
		setBlock(w, px + off[1], py, pz + off[2], ID.STONE_BRICKS)
		setBlock(w, px + off[1], py + 1, pz + off[2], ID.END_PORTAL_FRAME)
	end
	-- Stairs & Silverfish Spawner pedestal on south side of portal
	for dx = -1, 1 do
		setBlock(w, px + dx, py, pz + 3, ID.STONE_BRICK_STAIRS)
		setBlock(w, px + dx, py, pz + 4, ID.STONE_BRICKS)
	end
	addSpawner(w, px, py + 1, pz + 3, "silverfish")
	setBlock(w, px - 3, py + 2, pz - 3, ID.TORCH)
	setBlock(w, px + 3, py + 2, pz - 3, ID.TORCH)

	-- 2. Main Westward Corridor + Prison Alcoves (px-14 .. px-4)
	hollowRoom(w, px - 14, py - 1, pz - 2, px - 4, py + 3, pz + 2, ID.STONE_BRICKS, ID.STONE_BRICKS, ID.STONE_BRICKS)
	-- Doorway connecting corridor to End Portal Room
	fillBox(w, px - 4, py, pz - 1, px - 4, py + 2, pz + 1, ID.AIR)
	setBlock(w, px - 4, py, pz, ID.OAK_DOOR)
	setBlock(w, px - 10, py + 2, pz - 1, ID.TORCH)
	setBlock(w, px - 7, py + 2, pz + 1, ID.TORCH)

	-- Prison cell alcove on north of corridor
	hollowRoom(w, px - 12, py - 1, pz - 6, px - 7, py + 3, pz - 2, ID.STONE_BRICKS)
	fillBox(w, px - 11, py, pz - 2, px - 8, py + 1, pz - 2, ID.IRON_BARS)
	setBlock(w, px - 9, py, pz - 2, ID.OAK_DOOR)
	addChest(w, px - 10, py, pz - 5, "stronghold_corridor")

	-- 3. Spiral Staircase Shaft rising up toward y=26 (px-11..px-7, pz+2..pz+6)
	hollowRoom(w, px - 11, py - 1, pz + 2, px - 7, py + 12, pz + 6, ID.STONE_BRICKS)
	fillBox(w, px - 10, py, pz + 2, px - 8, py + 2, pz + 2, ID.AIR)
	fillBox(w, px - 9, py, pz + 4, px - 9, py + 11, pz + 4, ID.STONE_BRICKS)
	for step = 0, 10 do
		local sx = if step % 4 == 0 then px - 10 elseif step % 4 == 1 then px - 8 elseif step % 4 == 2 then px - 8 else px - 10
		local sz = if step % 4 < 2 then pz + 3 else pz + 5
		setBlock(w, sx, py + step, sz, ID.STONE_BRICK_SLAB)
	end
	addChest(w, px - 8, py, pz + 5, "stronghold_crossing")

	-- 4. Grand Two-Story Library (px-25 .. px-14, py-1 .. py+7, pz-5 .. pz+5)
	hollowRoom(w, px - 25, py - 1, pz - 5, px - 14, py + 7, pz + 5, ID.STONE_BRICKS, ID.OAK_PLANKS, ID.STONE_BRICKS)
	fillBox(w, px - 14, py, pz - 1, px - 14, py + 2, pz + 1, ID.AIR)
	-- Bookshelf walls and pillars
	for y = py, py + 5 do
		for z = pz - 4, pz + 4 do
			if z ~= pz and math.abs(z - pz) ~= 1 then
				setBlock(w, px - 24, y, z, ID.BOOKSHELF)
			end
		end
		for x = px - 23, px - 16 do
			if x ~= px - 19 then
				setBlock(w, x, y, pz - 4, ID.BOOKSHELF)
				setBlock(w, x, y, pz + 4, ID.BOOKSHELF)
			end
		end
		setBlock(w, px - 20, y, pz - 2, ID.BOOKSHELF)
		setBlock(w, px - 20, y, pz + 2, ID.BOOKSHELF)
	end
	-- Upper wooden gallery + fence rail
	fillBox(w, px - 24, py + 3, pz - 4, px - 15, py + 3, pz - 3, ID.OAK_PLANKS)
	fillBox(w, px - 24, py + 3, pz + 3, px - 15, py + 3, pz + 4, ID.OAK_PLANKS)
	fillBox(w, px - 24, py + 3, pz - 2, px - 22, py + 3, pz + 2, ID.OAK_PLANKS)
	for x = px - 22, px - 16 do
		setBlock(w, x, py + 4, pz - 3, ID.OAK_FENCE)
		setBlock(w, x, py + 4, pz + 3, ID.OAK_FENCE)
	end
	setBlock(w, px - 18, py, pz, ID.LECTERN)
	setBlock(w, px - 23, py + 6, pz - 3, ID.COBWEB)
	setBlock(w, px - 23, py + 6, pz + 3, ID.COBWEB)
	setBlock(w, px - 17, py + 2, pz - 2, ID.TORCH)
	setBlock(w, px - 17, py + 2, pz + 2, ID.TORCH)
	addChest(w, px - 23, py, pz - 3, "stronghold_library")
	addChest(w, px - 23, py + 4, pz + 3, "stronghold_library")
end

local function buildVillageHouse(
	w: Writer,
	x1: number,
	y: number,
	z1: number,
	x2: number,
	h: number,
	z2: number,
	wallId: number,
	logId: number,
	roofId: number,
	doorId: number
)
	fillFoundation(w, x1, y, z1, x2, z2, ID.COBBLESTONE, 6)
	hollowRoom(w, x1, y, z1, x2, y + h, z2, wallId, ID.COBBLESTONE, roofId)
	-- Corner logs
	for dy = 0, h do
		setBlock(w, x1, y + dy, z1, logId)
		setBlock(w, x2, y + dy, z1, logId)
		setBlock(w, x1, y + dy, z2, logId)
		setBlock(w, x2, y + dy, z2, logId)
	end
	-- Pitched roof cap
	fillBox(w, x1 + 1, y + h + 1, z1 + 1, x2 - 1, y + h + 1, z2 - 1, roofId)
	-- Door on south face + glass pane windows
	local midX = math.floor((x1 + x2) * 0.5)
	local midZ = math.floor((z1 + z2) * 0.5)
	setBlock(w, midX, y + 1, z2, doorId)
	setBlock(w, midX, y + 2, z2, ID.AIR)
	setBlock(w, x1, y + 2, midZ, ID.GLASS_PANE)
	setBlock(w, x2, y + 2, midZ, ID.GLASS_PANE)
	setBlock(w, midX, y + 2, z1, ID.GLASS_PANE)
	setBlock(w, midX, y + 3, z2 - 1, ID.TORCH)
end

local function buildVillage(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	local isDesert = p.biome == "desert" or p.biome == "badlands"
	local isSpruce = p.biome == "taiga" or p.biome == "snowy_plains" or p.biome == "snowy_taiga"
	local wallId = if isDesert then ID.SANDSTONE elseif isSpruce then ID.SPRUCE_PLANKS else ID.OAK_PLANKS
	local logId = if isDesert then ID.SMOOTH_SANDSTONE elseif isSpruce then ID.SPRUCE_LOG else ID.OAK_LOG
	local roofId = if isDesert then ID.CUT_SANDSTONE elseif isSpruce then ID.SPRUCE_PLANKS else ID.OAK_STAIRS
	local doorId = if isSpruce then ID.SPRUCE_DOOR else ID.OAK_DOOR
	local pathId = if isDesert then ID.SMOOTH_SANDSTONE else ID.PACKED_MUD

	-- Roads & Town Square
	fillFoundation(w, ax - 3, ay + 1, az - 3, ax + 3, az + 3, ID.COBBLESTONE, 4)
	fillBox(w, ax - 3, ay, az - 3, ax + 3, ay, az + 3, pathId)
	fillBox(w, ax - 12, ay, az - 1, ax + 11, ay, az + 1, pathId)
	fillBox(w, ax - 1, ay, az - 8, ax + 1, ay, az + 10, pathId)
	-- Clear space above square
	fillBox(w, ax - 3, ay + 1, az - 3, ax + 3, ay + 6, az + 3, ID.AIR)

	-- Central Cobblestone Well + Meeting Bell
	hollowRoom(w, ax - 1, ay - 2, az - 1, ax + 1, ay + 1, az + 1, ID.COBBLESTONE, ID.COBBLESTONE, ID.AIR, ID.WATER)
	setBlock(w, ax, ay, az, ID.WATER)
	setBlock(w, ax, ay + 1, az, ID.WATER)
	setBlock(w, ax - 1, ay + 2, az - 1, ID.OAK_FENCE)
	setBlock(w, ax + 1, ay + 2, az - 1, ID.OAK_FENCE)
	setBlock(w, ax - 1, ay + 2, az + 1, ID.OAK_FENCE)
	setBlock(w, ax + 1, ay + 2, az + 1, ID.OAK_FENCE)
	fillBox(w, ax - 1, ay + 3, az - 1, ax + 1, ay + 3, az + 1, wallId)
	setBlock(w, ax + 3, ay + 1, az, ID.COBBLESTONE)
	setBlock(w, ax + 3, ay + 2, az, ID.BELL)
	setBlock(w, ax + 3, ay + 3, az, ID.TORCH)

	-- Blacksmith Building (West)
	buildVillageHouse(w, ax - 13, ay, az - 8, ax - 6, 4, az - 2, ID.COBBLESTONE, logId, ID.STONE_BRICKS, doorId)
	setBlock(w, ax - 12, ay + 1, az - 7, ID.FURNACE)
	setBlock(w, ax - 11, ay + 1, az - 7, ID.FURNACE)
	setBlock(w, ax - 12, ay + 1, az - 5, ID.ANVIL)
	setBlock(w, ax - 12, ay + 1, az - 3, ID.LAVA)
	setBlock(w, ax - 11, ay + 1, az - 3, ID.IRON_BARS)
	addChest(w, ax - 7, ay + 1, az - 7, "village_weaponsmith")

	-- Library / Scholar House (East)
	buildVillageHouse(w, ax + 5, ay, az - 7, ax + 11, 4, az - 2, wallId, logId, roofId, doorId)
	setBlock(w, ax + 6, ay + 1, az - 6, ID.BOOKSHELF)
	setBlock(w, ax + 7, ay + 1, az - 6, ID.BOOKSHELF)
	setBlock(w, ax + 10, ay + 1, az - 6, ID.LECTERN)
	setBlock(w, ax + 6, ay + 1, az - 3, ID.CRAFTING_TABLE)
	addChest(w, ax + 10, ay + 1, az - 3, "village_house")

	-- Cottage & Hay Bales (North-East)
	buildVillageHouse(w, ax + 4, ay, az + 4, ax + 10, 4, az + 9, wallId, logId, roofId, doorId)
	setBlock(w, ax + 5, ay + 1, az + 5, ID.BARREL)
	setBlock(w, ax + 9, ay + 1, az + 5, ID.GRINDSTONE)
	addChest(w, ax + 5, ay + 1, az + 8, "village_house")
	setBlock(w, ax + 11, ay + 1, az + 6, ID.HAY_BLOCK)
	setBlock(w, ax + 11, ay + 1, az + 7, ID.HAY_BLOCK)
	setBlock(w, ax + 11, ay + 2, az + 6, ID.HAY_BLOCK)

	-- Wheat Farm (South-West)
	fillFoundation(w, ax - 10, ay + 1, az + 4, ax - 4, az + 10, ID.DIRT, 4)
	fillBox(w, ax - 10, ay + 1, az + 4, ax - 4, ay + 4, az + 10, ID.AIR)
	for x = ax - 10, ax - 4 do
		setBlock(w, x, ay, az + 4, logId)
		setBlock(w, x, ay, az + 10, logId)
	end
	for z = az + 4, az + 10 do
		setBlock(w, ax - 10, ay, z, logId)
		setBlock(w, ax - 4, ay, z, logId)
	end
	for x = ax - 9, ax - 5 do
		for z = az + 5, az + 9 do
			if x == ax - 7 then
				setBlock(w, x, ay, z, ID.WATER)
			else
				setBlock(w, x, ay, z, ID.FARMLAND)
				setBlock(w, x, ay + 1, z, ID.WHEAT)
			end
		end
	end
	setBlock(w, ax - 3, ay + 1, az + 5, ID.COMPOSTER)
end

local function buildMineshaft(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	local s = p.subSeed

	-- Main East-West tunnel
	fillBox(w, ax - 12, ay, az - 1, ax + 12, ay + 2, az + 1, ID.AIR)
	fillBox(w, ax - 12, ay - 1, az - 1, ax + 12, ay - 1, az + 1, ID.OAK_PLANKS)
	for x = ax - 12, ax + 12 do
		setBlock(w, x, ay, az, ID.RAIL)
		if (x - ax) % 4 == 0 then
			setBlock(w, x, ay, az - 1, ID.OAK_FENCE)
			setBlock(w, x, ay + 1, az - 1, ID.OAK_FENCE)
			setBlock(w, x, ay, az + 1, ID.OAK_FENCE)
			setBlock(w, x, ay + 1, az + 1, ID.OAK_FENCE)
			fillBox(w, x, ay + 2, az - 1, x, ay + 2, az + 1, ID.OAK_PLANKS)
			setBlock(w, x, ay + 1, az, ID.TORCH)
		elseif hashInt(x, ay, az, s) % 5 == 0 then
			setBlock(w, x, ay + 2, az - 1, ID.COBWEB)
		end
	end

	-- Two perpendicular North-South corridors
	for _, bxOff in { -5, 5 } do
		local tx = ax + bxOff
		fillBox(w, tx - 1, ay, az - 10, tx + 1, ay + 2, az + 10, ID.AIR)
		fillBox(w, tx - 1, ay - 1, az - 10, tx + 1, ay - 1, az + 10, ID.OAK_PLANKS)
		for z = az - 10, az + 10 do
			setBlock(w, tx, ay, z, ID.RAIL)
			if (z - az) % 4 == 0 then
				setBlock(w, tx - 1, ay, z, ID.OAK_FENCE)
				setBlock(w, tx - 1, ay + 1, z, ID.OAK_FENCE)
				setBlock(w, tx + 1, ay, z, ID.OAK_FENCE)
				setBlock(w, tx + 1, ay + 1, z, ID.OAK_FENCE)
				fillBox(w, tx - 1, ay + 2, z, tx + 1, ay + 2, z, ID.OAK_PLANKS)
			end
		end
	end

	-- Cave Spider Spawner Nest & Treasure Chests
	hollowRoom(w, ax - 1, ay - 1, az + 4, ax + 3, ay + 3, az + 8, ID.COBBLESTONE, ID.OAK_PLANKS, ID.STONE, ID.COBWEB)
	setBlock(w, ax + 1, ay, az + 6, ID.AIR)
	addSpawner(w, ax + 1, ay, az + 6, "cave_spider")
	addChest(w, ax - 10, ay, az + 1, "abandoned_mineshaft")
	addChest(w, ax + 6, ay, az - 8, "abandoned_mineshaft")
end

local function buildDesertPyramid(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	fillFoundation(w, ax - 8, ay, az - 8, ax + 8, az + 8, ID.SANDSTONE, 6)

	-- Stepped pyramid exterior (y = ay .. ay+8)
	for step = 0, 7 do
		local r = 8 - step
		hollowRoom(w, ax - r, ay + step, az - r, ax + r, ay + step, az + r, ID.SANDSTONE, ID.SANDSTONE, ID.SANDSTONE, ID.AIR)
	end
	setBlock(w, ax, ay + 8, az, ID.CUT_SANDSTONE)
	-- Interior floor
	fillBox(w, ax - 7, ay, az - 7, ax + 7, ay, az + 7, ID.SANDSTONE)
	-- Entrance arch on South face
	fillBox(w, ax - 1, ay + 1, az + 5, ax + 1, ay + 3, az + 8, ID.AIR)

	-- Twin front corner towers
	for _, sx in { -7, 7 } do
		hollowRoom(w, ax + sx - 1, ay, az + 5, ax + sx + 1, ay + 9, az + 8, ID.SANDSTONE, ID.SANDSTONE, ID.CUT_SANDSTONE)
		setBlock(w, ax + sx, ay + 5, az + 8, ID.ORANGE_TERRACOTTA)
		setBlock(w, ax + sx, ay + 6, az + 8, ID.CHISELED_SANDSTONE)
		setBlock(w, ax + sx, ay + 7, az + 8, ID.ORANGE_TERRACOTTA)
	end

	-- Central terracotta emblem on floor over hidden shaft
	setBlock(w, ax - 1, ay, az - 1, ID.ORANGE_TERRACOTTA)
	setBlock(w, ax + 1, ay, az - 1, ID.ORANGE_TERRACOTTA)
	setBlock(w, ax - 1, ay, az + 1, ID.ORANGE_TERRACOTTA)
	setBlock(w, ax + 1, ay, az + 1, ID.ORANGE_TERRACOTTA)
	setBlock(w, ax, ay, az, ID.BLUE_TERRACOTTA)

	-- Underground TNT Treasure Vault
	local vaultFloorY = math.max(3, ay - 7)
	hollowRoom(w, ax - 2, vaultFloorY - 2, az - 2, ax + 2, ay - 1, az + 2, ID.SANDSTONE, ID.SANDSTONE, ID.SANDSTONE, ID.AIR)
	setBlock(w, ax, ay - 1, az, ID.AIR)
	-- 3x3 TNT trap underneath floor
	fillBox(w, ax - 1, vaultFloorY - 1, az - 1, ax + 1, vaultFloorY - 1, az + 1, ID.TNT)
	fillBox(w, ax - 1, vaultFloorY, az - 1, ax + 1, vaultFloorY, az + 1, ID.CUT_SANDSTONE)
	addChest(w, ax - 1, vaultFloorY + 1, az, "desert_pyramid")
	addChest(w, ax + 1, vaultFloorY + 1, az, "desert_pyramid")
	addChest(w, ax, vaultFloorY + 1, az - 1, "desert_pyramid")
	addChest(w, ax, vaultFloorY + 1, az + 1, "desert_pyramid")
end

local function buildJungleTemple(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	local s = p.subSeed
	fillFoundation(w, ax - 6, ay, az - 7, ax + 6, az + 7, ID.MOSSY_COBBLESTONE, 6)
	hollowRoom(w, ax - 6, ay, az - 7, ax + 6, ay + 5, az + 7, ID.MOSSY_COBBLESTONE, ID.COBBLESTONE, ID.MOSSY_COBBLESTONE)
	hollowRoom(w, ax - 4, ay + 5, az - 5, ax + 4, ay + 8, az + 5, ID.MOSSY_COBBLESTONE, ID.MOSSY_COBBLESTONE, ID.CHISELED_STONE_BRICKS)
	fillBox(w, ax - 1, ay + 1, az + 7, ax + 1, ay + 3, az + 7, ID.AIR)
	-- Basement trap room
	local baseY = math.max(3, ay - 4)
	hollowRoom(w, ax - 4, baseY, az - 5, ax + 4, ay, az + 5, ID.MOSSY_COBBLESTONE, ID.COBBLESTONE, ID.MOSSY_COBBLESTONE)
	fillBox(w, ax - 1, ay, az + 2, ax + 1, ay, az + 3, ID.AIR)
	setBlock(w, ax, baseY + 1, az, ID.CHISELED_STONE_BRICKS)
	addSpawner(w, ax, baseY + 2, az, "skeleton")
	addChest(w, ax - 3, baseY + 1, az - 4, "jungle_temple")
	addChest(w, ax + 3, ay + 6, az - 4, "jungle_temple")
	-- Vine overgrowth
	for y = ay + 1, ay + 7 do
		for x = ax - 6, ax + 6 do
			if hashInt(x, y, az - 8, s) % 3 == 0 then
				setBlock(w, x, y, az - 8, ID.VINE)
			end
		end
	end
end

local function buildRuinedPortal(w: Writer, p: StructurePlacement, isNether: boolean)
	local ax, ay, az = p.ax, p.ay, p.az
	local s = p.subSeed
	local padBlock = if isNether then ID.POLISHED_BLACKSTONE_BRICKS else ID.NETHERRACK
	local trimBlock = if isNether then ID.BLACKSTONE else ID.MOSSY_STONE_BRICKS

	if not isNether then
		fillFoundation(w, ax - 4, ay, az - 4, ax + 4, az + 4, ID.STONE_BRICKS, 4)
	end
	for dx = -4, 4 do
		for dz = -4, 4 do
			if dx * dx + dz * dz <= 18 then
				local r = hashInt(ax + dx, ay, az + dz, s) % 5
				local bid = if r == 0 then ID.MAGMA_BLOCK elseif r == 1 then trimBlock else padBlock
				setBlock(w, ax + dx, ay, az + dz, bid)
				setBlock(w, ax + dx, ay + 1, az + dz, ID.AIR)
			end
		end
	end
	setBlock(w, ax - 2, ay, az + 2, ID.LAVA)
	setBlock(w, ax - 1, ay, az + 2, ID.LAVA)

	-- Broken Obsidian / Crying Obsidian Frame
	for dy = 1, 5 do
		local leftId = if hashInt(ax - 2, ay + dy, az, s) % 4 == 0 then ID.CRYING_OBSIDIAN else ID.OBSIDIAN
		setBlock(w, ax - 2, ay + dy, az, leftId)
		if dy <= 4 then
			local rightId = if hashInt(ax + 2, ay + dy, az, s) % 3 == 0 then ID.CRYING_OBSIDIAN else ID.OBSIDIAN
			setBlock(w, ax + 2, ay + dy, az, rightId)
		end
	end
	for dx = -2, 1 do
		setBlock(w, ax + dx, ay + 1, az, ID.OBSIDIAN)
		if dx <= 0 then
			setBlock(w, ax + dx, ay + 5, az, if dx == 0 then ID.GOLD_BLOCK else ID.OBSIDIAN)
		end
	end
	addChest(w, ax + 3, ay + 1, az + 2, "ruined_portal")
end

local function buildIgloo(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	fillFoundation(w, ax - 3, ay, az - 3, ax + 3, az + 3, ID.SNOW_BLOCK, 4)
	-- Dome shell
	for dy = 0, 4 do
		local r = if dy <= 2 then 3 else (if dy == 3 then 2 else 1)
		for dx = -r, r do
			for dz = -r, r do
				local distSq = dx * dx + dz * dz
				if dy == 0 then
					setBlock(w, ax + dx, ay, az + dz, if math.abs(dx) <= 1 and math.abs(dz) <= 1 then ID.RED_WOOL else ID.WHITE_WOOL)
				elseif dy == 4 then
					if distSq <= 1 then setBlock(w, ax + dx, ay + dy, az + dz, ID.SNOW_BLOCK) end
				elseif math.abs(dx) == r or math.abs(dz) == r then
					if not (math.abs(dx) == r and math.abs(dz) == r and r >= 3) then
						setBlock(w, ax + dx, ay + dy, az + dz, ID.SNOW_BLOCK)
					end
				else
					setBlock(w, ax + dx, ay + dy, az + dz, ID.AIR)
				end
			end
		end
	end
	-- Entry & Ice window
	fillBox(w, ax, ay + 1, az + 3, ax, ay + 2, az + 4, ID.AIR)
	setBlock(w, ax - 3, ay + 2, az, ID.ICE)
	setBlock(w, ax + 3, ay + 2, az, ID.ICE)
	setBlock(w, ax - 1, ay + 1, az - 2, ID.FURNACE)
	setBlock(w, ax + 1, ay + 1, az - 2, ID.CRAFTING_TABLE)
	setBlock(w, ax, ay + 2, az - 2, ID.TORCH)

	-- 50% Basement Laboratory
	if p.subSeed % 2 == 0 and ay >= 10 then
		local baseY = math.max(3, ay - 6)
		for ly = baseY + 1, ay do
			setBlock(w, ax, ly, az, ID.AIR)
			setBlock(w, ax, ly, az - 1, ID.LADDER)
		end
		hollowRoom(w, ax - 3, baseY, az - 3, ax + 3, baseY + 4, az + 3, ID.STONE_BRICKS, ID.MOSSY_STONE_BRICKS, ID.STONE_BRICKS)
		fillBox(w, ax + 1, baseY + 1, az - 2, ax + 1, baseY + 3, az + 2, ID.IRON_BARS)
		setBlock(w, ax - 2, baseY + 1, az - 2, ID.BREWING_STAND)
		setBlock(w, ax - 2, baseY + 1, az + 2, ID.CAULDRON)
		addChest(w, ax + 2, baseY + 1, az + 2, "igloo_chest")
	end
end

local function buildPillagerOutpost(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	fillFoundation(w, ax - 5, ay, az - 5, ax + 5, az + 5, ID.COBBLESTONE, 6)
	-- Ground stone base + 2 timber upper levels
	hollowRoom(w, ax - 4, ay, az - 4, ax + 4, ay + 4, az + 4, ID.COBBLESTONE, ID.COBBLESTONE, ID.DARK_OAK_PLANKS)
	hollowRoom(w, ax - 4, ay + 4, az - 4, ax + 4, ay + 9, az + 4, ID.BIRCH_PLANKS, ID.DARK_OAK_PLANKS, ID.DARK_OAK_PLANKS)
	hollowRoom(w, ax - 5, ay + 9, az - 5, ax + 5, ay + 13, az + 5, ID.DARK_OAK_FENCE, ID.DARK_OAK_PLANKS, ID.DARK_OAK_PLANKS)
	fillBox(w, ax - 4, ay + 14, az - 4, ax + 4, ay + 14, az + 4, ID.DARK_OAK_PLANKS)
	for dy = 0, 14 do
		setBlock(w, ax - 4, ay + dy, az - 4, ID.DARK_OAK_LOG)
		setBlock(w, ax + 4, ay + dy, az - 4, ID.DARK_OAK_LOG)
		setBlock(w, ax - 4, ay + dy, az + 4, ID.DARK_OAK_LOG)
		setBlock(w, ax + 4, ay + dy, az + 4, ID.DARK_OAK_LOG)
	end
	fillBox(w, ax - 1, ay + 1, az + 4, ax + 1, ay + 3, az + 4, ID.AIR)
	for ly = ay + 1, ay + 9 do
		setBlock(w, ax - 3, ly, az - 3, ID.LADDER)
	end
	setBlock(w, ax, ay + 12, az, ID.LANTERN)
	addSpawner(w, ax, ay + 5, az, "pillager")
	addChest(w, ax + 3, ay + 10, az - 3, "pillager_outpost")
	-- Target post & Cage outside
	setBlock(w, ax + 6, ay + 1, az, ID.OAK_FENCE)
	setBlock(w, ax + 6, ay + 2, az, ID.HAY_BLOCK)
	hollowRoom(w, ax - 7, ay, az - 2, ax - 5, ay + 3, az + 1, ID.DARK_OAK_FENCE, ID.DARK_OAK_PLANKS, ID.DARK_OAK_PLANKS)
end

local function buildOceanMonument(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	-- Monument sits on seafloor (ay ~ 7..18)
	fillFoundation(w, ax - 11, ay, az - 11, ax + 11, az + 11, ID.PRISMARINE, 4)
	hollowRoom(w, ax - 11, ay, az - 11, ax + 11, ay + 6, az + 11, ID.PRISMARINE, ID.PRISMARINE_BRICKS, ID.PRISMARINE_BRICKS, ID.WATER)
	hollowRoom(w, ax - 7, ay + 6, az - 7, ax + 7, ay + 10, az + 7, ID.PRISMARINE_BRICKS, ID.PRISMARINE_BRICKS, ID.DARK_PRISMARINE, ID.WATER)
	hollowRoom(w, ax - 3, ay + 10, az - 3, ax + 3, ay + 12, az + 3, ID.DARK_PRISMARINE, ID.PRISMARINE_BRICKS, ID.SEA_LANTERN, ID.WATER)

	-- Entrance doorway & Sea Lantern pillars
	fillBox(w, ax - 1, ay + 1, az + 11, ax + 1, ay + 4, az + 11, ID.WATER)
	for _, cx in { -11, 11 } do
		for _, cz in { -11, 11 } do
			for dy = 0, 6 do
				setBlock(w, ax + cx, ay + dy, az + cz, if dy % 2 == 0 then ID.DARK_PRISMARINE else ID.SEA_LANTERN)
			end
		end
	end

	-- Central Gold Core Vault (2x2x2 gold_block encased in dark_prismarine)
	hollowRoom(w, ax - 2, ay + 1, az - 2, ax + 2, ay + 5, az + 2, ID.DARK_PRISMARINE, ID.DARK_PRISMARINE, ID.DARK_PRISMARINE, ID.WATER)
	fillBox(w, ax - 1, ay + 2, az - 1, ax, ay + 3, az, ID.GOLD_BLOCK)
	setBlock(w, ax + 1, ay + 4, az + 1, ID.SEA_LANTERN)

	-- Sponge Chamber + Guardian Spawner + Reward Chest
	fillBox(w, ax - 8, ay + 1, az - 8, ax - 6, ay + 2, az - 6, ID.WET_SPONGE)
	addSpawner(w, ax + 6, ay + 2, az + 6, "guardian")
	addChest(w, ax - 5, ay + 1, az + 5, "ocean_monument")
end

local function buildAncientCity(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	local s = p.subSeed
	-- Deep cavern with deepslate bricks, sculk, and central Warden Portal frame
	hollowRoom(w, ax - 12, ay, az - 12, ax + 12, ay + 10, az + 12, ID.DEEPSLATE, ID.DEEPSLATE_BRICKS, ID.DEEPSLATE)

	-- Walkway cross with wool & sculk spread
	fillBox(w, ax - 10, ay, az - 1, ax + 10, ay, az + 1, ID.BLUE_WOOL)
	fillBox(w, ax - 1, ay, az - 10, ax + 1, ay, az + 10, ID.BLACK_WOOL)
	for dx = -11, 11 do
		for dz = -11, 11 do
			local r = hashInt(ax + dx, ay, az + dz, s) % 12
			if r < 4 and math.abs(dx) > 2 and math.abs(dz) > 2 then
				setBlock(w, ax + dx, ay, az + dz, ID.SCULK)
				if r == 0 and (dx + dz) % 3 == 0 then
					setBlock(w, ax + dx, ay + 1, az + dz, ID.SCULK_SENSOR)
				end
			end
		end
	end

	-- Iconic Reinforced Deepslate Portal Statue Frame
	for x = ax - 4, ax + 4 do
		setBlock(w, x, ay + 1, az - 4, ID.REINFORCED_DEEPSLATE)
		setBlock(w, x, ay + 7, az - 4, ID.REINFORCED_DEEPSLATE)
	end
	for y = ay + 1, ay + 7 do
		setBlock(w, ax - 4, y, az - 4, ID.REINFORCED_DEEPSLATE)
		setBlock(w, ax + 4, y, az - 4, ID.REINFORCED_DEEPSLATE)
	end
	setBlock(w, ax, ay + 1, az - 2, ID.SCULK_CATALYST)
	setBlock(w, ax - 2, ay + 1, az - 2, ID.SCULK_SHRIEKER)
	setBlock(w, ax + 2, ay + 1, az - 2, ID.SCULK_SHRIEKER)

	-- Side deepslate brick pillars & Soul Lanterns
	for _, pxOff in { -8, 8 } do
		for _, pzOff in { -8, 8 } do
			for dy = 1, 8 do
				setBlock(w, ax + pxOff, ay + dy, az + pzOff, if dy % 2 == 0 then ID.DEEPSLATE_BRICKS else ID.CRACKED_DEEPSLATE_BRICKS)
			end
			setBlock(w, ax + pxOff, ay + 3, az + pzOff + (if pzOff > 0 then -1 else 1), ID.SOUL_LANTERN)
		end
	end
	setBlock(w, ax - 3, ay + 1, az + 5, ID.SOUL_FIRE)
	setBlock(w, ax + 3, ay + 1, az + 5, ID.SOUL_FIRE)

	addChest(w, ax - 7, ay + 1, az - 7, "ancient_city")
	addChest(w, ax + 7, ay + 1, az - 7, "ancient_city")
	addChest(w, ax, ay + 1, az + 9, "ancient_city")
end

local function buildTrialChambers(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	-- Multi-room tuff & oxidized copper combat chambers
	hollowRoom(w, ax - 10, ay, az - 10, ax + 10, ay + 8, az + 10, ID.TUFF_BRICKS, ID.POLISHED_TUFF, ID.TUFF_BRICKS)

	-- Copper & oxidized copper trim rings + Copper Bulb ceiling lighting
	for x = ax - 9, ax + 9 do
		setBlock(w, x, ay + 4, az - 10, ID.OXIDIZED_COPPER)
		setBlock(w, x, ay + 4, az + 10, ID.OXIDIZED_COPPER)
		if x % 4 == 0 then
			setBlock(w, x, ay + 7, az, ID.COPPER_BULB)
		end
	end
	for dz = -9, 9 do
		local wz = az + dz
		setBlock(w, ax - 10, ay + 4, wz, ID.OXIDIZED_COPPER)
		setBlock(w, ax + 10, ay + 4, wz, ID.OXIDIZED_COPPER)
	end

	-- Interior copper/tuff combat pillars
	for _, ox in { -5, 5 } do
		for _, oz in { -5, 5 } do
			for dy = 1, 7 do
				setBlock(w, ax + ox, ay + dy, az + oz, if dy % 2 == 0 then ID.OXIDIZED_CUT_COPPER else ID.CHISELED_TUFF)
			end
		end
	end

	-- Central Trial Spawner Arena + Vaults + Reward Chests
	fillBox(w, ax - 2, ay, az - 2, ax + 2, ay, az + 2, ID.CUT_COPPER)
	addSpawner(w, ax, ay + 1, az, "breeze", ID.TRIAL_SPAWNER)
	addSpawner(w, ax - 7, ay + 1, az, "bogged", ID.TRIAL_SPAWNER)
	addSpawner(w, ax + 7, ay + 1, az, "skeleton", ID.TRIAL_SPAWNER)

	setBlock(w, ax - 2, ay + 1, az - 8, ID.VAULT)
	setBlock(w, ax + 2, ay + 1, az - 8, ID.VAULT)
	setBlock(w, ax, ay + 1, az - 8, ID.COPPER_BULB)

	addChest(w, ax - 8, ay + 1, az + 8, "trial_chambers_supply")
	addChest(w, ax + 8, ay + 1, az + 8, "trial_chambers_reward")
end

local function buildAmethystGeode(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	local s = p.subSeed
	local minX = math.max(ax - 6, w.baseX)
	local maxX = math.min(ax + 6, w.baseX + CHUNK_SIZE - 1)
	local minZ = math.max(az - 6, w.baseZ)
	local maxZ = math.min(az + 6, w.baseZ + CHUNK_SIZE - 1)
	if minX > maxX or minZ > maxZ then return end

	for y = math.max(w.minY, ay - 6), math.min(w.maxY, ay + 6) do
		local dy = y - ay
		for z = minZ, maxZ do
			local dz = z - az
			for x = minX, maxX do
				local dx = x - ax
				local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
				-- Natural fissure opening on one side
				local cracked = dx > 2 and math.abs(dy) <= 1 and math.abs(dz) <= 1
				if not cracked then
					if dist <= 2.3 then
						if dist >= 1.4 and hashInt(x, y, z, s) % 5 == 0 then
							setBlock(w, x, y, z, ID.AMETHYST_CLUSTER)
						else
							setBlock(w, x, y, z, ID.AIR)
						end
					elseif dist <= 3.3 then
						local isBudding = hashInt(x, y, z, s + 7) % 6 == 0
						setBlock(w, x, y, z, if isBudding then ID.BUDDING_AMETHYST else ID.AMETHYST_BLOCK)
					elseif dist <= 4.3 then
						setBlock(w, x, y, z, ID.CALCITE)
					elseif dist <= 5.4 then
						setBlock(w, x, y, z, ID.SMOOTH_BASALT)
					end
				elseif dist <= 4.5 then
					setBlock(w, x, y, z, ID.AIR)
				end
			end
		end
	end
end

local function buildWoodlandMansion(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	fillFoundation(w, ax - 10, ay, az - 9, ax + 10, az + 9, ID.COBBLESTONE, 6)
	-- Ground floor + Second floor + Roof
	hollowRoom(w, ax - 10, ay, az - 9, ax + 10, ay + 5, az + 9, ID.DARK_OAK_PLANKS, ID.COBBLESTONE, ID.BIRCH_PLANKS)
	hollowRoom(w, ax - 10, ay + 5, az - 9, ax + 10, ay + 10, az + 9, ID.DARK_OAK_PLANKS, ID.BIRCH_PLANKS, ID.DARK_OAK_PLANKS)
	fillBox(w, ax - 9, ay + 11, az - 8, ax + 9, ay + 11, az + 8, ID.DARK_OAK_PLANKS)
	fillBox(w, ax - 7, ay + 12, az - 6, ax + 7, ay + 12, az + 6, ID.DARK_OAK_PLANKS)

	-- Dark oak timber beams & glass pane windows
	for dy = 0, 10 do
		for _, cx in { -10, 0, 10 } do
			setBlock(w, ax + cx, ay + dy, az - 9, ID.DARK_OAK_LOG)
			setBlock(w, ax + cx, ay + dy, az + 9, ID.DARK_OAK_LOG)
		end
		setBlock(w, ax - 10, ay + dy, az, ID.DARK_OAK_LOG)
		setBlock(w, ax + 10, ay + dy, az, ID.DARK_OAK_LOG)
	end
	for _, wy in { ay + 2, ay + 7 } do
		for _, wxOff in { -6, -4, 4, 6 } do
			setBlock(w, ax + wxOff, wy, az + 9, ID.GLASS_PANE)
			setBlock(w, ax + wxOff, wy + 1, az + 9, ID.GLASS_PANE)
		end
	end

	-- Entrance & Grand Hall Red Carpet + Staircase
	fillBox(w, ax - 1, ay + 1, az + 9, ax + 1, ay + 3, az + 9, ID.AIR)
	setBlock(w, ax - 1, ay + 1, az + 9, ID.DARK_OAK_DOOR)
	setBlock(w, ax + 1, ay + 1, az + 9, ID.DARK_OAK_DOOR)
	fillBox(w, ax - 1, ay + 1, az - 6, ax + 1, ay + 1, az + 7, ID.RED_WOOL)
	for step = 0, 4 do
		fillBox(w, ax + 6, ay + step + 1, az + 2 - step, ax + 7, ay + step + 1, az + 2 - step, ID.OAK_STAIRS)
		setBlock(w, ax + 6, ay + 5, az + 2 - step, ID.AIR)
		setBlock(w, ax + 7, ay + 5, az + 2 - step, ID.AIR)
	end
	-- Library & Lighting
	fillBox(w, ax - 9, ay + 1, az - 8, ax - 5, ay + 3, az - 8, ID.BOOKSHELF)
	setBlock(w, ax, ay + 4, az, ID.LANTERN)
	setBlock(w, ax, ay + 9, az, ID.LANTERN)

	addSpawner(w, ax - 6, ay + 1, az, "vindicator")
	addSpawner(w, ax + 6, ay + 6, az - 4, "evoker")
	addChest(w, ax - 8, ay + 1, az - 7, "woodland_mansion")
	addChest(w, ax + 8, ay + 6, az + 7, "woodland_mansion")
end

local function buildSwampHut(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	local floorY = math.max(SEA + 2, ay + 2)
	-- Four stilts into water/mud
	for _, cx in { -3, 3 } do
		for _, cz in { -3, 3 } do
			for py = math.max(w.minY, SEA - 4), floorY - 1 do
				setBlock(w, ax + cx, py, az + cz, ID.OAK_LOG)
			end
		end
	end
	hollowRoom(w, ax - 3, floorY, az - 3, ax + 3, floorY + 4, az + 3, ID.SPRUCE_PLANKS, ID.SPRUCE_PLANKS, ID.SPRUCE_PLANKS)
	fillBox(w, ax - 2, floorY + 5, az - 2, ax + 2, floorY + 5, az + 2, ID.SPRUCE_PLANKS)
	setBlock(w, ax, floorY + 1, az + 3, ID.AIR)
	setBlock(w, ax, floorY + 2, az + 3, ID.AIR)
	setBlock(w, ax - 3, floorY + 2, az, ID.OAK_FENCE)
	setBlock(w, ax + 3, floorY + 2, az, ID.OAK_FENCE)
	setBlock(w, ax - 2, floorY + 1, az - 2, ID.CAULDRON)
	setBlock(w, ax + 2, floorY + 1, az - 2, ID.CRAFTING_TABLE)
	addSpawner(w, ax, floorY + 1, az, "witch")
	addChest(w, ax + 2, floorY + 1, az + 1, "swamp_hut")
end

local function buildFortress(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	-- Massive Nether Brick Bridge Cross + Pillars extending down into lava ocean
	for _, cx in { -12, -4, 4, 12 } do
		for _, cz in { -2, 2 } do
			for py = 2, ay - 1 do
				setBlock(w, ax + cx, py, az + cz, ID.NETHER_BRICKS)
			end
		end
	end
	for _, cz in { -12, -4, 4, 12 } do
		for _, cx in { -2, 2 } do
			for py = 2, ay - 1 do
				setBlock(w, ax + cx, py, az + cz, ID.NETHER_BRICKS)
			end
		end
	end

	-- Bridges
	fillBox(w, ax - 13, ay, az - 2, ax + 13, ay, az + 2, ID.NETHER_BRICKS)
	fillBox(w, ax - 2, ay, az - 13, ax + 2, ay, az + 13, ID.NETHER_BRICKS)
	fillBox(w, ax - 13, ay + 1, az - 2, ax + 13, ay + 4, az + 2, ID.AIR)
	fillBox(w, ax - 2, ay + 1, az - 13, ax + 2, ay + 4, az + 13, ID.AIR)
	for x = ax - 13, ax + 13 do
		if math.abs(x - ax) > 2 then
			setBlock(w, x, ay + 1, az - 2, if x % 2 == 0 then ID.NETHER_BRICK_FENCE else ID.NETHER_BRICKS)
			setBlock(w, x, ay + 1, az + 2, if x % 2 == 0 then ID.NETHER_BRICK_FENCE else ID.NETHER_BRICKS)
		end
	end
	for z = az - 13, az + 13 do
		if math.abs(z - az) > 2 then
			setBlock(w, ax - 2, ay + 1, z, if z % 2 == 0 then ID.NETHER_BRICK_FENCE else ID.NETHER_BRICKS)
			setBlock(w, ax + 2, ay + 1, z, if z % 2 == 0 then ID.NETHER_BRICK_FENCE else ID.NETHER_BRICKS)
		end
	end

	-- Central Lava Courtyard + Nether Wart Garden
	hollowRoom(w, ax - 5, ay, az - 5, ax + 5, ay + 6, az + 5, ID.NETHER_BRICKS, ID.NETHER_BRICKS, ID.AIR)
	fillBox(w, ax - 1, ay + 1, az - 5, ax + 1, ay + 3, az - 5, ID.AIR)
	fillBox(w, ax - 1, ay + 1, az + 5, ax + 1, ay + 3, az + 5, ID.AIR)
	fillBox(w, ax - 5, ay + 1, az - 1, ax - 5, ay + 3, az + 1, ID.AIR)
	fillBox(w, ax + 5, ay + 1, az - 1, ax + 5, ay + 3, az + 1, ID.AIR)
	setBlock(w, ax, ay, az, ID.LAVA)
	for z = az - 4, az - 2 do
		setBlock(w, ax - 4, ay, z, ID.SOUL_SAND)
		setBlock(w, ax - 4, ay + 1, z, ID.NETHER_WART)
	end

	-- Blaze Spawner Platform (North wing)
	hollowRoom(w, ax - 3, ay + 1, az - 13, ax + 3, ay + 4, az - 8, ID.RED_NETHER_BRICKS, ID.NETHER_BRICKS, ID.AIR)
	fillBox(w, ax - 1, ay + 2, az - 8, ax + 1, ay + 4, az - 8, ID.AIR)
	addSpawner(w, ax, ay + 2, az - 11, "blaze")
	addSpawner(w, ax + 10, ay + 1, az, "wither_skeleton")
	addChest(w, ax - 10, ay + 1, az - 1, "nether_bridge")
	addChest(w, ax + 4, ay + 1, az + 4, "nether_bridge")
end

local function buildBastionRemnant(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	local s = p.subSeed
	hollowRoom(w, ax - 10, ay, az - 10, ax + 10, ay + 12, az + 10, ID.BLACKSTONE, ID.POLISHED_BLACKSTONE_BRICKS, ID.AIR)
	-- Gilded & polished ramparts
	for y = ay + 1, ay + 11 do
		for x = ax - 10, ax + 10 do
			if hashInt(x, y, az - 10, s) % 6 == 0 then
				setBlock(w, x, y, az - 10, ID.GILDED_BLACKSTONE)
			end
			if hashInt(x, y, az + 10, s) % 6 == 0 then
				setBlock(w, x, y, az + 10, ID.GILDED_BLACKSTONE)
			end
		end
	end
	-- Interior rampart walkways + central Magma/Gold treasure vault
	fillBox(w, ax - 9, ay + 5, az - 9, ax + 9, ay + 5, az - 6, ID.POLISHED_BLACKSTONE)
	fillBox(w, ax - 9, ay + 5, az + 6, ax + 9, ay + 5, az + 9, ID.POLISHED_BLACKSTONE)
	fillBox(w, ax - 2, ay, az - 2, ax + 2, ay, az + 2, ID.LAVA)
	fillBox(w, ax - 1, ay + 1, az - 1, ax + 1, ay + 2, az + 1, ID.GOLD_BLOCK)
	setBlock(w, ax, ay + 3, az, ID.CRYING_OBSIDIAN)

	fillBox(w, ax - 1, ay + 1, az + 10, ax + 1, ay + 4, az + 10, ID.AIR)
	addSpawner(w, ax, ay + 1, az - 5, "magma_cube")
	addSpawner(w, ax - 6, ay + 6, az - 7, "piglin_brute")
	addChest(w, ax + 6, ay + 6, az - 7, "bastion_treasure")
	addChest(w, ax - 6, ay + 1, az + 6, "bastion_treasure")
end

local function buildEndCity(w: Writer, p: StructurePlacement)
	local ax, ay, az = p.ax, p.ay, p.az
	-- Solid End Stone foundation island underneath so End City never floats over void
	for dy = -5, -1 do
		local r = 9 + dy
		for dx = -r, r do
			for dz = -r, r do
				if dx * dx + dz * dz <= r * r + 2 then
					setBlock(w, ax + dx, ay + dy, az + dz, if dy == -1 then ID.END_STONE_BRICKS else ID.END_STONE)
				end
			end
		end
	end

	-- Lower Base Hall
	hollowRoom(w, ax - 5, ay, az - 5, ax + 5, ay + 6, az + 5, ID.END_STONE_BRICKS, ID.PURPUR_BLOCK, ID.PURPUR_BLOCK)
	fillBox(w, ax - 1, ay + 1, az + 5, ax + 1, ay + 3, az + 5, ID.AIR)
	-- Main Tower
	hollowRoom(w, ax - 4, ay + 6, az - 4, ax + 4, ay + 16, az + 4, ID.PURPUR_BLOCK, ID.PURPUR_BLOCK, ID.PURPUR_PILLAR)
	-- Upper Crown Sanctuary (End Ship / Elytra shrine room)
	hollowRoom(w, ax - 6, ay + 16, az - 6, ax + 6, ay + 22, az + 6, ID.PURPUR_BLOCK, ID.END_STONE_BRICKS, ID.PURPUR_PILLAR)
	for dy = 0, 22 do
		setBlock(w, ax - 4, ay + dy, az - 4, ID.PURPUR_PILLAR)
		setBlock(w, ax + 4, ay + dy, az - 4, ID.PURPUR_PILLAR)
		setBlock(w, ax - 4, ay + dy, az + 4, ID.PURPUR_PILLAR)
		setBlock(w, ax + 4, ay + dy, az + 4, ID.PURPUR_PILLAR)
	end
	-- Stained glass & End Rod beacons
	for _, yw in { ay + 3, ay + 10, ay + 19 } do
		setBlock(w, ax, yw, az + 5, ID.MAGENTA_STAINED_GLASS)
		setBlock(w, ax, yw, az - 5, ID.PURPLE_STAINED_GLASS)
	end
	setBlock(w, ax - 3, ay + 2, az - 3, ID.END_ROD)
	setBlock(w, ax + 3, ay + 2, az - 3, ID.END_ROD)
	setBlock(w, ax, ay + 15, az, ID.END_ROD)
	setBlock(w, ax, ay + 21, az, ID.END_ROD)
	setBlock(w, ax, ay + 23, az, ID.END_ROD)

	-- Stairway & Shulker/Loot Rewards
	for step = 1, 15 do
		setBlock(w, ax - 2, ay + step, az - 2 + (step % 4), ID.PURPUR_BLOCK)
	end
	setBlock(w, ax + 4, ay + 17, az - 4, ID.SHULKER_BOX)
	setBlock(w, ax - 4, ay + 17, az - 4, ID.ENDER_CHEST)
	setBlock(w, ax, ay + 17, az, ID.EMERALD_BLOCK)
	addSpawner(w, ax, ay + 7, az, "shulker")
	addChest(w, ax - 3, ay + 1, az - 3, "end_city_treasure")
	addChest(w, ax, ay + 18, az, "end_city_elytra")
end

-- ============================================================================
-- Deterministic Structure Grid & Placement Resolution
-- ============================================================================

local STRUCTURE_RADIUS: { [string]: number } = {
	stronghold = 26,
	village = 15,
	mineshaft = 14,
	desert_pyramid = 9,
	jungle_temple = 8,
	ruined_portal = 5,
	igloo = 5,
	pillager_outpost = 8,
	ocean_monument = 12,
	ancient_city = 13,
	trial_chambers = 11,
	amethyst_geode = 6,
	woodland_mansion = 11,
	swamp_hut = 4,
	fortress = 14,
	bastion_remnant = 11,
	end_city = 10,
}

local KIND_ALIASES: { [string]: string } = {
	stronghold = "stronghold",
	village = "village",
	mineshaft = "mineshaft",
	abandoned_mineshaft = "mineshaft",
	desert_pyramid = "desert_pyramid",
	pyramid = "desert_pyramid",
	jungle_temple = "jungle_temple",
	ruined_portal = "ruined_portal",
	igloo = "igloo",
	pillager_outpost = "pillager_outpost",
	outpost = "pillager_outpost",
	ocean_monument = "ocean_monument",
	monument = "ocean_monument",
	ancient_city = "ancient_city",
	trial_chambers = "trial_chambers",
	amethyst_geode = "amethyst_geode",
	geode = "amethyst_geode",
	woodland_mansion = "woodland_mansion",
	mansion = "woodland_mansion",
	swamp_hut = "swamp_hut",
	witch_hut = "swamp_hut",
	fortress = "fortress",
	nether_fortress = "fortress",
	bastion_remnant = "bastion_remnant",
	bastion = "bastion_remnant",
	end_city = "end_city",
}

local function normalizeDimension(dim: string?): string
	local d = string.lower(dim or "overworld")
	if d == "the_nether" or d == "nether" then
		return "nether"
	elseif d == "the_end" or d == "end" then
		return "end"
	end
	return "overworld"
end

local function makePlacement(kind: string, ax: number, ay: number, az: number, subSeed: number, biome: string): StructurePlacement
	local r = STRUCTURE_RADIUS[kind] or 12
	if kind == "stronghold" then
		return {
			kind = kind,
			ax = ax,
			ay = ay,
			az = az,
			minX = ax - 26,
			maxX = ax + 6,
			minZ = az - 12,
			maxZ = az + 8,
			subSeed = subSeed,
			biome = biome,
		}
	end
	return {
		kind = kind,
		ax = ax,
		ay = ay,
		az = az,
		minX = ax - r,
		maxX = ax + r,
		minZ = az - r,
		maxZ = az + r,
		subSeed = subSeed,
		biome = biome,
	}
end

function StructureGen.getEndPortalRoomPos(seed: number, originBX: number?, originBZ: number?): { x: number, y: number, z: number }
	local oX = originBX or 0
	local oZ = originBZ or 0
	local h = hashInt(17, 29, 43, seed)
	local jx = (h % 13) - 6
	local jz = (math.floor(h / 13) % 13) - 6
	return {
		x = oX + 240 + jx,
		y = 14,
		z = oZ + 48 + jz,
	}
end

local OVERWORLD_SURFACE_CELL = 112
local OVERWORLD_UNDER_CELL = 80
local STRONGHOLD_OUTER_CELL = 640
local NETHER_CELL = 96
local END_CELL = 112

local function resolveOverworldSurfaceCell(
	bundle: NoiseBundle,
	gx: number,
	gz: number,
	oX: number,
	oZ: number,
	primarySH: { x: number, y: number, z: number },
	surfaceSampler: ((number, number) -> number)?
): StructurePlacement?
	local h = hashInt(gx, gz, 101, bundle.seed)
	if h % 100 >= 78 then
		return nil
	end
	local jx = (h % 33) - 16
	local jz = (math.floor(h / 37) % 33) - 16
	local relX = gx * OVERWORLD_SURFACE_CELL + 56 + jx
	local relZ = gz * OVERWORLD_SURFACE_CELL + 56 + jz
	if relX * relX + relZ * relZ < 36 * 36 then
		return nil
	end
	local ax = oX + relX
	local az = oZ + relZ
	if math.abs(ax - primarySH.x) < 34 and math.abs(az - primarySH.z) < 30 then
		return nil
	end

	local surfY, biome = StructureGen.sampleOverworldSurfaceY(bundle, ax, az, oX, oZ)
	if surfaceSampler then
		surfY = surfaceSampler(ax, az)
	end

	local roll = math.floor(h / 100) % 100
	local kind: string? = nil
	if biome == "ocean" or biome == "deep_ocean" then
		if biome == "deep_ocean" or roll < 70 then
			kind = "ocean_monument"
			surfY = 7
		end
	elseif biome == "desert" then
		if roll < 52 then kind = "desert_pyramid"
		elseif roll < 78 then kind = "village"
		elseif roll < 90 then kind = "pillager_outpost"
		else kind = "ruined_portal" end
	elseif biome == "badlands" then
		if roll < 40 then kind = "desert_pyramid"
		elseif roll < 72 then kind = "pillager_outpost"
		else kind = "ruined_portal" end
	elseif biome == "snowy_plains" or biome == "snowy_taiga" then
		if roll < 55 then kind = "igloo"
		elseif roll < 80 then kind = "village"
		elseif roll < 92 then kind = "pillager_outpost"
		else kind = "ruined_portal" end
	elseif biome == "jungle" then
		kind = if roll < 75 then "jungle_temple" else "ruined_portal"
	elseif biome == "swamp" or biome == "mangrove_swamp" then
		kind = if roll < 75 then "swamp_hut" else "ruined_portal"
	elseif biome == "dark_forest" then
		kind = if roll < 68 then "woodland_mansion" else "ruined_portal"
	elseif biome == "forest" or biome == "birch_forest" or biome == "flower_forest" or biome == "cherry_grove" then
		if roll < 38 then kind = "village"
		elseif roll < 64 then kind = "pillager_outpost"
		elseif roll < 84 then kind = "woodland_mansion"
		else kind = "ruined_portal" end
	elseif biome == "plains" or biome == "savanna" or biome == "taiga" then
		if roll < 45 then kind = "village"
		elseif roll < 75 then kind = "pillager_outpost"
		else kind = "ruined_portal" end
	elseif biome == "mushroom_fields" then
		if roll < 50 then kind = "ruined_portal" end
	else
		if roll < 45 then kind = "ruined_portal" end
	end

	if kind == nil then
		return nil
	end
	local resolvedKind: string = kind :: string
	if resolvedKind ~= "ocean_monument" and surfY <= SEA then
		surfY = SEA + 1
	end
	return makePlacement(resolvedKind, ax, surfY, az, h, biome)
end

local function resolveOverworldUnderCell(
	bundle: NoiseBundle,
	gx: number,
	gz: number,
	oX: number,
	oZ: number,
	primarySH: { x: number, y: number, z: number }
): StructurePlacement?
	local h = hashInt(gx, gz, 202, bundle.seed)
	if h % 100 >= 72 then
		return nil
	end
	local jx = (h % 25) - 12
	local jz = (math.floor(h / 29) % 25) - 12
	local relX = gx * OVERWORLD_UNDER_CELL + 40 + jx
	local relZ = gz * OVERWORLD_UNDER_CELL + 40 + jz
	if relX * relX + relZ * relZ < 28 * 28 then
		return nil
	end
	local ax = oX + relX
	local az = oZ + relZ
	if math.abs(ax - primarySH.x) < 38 and math.abs(az - primarySH.z) < 34 then
		return nil
	end

	local biome = StructureGen.sampleOverworldBiome(bundle, ax, az, 10)
	local surfBiome = StructureGen.sampleOverworldBiome(bundle, ax, az, nil)
	if surfBiome == "ocean" or surfBiome == "deep_ocean" then
		return nil
	end

	local roll = math.floor(h / 100) % 100
	local kind: string
	local ay: number
	if biome == "deep_dark" then
		if roll < 82 then
			kind = "ancient_city"
			ay = 5
		else
			kind = "trial_chambers"
			ay = 6
		end
	elseif roll < 15 then
		kind = "ancient_city"
		ay = 5
	elseif roll < 42 then
		kind = "trial_chambers"
		ay = 6
	elseif roll < 74 then
		kind = "mineshaft"
		ay = 9 + (h % 5)
	else
		kind = "amethyst_geode"
		ay = 9 + (h % 6)
	end
	return makePlacement(kind, ax, ay, az, h, biome)
end

local function resolveNetherCell(seed: number, gx: number, gz: number, oX: number, oZ: number): StructurePlacement?
	local h = hashInt(gx, gz, 303, seed)
	if h % 100 >= 68 then
		return nil
	end
	local jx = (h % 25) - 12
	local jz = (math.floor(h / 29) % 25) - 12
	local relX = gx * NETHER_CELL + 48 + jx
	local relZ = gz * NETHER_CELL + 48 + jz
	if relX * relX + relZ * relZ < 28 * 28 then
		return nil
	end
	local ax = oX + relX
	local az = oZ + relZ
	local roll = math.floor(h / 100) % 100
	local kind: string
	local ay: number
	if roll < 42 then
		kind = "fortress"
		ay = 18 + (h % 4)
	elseif roll < 80 then
		kind = "bastion_remnant"
		ay = 15 + (h % 4)
	else
		kind = "ruined_portal"
		ay = 15 + (h % 5)
	end
	return makePlacement(kind, ax, ay, az, h, "nether")
end

local function resolveEndCell(seed: number, gx: number, gz: number, oX: number, oZ: number): StructurePlacement?
	local h = hashInt(gx, gz, 404, seed)
	if h % 100 >= 55 then
		return nil
	end
	local jx = (h % 29) - 14
	local jz = (math.floor(h / 31) % 29) - 14
	local relX = gx * END_CELL + 56 + jx
	local relZ = gz * END_CELL + 56 + jz
	-- Keep End Cities strictly outside dist >= 120 (with radius 10 margin => center dist >= 132)
	if relX * relX + relZ * relZ < 132 * 132 then
		return nil
	end
	return makePlacement("end_city", oX + relX, 28 + (h % 5), oZ + relZ, h, "end_highlands")
end

local function buildPlacement(w: Writer, p: StructurePlacement, dim: string)
	local k = p.kind
	if k == "stronghold" then
		buildStronghold(w, p)
	elseif k == "village" then
		buildVillage(w, p)
	elseif k == "mineshaft" then
		buildMineshaft(w, p)
	elseif k == "desert_pyramid" then
		buildDesertPyramid(w, p)
	elseif k == "jungle_temple" then
		buildJungleTemple(w, p)
	elseif k == "ruined_portal" then
		buildRuinedPortal(w, p, dim == "nether")
	elseif k == "igloo" then
		buildIgloo(w, p)
	elseif k == "pillager_outpost" then
		buildPillagerOutpost(w, p)
	elseif k == "ocean_monument" then
		buildOceanMonument(w, p)
	elseif k == "ancient_city" then
		buildAncientCity(w, p)
	elseif k == "trial_chambers" then
		buildTrialChambers(w, p)
	elseif k == "amethyst_geode" then
		buildAmethystGeode(w, p)
	elseif k == "woodland_mansion" then
		buildWoodlandMansion(w, p)
	elseif k == "swamp_hut" then
		buildSwampHut(w, p)
	elseif k == "fortress" then
		buildFortress(w, p)
	elseif k == "bastion_remnant" then
		buildBastionRemnant(w, p)
	elseif k == "end_city" then
		buildEndCity(w, p)
	end
end

local function intersectsChunk(p: StructurePlacement, baseX: number, baseZ: number): boolean
	return p.maxX >= baseX and p.minX <= baseX + CHUNK_SIZE - 1
		and p.maxZ >= baseZ and p.minZ <= baseZ + CHUNK_SIZE - 1
end

local function collectPlacementsForChunk(
	seed: number,
	dim: string,
	cx: number,
	cz: number,
	originCX: number?,
	originCZ: number?,
	surfaceSampler: ((number, number) -> number)?
): { StructurePlacement }
	local oX = (originCX or 0) * CHUNK_SIZE
	local oZ = (originCZ or 0) * CHUNK_SIZE
	local baseX = cx * CHUNK_SIZE
	local baseZ = cz * CHUNK_SIZE
	local relMinX = baseX - oX - 28
	local relMaxX = baseX + CHUNK_SIZE - 1 - oX + 28
	local relMinZ = baseZ - oZ - 28
	local relMaxZ = baseZ + CHUNK_SIZE - 1 - oZ + 28
	local out: { StructurePlacement } = {}

	if dim == "overworld" then
		local bundle = getNoiseBundle(seed)
		local primarySH = StructureGen.getEndPortalRoomPos(seed, oX, oZ)

		-- 1. Underground grid
		local ugx1 = math.floor(relMinX / OVERWORLD_UNDER_CELL)
		local ugx2 = math.floor(relMaxX / OVERWORLD_UNDER_CELL)
		local ugz1 = math.floor(relMinZ / OVERWORLD_UNDER_CELL)
		local ugz2 = math.floor(relMaxZ / OVERWORLD_UNDER_CELL)
		for gz = ugz1, ugz2 do
			for gx = ugx1, ugx2 do
				local pl = resolveOverworldUnderCell(bundle, gx, gz, oX, oZ, primarySH)
				if pl and intersectsChunk(pl, baseX, baseZ) then
					table.insert(out, pl)
				end
			end
		end

		-- 2. Primary Stronghold + Outer Strongholds
		local primaryPl = makePlacement("stronghold", primarySH.x, primarySH.y, primarySH.z, hashInt(1, 2, 3, seed), "stronghold")
		if intersectsChunk(primaryPl, baseX, baseZ) then
			table.insert(out, primaryPl)
		end
		local sgx1 = math.floor((relMinX - 20) / STRONGHOLD_OUTER_CELL)
		local sgx2 = math.floor((relMaxX + 20) / STRONGHOLD_OUTER_CELL)
		local sgz1 = math.floor((relMinZ - 20) / STRONGHOLD_OUTER_CELL)
		local sgz2 = math.floor((relMaxZ + 20) / STRONGHOLD_OUTER_CELL)
		for gz = sgz1, sgz2 do
			for gx = sgx1, sgx2 do
				if gx ~= 0 or gz ~= 0 then
					local sh = hashInt(gx, gz, 909, seed)
					if sh % 2 == 0 then
						local sx = oX + gx * STRONGHOLD_OUTER_CELL + ((sh % 121) - 60)
						local sz = oZ + gz * STRONGHOLD_OUTER_CELL + ((math.floor(sh / 127) % 121) - 60)
						if math.abs(sx - primarySH.x) > 300 or math.abs(sz - primarySH.z) > 300 then
							local spl = makePlacement("stronghold", sx, 14, sz, sh, "stronghold")
							if intersectsChunk(spl, baseX, baseZ) then
								table.insert(out, spl)
							end
						end
					end
				end
			end
		end

		-- 3. Surface grid
		local fx1 = math.floor(relMinX / OVERWORLD_SURFACE_CELL)
		local fx2 = math.floor(relMaxX / OVERWORLD_SURFACE_CELL)
		local fz1 = math.floor(relMinZ / OVERWORLD_SURFACE_CELL)
		local fz2 = math.floor(relMaxZ / OVERWORLD_SURFACE_CELL)
		for gz = fz1, fz2 do
			for gx = fx1, fx2 do
				local pl = resolveOverworldSurfaceCell(bundle, gx, gz, oX, oZ, primarySH, surfaceSampler)
				if pl and intersectsChunk(pl, baseX, baseZ) then
					table.insert(out, pl)
				end
			end
		end
	elseif dim == "nether" then
		local nx1 = math.floor(relMinX / NETHER_CELL)
		local nx2 = math.floor(relMaxX / NETHER_CELL)
		local nz1 = math.floor(relMinZ / NETHER_CELL)
		local nz2 = math.floor(relMaxZ / NETHER_CELL)
		for gz = nz1, nz2 do
			for gx = nx1, nx2 do
				local pl = resolveNetherCell(seed, gx, gz, oX, oZ)
				if pl and intersectsChunk(pl, baseX, baseZ) then
					table.insert(out, pl)
				end
			end
		end
	elseif dim == "end" then
		local ex1 = math.floor(relMinX / END_CELL)
		local ex2 = math.floor(relMaxX / END_CELL)
		local ez1 = math.floor(relMinZ / END_CELL)
		local ez2 = math.floor(relMaxZ / END_CELL)
		for gz = ez1, ez2 do
			for gx = ex1, ex2 do
				local pl = resolveEndCell(seed, gx, gz, oX, oZ)
				if pl and intersectsChunk(pl, baseX, baseZ) then
					table.insert(out, pl)
				end
			end
		end
	end

	return out
end

function StructureGen.applyToChunk(
	seed: number,
	dimension: string,
	buf: buffer,
	cx: number,
	cz: number,
	originCX: number?,
	originCZ: number?,
	surfaceSampler: ((number, number) -> number)?
)
	local dim = normalizeDimension(dimension)
	local placements = collectPlacementsForChunk(seed, dim, cx, cz, originCX, originCZ, surfaceSampler)
	if #placements == 0 then
		return
	end
	local writer: Writer = {
		buf = buf,
		baseX = cx * CHUNK_SIZE,
		baseZ = cz * CHUNK_SIZE,
		minY = 1,
		maxY = if dim == "nether" then HEIGHT - 2 else HEIGHT - 1,
		spawners = nil,
		chests = nil,
	}
	for _, pl in placements do
		buildPlacement(writer, pl, dim)
	end
end

function StructureGen.getChunkSpawners(
	seed: number,
	dimension: string,
	cx: number,
	cz: number,
	originCX: number?,
	originCZ: number?
): { SpawnerPlacement }
	local dim = normalizeDimension(dimension)
	local placements = collectPlacementsForChunk(seed, dim, cx, cz, originCX, originCZ, nil)
	local spawners: { SpawnerPlacement } = {}
	if #placements == 0 then
		return spawners
	end
	local writer: Writer = {
		buf = nil,
		baseX = cx * CHUNK_SIZE,
		baseZ = cz * CHUNK_SIZE,
		minY = 1,
		maxY = if dim == "nether" then HEIGHT - 2 else HEIGHT - 1,
		spawners = spawners,
		chests = nil,
	}
	for _, pl in placements do
		buildPlacement(writer, pl, dim)
	end
	return spawners
end

function StructureGen.getChunkChests(
	seed: number,
	dimension: string,
	cx: number,
	cz: number,
	originCX: number?,
	originCZ: number?
): { ChestPlacement }
	local dim = normalizeDimension(dimension)
	local placements = collectPlacementsForChunk(seed, dim, cx, cz, originCX, originCZ, nil)
	local chests: { ChestPlacement } = {}
	if #placements == 0 then
		return chests
	end
	local writer: Writer = {
		buf = nil,
		baseX = cx * CHUNK_SIZE,
		baseZ = cz * CHUNK_SIZE,
		minY = 1,
		maxY = if dim == "nether" then HEIGHT - 2 else HEIGHT - 1,
		spawners = nil,
		chests = chests,
	}
	for _, pl in placements do
		buildPlacement(writer, pl, dim)
	end
	return chests
end

local function searchCellRing(
	cellSize: number,
	maxRings: number,
	fromX: number,
	fromZ: number,
	oX: number,
	oZ: number,
	targetKind: string,
	resolver: (gx: number, gz: number) -> StructurePlacement?
): StructureLocateResult?
	local cgx = math.floor((fromX - oX) / cellSize)
	local cgz = math.floor((fromZ - oZ) / cellSize)
	local best: StructureLocateResult? = nil
	local bestD2 = math.huge
	local foundRing: number? = nil
	for ring = 0, maxRings do
		for dz = -ring, ring do
			for dx = -ring, ring do
				if math.abs(dx) == ring or math.abs(dz) == ring then
					local pl = resolver(cgx + dx, cgz + dz)
					if pl and pl.kind == targetKind then
						local d2 = (pl.ax - fromX) * (pl.ax - fromX) + (pl.az - fromZ) * (pl.az - fromZ)
						if d2 < bestD2 then
							bestD2 = d2
							best = { kind = targetKind, x = pl.ax, y = pl.ay, z = pl.az }
							if not foundRing then
								foundRing = ring
							end
						end
					end
				end
			end
		end
		if best ~= nil and foundRing ~= nil and ring >= foundRing + 1 then
			return best
		end
	end
	return best
end

function StructureGen.locateNearest(
	seed: number,
	dimension: string,
	kind: string,
	fromX: number,
	fromZ: number,
	originBX: number?,
	originBZ: number?
): StructureLocateResult?
	local dim = normalizeDimension(dimension)
	local aliased = KIND_ALIASES[string.lower(kind)]
	if not aliased then
		return nil
	end
	local canon: string = aliased
	local oX = originBX or 0
	local oZ = originBZ or 0

	if canon == "stronghold" then
		if dim ~= "overworld" then return nil end
		local primary = StructureGen.getEndPortalRoomPos(seed, oX, oZ)
		local best: StructureLocateResult = { kind = "stronghold", x = primary.x, y = primary.y, z = primary.z }
		local bestD2 = (primary.x - fromX) * (primary.x - fromX) + (primary.z - fromZ) * (primary.z - fromZ)
		local centerGX = math.floor((fromX - oX) / STRONGHOLD_OUTER_CELL)
		local centerGZ = math.floor((fromZ - oZ) / STRONGHOLD_OUTER_CELL)
		for gz = centerGZ - 3, centerGZ + 3 do
			for gx = centerGX - 3, centerGX + 3 do
				if gx ~= 0 or gz ~= 0 then
					local sh = hashInt(gx, gz, 909, seed)
					if sh % 2 == 0 then
						local sx = oX + gx * STRONGHOLD_OUTER_CELL + ((sh % 121) - 60)
						local sz = oZ + gz * STRONGHOLD_OUTER_CELL + ((math.floor(sh / 127) % 121) - 60)
						if math.abs(sx - primary.x) > 300 or math.abs(sz - primary.z) > 300 then
							local d2 = (sx - fromX) * (sx - fromX) + (sz - fromZ) * (sz - fromZ)
							if d2 < bestD2 then
								bestD2 = d2
								best = { kind = "stronghold", x = sx, y = 14, z = sz }
							end
						end
					end
				end
			end
		end
		return best
	end

	local isOverworldUnder = canon == "ancient_city" or canon == "trial_chambers" or canon == "mineshaft" or canon == "amethyst_geode"
	local isOverworldSurf = canon == "village" or canon == "desert_pyramid" or canon == "jungle_temple"
		or canon == "ruined_portal" or canon == "igloo" or canon == "pillager_outpost"
		or canon == "ocean_monument" or canon == "woodland_mansion" or canon == "swamp_hut"

	if dim == "overworld" then
		if not isOverworldUnder and not isOverworldSurf then
			return nil
		end
		local bundle = getNoiseBundle(seed)
		local primarySH = StructureGen.getEndPortalRoomPos(seed, oX, oZ)
		local cellSize = if isOverworldUnder then OVERWORLD_UNDER_CELL else OVERWORLD_SURFACE_CELL
		return searchCellRing(cellSize, 28, fromX, fromZ, oX, oZ, canon, function(gx: number, gz: number)
			return if isOverworldUnder
				then resolveOverworldUnderCell(bundle, gx, gz, oX, oZ, primarySH)
				else resolveOverworldSurfaceCell(bundle, gx, gz, oX, oZ, primarySH, nil)
		end)
	elseif dim == "nether" then
		if canon ~= "fortress" and canon ~= "bastion_remnant" and canon ~= "ruined_portal" then
			return nil
		end
		return searchCellRing(NETHER_CELL, 18, fromX, fromZ, oX, oZ, canon, function(gx: number, gz: number)
			return resolveNetherCell(seed, gx, gz, oX, oZ)
		end)
	elseif dim == "end" then
		if canon ~= "end_city" then
			return nil
		end
		return searchCellRing(END_CELL, 16, fromX, fromZ, oX, oZ, canon, function(gx: number, gz: number)
			return resolveEndCell(seed, gx, gz, oX, oZ)
		end)
	end

	return nil
end

return StructureGen
