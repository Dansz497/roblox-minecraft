--!strict
-- Authoritative Minecraft 1.21.1 fire simulation (FireBlock, BaseFireBlock, SoulFireBlock,
-- TntBlock, PrimedTnt, Campfire/Candle ignition, and PortalShape obsidian ignition).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local FlammabilityData = require(ReplicatedStorage.Shared.data.FlammabilityData)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)

local CHUNK_SIZE = McConstants.CHUNK_SIZE
local HEIGHT = McConstants.CHUNK_HEIGHT
local BSIZE = McConstants.BLOCK_SIZE

local MAX_FIRE_TICKS_PER_STEP = 64
local MAX_ACTIVE_FIRES = 280
local DEFAULT_TNT_FUSE = 80 -- PrimedTnt.DEFAULT_FUSE_TIME = 80 ticks (4.0s)

local DIRS: { { number } } = {
	{ 1, 0, 0 }, { -1, 0, 0 },
	{ 0, 1, 0 }, { 0, -1, 0 },
	{ 0, 0, 1 }, { 0, 0, -1 },
}

export type Deps = {
	getBlock: (bx: number, by: number, bz: number) -> number,
	setBlock: (bx: number, by: number, bz: number, newId: number) -> (),
	isChunkLoadedForBlock: (bx: number, bz: number) -> boolean,
	syncBlockVisual: (bx: number, by: number, bz: number) -> (),
	explode: (centerWorldPos: Vector3, radiusBlocks: number) -> (),
	onTntExplode: (centerWorldPos: Vector3) -> (),
}

type PendingFireEntry = {
	bx: number,
	by: number,
	bz: number,
	dueTick: number,
}

type PrimedTntEntry = {
	part: Part,
	fuseTicks: number,
}

local FireSystem = {}

local deps: Deps? = nil
local fireTick = 0
local activeFireCount = 0
local firePending: { [string]: PendingFireEntry } = {}
local fireAges: { [string]: number } = {}
local pendingPlaceAge: { [string]: number } = {}
local unlitCampfires: { [string]: boolean } = {}
local litCandles: { [string]: boolean } = {}
local primedTnts: { PrimedTntEntry } = {}
local clearingPortals = false

local function coordKey(bx: number, by: number, bz: number): string
	return string.format("%d,%d,%d", bx, by, bz)
end

local function isSturdyTopFace(id: number): boolean
	local def = BlockData.get(id)
	return def ~= nil and def.solid == true and not BlockData.isFluid(id)
end

local function hasFlammableNeighbor(bx: number, by: number, bz: number): boolean
	local d = deps
	if not d then return false end
	for _, dir in DIRS do
		if FlammabilityData.canBurn(d.getBlock(bx + dir[1], by + dir[2], bz + dir[3])) then
			return true
		end
	end
	return false
end

local function getMaxNeighborIgniteOdds(bx: number, by: number, bz: number): number
	local d = deps
	if not d then return 0 end
	local best = 0
	for _, dir in DIRS do
		local odds = FlammabilityData.getIgniteOdds(d.getBlock(bx + dir[1], by + dir[2], bz + dir[3]))
		if odds > best then
			best = odds
		end
	end
	return best
end

function FireSystem.init(worldDeps: Deps)
	deps = worldDeps
end

function FireSystem.getFireBlockFor(bx: number, by: number, bz: number): number
	local d = deps
	if not d then return BlockData.FIRE end
	local belowId = d.getBlock(bx, by - 1, bz)
	if FlammabilityData.isSoulFireBase(belowId) then
		return BlockData.SOUL_FIRE
	end
	return BlockData.FIRE
end

function FireSystem.canSurviveFire(fireId: number, bx: number, by: number, bz: number): boolean
	local d = deps
	if not d or by < 1 or by >= HEIGHT then
		return false
	end
	local belowId = d.getBlock(bx, by - 1, bz)
	if fireId == BlockData.SOUL_FIRE then
		return FlammabilityData.isSoulFireBase(belowId)
	end
	return isSturdyTopFace(belowId) or hasFlammableNeighbor(bx, by, bz)
end

function FireSystem.isBlockLit(bx: number, by: number, bz: number, blockId: number): boolean
	local key = coordKey(bx, by, bz)
	if FlammabilityData.isCampfire(blockId) then
		return unlitCampfires[key] ~= true
	elseif FlammabilityData.isCandle(blockId) then
		return litCandles[key] == true
	end
	return false
end

function FireSystem.setBlockLit(bx: number, by: number, bz: number, lit: boolean): boolean
	local d = deps
	if not d then return false end
	local id = d.getBlock(bx, by, bz)
	local key = coordKey(bx, by, bz)
	local changed = false
	if FlammabilityData.isCampfire(id) then
		local prevLit = unlitCampfires[key] ~= true
		if lit and d.getBlock(bx, by + 1, bz) == BlockData.WATER then
			return false
		end
		if prevLit ~= lit then
			unlitCampfires[key] = if lit then nil else true
			changed = true
		end
	elseif FlammabilityData.isCandle(id) then
		local prevLit = litCandles[key] == true
		if lit and d.getBlock(bx, by + 1, bz) == BlockData.WATER then
			return false
		end
		if prevLit ~= lit then
			litCandles[key] = if lit then true else nil
			changed = true
		end
	end
	if changed then
		d.syncBlockVisual(bx, by, bz)
	end
	return changed
end

-- PortalShape.java: detects and fills an empty 2..21 x 3..21 Obsidian portal frame.
local function isPortalEmpty(id: number): boolean
	return id == BlockData.AIR or id == BlockData.FIRE or id == BlockData.SOUL_FIRE or id == BlockData.NETHER_PORTAL
end

type PortalShapeRect = {
	blx: number,
	bly: number,
	blz: number,
	width: number,
	height: number,
	portalCount: number,
}

local function findPortalShapeAlongAxis(bx: number, by: number, bz: number, rdx: number, rdz: number): PortalShapeRect?
	local d = deps
	if not d then return nil end

	local y = by
	local minY = math.max(1, by - 21)
	while y > minY and isPortalEmpty(d.getBlock(bx, y - 1, bz)) do
		y -= 1
	end

	local leftDist = -1
	for i = 0, 21 do
		local tx = bx - rdx * i
		local tz = bz - rdz * i
		local cur = d.getBlock(tx, y, tz)
		if not isPortalEmpty(cur) then
			if cur == BlockData.OBSIDIAN then
				leftDist = i - 1
			end
			break
		end
		if d.getBlock(tx, y - 1, tz) ~= BlockData.OBSIDIAN then
			break
		end
	end
	if leftDist < 0 then return nil end

	local blx = bx - rdx * leftDist
	local blz = bz - rdz * leftDist

	local width = 0
	for i = 0, 21 do
		local tx = blx + rdx * i
		local tz = blz + rdz * i
		local cur = d.getBlock(tx, y, tz)
		if not isPortalEmpty(cur) then
			if cur == BlockData.OBSIDIAN then
				width = i
			end
			break
		end
		if d.getBlock(tx, y - 1, tz) ~= BlockData.OBSIDIAN then
			break
		end
	end
	if width < 2 or width > 21 then return nil end

	local height = 0
	local portalCount = 0
	for h = 0, 21 do
		local py = y + h
		if py >= HEIGHT - 1 then break end
		if d.getBlock(blx - rdx, py, blz - rdz) ~= BlockData.OBSIDIAN then
			height = h
			break
		end
		if d.getBlock(blx + rdx * width, py, blz + rdz * width) ~= BlockData.OBSIDIAN then
			height = h
			break
		end
		local rowBlocked = false
		for w = 0, width - 1 do
			local cid = d.getBlock(blx + rdx * w, py, blz + rdz * w)
			if not isPortalEmpty(cid) then
				height = h
				rowBlocked = true
				break
			end
			if cid == BlockData.NETHER_PORTAL then
				portalCount += 1
			end
		end
		if rowBlocked then break end
	end

	if height < 3 or height > 21 then return nil end
	for w = 0, width - 1 do
		if d.getBlock(blx + rdx * w, y + height, blz + rdz * w) ~= BlockData.OBSIDIAN then
			return nil
		end
	end
	if portalCount > 0 and portalCount ~= width * height then
		return nil
	end
	return {
		blx = blx,
		bly = y,
		blz = blz,
		width = width,
		height = height,
		portalCount = portalCount,
	}
end

local function tryActivateEmptyPortalAt(bx: number, by: number, bz: number): boolean
	local d = deps
	if not d then return false end
	local hasObsidianNeighbor = false
	for _, dir in DIRS do
		if d.getBlock(bx + dir[1], by + dir[2], bz + dir[3]) == BlockData.OBSIDIAN then
			hasObsidianNeighbor = true
			break
		end
	end
	if not hasObsidianNeighbor then return false end

	for _, axis in { { -1, 0 }, { 0, 1 } } do
		local rect = findPortalShapeAlongAxis(bx, by, bz, axis[1], axis[2])
		if rect and rect.portalCount == 0 then
			for py = 0, rect.height - 1 do
				for pw = 0, rect.width - 1 do
					d.setBlock(rect.blx + axis[1] * pw, rect.bly + py, rect.blz + axis[2] * pw, BlockData.NETHER_PORTAL)
				end
			end
			return true
		end
	end
	return false
end

local function scheduleFireTick(bx: number, by: number, bz: number)
	local key = coordKey(bx, by, bz)
	firePending[key] = {
		bx = bx,
		by = by,
		bz = bz,
		dueTick = fireTick + 30 + math.random(0, 9), -- FireBlock.getFireTickDelay
	}
end

local function setFireWithAge(bx: number, by: number, bz: number, age: number)
	local d = deps
	if not d or by < 1 or by >= HEIGHT or not d.isChunkLoadedForBlock(bx, bz) then
		return
	end
	local fireId = FireSystem.getFireBlockFor(bx, by, bz)
	if fireId == BlockData.FIRE then
		if activeFireCount >= MAX_ACTIVE_FIRES then
			return
		end
		pendingPlaceAge[coordKey(bx, by, bz)] = math.clamp(age, 0, 15)
	end
	d.setBlock(bx, by, bz, fireId)
end

local function checkBurnOut(nx: number, ny: number, nz: number, chanceBound: number, curAge: number)
	local d = deps
	if not d or ny < 1 or ny >= HEIGHT or not d.isChunkLoadedForBlock(nx, nz) then
		return
	end
	local nbId = d.getBlock(nx, ny, nz)
	local burnOdds = FlammabilityData.getBurnOdds(nbId)
	if burnOdds <= 0 or math.random(0, chanceBound - 1) >= burnOdds then
		return
	end

	if nbId == BlockData.TNT then
		d.setBlock(nx, ny, nz, BlockData.AIR)
		FireSystem.spawnPrimedTnt(nx, ny, nz, DEFAULT_TNT_FUSE, true)
		return
	end

	if math.random(0, curAge + 9) < 5 then
		local newAge = math.min(15, curAge + math.floor(math.random(0, 4) / 4))
		setFireWithAge(nx, ny, nz, newAge)
	else
		d.setBlock(nx, ny, nz, BlockData.AIR)
	end
end

local function processFireCell(bx: number, by: number, bz: number)
	local d = deps
	if not d or by < 1 or by >= HEIGHT or not d.isChunkLoadedForBlock(bx, bz) then
		return
	end
	if d.getBlock(bx, by, bz) ~= BlockData.FIRE then
		return
	end
	if not FireSystem.canSurviveFire(BlockData.FIRE, bx, by, bz) then
		d.setBlock(bx, by, bz, BlockData.AIR)
		return
	end

	scheduleFireTick(bx, by, bz)

	local belowId = d.getBlock(bx, by - 1, bz)
	local infiniburn = FlammabilityData.isInfiniburn(belowId)
	local key = coordKey(bx, by, bz)
	local age = fireAges[key] or 0
	local nextAge = math.min(15, age + math.floor(math.random(0, 2) / 2))
	if nextAge ~= age then
		fireAges[key] = nextAge
	end

	if not infiniburn then
		if not hasFlammableNeighbor(bx, by, bz) then
			if not isSturdyTopFace(belowId) or age > 3 then
				d.setBlock(bx, by, bz, BlockData.AIR)
			end
			return
		end
		if age == 15 and math.random(0, 3) == 0 and not FlammabilityData.canBurn(belowId) then
			d.setBlock(bx, by, bz, BlockData.AIR)
			return
		end
	end

	checkBurnOut(bx + 1, by, bz, 300, age)
	checkBurnOut(bx - 1, by, bz, 300, age)
	checkBurnOut(bx, by - 1, bz, 250, age)
	checkBurnOut(bx, by + 1, bz, 250, age)
	checkBurnOut(bx, by, bz + 1, 300, age)
	checkBurnOut(bx, by, bz - 1, 300, age)

	-- FireBlock.tick 3x6x3 spread volume (Normal difficulty = +14)
	for dx = -1, 1 do
		for dz = -1, 1 do
			for dy = -1, 4 do
				if dx == 0 and dy == 0 and dz == 0 then continue end
				local tx, ty, tz = bx + dx, by + dy, bz + dz
				if ty < 1 or ty >= HEIGHT or not d.isChunkLoadedForBlock(tx, tz) then continue end
				if d.getBlock(tx, ty, tz) ~= BlockData.AIR then continue end

				local igniteOdds = getMaxNeighborIgniteOdds(tx, ty, tz)
				if igniteOdds <= 0 then continue end

				local bound = 100
				if dy > 1 then
					bound += (dy - 1) * 100
				end
				local spreadOdds = math.floor((igniteOdds + 40 + 14) / (age + 30))
				if spreadOdds > 0 and math.random(0, bound) <= spreadOdds then
					local spreadAge = math.min(15, age + math.floor(math.random(0, 4) / 4))
					setFireWithAge(tx, ty, tz, spreadAge)
				end
			end
		end
	end
end

function FireSystem.onBlockChanged(bx: number, by: number, bz: number, newId: number)
	local d = deps
	if not d then return end
	local key = coordKey(bx, by, bz)

	if fireAges[key] ~= nil and newId ~= BlockData.FIRE then
		fireAges[key] = nil
		activeFireCount = math.max(0, activeFireCount - 1)
	end
	if newId ~= BlockData.FIRE then
		firePending[key] = nil
		pendingPlaceAge[key] = nil
	end
	if not FlammabilityData.isCampfire(newId) then
		unlitCampfires[key] = nil
	end
	if not FlammabilityData.isCandle(newId) then
		litCandles[key] = nil
	end

	if newId == BlockData.FIRE then
		local inherited = pendingPlaceAge[key]
		pendingPlaceAge[key] = nil
		if fireAges[key] == nil then
			activeFireCount += 1
		end
		fireAges[key] = inherited or 0
		scheduleFireTick(bx, by, bz)
	elseif newId == BlockData.WATER and by >= 1 and by < HEIGHT then
		local belowId = d.getBlock(bx, by - 1, bz)
		if FlammabilityData.isCampfire(belowId) or FlammabilityData.isCandle(belowId) then
			FireSystem.setBlockLit(bx, by - 1, bz, false)
		end
	end

	-- Update adjacent fires and portals when structure/flammability changes (updateShape)
	local portalQueue: { { number } } = {}
	local seenPortal: { [string]: boolean } = {}
	for _, dir in DIRS do
		local nx, ny, nz = bx + dir[1], by + dir[2], bz + dir[3]
		if ny >= 1 and ny < HEIGHT and d.isChunkLoadedForBlock(nx, nz) then
			local nid = d.getBlock(nx, ny, nz)
			if nid == BlockData.FIRE then
				if not FireSystem.canSurviveFire(BlockData.FIRE, nx, ny, nz) then
					d.setBlock(nx, ny, nz, BlockData.AIR)
				end
			elseif nid == BlockData.SOUL_FIRE then
				if not FireSystem.canSurviveFire(BlockData.SOUL_FIRE, nx, ny, nz) then
					d.setBlock(nx, ny, nz, BlockData.AIR)
				end
			elseif not clearingPortals and nid == BlockData.NETHER_PORTAL and newId ~= BlockData.NETHER_PORTAL then
				local pk = coordKey(nx, ny, nz)
				if not seenPortal[pk] then
					seenPortal[pk] = true
					table.insert(portalQueue, { nx, ny, nz })
				end
			end
		end
	end

	if #portalQueue > 0 then
		clearingPortals = true
		local head = 1
		while head <= #portalQueue do
			local pos = portalQueue[head]
			head += 1
			local px, py, pz = pos[1], pos[2], pos[3]
			if d.getBlock(px, py, pz) == BlockData.NETHER_PORTAL then
				local validX = findPortalShapeAlongAxis(px, py, pz, -1, 0)
				local validZ = if validX then nil else findPortalShapeAlongAxis(px, py, pz, 0, 1)
				if not validX and not validZ then
					d.setBlock(px, py, pz, BlockData.AIR)
					for _, dir in DIRS do
						local anx, any, anz = px + dir[1], py + dir[2], pz + dir[3]
						if any >= 1 and any < HEIGHT and d.isChunkLoadedForBlock(anx, anz)
							and d.getBlock(anx, any, anz) == BlockData.NETHER_PORTAL
						then
							local apk = coordKey(anx, any, anz)
							if not seenPortal[apk] then
								seenPortal[apk] = true
								table.insert(portalQueue, { anx, any, anz })
							end
						end
					end
				end
			end
		end
		clearingPortals = false
	end
end

function FireSystem.spawnPrimedTnt(bx: number, by: number, bz: number, fuseTicks: number?, playIgniteSound: boolean?): Part?
	local d = deps
	if not d then return nil end
	local projFolder = workspace:FindFirstChild("Projectiles")
	if not projFolder then
		local f = Instance.new("Folder")
		f.Name = "Projectiles"
		f.Parent = workspace
		projFolder = f
	end

	local sx, sy, sz = McConstants.blockToStud(bx, by, bz)
	local part = Instance.new("Part")
	part.Name = "PrimedTnt"
	part.Size = Vector3.one * (BSIZE * 0.96)
	part.Position = Vector3.new(sx, sy, sz)
	part.Color = Color3.fromRGB(210, 58, 52)
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = false
	part.CanCollide = true
	part.CanQuery = false
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("PrimedTnt", true)

	local ang = math.random() * math.pi * 2
	part.AssemblyLinearVelocity = Vector3.new(-math.sin(ang) * 1.4, 9.5, -math.cos(ang) * 1.4)
	part.Parent = projFolder

	local entry: PrimedTntEntry = {
		part = part,
		fuseTicks = fuseTicks or DEFAULT_TNT_FUSE,
	}
	table.insert(primedTnts, entry)
	return part
end

-- FlintAndSteelItem.useOn + FireChargeItem.useOn + TntBlock.useItemOn + BaseFireBlock.canBePlacedAt
function FireSystem.tryIgniteTarget(
	bx: number,
	by: number,
	bz: number,
	px: number,
	py: number,
	pz: number,
	igniteEffectKind: string?
): (boolean, string?, Vector3?)
	local d = deps
	if not d or by < 1 or by >= HEIGHT then
		return false, nil, nil
	end
	local effectKind = igniteEffectKind or "FireCharge"

	local clickedId = d.getBlock(bx, by, bz)
	if clickedId == BlockData.TNT then
		d.setBlock(bx, by, bz, BlockData.AIR)
		FireSystem.spawnPrimedTnt(bx, by, bz, DEFAULT_TNT_FUSE, true)
		return true, "TntPrime", Vector3.new(McConstants.blockToStud(bx, by, bz))
	elseif FlammabilityData.isCampfire(clickedId) or FlammabilityData.isCandle(clickedId) then
		if not FireSystem.isBlockLit(bx, by, bz, clickedId) then
			if FireSystem.setBlockLit(bx, by, bz, true) then
				return true, effectKind, Vector3.new(McConstants.blockToStud(bx, by, bz))
			end
		end
	end

	local manhattan = math.abs(px - bx) + math.abs(py - by) + math.abs(pz - bz)
	if manhattan ~= 1 or py < 1 or py >= HEIGHT then
		return false, nil, nil
	end
	if not d.isChunkLoadedForBlock(px, pz) then
		return false, nil, nil
	end
	if d.getBlock(px, py, pz) ~= BlockData.AIR then
		return false, nil, nil
	end

	if tryActivateEmptyPortalAt(px, py, pz) then
		return true, effectKind, Vector3.new(McConstants.blockToStud(px, py, pz))
	end

	local fireId = FireSystem.getFireBlockFor(px, py, pz)
	if FireSystem.canSurviveFire(fireId, px, py, pz) then
		d.setBlock(px, py, pz, fireId)
		return true, effectKind, Vector3.new(McConstants.blockToStud(px, py, pz))
	end

	return false, nil, nil
end

function FireSystem.tryUseFireChargeOnBlock(bx: number, by: number, bz: number, px: number, py: number, pz: number): (boolean, string?, Vector3?)
	return FireSystem.tryIgniteTarget(bx, by, bz, px, py, pz, "FireCharge")
end

function FireSystem.extinguishNear(bx: number, by: number, bz: number, radiusBlocks: number)
	local d = deps
	if not d then return end
	local r = math.max(1, math.floor(radiusBlocks))
	for dy = -2, 2 do
		local py = by + dy
		if py >= 1 and py < HEIGHT then
			for dx = -r, r do
				for dz = -r, r do
					if dx * dx + dz * dz <= r * r + 1 then
						local tx, tz = bx + dx, bz + dz
						local bid = d.getBlock(tx, py, tz)
						if FlammabilityData.isFire(bid) then
							d.setBlock(tx, py, tz, BlockData.AIR)
						elseif FlammabilityData.isCampfire(bid) or FlammabilityData.isCandle(bid) then
							FireSystem.setBlockLit(tx, py, tz, false)
						end
					end
				end
			end
		end
	end
end

function FireSystem.tick()
	local d = deps
	if not d then return end
	fireTick += 1

	local dueKeys: { string } = {}
	for k, entry in firePending do
		if entry.dueTick <= fireTick then
			table.insert(dueKeys, k)
			if #dueKeys >= MAX_FIRE_TICKS_PER_STEP then
				break
			end
		end
	end
	if #dueKeys > 0 then
		local batch: { PendingFireEntry } = table.create(#dueKeys)
		for _, k in dueKeys do
			local entry = firePending[k]
			firePending[k] = nil
			if entry then
				table.insert(batch, entry)
			end
		end
		for _, entry in batch do
			processFireCell(entry.bx, entry.by, entry.bz)
		end
	end

	-- Tick primed TNT fuses (20 TPS)
	for i = #primedTnts, 1, -1 do
		local entry = primedTnts[i]
		local part = entry.part
		if not part.Parent or part.Position.Y < -64 then
			if part.Parent then
				part:Destroy()
			end
			table.remove(primedTnts, i)
			continue
		end

		entry.fuseTicks -= 1
		if entry.fuseTicks <= 0 then
			local pos = part.Position
			part:Destroy()
			table.remove(primedTnts, i)
			d.explode(pos, 4.0)
			d.onTntExplode(pos)
		else
			local flashWhite = (math.floor(entry.fuseTicks / 5) % 2) == 0
			part.Color = if flashWhite then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(210, 58, 52)
			part.Material = if flashWhite then Enum.Material.Neon else Enum.Material.SmoothPlastic
			if entry.fuseTicks <= 10 then
				local swell = 1 + (10 - entry.fuseTicks) * 0.035
				part.Size = Vector3.one * (BSIZE * 0.96 * swell)
			end
		end
	end
end

function FireSystem.pruneSlot(targetSlot: number, slotForChunk: (cx: number) -> number)
	local function pruneMap(map: { [string]: any })
		local dropKeys: { string } = {}
		for k in map do
			local sbx = string.match(k, "^(%-?%d+),")
			local bx = if sbx then tonumber(sbx) else nil
			if bx and slotForChunk(math.floor(bx / CHUNK_SIZE)) == targetSlot then
				table.insert(dropKeys, k)
			end
		end
		for _, k in dropKeys do
			map[k] = nil
		end
	end

	pruneMap(firePending)
	pruneMap(fireAges)
	pruneMap(pendingPlaceAge)
	pruneMap(unlitCampfires)
	pruneMap(litCandles)

	local recomputed = 0
	for _ in fireAges do
		recomputed += 1
	end
	activeFireCount = recomputed

	for i = #primedTnts, 1, -1 do
		local part = primedTnts[i].part
		local bx = math.floor(part.Position.X / BSIZE)
		if slotForChunk(math.floor(bx / CHUNK_SIZE)) == targetSlot or not part.Parent then
			if part.Parent then
				part:Destroy()
			end
			table.remove(primedTnts, i)
		end
	end
end

return FireSystem
