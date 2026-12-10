--!strict
-- Pure Luau procedural terrain generator using ImprovedNoise (16x64x16 chunk buffers).
local ImprovedNoise = require(script.Parent.Parent.world.ImprovedNoise)
local McConstants = require(script.Parent.Parent.config.McConstants)
local StructureGen = require(script.Parent.StructureGen)

local CHUNK_SIZE = McConstants.CHUNK_SIZE
local HEIGHT = McConstants.CHUNK_HEIGHT
local SEA = McConstants.SEA_LEVEL
local BUFFER_SIZE = CHUNK_SIZE * HEIGHT * CHUNK_SIZE * 2

local ID = {
	AIR = 0,
	STONE = 1,
	GRASS = 2,
	DIRT = 3,
	COBBLESTONE = 5,
	OAK_LOG = 6,
	OAK_LEAVES = 7,
	SAND = 8,
	GRAVEL = 9,
	BEDROCK = 10,
	COAL = 11,
	IRON = 12,
	DIAMOND = 13,
	CRAFTING_TABLE = 15,
	WATER = 18,
	SANDSTONE = 19,
	COARSE_DIRT = 1006,
	PODZOL = 1007,
	LAVA = 1025,
	RED_SAND = 1027,
	GOLD_ORE = 1029,
	DEEPSLATE_GOLD_ORE = 1030,
	DEEPSLATE_IRON_ORE = 1031,
	DEEPSLATE_COAL_ORE = 1032,
	SPRUCE_LOG = 1034,
	BIRCH_LOG = 1035,
	JUNGLE_LOG = 1036,
	ACACIA_LOG = 1037,
	CHERRY_LOG = 1038,
	DARK_OAK_LOG = 1039,
	MANGROVE_LOG = 1040,
	MANGROVE_ROOTS = 1041,
	MUDDY_MANGROVE_ROOTS = 1042,
	SPRUCE_LEAVES = 1069,
	BIRCH_LEAVES = 1070,
	JUNGLE_LEAVES = 1071,
	ACACIA_LEAVES = 1072,
	CHERRY_LEAVES = 1073,
	DARK_OAK_LEAVES = 1074,
	MANGROVE_LEAVES = 1075,
	AZALEA_LEAVES = 1076,
	FLOWERING_AZALEA_LEAVES = 1077,
	LAPIS_ORE = 1080,
	DEEPSLATE_LAPIS_ORE = 1081,
	SHORT_GRASS = 1107,
	FERN = 1108,
	DEAD_BUSH = 1109,
	DANDELION = 1131,
	POPPY = 1133,
	BLUE_ORCHID = 1134,
	ALLIUM = 1135,
	AZURE_BLUET = 1136,
	RED_TULIP = 1137,
	ORANGE_TULIP = 1138,
	WHITE_TULIP = 1139,
	PINK_TULIP = 1140,
	OXEYE_DAISY = 1141,
	CORNFLOWER = 1142,
	LILY_OF_THE_VALLEY = 1144,
	BROWN_MUSHROOM = 1145,
	RED_MUSHROOM = 1146,
	MOSSY_COBBLESTONE = 1153,
	CHEST = 1160,
	DEEPSLATE_DIAMOND_ORE = 1162,
	REDSTONE_ORE = 1222,
	DEEPSLATE_REDSTONE_ORE = 1223,
	SNOW = 1227,
	ICE = 1228,
	SNOW_BLOCK = 1229,
	CACTUS = 1230,
	CLAY = 1231,
	SUGAR_CANE = 1232,
	BROWN_MUSHROOM_BLOCK = 1285,
	RED_MUSHROOM_BLOCK = 1286,
	MUSHROOM_STEM = 1287,
	MELON = 1292,
	VINE = 1297,
	GLOW_LICHEN = 1298,
	MYCELIUM = 1303,
	LILY_PAD = 1304,
	EMERALD_ORE = 1322,
	DEEPSLATE_EMERALD_ORE = 1323,
	WHITE_TERRACOTTA = 1405,
	ORANGE_TERRACOTTA = 1406,
	YELLOW_TERRACOTTA = 1409,
	LIGHT_GRAY_TERRACOTTA = 1413,
	BROWN_TERRACOTTA = 1417,
	RED_TERRACOTTA = 1419,
	TERRACOTTA = 1474,
	BAMBOO = 1707,
	SWEET_BERRY_BUSH = 1768,
	TUFF = 1889,
	SCULK_SENSOR = 1906,
	SCULK = 1908,
	SCULK_VEIN = 1909,
	SCULK_CATALYST = 1910,
	SCULK_SHRIEKER = 1911,
	COPPER_ORE = 1916,
	DEEPSLATE_COPPER_ORE = 1917,
	POINTED_DRIPSTONE = 1987,
	DRIPSTONE_BLOCK = 1988,
	CAVE_VINES = 1989,
	SPORE_BLOSSOM = 1991,
	AZALEA = 1992,
	FLOWERING_AZALEA = 1993,
	MOSS_CARPET = 1994,
	PINK_PETALS = 1995,
	MOSS_BLOCK = 1996,
	ROOTED_DIRT = 2001,
	MUD = 2002,
	DEEPSLATE = 2003,
}

local TERRACOTTA_BANDS = {
	ID.TERRACOTTA,
	ID.ORANGE_TERRACOTTA,
	ID.TERRACOTTA,
	ID.YELLOW_TERRACOTTA,
	ID.WHITE_TERRACOTTA,
	ID.ORANGE_TERRACOTTA,
	ID.RED_TERRACOTTA,
	ID.BROWN_TERRACOTTA,
	ID.LIGHT_GRAY_TERRACOTTA,
	ID.TERRACOTTA,
}

local FOREST_FLOWERS = {
	ID.DANDELION,
	ID.POPPY,
	ID.ALLIUM,
	ID.AZURE_BLUET,
	ID.RED_TULIP,
	ID.ORANGE_TULIP,
	ID.WHITE_TULIP,
	ID.PINK_TULIP,
	ID.OXEYE_DAISY,
	ID.CORNFLOWER,
	ID.LILY_OF_THE_VALLEY,
}

local WorldGen = {}
WorldGen.SKYBLOCK_SPAWN_LX = 5
WorldGen.SKYBLOCK_SPAWN_LY = 23
WorldGen.SKYBLOCK_SPAWN_LZ = 5

export type Generator = {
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

function WorldGen.createGenerator(seed: number): Generator
	return {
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
end

function WorldGen.index(lx: number, y: number, lz: number): number
	return ((y * CHUNK_SIZE + lz) * CHUNK_SIZE + lx) * 2
end

local function hash2(seed: number, x: number, z: number): number
	local h = (x * 374761393 + z * 668265263 + seed * 1442695041) % 2147483647
	h = ((h * 1274126177) % 2147483647)
	return (h % 10000) / 10000
end

local function hash3(x: number, y: number, z: number, seed: number): number
	local n = bit32.bxor(x * 374761393, y * 668265263, z * 2147483647, seed * 1597334677)
	n = bit32.bxor(n, bit32.rshift(n, 13)) * 1274126177
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n % 10000
end

local function writeVoxel(buf: buffer, lx: number, y: number, lz: number, id: number)
	if lx >= 0 and lx < CHUNK_SIZE and y >= 0 and y < HEIGHT and lz >= 0 and lz < CHUNK_SIZE then
		buffer.writeu16(buf, WorldGen.index(lx, y, lz), id)
	end
end

local function readVoxel(buf: buffer, lx: number, y: number, lz: number): number
	if lx < 0 or lx >= CHUNK_SIZE or y < 0 or y >= HEIGHT or lz < 0 or lz >= CHUNK_SIZE then
		return 0
	end
	return buffer.readu16(buf, WorldGen.index(lx, y, lz))
end

local function setIfAir(buf: buffer, lx: number, y: number, lz: number, blockId: number)
	if lx >= 0 and lx < CHUNK_SIZE and lz >= 0 and lz < CHUNK_SIZE and y >= 1 and y < HEIGHT then
		local idx = WorldGen.index(lx, y, lz)
		if buffer.readu16(buf, idx) == ID.AIR then
			buffer.writeu16(buf, idx, blockId)
		end
	end
end

-- ============================================================================
-- Tree & Giant Feature Builders (Clipped cleanly to chunk bounds)
-- ============================================================================

local function placeBlobTree(
	buf: buffer,
	lx: number,
	baseY: number,
	lz: number,
	h: number,
	logId: number,
	leafId: number,
	trunkMin: number,
	trunkSpan: number,
	snowCap: boolean?,
	vines: boolean?
)
	local trunkH = trunkMin + math.floor(h * trunkSpan)
	for dy = 0, trunkH - 1 do
		local y = baseY + dy
		if y >= 1 and y < HEIGHT then
			writeVoxel(buf, lx, y, lz, logId)
		end
	end
	for dy = trunkH - 2, trunkH + 1 do
		local radius = if dy >= trunkH then 1 else 2
		for ox = -radius, radius do
			for oz = -radius, radius do
				if not (math.abs(ox) == radius and math.abs(oz) == radius and (dy == trunkH + 1 or h < 0.5)) then
					local py = baseY + dy
					setIfAir(buf, lx + ox, py, lz + oz, leafId)
					if snowCap and dy >= trunkH then
						setIfAir(buf, lx + ox, py + 1, lz + oz, ID.SNOW)
					end
					if vines and dy == trunkH - 2 and math.abs(ox) == radius and (ox + oz) % 2 == 0 then
						for vy = 1, 2 do
							setIfAir(buf, lx + ox, py - vy, lz + oz, ID.VINE)
						end
					end
				end
			end
		end
	end
end

local function placeSpruceTree(buf: buffer, lx: number, baseY: number, lz: number, h: number, snowCap: boolean)
	local trunkH = 6 + math.floor(h * 3)
	for dy = 0, trunkH - 1 do
		if baseY + dy < HEIGHT then
			writeVoxel(buf, lx, baseY + dy, lz, ID.SPRUCE_LOG)
		end
	end
	local topY = baseY + trunkH - 1
	setIfAir(buf, lx, topY + 1, lz, ID.SPRUCE_LEAVES)
	if snowCap then
		setIfAir(buf, lx, topY + 2, lz, ID.SNOW)
	end
	local radii = { 1, 2, 1, 2, 3, 1 }
	for i, r in radii do
		local ly = topY + 1 - i
		if ly >= baseY + 2 then
			for oz = -r, r do
				for ox = -r, r do
					if not (math.abs(ox) == r and math.abs(oz) == r and r > 0) then
						setIfAir(buf, lx + ox, ly, lz + oz, ID.SPRUCE_LEAVES)
						if snowCap and i <= 2 then
							setIfAir(buf, lx + ox, ly + 1, lz + oz, ID.SNOW)
						end
					end
				end
			end
		end
	end
end

local function placeAcaciaTree(buf: buffer, lx: number, baseY: number, lz: number, h: number)
	local trunkH = 5 + math.floor(h * 2)
	local bendY = 2
	local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
	local dir = dirs[(math.floor(h * 100) % 4) + 1]
	local cx1, cz1 = lx, lz
	for dy = 0, trunkH - 1 do
		if dy >= bendY then
			cx1 += dir[1]
			cz1 += dir[2]
		end
		if baseY + dy < HEIGHT then
			writeVoxel(buf, cx1, baseY + dy, cz1, ID.ACACIA_LOG)
		end
	end
	local topY = baseY + trunkH - 1
	for oz = -3, 3 do
		for ox = -3, 3 do
			if math.abs(ox) + math.abs(oz) <= 4 then
				setIfAir(buf, cx1 + ox, topY, cz1 + oz, ID.ACACIA_LEAVES)
			end
			if math.abs(ox) + math.abs(oz) <= 2 then
				setIfAir(buf, cx1 + ox, topY + 1, cz1 + oz, ID.ACACIA_LEAVES)
			end
		end
	end
end

local function placeCherryTree(buf: buffer, lx: number, baseY: number, lz: number, h: number)
	local trunkH = 5 + math.floor(h * 2)
	for dy = 0, trunkH - 1 do
		if baseY + dy < HEIGHT then
			writeVoxel(buf, lx, baseY + dy, lz, ID.CHERRY_LOG)
		end
	end
	local topY = baseY + trunkH - 1
	local centers = { { lx, topY, lz }, { lx - 2, topY, lz }, { lx + 2, topY, lz } }
	writeVoxel(buf, lx - 1, topY - 1, lz, ID.CHERRY_LOG)
	writeVoxel(buf, lx + 1, topY - 1, lz, ID.CHERRY_LOG)
	for _, c in centers do
		local cx0, cy0, cz0 = c[1], c[2], c[3]
		for dy = -1, 1 do
			local r = if dy == 1 then 1 else 2
			for oz = -r, r do
				for ox = -r, r do
					if math.abs(ox) + math.abs(oz) <= r + 1 then
						setIfAir(buf, cx0 + ox, cy0 + dy, cz0 + oz, ID.CHERRY_LEAVES)
						if dy == -1 and (math.abs(ox) == r or math.abs(oz) == r) and (ox + oz) % 2 == 0 then
							setIfAir(buf, cx0 + ox, cy0 - 2, cz0 + oz, ID.CHERRY_LEAVES)
						end
					end
				end
			end
		end
	end
end

local function placeDarkOakTree(buf: buffer, lx: number, baseY: number, lz: number, h: number)
	local trunkH = 6 + math.floor(h * 2)
	for dx = 0, 1 do
		for dz = 0, 1 do
			for dy = 0, trunkH - 1 do
				if baseY + dy < HEIGHT then
					writeVoxel(buf, lx + dx, baseY + dy, lz + dz, ID.DARK_OAK_LOG)
				end
			end
		end
	end
	local topY = baseY + trunkH - 1
	for dy = -1, 1 do
		local r = if dy == 1 then 2 else 3
		for oz = -r, r do
			for ox = -r, r do
				if ox * ox + oz * oz <= r * r + 1 then
					setIfAir(buf, lx + ox, topY + dy, lz + oz, ID.DARK_OAK_LEAVES)
				end
			end
		end
	end
end

local function placeMangroveTree(buf: buffer, lx: number, baseY: number, lz: number, h: number)
	local trunkOffset = 2
	local trunkH = 5 + math.floor(h * 2)
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		for s = 1, 2 do
			local rx, rz = lx + d[1] * s, lz + d[2] * s
			local ry = baseY + trunkOffset - (s - 1)
			for py = math.max(1, baseY - 1), ry do
				setIfAir(buf, rx, py, rz, ID.MANGROVE_ROOTS)
			end
		end
	end
	for dy = 0, trunkH - 1 do
		if baseY + trunkOffset + dy < HEIGHT then
			writeVoxel(buf, lx, baseY + trunkOffset + dy, lz, ID.MANGROVE_LOG)
		end
	end
	local topY = baseY + trunkOffset + trunkH - 1
	for dy = -1, 1 do
		local r = if dy == 1 then 1 else 2
		for oz = -r, r do
			for ox = -r, r do
				if math.abs(ox) ~= r or math.abs(oz) ~= r or dy == 0 then
					setIfAir(buf, lx + ox, topY + dy, lz + oz, ID.MANGROVE_LEAVES)
					if dy == -1 and (ox + oz) % 3 == 0 then
						setIfAir(buf, lx + ox, topY - 2, lz + oz, ID.VINE)
					end
				end
			end
		end
	end
end

local function placeHugeMushroom(buf: buffer, lx: number, baseY: number, lz: number, isRed: boolean, h: number)
	local stemH = 4 + math.floor(h * 3)
	for dy = 0, stemH - 1 do
		if baseY + dy < HEIGHT then
			writeVoxel(buf, lx, baseY + dy, lz, ID.MUSHROOM_STEM)
		end
	end
	local topY = baseY + stemH
	if isRed then
		for py = topY - 2, topY do
			local r = if py < topY then 2 else 1
			for ox = -r, r do
				for oz = -r, r do
					if py == topY or not (math.abs(ox) == r and math.abs(oz) == r) then
						setIfAir(buf, lx + ox, py, lz + oz, ID.RED_MUSHROOM_BLOCK)
					end
				end
			end
		end
	else
		for ox = -3, 3 do
			for oz = -3, 3 do
				if not (math.abs(ox) == 3 and math.abs(oz) == 3) then
					setIfAir(buf, lx + ox, topY, lz + oz, ID.BROWN_MUSHROOM_BLOCK)
				end
			end
		end
	end
end

local function placeBiomeTree(buf: buffer, biome: string, lx: number, baseY: number, lz: number, h: number)
	if biome == "birch_forest" then
		placeBlobTree(buf, lx, baseY, lz, h, ID.BIRCH_LOG, ID.BIRCH_LEAVES, 5, 3, false, false)
	elseif biome == "dark_forest" then
		if h > 0.82 then
			placeHugeMushroom(buf, lx, baseY, lz, h > 0.91, (h - 0.82) * 5)
		else
			placeDarkOakTree(buf, lx, baseY, lz, h)
		end
	elseif biome == "taiga" then
		placeSpruceTree(buf, lx, baseY, lz, h, false)
	elseif biome == "snowy_taiga" or biome == "snowy_plains" then
		placeSpruceTree(buf, lx, baseY, lz, h, true)
	elseif biome == "savanna" then
		placeAcaciaTree(buf, lx, baseY, lz, h)
	elseif biome == "jungle" then
		placeBlobTree(buf, lx, baseY, lz, h, ID.JUNGLE_LOG, ID.JUNGLE_LEAVES, 7, 5, false, true)
	elseif biome == "swamp" then
		placeBlobTree(buf, lx, baseY, lz, h, ID.OAK_LOG, ID.OAK_LEAVES, 5, 2, false, true)
	elseif biome == "mangrove_swamp" then
		placeMangroveTree(buf, lx, baseY, lz, h)
	elseif biome == "cherry_grove" then
		placeCherryTree(buf, lx, baseY, lz, h)
	elseif biome == "mushroom_fields" then
		placeHugeMushroom(buf, lx, baseY, lz, h > 0.5, h)
	elseif biome == "lush_caves" then
		placeBlobTree(buf, lx, baseY, lz, h, ID.OAK_LOG, if h > 0.6 then ID.FLOWERING_AZALEA_LEAVES else ID.AZALEA_LEAVES, 4, 2, false, false)
	elseif biome == "forest" or biome == "flower_forest" then
		if h > 0.65 then
			placeBlobTree(buf, lx, baseY, lz, h, ID.BIRCH_LOG, ID.BIRCH_LEAVES, 5, 2, false, false)
		else
			placeBlobTree(buf, lx, baseY, lz, h, ID.OAK_LOG, ID.OAK_LEAVES, 4, 2, false, false)
		end
	else
		placeBlobTree(buf, lx, baseY, lz, h, ID.OAK_LOG, ID.OAK_LEAVES, 4, 2, false, false)
	end
end

local TREE_CHANCE: { [string]: number } = {
	plains = 0.008,
	forest = 0.048,
	birch_forest = 0.052,
	dark_forest = 0.068,
	flower_forest = 0.030,
	taiga = 0.048,
	snowy_plains = 0.006,
	snowy_taiga = 0.044,
	savanna = 0.020,
	jungle = 0.068,
	swamp = 0.028,
	mangrove_swamp = 0.042,
	cherry_grove = 0.032,
	mushroom_fields = 0.026,
	lush_caves = 0.016,
}

-- ============================================================================
-- Biome Query, Top Surface Color, & Locate APIs
-- ============================================================================

local function normalizeDimension(dimension: string?): string
	local d = string.lower(dimension or "overworld")
	if d == "nether" or d == "the_nether" then
		return "nether"
	elseif d == "end" or d == "the_end" then
		return "end"
	end
	return "overworld"
end

function WorldGen.getBiomeAt(gen: Generator, wx: number, wz: number, dimension: string?, wy: number?): string
	local dim = normalizeDimension(dimension)
	if dim == "nether" then
		return StructureGen.sampleNetherBiome(gen, wx, wz)
	elseif dim == "end" then
		local dist = math.sqrt(wx * wx + wz * wz)
		if dist <= 58 then
			return "the_end"
		end
		local islandVal = gen.biomeNoise:fractal2D((wx + 7777) * 0.025, (wz - 7777) * 0.025, 3, 0.5, 2.0)
		if islandVal > 0.25 then
			return "end_highlands"
		elseif islandVal > 0.14 then
			return "end_midlands"
		end
		return "end_barrens"
	end
	return StructureGen.sampleOverworldBiome(gen, wx, wz, wy)
end

local BIOME_SURFACE_RGB: { [string]: { number } } = {
	plains = { 126, 178, 86 },
	forest = { 105, 162, 72 },
	birch_forest = { 136, 177, 94 },
	dark_forest = { 76, 118, 52 },
	flower_forest = { 128, 174, 88 },
	taiga = { 96, 134, 84 },
	snowy_plains = { 244, 248, 252 },
	snowy_taiga = { 232, 240, 245 },
	desert = { 219, 207, 163 },
	savanna = { 174, 166, 86 },
	jungle = { 84, 168, 56 },
	swamp = { 92, 118, 68 },
	mangrove_swamp = { 86, 110, 60 },
	badlands = { 196, 112, 54 },
	cherry_grove = { 235, 165, 198 },
	mushroom_fields = { 128, 110, 124 },
	ocean = { 48, 108, 214 },
	deep_ocean = { 30, 74, 168 },
	deep_dark = { 14, 34, 42 },
	lush_caves = { 92, 124, 50 },
	dripstone_caves = { 134, 107, 92 },
	-- Nether
	nether_wastes = { 126, 48, 42 },
	soul_sand_valley = { 92, 72, 60 },
	basalt_deltas = { 74, 74, 80 },
	crimson_forest = { 142, 34, 38 },
	warped_forest = { 34, 134, 118 },
	-- End
	the_end = { 219, 222, 158 },
	end_highlands = { 219, 222, 158 },
	end_midlands = { 205, 208, 146 },
	end_barrens = { 24, 18, 32 },
}

function WorldGen.getTopSurfaceColor(gen: Generator, wx: number, wz: number, dimension: string?): (number, number, number)
	local dim = normalizeDimension(dimension)
	local biome = WorldGen.getBiomeAt(gen, wx, wz, dim)
	if dim == "overworld" then
		local surfaceY = StructureGen.sampleOverworldSurfaceY(gen, wx, wz, 0, 0)
		if surfaceY < SEA then
			if biome == "snowy_plains" or biome == "snowy_taiga" then
				return 145, 183, 253
			elseif biome == "deep_ocean" then
				return 30, 74, 168
			end
			return 48, 108, 214
		end
		if surfaceY <= SEA + 1 and biome ~= "badlands" and biome ~= "swamp" and biome ~= "mangrove_swamp" and biome ~= "snowy_plains" and biome ~= "snowy_taiga" then
			return 219, 207, 163
		end
	elseif dim == "end" and biome == "end_barrens" then
		return 24, 18, 32
	end
	local col = BIOME_SURFACE_RGB[biome]
	if col then
		return col[1], col[2], col[3]
	end
	return 126, 178, 86
end

local OVERWORLD_BIOMES: { [string]: boolean } = {
	plains = true, forest = true, birch_forest = true, dark_forest = true,
	flower_forest = true, taiga = true, snowy_plains = true, snowy_taiga = true,
	desert = true, savanna = true, jungle = true, swamp = true,
	mangrove_swamp = true, badlands = true, cherry_grove = true, mushroom_fields = true,
	ocean = true, deep_ocean = true, deep_dark = true, lush_caves = true, dripstone_caves = true,
}

local NETHER_BIOMES: { [string]: boolean } = {
	nether_wastes = true, soul_sand_valley = true, basalt_deltas = true,
	crimson_forest = true, warped_forest = true,
}

local END_BIOMES: { [string]: boolean } = {
	the_end = true, end_highlands = true, end_midlands = true, end_barrens = true,
}

function WorldGen.locateNearestBiome(
	gen: Generator,
	wx: number,
	wz: number,
	targetBiome: string,
	dimension: string?
): { x: number, y: number, z: number }?
	local dim = normalizeDimension(dimension)
	local target = string.lower(targetBiome)
	if dim == "overworld" and not OVERWORLD_BIOMES[target] then
		return nil
	elseif dim == "nether" and not NETHER_BIOMES[target] then
		return nil
	elseif dim == "end" and not END_BIOMES[target] then
		return nil
	end

	local function resolveResultY(rx: number, rz: number): number
		if dim == "nether" then
			return 20
		elseif dim == "end" then
			return 30
		elseif target == "deep_dark" then
			return 10
		elseif target == "lush_caves" or target == "dripstone_caves" then
			return 14
		end
		local sy = StructureGen.sampleOverworldSurfaceY(gen, rx, rz, 0, 0)
		return math.max(SEA + 1, sy + 1)
	end

	if WorldGen.getBiomeAt(gen, wx, wz, dim) == target then
		return { x = wx, y = resolveResultY(wx, wz), z = wz }
	end

	local function findInGrid(step: number, maxSteps: number): (number?, number?)
		for r = 1, maxSteps do
			local bestX: number? = nil
			local bestZ: number? = nil
			local bestD2 = math.huge
			for dz = -r, r do
				for dx = -r, r do
					if math.abs(dx) == r or math.abs(dz) == r then
						local sx = wx + dx * step
						local sz = wz + dz * step
						if WorldGen.getBiomeAt(gen, sx, sz, dim) == target then
							local d2 = dx * dx + dz * dz
							if d2 < bestD2 then
								bestD2 = d2
								bestX = sx
								bestZ = sz
							end
						end
					end
				end
			end
			if bestX and bestZ then
				return bestX, bestZ
			end
		end
		return nil, nil
	end

	-- Fast local scan (step 8 out to 192 blocks), then wider scan (step 16 out to 2560 blocks).
	local mx, mz = findInGrid(8, 24)
	if mx == nil or mz == nil then
		mx, mz = findInGrid(16, 160)
	end
	if mx ~= nil and mz ~= nil then
		return { x = mx, y = resolveResultY(mx, mz), z = mz }
	end
	return nil
end

-- ============================================================================
-- Overworld Chunk Generation
-- ============================================================================

local function pickOreOrStone(
	gen: Generator,
	biome: string,
	wx: number,
	y: number,
	wz: number,
	isDeepslate: boolean
): number
	local oreVal = gen.oreNoise:noise(wx * 0.23, y * 0.23, wz * 0.23)
	local subRoll = hash3(wx, y, wz, gen.seed + 13)
	if y <= 11 and oreVal > 0.44 then
		return if isDeepslate then ID.DEEPSLATE_DIAMOND_ORE else ID.DIAMOND
	elseif y <= 16 and oreVal > 0.38 and subRoll < 4500 then
		return if isDeepslate then ID.DEEPSLATE_REDSTONE_ORE else ID.REDSTONE_ORE
	elseif (y <= 20 or (biome == "badlands" and y <= 36)) and oreVal < -0.40 and subRoll < 4000 then
		return if isDeepslate then ID.DEEPSLATE_GOLD_ORE else ID.GOLD_ORE
	elseif y <= 22 and oreVal > 0.34 and subRoll >= 4500 and subRoll < 6500 then
		return if isDeepslate then ID.DEEPSLATE_LAPIS_ORE else ID.LAPIS_ORE
	elseif (biome == "cherry_grove" or biome == "taiga" or biome == "snowy_taiga") and y <= 28 and oreVal > 0.41 and subRoll >= 8200 then
		return if isDeepslate then ID.DEEPSLATE_EMERALD_ORE else ID.EMERALD_ORE
	elseif y <= 32 and oreVal < -0.32 then
		return if isDeepslate then ID.DEEPSLATE_IRON_ORE else ID.IRON
	elseif y >= 7 and y <= 36 and oreVal < -0.27 and subRoll >= 6500 then
		return if isDeepslate then ID.DEEPSLATE_COPPER_ORE else ID.COPPER_ORE
	elseif oreVal > 0.28 and y >= 7 then
		return if isDeepslate then ID.DEEPSLATE_COAL_ORE else ID.COAL
	elseif oreVal < -0.46 then
		return if y <= 16 then ID.TUFF else ID.GRAVEL
	end
	return if isDeepslate then ID.DEEPSLATE else ID.STONE
end

function WorldGen.generateChunk(gen: Generator, cx: number, cz: number, originCX: number?, originCZ: number?): buffer
	local buf = buffer.create(BUFFER_SIZE)
	local baseX = cx * CHUNK_SIZE
	local baseZ = cz * CHUNK_SIZE
	local oX = (originCX or 0) * CHUNK_SIZE
	local oZ = (originCZ or 0) * CHUNK_SIZE

	local columnBiomes = table.create(CHUNK_SIZE * CHUNK_SIZE, "plains")
	local columnSurfaces = table.create(CHUNK_SIZE * CHUNK_SIZE, 23)
	local treeSpots: { { lx: number, y: number, lz: number, r: number, biome: string } } = {}

	for lz = 0, CHUNK_SIZE - 1 do
		local wz = baseZ + lz
		for lx = 0, CHUNK_SIZE - 1 do
			local wx = baseX + lx
			local relX = wx - oX
			local relZ = wz - oZ
			local spawnDist = math.sqrt(relX * relX + relZ * relZ)

			local surfaceY, biome = StructureGen.sampleOverworldSurfaceY(gen, wx, wz, oX, oZ)
			local colIdx = lz * CHUNK_SIZE + lx + 1
			columnBiomes[colIdx] = biome
			columnSurfaces[colIdx] = surfaceY

			local patchNoise = gen.detailNoise:noise(wx * 0.09, 13, wz * 0.09)
			local deepslateCap = 9 + (hash3(wx, 0, wz, gen.seed + 7) % 2)

			for y = 0, HEIGHT - 1 do
				local id = ID.AIR
				if y == 0 then
					id = ID.BEDROCK
				elseif y <= surfaceY then
					local cave = false
					if y > 2 and y < surfaceY - 3 and spawnDist > 10 then
						local cv = gen.caveNoise:noise(wx * 0.08, y * 0.1, wz * 0.08)
						cave = cv > 0.36
					end

					if not cave then
						local isDeep = y <= deepslateCap
						if biome == "badlands" then
							if y == surfaceY and surfaceY <= 23 then
								id = ID.RED_SAND
							elseif y >= surfaceY - 4 then
								local bandIdx = ((y + math.floor(patchNoise * 2)) % #TERRACOTTA_BANDS) + 1
								id = TERRACOTTA_BANDS[bandIdx]
							else
								id = pickOreOrStone(gen, biome, wx, y, wz, isDeep)
							end
						elseif biome == "desert" then
							if y >= surfaceY - 2 then
								id = ID.SAND
							elseif y >= surfaceY - 5 then
								id = ID.SANDSTONE
							else
								id = pickOreOrStone(gen, biome, wx, y, wz, isDeep)
							end
						elseif biome == "ocean" or biome == "deep_ocean" then
							if y >= surfaceY - 2 then
								id = if patchNoise > 0.18 then ID.GRAVEL elseif patchNoise < -0.22 then ID.CLAY else ID.SAND
							else
								id = pickOreOrStone(gen, biome, wx, y, wz, isDeep)
							end
						elseif y == surfaceY then
							if surfaceY <= SEA + 1 and biome ~= "swamp" and biome ~= "mangrove_swamp" and biome ~= "snowy_plains" and biome ~= "snowy_taiga" then
								id = ID.SAND
							elseif biome == "mushroom_fields" then
								id = ID.MYCELIUM
							elseif biome == "mangrove_swamp" then
								id = if patchNoise > 0.15 and surfaceY > SEA then ID.GRASS else ID.MUD
							elseif biome == "snowy_plains" then
								id = if patchNoise > 0.12 then ID.SNOW_BLOCK else ID.GRASS
							elseif biome == "taiga" or biome == "snowy_taiga" then
								id = if patchNoise > 0.22 then ID.PODZOL elseif patchNoise < -0.28 then ID.COARSE_DIRT else ID.GRASS
							elseif biome == "savanna" then
								id = if patchNoise > 0.26 then ID.COARSE_DIRT else ID.GRASS
							elseif biome == "deep_dark" then
								id = if patchNoise > 0.05 then ID.SCULK else ID.DEEPSLATE
							elseif biome == "lush_caves" then
								id = if patchNoise > 0.18 then ID.CLAY else ID.MOSS_BLOCK
							elseif biome == "dripstone_caves" then
								id = if patchNoise > 0.12 then ID.DRIPSTONE_BLOCK else ID.TUFF
							elseif biome == "swamp" then
								id = if surfaceY <= SEA and patchNoise > 0.15 then ID.CLAY else ID.GRASS
							else
								id = ID.GRASS
							end
						elseif y >= surfaceY - 3 then
							if biome == "mangrove_swamp" then
								id = ID.MUD
							elseif biome == "deep_dark" then
								id = ID.DEEPSLATE
							elseif biome == "lush_caves" then
								id = ID.MOSS_BLOCK
							elseif biome == "dripstone_caves" then
								id = ID.TUFF
							else
								id = ID.DIRT
							end
						else
							id = pickOreOrStone(gen, biome, wx, y, wz, isDeep)
						end
					end
				elseif y <= SEA then
					if y == SEA and (biome == "snowy_plains" or biome == "snowy_taiga") then
						id = ID.ICE
					else
						id = ID.WATER
					end
				end

				writeVoxel(buf, lx, y, lz, id)
			end

			-- Surface layer features (snow, flowers, short grass, cactus, bamboo, lily pads)
			local topBlock = readVoxel(buf, lx, surfaceY, lz)
			local aboveBlock = readVoxel(buf, lx, surfaceY + 1, lz)
			if surfaceY < HEIGHT - 4 and spawnDist > 2 then
				local fRoll = hash3(wx, surfaceY, wz, gen.seed + 53)
				if (biome == "snowy_plains" or biome == "snowy_taiga") and surfaceY > SEA and topBlock == ID.GRASS and aboveBlock == ID.AIR then
					writeVoxel(buf, lx, surfaceY + 1, lz, ID.SNOW)
				elseif (biome == "swamp" or biome == "mangrove_swamp") and surfaceY < SEA and readVoxel(buf, lx, SEA, lz) == ID.WATER and fRoll < 450 then
					writeVoxel(buf, lx, SEA + 1, lz, ID.LILY_PAD)
				elseif surfaceY > SEA and aboveBlock == ID.AIR then
					if biome == "desert" or biome == "badlands" then
						if (topBlock == ID.SAND or topBlock == ID.RED_SAND) and fRoll < 95 and (wx % 2 == 0 and wz % 2 == 0) then
							local cH = 2 + (fRoll % 2)
							for dy = 1, cH do
								writeVoxel(buf, lx, surfaceY + dy, lz, ID.CACTUS)
							end
						elseif fRoll >= 95 and fRoll < 260 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.DEAD_BUSH)
						end
					elseif biome == "mushroom_fields" and topBlock == ID.MYCELIUM then
						if fRoll < 220 then
							writeVoxel(buf, lx, surfaceY + 1, lz, if fRoll % 2 == 0 then ID.RED_MUSHROOM else ID.BROWN_MUSHROOM)
						end
					elseif biome == "cherry_grove" and topBlock == ID.GRASS then
						if fRoll < 1200 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.PINK_PETALS)
						elseif fRoll < 1900 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.SHORT_GRASS)
						end
					elseif biome == "flower_forest" and topBlock == ID.GRASS then
						if fRoll < 1400 then
							writeVoxel(buf, lx, surfaceY + 1, lz, FOREST_FLOWERS[(fRoll % #FOREST_FLOWERS) + 1])
						elseif fRoll < 2100 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.SHORT_GRASS)
						end
					elseif biome == "jungle" and topBlock == ID.GRASS then
						if fRoll < 180 then
							local bH = 3 + (fRoll % 4)
							for dy = 1, bH do
								writeVoxel(buf, lx, surfaceY + dy, lz, ID.BAMBOO)
							end
						elseif fRoll < 220 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.MELON)
						elseif fRoll < 900 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.FERN)
						end
					elseif (biome == "taiga" or biome == "snowy_taiga") and (topBlock == ID.GRASS or topBlock == ID.PODZOL) then
						if fRoll < 180 and biome == "taiga" then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.SWEET_BERRY_BUSH)
						elseif fRoll < 750 and biome == "taiga" then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.FERN)
						end
					elseif biome == "swamp" and topBlock == ID.GRASS then
						if fRoll < 320 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.BLUE_ORCHID)
						elseif fRoll < 650 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.SHORT_GRASS)
						end
					elseif biome == "deep_dark" then
						if fRoll < 280 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.SCULK_SENSOR)
						elseif fRoll < 360 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.SCULK_SHRIEKER)
						elseif fRoll < 410 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.SCULK_CATALYST)
						end
					elseif biome == "lush_caves" then
						if fRoll < 350 then
							writeVoxel(buf, lx, surfaceY + 1, lz, if fRoll % 3 == 0 then ID.FLOWERING_AZALEA else ID.AZALEA)
						elseif fRoll < 1400 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.MOSS_CARPET)
						end
					elseif biome == "dripstone_caves" then
						if fRoll < 320 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.POINTED_DRIPSTONE)
						end
					elseif topBlock == ID.GRASS then
						if fRoll < 160 then
							writeVoxel(buf, lx, surfaceY + 1, lz, if fRoll % 2 == 0 then ID.DANDELION else ID.POPPY)
						elseif fRoll < 950 then
							writeVoxel(buf, lx, surfaceY + 1, lz, ID.SHORT_GRASS)
						end
					end
				end
			end
		end
	end

	-- Underground Cave Biome Decoration pass (Deep Dark, Lush Caves, Dripstone Caves)
	for lz = 0, CHUNK_SIZE - 1 do
		local wz = baseZ + lz
		for lx = 0, CHUNK_SIZE - 1 do
			local wx = baseX + lx
			local colIdx = lz * CHUNK_SIZE + lx + 1
			local surfY = columnSurfaces[colIdx]
			local maxCaveY = math.min(20, surfY - 4)
			for y = 3, maxCaveY do
				if readVoxel(buf, lx, y, lz) == ID.AIR then
					local below = readVoxel(buf, lx, y - 1, lz)
					local above = readVoxel(buf, lx, y + 1, lz)
					if below ~= ID.AIR or above ~= ID.AIR then
						local cBiome = StructureGen.sampleOverworldBiome(gen, wx, wz, y)
						local r = hash3(wx, y, wz, gen.seed + 83)
						if cBiome == "deep_dark" then
							if below ~= ID.AIR and below ~= ID.BEDROCK then
								writeVoxel(buf, lx, y - 1, lz, ID.SCULK)
								if r < 500 then
									writeVoxel(buf, lx, y, lz, ID.SCULK_SENSOR)
								elseif r < 620 then
									writeVoxel(buf, lx, y, lz, ID.SCULK_SHRIEKER)
								elseif r < 700 then
									writeVoxel(buf, lx, y, lz, ID.SCULK_CATALYST)
								elseif r < 1400 then
									writeVoxel(buf, lx, y, lz, ID.SCULK_VEIN)
								end
							end
						elseif cBiome == "lush_caves" then
							if below ~= ID.AIR and below ~= ID.BEDROCK then
								writeVoxel(buf, lx, y - 1, lz, if r < 1500 then ID.CLAY else ID.MOSS_BLOCK)
								if r >= 1500 and r < 2400 then
									writeVoxel(buf, lx, y, lz, ID.MOSS_CARPET)
								elseif r >= 2400 and r < 2750 then
									writeVoxel(buf, lx, y, lz, if r % 2 == 0 then ID.AZALEA else ID.FLOWERING_AZALEA)
								end
							elseif above ~= ID.AIR then
								writeVoxel(buf, lx, y + 1, lz, ID.MOSS_BLOCK)
								if r < 350 then
									writeVoxel(buf, lx, y, lz, ID.SPORE_BLOSSOM)
								elseif r < 1100 then
									writeVoxel(buf, lx, y, lz, ID.CAVE_VINES)
								elseif r < 1600 then
									writeVoxel(buf, lx, y, lz, ID.GLOW_LICHEN)
								end
							end
						elseif cBiome == "dripstone_caves" then
							if below ~= ID.AIR and below ~= ID.BEDROCK then
								writeVoxel(buf, lx, y - 1, lz, ID.DRIPSTONE_BLOCK)
								if r < 1400 then
									writeVoxel(buf, lx, y, lz, ID.POINTED_DRIPSTONE)
								end
							elseif above ~= ID.AIR then
								writeVoxel(buf, lx, y + 1, lz, ID.DRIPSTONE_BLOCK)
								if r < 1500 then
									writeVoxel(buf, lx, y, lz, ID.POINTED_DRIPSTONE)
								end
							end
						end
					end
				end
			end
		end
	end

	-- Cross-chunk deterministic tree placement (halo -3..18 prevents canopy seam clipping)
	for hlz = -3, CHUNK_SIZE + 2 do
		local wz = baseZ + hlz
		for hlx = -3, CHUNK_SIZE + 2 do
			local wx = baseX + hlx
			local r = hash2(gen.seed, wx, wz)
			if r < 0.075 then
				local relX = wx - oX
				local relZ = wz - oZ
				if relX * relX + relZ * relZ > 9 then
					local sY: number
					local tBiome: string
					if hlx >= 0 and hlx < CHUNK_SIZE and hlz >= 0 and hlz < CHUNK_SIZE then
						local colIdx = hlz * CHUNK_SIZE + hlx + 1
						sY = columnSurfaces[colIdx]
						tBiome = columnBiomes[colIdx]
					else
						sY, tBiome = StructureGen.sampleOverworldSurfaceY(gen, wx, wz, oX, oZ)
					end
					local chance = TREE_CHANCE[tBiome]
					if chance and r < chance then
						local minGround = if tBiome == "mangrove_swamp" or tBiome == "swamp" then SEA - 1 else SEA + 1
						if sY >= minGround and sY < HEIGHT - 10 then
							table.insert(treeSpots, {
								lx = hlx,
								y = sY + 1,
								lz = hlz,
								r = r / chance,
								biome = tBiome,
							})
						end
					end
				end
			end
		end
	end

	for _, t in treeSpots do
		placeBiomeTree(buf, t.biome, t.lx, t.y, t.lz, t.r)
	end

	-- Apply deterministic Overworld structures (Stronghold, Villages, Monuments, Trial Chambers, etc.)
	StructureGen.applyToChunk(gen.seed, "overworld", buf, cx, cz, originCX, originCZ, function(wx: number, wz: number): number
		local sy = StructureGen.sampleOverworldSurfaceY(gen, wx, wz, oX, oZ)
		return sy
	end)

	return buf
end

-- Generates a classic L-shaped Skyblock starter island in relative chunk (0, 0) surrounded by void.
function WorldGen.generateSkyblockChunk(slotOriginCX: number, slotOriginCZ: number, cx: number, cz: number): buffer
	local buf = buffer.create(BUFFER_SIZE)
	if cx ~= slotOriginCX or cz ~= slotOriginCZ then
		return buf
	end

	local function put(lx: number, y: number, lz: number, id: number)
		buffer.writeu16(buf, WorldGen.index(lx, y, lz), id)
	end

	for lz = 4, 9 do
		for lx = 4, 9 do
			local inWingA = lz <= 6
			local inWingB = lx <= 6 and lz >= 7
			if inWingA or inWingB then
				put(lx, 20, lz, if (lx + lz) % 3 == 0 then ID.COBBLESTONE else ID.STONE)
				put(lx, 21, lz, if lz >= 8 then ID.COBBLESTONE else ID.DIRT)
				put(lx, 22, lz, ID.GRASS)
			end
		end
	end

	put(WorldGen.SKYBLOCK_SPAWN_LX, 20, WorldGen.SKYBLOCK_SPAWN_LZ, ID.BEDROCK)
	put(4, 22, 8, ID.GRASS)
	put(5, 22, 9, ID.SAND)
	put(6, 22, 9, ID.SAND)
	put(6, 23, 5, ID.CRAFTING_TABLE)
	put(4, 23, 7, ID.CHEST)

	placeBlobTree(buf, 8, 23, 5, 0.3, ID.OAK_LOG, ID.OAK_LEAVES, 4, 2, false, false)

	return buf
end

-- ============================================================================
-- Nether Generation
-- ============================================================================

local NETHER_ID = {
	AIR = 0,
	GRAVEL = 9,
	BEDROCK = 10,
	LAVA = 1025,
	NETHER_GOLD_ORE = 1033,
	FIRE = 1156,
	SOUL_FIRE = 1157,
	NETHERRACK = 1235,
	SOUL_SAND = 1236,
	SOUL_SOIL = 1237,
	BASALT = 1238,
	POLISHED_BASALT = 1239,
	GLOWSTONE = 1242,
	NETHER_QUARTZ_ORE = 1397,
	MAGMA_BLOCK = 1587,
	NETHER_WART_BLOCK = 1588,
	WARPED_STEM = 1769,
	WARPED_NYLIUM = 1773,
	WARPED_FUNGUS = 1774,
	WARPED_WART_BLOCK = 1775,
	WARPED_ROOTS = 1776,
	CRIMSON_STEM = 1778,
	CRIMSON_NYLIUM = 1782,
	CRIMSON_FUNGUS = 1783,
	SHROOMLIGHT = 1784,
	WEEPING_VINES = 1785,
	TWISTING_VINES = 1787,
	CRIMSON_ROOTS = 1789,
	ANCIENT_DEBRIS = 1821,
	BLACKSTONE = 1829,
}

local function placeNetherFungus(buf: buffer, lx: number, baseY: number, lz: number, isWarped: boolean, seed: number)
	local h = 4 + (hash3(lx, baseY, lz, seed + 17) % 4)
	if baseY + h + 1 >= HEIGHT - 2 then
		return
	end
	local stemId = if isWarped then NETHER_ID.WARPED_STEM else NETHER_ID.CRIMSON_STEM
	local hatId = if isWarped then NETHER_ID.WARPED_WART_BLOCK else NETHER_ID.NETHER_WART_BLOCK
	for dy = 0, h - 1 do
		writeVoxel(buf, lx, baseY + dy, lz, stemId)
	end
	local hatStart = baseY + math.max(2, h - 3)
	for y = hatStart, baseY + h do
		local r = if y == baseY + h then 1 else 2
		for dx = -r, r do
			for dz = -r, r do
				local corner = math.abs(dx) == r and math.abs(dz) == r
				if not (corner and y == baseY + h) then
					local px, pz = lx + dx, lz + dz
					if px >= 0 and px < CHUNK_SIZE and pz >= 0 and pz < CHUNK_SIZE and readVoxel(buf, px, y, pz) == 0 then
						local roll = hash3(px, y, pz, seed + 91)
						if roll < 500 then
							writeVoxel(buf, px, y, pz, NETHER_ID.SHROOMLIGHT)
						else
							writeVoxel(buf, px, y, pz, hatId)
							if not isWarped and y == hatStart and roll > 8400 and readVoxel(buf, px, y - 1, pz) == 0 then
								writeVoxel(buf, px, y - 1, pz, NETHER_ID.WEEPING_VINES)
							end
						end
					end
				end
			end
		end
	end
end

function WorldGen.generateNetherChunk(gen: Generator, cx: number, cz: number, originCX: number?, originCZ: number?): buffer
	local buf = buffer.create(BUFFER_SIZE)
	local baseX = cx * CHUNK_SIZE
	local baseZ = cz * CHUNK_SIZE
	local LAVA_LEVEL = 12
	local fungiSpots: { { lx: number, y: number, lz: number, warped: boolean } } = {}

	for lz = 0, CHUNK_SIZE - 1 do
		local wz = baseZ + lz
		for lx = 0, CHUNK_SIZE - 1 do
			local wx = baseX + lx
			local biome = StructureGen.sampleNetherBiome(gen, wx, wz)
			local detailVal = gen.detailNoise:fractal2D((wx + 1234) * 0.025, (wz + 5678) * 0.025, 3, 0.5, 2.0)
			local ridgeVal = gen.heightNoise:fractal2D((wx - 2222) * 0.022, (wz + 3333) * 0.022, 2, 0.5, 2.0)
			local floorY = math.clamp(math.floor(15 + detailVal * 10), 6, 30)
			local ceilY = math.clamp(math.floor(47 + ridgeVal * 8), 38, 59)

			for y = 0, HEIGHT - 1 do
				local id = NETHER_ID.AIR
				if y == 0 or y == HEIGHT - 1 then
					id = NETHER_ID.BEDROCK
				elseif (y == 1 or y == HEIGHT - 2) and hash3(wx, y, wz, gen.seed) % 2 == 0 then
					id = NETHER_ID.BEDROCK
				elseif y <= floorY then
					local cave = gen.caveNoise:noise(wx * 0.055, y * 0.08, wz * 0.055)
					if y >= 4 and cave > 0.48 then
						id = if y <= LAVA_LEVEL then NETHER_ID.LAVA else NETHER_ID.AIR
					elseif y == floorY and floorY > LAVA_LEVEL then
						if biome == "crimson_forest" then
							id = NETHER_ID.CRIMSON_NYLIUM
						elseif biome == "warped_forest" then
							id = NETHER_ID.WARPED_NYLIUM
						elseif biome == "soul_sand_valley" then
							id = if detailVal > 0 then NETHER_ID.SOUL_SAND else NETHER_ID.SOUL_SOIL
						elseif biome == "basalt_deltas" then
							id = if ridgeVal > 0 then NETHER_ID.BASALT else NETHER_ID.BLACKSTONE
						else
							id = NETHER_ID.NETHERRACK
						end
					elseif y >= floorY - 2 and floorY <= LAVA_LEVEL + 2 then
						if biome == "soul_sand_valley" then
							id = NETHER_ID.SOUL_SAND
						elseif biome == "basalt_deltas" then
							id = NETHER_ID.BLACKSTONE
						else
							local r = hash3(wx, y, wz, gen.seed + 3)
							id = if r < 1800 then NETHER_ID.SOUL_SAND elseif r < 3000 then NETHER_ID.GRAVEL elseif r < 3800 then NETHER_ID.MAGMA_BLOCK else NETHER_ID.NETHERRACK
						end
					else
						local oreRoll = hash3(wx, y, wz, gen.seed + 11)
						if y <= 11 and oreRoll < 35 then
							id = NETHER_ID.ANCIENT_DEBRIS
						elseif oreRoll < 260 then
							id = NETHER_ID.NETHER_QUARTZ_ORE
						elseif oreRoll < 420 then
							id = NETHER_ID.NETHER_GOLD_ORE
						elseif biome == "basalt_deltas" and y > floorY - 4 then
							id = NETHER_ID.BLACKSTONE
						elseif biome == "soul_sand_valley" and y > floorY - 3 then
							id = NETHER_ID.SOUL_SOIL
						else
							id = NETHER_ID.NETHERRACK
						end
					end
				elseif y >= ceilY then
					if biome == "basalt_deltas" and y <= ceilY + 2 then
						id = NETHER_ID.BASALT
					else
						id = NETHER_ID.NETHERRACK
					end
				elseif y <= LAVA_LEVEL then
					id = NETHER_ID.LAVA
				end
				writeVoxel(buf, lx, y, lz, id)
			end

			if biome == "basalt_deltas" or (biome == "soul_sand_valley" and detailVal > 0.35) then
				local colRoll = hash3(wx, 0, wz, gen.seed + 29)
				if colRoll < 240 and floorY > LAVA_LEVEL then
					local colTop = math.min(ceilY - 1, floorY + 3 + (colRoll % 9))
					for py = floorY + 1, colTop do
						writeVoxel(buf, lx, py, lz, if py % 3 == 0 then NETHER_ID.POLISHED_BASALT else NETHER_ID.BASALT)
					end
				end
			end

			local glowRoll = hash3(wx, ceilY, wz, gen.seed + 41)
			if glowRoll < 160 and ceilY - 3 > floorY + 2 then
				local clusterH = 1 + (glowRoll % 3)
				for dy = 1, clusterH do
					writeVoxel(buf, lx, ceilY - dy, lz, NETHER_ID.GLOWSTONE)
				end
			end

			local surf = readVoxel(buf, lx, floorY, lz)
			if floorY > LAVA_LEVEL and floorY + 2 < ceilY and surf ~= 0 then
				local fRoll = hash3(wx, floorY + 1, wz, gen.seed + 53)
				if biome == "crimson_forest" and surf == NETHER_ID.CRIMSON_NYLIUM then
					if fRoll < 65 and lx >= 2 and lx <= 13 and lz >= 2 and lz <= 13 then
						table.insert(fungiSpots, { lx = lx, y = floorY + 1, lz = lz, warped = false })
					elseif fRoll < 320 then
						writeVoxel(buf, lx, floorY + 1, lz, NETHER_ID.CRIMSON_FUNGUS)
					elseif fRoll < 1200 then
						writeVoxel(buf, lx, floorY + 1, lz, NETHER_ID.CRIMSON_ROOTS)
					end
				elseif biome == "warped_forest" and surf == NETHER_ID.WARPED_NYLIUM then
					if fRoll < 65 and lx >= 2 and lx <= 13 and lz >= 2 and lz <= 13 then
						table.insert(fungiSpots, { lx = lx, y = floorY + 1, lz = lz, warped = true })
					elseif fRoll < 320 then
						writeVoxel(buf, lx, floorY + 1, lz, NETHER_ID.WARPED_FUNGUS)
					elseif fRoll < 900 then
						writeVoxel(buf, lx, floorY + 1, lz, NETHER_ID.WARPED_ROOTS)
					elseif fRoll < 1200 then
						local vineH = 1 + (fRoll % 3)
						for dy = 1, vineH do
							if floorY + dy < ceilY then
								writeVoxel(buf, lx, floorY + dy, lz, NETHER_ID.TWISTING_VINES)
							end
						end
					end
				elseif biome == "soul_sand_valley" and surf == NETHER_ID.SOUL_SOIL and fRoll < 150 then
					writeVoxel(buf, lx, floorY + 1, lz, NETHER_ID.SOUL_FIRE)
				elseif biome == "nether_wastes" and surf == NETHER_ID.NETHERRACK and fRoll < 60 then
					writeVoxel(buf, lx, floorY + 1, lz, NETHER_ID.FIRE)
				end
			end
		end
	end

	for _, spot in fungiSpots do
		placeNetherFungus(buf, spot.lx, spot.y, spot.lz, spot.warped, gen.seed)
	end

	StructureGen.applyToChunk(gen.seed, "nether", buf, cx, cz, originCX, originCZ, nil)
	return buf
end

-- ============================================================================
-- End Generation
-- ============================================================================

local END_ID = {
	AIR = 0,
	BEDROCK = 10,
	OBSIDIAN = 1154,
	END_STONE = 1317,
	CHORUS_PLANT = 1572,
	CHORUS_FLOWER = 1573,
}

export type EndPillarSpec = {
	x: number,
	z: number,
	radius: number,
	height: number,
	caged: boolean,
}

local END_PILLAR_SPECS: { EndPillarSpec } = (function()
	local specs: { EndPillarSpec } = {}
	local heights = { 38, 41, 44, 47, 50, 40, 43, 46, 49, 42 }
	local radii = { 2, 2, 3, 2, 3, 2, 2, 3, 2, 2 }
	local ringRadius = 28
	for i = 1, 10 do
		local angle = (i - 1) * (math.pi * 2 / 10)
		table.insert(specs, {
			x = math.round(math.cos(angle) * ringRadius),
			z = math.round(math.sin(angle) * ringRadius),
			radius = radii[i],
			height = heights[i],
			caged = (i == 2 or i == 6),
		})
	end
	return specs
end)()

function WorldGen.getEndPillarSpecs(): { EndPillarSpec }
	return END_PILLAR_SPECS
end

function WorldGen.getEndCrystalsInChunk(
	cx: number,
	cz: number,
	originCX: number?,
	originCZ: number?
): { { bx: number, by: number, bz: number } }
	local oX = (originCX or 0) * CHUNK_SIZE
	local oZ = (originCZ or 0) * CHUNK_SIZE
	local minX, maxX = cx * CHUNK_SIZE, cx * CHUNK_SIZE + CHUNK_SIZE - 1
	local minZ, maxZ = cz * CHUNK_SIZE, cz * CHUNK_SIZE + CHUNK_SIZE - 1
	local out: { { bx: number, by: number, bz: number } } = {}
	for _, spec in END_PILLAR_SPECS do
		local px = oX + spec.x
		local pz = oZ + spec.z
		if px >= minX and px <= maxX and pz >= minZ and pz <= maxZ then
			table.insert(out, { bx = px, by = spec.height + 1, bz = pz })
		end
	end
	return out
end

function WorldGen.generateEndChunk(gen: Generator, cx: number, cz: number, originCX: number?, originCZ: number?): buffer
	local buf = buffer.create(BUFFER_SIZE)
	local baseX = cx * CHUNK_SIZE
	local baseZ = cz * CHUNK_SIZE
	local oX = (originCX or 0) * CHUNK_SIZE
	local oZ = (originCZ or 0) * CHUNK_SIZE

	for lz = 0, CHUNK_SIZE - 1 do
		local wz = baseZ + lz
		local dzO = wz - oZ
		for lx = 0, CHUNK_SIZE - 1 do
			local wx = baseX + lx
			local dxO = wx - oX
			local dist = math.sqrt(dxO * dxO + dzO * dzO)

			if dist <= 58 then
				local n = gen.detailNoise:fractal2D((wx + 512) * 0.035, (wz - 512) * 0.035, 3, 0.5, 2.0)
				local norm = dist / 58
				local topY = math.clamp(math.floor(31 - norm * norm * 5 + n * 3.5), 22, 36)
				local botY = math.clamp(math.floor(11 + norm * norm * 16 + n * 2.5), 8, topY)
				for y = botY, topY do
					writeVoxel(buf, lx, y, lz, END_ID.END_STONE)
				end
				if dist <= 3.2 then
					if dist <= 2.2 then
						writeVoxel(buf, lx, 31, lz, END_ID.BEDROCK)
					end
					if dist < 0.8 then
						for py = 32, 34 do
							writeVoxel(buf, lx, py, lz, END_ID.BEDROCK)
						end
					elseif dist >= 2.2 then
						writeVoxel(buf, lx, 32, lz, END_ID.BEDROCK)
					end
				end
			elseif dist >= 96 then
				local islandVal = gen.biomeNoise:fractal2D((wx + 7777) * 0.025, (wz - 7777) * 0.025, 3, 0.5, 2.0)
				if islandVal > 0.14 then
					local n = gen.detailNoise:fractal2D((wx - 3000) * 0.06, (wz + 3000) * 0.06, 2, 0.5, 2.0)
					local strength = math.min(1, (islandVal - 0.14) * 3.2)
					local midY = 28 + math.floor(n * 4)
					local halfThick = math.max(1, math.floor(strength * 8))
					local topY = math.min(HEIGHT - 12, midY + halfThick)
					local botY = math.max(6, midY - halfThick)
					for y = botY, topY do
						writeVoxel(buf, lx, y, lz, END_ID.END_STONE)
					end
					local chorusRoll = hash3(wx, topY, wz, gen.seed + 71)
					if chorusRoll < 65 and strength > 0.35 then
						local ch = 3 + (chorusRoll % 5)
						for dy = 1, ch do
							local cy = topY + dy
							if cy < HEIGHT - 2 then
								writeVoxel(buf, lx, cy, lz, if dy == ch then END_ID.CHORUS_FLOWER else END_ID.CHORUS_PLANT)
							end
						end
					end
				end
			end
		end
	end

	for _, spec in END_PILLAR_SPECS do
		local px = oX + spec.x
		local pz = oZ + spec.z
		if math.abs(px - (baseX + 7.5)) <= spec.radius + 9 and math.abs(pz - (baseZ + 7.5)) <= spec.radius + 9 then
			for lz = 0, CHUNK_SIZE - 1 do
				local dz = (baseZ + lz) - pz
				for lx = 0, CHUNK_SIZE - 1 do
					local dx = (baseX + lx) - px
					if dx * dx + dz * dz <= spec.radius * spec.radius then
						for y = 14, spec.height - 1 do
							writeVoxel(buf, lx, y, lz, END_ID.OBSIDIAN)
						end
						if dx == 0 and dz == 0 then
							writeVoxel(buf, lx, spec.height, lz, END_ID.BEDROCK)
						else
							writeVoxel(buf, lx, spec.height, lz, END_ID.OBSIDIAN)
						end
					end
				end
			end
		end
	end

	StructureGen.applyToChunk(gen.seed, "end", buf, cx, cz, originCX, originCZ, nil)
	return buf
end

return WorldGen
