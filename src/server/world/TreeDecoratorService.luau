--!strict
-- Implements MC 1.21.1 TreeDecorators, MegaPine/Mangrove/SwampOak variants, Huge Mushrooms, & Huge Fungi.

local TreeDecoratorService = {}

export type BlockPos = { x: number, y: number, z: number }
export type BlockMetaLike = { [string]: any }
export type RandomFn = () -> number

export type WorldOps = {
	getBlock: (bx: number, by: number, bz: number) -> number,
	setBlock: (bx: number, by: number, bz: number, id: number, meta: BlockMetaLike?) -> (),
	getMeta: ((bx: number, by: number, bz: number) -> BlockMetaLike?)?,
	maxHeight: number?,
}

export type TreeContext = {
	ops: WorldOps,
	logs: { BlockPos },
	leaves: { BlockPos },
	roots: { BlockPos },
	rng: RandomFn?,
}

export type AttachedConfig = {
	blockId: number,
	probability: number,
	exclusionRadiusXZ: number,
	exclusionRadiusY: number,
	requiredEmptyBlocks: number,
	directions: { string },
	meta: BlockMetaLike?,
}

local ID = {
	AIR = 0,
	GRASS_BLOCK = 2,
	DIRT = 3,
	OAK_LOG = 6,
	OAK_LEAVES = 7,
	WATER = 18,
	COARSE_DIRT = 1006,
	PODZOL = 1007,
	MANGROVE_PROPAGULE = 1024,
	SPRUCE_LOG = 1034,
	MANGROVE_LOG = 1040,
	MANGROVE_ROOTS = 1041,
	MUDDY_MANGROVE_ROOTS = 1042,
	SPRUCE_LEAVES = 1069,
	CHERRY_LEAVES = 1073,
	MANGROVE_LEAVES = 1075,
	AZALEA_LEAVES = 1076,
	FLOWERING_AZALEA_LEAVES = 1077,
	BROWN_MUSHROOM = 1145,
	RED_MUSHROOM = 1146,
	BROWN_MUSHROOM_BLOCK = 1285,
	RED_MUSHROOM_BLOCK = 1286,
	MUSHROOM_STEM = 1287,
	VINE = 1297,
	MYCELIUM = 1303,
	COCOA = 1320,
	NETHER_WART_BLOCK = 1588,
	WARPED_STEM = 1769,
	WARPED_NYLIUM = 1773,
	WARPED_FUNGUS = 1774,
	WARPED_WART_BLOCK = 1775,
	CRIMSON_STEM = 1778,
	CRIMSON_NYLIUM = 1782,
	CRIMSON_FUNGUS = 1783,
	SHROOMLIGHT = 1784,
	WEEPING_VINES = 1785,
	TWISTING_VINES = 1787,
	BEE_NEST = 1816,
	AZALEA = 1992,
	FLOWERING_AZALEA = 1993,
	MOSS_CARPET = 1994,
	MOSS_BLOCK = 1996,
	ROOTED_DIRT = 2001,
	MUD = 2002,
}
TreeDecoratorService.ID = ID

local FLOWER_IDS: { [number]: boolean } = {
	[1073] = true, -- cherry_leaves
	[1077] = true, -- flowering_azalea_leaves
	[1131] = true, [1132] = true, [1133] = true, [1134] = true,
	[1135] = true, [1136] = true, [1137] = true, [1138] = true,
	[1139] = true, [1140] = true, [1141] = true, [1142] = true,
	[1143] = true, [1144] = true, [1477] = true, [1478] = true,
	[1479] = true, [1480] = true, [1580] = true, [1991] = true,
	[1993] = true, [1995] = true,
}

local DIR_OFFSETS: { [string]: BlockPos } = {
	west = { x = -1, y = 0, z = 0 },
	east = { x = 1, y = 0, z = 0 },
	north = { x = 0, y = 0, z = -1 },
	south = { x = 0, y = 0, z = 1 },
	up = { x = 0, y = 1, z = 0 },
	down = { x = 0, y = -1, z = 0 },
}

local HORIZ_FACINGS: { { name: string, opp: string, dx: number, dz: number } } = {
	{ name = "west", opp = "east", dx = -1, dz = 0 },
	{ name = "east", opp = "west", dx = 1, dz = 0 },
	{ name = "north", opp = "south", dx = 0, dz = -1 },
	{ name = "south", opp = "north", dx = 0, dz = 1 },
}

local function posKey(x: number, y: number, z: number): string
	return tostring(x) .. "," .. tostring(y) .. "," .. tostring(z)
end

local function randFloat(rng: RandomFn?): number
	return if rng then rng() else math.random()
end

local function randInt(rng: RandomFn?, minVal: number, maxVal: number): number
	if maxVal <= minVal then
		return minVal
	end
	return minVal + math.floor(randFloat(rng) * (maxVal - minVal + 0.999999))
end

local function maxWorldHeight(ops: WorldOps): number
	return ops.maxHeight or 64
end

local function isAirAt(ops: WorldOps, x: number, y: number, z: number): boolean
	if y < 1 or y >= maxWorldHeight(ops) then
		return false
	end
	return ops.getBlock(x, y, z) == ID.AIR
end

local function shuffleList<T>(list: { T }, rng: RandomFn?): { T }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = randInt(rng, 1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

local function isDirtOrGrass(id: number): boolean
	return id == ID.GRASS_BLOCK or id == ID.DIRT or id == ID.COARSE_DIRT or id == ID.PODZOL or id == ID.ROOTED_DIRT
end

local function isReplaceableFoliageSpace(id: number): boolean
	return id == ID.AIR
		or id == ID.VINE
		or id == ID.MOSS_CARPET
		or id == ID.CRIMSON_FUNGUS
		or id == ID.WARPED_FUNGUS
		or id == ID.WEEPING_VINES
		or id == ID.TWISTING_VINES
		or id == 1776
		or id == 1789
		or id == 1107
		or id == 1108
		or id == ID.OAK_LEAVES
		or id == ID.SPRUCE_LEAVES
		or id == ID.MANGROVE_LEAVES
end

-- 1. TrunkVineDecorator: places vines around trunk logs (2/3 chance per face).
function TreeDecoratorService.applyTrunkVineDecorator(ctx: TreeContext): number
	local placed = 0
	for _, logPos in ctx.logs do
		for _, d in HORIZ_FACINGS do
			if randFloat(ctx.rng) < (2 / 3) then
				local vx, vy, vz = logPos.x + d.dx, logPos.y, logPos.z + d.dz
				if isAirAt(ctx.ops, vx, vy, vz) then
					ctx.ops.setBlock(vx, vy, vz, ID.VINE, { facing = d.opp })
					placed += 1
				end
			end
		end
	end
	return placed
end

-- 2. LeaveVineDecorator: hangs vertical vine columns below leaf edges (<= 4 extra below).
function TreeDecoratorService.applyLeaveVineDecorator(ctx: TreeContext, probability: number?): number
	local prob = probability or 0.25
	local placed = 0
	for _, leafPos in ctx.leaves do
		for _, d in HORIZ_FACINGS do
			if randFloat(ctx.rng) < prob then
				local vx, vy, vz = leafPos.x + d.dx, leafPos.y, leafPos.z + d.dz
				if isAirAt(ctx.ops, vx, vy, vz) then
					ctx.ops.setBlock(vx, vy, vz, ID.VINE, { facing = d.opp })
					placed += 1
					local rem = 4
					local cy = vy - 1
					while rem > 0 and isAirAt(ctx.ops, vx, cy, vz) do
						ctx.ops.setBlock(vx, cy, vz, ID.VINE, { facing = d.opp })
						placed += 1
						cy -= 1
						rem -= 1
					end
				end
			end
		end
	end
	return placed
end

-- 3. CocoaDecorator: places cocoa pods on lower jungle trunk logs (y - baseY <= 2).
function TreeDecoratorService.applyCocoaDecorator(ctx: TreeContext, probability: number?): number
	local prob = probability or 0.2
	if #ctx.logs == 0 or randFloat(ctx.rng) >= prob then
		return 0
	end
	local minY = ctx.logs[1].y
	for _, p in ctx.logs do
		if p.y < minY then
			minY = p.y
		end
	end
	local placed = 0
	for _, logPos in ctx.logs do
		if logPos.y - minY <= 2 then
			for _, d in HORIZ_FACINGS do
				if randFloat(ctx.rng) <= 0.25 then
					local cx, cy, cz = logPos.x - d.dx, logPos.y, logPos.z - d.dz
					if isAirAt(ctx.ops, cx, cy, cz) then
						ctx.ops.setBlock(cx, cy, cz, ID.COCOA, {
							facing = d.name,
							age = randInt(ctx.rng, 0, 2),
						})
						placed += 1
					end
				end
			end
		end
	end
	return placed
end

-- Checks vanilla 2-block flower proximity around tree base for bee nest eligibility.
function TreeDecoratorService.hasNearbyFlower(ops: WorldOps, bx: number, by: number, bz: number): boolean
	for dy = 0, 1 do
		for dx = -2, 2 do
			for dz = -2, 2 do
				if dx ~= 0 or dz ~= 0 then
					if FLOWER_IDS[ops.getBlock(bx + dx, by + dy, bz + dz)] then
						return true
					end
				end
			end
		end
	end
	return false
end

-- 4. BeehiveDecorator: attaches south-facing bee_nest under lowest leaves / lower trunk.
function TreeDecoratorService.applyBeehiveDecorator(ctx: TreeContext, probability: number?): boolean
	local prob = probability or 0.05
	if #ctx.logs == 0 or randFloat(ctx.rng) >= prob then
		return false
	end
	local minLogY, maxLogY = ctx.logs[1].y, ctx.logs[1].y
	for _, p in ctx.logs do
		if p.y < minLogY then minLogY = p.y end
		if p.y > maxLogY then maxLogY = p.y end
	end
	local targetY: number
	if #ctx.leaves > 0 then
		local firstLeafY = ctx.leaves[1].y
		for _, p in ctx.leaves do
			if p.y < firstLeafY then
				firstLeafY = p.y
			end
		end
		targetY = math.max(firstLeafY - 1, minLogY + 1)
	else
		targetY = math.min(minLogY + 1 + randInt(ctx.rng, 0, 2), maxLogY)
	end

	local spawnDirs = { "west", "east", "south" }
	local candidates: { BlockPos } = {}
	for _, logPos in ctx.logs do
		if logPos.y == targetY then
			for _, dirName in spawnDirs do
				local off = DIR_OFFSETS[dirName]
				table.insert(candidates, { x = logPos.x + off.x, y = logPos.y, z = logPos.z + off.z })
			end
		end
	end
	for _, pos in shuffleList(candidates, ctx.rng) do
		if isAirAt(ctx.ops, pos.x, pos.y, pos.z) and isAirAt(ctx.ops, pos.x, pos.y, pos.z + 1) then
			ctx.ops.setBlock(pos.x, pos.y, pos.z, ID.BEE_NEST, {
				facing = "south",
				beeCount = 2 + randInt(ctx.rng, 0, 1),
				honeyLevel = 0,
			})
			return true
		end
	end
	return false
end

local function alterPlaceBlockAt(ops: WorldOps, x: number, y: number, z: number, blockId: number): boolean
	for dy = 2, -3, -1 do
		local py = y + dy
		if py >= 1 and py < maxWorldHeight(ops) then
			local cur = ops.getBlock(x, py, z)
			if isDirtOrGrass(cur) then
				ops.setBlock(x, py, z, blockId, nil)
				return true
			end
			if cur ~= ID.AIR and dy < 0 then
				break
			end
		end
	end
	return false
end

local function alterPlaceCircle(ops: WorldOps, cx: number, cy: number, cz: number, blockId: number): number
	local changed = 0
	for dx = -2, 2 do
		for dz = -2, 2 do
			if math.abs(dx) ~= 2 or math.abs(dz) ~= 2 then
				if alterPlaceBlockAt(ops, cx + dx, cy, cz + dz, blockId) then
					changed += 1
				end
			end
		end
	end
	return changed
end

-- 5. AlterGroundDecorator: converts circular ground patches around roots/base logs (e.g. Podzol).
function TreeDecoratorService.applyAlterGroundDecorator(ctx: TreeContext, groundBlockId: number?): number
	local blockId = groundBlockId or ID.PODZOL
	local origins: { BlockPos } = {}
	if #ctx.roots == 0 then
		for _, p in ctx.logs do table.insert(origins, p) end
	elseif #ctx.logs > 0 and ctx.roots[1].y == ctx.logs[1].y then
		for _, p in ctx.logs do table.insert(origins, p) end
		for _, p in ctx.roots do table.insert(origins, p) end
	else
		for _, p in ctx.roots do table.insert(origins, p) end
	end
	if #origins == 0 then
		return 0
	end
	local baseY = origins[1].y
	for _, p in origins do
		if p.y < baseY then
			baseY = p.y
		end
	end
	local changed = 0
	for _, p in origins do
		if p.y == baseY then
			changed += alterPlaceCircle(ctx.ops, p.x - 1, p.y, p.z - 1, blockId)
			changed += alterPlaceCircle(ctx.ops, p.x + 2, p.y, p.z - 1, blockId)
			changed += alterPlaceCircle(ctx.ops, p.x - 1, p.y, p.z + 2, blockId)
			changed += alterPlaceCircle(ctx.ops, p.x + 2, p.y, p.z + 2, blockId)
			for _ = 1, 5 do
				local r = randInt(ctx.rng, 0, 63)
				local rx = r % 8
				local rz = math.floor(r / 8)
				if rx == 0 or rx == 7 or rz == 0 or rz == 7 then
					changed += alterPlaceCircle(ctx.ops, p.x - 3 + rx, p.y, p.z - 3 + rz, blockId)
				end
			end
		end
	end
	return changed
end

local function hasRequiredEmpty(ops: WorldOps, pos: BlockPos, dir: BlockPos, reqEmpty: number): boolean
	for step = 1, reqEmpty do
		if not isAirAt(ops, pos.x + dir.x * step, pos.y + dir.y * step, pos.z + dir.z * step) then
			return false
		end
	end
	return true
end

-- 6. AttachedToLeavesDecorator: attaches blocks to leaf faces with exclusion spacing.
function TreeDecoratorService.applyAttachedToLeavesDecorator(ctx: TreeContext, cfg: AttachedConfig): number
	if #ctx.leaves == 0 or #cfg.directions == 0 then
		return 0
	end
	local excluded: { [string]: boolean } = {}
	local placed = 0
	for _, leafPos in shuffleList(ctx.leaves, ctx.rng) do
		local dirName = cfg.directions[randInt(ctx.rng, 1, #cfg.directions)]
		local d = DIR_OFFSETS[dirName]
		if d then
			local tx, ty, tz = leafPos.x + d.x, leafPos.y + d.y, leafPos.z + d.z
			local key = posKey(tx, ty, tz)
			if not excluded[key]
				and randFloat(ctx.rng) < cfg.probability
				and hasRequiredEmpty(ctx.ops, leafPos, d, cfg.requiredEmptyBlocks)
			then
				for ex = -cfg.exclusionRadiusXZ, cfg.exclusionRadiusXZ do
					for ey = -cfg.exclusionRadiusY, cfg.exclusionRadiusY do
						for ez = -cfg.exclusionRadiusXZ, cfg.exclusionRadiusXZ do
							excluded[posKey(tx + ex, ty + ey, tz + ez)] = true
						end
					end
				end
				local metaCopy = if cfg.meta then table.clone(cfg.meta) else nil
				ctx.ops.setBlock(tx, ty, tz, cfg.blockId, metaCopy)
				placed += 1
			end
		end
	end
	return placed
end

-- Places 2x2 Mega Pine or Mega Spruce (MegaPineFoliagePlacer + Podzol AlterGroundDecorator).
function TreeDecoratorService.growMegaPine(
	ops: WorldOps,
	bx: number,
	by: number,
	bz: number,
	isPine: boolean?,
	rng: RandomFn?
): boolean
	local maxH = maxWorldHeight(ops)
	local trunkH = math.min(maxH - by - 3, randInt(rng, 13, 21))
	if trunkH < 8 then
		return false
	end

	local logs: { BlockPos } = {}
	local leaves: { BlockPos } = {}

	local function putLog(x: number, y: number, z: number)
		if y >= 1 and y < maxH then
			local cur = ops.getBlock(x, y, z)
			if cur == ID.AIR or isReplaceableFoliageSpace(cur) or cur == 1018 then
				ops.setBlock(x, y, z, ID.SPRUCE_LOG, { axis = "y" })
				table.insert(logs, { x = x, y = y, z = z })
			end
		end
	end

	local function putLeaf(x: number, y: number, z: number)
		if y >= 1 and y < maxH and isAirAt(ops, x, y, z) then
			ops.setBlock(x, y, z, ID.SPRUCE_LEAVES, { persistent = false })
			table.insert(leaves, { x = x, y = y, z = z })
		end
	end

	for dx = 0, 1 do
		for dz = 0, 1 do
			local under = ops.getBlock(bx + dx, by - 1, bz + dz)
			if under == ID.GRASS_BLOCK or under == ID.PODZOL or under == ID.COARSE_DIRT then
				ops.setBlock(bx + dx, by - 1, bz + dz, ID.DIRT, nil)
			end
			if isReplaceableFoliageSpace(ops.getBlock(bx + dx, by, bz + dz)) or ops.getBlock(bx + dx, by, bz + dz) == 1018 then
				ops.setBlock(bx + dx, by, bz + dz, ID.AIR, nil)
			end
		end
	end

	for dy = 0, trunkH - 1 do
		local py = by + dy
		putLog(bx, py, bz)
		if dy < trunkH - 1 then
			putLog(bx + 1, py, bz)
			putLog(bx, py, bz + 1)
			putLog(bx + 1, py, bz + 1)
		end
	end

	local topY = by + trunkH
	local crownHeight = if isPine ~= false then randInt(rng, 4, 7) else randInt(rng, 10, math.max(10, trunkH - 3))
	local prevRadius = 0
	for y = topY - crownHeight, topY + 1 do
		local distFromTop = topY + 1 - y
		local radius = math.floor((distFromTop / math.max(1, crownHeight)) * 3.5)
		local actualRadius = if distFromTop > 0 and radius == prevRadius and (y % 2 == 0) then radius + 1 else radius
		-- Double trunk offset covers 2x2 around (bx..bx+1, bz..bz+1)
		for dx = -actualRadius, actualRadius + 1 do
			for dz = -actualRadius, actualRadius + 1 do
				local adx = if dx <= 0 then math.abs(dx) else math.abs(dx - 1)
				local adz = if dz <= 0 then math.abs(dz) else math.abs(dz - 1)
				if adx + adz < 7 and (adx * adx + adz * adz <= actualRadius * actualRadius) then
					putLeaf(bx + dx, y, bz + dz)
				end
			end
		end
		prevRadius = radius
	end

	TreeDecoratorService.applyAlterGroundDecorator({
		ops = ops,
		logs = logs,
		leaves = leaves,
		roots = {},
		rng = rng,
	}, ID.PODZOL)
	return true
end

-- Places Swamp Oak with broad crown + trunk & leaf hanging vines.
function TreeDecoratorService.growSwampOak(ops: WorldOps, bx: number, by: number, bz: number, rng: RandomFn?): boolean
	local maxH = maxWorldHeight(ops)
	local trunkH = math.min(maxH - by - 3, randInt(rng, 5, 7))
	if trunkH < 4 then
		return false
	end
	local logs: { BlockPos } = {}
	local leaves: { BlockPos } = {}
	ops.setBlock(bx, by, bz, ID.AIR, nil)
	if ops.getBlock(bx, by - 1, bz) == ID.GRASS_BLOCK then
		ops.setBlock(bx, by - 1, bz, ID.DIRT, nil)
	end
	for dy = 0, trunkH - 1 do
		ops.setBlock(bx, by + dy, bz, ID.OAK_LOG, { axis = "y" })
		table.insert(logs, { x = bx, y = by + dy, z = bz })
	end
	local topY = by + trunkH
	for dy = -3, 0 do
		local r = if dy == 0 then 1 elseif dy == -1 then 2 else 3
		for dx = -r, r do
			for dz = -r, r do
				if math.abs(dx) == r and math.abs(dz) == r then
					if dy == -2 or dy == -1 then
						if randFloat(rng) < 0.35 and isAirAt(ops, bx + dx, topY + dy, bz + dz) then
							ops.setBlock(bx + dx, topY + dy, bz + dz, ID.OAK_LEAVES, { persistent = false })
							table.insert(leaves, { x = bx + dx, y = topY + dy, z = bz + dz })
						end
					end
				elseif isAirAt(ops, bx + dx, topY + dy, bz + dz) then
					ops.setBlock(bx + dx, topY + dy, bz + dz, ID.OAK_LEAVES, { persistent = false })
					table.insert(leaves, { x = bx + dx, y = topY + dy, z = bz + dz })
				end
			end
		end
	end
	local ctx: TreeContext = { ops = ops, logs = logs, leaves = leaves, roots = {}, rng = rng }
	TreeDecoratorService.applyTrunkVineDecorator(ctx)
	TreeDecoratorService.applyLeaveVineDecorator(ctx, 0.25)
	return true
end

-- Places Mangrove (prop roots + UpwardsBranchingTrunkPlacer + hanging propagules + vines).
function TreeDecoratorService.growMangrove(ops: WorldOps, bx: number, by: number, bz: number, rng: RandomFn?): boolean
	local maxH = maxWorldHeight(ops)
	local trunkOffset = randInt(rng, 1, 3)
	local trunkH = math.min(maxH - (by + trunkOffset) - 3, randInt(rng, 4, 7))
	if trunkH < 3 then
		return false
	end

	local logs: { BlockPos } = {}
	local leaves: { BlockPos } = {}
	local roots: { BlockPos } = {}

	local function placeRootBlock(x: number, y: number, z: number)
		if y >= 1 and y < maxH then
			local cur = ops.getBlock(x, y, z)
			if cur == ID.AIR or cur == ID.WATER or isReplaceableFoliageSpace(cur) then
				local rid = if cur == ID.MUD or ops.getBlock(x, y - 1, z) == ID.MUD then ID.MUDDY_MANGROVE_ROOTS else ID.MANGROVE_ROOTS
				ops.setBlock(x, y, z, rid, nil)
				table.insert(roots, { x = x, y = y, z = z })
			end
		end
	end

	ops.setBlock(bx, by, bz, ID.AIR, nil)
	-- 4 arched mangrove prop roots
	for _, d in HORIZ_FACINGS do
		local span = randInt(rng, 2, 3)
		local ry = by + trunkOffset
		local rx, rz = bx, bz
		for s = 1, span do
			rx += d.dx
			rz += d.dz
			if s > 1 then
				ry -= 1
			end
			placeRootBlock(rx, ry, rz)
		end
		while ry > by do
			ry -= 1
			placeRootBlock(rx, ry, rz)
		end
	end

	-- UpwardsBranchingTrunkPlacer
	local baseY = by + trunkOffset
	local branchAttachments: { BlockPos } = {}
	for i = 0, trunkH - 1 do
		local py = baseY + i
		local cur = ops.getBlock(bx, py, bz)
		if cur == ID.AIR or isReplaceableFoliageSpace(cur) then
			ops.setBlock(bx, py, bz, ID.MANGROVE_LOG, { axis = "y" })
			table.insert(logs, { x = bx, y = py, z = bz })
		end
		if i < trunkH - 1 and randFloat(rng) < 0.55 then
			local d = HORIZ_FACINGS[randInt(rng, 1, 4)]
			local steps = randInt(rng, 2, 4)
			local brX, brY, brZ = bx, py, bz
			for _ = 1, steps do
				brX += d.dx
				brZ += d.dz
				brY += 1
				if brY >= maxH - 2 then
					break
				end
				if isReplaceableFoliageSpace(ops.getBlock(brX, brY, brZ)) then
					ops.setBlock(brX, brY, brZ, ID.MANGROVE_LOG, { axis = "y" })
					table.insert(logs, { x = brX, y = brY, z = brZ })
					table.insert(branchAttachments, { x = brX, y = brY, z = brZ })
				end
			end
		end
		if i == trunkH - 1 then
			table.insert(branchAttachments, { x = bx, y = py + 1, z = bz })
		end
	end

	-- Random-spread style foliage attachments
	for _, att in branchAttachments do
		for dy = -1, 1 do
			local r = if dy == 1 then 1 else 2
			for dx = -r, r do
				for dz = -r, r do
					if (math.abs(dx) ~= r or math.abs(dz) ~= r or randFloat(rng) < 0.4) and isAirAt(ops, att.x + dx, att.y + dy, att.z + dz) then
						ops.setBlock(att.x + dx, att.y + dy, att.z + dz, ID.MANGROVE_LEAVES, { persistent = false })
						table.insert(leaves, { x = att.x + dx, y = att.y + dy, z = att.z + dz })
					end
				end
			end
		end
	end

	local ctx: TreeContext = { ops = ops, logs = logs, leaves = leaves, roots = roots, rng = rng }
	TreeDecoratorService.applyLeaveVineDecorator(ctx, 0.125)
	TreeDecoratorService.applyAttachedToLeavesDecorator(ctx, {
		blockId = ID.MANGROVE_PROPAGULE,
		probability = 0.14,
		exclusionRadiusXZ = 1,
		exclusionRadiusY = 0,
		requiredEmptyBlocks = 2,
		directions = { "down" },
		meta = { hanging = true, stage = 0 },
	})
	return true
end

-- Places Huge Red or Huge Brown Mushroom (HugeRedMushroomFeature / HugeBrownMushroomFeature).
function TreeDecoratorService.growHugeMushroom(ops: WorldOps, bx: number, by: number, bz: number, isRed: boolean, rng: RandomFn?): boolean
	local maxH = maxWorldHeight(ops)
	local h = randInt(rng, 4, 6)
	if randInt(rng, 0, 11) == 0 then
		h *= 2
	end
	h = math.min(h, maxH - by - 2)
	if h < 4 then
		return false
	end

	ops.setBlock(bx, by, bz, ID.AIR, nil)
	for dy = 0, h - 1 do
		if isReplaceableFoliageSpace(ops.getBlock(bx, by + dy, bz)) then
			ops.setBlock(bx, by + dy, bz, ID.MUSHROOM_STEM, { axis = "y" })
		end
	end

	if isRed then
		local capBlock = ID.RED_MUSHROOM_BLOCK
		local foliageRadius = 2
		for py = by + h - 3, by + h do
			local r = if py < by + h then foliageRadius else foliageRadius - 1
			for dx = -r, r do
				for dz = -r, r do
					local cornerX = dx == -r or dx == r
					local cornerZ = dz == -r or dz == r
					if py >= by + h or cornerX ~= cornerZ then
						local px, pz = bx + dx, bz + dz
						if isReplaceableFoliageSpace(ops.getBlock(px, py, pz)) then
							ops.setBlock(px, py, pz, capBlock, nil)
						end
					end
				end
			end
		end
	else
		local capBlock = ID.BROWN_MUSHROOM_BLOCK
		local foliageRadius = 3
		local capY = by + h
		for dx = -foliageRadius, foliageRadius do
			for dz = -foliageRadius, foliageRadius do
				local edgeX = dx == -foliageRadius or dx == foliageRadius
				local edgeZ = dz == -foliageRadius or dz == foliageRadius
				if not (edgeX and edgeZ) then
					local px, pz = bx + dx, bz + dz
					if isReplaceableFoliageSpace(ops.getBlock(px, capY, pz)) then
						ops.setBlock(px, capY, pz, capBlock, nil)
					end
				end
			end
		end
	end
	return true
end

-- Places Huge Crimson or Warped Fungus (HugeFungusFeature).
function TreeDecoratorService.growHugeFungus(ops: WorldOps, bx: number, by: number, bz: number, isWarped: boolean, rng: RandomFn?): boolean
	local maxH = maxWorldHeight(ops)
	local h = randInt(rng, 4, 13)
	if randInt(rng, 0, 11) == 0 then
		h *= 2
	end
	h = math.min(h, maxH - by - 2)
	if h < 4 then
		return false
	end

	local stemId = if isWarped then ID.WARPED_STEM else ID.CRIMSON_STEM
	local hatId = if isWarped then ID.WARPED_WART_BLOCK else ID.NETHER_WART_BLOCK
	local isMega = randFloat(rng) < 0.06
	local stemHalf = if isMega then 1 else 0

	ops.setBlock(bx, by, bz, ID.AIR, nil)
	for sx = -stemHalf, stemHalf do
		for sz = -stemHalf, stemHalf do
			local corner = isMega and math.abs(sx) == stemHalf and math.abs(sz) == stemHalf
			for dy = 0, h - 1 do
				if not corner or randFloat(rng) < 0.1 then
					local px, py, pz = bx + sx, by + dy, bz + sz
					if py < maxH and isReplaceableFoliageSpace(ops.getBlock(px, py, pz)) then
						ops.setBlock(px, py, pz, stemId, { axis = "y" })
					end
				end
			end
		end
	end

	local hatHeight = math.min(randInt(rng, 5, 5 + math.floor(h / 3)), h)
	local hatStart = h - hatHeight
	for dy = hatStart, h do
		local py = by + dy
		if py < maxH then
			local r = if dy < h - randInt(rng, 0, 2) then 2 else 1
			if hatHeight > 8 and dy < hatStart + 4 then
				r = 3
			end
			if isMega then
				r += 1
			end
			for dx = -r, r do
				for dz = -r, r do
					local edgeX = dx == -r or dx == r
					local edgeZ = dz == -r or dz == r
					local inner = not edgeX and not edgeZ and dy ~= h
					local corner = edgeX and edgeZ
					local lowRing = dy < hatStart + 3
					local px, pz = bx + dx, bz + dz
					if isReplaceableFoliageSpace(ops.getBlock(px, py, pz)) then
						if lowRing then
							if not inner and (ops.getBlock(px, py - 1, pz) == hatId or randFloat(rng) < 0.15) then
								ops.setBlock(px, py, pz, hatId, nil)
								if not isWarped and randInt(rng, 0, 10) == 0 and isAirAt(ops, px, py - 1, pz) then
									ops.setBlock(px, py - 1, pz, ID.WEEPING_VINES, nil)
								end
							end
						else
							local decChance = if inner then 0.1 elseif corner then 0.01 else 0.0005
							local hatChance = if inner then 0.2 elseif corner then 0.7 else 0.98
							local vineChance = if not isWarped then (if inner then 0.1 elseif corner then 0.083 else 0.07) else 0
							if randFloat(rng) < decChance then
								ops.setBlock(px, py, pz, ID.SHROOMLIGHT, nil)
							elseif randFloat(rng) < hatChance then
								ops.setBlock(px, py, pz, hatId, nil)
								if vineChance > 0 and randFloat(rng) < vineChance then
									local len = randInt(rng, 1, 5)
									for vy = 1, len do
										if isAirAt(ops, px, py - vy, pz) then
											ops.setBlock(px, py - vy, pz, ID.WEEPING_VINES, nil)
										else
											break
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end
	return true
end

-- Applies canonical MC decorators for Oak/Birch/Cherry, Jungle, MegaSpruce, and Azalea trees.
function TreeDecoratorService.decorateTree(kind: string, ctx: TreeContext, originPos: BlockPos): number
	local total = 0
	if kind == "jungle" then
		total += TreeDecoratorService.applyTrunkVineDecorator(ctx)
		total += TreeDecoratorService.applyLeaveVineDecorator(ctx, 0.25)
		total += TreeDecoratorService.applyCocoaDecorator(ctx, 0.2)
	elseif kind == "oak" or kind == "birch" or kind == "cherry" then
		if TreeDecoratorService.hasNearbyFlower(ctx.ops, originPos.x, originPos.y, originPos.z) then
			if TreeDecoratorService.applyBeehiveDecorator(ctx, 0.05) then
				total += 1
			end
		end
	elseif kind == "azalea" then
		total += TreeDecoratorService.applyAttachedToLeavesDecorator(ctx, {
			blockId = ID.MOSS_CARPET,
			probability = 0.22,
			exclusionRadiusXZ = 1,
			exclusionRadiusY = 0,
			requiredEmptyBlocks = 1,
			directions = { "up" },
			meta = nil,
		})
		for dx = -2, 2 do
			for dz = -2, 2 do
				if (dx ~= 0 or dz ~= 0) and randFloat(ctx.rng) < 0.2 then
					local gx, gz = originPos.x + dx, originPos.z + dz
					local below = ctx.ops.getBlock(gx, originPos.y - 1, gz)
					if (below == ID.GRASS_BLOCK or below == ID.MOSS_BLOCK or below == ID.DIRT) and isAirAt(ctx.ops, gx, originPos.y, gz) then
						ctx.ops.setBlock(gx, originPos.y, gz, ID.MOSS_CARPET, nil)
						total += 1
					end
				end
			end
		end
	elseif kind == "mega_spruce" or kind == "mega_pine" then
		total += TreeDecoratorService.applyAlterGroundDecorator(ctx, ID.PODZOL)
	end
	return total
end

return TreeDecoratorService
