--!strict
-- Authoritative world physics: falling blocks, redstone network & pistons/containers,
-- crop/random ticks, copper weathering/waxing, waterlogging, and weather/lightning.

local WorldPhysicsService = {}

export type BlockMeta = { [string]: any }
export type ItemStack = {
	itemId: number,
	count: number,
	durability: number?,
	potionId: string?,
}
export type WeatherState = "clear" | "rain" | "thunder"

export type PhysicsDeps = {
	getBlock: (bx: number, by: number, bz: number) -> number,
	setBlock: (bx: number, by: number, bz: number, id: number, meta: BlockMeta?) -> (),
	getMeta: (bx: number, by: number, bz: number) -> BlockMeta?,
	setMeta: (bx: number, by: number, bz: number, meta: BlockMeta?) -> (),
	syncVisual: ((bx: number, by: number, bz: number) -> ())?,
	getBlockInfo: ((id: number) -> { name: string, solid: boolean, transparent: boolean, fluid: boolean?, light: number?, dropItemId: number?, dropCount: number? }?)?,
	getDayTime: (() -> number)?,
	spawnDrop: ((bx: number, by: number, bz: number, itemId: number, count: number, dur: number?, pot: string?) -> ())?,
	damageEntitiesAt: ((bx: number, by: number, bz: number, radiusBlocks: number, damage: number, cause: string) -> boolean)?,
	countEntitiesAt: ((bx: number, by: number, bz: number) -> number)?,
	playEffect: ((kind: string, bx: number, by: number, bz: number, extra: any?) -> ())?,
	igniteTnt: ((bx: number, by: number, bz: number) -> ())?,
	extinguishFireNear: ((bx: number, by: number, bz: number, radiusBlocks: number) -> ())?,
	placeFireAt: ((bx: number, by: number, bz: number) -> boolean)?,
	isFireAt: ((bx: number, by: number, bz: number) -> boolean)?,
	getChestSlots: ((bx: number, by: number, bz: number) -> { [number]: ItemStack }?)?,
	getFurnaceState: ((bx: number, by: number, bz: number) -> { input: ItemStack?, fuel: ItemStack?, output: ItemStack? }?)?,
	syncFurnaceAt: ((bx: number, by: number, bz: number) -> ())?,
	syncChestAt: ((bx: number, by: number, bz: number) -> ())?,
	getFluidLevel: ((bx: number, by: number, bz: number) -> number)?,
	setFluidBlock: ((bx: number, by: number, bz: number, id: number, level: number) -> ())?,
	scheduleFluidNeighbors: ((bx: number, by: number, bz: number) -> ())?,
	sampleLoadedChunks: (() -> { { cx: number, cz: number } })?,
	isUltraWarm: ((bx: number, bz: number) -> boolean)?,
	onWeatherChanged: ((state: WeatherState, rainLevel: number, thunderLevel: number) -> ())?,
	createFallingVisual: ((id: number, bx: number, by: number, bz: number) -> any)?,
	updateFallingVisual: ((handle: any, x: number, y: number, z: number) -> ())?,
	destroyFallingVisual: ((handle: any) -> ())?,
	maxHeight: number?,
	isDetectorRailActive: ((bx: number, by: number, bz: number) -> boolean)?,
	rng: (() -> number)?,
}

local ID = {
	AIR = 0,
	STONE = 1,
	GRASS_BLOCK = 2,
	DIRT = 3,
	COBBLESTONE = 5,
	OAK_LOG = 6,
	SAND = 8,
	GRAVEL = 9,
	BEDROCK = 10,
	FURNACE = 16,
	WATER = 18,
	COARSE_DIRT = 1006,
	PODZOL = 1007,
	LAVA = 1025,
	RED_SAND = 1027,
	JUNGLE_LOG = 1036,
	DISPENSER = 1083,
	NOTE_BLOCK = 1086,
	STICKY_PISTON = 1105,
	PISTON = 1112,
	PISTON_HEAD = 1113,
	MOVING_PISTON = 1130,
	TNT = 1150,
	OBSIDIAN = 1154,
	WALL_TORCH = 1155,
	FIRE = 1156,
	SOUL_FIRE = 1157,
	CHEST = 1160,
	REDSTONE_WIRE = 1161,
	WHEAT = 1164,
	FARMLAND = 1165,
	OAK_DOOR = 1175,
	LEVER = 1210,
	IRON_DOOR = 1212,
	REDSTONE_TORCH = 1224,
	REDSTONE_WALL_TORCH = 1225,
	SNOW = 1227,
	ICE = 1228,
	SNOW_BLOCK = 1229,
	CACTUS = 1230,
	SUGAR_CANE = 1232,
	SOUL_SAND = 1236,
	GLOWSTONE = 1242,
	REPEATER = 1247,
	OAK_TRAPDOOR = 1264,
	PUMPKIN = 1291,
	MELON = 1292,
	ATTACHED_PUMPKIN_STEM = 1293,
	ATTACHED_MELON_STEM = 1294,
	PUMPKIN_STEM = 1295,
	MELON_STEM = 1296,
	VINE = 1297,
	OAK_FENCE_GATE = 1299,
	MYCELIUM = 1303,
	NETHER_WART = 1308,
	DRAGON_EGG = 1318,
	REDSTONE_LAMP = 1319,
	COCOA = 1320,
	CARROTS = 1363,
	POTATOES = 1364,
	ANVIL = 1388,
	CHIPPED_ANVIL = 1389,
	DAMAGED_ANVIL = 1390,
	TRAPPED_CHEST = 1391,
	COMPARATOR = 1394,
	DAYLIGHT_DETECTOR = 1395,
	REDSTONE_BLOCK = 1396,
	HOPPER = 1398,
	DETECTOR_RAIL = 1104,
	DROPPER = 1404,
	SLIME_BLOCK = 1443,
	IRON_TRAPDOOR = 1446,
	BEETROOTS = 1581,
	FROSTED_ICE = 1586,
	MAGMA_BLOCK = 1587,
	OBSERVER = 1592,
	KELP = 1658,
	KELP_PLANT = 1659,
	BAMBOO_SAPLING = 1706,
	BAMBOO = 1707,
	BARREL = 1754,
	SMOKER = 1755,
	BLAST_FURNACE = 1756,
	BELL = 1763,
	SWEET_BERRY_BUSH = 1768,
	SHROOMLIGHT = 1784,
	TARGET = 1815,
	HONEY_BLOCK = 1818,
	CRYING_OBSIDIAN = 1822,
	LIGHTNING_ROD = 1986,
	POINTED_DRIPSTONE = 1987,
	DRIPSTONE_BLOCK = 1988,
	MOSS_BLOCK = 1996,
	ROOTED_DIRT = 2001,
	MUD = 2002,
}
WorldPhysicsService.ID = ID

local ITEM_ID = {
	BUCKET = 3078,
	WATER_BUCKET = 3079,
	LAVA_BUCKET = 3080,
	BONE_MEAL = 3126,
	FLINT_AND_STEEL = 3031,
	SWEET_BERRIES = 1768,
	MELON_SEEDS = 3365,
	PUMPKIN_SEEDS = 3364,
	WHEAT_SEEDS = 1164,
	CARROT = 1363,
	POTATO = 1364,
	BEETROOT_SEEDS = 1581,
	COCOA_BEANS = 1320,
	NETHER_WART = 1308,
	HONEYCOMB = 3314,
}

local CONCRETE_POWDER_TO_SOLID: { [number]: number } = {
	[1642] = 1626, [1643] = 1627, [1644] = 1628, [1645] = 1629,
	[1646] = 1630, [1647] = 1631, [1648] = 1632, [1649] = 1633,
	[1650] = 1634, [1651] = 1635, [1652] = 1636, [1653] = 1637,
	[1654] = 1638, [1655] = 1639, [1656] = 1640, [1657] = 1641,
}

local BUTTON_IDS: { [number]: boolean } = {
	[1226] = true, [1365] = true, [1366] = true, [1367] = true, [1368] = true,
	[1369] = true, [1370] = true, [1371] = true, [1372] = true, [1373] = true,
	[1804] = true, [1805] = true, [1844] = true,
}

local STONE_BUTTON_IDS: { [number]: boolean } = {
	[1226] = true, [1844] = true,
}

local PLATE_IDS: { [number]: boolean } = {
	[1211] = true, [1213] = true, [1214] = true, [1215] = true, [1216] = true,
	[1217] = true, [1218] = true, [1219] = true, [1220] = true, [1221] = true,
	[1392] = true, [1393] = true, [1794] = true, [1795] = true, [1843] = true,
}

local DOOR_IDS: { [number]: boolean } = {
	[1175] = true, [1212] = true, [1563] = true, [1564] = true, [1565] = true,
	[1566] = true, [1567] = true, [1568] = true, [1569] = true, [1570] = true,
	[1806] = true, [1807] = true, [1954] = true, [1955] = true, [1956] = true,
	[1957] = true, [1958] = true, [1959] = true, [1960] = true, [1961] = true,
}

local TRAPDOOR_IDS: { [number]: boolean } = {
	[1264] = true, [1265] = true, [1266] = true, [1267] = true, [1268] = true,
	[1269] = true, [1270] = true, [1271] = true, [1272] = true, [1446] = true,
	[1798] = true, [1799] = true, [1962] = true, [1963] = true, [1964] = true,
	[1965] = true, [1966] = true, [1967] = true, [1968] = true, [1969] = true,
}

local GATE_IDS: { [number]: boolean } = {
	[1299] = true, [1547] = true, [1548] = true, [1549] = true, [1550] = true,
	[1551] = true, [1552] = true, [1553] = true, [1554] = true, [1800] = true,
	[1801] = true,
}

local IRON_ONLY_OPENABLES: { [number]: boolean } = {
	[1212] = true, -- iron_door
	[1446] = true, -- iron_trapdoor
}

local COPPER_OX_CHAINS: { { number } } = {
	{ 1912, 1913, 1914, 1915 }, -- copper_block
	{ 1921, 1920, 1919, 1918 }, -- cut_copper
	{ 1925, 1924, 1923, 1922 }, -- chiseled_copper
	{ 1933, 1932, 1931, 1930 }, -- cut_copper_stairs
	{ 1937, 1936, 1935, 1934 }, -- cut_copper_slab
	{ 1954, 1955, 1957, 1956 }, -- copper_door
	{ 1962, 1963, 1965, 1964 }, -- copper_trapdoor
	{ 1970, 1971, 1972, 1973 }, -- copper_grate
	{ 1978, 1979, 1980, 1981 }, -- copper_bulb
}

local COPPER_WAXED_CHAINS: { { number } } = {
	{ 1938, 1940, 1939, 1941 },
	{ 1945, 1944, 1943, 1942 },
	{ 1929, 1928, 1927, 1926 },
	{ 1949, 1948, 1947, 1946 },
	{ 1953, 1952, 1951, 1950 },
	{ 1958, 1959, 1961, 1960 },
	{ 1966, 1967, 1969, 1968 },
	{ 1974, 1975, 1976, 1977 },
	{ 1982, 1983, 1984, 1985 },
}

local COPPER_NEXT: { [number]: number } = {}
local COPPER_PREV: { [number]: number } = {}
local COPPER_STAGE: { [number]: number } = {}
local COPPER_TO_WAXED: { [number]: number } = {}
local WAXED_TO_COPPER: { [number]: number } = {}
local COPPER_BULB_IDS: { [number]: boolean } = {}

for chainIdx, chain in COPPER_OX_CHAINS do
	local waxedChain = COPPER_WAXED_CHAINS[chainIdx]
	for stage = 1, 4 do
		local uid = chain[stage]
		local wid = waxedChain[stage]
		COPPER_STAGE[uid] = stage - 1
		if stage < 4 then
			COPPER_NEXT[uid] = chain[stage + 1]
		end
		if stage > 1 then
			COPPER_PREV[uid] = chain[stage - 1]
		end
		COPPER_TO_WAXED[uid] = wid
		WAXED_TO_COPPER[wid] = uid
		if chainIdx == 9 then
			COPPER_BULB_IDS[uid] = true
			COPPER_BULB_IDS[wid] = true
		end
	end
end

local DIR_VEC: { [string]: { dx: number, dy: number, dz: number } } = {
	north = { dx = 0, dy = 0, dz = -1 },
	south = { dx = 0, dy = 0, dz = 1 },
	east = { dx = 1, dy = 0, dz = 0 },
	west = { dx = -1, dy = 0, dz = 0 },
	up = { dx = 0, dy = 1, dz = 0 },
	down = { dx = 0, dy = -1, dz = 0 },
}

local OPPOSITE_DIR: { [string]: string } = {
	north = "south",
	south = "north",
	east = "west",
	west = "east",
	up = "down",
	down = "up",
}

local ALL_DIRS = { "north", "south", "east", "west", "up", "down" }
local HORIZ_DIRS = { "north", "south", "east", "west" }

type Coord = { bx: number, by: number, bz: number }

type FallingEntity = {
	id: number,
	meta: BlockMeta?,
	bx: number,
	bz: number,
	startY: number,
	y: number,
	vy: number,
	ticks: number,
	visual: any?,
}

type TorchToggleRecord = { key: string, tick: number }

local deps: PhysicsDeps = nil :: any
local activeFalling: { FallingEntity } = {}
local redstoneCoords: { [string]: Coord } = {}
local dirtyRedstone: { [string]: Coord } = {}
local randomTickCoords: { [string]: Coord } = {}
local scheduledTasks: { [string]: { kind: string, bx: number, by: number, bz: number, dueTick: number, phase: string? } } = {}
local pulseTimers: { [string]: { bx: number, by: number, bz: number, expireTick: number } } = {}
local hopperCooldowns: { [string]: number } = {}
local containerSlots: { [string]: { [number]: ItemStack } } = {}
local torchToggles: { [string]: { number } } = {}
local torchBurnoutUntil: { [string]: number } = {}
local prevBulbPowered: { [string]: boolean } = {}
local prevTriggerPowered: { [string]: boolean } = {}
local prevDoorPowered: { [string]: boolean } = {}

local serverTick = 0
local suppressChangeHooks = false

local weatherState: WeatherState = "clear"
local weatherTimer = 18000
local thunderTimer = 12000
local rainLevel = 0.0
local thunderLevel = 0.0

local function coordKey(bx: number, by: number, bz: number): string
	return tostring(bx) .. "," .. tostring(by) .. "," .. tostring(bz)
end

local function randFloat(): number
	if deps and deps.rng then
		return deps.rng()
	end
	return math.random()
end

local function randInt(minVal: number, maxVal: number): number
	if maxVal <= minVal then
		return minVal
	end
	return minVal + math.floor(randFloat() * (maxVal - minVal + 0.999999))
end

local function maxHeight(): number
	return (deps and deps.maxHeight) or 64
end

local function cloneMeta(meta: BlockMeta?): BlockMeta?
	return if meta then table.clone(meta) else nil
end

local function getBlock(bx: number, by: number, bz: number): number
	return deps.getBlock(bx, by, bz)
end

local function getMeta(bx: number, by: number, bz: number): BlockMeta?
	return deps.getMeta(bx, by, bz)
end

local function setBlockRaw(bx: number, by: number, bz: number, id: number, meta: BlockMeta?)
	deps.setBlock(bx, by, bz, id, meta)
end

local function setMetaAndSync(bx: number, by: number, bz: number, meta: BlockMeta?)
	deps.setMeta(bx, by, bz, meta)
	if deps.syncVisual then
		deps.syncVisual(bx, by, bz)
	end
end

local function getInfo(id: number)
	return if deps.getBlockInfo then deps.getBlockInfo(id) else nil
end

local function isSolidBlock(id: number): boolean
	if id == ID.AIR or id == ID.WATER or id == ID.LAVA or id == ID.FIRE or id == ID.SOUL_FIRE then
		return false
	end
	local info = getInfo(id)
	if info then
		return info.solid == true
	end
	return true
end

local function isOpaqueConductor(id: number): boolean
	if id == ID.AIR or id == ID.WATER or id == ID.LAVA or id == ID.REDSTONE_BLOCK or id == ID.GLOWSTONE
		or id == ID.PISTON or id == ID.STICKY_PISTON or id == ID.PISTON_HEAD or id == ID.OBSERVER
		or id == ID.ICE or id == ID.FROSTED_ICE or id == ID.SLIME_BLOCK or id == ID.HONEY_BLOCK
		or id == ID.DAYLIGHT_DETECTOR or id == ID.REDSTONE_LAMP or id == ID.HOPPER
	then
		return false
	end
	local info = getInfo(id)
	if info then
		return info.solid == true and info.transparent ~= true
	end
	return true
end

local function isWaterAt(bx: number, by: number, bz: number): boolean
	local id = getBlock(bx, by, bz)
	if id == ID.WATER then
		return true
	end
	local m = getMeta(bx, by, bz)
	return m ~= nil and m.waterlogged == true
end

local function isFluidAt(id: number): boolean
	return id == ID.WATER or id == ID.LAVA
end

local function isReplaceableAt(id: number): boolean
	if id == ID.AIR or id == ID.WATER or id == ID.LAVA or id == ID.FIRE or id == ID.SOUL_FIRE or id == ID.SNOW or id == 1107 or id == 1108 then
		return true
	end
	return false
end

local function isSoilDirt(id: number): boolean
	return id == ID.DIRT or id == ID.GRASS_BLOCK or id == ID.PODZOL or id == ID.COARSE_DIRT or id == ID.ROOTED_DIRT or id == ID.MOSS_BLOCK or id == ID.MUD
end

function WorldPhysicsService.isWaterlogged(bx: number, by: number, bz: number): boolean
	local m = getMeta(bx, by, bz)
	return m ~= nil and m.waterlogged == true
end

function WorldPhysicsService.isWaterOrWaterlogged(bx: number, by: number, bz: number): boolean
	return isWaterAt(bx, by, bz)
end

local function isWaterloggableId(id: number): boolean
	if id == ID.AIR or id == ID.WATER or id == ID.LAVA then
		return false
	end
	if DOOR_IDS[id] or TRAPDOOR_IDS[id] or GATE_IDS[id] or id == ID.CHEST or id == ID.TRAPPED_CHEST
		or id == ID.HOPPER or id == ID.POINTED_DRIPSTONE or id == ID.LIGHTNING_ROD or id == 1041
	then
		return true
	end
	local info = getInfo(id)
	if info then
		local nm = info.name
		if string.find(nm, "_slab$") or string.find(nm, "_stairs$") or string.find(nm, "_fence$")
			or string.find(nm, "_wall$") or string.find(nm, "_grate$") or string.find(nm, "leaves$")
			or nm == "ladder" or nm == "scaffolding" or nm == "rail" or nm == "powered_rail"
			or nm == "detector_rail" or nm == "activator_rail" or nm == "iron_bars" or nm == "lantern"
			or nm == "soul_lantern" or nm == "chain" or nm == "kelp" or nm == "kelp_plant"
		then
			return true
		end
	end
	return false
end

function WorldPhysicsService.setWaterlogged(bx: number, by: number, bz: number, val: boolean): boolean
	local id = getBlock(bx, by, bz)
	if not isWaterloggableId(id) then
		return false
	end
	local m = cloneMeta(getMeta(bx, by, bz)) or {}
	local cur = m.waterlogged == true
	if cur == val then
		return false
	end
	m.waterlogged = if val then true else nil
	setMetaAndSync(bx, by, bz, m)
	if val and deps.extinguishFireNear then
		deps.extinguishFireNear(bx, by, bz, 1)
	end
	if deps.scheduleFluidNeighbors then
		deps.scheduleFluidNeighbors(bx, by, bz)
	end
	WorldPhysicsService.onBlockChanged(bx, by, bz, id, id)
	return true
end

--======================================================================
-- A) FALLING BLOCKS
--======================================================================

function WorldPhysicsService.isFallingBlock(id: number): boolean
	return id == ID.SAND
		or id == ID.RED_SAND
		or id == ID.GRAVEL
		or id == ID.ANVIL
		or id == ID.CHIPPED_ANVIL
		or id == ID.DAMAGED_ANVIL
		or id == ID.DRAGON_EGG
		or id == ID.POINTED_DRIPSTONE
		or CONCRETE_POWDER_TO_SOLID[id] ~= nil
end

function WorldPhysicsService.getConcreteForPowder(id: number): number?
	return CONCRETE_POWDER_TO_SOLID[id]
end

local function touchesWaterForConcrete(bx: number, by: number, bz: number): boolean
	if isWaterAt(bx, by, bz) then
		return true
	end
	for _, d in { "north", "south", "east", "west", "up" } do
		local v = DIR_VEC[d]
		if isWaterAt(bx + v.dx, by + v.dy, bz + v.dz) then
			return true
		end
	end
	return false
end

local function trySolidifyConcrete(bx: number, by: number, bz: number, id: number): boolean
	local solidConcrete = CONCRETE_POWDER_TO_SOLID[id]
	if solidConcrete and touchesWaterForConcrete(bx, by, bz) then
		setBlockRaw(bx, by, bz, solidConcrete, nil)
		return true
	end
	return false
end

local function isDripstoneSupported(bx: number, by: number, bz: number): boolean
	local m = getMeta(bx, by, bz)
	local dir = if m and m.verticalDir == "up" then 1 else -1
	-- Stalactite (pointing down) hangs from block above; stalagmite sits on block below.
	local supY = if dir == -1 then by + 1 else by - 1
	local supId = getBlock(bx, supY, bz)
	return supId == ID.POINTED_DRIPSTONE or isSolidBlock(supId)
end

local function spawnFallingBlockEntity(bx: number, by: number, bz: number, id: number, meta: BlockMeta?)
	local visual = if deps.createFallingVisual then deps.createFallingVisual(id, bx, by, bz) else nil
	setBlockRaw(bx, by, bz, ID.AIR, nil)
	table.insert(activeFalling, {
		id = id,
		meta = cloneMeta(meta),
		bx = bx,
		bz = bz,
		startY = by,
		y = by,
		vy = 0,
		ticks = 0,
		visual = visual,
	})
end

local function checkFallingColumnAt(bx: number, startY: number, bz: number)
	local mh = maxHeight()
	for cy = math.max(1, startY), mh - 1 do
		local bid = getBlock(bx, cy, bz)
		if WorldPhysicsService.isFallingBlock(bid) then
			if CONCRETE_POWDER_TO_SOLID[bid] and trySolidifyConcrete(bx, cy, bz, bid) then
				continue
			end
			if bid == ID.POINTED_DRIPSTONE then
				if isDripstoneSupported(bx, cy, bz) then
					break
				end
				spawnFallingBlockEntity(bx, cy, bz, bid, getMeta(bx, cy, bz))
			else
				local below = if cy > 1 then getBlock(bx, cy - 1, bz) else ID.BEDROCK
				if cy > 1 and isReplaceableAt(below) then
					spawnFallingBlockEntity(bx, cy, bz, bid, getMeta(bx, cy, bz))
				else
					break
				end
			end
		else
			break
		end
	end
end

function WorldPhysicsService.getActiveFallingCount(): number
	return #activeFalling
end

function WorldPhysicsService.tickFallingBlocks()
	if #activeFalling == 0 then
		return
	end
	local i = 1
	while i <= #activeFalling do
		local ent = activeFalling[i]
		ent.ticks += 1
		ent.vy = (ent.vy - 0.04) * 0.98
		ent.y += ent.vy

		local curCellY = math.floor(ent.y)
		local concreteId = CONCRETE_POWDER_TO_SOLID[ent.id]
		local hitWaterDuringFall = concreteId ~= nil and curCellY >= 1 and isWaterAt(ent.bx, curCellY, ent.bz)
		local hitBottom = ent.y <= 1.0
		local belowCellY = math.floor(ent.y - 0.05)
		local hitSolidBelow = belowCellY < 1 or (not isReplaceableAt(getBlock(ent.bx, belowCellY, ent.bz)))

		if hitWaterDuringFall or hitBottom or hitSolidBelow then
			local landY = if hitWaterDuringFall then math.max(1, curCellY) elseif hitBottom then 1 else math.max(1, belowCellY + 1)
			local fallDist = math.max(0, ent.startY - landY)
			local placeId = ent.id
			local placeMeta = ent.meta
			local destroyed = false

			if hitWaterDuringFall and concreteId then
				placeId = concreteId
				placeMeta = nil
			elseif placeId == ID.ANVIL or placeId == ID.CHIPPED_ANVIL or placeId == ID.DAMAGED_ANVIL then
				if fallDist > 1 then
					local dmg = math.min(40, math.floor(math.ceil(fallDist - 1) * 2))
					local damageFn = deps.damageEntitiesAt
					if dmg > 0 and damageFn then
						damageFn(ent.bx, landY, ent.bz, 1.2, dmg, "Anvil")
					end
					if randFloat() < 0.05 + math.ceil(fallDist - 1) * 0.05 then
						if placeId == ID.ANVIL then
							placeId = ID.CHIPPED_ANVIL
						elseif placeId == ID.CHIPPED_ANVIL then
							placeId = ID.DAMAGED_ANVIL
						else
							destroyed = true
						end
					end
				end
				local playFx = deps.playEffect
				if playFx then
					playFx(if destroyed then "AnvilDestroy" else "AnvilLand", ent.bx, landY, ent.bz, nil)
				end
			elseif placeId == ID.POINTED_DRIPSTONE then
				if fallDist > 1 then
					local dmg = math.min(40, math.floor(math.ceil(fallDist - 1) * 2))
					local damageFn = deps.damageEntitiesAt
					if dmg > 0 and damageFn then
						damageFn(ent.bx, landY, ent.bz, 1.0, dmg, "Stalactite")
					end
				end
				destroyed = true
				local spawnDropFn = deps.spawnDrop
				if spawnDropFn then
					spawnDropFn(ent.bx, landY, ent.bz, ID.POINTED_DRIPSTONE, 1)
				end
			end

			if not destroyed then
				local occupyId = getBlock(ent.bx, landY, ent.bz)
				if isReplaceableAt(occupyId) then
					if concreteId and touchesWaterForConcrete(ent.bx, landY, ent.bz) then
						placeId = concreteId
						placeMeta = nil
					end
					setBlockRaw(ent.bx, landY, ent.bz, placeId, placeMeta)
				else
					local spawnDropFn = deps.spawnDrop
					if spawnDropFn then
						local info = getInfo(placeId)
						spawnDropFn(ent.bx, landY, ent.bz, (info and info.dropItemId) or placeId, 1)
					end
				end
			end

			local destroyVis = deps.destroyFallingVisual
			if ent.visual and destroyVis then
				destroyVis(ent.visual)
			end
			table.remove(activeFalling, i)
		elseif ent.ticks > 600 or ent.y < 0 then
			local destroyVis = deps.destroyFallingVisual
			if ent.visual and destroyVis then
				destroyVis(ent.visual)
			end
			table.remove(activeFalling, i)
		else
			local updateVis = deps.updateFallingVisual
			if ent.visual and updateVis then
				updateVis(ent.visual, ent.bx, ent.y, ent.bz)
			end
			i += 1
		end
	end
end

--======================================================================
-- B) REDSTONE & ACTIVE MECHANICS
--======================================================================

local function isRedstoneBlock(id: number): boolean
	return id == ID.REDSTONE_WIRE
		or id == ID.REDSTONE_TORCH
		or id == ID.REDSTONE_WALL_TORCH
		or id == ID.REDSTONE_BLOCK
		or id == ID.LEVER
		or BUTTON_IDS[id] == true
		or PLATE_IDS[id] == true
		or id == ID.REPEATER
		or id == ID.COMPARATOR
		or id == ID.OBSERVER
		or id == ID.DAYLIGHT_DETECTOR
		or id == ID.REDSTONE_LAMP
		or COPPER_BULB_IDS[id] == true
		or id == ID.TARGET
		or id == ID.NOTE_BLOCK
		or id == ID.BELL
		or id == ID.PISTON
		or id == ID.STICKY_PISTON
		or id == ID.DISPENSER
		or id == ID.DROPPER
		or id == ID.HOPPER
		or DOOR_IDS[id] == true
		or TRAPDOOR_IDS[id] == true
		or GATE_IDS[id] == true
		or id == ID.TNT
		or id == ID.LIGHTNING_ROD
end

local function markRedstoneDirtyArea(bx: number, by: number, bz: number)
	dirtyRedstone[coordKey(bx, by, bz)] = { bx = bx, by = by, bz = bz }
	for _, dir in ALL_DIRS do
		local v = DIR_VEC[dir]
		local nx, ny, nz = bx + v.dx, by + v.dy, bz + v.dz
		if ny >= 1 and ny < maxHeight() then
			dirtyRedstone[coordKey(nx, ny, nz)] = { bx = nx, by = ny, bz = nz }
			if isOpaqueConductor(getBlock(nx, ny, nz)) then
				for _, sdir in ALL_DIRS do
					local sv = DIR_VEC[sdir]
					local sx, sy, sz = nx + sv.dx, ny + sv.dy, nz + sv.dz
					if sy >= 1 and sy < maxHeight() then
						dirtyRedstone[coordKey(sx, sy, sz)] = { bx = sx, by = sy, bz = sz }
					end
				end
			end
		end
	end
end

local function getFacing(bx: number, by: number, bz: number, defaultFacing: string): string
	local m = getMeta(bx, by, bz)
	if m and type(m.facing) == "string" and DIR_VEC[m.facing] then
		return m.facing
	end
	return defaultFacing
end

-- Returns weak/direct power emitted FROM block (bx,by,bz) TOWARD a neighbor offset along dirToNeighbor.
local function getComponentSignalTo(bx: number, by: number, bz: number, dirToNeighbor: string, includeWire: boolean): number
	local id = getBlock(bx, by, bz)
	local m = getMeta(bx, by, bz)
	if id == ID.REDSTONE_BLOCK then
		return 15
	elseif id == ID.REDSTONE_TORCH or id == ID.REDSTONE_WALL_TORCH then
		if m and m.lit == false then
			return 0
		end
		return if dirToNeighbor == "down" then 0 else 15
	elseif id == ID.LEVER or BUTTON_IDS[id] or PLATE_IDS[id] or id == ID.TARGET or id == ID.LIGHTNING_ROD then
		if m and m.powered then
			return m.power or 15
		end
		return 0
	elseif id == ID.DAYLIGHT_DETECTOR then
		return (m and m.power) or 0
	elseif id == ID.OBSERVER then
		local f = getFacing(bx, by, bz, "north")
		if m and m.powered and dirToNeighbor == OPPOSITE_DIR[f] then
			return 15
		end
		return 0
	elseif id == ID.REPEATER then
		local f = getFacing(bx, by, bz, "north")
		if m and m.powered and dirToNeighbor == f then
			return 15
		end
		return 0
	elseif id == ID.COMPARATOR then
		local f = getFacing(bx, by, bz, "north")
		if dirToNeighbor == f then
			return (m and m.power) or 0
		end
		return 0
	elseif id == ID.DETECTOR_RAIL then
		if dirToNeighbor == "up" then
			return 0
		end
		local active = (deps.isDetectorRailActive and deps.isDetectorRailActive(bx, by, bz)) or (m ~= nil and m.powered == true)
		return if active then 15 else 0
	elseif includeWire and id == ID.REDSTONE_WIRE then
		return (m and m.power) or 0
	end
	return 0
end

-- Returns strong power emitted INTO an opaque block from its neighbors (excludes dust soft-powering).
local function getStrongPowerFromSources(bx: number, by: number, bz: number): number
	if not isOpaqueConductor(getBlock(bx, by, bz)) then
		return 0
	end
	local best = 0
	for _, dir in ALL_DIRS do
		local v = DIR_VEC[dir]
		local sx, sy, sz = bx + v.dx, by + v.dy, bz + v.dz
		local sig = getComponentSignalTo(sx, sy, sz, OPPOSITE_DIR[dir], false)
		local sid = getBlock(sx, sy, sz)
		-- Only diodes, torches below, detector rails above, attached levers/buttons/plates strongly power conductors.
		if sig > 0 then
			if sid == ID.REPEATER or sid == ID.COMPARATOR or sid == ID.OBSERVER
				or ((sid == ID.REDSTONE_TORCH or sid == ID.REDSTONE_WALL_TORCH) and dir == "down")
				or (sid == ID.DETECTOR_RAIL and dir == "up")
				or sid == ID.LEVER or BUTTON_IDS[sid] or PLATE_IDS[sid] or sid == ID.TARGET or sid == ID.LIGHTNING_ROD
			then
				if sig > best then
					best = sig
				end
			end
		end
	end
	return best
end

function WorldPhysicsService.getSignalAt(bx: number, by: number, bz: number): number
	local best = 0
	for _, dir in ALL_DIRS do
		local v = DIR_VEC[dir]
		local nx, ny, nz = bx + v.dx, by + v.dy, bz + v.dz
		if ny >= 1 and ny < maxHeight() then
			local direct = getComponentSignalTo(nx, ny, nz, OPPOSITE_DIR[dir], true)
			if direct > best then
				best = direct
			end
			local strong = getStrongPowerFromSources(nx, ny, nz)
			if strong > best then
				best = strong
			end
		end
	end
	return best
end

local function getSignalIgnoringDir(bx: number, by: number, bz: number, ignoredDir: string): number
	local best = 0
	for _, dir in ALL_DIRS do
		if dir ~= ignoredDir then
			local v = DIR_VEC[dir]
			local nx, ny, nz = bx + v.dx, by + v.dy, bz + v.dz
			if ny >= 1 and ny < maxHeight() then
				local direct = getComponentSignalTo(nx, ny, nz, OPPOSITE_DIR[dir], true)
				if direct > best then best = direct end
				local strong = getStrongPowerFromSources(nx, ny, nz)
				if strong > best then best = strong end
			end
		end
	end
	return best
end

local function getDirectionalInput(bx: number, by: number, bz: number, dir: string): number
	local v = DIR_VEC[dir]
	local nx, ny, nz = bx + v.dx, by + v.dy, bz + v.dz
	if ny < 1 or ny >= maxHeight() then
		return 0
	end
	local nid = getBlock(nx, ny, nz)
	local direct = getComponentSignalTo(nx, ny, nz, OPPOSITE_DIR[dir], true)
	local strong = if isOpaqueConductor(nid) then WorldPhysicsService.getSignalAt(nx, ny, nz) else 0
	return math.max(direct, strong)
end

local function getDiodeAlternateSignal(bx: number, by: number, bz: number, facing: string, diodesOnly: boolean): number
	local perpDirs = if facing == "north" or facing == "south" then { "east", "west" } else { "north", "south" }
	local best = 0
	for _, d in perpDirs do
		local v = DIR_VEC[d]
		local sx, sy, sz = bx + v.dx, by + v.dy, bz + v.dz
		local sid = getBlock(sx, sy, sz)
		if (not diodesOnly) or sid == ID.REPEATER or sid == ID.COMPARATOR then
			local sig = getComponentSignalTo(sx, sy, sz, OPPOSITE_DIR[d], not diodesOnly)
			if sig > best then
				best = sig
			end
		end
	end
	return best
end

local function computeContainerComparatorSignal(bx: number, by: number, bz: number): number?
	local bid = getBlock(bx, by, bz)
	local slots: { [number]: ItemStack }? = nil
	local maxSlots = 0
	if bid == ID.CHEST or bid == ID.TRAPPED_CHEST or bid == ID.BARREL or (bid >= 1593 and bid <= 1609) then
		slots = if deps.getChestSlots then deps.getChestSlots(bx, by, bz) else nil
		maxSlots = 27
	elseif bid == ID.FURNACE or bid == ID.SMOKER or bid == ID.BLAST_FURNACE then
		if deps.getFurnaceState then
			local f = deps.getFurnaceState(bx, by, bz)
			if f then
				slots = {}
				if f.input then slots[1] = f.input end
				if f.fuel then slots[2] = f.fuel end
				if f.output then slots[3] = f.output end
				maxSlots = 3
			end
		end
	elseif bid == ID.DISPENSER or bid == ID.DROPPER then
		slots = containerSlots[coordKey(bx, by, bz)] or {}
		maxSlots = 9
	elseif bid == ID.HOPPER then
		slots = containerSlots[coordKey(bx, by, bz)] or {}
		maxSlots = 5
	else
		return nil
	end
	if not slots or maxSlots <= 0 then
		return 0
	end
	local sum = 0
	local totalItems = 0
	for idx = 1, maxSlots do
		local st = slots[idx]
		if st and st.count > 0 then
			totalItems += st.count
			sum += st.count / 64
		end
	end
	if totalItems == 0 then
		return 0
	end
	return math.min(15, math.floor((sum / maxSlots) * 14) + 1)
end

local function propagateWires(seedCoords: { Coord })
	local wireQueue: { Coord } = {}
	local inQueue: { [string]: boolean } = {}
	local changedWires: { Coord } = {}

	for _, c in seedCoords do
		if getBlock(c.bx, c.by, c.bz) == ID.REDSTONE_WIRE then
			local k = coordKey(c.bx, c.by, c.bz)
			if not inQueue[k] then
				inQueue[k] = true
				table.insert(wireQueue, c)
			end
		else
			for _, dir in ALL_DIRS do
				local v = DIR_VEC[dir]
				local nx, ny, nz = c.bx + v.dx, c.by + v.dy, c.bz + v.dz
				if ny >= 1 and ny < maxHeight() and getBlock(nx, ny, nz) == ID.REDSTONE_WIRE then
					local k = coordKey(nx, ny, nz)
					if not inQueue[k] then
						inQueue[k] = true
						table.insert(wireQueue, { bx = nx, by = ny, bz = nz })
					end
				end
			end
		end
	end

	local head = 1
	local safety = 0
	while head <= #wireQueue and safety < 4096 do
		safety += 1
		local c = wireQueue[head]
		head += 1
		local bx, by, bz = c.bx, c.by, c.bz
		inQueue[coordKey(bx, by, bz)] = nil
		if getBlock(bx, by, bz) ~= ID.REDSTONE_WIRE then
			continue
		end

		local bestDirect = 0
		for _, dir in ALL_DIRS do
			local v = DIR_VEC[dir]
			local nx, ny, nz = bx + v.dx, by + v.dy, bz + v.dz
			if ny >= 1 and ny < maxHeight() then
				local nid = getBlock(nx, ny, nz)
				local sig = getComponentSignalTo(nx, ny, nz, OPPOSITE_DIR[dir], false)
				if sig > bestDirect then bestDirect = sig end
				if isOpaqueConductor(nid) then
					local conductorPow = getStrongPowerFromSources(nx, ny, nz)
					if conductorPow > bestDirect then bestDirect = conductorPow end
				end
			end
		end

		local bestWire = 0
		local aboveOpaque = isOpaqueConductor(getBlock(bx, by + 1, bz))
		for _, dir in HORIZ_DIRS do
			local v = DIR_VEC[dir]
			local nx, nz = bx + v.dx, bz + v.dz
			local nid = getBlock(nx, by, nz)
			if nid == ID.REDSTONE_WIRE then
				local wm = getMeta(nx, by, nz)
				local np: number = if wm and type(wm.power) == "number" then wm.power else 0
				if np > bestWire then bestWire = np end
			elseif isOpaqueConductor(nid) and not aboveOpaque and by + 1 < maxHeight() then
				if getBlock(nx, by + 1, nz) == ID.REDSTONE_WIRE then
					local wm = getMeta(nx, by + 1, nz)
					local np: number = if wm and type(wm.power) == "number" then wm.power else 0
					if np > bestWire then bestWire = np end
				end
			elseif not isOpaqueConductor(nid) and by > 1 then
				if getBlock(nx, by - 1, nz) == ID.REDSTONE_WIRE then
					local wm = getMeta(nx, by - 1, nz)
					local np: number = if wm and type(wm.power) == "number" then wm.power else 0
					if np > bestWire then bestWire = np end
				end
			end
		end

		local target = math.max(bestDirect, math.max(0, bestWire - 1))
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local old = m.power or 0
		if old ~= target then
			m.power = target
			m.powered = target > 0
			setMetaAndSync(bx, by, bz, m)
			table.insert(changedWires, c)
			for _, dir in HORIZ_DIRS do
				local v = DIR_VEC[dir]
				local nx, nz = bx + v.dx, bz + v.dz
				for _, ny in { by, by + 1, by - 1 } do
					if ny >= 1 and ny < maxHeight() and getBlock(nx, ny, nz) == ID.REDSTONE_WIRE then
						local nk = coordKey(nx, ny, nz)
						if not inQueue[nk] then
							inQueue[nk] = true
							table.insert(wireQueue, { bx = nx, by = ny, bz = nz })
						end
					end
				end
			end
		end
	end

	for _, c in changedWires do
		markRedstoneDirtyArea(c.bx, c.by, c.bz)
	end
end

--======================================================================
-- PISTON STRUCTURE RESOLVER & MOVEMENT (max 12 blocks)
--======================================================================

local function isStickyBlock(id: number): boolean
	return id == ID.SLIME_BLOCK or id == ID.HONEY_BLOCK
end

local function canStickTogether(idA: number, idB: number): boolean
	if idA == ID.HONEY_BLOCK and idB == ID.SLIME_BLOCK then return false end
	if idA == ID.SLIME_BLOCK and idB == ID.HONEY_BLOCK then return false end
	return isStickyBlock(idA) or isStickyBlock(idB)
end

local function isBlockPushable(id: number, bx: number, by: number, bz: number, pushDir: string, allowDestroy: boolean): (boolean, boolean)
	-- returns (movable, destroyInsteadOfMove)
	if by < 1 or by >= maxHeight() then
		return false, false
	end
	if id == ID.AIR then
		return true, false
	end
	if id == ID.BEDROCK or id == ID.OBSIDIAN or id == ID.CRYING_OBSIDIAN or id == 1316 or id == 1315 then
		return false, false
	end
	if id == ID.CHEST or id == ID.TRAPPED_CHEST or id == ID.FURNACE or id == ID.DISPENSER or id == ID.DROPPER or id == ID.HOPPER or id == ID.BARREL or id == 1332 then
		return false, false
	end
	if id == ID.PISTON or id == ID.STICKY_PISTON then
		local pm = getMeta(bx, by, bz)
		if pm and pm.extended then
			return false, false
		end
		return true, false
	end
	if id == ID.WATER or id == ID.LAVA or id == ID.FIRE or id == ID.SOUL_FIRE or id == ID.REDSTONE_WIRE or id == ID.REDSTONE_TORCH or id == ID.REDSTONE_WALL_TORCH
		or id == ID.LEVER or BUTTON_IDS[id] or PLATE_IDS[id] or id == ID.WHEAT or id == ID.CARROTS or id == ID.POTATOES
		or id == ID.BEETROOTS or id == ID.SUGAR_CANE or id == ID.CACTUS or id == ID.BAMBOO or id == ID.VINE or id == ID.COCOA
		or id == ID.MELON_STEM or id == ID.PUMPKIN_STEM or id == ID.PUMPKIN or id == ID.MELON
	then
		return allowDestroy, allowDestroy
	end
	return true, false
end

function WorldPhysicsService.resolvePistonStructure(
	px: number,
	py: number,
	pz: number,
	pistonDir: string,
	extending: boolean
): (boolean, { Coord }, { Coord })
	local pv = DIR_VEC[pistonDir]
	if not pv then
		return false, {}, {}
	end
	local pushDir = if extending then pistonDir else OPPOSITE_DIR[pistonDir]
	local pushV = DIR_VEC[pushDir]
	local oppPushDir = OPPOSITE_DIR[pushDir]
	local oppV = DIR_VEC[oppPushDir]
	local startPos: Coord = {
		bx = px + pv.dx * (if extending then 1 else 2),
		by = py + pv.dy * (if extending then 1 else 2),
		bz = pz + pv.dz * (if extending then 1 else 2),
	}

	local toPush: { Coord } = {}
	local toDestroy: { Coord } = {}
	local pushedMap: { [string]: number } = {}

	local function containsCoord(list: { Coord }, x: number, y: number, z: number): number?
		for idx, item in list do
			if item.bx == x and item.by == y and item.bz == z then
				return idx
			end
		end
		return nil
	end

	local addBranching: (Coord) -> boolean

	local function addBlockLine(origin: Coord, branchDir: string): boolean
		local bx, by, bz = origin.bx, origin.by, origin.bz
		local id = getBlock(bx, by, bz)
		if id == ID.AIR then
			return true
		end
		local ok, _ = isBlockPushable(id, bx, by, bz, pushDir, false)
		if not ok then
			return true
		end
		if bx == px and by == py and bz == pz then
			return true
		end
		if containsCoord(toPush, bx, by, bz) then
			return true
		end
		local lineLen = 1
		if lineLen + #toPush > 12 then
			return false
		end
		while isStickyBlock(id) do
			local nx = bx + oppV.dx * lineLen
			local ny = by + oppV.dy * lineLen
			local nz = bz + oppV.dz * lineLen
			local prevId = id
			id = getBlock(nx, ny, nz)
			if id == ID.AIR or not canStickTogether(prevId, id) then
				break
			end
			local okBack, _ = isBlockPushable(id, nx, ny, nz, pushDir, false)
			if not okBack or (nx == px and ny == py and nz == pz) then
				break
			end
			lineLen += 1
			if lineLen + #toPush > 12 then
				return false
			end
		end
		local addedCount = 0
		for k = lineLen - 1, 0, -1 do
			local cx = bx + oppV.dx * k
			local cy = by + oppV.dy * k
			local cz = bz + oppV.dz * k
			if not containsCoord(toPush, cx, cy, cz) then
				table.insert(toPush, { bx = cx, by = cy, bz = cz })
				pushedMap[coordKey(cx, cy, cz)] = #toPush
				addedCount += 1
			end
		end
		local step = 1
		while true do
			local fx = bx + pushV.dx * step
			local fy = by + pushV.dy * step
			local fz = bz + pushV.dz * step
			local hitIdx = containsCoord(toPush, fx, fy, fz)
			if hitIdx then
				-- Reorder collision so upstream slice moves first
				local headSlice: { Coord } = {}
				local midSlice: { Coord } = {}
				local tailSlice: { Coord } = {}
				local total = #toPush
				for idx = 1, hitIdx - 1 do table.insert(headSlice, toPush[idx]) end
				for idx = total - addedCount + 1, total do table.insert(midSlice, toPush[idx]) end
				for idx = hitIdx, total - addedCount do table.insert(tailSlice, toPush[idx]) end
				toPush = {}
				for _, v in headSlice do table.insert(toPush, v) end
				for _, v in midSlice do table.insert(toPush, v) end
				for _, v in tailSlice do table.insert(toPush, v) end
				for idx = 1, hitIdx + addedCount do
					if idx <= #toPush then
						local p = toPush[idx]
						if isStickyBlock(getBlock(p.bx, p.by, p.bz)) and not addBranching(p) then
							return false
						end
					end
				end
				return true
			end
			if fy < 1 or fy >= maxHeight() then
				return false
			end
			local fid = getBlock(fx, fy, fz)
			if fid == ID.AIR then
				return true
			end
			if fx == px and fy == py and fz == pz then
				return false
			end
			local okPush, destroyHere = isBlockPushable(fid, fx, fy, fz, pushDir, true)
			if not okPush then
				return false
			end
			if destroyHere then
				table.insert(toDestroy, { bx = fx, by = fy, bz = fz })
				return true
			end
			if #toPush >= 12 then
				return false
			end
			table.insert(toPush, { bx = fx, by = fy, bz = fz })
			addedCount += 1
			step += 1
		end
	end

	addBranching = function(origin: Coord): boolean
		local oid = getBlock(origin.bx, origin.by, origin.bz)
		for _, dir in ALL_DIRS do
			if dir ~= pushDir and dir ~= oppPushDir then
				local dv = DIR_VEC[dir]
				local nx, ny, nz = origin.bx + dv.dx, origin.by + dv.dy, origin.bz + dv.dz
				if ny >= 1 and ny < maxHeight() then
					local nid = getBlock(nx, ny, nz)
					if canStickTogether(oid, nid) then
						if not addBlockLine({ bx = nx, by = ny, bz = nz }, dir) then
							return false
						end
					end
				end
			end
		end
		return true
	end

	local startId = getBlock(startPos.bx, startPos.by, startPos.bz)
	local startOk, startDestroy = isBlockPushable(startId, startPos.bx, startPos.by, startPos.bz, pushDir, extending)
	if not startOk then
		if extending and startDestroy then
			table.insert(toDestroy, startPos)
			return true, toPush, toDestroy
		end
		return false, {}, {}
	end
	if not addBlockLine(startPos, pushDir) then
		return false, {}, {}
	end
	local i = 1
	while i <= #toPush do
		local p = toPush[i]
		if isStickyBlock(getBlock(p.bx, p.by, p.bz)) and not addBranching(p) then
			return false, {}, {}
		end
		i += 1
	end
	return true, toPush, toDestroy
end

local function movePiston(px: number, py: number, pz: number, isSticky: boolean, extending: boolean): boolean
	local facing = getFacing(px, py, pz, "north")
	local pv = DIR_VEC[facing]
	local headX, headY, headZ = px + pv.dx, py + pv.dy, pz + pv.dz
	if headY < 1 or headY >= maxHeight() then
		return false
	end

	if not extending then
		if getBlock(headX, headY, headZ) == ID.PISTON_HEAD then
			setBlockRaw(headX, headY, headZ, ID.AIR, nil)
		end
		local pm = cloneMeta(getMeta(px, py, pz)) or {}
		pm.extended = false
		pm.powered = false
		setMetaAndSync(px, py, pz, pm)

		if not isSticky then
			markRedstoneDirtyArea(headX, headY, headZ)
			return true
		end
		local pullTargetId = getBlock(px + pv.dx * 2, py + pv.dy * 2, pz + pv.dz * 2)
		if pullTargetId == ID.AIR or not isBlockPushable(pullTargetId, px + pv.dx * 2, py + pv.dy * 2, pz + pv.dz * 2, OPPOSITE_DIR[facing], false) then
			markRedstoneDirtyArea(headX, headY, headZ)
			return true
		end
	end

	local ok, toPush, toDestroy = WorldPhysicsService.resolvePistonStructure(px, py, pz, facing, extending)
	if not ok then
		return false
	end

	local pushDir = if extending then facing else OPPOSITE_DIR[facing]
	local moveV = DIR_VEC[pushDir]

	suppressChangeHooks = true
	local spawnDropFn = deps.spawnDrop
	for j = #toDestroy, 1, -1 do
		local d = toDestroy[j]
		local did = getBlock(d.bx, d.by, d.bz)
		if did ~= ID.AIR and not isFluidAt(did) and spawnDropFn then
			local info = getInfo(did)
			spawnDropFn(d.bx, d.by, d.bz, (info and info.dropItemId) or did, 1)
		end
		setBlockRaw(d.bx, d.by, d.bz, ID.AIR, nil)
	end

	local saved: { { bx: number, by: number, bz: number, id: number, meta: BlockMeta? } } = {}
	for j = 1, #toPush do
		local p = toPush[j]
		table.insert(saved, {
			bx = p.bx,
			by = p.by,
			bz = p.bz,
			id = getBlock(p.bx, p.by, p.bz),
			meta = cloneMeta(getMeta(p.bx, p.by, p.bz)),
		})
	end
	for _, s in saved do
		setBlockRaw(s.bx, s.by, s.bz, ID.AIR, nil)
	end
	for _, s in saved do
		local nx, ny, nz = s.bx + moveV.dx, s.by + moveV.dy, s.bz + moveV.dz
		setBlockRaw(nx, ny, nz, s.id, s.meta)
	end

	if extending then
		setBlockRaw(headX, headY, headZ, ID.PISTON_HEAD, { facing = facing, sticky = isSticky })
		local pm = cloneMeta(getMeta(px, py, pz)) or {}
		pm.extended = true
		pm.powered = true
		setMetaAndSync(px, py, pz, pm)
	end
	suppressChangeHooks = false

	-- Re-register moved coords & trigger observers/falling checks
	for _, s in saved do
		WorldPhysicsService.onBlockChanged(s.bx, s.by, s.bz, s.id, ID.AIR)
		WorldPhysicsService.onBlockChanged(s.bx + moveV.dx, s.by + moveV.dy, s.bz + moveV.dz, ID.AIR, s.id)
	end
	markRedstoneDirtyArea(headX, headY, headZ)
	if deps.playEffect then
		deps.playEffect(if extending then "PistonExtend" else "PistonContract", px, py, pz, nil)
	end
	return true
end

--======================================================================
-- DISPENSER / DROPPER / HOPPER ITEM TRANSFER
--======================================================================

function WorldPhysicsService.getContainerSlots(bx: number, by: number, bz: number): { [number]: ItemStack }?
	return containerSlots[coordKey(bx, by, bz)]
end

local function getOrCreateLocalContainer(bx: number, by: number, bz: number): { [number]: ItemStack }
	local k = coordKey(bx, by, bz)
	local s = containerSlots[k]
	if not s then
		s = {}
		containerSlots[k] = s
	end
	return s
end

local function depositStackIntoMap(slots: { [number]: ItemStack }, minIdx: number, maxIdx: number, item: ItemStack): boolean
	if item.count <= 0 then
		return false
	end
	for idx = minIdx, maxIdx do
		local cur = slots[idx]
		if cur and cur.itemId == item.itemId and cur.durability == nil and item.durability == nil and cur.potionId == item.potionId and cur.count < 64 then
			local add = math.min(64 - cur.count, item.count)
			cur.count += add
			item.count -= add
			if item.count <= 0 then
				return true
			end
		end
	end
	for idx = minIdx, maxIdx do
		if not slots[idx] then
			slots[idx] = { itemId = item.itemId, count = item.count, durability = item.durability, potionId = item.potionId }
			item.count = 0
			return true
		end
	end
	return false
end

function WorldPhysicsService.insertContainerItem(bx: number, by: number, bz: number, stack: ItemStack): boolean
	local id = getBlock(bx, by, bz)
	if id == ID.DISPENSER or id == ID.DROPPER then
		return depositStackIntoMap(getOrCreateLocalContainer(bx, by, bz), 1, 9, table.clone(stack))
	elseif id == ID.HOPPER then
		return depositStackIntoMap(getOrCreateLocalContainer(bx, by, bz), 1, 5, table.clone(stack))
	elseif (id == ID.CHEST or id == ID.TRAPPED_CHEST or id == ID.BARREL) and deps.getChestSlots then
		local slots = deps.getChestSlots(bx, by, bz)
		if slots then
			local ok = depositStackIntoMap(slots, 1, 27, table.clone(stack))
			if ok and deps.syncChestAt then deps.syncChestAt(bx, by, bz) end
			return ok
		end
	elseif id == ID.FURNACE and deps.getFurnaceState then
		local f = deps.getFurnaceState(bx, by, bz)
		if f then
			if not f.input then
				f.input = table.clone(stack)
				if deps.syncFurnaceAt then deps.syncFurnaceAt(bx, by, bz) end
				return true
			elseif f.input.itemId == stack.itemId and f.input.count + stack.count <= 64 then
				f.input.count += stack.count
				if deps.syncFurnaceAt then deps.syncFurnaceAt(bx, by, bz) end
				return true
			end
		end
	end
	return false
end

local function transferOneItemInto(tx: number, ty: number, tz: number, one: ItemStack, fromDir: string?): boolean
	local tid = getBlock(tx, ty, tz)
	if tid == ID.HOPPER then
		local slots = getOrCreateLocalContainer(tx, ty, tz)
		return depositStackIntoMap(slots, 1, 5, table.clone(one))
	elseif tid == ID.DISPENSER or tid == ID.DROPPER then
		local slots = getOrCreateLocalContainer(tx, ty, tz)
		return depositStackIntoMap(slots, 1, 9, table.clone(one))
	elseif (tid == ID.CHEST or tid == ID.TRAPPED_CHEST or tid == ID.BARREL) and deps.getChestSlots then
		local slots = deps.getChestSlots(tx, ty, tz)
		if slots then
			local ok = depositStackIntoMap(slots, 1, 27, table.clone(one))
			if ok and deps.syncChestAt then deps.syncChestAt(tx, ty, tz) end
			return ok
		end
	elseif tid == ID.FURNACE and deps.getFurnaceState then
		local f = deps.getFurnaceState(tx, ty, tz)
		if f then
			-- Top feeds input; side feeds fuel
			if fromDir == "up" or fromDir == nil then
				if not f.input then
					f.input = table.clone(one)
					if deps.syncFurnaceAt then deps.syncFurnaceAt(tx, ty, tz) end
					return true
				elseif f.input.itemId == one.itemId and f.input.count < 64 then
					f.input.count += 1
					if deps.syncFurnaceAt then deps.syncFurnaceAt(tx, ty, tz) end
					return true
				end
			else
				if not f.fuel then
					f.fuel = table.clone(one)
					if deps.syncFurnaceAt then deps.syncFurnaceAt(tx, ty, tz) end
					return true
				elseif f.fuel.itemId == one.itemId and f.fuel.count < 64 then
					f.fuel.count += 1
					if deps.syncFurnaceAt then deps.syncFurnaceAt(tx, ty, tz) end
					return true
				end
			end
		end
	end
	return false
end

local function pullOneItemFrom(sx: number, sy: number, sz: number): ItemStack?
	local sid = getBlock(sx, sy, sz)
	if sid == ID.HOPPER then
		local slots = containerSlots[coordKey(sx, sy, sz)]
		if slots then
			for idx = 1, 5 do
				local st = slots[idx]
				if st and st.count > 0 then
					local one: ItemStack = { itemId = st.itemId, count = 1, durability = st.durability, potionId = st.potionId }
					st.count -= 1
					if st.count <= 0 then slots[idx] = nil end
					return one
				end
			end
		end
	elseif sid == ID.DISPENSER or sid == ID.DROPPER then
		local slots = containerSlots[coordKey(sx, sy, sz)]
		if slots then
			for idx = 1, 9 do
				local st = slots[idx]
				if st and st.count > 0 then
					local one: ItemStack = { itemId = st.itemId, count = 1, durability = st.durability, potionId = st.potionId }
					st.count -= 1
					if st.count <= 0 then slots[idx] = nil end
					return one
				end
			end
		end
	elseif (sid == ID.CHEST or sid == ID.TRAPPED_CHEST or sid == ID.BARREL) and deps.getChestSlots then
		local slots = deps.getChestSlots(sx, sy, sz)
		if slots then
			for idx = 1, 27 do
				local st = slots[idx]
				if st and st.count > 0 then
					local one: ItemStack = { itemId = st.itemId, count = 1, durability = st.durability, potionId = st.potionId }
					st.count -= 1
					if st.count <= 0 then slots[idx] = nil end
					if deps.syncChestAt then deps.syncChestAt(sx, sy, sz) end
					return one
				end
			end
		end
	elseif sid == ID.FURNACE and deps.getFurnaceState then
		local f = deps.getFurnaceState(sx, sy, sz)
		if f and f.output and f.output.count > 0 then
			local one: ItemStack = { itemId = f.output.itemId, count = 1, durability = f.output.durability, potionId = f.output.potionId }
			f.output.count -= 1
			if f.output.count <= 0 then f.output = nil end
			if deps.syncFurnaceAt then deps.syncFurnaceAt(sx, sy, sz) end
			return one
		end
	end
	return nil
end

local function triggerDispenserOrDropper(bx: number, by: number, bz: number, isDropper: boolean)
	local slots = containerSlots[coordKey(bx, by, bz)]
	if not slots then
		return
	end
	local occupied: { number } = {}
	for idx = 1, 9 do
		if slots[idx] and slots[idx].count > 0 then
			table.insert(occupied, idx)
		end
	end
	if #occupied == 0 then
		return
	end
	local slotIdx = occupied[randInt(1, #occupied)]
	local st = slots[slotIdx]
	local facing = getFacing(bx, by, bz, "north")
	local v = DIR_VEC[facing]
	local fx, fy, fz = bx + v.dx, by + v.dy, bz + v.dz
	if fy < 1 or fy >= maxHeight() then
		return
	end

	local one: ItemStack = { itemId = st.itemId, count = 1, durability = st.durability, potionId = st.potionId }
	if isDropper then
		if transferOneItemInto(fx, fy, fz, one, nil) then
			st.count -= 1
			if st.count <= 0 then slots[slotIdx] = nil end
			return
		end
	else
		-- Dispenser special actions
		if st.itemId == ITEM_ID.WATER_BUCKET then
			local targetId = getBlock(fx, fy, fz)
			if isWaterloggableId(targetId) then
				if WorldPhysicsService.setWaterlogged(fx, fy, fz, true) then
					slots[slotIdx] = { itemId = ITEM_ID.BUCKET, count = 1 }
					return
				end
			elseif isReplaceableAt(targetId) then
				if deps.setFluidBlock then
					deps.setFluidBlock(fx, fy, fz, ID.WATER, 0)
				else
					setBlockRaw(fx, fy, fz, ID.WATER, nil)
				end
				slots[slotIdx] = { itemId = ITEM_ID.BUCKET, count = 1 }
				return
			end
		elseif st.itemId == ITEM_ID.LAVA_BUCKET and isReplaceableAt(getBlock(fx, fy, fz)) then
			if deps.setFluidBlock then
				deps.setFluidBlock(fx, fy, fz, ID.LAVA, 0)
			else
				setBlockRaw(fx, fy, fz, ID.LAVA, nil)
			end
			slots[slotIdx] = { itemId = ITEM_ID.BUCKET, count = 1 }
			return
		elseif st.itemId == ITEM_ID.BUCKET then
			local targetId = getBlock(fx, fy, fz)
			if targetId == ID.WATER or targetId == ID.LAVA then
				if deps.setFluidBlock then deps.setFluidBlock(fx, fy, fz, ID.AIR, 0) else setBlockRaw(fx, fy, fz, ID.AIR, nil) end
				slots[slotIdx] = { itemId = if targetId == ID.LAVA then ITEM_ID.LAVA_BUCKET else ITEM_ID.WATER_BUCKET, count = 1 }
				return
			end
		elseif st.itemId == ID.TNT and isReplaceableAt(getBlock(fx, fy, fz)) then
			if deps.igniteTnt then
				setBlockRaw(fx, fy, fz, ID.TNT, nil)
				deps.igniteTnt(fx, fy, fz)
			else
				setBlockRaw(fx, fy, fz, ID.TNT, nil)
			end
			st.count -= 1
			if st.count <= 0 then slots[slotIdx] = nil end
			return
		elseif st.itemId == ITEM_ID.BONE_MEAL then
			if WorldPhysicsService.applyBoneMeal(fx, fy, fz, true) then
				st.count -= 1
				if st.count <= 0 then slots[slotIdx] = nil end
				return
			end
		elseif st.itemId == ITEM_ID.FLINT_AND_STEEL and getBlock(fx, fy, fz) == ID.TNT and deps.igniteTnt then
			deps.igniteTnt(fx, fy, fz)
			return
		elseif st.itemId == ITEM_ID.FLINT_AND_STEEL and getBlock(fx, fy, fz) == ID.AIR and deps.placeFireAt then
			deps.placeFireAt(fx, fy, fz)
			return
		end
	end

	st.count -= 1
	if st.count <= 0 then slots[slotIdx] = nil end
	local spawnDropFn = deps.spawnDrop
	if spawnDropFn then
		spawnDropFn(fx, fy, fz, one.itemId, 1, one.durability, one.potionId)
	end
end

local function stepHopper(bx: number, by: number, bz: number)
	if WorldPhysicsService.getSignalAt(bx, by, bz) > 0 then
		return
	end
	local k = coordKey(bx, by, bz)
	local cd = hopperCooldowns[k] or 0
	if cd > 0 then
		hopperCooldowns[k] = cd - 1
		return
	end
	local moved = false
	local slots = getOrCreateLocalContainer(bx, by, bz)
	local facing = getFacing(bx, by, bz, "down")
	local v = DIR_VEC[facing]
	local tx, ty, tz = bx + v.dx, by + v.dy, bz + v.dz
	if ty >= 1 and ty < maxHeight() then
		for idx = 1, 5 do
			local st = slots[idx]
			if st and st.count > 0 then
				local one: ItemStack = { itemId = st.itemId, count = 1, durability = st.durability, potionId = st.potionId }
				if transferOneItemInto(tx, ty, tz, one, if facing == "down" then "up" else facing) then
					st.count -= 1
					if st.count <= 0 then slots[idx] = nil end
					moved = true
					break
				end
			end
		end
	end

	-- Pull from container above
	if by + 1 < maxHeight() then
		local pulled = pullOneItemFrom(bx, by + 1, bz)
		if pulled then
			if depositStackIntoMap(slots, 1, 5, pulled) then
				moved = true
			else
				-- Put back if hopper full
				transferOneItemInto(bx, by + 1, bz, pulled, nil)
			end
		end
	end

	if moved then
		hopperCooldowns[k] = 8
		markRedstoneDirtyArea(bx, by, bz)
	end
end

--======================================================================
-- REDSTONE INTERACT & TICK
--======================================================================

function WorldPhysicsService.triggerTargetHit(bx: number, by: number, bz: number, power: number?)
	if getBlock(bx, by, bz) ~= ID.TARGET then
		return
	end
	local p = math.clamp(power or 15, 1, 15)
	local m = cloneMeta(getMeta(bx, by, bz)) or {}
	m.powered = true
	m.power = p
	setMetaAndSync(bx, by, bz, m)
	local k = coordKey(bx, by, bz)
	pulseTimers[k] = { bx = bx, by = by, bz = bz, expireTick = serverTick + 20 }
	markRedstoneDirtyArea(bx, by, bz)
end

local function toggleDoorWithPair(bx: number, by: number, bz: number, openVal: boolean)
	local id = getBlock(bx, by, bz)
	if not DOOR_IDS[id] then
		return
	end
	local m = cloneMeta(getMeta(bx, by, bz)) or {}
	m.open = openVal
	m.powered = openVal
	setMetaAndSync(bx, by, bz, m)
	for _, dy in { 1, -1 } do
		if getBlock(bx, by + dy, bz) == id then
			local pm = cloneMeta(getMeta(bx, by + dy, bz)) or {}
			pm.open = openVal
			pm.powered = openVal
			setMetaAndSync(bx, by + dy, bz, pm)
		end
	end
end

function WorldPhysicsService.handleRedstoneInteract(_player: any?, bx: number, by: number, bz: number): boolean
	local id = getBlock(bx, by, bz)
	local k = coordKey(bx, by, bz)
	if id == ID.LEVER then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local nxt = not (m.powered == true)
		m.powered = nxt
		m.power = if nxt then 15 else 0
		setMetaAndSync(bx, by, bz, m)
		markRedstoneDirtyArea(bx, by, bz)
		return true
	elseif BUTTON_IDS[id] then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		m.powered = true
		m.power = 15
		setMetaAndSync(bx, by, bz, m)
		local dur = if STONE_BUTTON_IDS[id] then 20 else 30
		pulseTimers[k] = { bx = bx, by = by, bz = bz, expireTick = serverTick + dur }
		markRedstoneDirtyArea(bx, by, bz)
		return true
	elseif id == ID.REPEATER then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		m.delay = ((m.delay or 1) % 4) + 1
		setMetaAndSync(bx, by, bz, m)
		markRedstoneDirtyArea(bx, by, bz)
		return true
	elseif id == ID.COMPARATOR then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		m.mode = if m.mode == "subtract" then "compare" else "subtract"
		setMetaAndSync(bx, by, bz, m)
		markRedstoneDirtyArea(bx, by, bz)
		return true
	elseif id == ID.DAYLIGHT_DETECTOR then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		m.inverted = not (m.inverted == true)
		setMetaAndSync(bx, by, bz, m)
		markRedstoneDirtyArea(bx, by, bz)
		return true
	elseif id == ID.NOTE_BLOCK then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local nxt = ((m.note or 0) + 1) % 25
		m.note = nxt
		setMetaAndSync(bx, by, bz, m)
		if deps.playEffect then
			deps.playEffect("NoteBlock", bx, by, bz, nxt)
		end
		return true
	elseif id == ID.BELL then
		if deps.playEffect then
			deps.playEffect("Bell", bx, by, bz, nil)
		end
		return true
	elseif DOOR_IDS[id] and not IRON_ONLY_OPENABLES[id] then
		local m = getMeta(bx, by, bz)
		toggleDoorWithPair(bx, by, bz, not (m and m.open == true))
		return true
	elseif (TRAPDOOR_IDS[id] or GATE_IDS[id]) and not IRON_ONLY_OPENABLES[id] then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		m.open = not (m.open == true)
		setMetaAndSync(bx, by, bz, m)
		return true
	elseif id == ID.DRAGON_EGG then
		-- Vanilla Dragon Egg teleports +-15 XZ, +-7 Y to air
		for _ = 1, 64 do
			local tx = bx + randInt(-15, 15)
			local ty = math.clamp(by + randInt(-7, 7), 1, maxHeight() - 2)
			local tz = bz + randInt(-15, 15)
				if getBlock(tx, ty, tz) == ID.AIR then
					setBlockRaw(bx, by, bz, ID.AIR, nil)
					setBlockRaw(tx, ty, tz, ID.DRAGON_EGG, nil)
					local playFx = deps.playEffect
					if playFx then
						playFx("DragonEggTeleport", tx, ty, tz, nil)
					end
					return true
				end
		end
		return true
	end
	return false
end

local function computeDaylightSignal(inverted: boolean): number
	local ticks = if deps.getDayTime then deps.getDayTime() else 2000
	local dayTicks = ticks % 24000
	if inverted then
		local night = dayTicks >= 12000 and dayTicks <= 23999
		if not night then return 0 end
		local distFromMidnight = math.abs(dayTicks - 18000)
		return math.max(1, math.round(15 * (1 - distFromMidnight / 6000)))
	end
	if dayTicks >= 12500 and dayTicks <= 23500 then
		return 0
	end
	local sunPeak = if dayTicks < 12500 then 1 - math.abs(dayTicks - 6000) / 6500 else 0.1
	local damp = if weatherState == "thunder" then 0.45 elseif weatherState == "rain" then 0.7 else 1.0
	return math.clamp(math.round(15 * sunPeak * damp), 0, 15)
end

local function evaluateTorchBurnout(k: string): boolean
	local arr = torchToggles[k]
	if not arr then
		arr = {}
		torchToggles[k] = arr
	end
	table.insert(arr, serverTick)
	while #arr > 0 and serverTick - arr[1] > 60 do
		table.remove(arr, 1)
	end
	if #arr >= 8 then
		torchBurnoutUntil[k] = serverTick + 160
		return true
	end
	return false
end

local function evaluateNonWireComponent(bx: number, by: number, bz: number)
	local id = getBlock(bx, by, bz)
	local k = coordKey(bx, by, bz)
	if id == ID.DAYLIGHT_DETECTOR then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local target = computeDaylightSignal(m.inverted == true)
		if (m.power or 0) ~= target then
			m.power = target
			m.powered = target > 0
			setMetaAndSync(bx, by, bz, m)
			markRedstoneDirtyArea(bx, by, bz)
		end
	elseif id == ID.REDSTONE_TORCH or id == ID.REDSTONE_WALL_TORCH then
		if (torchBurnoutUntil[k] or 0) > serverTick then
			return
		end
		local supSig = 0
		if id == ID.REDSTONE_TORCH then
			supSig = if by > 1 then WorldPhysicsService.getSignalAt(bx, by - 1, bz) else 0
		else
			local attachDir = OPPOSITE_DIR[getFacing(bx, by, bz, "north")]
			local v = DIR_VEC[attachDir]
			supSig = WorldPhysicsService.getSignalAt(bx + v.dx, by, bz + v.dz)
		end
		local shouldBeLit = supSig == 0
		local m = getMeta(bx, by, bz)
		local isLit = not (m and m.lit == false)
		if isLit ~= shouldBeLit and not scheduledTasks["torch:" .. k] then
			scheduledTasks["torch:" .. k] = { kind = "torch", bx = bx, by = by, bz = bz, dueTick = serverTick + 2 }
		end
	elseif id == ID.REPEATER then
		local f = getFacing(bx, by, bz, "north")
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local locked = getDiodeAlternateSignal(bx, by, bz, f, true) > 0
		if (m.locked == true) ~= locked then
			m.locked = locked
			setMetaAndSync(bx, by, bz, m)
		end
		if not locked then
			local rearSig = getDirectionalInput(bx, by, bz, OPPOSITE_DIR[f]) > 0
			if (m.powered == true) ~= rearSig and not scheduledTasks["rep:" .. k] then
				local delayTicks = (m.delay or 1) * 2
				scheduledTasks["rep:" .. k] = { kind = "repeater", bx = bx, by = by, bz = bz, dueTick = serverTick + delayTicks }
			end
		end
	elseif id == ID.COMPARATOR then
		local f = getFacing(bx, by, bz, "north")
		local m = getMeta(bx, by, bz)
		local backDir = OPPOSITE_DIR[f]
		local bv = DIR_VEC[backDir]
		local rearSig = getDirectionalInput(bx, by, bz, backDir)
		local contSig = computeContainerComparatorSignal(bx + bv.dx, by + bv.dy, bz + bv.dz)
		if contSig ~= nil then
			rearSig = math.max(rearSig, contSig)
		end
		local sideSig = getDiodeAlternateSignal(bx, by, bz, f, false)
		local target = if (m and m.mode == "subtract")
			then math.max(0, rearSig - sideSig)
			elseif rearSig >= sideSig and rearSig > 0 then rearSig
			else 0
		if ((m and m.power) or 0) ~= target and not scheduledTasks["cmp:" .. k] then
			scheduledTasks["cmp:" .. k] = { kind = "comparator", bx = bx, by = by, bz = bz, dueTick = serverTick + 2 }
		end
	elseif id == ID.REDSTONE_LAMP then
		local sig = WorldPhysicsService.getSignalAt(bx, by, bz) > 0
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		if (m.lit == true) ~= sig then
			m.lit = sig
			m.powered = sig
			setMetaAndSync(bx, by, bz, m)
		end
	elseif COPPER_BULB_IDS[id] then
		local sig = WorldPhysicsService.getSignalAt(bx, by, bz) > 0
		local was = prevBulbPowered[k] == true
		prevBulbPowered[k] = sig
		if sig and not was then
			local m = cloneMeta(getMeta(bx, by, bz)) or {}
			m.lit = not (m.lit == true)
			m.powered = true
			setMetaAndSync(bx, by, bz, m)
		elseif not sig and was then
			local m = cloneMeta(getMeta(bx, by, bz)) or {}
			m.powered = false
			setMetaAndSync(bx, by, bz, m)
		end
	elseif id == ID.NOTE_BLOCK then
		local sig = WorldPhysicsService.getSignalAt(bx, by, bz) > 0
		local was = prevTriggerPowered[k] == true
		prevTriggerPowered[k] = sig
		if sig and not was and by + 1 < maxHeight() and getBlock(bx, by + 1, bz) == ID.AIR then
			local m = getMeta(bx, by, bz)
			if deps.playEffect then deps.playEffect("NoteBlock", bx, by, bz, (m and m.note) or 0) end
		end
	elseif id == ID.BELL then
		local sig = WorldPhysicsService.getSignalAt(bx, by, bz) > 0
		local was = prevTriggerPowered[k] == true
		prevTriggerPowered[k] = sig
		if sig and not was and deps.playEffect then
			deps.playEffect("Bell", bx, by, bz, nil)
		end
	elseif DOOR_IDS[id] then
		local sig = WorldPhysicsService.getSignalAt(bx, by, bz) > 0
		local was = prevDoorPowered[k] == true
		if sig ~= was then
			prevDoorPowered[k] = sig
			toggleDoorWithPair(bx, by, bz, sig)
		end
	elseif TRAPDOOR_IDS[id] or GATE_IDS[id] then
		local sig = WorldPhysicsService.getSignalAt(bx, by, bz) > 0
		local was = prevDoorPowered[k] == true
		if sig ~= was then
			prevDoorPowered[k] = sig
			local m = cloneMeta(getMeta(bx, by, bz)) or {}
			m.open = sig
			m.powered = sig
			setMetaAndSync(bx, by, bz, m)
		end
	elseif id == ID.PISTON or id == ID.STICKY_PISTON then
		local f = getFacing(bx, by, bz, "north")
		local sig = getSignalIgnoringDir(bx, by, bz, f) > 0 or (by + 1 < maxHeight() and getSignalIgnoringDir(bx, by + 1, bz, f) > 0)
		local m = getMeta(bx, by, bz)
		local ext = m ~= nil and m.extended == true
		if sig ~= ext then
			movePiston(bx, by, bz, id == ID.STICKY_PISTON, sig)
		end
	elseif id == ID.DISPENSER or id == ID.DROPPER then
		local sig = WorldPhysicsService.getSignalAt(bx, by, bz) > 0
		local was = prevTriggerPowered[k] == true
		prevTriggerPowered[k] = sig
		if sig and not was and not scheduledTasks["disp:" .. k] then
			scheduledTasks["disp:" .. k] = { kind = if id == ID.DROPPER then "dropper" else "dispenser", bx = bx, by = by, bz = bz, dueTick = serverTick + 4 }
		end
	elseif id == ID.TNT then
		if WorldPhysicsService.getSignalAt(bx, by, bz) > 0 and deps.igniteTnt then
			deps.igniteTnt(bx, by, bz)
		end
	end
end

function WorldPhysicsService.tickRedstone()
	serverTick += 1

	-- 1) Expire button / pressure plate / target / rod pulses
	for k, p in table.clone(pulseTimers) do
		if serverTick >= p.expireTick then
			pulseTimers[k] = nil
			local id = getBlock(p.bx, p.by, p.bz)
			if BUTTON_IDS[id] or PLATE_IDS[id] or id == ID.TARGET or id == ID.LIGHTNING_ROD then
				local m = cloneMeta(getMeta(p.bx, p.by, p.bz)) or {}
				m.powered = false
				m.power = 0
				setMetaAndSync(p.bx, p.by, p.bz, m)
				markRedstoneDirtyArea(p.bx, p.by, p.bz)
			end
		end
	end

	-- 2) Run due scheduled tasks (observer, torch, repeater, comparator, dispenser, dropper)
	for sk, taskEntry in table.clone(scheduledTasks) do
		if serverTick >= taskEntry.dueTick then
			scheduledTasks[sk] = nil
			local bx, by, bz = taskEntry.bx, taskEntry.by, taskEntry.bz
			local id = getBlock(bx, by, bz)
			local ck = coordKey(bx, by, bz)
			if taskEntry.kind == "observer" and id == ID.OBSERVER then
				local m = cloneMeta(getMeta(bx, by, bz)) or {}
				if taskEntry.phase == "on" then
					m.powered = true
					setMetaAndSync(bx, by, bz, m)
					scheduledTasks[sk] = { kind = "observer", bx = bx, by = by, bz = bz, dueTick = serverTick + 2, phase = "off" }
				else
					m.powered = false
					setMetaAndSync(bx, by, bz, m)
				end
				markRedstoneDirtyArea(bx, by, bz)
			elseif taskEntry.kind == "torch" and (id == ID.REDSTONE_TORCH or id == ID.REDSTONE_WALL_TORCH) then
				local sup = if id == ID.REDSTONE_TORCH and by > 1 then WorldPhysicsService.getSignalAt(bx, by - 1, bz) else 0
				if id == ID.REDSTONE_WALL_TORCH then
					local v = DIR_VEC[OPPOSITE_DIR[getFacing(bx, by, bz, "north")]]
					sup = WorldPhysicsService.getSignalAt(bx + v.dx, by, bz + v.dz)
				end
				local m = cloneMeta(getMeta(bx, by, bz)) or {}
				local wantLit = sup == 0
				local wasLit = not (m.lit == false)
				if wantLit ~= wasLit then
					if not wantLit and evaluateTorchBurnout(ck) then
						m.lit = false
					else
						m.lit = wantLit
					end
					setMetaAndSync(bx, by, bz, m)
					markRedstoneDirtyArea(bx, by, bz)
				end
			elseif taskEntry.kind == "repeater" and id == ID.REPEATER then
				local f = getFacing(bx, by, bz, "north")
				local rm: BlockMeta = cloneMeta(getMeta(bx, by, bz)) or {}
				if rm.locked ~= true then
					local on = getDirectionalInput(bx, by, bz, OPPOSITE_DIR[f]) > 0
					rm.powered = on
					setMetaAndSync(bx, by, bz, rm)
					markRedstoneDirtyArea(bx, by, bz)
				end
			elseif taskEntry.kind == "comparator" and id == ID.COMPARATOR then
				local f = getFacing(bx, by, bz, "north")
				local m = cloneMeta(getMeta(bx, by, bz)) or {}
				local backDir = OPPOSITE_DIR[f]
				local bv = DIR_VEC[backDir]
				local rearSig = getDirectionalInput(bx, by, bz, backDir)
				local contSig = computeContainerComparatorSignal(bx + bv.dx, by + bv.dy, bz + bv.dz)
				if contSig ~= nil then rearSig = math.max(rearSig, contSig) end
				local sideSig = getDiodeAlternateSignal(bx, by, bz, f, false)
				local out = if m.mode == "subtract" then math.max(0, rearSig - sideSig) elseif rearSig >= sideSig and rearSig > 0 then rearSig else 0
				m.power = out
				m.powered = out > 0
				setMetaAndSync(bx, by, bz, m)
				markRedstoneDirtyArea(bx, by, bz)
			elseif taskEntry.kind == "dispenser" and id == ID.DISPENSER then
				triggerDispenserOrDropper(bx, by, bz, false)
			elseif taskEntry.kind == "dropper" and id == ID.DROPPER then
				triggerDispenserOrDropper(bx, by, bz, true)
			end
		end
	end

	-- 3) Sample pressure plates & daylight detectors periodically
	local countEntities = deps.countEntitiesAt
	for k, c in redstoneCoords do
		local id = getBlock(c.bx, c.by, c.bz)
		if PLATE_IDS[id] and countEntities then
			local cnt = countEntities(c.bx, c.by, c.bz)
			local m = getMeta(c.bx, c.by, c.bz)
			if cnt > 0 then
				local p = if id == 1392 or id == 1393 then math.min(15, cnt) else 15
				if not (m and m.powered) or ((m and m.power) or 0) ~= p then
					local nm = cloneMeta(m) or {}
					nm.powered = true
					nm.power = p
					setMetaAndSync(c.bx, c.by, c.bz, nm)
					markRedstoneDirtyArea(c.bx, c.by, c.bz)
				end
				pulseTimers[k] = { bx = c.bx, by = c.by, bz = c.bz, expireTick = serverTick + 10 }
			end
		elseif id == ID.DAYLIGHT_DETECTOR and serverTick % 20 == 0 then
			dirtyRedstone[k] = c
		elseif id == ID.COMPARATOR and serverTick % 4 == 0 then
			dirtyRedstone[k] = c
		elseif id == ID.HOPPER then
			stepHopper(c.bx, c.by, c.bz)
		end
	end

	-- 4) Propagate wires + re-evaluate dirty redstone blocks
	if next(dirtyRedstone) ~= nil then
		local batch: { Coord } = {}
		for k, c in dirtyRedstone do
			dirtyRedstone[k] = nil
			table.insert(batch, c)
		end
		propagateWires(batch)
		-- Include any wire-dirtied neighbors
		for k, c in dirtyRedstone do
			dirtyRedstone[k] = nil
			table.insert(batch, c)
		end
		for _, c in batch do
			local id = getBlock(c.bx, c.by, c.bz)
			if id ~= ID.AIR and id ~= ID.REDSTONE_WIRE and isRedstoneBlock(id) then
				evaluateNonWireComponent(c.bx, c.by, c.bz)
			end
		end
	end
end

--======================================================================
-- C) CROPS, RANDOM TICKS, COPPER OXIDATION, MELTING
--======================================================================

local RANDOM_TICKABLE_IDS: { [number]: boolean } = {
	[ID.GRASS_BLOCK] = true,
	[ID.MYCELIUM] = true,
	[ID.FARMLAND] = true,
	[ID.WHEAT] = true,
	[ID.CARROTS] = true,
	[ID.POTATOES] = true,
	[ID.BEETROOTS] = true,
	[ID.NETHER_WART] = true,
	[ID.SWEET_BERRY_BUSH] = true,
	[ID.COCOA] = true,
	[ID.SUGAR_CANE] = true,
	[ID.CACTUS] = true,
	[ID.BAMBOO_SAPLING] = true,
	[ID.BAMBOO] = true,
	[ID.KELP] = true,
	[ID.VINE] = true,
	[ID.MELON_STEM] = true,
	[ID.PUMPKIN_STEM] = true,
	[ID.ICE] = true,
	[ID.FROSTED_ICE] = true,
	[ID.SNOW] = true,
	[ID.POINTED_DRIPSTONE] = true,
}

local function isRandomTickable(id: number): boolean
	return RANDOM_TICKABLE_IDS[id] == true or COPPER_NEXT[id] ~= nil
end

local function computeLocalLight(bx: number, by: number, bz: number): (number, number)
	-- Check sky visibility + nearby block light emitters up to radius 14
	local skyExposed = true
	for y = by + 1, maxHeight() - 1 do
		if isSolidBlock(getBlock(bx, y, bz)) then
			skyExposed = false
			break
		end
	end
	local skyLight = if skyExposed then 15 else 0
	if deps.getDayTime then
		local t = deps.getDayTime() % 24000
		if t >= 13000 and t <= 23000 then
			skyLight = if skyExposed then 4 else 0
		end
	end
	local bestBlock = 0
	for dx = -4, 4 do
		for dy = -3, 3 do
			for dz = -4, 4 do
				local dist = math.abs(dx) + math.abs(dy) + math.abs(dz)
				if dist < 15 then
					local ny = by + dy
					if ny >= 1 and ny < maxHeight() then
						local nid = getBlock(bx + dx, ny, bz + dz)
						local info = getInfo(nid)
						local emit = (info and info.light) or 0
						if nid == ID.LAVA or nid == ID.GLOWSTONE or nid == ID.FIRE or nid == ID.SHROOMLIGHT then
							emit = 15
						elseif nid == 1155 or nid == 1240 or nid == 1765 then
							emit = 14
						elseif nid == ID.REDSTONE_LAMP then
							local rm = getMeta(bx + dx, ny, bz + dz)
							emit = if rm and rm.lit then 15 else 0
						end
						if emit - dist > bestBlock then
							bestBlock = emit - dist
						end
					end
				end
			end
		end
	end
	return math.max(skyLight, bestBlock), bestBlock
end

local function getCropGrowthSpeed(cropId: number, bx: number, by: number, bz: number): number
	local speed = 1.0
	for dx = -1, 1 do
		for dz = -1, 1 do
			local fScore = 0.0
			if getBlock(bx + dx, by - 1, bz + dz) == ID.FARMLAND then
				local fm = getMeta(bx + dx, by - 1, bz + dz)
				fScore = if fm and (fm.moisture or 0) > 0 then 3.0 else 1.0
			end
			if dx ~= 0 or dz ~= 0 then
				fScore /= 4.0
			end
			speed += fScore
		end
	end
	local xRow = getBlock(bx - 1, by, bz) == cropId or getBlock(bx + 1, by, bz) == cropId
	local zRow = getBlock(bx, by, bz - 1) == cropId or getBlock(bx, by, bz + 1) == cropId
	if xRow and zRow then
		speed /= 2.0
	else
		local diag = getBlock(bx - 1, by, bz - 1) == cropId
			or getBlock(bx + 1, by, bz - 1) == cropId
			or getBlock(bx + 1, by, bz + 1) == cropId
			or getBlock(bx - 1, by, bz + 1) == cropId
		if diag then
			speed /= 2.0
		end
	end
	return speed
end

local function isNearWaterForFarmland(bx: number, by: number, bz: number): boolean
	for dy = 0, 1 do
		for dx = -4, 4 do
			for dz = -4, 4 do
				if isWaterAt(bx + dx, by + dy, bz + dz) then
					return true
				end
			end
		end
	end
	return false
end

local function canGrassSurvive(bx: number, by: number, bz: number): boolean
	if by + 1 >= maxHeight() then
		return true
	end
	local above = getBlock(bx, by + 1, bz)
	if above == ID.SNOW then
		local sm = getMeta(bx, by + 1, bz)
		return not sm or (sm.layers or 1) <= 1
	end
	if isWaterAt(bx, by + 1, bz) then
		return false
	end
	return not isOpaqueConductor(above)
end

local function tryGrowTallPlant(bx: number, by: number, bz: number, plantId: number, maxH: number)
	if by + 1 >= maxHeight() or getBlock(bx, by + 1, bz) ~= ID.AIR then
		return
	end
	local h = 1
	while by - h >= 1 and getBlock(bx, by - h, bz) == plantId do
		h += 1
	end
	if h < maxH then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local age = m.age or 0
		if age >= 15 then
			setBlockRaw(bx, by + 1, bz, plantId, { age = 0 })
			m.age = 0
			setMetaAndSync(bx, by, bz, m)
		else
			m.age = age + 1
			setMetaAndSync(bx, by, bz, m)
		end
	end
end

local function growBambooStep(bx: number, by: number, bz: number, currentHeight: number)
	if by + 1 >= maxHeight() or getBlock(bx, by + 1, bz) ~= ID.AIR then
		return
	end
	local stage = if (currentHeight >= 11 and randFloat() < 0.25) or currentHeight == 15 then 1 else 0
	setBlockRaw(bx, by + 1, bz, ID.BAMBOO, { age = 1, stage = stage })
	if getBlock(bx, by, bz) == ID.BAMBOO_SAPLING then
		setBlockRaw(bx, by, bz, ID.BAMBOO, { age = 0, stage = 0 })
	end
end

-- Executes one vanilla-equivalent random block tick at (bx, by, bz). Returns true if mutated.
function WorldPhysicsService.randomTickAt(bx: number, by: number, bz: number): boolean
	if by < 1 or by >= maxHeight() then
		return false
	end
	local id = getBlock(bx, by, bz)
	if id == ID.AIR then
		return false
	end

	-- 1) Standard Crops & Stems
	if id == ID.WHEAT or id == ID.CARROTS or id == ID.POTATOES or id == ID.BEETROOTS or id == ID.MELON_STEM or id == ID.PUMPKIN_STEM then
		local light, _ = computeLocalLight(bx, by, bz)
		if light < 9 then
			return false
		end
		local maxAge = if id == ID.BEETROOTS then 3 else 7
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local age = m.age or 0
		local speed = getCropGrowthSpeed(id, bx, by, bz)
		if id == ID.BEETROOTS and randInt(0, 2) == 0 then
			return false
		end
		if randInt(0, math.floor(25.0 / speed)) ~= 0 then
			return false
		end
		if age < maxAge then
			m.age = age + 1
			setMetaAndSync(bx, by, bz, m)
			return true
		elseif id == ID.MELON_STEM or id == ID.PUMPKIN_STEM then
			local d = HORIZ_DIRS[randInt(1, 4)]
			local v = DIR_VEC[d]
			local fx, fz = bx + v.dx, bz + v.dz
			if getBlock(fx, by, fz) == ID.AIR and isSoilDirt(getBlock(fx, by - 1, fz)) or getBlock(fx, by - 1, fz) == ID.FARMLAND then
				local fruitId = if id == ID.MELON_STEM then ID.MELON else ID.PUMPKIN
				setBlockRaw(fx, by, fz, fruitId, nil)
				local attId = if id == ID.MELON_STEM then ID.ATTACHED_MELON_STEM else ID.ATTACHED_PUMPKIN_STEM
				setBlockRaw(bx, by, bz, attId, { facing = d, age = 7 })
				return true
			end
		end
	elseif id == ID.NETHER_WART then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local age = m.age or 0
		if age < 3 and randInt(0, 9) == 0 then
			m.age = age + 1
			setMetaAndSync(bx, by, bz, m)
			return true
		end
	elseif id == ID.SWEET_BERRY_BUSH then
		local light, _ = computeLocalLight(bx, by, bz)
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local age = m.age or 0
		if age < 3 and light >= 9 and randInt(0, 4) == 0 then
			m.age = age + 1
			setMetaAndSync(bx, by, bz, m)
			return true
		end
	elseif id == ID.COCOA then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local age = m.age or 0
		if age < 2 and randInt(0, 4) == 0 then
			m.age = age + 1
			setMetaAndSync(bx, by, bz, m)
			return true
		end
	elseif id == ID.SUGAR_CANE then
		tryGrowTallPlant(bx, by, bz, ID.SUGAR_CANE, 3)
		return true
	elseif id == ID.CACTUS then
		tryGrowTallPlant(bx, by, bz, ID.CACTUS, 3)
		return true
	elseif id == ID.BAMBOO or id == ID.BAMBOO_SAPLING then
		local m = getMeta(bx, by, bz)
		if (m and m.stage or 0) == 0 and by + 1 < maxHeight() and getBlock(bx, by + 1, bz) == ID.AIR and randInt(0, 2) == 0 then
			local h = 1
			while by - h >= 1 and (getBlock(bx, by - h, bz) == ID.BAMBOO or getBlock(bx, by - h, bz) == ID.BAMBOO_SAPLING) do
				h += 1
			end
			if h < 16 then
				growBambooStep(bx, by, bz, h)
				return true
			end
		end
	elseif id == ID.KELP then
		local m = getMeta(bx, by, bz)
		local age = (m and m.age) or 0
		if age < 25 and by + 1 < maxHeight() and getBlock(bx, by + 1, bz) == ID.WATER and randFloat() < 0.14 then
			setBlockRaw(bx, by, bz, ID.KELP_PLANT, nil)
			setBlockRaw(bx, by + 1, bz, ID.KELP, { age = age + 1 })
			return true
		end
	elseif id == ID.VINE then
		if randInt(0, 3) == 0 then
			if by > 1 and getBlock(bx, by - 1, bz) == ID.AIR then
				setBlockRaw(bx, by - 1, bz, ID.VINE, cloneMeta(getMeta(bx, by, bz)))
				return true
			else
				local d = HORIZ_DIRS[randInt(1, 4)]
				local v = DIR_VEC[d]
				local nx, nz = bx + v.dx, bz + v.dz
				if getBlock(nx, by, nz) == ID.AIR then
					for _, sd in HORIZ_DIRS do
						local sv = DIR_VEC[sd]
						if isOpaqueConductor(getBlock(nx + sv.dx, by, nz + sv.dz)) then
							setBlockRaw(nx, by, nz, ID.VINE, { facing = sd })
							return true
						end
					end
				end
			end
		end
	elseif id == ID.GRASS_BLOCK or id == ID.MYCELIUM then
		if not canGrassSurvive(bx, by, bz) then
			setBlockRaw(bx, by, bz, ID.DIRT, nil)
			return true
		end
		local light, _ = computeLocalLight(bx, by + 1, bz)
		if light >= 9 then
			for _ = 1, 4 do
				local tx = bx + randInt(-1, 1)
				local ty = by + randInt(-3, 1)
				local tz = bz + randInt(-1, 1)
				if ty >= 1 and ty < maxHeight() - 1 and getBlock(tx, ty, tz) == ID.DIRT and canGrassSurvive(tx, ty, tz) then
					setBlockRaw(tx, ty, tz, id, nil)
				end
			end
			return true
		end
	elseif id == ID.FARMLAND then
		local m = cloneMeta(getMeta(bx, by, bz)) or {}
		local moist = m.moisture or 0
		if isNearWaterForFarmland(bx, by, bz) or WorldPhysicsService.isRainingAt(bx, by + 1, bz) then
			if moist < 7 then
				m.moisture = 7
				setMetaAndSync(bx, by, bz, m)
				return true
			end
		elseif moist > 0 then
			m.moisture = moist - 1
			setMetaAndSync(bx, by, bz, m)
			return true
		else
			local above = getBlock(bx, by + 1, bz)
			if above ~= ID.WHEAT and above ~= ID.CARROTS and above ~= ID.POTATOES and above ~= ID.BEETROOTS and above ~= ID.MELON_STEM and above ~= ID.PUMPKIN_STEM then
				setBlockRaw(bx, by, bz, ID.DIRT, nil)
				return true
			end
		end
	elseif id == ID.ICE or id == ID.FROSTED_ICE or id == ID.SNOW then
		local _, blockLight = computeLocalLight(bx, by, bz)
		if blockLight >= 12 then
			if id == ID.SNOW then
				setBlockRaw(bx, by, bz, ID.AIR, nil)
			else
				local ultraWarm = deps.isUltraWarm ~= nil and deps.isUltraWarm(bx, bz)
				setBlockRaw(bx, by, bz, if ultraWarm then ID.AIR else ID.WATER, nil)
			end
			return true
		end
	elseif COPPER_NEXT[id] then
		if randFloat() < (64 / 1125) then
			local curStage = COPPER_STAGE[id] or 0
			local lowerNearby = 0
			local sameOrHigherNearby = 0
			for dx = -4, 4 do
				for dy = -4, 4 do
					for dz = -4, 4 do
						if (dx ~= 0 or dy ~= 0 or dz ~= 0) and (math.abs(dx) + math.abs(dy) + math.abs(dz)) <= 4 then
							local nid = getBlock(bx + dx, by + dy, bz + dz)
							local nStage = COPPER_STAGE[nid]
							if nStage ~= nil then
								if nStage < curStage then
									return false
								elseif nStage > curStage then
									sameOrHigherNearby += 1
								else
									lowerNearby += 1
								end
							end
						end
					end
				end
			end
			local ratio = (sameOrHigherNearby + 1) / (sameOrHigherNearby + lowerNearby + 1)
			local mod = if curStage == 0 then 0.75 else 1.0
			if randFloat() < mod * ratio * ratio then
				local nextId = COPPER_NEXT[id]
				setBlockRaw(bx, by, bz, nextId, cloneMeta(getMeta(bx, by, bz)))
				return true
			end
		end
	end
	return false
end

function WorldPhysicsService.tickRandomBlocks(samplesPerSection: number?)
	local speed = samplesPerSection or 3
	if speed <= 0 then
		return
	end
	-- Sample tracked active crops/farmland/ice/copper
	local count = 0
	for k, c in randomTickCoords do
		count += 1
		if not isRandomTickable(getBlock(c.bx, c.by, c.bz)) then
			randomTickCoords[k] = nil
		elseif randFloat() < 0.015 then
			WorldPhysicsService.randomTickAt(c.bx, c.by, c.bz)
		end
		if count > 400 then
			break
		end
	end
	-- Sample random chunk sections in loaded chunks (MC ServerLevel.tickChunk)
	if deps.sampleLoadedChunks then
		local chunkList = deps.sampleLoadedChunks()
		local mh = maxHeight()
		for _, ch in chunkList do
			local baseX, baseZ = ch.cx * 16, ch.cz * 16
			for secY = 0, mh - 16, 16 do
				for _ = 1, speed do
					local bx = baseX + randInt(0, 15)
					local by = math.max(1, secY + randInt(0, 15))
					local bz = baseZ + randInt(0, 15)
					if isRandomTickable(getBlock(bx, by, bz)) then
						WorldPhysicsService.randomTickAt(bx, by, bz)
					end
				end
			end
		end
	end
end

function WorldPhysicsService.applyBoneMeal(bx: number, by: number, bz: number, forceSuccess: boolean?): boolean
	local id = getBlock(bx, by, bz)
	local m = cloneMeta(getMeta(bx, by, bz)) or {}
	if id == ID.WHEAT or id == ID.CARROTS or id == ID.POTATOES or id == ID.BEETROOTS or id == ID.MELON_STEM or id == ID.PUMPKIN_STEM then
		local maxAge = if id == ID.BEETROOTS then 3 else 7
		local age = m.age or 0
		if age >= maxAge then return false end
		local inc = if id == ID.BEETROOTS then (if forceSuccess or randFloat() < 0.75 then 1 else 0) else randInt(2, 5)
		m.age = math.min(maxAge, age + inc)
		setMetaAndSync(bx, by, bz, m)
		return true
	elseif id == ID.SWEET_BERRY_BUSH then
		local age = m.age or 0
		if age >= 3 then return false end
		m.age = age + 1
		setMetaAndSync(bx, by, bz, m)
		return true
	elseif id == ID.COCOA then
		local age = m.age or 0
		if age >= 2 then return false end
		m.age = age + 1
		setMetaAndSync(bx, by, bz, m)
		return true
	elseif id == ID.BAMBOO or id == ID.BAMBOO_SAPLING then
		local topY = by
		while topY + 1 < maxHeight() and getBlock(bx, topY + 1, bz) == ID.BAMBOO do
			topY += 1
		end
		local h = 1
		while topY - h >= 1 and (getBlock(bx, topY - h, bz) == ID.BAMBOO or getBlock(bx, topY - h, bz) == ID.BAMBOO_SAPLING) do
			h += 1
		end
		if h >= 16 or topY + 1 >= maxHeight() or getBlock(bx, topY + 1, bz) ~= ID.AIR then
			return false
		end
		local steps = randInt(1, 2)
		for _ = 1, steps do
			if h < 16 and topY + 1 < maxHeight() and getBlock(bx, topY + 1, bz) == ID.AIR then
				growBambooStep(bx, topY, bz, h)
				topY += 1
				h += 1
			end
		end
		return true
	elseif id == ID.KELP then
		local topY = by
		while topY + 1 < maxHeight() and (getBlock(bx, topY + 1, bz) == ID.KELP or getBlock(bx, topY + 1, bz) == ID.KELP_PLANT) do
			topY += 1
		end
		if topY + 1 < maxHeight() and getBlock(bx, topY + 1, bz) == ID.WATER then
			local tm = getMeta(bx, topY, bz)
			setBlockRaw(bx, topY, bz, ID.KELP_PLANT, nil)
			setBlockRaw(bx, topY + 1, bz, ID.KELP, { age = math.min(25, ((tm and tm.age) or 0) + 1) })
			return true
		end
	end
	return false
end

function WorldPhysicsService.handleCopperUse(bx: number, by: number, bz: number, toolKind: string): (boolean, number?)
	local id = getBlock(bx, by, bz)
	local m = cloneMeta(getMeta(bx, by, bz))
	if toolKind == "honeycomb" then
		local waxedId = COPPER_TO_WAXED[id]
		if waxedId then
			setBlockRaw(bx, by, bz, waxedId, m)
			if deps.playEffect then deps.playEffect("WaxOn", bx, by, bz, nil) end
			return true, waxedId
		end
	elseif toolKind == "axe" then
		local unwaxed = WAXED_TO_COPPER[id]
		if unwaxed then
			setBlockRaw(bx, by, bz, unwaxed, m)
			if deps.playEffect then deps.playEffect("WaxOff", bx, by, bz, nil) end
			return true, unwaxed
		end
		local prev = COPPER_PREV[id]
		if prev then
			setBlockRaw(bx, by, bz, prev, m)
			if deps.playEffect then deps.playEffect("Scrape", bx, by, bz, nil) end
			return true, prev
		end
	end
	return false, nil
end

local SEED_TO_CROP: { [string]: { blockId: number, soil: string } } = {
	wheat_seeds = { blockId = ID.WHEAT, soil = "farmland" },
	carrot = { blockId = ID.CARROTS, soil = "farmland" },
	potato = { blockId = ID.POTATOES, soil = "farmland" },
	beetroot_seeds = { blockId = ID.BEETROOTS, soil = "farmland" },
	melon_seeds = { blockId = ID.MELON_STEM, soil = "farmland" },
	pumpkin_seeds = { blockId = ID.PUMPKIN_STEM, soil = "farmland" },
	nether_wart = { blockId = ID.NETHER_WART, soil = "soul_sand" },
	sweet_berries = { blockId = ID.SWEET_BERRY_BUSH, soil = "dirt" },
}

function WorldPhysicsService.handlePlantOrTillUse(
	bx: number,
	by: number,
	bz: number,
	itemName: string,
	faceX: number?,
	faceY: number?,
	faceZ: number?
): boolean
	local targetId = getBlock(bx, by, bz)
	if string.find(itemName, "_hoe$") then
		if (targetId == ID.GRASS_BLOCK or targetId == ID.DIRT or targetId == ID.COARSE_DIRT) and by + 1 < maxHeight() and getBlock(bx, by + 1, bz) == ID.AIR then
			local newId = if targetId == ID.COARSE_DIRT then ID.DIRT else ID.FARMLAND
			setBlockRaw(bx, by, bz, newId, { moisture = 0 })
			return true
		end
		return false
	end
	local cropInfo = SEED_TO_CROP[itemName]
	if cropInfo and by + 1 < maxHeight() and getBlock(bx, by + 1, bz) == ID.AIR then
		local validSoil = if cropInfo.soil == "farmland"
			then targetId == ID.FARMLAND
			elseif cropInfo.soil == "soul_sand" then targetId == ID.SOUL_SAND
			else isSoilDirt(targetId)
		if validSoil then
			setBlockRaw(bx, by + 1, bz, cropInfo.blockId, { age = 0 })
			return true
		end
	elseif itemName == "cocoa_beans" and targetId == ID.JUNGLE_LOG and faceX and faceY and faceZ then
		if faceY == by and (math.abs(faceX - bx) + math.abs(faceZ - bz) == 1) and getBlock(faceX, faceY, faceZ) == ID.AIR then
			local facing = if faceX > bx then "west" elseif faceX < bx then "east" elseif faceZ > bz then "north" else "south"
			setBlockRaw(faceX, faceY, faceZ, ID.COCOA, { facing = facing, age = 0 })
			return true
		end
	end
	return false
end

function WorldPhysicsService.tryHarvestSweetBerry(bx: number, by: number, bz: number): number
	if getBlock(bx, by, bz) ~= ID.SWEET_BERRY_BUSH then
		return 0
	end
	local m = cloneMeta(getMeta(bx, by, bz)) or {}
	local age = m.age or 0
	if age >= 2 then
		local count = if age == 3 then randInt(2, 3) else randInt(1, 2)
		m.age = 1
		setMetaAndSync(bx, by, bz, m)
		if deps.spawnDrop then
			deps.spawnDrop(bx, by, bz, ITEM_ID.SWEET_BERRIES, count)
		end
		return count
	end
	return 0
end

--======================================================================
-- D) WEATHER CYCLE & LIGHTNING
--======================================================================

function WorldPhysicsService.getWeather(): { state: WeatherState, rainLevel: number, thunderLevel: number, timer: number, thunderTimer: number }
	return {
		state = weatherState,
		rainLevel = rainLevel,
		thunderLevel = thunderLevel,
		timer = weatherTimer,
		thunderTimer = thunderTimer,
	}
end

function WorldPhysicsService.setWeather(state: WeatherState, durationTicks: number?)
	weatherState = state
	if state == "clear" then
		weatherTimer = durationTicks or randInt(12000, 180000)
		thunderTimer = randInt(12000, 180000)
	elseif state == "rain" then
		weatherTimer = durationTicks or randInt(12000, 24000)
		thunderTimer = randInt(12000, 180000)
	else
		weatherTimer = durationTicks or randInt(3600, 15600)
		thunderTimer = weatherTimer
	end
	if deps.onWeatherChanged then
		deps.onWeatherChanged(weatherState, rainLevel, thunderLevel)
	end
end

function WorldPhysicsService.isRainingAt(bx: number, by: number, bz: number): boolean
	if weatherState == "clear" then
		return false
	end
	if deps.isUltraWarm and deps.isUltraWarm(bx, bz) then
		return false
	end
	for y = by, maxHeight() - 1 do
		if isSolidBlock(getBlock(bx, y, bz)) then
			return false
		end
	end
	return true
end

function WorldPhysicsService.strikeLightningAt(bx: number, by: number, bz: number)
	-- Redirect toward nearest lightning_rod within 16 blocks
	local hitX, hitY, hitZ = bx, by, bz
	local bestDist = 17
	for dx = -16, 16 do
		for dz = -16, 16 do
			local d = math.abs(dx) + math.abs(dz)
			if d < bestDist then
				for y = maxHeight() - 1, 1, -1 do
					local id = getBlock(bx + dx, y, bz + dz)
					if id == ID.LIGHTNING_ROD then
						bestDist = d
						hitX, hitY, hitZ = bx + dx, y, bz + dz
						break
					elseif isSolidBlock(id) then
						break
					end
				end
			end
		end
	end

	local hitId = getBlock(hitX, hitY, hitZ)
	if hitId == ID.LIGHTNING_ROD then
		local rm = cloneMeta(getMeta(hitX, hitY, hitZ)) or {}
		rm.powered = true
		rm.power = 15
		setMetaAndSync(hitX, hitY, hitZ, rm)
		pulseTimers[coordKey(hitX, hitY, hitZ)] = { bx = hitX, by = hitY, bz = hitZ, expireTick = serverTick + 8 }
		markRedstoneDirtyArea(hitX, hitY, hitZ)
	elseif hitY + 1 < maxHeight() and getBlock(hitX, hitY + 1, hitZ) == ID.AIR and deps.placeFireAt then
		deps.placeFireAt(hitX, hitY + 1, hitZ)
	end

	-- De-oxidize nearby unwaxed copper
	for dx = -3, 3 do
		for dy = -3, 3 do
			for dz = -3, 3 do
				local cx, cy, cz = hitX + dx, hitY + dy, hitZ + dz
				if cy >= 1 and cy < maxHeight() then
					local cid = getBlock(cx, cy, cz)
					local prev = COPPER_PREV[cid]
					if prev then
						setBlockRaw(cx, cy, cz, prev, cloneMeta(getMeta(cx, cy, cz)))
					end
				end
			end
		end
	end

	if deps.damageEntitiesAt then
		deps.damageEntitiesAt(hitX, hitY, hitZ, 3.0, 5, "Lightning")
	end
	if deps.playEffect then
		deps.playEffect("Lightning", hitX, hitY, hitZ, nil)
	end
end

function WorldPhysicsService.tickWeather()
	weatherTimer -= 1
	if weatherState == "clear" then
		if weatherTimer <= 0 then
			WorldPhysicsService.setWeather("rain")
		end
	else
		thunderTimer -= 1
		if weatherState == "thunder" and thunderTimer <= 0 then
			WorldPhysicsService.setWeather("rain")
		elseif weatherState == "rain" and thunderTimer <= 0 then
			WorldPhysicsService.setWeather("thunder")
		elseif weatherTimer <= 0 then
			WorldPhysicsService.setWeather("clear")
		end
	end

	local targetRain = if weatherState == "clear" then 0.0 else 1.0
	local targetThunder = if weatherState == "thunder" then 1.0 else 0.0
	local prevR, prevT = rainLevel, thunderLevel
	rainLevel = math.clamp(rainLevel + (if targetRain > rainLevel then 0.01 elseif targetRain < rainLevel then -0.01 else 0), 0, 1)
	thunderLevel = math.clamp(thunderLevel + (if targetThunder > thunderLevel then 0.01 elseif targetThunder < thunderLevel then -0.01 else 0), 0, 1)
	if (rainLevel ~= prevR or thunderLevel ~= prevT) and deps.onWeatherChanged then
		deps.onWeatherChanged(weatherState, rainLevel, thunderLevel)
	end

	if weatherState ~= "clear" and deps.sampleLoadedChunks then
		local chunkList = deps.sampleLoadedChunks()
		if #chunkList > 0 then
			-- Extinguish open-sky fires during rain
			if deps.isFireAt and deps.extinguishFireNear then
				local ch = chunkList[randInt(1, #chunkList)]
				local rx = ch.cx * 16 + randInt(0, 15)
				local rz = ch.cz * 16 + randInt(0, 15)
				for y = maxHeight() - 1, 1, -1 do
					local id = getBlock(rx, y, rz)
					if deps.isFireAt(rx, y, rz) and WorldPhysicsService.isRainingAt(rx, y, rz) then
						deps.extinguishFireNear(rx, y, rz, 0)
						break
					elseif isSolidBlock(id) then
						break
					end
				end
			end
			-- Occasional lightning strike during thunderstorm
			if weatherState == "thunder" and randInt(1, 200) == 1 then
				local ch = chunkList[randInt(1, #chunkList)]
				local lx = ch.cx * 16 + randInt(0, 15)
				local lz = ch.cz * 16 + randInt(0, 15)
				local hitY = 1
				for y = maxHeight() - 1, 1, -1 do
					if isSolidBlock(getBlock(lx, y, lz)) then
						hitY = y
						break
					end
				end
				if WorldPhysicsService.isRainingAt(lx, hitY + 1, lz) then
					WorldPhysicsService.strikeLightningAt(lx, hitY, lz)
				end
			end
		end
	end
end

--======================================================================
-- LIFECYCLE / BLOCK CHANGE HOOKS / CLEANUP
--======================================================================

function WorldPhysicsService.onBlockChanged(bx: number, by: number, bz: number, oldId: number, newId: number)
	if suppressChangeHooks then
		return
	end
	local k = coordKey(bx, by, bz)

	if (newId ~= ID.DISPENSER and newId ~= ID.DROPPER and newId ~= ID.HOPPER) and containerSlots[k] then
		local slots = containerSlots[k]
		local spawnDropFn = deps.spawnDrop
		if slots and spawnDropFn then
			for _, st in slots do
				if st.count > 0 then
					spawnDropFn(bx, by, bz, st.itemId, st.count, st.durability, st.potionId)
				end
			end
		end
		containerSlots[k] = nil
	end

	if isRandomTickable(newId) then
		randomTickCoords[k] = { bx = bx, by = by, bz = bz }
	else
		randomTickCoords[k] = nil
	end

	if isRedstoneBlock(newId) then
		redstoneCoords[k] = { bx = bx, by = by, bz = bz }
	else
		redstoneCoords[k] = nil
		pulseTimers[k] = nil
		hopperCooldowns[k] = nil
		prevBulbPowered[k] = nil
		prevTriggerPowered[k] = nil
		prevDoorPowered[k] = nil
		torchBurnoutUntil[k] = nil
	end

	-- Trigger nearby Observers pointing toward (bx, by, bz)
	for _, dir in ALL_DIRS do
		local v = DIR_VEC[dir]
		local ox, oy, oz = bx + v.dx, by + v.dy, bz + v.dz
		if oy >= 1 and oy < maxHeight() and getBlock(ox, oy, oz) == ID.OBSERVER then
			if getFacing(ox, oy, oz, "north") == OPPOSITE_DIR[dir] then
				local ok = coordKey(ox, oy, oz)
				if not scheduledTasks["obs:" .. ok] then
					scheduledTasks["obs:" .. ok] = { kind = "observer", bx = ox, by = oy, bz = oz, dueTick = serverTick + 2, phase = "on" }
				end
			end
		end
	end

	-- Solidify concrete powder on placement or neighbor water update
	if CONCRETE_POWDER_TO_SOLID[newId] then
		trySolidifyConcrete(bx, by, bz, newId)
	elseif newId == ID.WATER then
		for _, dir in ALL_DIRS do
			local v = DIR_VEC[dir]
			local nx, ny, nz = bx + v.dx, by + v.dy, bz + v.dz
			if ny >= 1 and ny < maxHeight() then
				local nid = getBlock(nx, ny, nz)
				if CONCRETE_POWDER_TO_SOLID[nid] then
					trySolidifyConcrete(nx, ny, nz, nid)
				end
			end
		end
	end

	-- Check gravity for self and column above
	if WorldPhysicsService.isFallingBlock(newId) then
		checkFallingColumnAt(bx, by, bz)
	elseif by + 1 < maxHeight() and WorldPhysicsService.isFallingBlock(getBlock(bx, by + 1, bz)) then
		checkFallingColumnAt(bx, by + 1, bz)
	end

	markRedstoneDirtyArea(bx, by, bz)
end

local function pruneTableBySlot<T>(tbl: { [string]: T }, targetSlot: number, slotForChunk: (number) -> number)
	for k, _ in tbl do
		local _, bxStr = string.match(k, "^([^:]+:)?(%-?%d+),%-?%d+,%-?%d+$")
		local bx = if bxStr then tonumber(bxStr) else nil
		if bx and slotForChunk(math.floor(bx / 16)) == targetSlot then
			tbl[k] = nil
		end
	end
end

function WorldPhysicsService.pruneSlot(targetSlot: number, slotForChunk: (number) -> number)
	pruneTableBySlot(redstoneCoords, targetSlot, slotForChunk)
	pruneTableBySlot(dirtyRedstone, targetSlot, slotForChunk)
	pruneTableBySlot(randomTickCoords, targetSlot, slotForChunk)
	pruneTableBySlot(scheduledTasks, targetSlot, slotForChunk)
	pruneTableBySlot(pulseTimers, targetSlot, slotForChunk)
	pruneTableBySlot(hopperCooldowns, targetSlot, slotForChunk)
	pruneTableBySlot(containerSlots, targetSlot, slotForChunk)
	pruneTableBySlot(torchToggles, targetSlot, slotForChunk)
	pruneTableBySlot(torchBurnoutUntil, targetSlot, slotForChunk)
	pruneTableBySlot(prevBulbPowered, targetSlot, slotForChunk)
	pruneTableBySlot(prevTriggerPowered, targetSlot, slotForChunk)
	pruneTableBySlot(prevDoorPowered, targetSlot, slotForChunk)

	local destroyVis = deps and deps.destroyFallingVisual
	local i = 1
	while i <= #activeFalling do
		local f = activeFalling[i]
		if slotForChunk(math.floor(f.bx / 16)) == targetSlot then
			if f.visual and destroyVis then
				destroyVis(f.visual)
			end
			table.remove(activeFalling, i)
		else
			i += 1
		end
	end
end

function WorldPhysicsService.reset()
	local destroyVis = deps and deps.destroyFallingVisual
	for _, f in activeFalling do
		if f.visual and destroyVis then
			destroyVis(f.visual)
		end
	end
	table.clear(activeFalling)
	table.clear(redstoneCoords)
	table.clear(dirtyRedstone)
	table.clear(randomTickCoords)
	table.clear(scheduledTasks)
	table.clear(pulseTimers)
	table.clear(hopperCooldowns)
	table.clear(containerSlots)
	table.clear(torchToggles)
	table.clear(torchBurnoutUntil)
	table.clear(prevBulbPowered)
	table.clear(prevTriggerPowered)
	table.clear(prevDoorPowered)
	serverTick = 0
	weatherState = "clear"
	weatherTimer = 18000
	thunderTimer = 12000
	rainLevel = 0.0
	thunderLevel = 0.0
end

function WorldPhysicsService.init(physicsDeps: PhysicsDeps)
	deps = physicsDeps
end

return WorldPhysicsService
