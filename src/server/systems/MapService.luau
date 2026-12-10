--!strict
-- Authoritative Minecraft 1.21.1 Filled Map service (MapItem.java + MapItemSavedData.java).
-- Manages 64x64 sampled RGB map terrain caches, grid snapping, zoom/lock, player markers, and MapSync replication.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local Remotes = require(script.Parent.Parent.network.Remotes)

local GRID_SIZE = 64
local PIXEL_COUNT = GRID_SIZE * GRID_SIZE
local MAX_SCALE = 4
local REVEAL_RADIUS_BLOCKS = 128

local FILLED_MAP_ID = if InventoryTypes.ByName.filled_map then InventoryTypes.ByName.filled_map.id else 3130

export type MapDeps = {
	getTopSurfaceColorAt: (worldId: string, wx: number, wz: number) -> (Color3?, number?),
}

export type PlayerMarker = {
	userId: number,
	name: string,
	nx: number,
	nz: number,
	yawDeg: number,
	offMap: boolean,
}

export type MapData = {
	mapId: number,
	worldId: string,
	dimension: string,
	centerX: number,
	centerZ: number,
	scale: number,
	locked: boolean,
	gridSize: number,
	pixels: buffer, -- GRID_SIZE * GRID_SIZE * 4 RGBA bytes (alpha 0 = unexplored, 255 = explored)
	version: number,
	cachedHexVersion: number,
	cachedPixelsHex: string,
	markers: { [number]: PlayerMarker },
}

export type MapSyncPayload = {
	mapId: number,
	worldId: string,
	dimension: string,
	centerX: number,
	centerZ: number,
	scale: number,
	locked: boolean,
	gridSize: number,
	version: number,
	pixelsHex: string?,
	marker: PlayerMarker?,
	markers: { PlayerMarker },
}

local MapService = {}

local deps: MapDeps? = nil
local maps: { [number]: MapData } = {}
local nextMapId = 0
local lastPlayerSync: { [Player]: { [number]: { version: number, nx: number, nz: number, yaw: number } } } = {}
local removingConn: RBXScriptConnection? = nil

-- Fast 0..255 -> 2-char lowercase hex lookup
local HEX_BYTE: { [number]: string } = {}
for b = 0, 255 do
	HEX_BYTE[b] = string.format("%02x", b)
end

local function encodePixelsHex(buf: buffer): string
	local parts = table.create(PIXEL_COUNT)
	for i = 0, PIXEL_COUNT - 1 do
		local off = i * 4
		local a = buffer.readu8(buf, off + 3)
		if a == 0 then
			parts[i + 1] = "------"
		else
			local r = buffer.readu8(buf, off)
			local g = buffer.readu8(buf, off + 1)
			local b = buffer.readu8(buf, off + 2)
			parts[i + 1] = HEX_BYTE[r] .. HEX_BYTE[g] .. HEX_BYTE[b]
		end
	end
	return table.concat(parts)
end

local function getOrBuildPixelsHex(data: MapData): string
	if data.cachedHexVersion ~= data.version then
		data.cachedPixelsHex = encodePixelsHex(data.pixels)
		data.cachedHexVersion = data.version
	end
	return data.cachedPixelsHex
end

local function snapMapCenter(x: number, z: number, scale: number): (number, number)
	local size = 128 * bit32.lshift(1, scale)
	local gx = math.floor((x + 64) / size)
	local gz = math.floor((z + 64) / size)
	return gx * size + size * 0.5 - 64, gz * size + size * 0.5 - 64
end

local function buildMarkersList(data: MapData): { PlayerMarker }
	local out: { PlayerMarker } = {}
	for _, m in data.markers do
		table.insert(out, m)
	end
	return out
end

local function syncToPlayer(player: Player, data: MapData, selfMarker: PlayerMarker?, forceFull: boolean?)
	if not player.Parent then
		return
	end
	local pCache = lastPlayerSync[player]
	if not pCache then
		pCache = {}
		lastPlayerSync[player] = pCache
	end
	local prev = pCache[data.mapId]
	local needPixels = forceFull == true or prev == nil or prev.version ~= data.version

	local qnx = if selfMarker then math.round(selfMarker.nx * 128) else 0
	local qnz = if selfMarker then math.round(selfMarker.nz * 128) else 0
	local qyaw = if selfMarker then math.round(selfMarker.yawDeg) else 0

	if not needPixels and prev and prev.nx == qnx and prev.nz == qnz and prev.yaw == qyaw then
		return
	end

	pCache[data.mapId] = {
		version = data.version,
		nx = qnx,
		nz = qnz,
		yaw = qyaw,
	}

	local payload: MapSyncPayload = {
		mapId = data.mapId,
		worldId = data.worldId,
		dimension = data.dimension,
		centerX = data.centerX,
		centerZ = data.centerZ,
		scale = data.scale,
		locked = data.locked,
		gridSize = data.gridSize,
		version = data.version,
		pixelsHex = if needPixels then getOrBuildPixelsHex(data) else nil,
		marker = selfMarker,
		markers = buildMarkersList(data),
	}
	Remotes.MapSync:FireClient(player, payload)
end

function MapService.init(newDeps: MapDeps)
	deps = newDeps
	if not removingConn then
		removingConn = Players.PlayerRemoving:Connect(function(player: Player)
			lastPlayerSync[player] = nil
			for _, data in maps do
				data.markers[player.UserId] = nil
			end
		end)
	end
end

function MapService.createFilledMap(
	worldId: string,
	dimension: string,
	centerX: number,
	centerZ: number,
	scale: number?
): (number, InventoryTypes.ItemStack)
	nextMapId += 1
	local mapId = nextMapId
	local s = math.clamp(math.floor(scale or 0), 0, MAX_SCALE)
	local sx, sz = snapMapCenter(centerX, centerZ, s)

	local data: MapData = {
		mapId = mapId,
		worldId = worldId,
		dimension = dimension,
		centerX = sx,
		centerZ = sz,
		scale = s,
		locked = false,
		gridSize = GRID_SIZE,
		pixels = buffer.create(PIXEL_COUNT * 4),
		version = 1,
		cachedHexVersion = 0,
		cachedPixelsHex = "",
		markers = {},
	}
	maps[mapId] = data

	local stack: InventoryTypes.ItemStack = {
		itemId = FILLED_MAP_ID,
		count = 1,
		mapId = mapId,
		mapScale = s,
		mapLocked = false,
	}
	return mapId, stack
end

function MapService.getMapData(mapId: number): MapData?
	return maps[mapId]
end

function MapService.zoomMap(mapId: number): number?
	local cur = maps[mapId]
	if not cur or cur.locked or cur.scale >= MAX_SCALE then
		return nil
	end
	local newScale = cur.scale + 1
	local newId, _ = MapService.createFilledMap(cur.worldId, cur.dimension, cur.centerX, cur.centerZ, newScale)
	local nextData = maps[newId]
	if not nextData then
		return nil
	end

	-- Preserve already-explored terrain into the matching quadrant of the zoomed-out map
	local oldFactor = bit32.lshift(1, cur.scale)
	local newFactor = bit32.lshift(1, newScale)
	local oldBlocksPerCell = 2 * oldFactor
	local newBlocksPerCell = 2 * newFactor
	local oldMinX = cur.centerX - 64 * oldFactor
	local oldMinZ = cur.centerZ - 64 * oldFactor
	local newMinX = nextData.centerX - 64 * newFactor
	local newMinZ = nextData.centerZ - 64 * newFactor

	local anyCopied = false
	for gz = 0, GRID_SIZE - 1, 2 do
		for gx = 0, GRID_SIZE - 1, 2 do
			local rSum, gSum, bSum, count = 0, 0, 0, 0
			for dz = 0, 1 do
				for dx = 0, 1 do
					local idx = ((gz + dz) * GRID_SIZE + (gx + dx)) * 4
					if buffer.readu8(cur.pixels, idx + 3) > 0 then
						rSum += buffer.readu8(cur.pixels, idx)
						gSum += buffer.readu8(cur.pixels, idx + 1)
						bSum += buffer.readu8(cur.pixels, idx + 2)
						count += 1
					end
				end
			end
			if count > 0 then
				local wx = oldMinX + (gx + 1) * oldBlocksPerCell
				local wz = oldMinZ + (gz + 1) * oldBlocksPerCell
				local nx = math.floor((wx - newMinX) / newBlocksPerCell)
				local nz = math.floor((wz - newMinZ) / newBlocksPerCell)
				if nx >= 0 and nx < GRID_SIZE and nz >= 0 and nz < GRID_SIZE then
					local dst = (nz * GRID_SIZE + nx) * 4
					buffer.writeu8(nextData.pixels, dst, math.round(rSum / count))
					buffer.writeu8(nextData.pixels, dst + 1, math.round(gSum / count))
					buffer.writeu8(nextData.pixels, dst + 2, math.round(bSum / count))
					buffer.writeu8(nextData.pixels, dst + 3, 255)
					anyCopied = true
				end
			end
		end
	end
	if anyCopied then
		nextData.version += 1
	end

	return newId
end

function MapService.lockMap(mapId: number): boolean
	local data = maps[mapId]
	if not data then
		return false
	end
	if not data.locked then
		data.locked = true
		data.version += 1
		for _, p in Players:GetPlayers() do
			local cache = lastPlayerSync[p]
			if cache and cache[mapId] then
				syncToPlayer(p, data, data.markers[p.UserId], false)
			end
		end
	end
	return true
end

function MapService.refreshForPlayer(player: Player, mapId: number, px: number, pz: number, yawDeg: number)
	local data = maps[mapId]
	if not data then
		return
	end

	local factor = bit32.lshift(1, data.scale)
	local halfSpan = 64 * factor
	local relX = (px - data.centerX) / halfSpan
	local relZ = (pz - data.centerZ) / halfSpan
	local offMap = math.abs(relX) > 1 or math.abs(relZ) > 1

	local marker: PlayerMarker = {
		userId = player.UserId,
		name = player.DisplayName,
		nx = math.clamp(relX, -1, 1),
		nz = math.clamp(relZ, -1, 1),
		yawDeg = yawDeg,
		offMap = offMap,
	}
	data.markers[player.UserId] = marker

	local d = deps
	if d and not data.locked then
		local blocksPerCell = 2 * factor
		local minWX = data.centerX - halfSpan
		local minWZ = data.centerZ - halfSpan

		local playerCellX = (px - minWX) / blocksPerCell
		local playerCellZ = (pz - minWZ) / blocksPerCell
		local radiusCells = math.max(6, REVEAL_RADIUS_BLOCKS / blocksPerCell)
		local radiusSq = radiusCells * radiusCells

		local x0 = math.max(0, math.floor(playerCellX - radiusCells))
		local x1 = math.min(GRID_SIZE - 1, math.ceil(playerCellX + radiusCells))
		local z0 = math.max(0, math.floor(playerCellZ - radiusCells))
		local z1 = math.min(GRID_SIZE - 1, math.ceil(playerCellZ + radiusCells))

		local dirty = false
		for cz = z0, z1 do
			local dz = (cz + 0.5) - playerCellZ
			local dzSq = dz * dz
			for cx = x0, x1 do
				local dx = (cx + 0.5) - playerCellX
				if (dx * dx + dzSq) <= radiusSq then
					local wx = math.floor(minWX + (cx + 0.5) * blocksPerCell)
					local wz = math.floor(minWZ + (cz + 0.5) * blocksPerCell)
					local col, height = d.getTopSurfaceColorAt(data.worldId, wx, wz)
					if col then
						local r = math.clamp(math.round(col.R * 255), 0, 255)
						local g = math.clamp(math.round(col.G * 255), 0, 255)
						local b = math.clamp(math.round(col.B * 255), 0, 255)
						if type(height) == "number" then
							-- Subtle MC-like elevation tint when height is supplied
							local shade = math.clamp(0.88 + (height - 20) * 0.008, 0.72, 1.15)
							r = math.clamp(math.round(r * shade), 0, 255)
							g = math.clamp(math.round(g * shade), 0, 255)
							b = math.clamp(math.round(b * shade), 0, 255)
						end
						local idx = (cz * GRID_SIZE + cx) * 4
						if buffer.readu8(data.pixels, idx + 3) == 0
							or buffer.readu8(data.pixels, idx) ~= r
							or buffer.readu8(data.pixels, idx + 1) ~= g
							or buffer.readu8(data.pixels, idx + 2) ~= b
						then
							buffer.writeu8(data.pixels, idx, r)
							buffer.writeu8(data.pixels, idx + 1, g)
							buffer.writeu8(data.pixels, idx + 2, b)
							buffer.writeu8(data.pixels, idx + 3, 255)
							dirty = true
						end
					end
				end
			end
		end
		if dirty then
			data.version += 1
		end
	end

	syncToPlayer(player, data, marker, false)
end

return MapService
