--!strict
-- WorldSystemServer.server.luau
-- Manages Skyblock multiplayer worlds, global unique world names, friends/multiplayer directory,
-- Coins Top-Up/Trade syncing, and Menu <-> Playing transitions.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

Players.CharacterAutoLoads = false

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AdminConfig = require(Shared:WaitForChild("config"):WaitForChild("AdminConfig"))
local BlockData = require(Shared:WaitForChild("data"):WaitForChild("BlockData"))
local McConstants = require(Shared:WaitForChild("config"):WaitForChild("McConstants"))
local WorldSystemTypes = require(Shared:WaitForChild("types"):WaitForChild("WorldSystemTypes"))

local ServerFolder = script.Parent.Parent
local Remotes = require(ServerFolder:WaitForChild("network"):WaitForChild("Remotes"))
local WorldApi = require(ServerFolder:WaitForChild("world"):WaitForChild("WorldApi"))
local WorldAccessService = require(ServerFolder:WaitForChild("world"):WaitForChild("WorldAccessService"))
local SubServerMeshService = require(ServerFolder:WaitForChild("world"):WaitForChild("SubServerMeshService"))
local CoinsService = require(ServerFolder:WaitForChild("systems"):WaitForChild("CoinsService"))
local AchievementsService = require(ServerFolder:WaitForChild("systems"):WaitForChild("AchievementsService"))
local TradeService = require(ServerFolder:WaitForChild("systems"):WaitForChild("TradeService"))

type WorldRecord = {
	worldId: string,
	name: string,
	canonicalKey: string,
	ownerUserId: number,
	ownerName: string,
	format: string,
	seed: number,
	createdAt: number,
	updatedAt: number,
	sizeBytes: number,
	blocks: { [string]: number },
	chests: { [string]: any }?,
	spawners: { [string]: string }?,
	beds: { [string]: any }?,
	respawns: { [string]: any }?,
	beacons: { [string]: any }?,
	members: { [string]: boolean }?,
	restrictedVisitors: { [string]: boolean }?,
	bannedUsers: { [string]: string }?,
	salePriceCoins: number?,
	maxPlayers: number?,
	isOpen: boolean?,
	visitorDefaultRole: string?,
}

type DirectoryEntry = {
	worldId: string,
	name: string,
	ownerUserId: number,
	ownerName: string,
	mode: string,
	format: string,
	seed: number,
	createdAt: number,
	updatedAt: number,
	sizeBytes: number,
	members: { [string]: boolean }?,
	restrictedVisitors: { [string]: boolean }?,
	bannedUsers: { [string]: string }?,
	salePriceCoins: number?,
	maxPlayers: number?,
	isOpen: boolean?,
	visitorDefaultRole: string?,
}

local NAMES_STORE_NAME = "Bloxcraft_WorldNames_v1"
local WORLDS_STORE_NAME = "Bloxcraft_Worlds_v1"
local LEGACY_PUBLIC_DIR_KEY = "__public_directory_v1"
local DIR_SHARD_COUNT = 16
local DIR_SHARD_ENTRY_CAP = 120
local DIR_SHARD_TTL_SEC = 45
local DIR_RAM_CACHE_CAP = 600
local MULTIPLAYER_SEARCH_RESULT_CAP = 25

local namesStore: DataStore? = nil
local worldsStore: DataStore? = nil
do
	local ok1, s1 = pcall(function()
		return DataStoreService:GetDataStore(NAMES_STORE_NAME)
	end)
	if ok1 then
		namesStore = s1
	else
		warn("[WorldSystemServer] WorldNames DataStore unavailable, using in-memory fallback:", s1)
	end

	local ok2, s2 = pcall(function()
		return DataStoreService:GetDataStore(WORLDS_STORE_NAME)
	end)
	if ok2 then
		worldsStore = s2
	else
		warn("[WorldSystemServer] Worlds DataStore unavailable, using in-memory fallback:", s2)
	end
end

local worldsById: { [string]: WorldRecord } = {}
local canonicalIndex: { [string]: string } = {}
local directoryById: { [string]: DirectoryEntry } = {}
local directoryCache: { DirectoryEntry } = {}
local directoryShardFetchedAt: { [number]: number } = {}
local legacyDirectoryLoaded = false
local loadedWorldIds: { [string]: boolean } = {}
local friendIdsCache: { [number]: { [number]: boolean } } = {}
local directoryLoadedFromDS = false
local snapshotBroadcastScheduled = false

local function buildMenuBackdrop()
	if workspace:FindFirstChild("MenuBackdrop") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "MenuBackdrop"
	folder.Parent = workspace

	-- Floating decorative Skyblock island high off-grid (never collides with WorldApi slots)
	local origin = Vector3.new(-600, 140, -600)
	local B = McConstants.BLOCK_SIZE

	local function addPart(bx: number, by: number, bz: number, color: Color3, blockId: number?)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		p.Size = Vector3.new(B, B, B)
		p.Color = color
		if blockId and blockId > 0 then
			p:SetAttribute("BlockId", blockId)
		end
		p.Position = origin + Vector3.new(bx * B, by * B, bz * B)
		p.Parent = folder
	end

	local grass = Color3.fromRGB(106, 174, 73)
	local dirt = Color3.fromRGB(134, 96, 67)
	local stone = Color3.fromRGB(128, 128, 128)
	local log = Color3.fromRGB(104, 80, 48)
	local cherry = Color3.fromRGB(235, 165, 198)
	local leaves = Color3.fromRGB(82, 148, 56)

	local BID_STONE = (BlockData.ByName["stone"] and BlockData.ByName["stone"].id) or 1
	local BID_GRASS = (BlockData.ByName["grass_block"] and BlockData.ByName["grass_block"].id) or 2
	local BID_DIRT = (BlockData.ByName["dirt"] and BlockData.ByName["dirt"].id) or 3
	local BID_LOG = (BlockData.ByName["oak_log"] and BlockData.ByName["oak_log"].id) or 6
	local BID_LEAVES = (BlockData.ByName["oak_leaves"] and BlockData.ByName["oak_leaves"].id) or 7
	local BID_CHERRY = (BlockData.ByName["cherry_leaves"] and BlockData.ByName["cherry_leaves"].id) or BID_LEAVES

	for x = 0, 5 do
		for z = 0, 5 do
			local inL = (x <= 2) or (z <= 2)
			if inL then
				addPart(x, 0, z, stone, BID_STONE)
				addPart(x, 1, z, dirt, BID_DIRT)
				addPart(x, 2, z, grass, BID_GRASS)
			end
		end
	end

	for y = 3, 6 do
		addPart(1, y, 4, log, BID_LOG)
	end
	for dx = -1, 1 do
		for dz = -1, 1 do
			for dy = 6, 7 do
				if not (dx == 0 and dz == 0 and dy == 6) then
					local isLeaf = (dx + dz) % 2 == 0
					addPart(1 + dx, dy, 4 + dz, if isLeaf then leaves else cherry, if isLeaf then BID_LEAVES else BID_CHERRY)
				end
			end
		end
	end
	addPart(1, 8, 4, cherry, BID_CHERRY)
end

local function estimateSizeBytes(blocks: { [string]: number }?): number
	local count = 0
	if blocks then
		for _ in blocks do
			count += 1
		end
	end
	return 84000 + count * 36
end

local function recordToSummary(
	rec: WorldRecord | DirectoryEntry,
	onlineCounts: { [string]: number },
	liveMeshMap: { [string]: SubServerMeshService.WorldMeshEntry },
	viewerUserId: number?
): WorldSystemTypes.WorldSummary
	local liveEntry = liveMeshMap[rec.worldId]
	local count = if liveEntry then liveEntry.playerCount else (onlineCounts[rec.worldId] or 0)
	local maxPlayers = WorldSystemTypes.clampMaxPlayers(if liveEntry then liveEntry.maxPlayers else rec.maxPlayers)
	local isOpen = if liveEntry then liveEntry.isOpen else (rec.isOpen ~= false)
	local visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(
		if liveEntry then liveEntry.visitorDefaultRole else rec.visitorDefaultRole
	)

	local sizeBytes = rec.sizeBytes or 84000
	local sizeMB = math.max(0.08, math.floor((sizeBytes / 1048576) * 100 + 0.5) / 100)
	local createdAt = rec.createdAt or os.time()
	local myRole: WorldSystemTypes.WorldRole? = if viewerUserId
		then WorldAccessService.resolveRoleFromData(viewerUserId, rec.ownerUserId, rec.members, visitorDefaultRole, rec.restrictedVisitors)
		else nil
	return {
		worldId = rec.worldId,
		name = rec.name,
		ownerUserId = rec.ownerUserId,
		ownerName = rec.ownerName,
		mode = (rec :: any).mode or "Survival",
		format = rec.format or "skyblock",
		seed = rec.seed or 1,
		createdAt = createdAt,
		updatedAt = rec.updatedAt or createdAt,
		sizeMB = sizeMB,
		playerCount = count,
		maxPlayers = maxPlayers,
		isOpen = isOpen,
		visitorDefaultRole = visitorDefaultRole,
		isOnline = count > 0 or (liveEntry ~= nil and liveEntry.accessCode ~= ""),
		isPrivateSubServer = (liveEntry ~= nil and liveEntry.accessCode ~= ""),
		myRole = myRole,
		salePriceCoins = rec.salePriceCoins,
	}
end

local function getOnlineWorldCounts(): { [string]: number }
	local counts: { [string]: number } = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("GameMode") == "Playing" then
			local wid = p:GetAttribute("ActiveWorldId")
			if type(wid) == "string" and wid ~= "" then
				counts[wid] = (counts[wid] or 0) + 1
			end
		end
	end
	return counts
end

local function dirShardIndexFor(worldId: string): number
	local h = 2166136261
	for i = 1, #worldId do
		h = bit32.bxor(h, string.byte(worldId, i))
		h = (h * 16777619) % 4294967296
	end
	return h % DIR_SHARD_COUNT
end

local function dirShardKey(shardIdx: number): string
	return string.format("__dir_shard_%02d", shardIdx)
end

local function makeDirectoryEntry(rec: WorldRecord): DirectoryEntry
	return {
		worldId = rec.worldId,
		name = rec.name,
		ownerUserId = rec.ownerUserId,
		ownerName = rec.ownerName,
		mode = "Survival",
		format = rec.format,
		seed = rec.seed,
		createdAt = rec.createdAt,
		updatedAt = rec.updatedAt,
		sizeBytes = rec.sizeBytes,
		members = rec.members,
		restrictedVisitors = rec.restrictedVisitors,
		bannedUsers = rec.bannedUsers,
		salePriceCoins = rec.salePriceCoins,
		maxPlayers = WorldSystemTypes.clampMaxPlayers(rec.maxPlayers),
		isOpen = (rec.isOpen ~= false),
		visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(rec.visitorDefaultRole),
	}
end

local function rebuildDirectoryList()
	local merged: { DirectoryEntry } = {}
	for _, item in directoryById do
		table.insert(merged, item)
	end
	table.sort(merged, function(a, b)
		return (a.updatedAt or 0) > (b.updatedAt or 0)
	end)
	while #merged > DIR_RAM_CACHE_CAP do
		local dropped = table.remove(merged)
		if dropped then
			directoryById[dropped.worldId] = nil
		end
	end
	directoryCache = merged
end

local function mergeDirectoryItem(raw: any)
	if type(raw) ~= "table" or type(raw.worldId) ~= "string" or raw.worldId == "" then
		return
	end
	local existing = directoryById[raw.worldId]
	local rawUpdated = tonumber(raw.updatedAt) or 0
	if existing and (existing.updatedAt or 0) > rawUpdated then
		return
	end
	local item = raw :: DirectoryEntry
	directoryById[item.worldId] = item
	if type(item.name) == "string" and item.name ~= "" then
		local ck = WorldSystemTypes.canonicalWorldKey(item.name)
		if ck ~= "" and canonicalIndex[ck] == nil then
			canonicalIndex[ck] = item.worldId
		end
	end
end

local function upsertDirectoryEntry(rec: WorldRecord, persistToDataStore: boolean?)
	local entry = makeDirectoryEntry(rec)
	directoryById[rec.worldId] = entry
	rebuildDirectoryList()

	if persistToDataStore and worldsStore then
		local key = dirShardKey(dirShardIndexFor(rec.worldId))
		task.spawn(function()
			pcall(function()
				(worldsStore :: DataStore):UpdateAsync(key, function(old)
					local list: { DirectoryEntry } = if type(old) == "table" then old else {}
					local out: { DirectoryEntry } = { entry }
					for _, item in list do
						if type(item) == "table" and item.worldId ~= entry.worldId then
							table.insert(out, item)
						end
						if #out >= DIR_SHARD_ENTRY_CAP then
							break
						end
					end
					return out
				end)
			end)
		end)
	end
end

local function removeDirectoryEntry(worldId: string)
	directoryById[worldId] = nil
	rebuildDirectoryList()
	if not worldsStore then
		return
	end
	local key = dirShardKey(dirShardIndexFor(worldId))
	pcall(function()
		(worldsStore :: DataStore):UpdateAsync(key, function(old)
			if type(old) ~= "table" then
				return old
			end
			local out: { DirectoryEntry } = {}
			for _, item in old do
				if type(item) == "table" and item.worldId ~= worldId then
					table.insert(out, item)
				end
			end
			return out
		end)
	end)
end

local lastDirectoryWarmAt = 0
local directoryWarmRunning = false
local missingWorldsAt: { [string]: number } = {}

local function loadPublicDirectory(forceRefresh: boolean?)
	local now = os.clock()
	if not worldsStore then
		directoryLoadedFromDS = true
		return
	end

	if not legacyDirectoryLoaded then
		legacyDirectoryLoaded = true
		local ok, raw = pcall(function()
			return (worldsStore :: DataStore):GetAsync(LEGACY_PUBLIC_DIR_KEY)
		end)
		if ok and type(raw) == "table" then
			for _, item in raw do
				mergeDirectoryItem(item)
			end
			rebuildDirectoryList()
		end
	end

	local shouldWarm = (not directoryLoadedFromDS) or (forceRefresh == true and (now - lastDirectoryWarmAt) >= 15)
	if not shouldWarm or directoryWarmRunning then
		return
	end
	directoryLoadedFromDS = true
	directoryWarmRunning = true
	lastDirectoryWarmAt = now

	-- Warm the 16 directory shards in staggered 4-shard batches in background so Menu requests stay < 0.3s and never throttle DataStore
	task.spawn(function()
		local cursor = 0
		while cursor < DIR_SHARD_COUNT do
			local batchEnd = math.min(DIR_SHARD_COUNT - 1, cursor + 3)
			local pending = 0
			for idx = cursor, batchEnd do
				local fetchedAt = directoryShardFetchedAt[idx]
				if forceRefresh or not fetchedAt or (os.clock() - fetchedAt) >= DIR_SHARD_TTL_SEC then
					directoryShardFetchedAt[idx] = os.clock()
					pending += 1
					task.spawn(function()
						local ok, raw = pcall(function()
							return (worldsStore :: DataStore):GetAsync(dirShardKey(idx))
						end)
						if ok and type(raw) == "table" then
							for _, item in raw do
								mergeDirectoryItem(item)
							end
						end
						pending -= 1
					end)
				end
			end
			local deadline = os.clock() + 1.0
			while pending > 0 and os.clock() < deadline do
				task.wait(0.05)
			end
			cursor = batchEnd + 1
			if cursor < DIR_SHARD_COUNT then
				task.wait(0.15)
			end
		end
		rebuildDirectoryList()
		directoryWarmRunning = false
	end)
end

local function fetchWorldRecord(worldId: string, forceRefresh: boolean?): WorldRecord?
	local cached = if not forceRefresh then worldsById[worldId] else nil
	if cached then
		return cached
	end
	if not forceRefresh and missingWorldsAt[worldId] and (os.clock() - missingWorldsAt[worldId]) < 30 then
		return nil
	end
	if not worldsStore then
		return worldsById[worldId]
	end
	local ok, raw = pcall(function()
		return (worldsStore :: DataStore):GetAsync("world_" .. worldId)
	end)
	if ok and type(raw) == "table" and type(raw.worldId) == "string" then
		missingWorldsAt[worldId] = nil
		local rec: WorldRecord = {
			worldId = raw.worldId,
			name = tostring(raw.name or "Skyblock"),
			canonicalKey = tostring(raw.canonicalKey or WorldSystemTypes.canonicalWorldKey(tostring(raw.name or ""))),
			ownerUserId = tonumber(raw.ownerUserId) or 0,
			ownerName = tostring(raw.ownerName or "Player"),
			format = tostring(raw.format or "skyblock"),
			seed = tonumber(raw.seed) or 1,
			createdAt = tonumber(raw.createdAt) or os.time(),
			updatedAt = tonumber(raw.updatedAt) or os.time(),
			sizeBytes = tonumber(raw.sizeBytes) or 84000,
			blocks = if type(raw.blocks) == "table" then raw.blocks else {},
			chests = if type(raw.chests) == "table" then raw.chests else nil,
			spawners = if type(raw.spawners) == "table" then raw.spawners else nil,
			beds = if type(raw.beds) == "table" then raw.beds else nil,
			respawns = if type(raw.respawns) == "table" then raw.respawns else nil,
			beacons = if type(raw.beacons) == "table" then raw.beacons else nil,
			members = if type(raw.members) == "table" then raw.members else nil,
			restrictedVisitors = if type(raw.restrictedVisitors) == "table" then raw.restrictedVisitors else nil,
			bannedUsers = if type(raw.bannedUsers) == "table" then raw.bannedUsers else nil,
			salePriceCoins = if type(raw.salePriceCoins) == "number" and raw.salePriceCoins >= 1 then math.floor(raw.salePriceCoins) else nil,
			maxPlayers = WorldSystemTypes.clampMaxPlayers(raw.maxPlayers),
			isOpen = if raw.isOpen ~= nil then (raw.isOpen ~= false) else true,
			visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(raw.visitorDefaultRole),
		}
		worldsById[worldId] = rec
		canonicalIndex[rec.canonicalKey] = worldId
		return rec
	end
	if ok and raw == nil then
		missingWorldsAt[worldId] = os.clock()
	end
	return nil
end

local function prefetchWorldRecords(worldIds: { string })
	if not worldsStore or #worldIds <= 1 then
		return
	end
	local toFetch: { string } = {}
	local now = os.clock()
	for _, wid in worldIds do
		if not worldsById[wid] and not (missingWorldsAt[wid] and (now - missingWorldsAt[wid]) < 30) then
			table.insert(toFetch, wid)
		end
	end
	if #toFetch <= 1 then
		return
	end
	local pending = #toFetch
	for _, wid in toFetch do
		task.spawn(function()
			fetchWorldRecord(wid, false)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 1.2
	while pending > 0 and os.clock() < deadline do
		task.wait(0.05)
	end
end

local function saveWorldRecord(rec: WorldRecord, updateDirectoryMeta: boolean?): boolean
	rec.updatedAt = os.time()
	rec.sizeBytes = estimateSizeBytes(rec.blocks)
	missingWorldsAt[rec.worldId] = nil
	worldsById[rec.worldId] = rec
	canonicalIndex[rec.canonicalKey] = rec.worldId

	if worldsStore then
		local ok, err = pcall(function()
			(worldsStore :: DataStore):SetAsync("world_" .. rec.worldId, rec)
		end)
		if not ok then
			warn("[WorldSystemServer] Save world failed:", rec.worldId, err)
			return false
		end
	end
	upsertDirectoryEntry(rec, updateDirectoryMeta == true)
	return true
end

local function lookupWorldByCanonicalName(rawQuery: string): WorldRecord?
	local canonKey = WorldSystemTypes.canonicalWorldKey(rawQuery)
	if canonKey == "" then
		return nil
	end

	local knownWid = canonicalIndex[canonKey]
	if knownWid and knownWid ~= "__taken__" then
		local rec = fetchWorldRecord(knownWid)
		if rec then
			upsertDirectoryEntry(rec, false)
			return rec
		end
	end

	if namesStore then
		local ok, existing = pcall(function()
			return (namesStore :: DataStore):GetAsync("canon_" .. canonKey)
		end)
		if ok and type(existing) == "table" and type(existing.worldId) == "string" and existing.worldId ~= "" then
			canonicalIndex[canonKey] = existing.worldId
			local rec = fetchWorldRecord(existing.worldId)
			if rec then
				upsertDirectoryEntry(rec, false)
				return rec
			end
		end
	end

	for _, rec in worldsById do
		if rec.canonicalKey == canonKey then
			return rec
		end
	end
	for _, entry in directoryById do
		if WorldSystemTypes.canonicalWorldKey(entry.name) == canonKey then
			local rec = fetchWorldRecord(entry.worldId)
			if rec then
				return rec
			end
		end
	end
	return nil
end

local function isWorldNameTaken(canonKey: string): boolean
	if canonKey == "" then
		return true
	end
	if canonicalIndex[canonKey] ~= nil then
		return true
	end
	if not namesStore then
		return false
	end
	local ok, existing = pcall(function()
		return (namesStore :: DataStore):GetAsync("canon_" .. canonKey)
	end)
	if ok and existing ~= nil then
		canonicalIndex[canonKey] = if type(existing) == "table" and type(existing.worldId) == "string"
			then existing.worldId
			else "__taken__"
		return true
	end
	return false
end

local sendSnapshot: (player: Player, extra: { [string]: any }?) -> ()

local function refreshPlayerFriendsAsync(player: Player)
	local uid = player.UserId
	if friendIdsCache[uid] then
		return
	end
	friendIdsCache[uid] = {}
	task.spawn(function()
		local ok, pages = pcall(function()
			return Players:GetFriendsAsync(uid)
		end)
		if not ok or not pages then
			return
		end
		local set: { [number]: boolean } = {}
		local safety = 0
		while safety < 8 do
			safety += 1
			for _, friend in pages:GetCurrentPage() do
				if type(friend.Id) == "number" then
					set[friend.Id] = true
				end
			end
			if pages.IsFinished then
				break
			end
			local nextOk = pcall(function()
				pages:AdvanceToNextPageAsync()
			end)
			if not nextOk then
				break
			end
		end
		friendIdsCache[uid] = set
		if player.Parent and player:GetAttribute("GameMode") ~= "Playing" then
			sendSnapshot(player)
		end
	end)
end

local function meshEntryToDirectoryFallback(m: SubServerMeshService.WorldMeshEntry, cachedMeta: DirectoryEntry?): DirectoryEntry
	if cachedMeta then
		return {
			worldId = m.worldId,
			name = m.name,
			ownerUserId = m.ownerUserId,
			ownerName = m.ownerName,
			mode = cachedMeta.mode,
			format = cachedMeta.format,
			seed = cachedMeta.seed,
			createdAt = cachedMeta.createdAt,
			updatedAt = math.max(cachedMeta.updatedAt or 0, m.updatedAt or 0),
			sizeBytes = cachedMeta.sizeBytes,
			members = cachedMeta.members,
			restrictedVisitors = cachedMeta.restrictedVisitors,
			bannedUsers = cachedMeta.bannedUsers,
			salePriceCoins = cachedMeta.salePriceCoins,
			maxPlayers = m.maxPlayers,
			isOpen = m.isOpen,
			visitorDefaultRole = m.visitorDefaultRole,
		}
	end
	return {
		worldId = m.worldId,
		name = m.name,
		ownerUserId = m.ownerUserId,
		ownerName = m.ownerName,
		mode = "Survival",
		format = "skyblock",
		seed = 1,
		createdAt = m.updatedAt,
		updatedAt = m.updatedAt,
		sizeBytes = 84000,
		maxPlayers = m.maxPlayers,
		isOpen = m.isOpen,
		visitorDefaultRole = m.visitorDefaultRole,
	}
end

local function resolveEntryForWorld(worldId: string, liveMeshMap: { [string]: SubServerMeshService.WorldMeshEntry }): (WorldRecord | DirectoryEntry)?
	local liveEntry = liveMeshMap[worldId]
	local cachedMeta = directoryById[worldId]
	if liveEntry then
		return meshEntryToDirectoryFallback(liveEntry, cachedMeta)
	end
	if cachedMeta then
		return cachedMeta
	end
	if worldsById[worldId] then
		return worldsById[worldId]
	end
	return fetchWorldRecord(worldId)
end

local function collectRandomMultiplayerWorlds(
	viewerUserId: number,
	counts: { [string]: number },
	liveMeshMap: { [string]: SubServerMeshService.WorldMeshEntry },
	limit: number
): { WorldSystemTypes.WorldSummary }
	local pool: { WorldSystemTypes.WorldSummary } = {}
	for wid, liveEntry in liveMeshMap do
		if liveEntry.ownerUserId ~= viewerUserId and liveEntry.playerCount > 0 and liveEntry.isOpen ~= false then
			local meta = meshEntryToDirectoryFallback(liveEntry, directoryById[wid])
			table.insert(pool, recordToSummary(meta, counts, liveMeshMap, viewerUserId))
		end
	end
	-- Fisher-Yates shuffle so each player receives a random sample of up to `limit` (10) active servers
	for i = #pool, 2, -1 do
		local j = math.random(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local cap = math.max(1, limit)
	if #pool > cap then
		local trimmed: { WorldSystemTypes.WorldSummary } = {}
		for i = 1, cap do
			trimmed[i] = pool[i]
		end
		return trimmed
	end
	return pool
end

local function collectPlayerWorlds(player: Player): ({ WorldSystemTypes.WorldSummary }, { WorldSystemTypes.WorldSummary }, { WorldSystemTypes.WorldSummary })
	loadPublicDirectory(false)
	local counts = getOnlineWorldCounts()
	local liveMeshMap = SubServerMeshService.getAllLiveWorldEntries()

	local myWorlds: { WorldSystemTypes.WorldSummary } = {}
	local ownedIds = CoinsService.getOwnedWorldIds(player.UserId)
	prefetchWorldRecords(ownedIds)
	local seenMy: { [string]: boolean } = {}
	for _, wid in ownedIds do
		if not seenMy[wid] then
			seenMy[wid] = true
			local rec = fetchWorldRecord(wid)
			if rec and (rec.ownerUserId == player.UserId or rec.ownerUserId == 0) then
				table.insert(myWorlds, recordToSummary(rec, counts, liveMeshMap, player.UserId))
			end
		end
	end
	for _, entry in directoryCache do
		if entry.ownerUserId == player.UserId and not seenMy[entry.worldId] then
			seenMy[entry.worldId] = true
			table.insert(myWorlds, recordToSummary(entry, counts, liveMeshMap, player.UserId))
		end
	end
	table.sort(myWorlds, function(a, b)
		return a.updatedAt > b.updatedAt
	end)

	-- Friends tab rule: NEVER show friend worlds unless the owner friend is currently online AND inside their world
	local friendSet = friendIdsCache[player.UserId] or {}
	local friendIds: { number } = {}
	for fid in friendSet do
		table.insert(friendIds, fid)
	end
	local friendPresences = if #friendIds > 0 then SubServerMeshService.getUsersPresenceBatch(friendIds) else {}

	local friendsWorlds: { WorldSystemTypes.WorldSummary } = {}
	local seenFriendWorld: { [string]: boolean } = {}
	for fid, presence in friendPresences do
		local activeWid = presence.worldId
		if activeWid ~= "" and not seenFriendWorld[activeWid] then
			local entry = resolveEntryForWorld(activeWid, liveMeshMap)
			if entry and entry.ownerUserId == fid then
				seenFriendWorld[activeWid] = true
				local summary = recordToSummary(entry, counts, liveMeshMap, player.UserId)
				summary.isOnline = true
				summary.playerCount = math.max(1, summary.playerCount)
				table.insert(friendsWorlds, summary)
			end
		end
	end
	table.sort(friendsWorlds, function(a, b)
		if a.playerCount ~= b.playerCount then
			return a.playerCount > b.playerCount
		end
		return a.updatedAt > b.updatedAt
	end)

	-- Multiplayer default rule: random cap <= 10 active online sub-servers per player
	local multiWorlds = collectRandomMultiplayerWorlds(player.UserId, counts, liveMeshMap, WorldSystemTypes.MAX_RANDOM_MULTIPLAYER)

	return myWorlds, friendsWorlds, multiWorlds
end

sendSnapshot = function(player: Player, extra: { [string]: any }?)
	if not player.Parent then
		return
	end
	local myWorlds, friendsWorlds, multiWorlds = collectPlayerWorlds(player)
	local clusterPlayers = SubServerMeshService.getClusterPlayers(player.UserId, friendIdsCache[player.UserId], 40)
	local onlinePlayers: { WorldSystemTypes.OnlinePlayerInfo } = {}
	for _, cp in clusterPlayers do
		table.insert(onlinePlayers, {
			userId = cp.userId,
			name = cp.name,
			displayName = cp.displayName,
			worldId = cp.worldId,
			worldName = cp.worldName,
		})
	end

	local snapshot: WorldSystemTypes.WorldSystemSnapshot = {
		isAdmin = AdminConfig.isAdminUserId(player.UserId),
		coins = CoinsService.getCoins(player.UserId),
		freeWorldAvailable = CoinsService.hasFreeWorld(player.UserId),
		createWorldCost = WorldSystemTypes.CREATE_WORLD_COST,
		activeWorldId = tostring(player:GetAttribute("ActiveWorldId") or ""),
		activeWorldName = tostring(player:GetAttribute("ActiveWorldName") or ""),
		myWorlds = myWorlds,
		friendsWorlds = friendsWorlds,
		multiplayerWorlds = multiWorlds,
		onlinePlayers = onlinePlayers,
		clusterInfo = SubServerMeshService.getClusterSummary(),
		coinPacks = CoinsService.getCoinPacks(),
	}

	Remotes.WorldSystemSync:FireClient(player, {
		type = "Snapshot",
		snapshot = snapshot,
		extra = extra,
	})
end

-- Debounced broadcast to Hub/Menu players only (avoids O(N^2) RemoteEvent storms on join/leave bursts)
local function scheduleHubSnapshotBroadcast()
	if snapshotBroadcastScheduled then
		return
	end
	snapshotBroadcastScheduled = true
	task.delay(0.7, function()
		snapshotBroadcastScheduled = false
		for _, p in Players:GetPlayers() do
			if p.Parent and p:GetAttribute("GameMode") ~= "Playing" then
				task.spawn(sendSnapshot, p)
			end
		end
	end)
end

local function flushDirtyWorld(worldId: string)
	local lw = WorldApi.getLoadedWorld(worldId)
	if not lw or not lw.dirty then
		return
	end
	local rec = fetchWorldRecord(worldId)
	if not rec then
		return
	end
	for key, bid in lw.dirtyBlocks do
		rec.blocks[key] = bid
	end
	local exportedChests = WorldApi.exportWorldChests(worldId)
	if exportedChests then
		rec.chests = exportedChests
	end
	local exportedSpawners = WorldApi.exportWorldSpawners(worldId)
	if exportedSpawners then
		rec.spawners = exportedSpawners
	end
	local exportedBeds = WorldApi.exportWorldBeds(worldId)
	if exportedBeds then
		rec.beds = exportedBeds
	end
	local exportedRespawns = WorldApi.exportWorldRespawns(worldId)
	if exportedRespawns then
		rec.respawns = exportedRespawns
	end
	local exportedBeacons = WorldApi.exportWorldBeacons(worldId)
	if exportedBeacons then
		rec.beacons = exportedBeacons
	end
	-- Do NOT rewrite DataStore directory shards during 30s block autosaves
	if saveWorldRecord(rec, false) then
		WorldApi.markWorldSaved(worldId)
	end
end

local function flushAllDirtyWorlds()
	for worldId in loadedWorldIds do
		flushDirtyWorld(worldId)
	end
end

local function emitLoadProgress(
	player: Player,
	op: string,
	mode: string,
	title: string,
	subtitle: string,
	percentage: number?
): ()
	Remotes.WorldSystemSync:FireClient(player, {
		type = "LoadProgress",
		op = op,
		mode = mode,
		title = title,
		subtitle = subtitle,
		percentage = percentage,
	})
end

local function countLocalWorldPlayers(worldId: string, excludeUserId: number?): number
	local count = 0
	for _, p in Players:GetPlayers() do
		if p.UserId ~= excludeUserId and p:GetAttribute("GameMode") == "Playing" and tostring(p:GetAttribute("ActiveWorldId") or "") == worldId then
			count += 1
		end
	end
	return count
end

local function publishWorldMeshHeartbeat(worldId: string)
	if worldId == "" then
		return
	end
	local count = countLocalWorldPlayers(worldId, nil)
	if count <= 0 then
		SubServerMeshService.clearWorldPresence(worldId)
		return
	end
	local rec = fetchWorldRecord(worldId)
	local st = WorldAccessService.getWorldState(worldId)
	local name = if rec then rec.name else worldId
	local ownerId = if st then st.ownerUserId elseif rec then rec.ownerUserId else 0
	local ownerName = if st then st.ownerName elseif rec then rec.ownerName else "Player"
	local maxPlayers = if st then st.maxPlayers else WorldSystemTypes.clampMaxPlayers(if rec then rec.maxPlayers else nil)
	local isOpen = if st then st.isOpen else (if rec then rec.isOpen ~= false else true)
	local defaultRole = if st then st.visitorDefaultRole else WorldSystemTypes.normalizeVisitorDefaultRole(if rec then rec.visitorDefaultRole else nil)

	SubServerMeshService.publishWorldHeartbeat({
		worldId = worldId,
		name = name,
		ownerUserId = ownerId,
		ownerName = ownerName,
		playerCount = count,
		maxPlayers = maxPlayers,
		isOpen = isOpen,
		visitorDefaultRole = defaultRole,
	})
end

local function detachPlayerFromCurrentWorld(player: Player, keepIfSameWorldId: string?)
	local prevWorldId = player:GetAttribute("ActiveWorldId")
	WorldApi.closeFurnaceViewer(player)
	WorldApi.wakePlayer(player, false, nil)
	if type(prevWorldId) == "string" and prevWorldId ~= "" and prevWorldId ~= keepIfSameWorldId then
		TradeService.cancelForPlayer(player, "Berpindah world.")
		flushDirtyWorld(prevWorldId)
		player:SetAttribute("ActiveWorldId", "")
		player:SetAttribute("ActiveWorldName", "")
		player:SetAttribute("ActiveWorldOwnerId", 0)
		player:SetAttribute("ActiveWorldOwnerName", "")
		player:SetAttribute("ActiveWorldRole", "")
		player:SetAttribute("ActiveWorldSalePrice", 0)
		player:SetAttribute("ActiveWorldMaxPlayers", 0)
		player:SetAttribute("ActiveWorldIsOpen", true)
		player:SetAttribute("ActiveWorldVisitorDefault", "visitor")
		publishWorldMeshHeartbeat(prevWorldId)
		if countLocalWorldPlayers(prevWorldId, player.UserId) == 0 then
			WorldApi.unloadWorld(prevWorldId)
			loadedWorldIds[prevWorldId] = nil
		end
	end
end

local function enterWorldLocal(player: Player, worldId: string): (boolean, string)
	emitLoadProgress(player, "world_load", "chunks", "Reading world data...", "Loading metadata...", 10)
	local rec = fetchWorldRecord(worldId, true)
	if not rec then
		emitLoadProgress(player, "world_load", "done", "", "", 100)
		return false, "World not found"
	end

	local st = WorldAccessService.getWorldState(worldId)
	local effOwnerId = if st then st.ownerUserId else rec.ownerUserId
	local effIsOpen = if st then st.isOpen else (rec.isOpen ~= false)
	local effMaxPlayers = if st then st.maxPlayers else WorldSystemTypes.clampMaxPlayers(rec.maxPlayers)
	local effBanned = rec.bannedUsers
	if st then
		local tmpBanned: { [string]: string } = {}
		for uid, uname in st.bannedUsers do
			tmpBanned[tostring(uid)] = uname
		end
		effBanned = tmpBanned
	end

	local otherPlayers = countLocalWorldPlayers(worldId, player.UserId)
	local allowed, denyReason = WorldAccessService.canPlayerEnterWorld(
		player.UserId,
		effOwnerId,
		effIsOpen,
		effMaxPlayers,
		otherPlayers,
		effBanned
	)
	if not allowed then
		emitLoadProgress(player, "world_load", "done", "", "", 100)
		return false, denyReason or "Akses ditolak oleh Operator"
	end

	detachPlayerFromCurrentWorld(player, worldId)

	emitLoadProgress(player, "world_load", "chunks", "Preparing spawn area", rec.name, 25)
	local lw = WorldApi.ensureWorldLoaded(rec.worldId, rec.name, rec.seed, rec.format or "skyblock", rec.blocks, rec.chests, rec.spawners, rec.beds, rec.respawns, rec.beacons)
	loadedWorldIds[rec.worldId] = true

	-- Pre-generate spawn chunk ring while reporting real chunk progress
	local spawnChunkX = lw.originCX
	local spawnChunkZ = lw.originCZ
	local builtCount = 0
	for dz = -1, 1 do
		for dx = -1, 1 do
			WorldApi.ensureChunk(spawnChunkX + dx, spawnChunkZ + dz)
			builtCount += 1
			emitLoadProgress(
				player,
				"world_load",
				"chunks",
				"Preparing spawn area",
				rec.name,
				30 + math.round((builtCount / 9) * 62)
			)
		end
	end

	TradeService.cancelForPlayer(player, "Berpindah world.")
	WorldAccessService.registerWorld(rec.worldId, rec.ownerUserId, rec.ownerName, rec.members, rec.salePriceCoins, {
		maxPlayers = rec.maxPlayers,
		isOpen = rec.isOpen,
		visitorDefaultRole = rec.visitorDefaultRole,
		restrictedVisitors = rec.restrictedVisitors,
		bannedUsers = rec.bannedUsers,
	})
	player:SetAttribute("ActiveWorldId", rec.worldId)
	player:SetAttribute("ActiveWorldName", rec.name)
	player:SetAttribute("ActiveWorldOwnerId", rec.ownerUserId)
	player:SetAttribute("ActiveWorldOwnerName", rec.ownerName)
	player:SetAttribute("GameMode", "Playing")
	WorldAccessService.syncWorldAttributesAndRoster(rec.worldId)
	publishWorldMeshHeartbeat(rec.worldId)
	AchievementsService.recordProgress(player, "first_world", 1)
	if CoinsService.getCoins(player.UserId) >= 100 then
		AchievementsService.recordProgress(player, "rich_coins", 1)
	end

	emitLoadProgress(player, "world_load", "terrain", "Loading terrain...", rec.name, 100)
	if player.Character then
		local oldChar = player.Character
		player.Character = nil
		oldChar:Destroy()
	end
	player:LoadCharacter()

	return true, "Joined " .. rec.name
end

local function routePlayerToWorld(player: Player, worldId: string): (boolean, string, boolean)
	emitLoadProgress(player, "world_load", "chunks", "Checking world server...", worldId, 8)
	local rec = fetchWorldRecord(worldId, true)
	if not rec then
		emitLoadProgress(player, "world_load", "done", "", "", 100)
		return false, "World not found", false
	end

	local meshEntry = SubServerMeshService.getWorldEntry(worldId)
	local st = WorldAccessService.getWorldState(worldId)
	local effOwnerId = if st then st.ownerUserId else rec.ownerUserId
	local effIsOpen = if meshEntry then meshEntry.isOpen elseif st then st.isOpen else (rec.isOpen ~= false)
	local effMaxPlayers = if meshEntry then meshEntry.maxPlayers elseif st then st.maxPlayers else WorldSystemTypes.clampMaxPlayers(rec.maxPlayers)
	local otherPlayers = if meshEntry then meshEntry.playerCount else countLocalWorldPlayers(worldId, player.UserId)
	if tostring(player:GetAttribute("ActiveWorldId") or "") == worldId and player:GetAttribute("GameMode") == "Playing" and meshEntry and meshEntry.jobId == SubServerMeshService.getSubServerId() then
		otherPlayers = math.max(0, otherPlayers - 1)
	end

	local allowed, denyReason = WorldAccessService.canPlayerEnterWorld(
		player.UserId,
		effOwnerId,
		effIsOpen,
		effMaxPlayers,
		otherPlayers,
		rec.bannedUsers
	)
	if not allowed then
		emitLoadProgress(player, "world_load", "done", "", "", 100)
		return false, denyReason or "Akses ditolak oleh Operator", false
	end

	-- Already in this world's dedicated Private Sub-Server OR running in Roblox Studio
	local assignedHere = SubServerMeshService.getAssignedWorldId()
	if SubServerMeshService.isStudio() or assignedHere == worldId then
		if SubServerMeshService.isStudio() then
			SubServerMeshService.teleportPlayersToWorld({ player }, {
				worldId = rec.worldId,
				name = rec.name,
				ownerUserId = rec.ownerUserId,
				ownerName = rec.ownerName,
				maxPlayers = effMaxPlayers,
				isOpen = effIsOpen,
				visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(rec.visitorDefaultRole),
			}, emitLoadProgress)
		end
		local okLocal, msgLocal = enterWorldLocal(player, worldId)
		return okLocal, msgLocal, false
	end

	-- Live Roblox: flush & detach current world, then teleport to this world's Private Reserved Sub-Server
	detachPlayerFromCurrentWorld(player, nil)
	player:SetAttribute("GameMode", "Menu")
	if player.Character then
		local oldChar = player.Character
		player.Character = nil
		oldChar:Destroy()
	end

	local okTp, tpMsg = SubServerMeshService.teleportPlayersToWorld({ player }, {
		worldId = rec.worldId,
		name = rec.name,
		ownerUserId = rec.ownerUserId,
		ownerName = rec.ownerName,
		maxPlayers = effMaxPlayers,
		isOpen = effIsOpen,
		visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(rec.visitorDefaultRole),
	}, emitLoadProgress)
	return okTp, tpMsg, okTp
end

local function leaveToMenuLocal(player: Player)
	TradeService.cancelForPlayer(player, "Kembali ke menu.")
	WorldApi.wakePlayer(player, false, nil)
	local prevWorldId = player:GetAttribute("ActiveWorldId")
	player:SetAttribute("ActiveWorldId", "")
	player:SetAttribute("ActiveWorldName", "")
	player:SetAttribute("ActiveWorldOwnerId", 0)
	player:SetAttribute("ActiveWorldOwnerName", "")
	player:SetAttribute("ActiveWorldRole", "")
	player:SetAttribute("ActiveWorldSalePrice", 0)
	player:SetAttribute("ActiveWorldMaxPlayers", 0)
	player:SetAttribute("ActiveWorldIsOpen", true)
	player:SetAttribute("ActiveWorldVisitorDefault", "visitor")
	player:SetAttribute("GameMode", "Menu")
	if player.Character then
		local oldChar = player.Character
		player.Character = nil
		oldChar:Destroy()
	end
	if type(prevWorldId) == "string" and prevWorldId ~= "" then
		flushDirtyWorld(prevWorldId)
		publishWorldMeshHeartbeat(prevWorldId)
		if countLocalWorldPlayers(prevWorldId, player.UserId) == 0 then
			WorldApi.unloadWorld(prevWorldId)
			loadedWorldIds[prevWorldId] = nil
		end
	end
end

local function leaveOrReturnToHub(player: Player, reasonMessage: string?)
	leaveToMenuLocal(player)
	if SubServerMeshService.isDedicatedWorldSubServer() then
		SubServerMeshService.teleportPlayersToHub({ player }, reasonMessage, emitLoadProgress)
		return
	end
	if reasonMessage and reasonMessage ~= "" then
		Remotes.PauseSync:FireClient(player, {
			type = "Toast",
			ok = false,
			message = reasonMessage,
		})
	end
	sendSnapshot(player)
	emitLoadProgress(player, "world_leave", "done", "", "", 100)
end

local function handleCreateWorld(player: Player, rawName: string, payload: { [string]: any }?)
	local valid, trimmedName, canonKey, errMsg = WorldSystemTypes.validateWorldName(rawName)
	if not valid then
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "CreateWorld",
			ok = false,
			message = errMsg,
		})
		return
	end

	local worldName = trimmedName
	if canonKey == "" then
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "CreateWorld",
			ok = false,
			message = "World name must contain letters or numbers",
		})
		return
	end

	if isWorldNameTaken(canonKey) then
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "CreateWorld",
			ok = false,
			message = "Already taken",
		})
		return
	end

	local isAdmin = AdminConfig.isAdminUserId(player.UserId)
	local paid, payMsg, usedFree = true, "Free Admin world creation", false
	if not isAdmin then
		paid, payMsg, usedFree = CoinsService.consumeWorldCreationCost(player)
	end
	if not paid then
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "CreateWorld",
			ok = false,
			message = payMsg,
		})
		return
	end

	local worldId = HttpService:GenerateGUID(false)
	emitLoadProgress(player, "world_load", "chunks", "Preparing new world...", worldName, 5)

	-- Atomic name reservation across servers
	if namesStore then
		local conflict = false
		local okReserve, reserveErr = pcall(function()
			(namesStore :: DataStore):UpdateAsync("canon_" .. canonKey, function(old)
				if old ~= nil then
					conflict = true
					return old
				end
				return {
					worldId = worldId,
					ownerUserId = player.UserId,
					name = worldName,
					createdAt = os.time(),
				}
			end)
		end)
		if not okReserve or conflict then
			emitLoadProgress(player, "world_load", "done", "", "", 100)
			if not isAdmin then
				CoinsService.refundWorldCreation(player, usedFree)
			end
			if conflict then
				canonicalIndex[canonKey] = "__taken__"
			end
			Remotes.WorldSystemSync:FireClient(player, {
				type = "ActionResult",
				action = "CreateWorld",
				ok = false,
				message = if conflict then "Already taken" else ("Failed to reserve world name: " .. tostring(reserveErr)),
			})
			sendSnapshot(player)
			return
		end
	end

	local initMaxPlayers = WorldSystemTypes.clampMaxPlayers(if payload then payload.maxPlayers else WorldSystemTypes.DEFAULT_MAX_PLAYERS)
	local initIsOpen = if payload and payload.isOpen ~= nil then (payload.isOpen == true) else true
	local initVisitorDefault = WorldSystemTypes.normalizeVisitorDefaultRole(if payload then payload.visitorDefaultRole else "visitor")

	local now = os.time()
	local rec: WorldRecord = {
		worldId = worldId,
		name = worldName,
		canonicalKey = canonKey,
		ownerUserId = player.UserId,
		ownerName = player.DisplayName,
		format = "skyblock",
		seed = math.random(1, 2147483647),
		createdAt = now,
		updatedAt = now,
		sizeBytes = 84000,
		blocks = {},
		maxPlayers = initMaxPlayers,
		isOpen = initIsOpen,
		visitorDefaultRole = initVisitorDefault,
	}

	canonicalIndex[canonKey] = worldId
	emitLoadProgress(player, "world_load", "chunks", "Saving new world...", worldName, 15)
	saveWorldRecord(rec, true)
	CoinsService.addOwnedWorld(player.UserId, worldId)
	WorldAccessService.registerWorld(rec.worldId, rec.ownerUserId, rec.ownerName, nil, nil, {
		maxPlayers = initMaxPlayers,
		isOpen = initIsOpen,
		visitorDefaultRole = initVisitorDefault,
	})

	local joined, joinMsg, teleporting = routePlayerToWorld(player, worldId)
	if not teleporting then
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "CreateWorld",
			ok = joined,
			message = if joined then ("Created Skyblock world: " .. worldName) else joinMsg,
			worldId = worldId,
		})
	else
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "CreateWorld",
			ok = true,
			teleporting = true,
			message = "Membuat Private Server untuk " .. worldName .. "...",
			worldId = worldId,
		})
	end
	sendSnapshot(player)
	scheduleHubSnapshotBroadcast()
end

local function handleDeleteWorld(player: Player, rawWorldId: string)
	if not AdminConfig.isAdminUserId(player.UserId) then
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "DeleteWorld",
			ok = false,
			message = "Admin permission required",
		})
		return
	end

	local worldId = tostring(rawWorldId or "")
	if worldId == "" then
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "DeleteWorld",
			ok = false,
			message = "Invalid world ID",
		})
		return
	end

	loadPublicDirectory(false)
	local rec = fetchWorldRecord(worldId)
	local dirEntry: DirectoryEntry? = nil
	for _, entry in directoryCache do
		if entry.worldId == worldId then
			dirEntry = entry
			break
		end
	end

	if not rec and not dirEntry then
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "DeleteWorld",
			ok = false,
			message = "World not found",
		})
		return
	end

	local worldName = if rec then rec.name else (dirEntry :: DirectoryEntry).name
	local canonKey = if rec and rec.canonicalKey ~= "" then rec.canonicalKey else WorldSystemTypes.canonicalWorldKey(worldName)
	local ownerUserId = if rec then rec.ownerUserId else (dirEntry :: DirectoryEntry).ownerUserId

	-- Return active players inside this world back to Menu without flushing stale blocks
	local kickedPlayers: { Player } = {}
	for _, p in Players:GetPlayers() do
		if tostring(p:GetAttribute("ActiveWorldId") or "") == worldId then
			TradeService.cancelForPlayer(p, "World dihapus.")
			p:SetAttribute("ActiveWorldId", "")
			p:SetAttribute("ActiveWorldName", "")
			p:SetAttribute("ActiveWorldOwnerId", 0)
			p:SetAttribute("ActiveWorldOwnerName", "")
			p:SetAttribute("ActiveWorldRole", "")
			p:SetAttribute("ActiveWorldSalePrice", 0)
			p:SetAttribute("GameMode", "Menu")
			if p.Character then
				local oldChar = p.Character
				p.Character = nil
				oldChar:Destroy()
			end
			table.insert(kickedPlayers, p)
		end
	end

	WorldApi.unloadWorld(worldId)
	loadedWorldIds[worldId] = nil
	worldsById[worldId] = nil

	if canonKey ~= "" then
		canonicalIndex[canonKey] = nil
	end
	for key, wid in canonicalIndex do
		if wid == worldId then
			canonicalIndex[key] = nil
		end
	end

	removeDirectoryEntry(worldId)

	if worldsStore then
		pcall(function()
			(worldsStore :: DataStore):RemoveAsync("world_" .. worldId)
		end)
		pcall(function()
			(worldsStore :: DataStore):UpdateAsync(LEGACY_PUBLIC_DIR_KEY, function(old)
				if type(old) ~= "table" then
					return old
				end
				local out: { DirectoryEntry } = {}
				for _, item in old do
					if type(item) == "table" and item.worldId ~= worldId then
						table.insert(out, item)
					end
				end
				return out
			end)
		end)
	end

	if namesStore and canonKey ~= "" then
		pcall(function()
			(namesStore :: DataStore):RemoveAsync("canon_" .. canonKey)
		end)
	end

	if ownerUserId ~= 0 then
		CoinsService.removeOwnedWorld(ownerUserId, worldId)
	end
	WorldAccessService.unregisterWorld(worldId)
	SubServerMeshService.broadcastWorldDeleted(worldId)

	for _, kicked in kickedPlayers do
		if SubServerMeshService.isDedicatedWorldSubServer() then
			SubServerMeshService.teleportPlayersToHub({ kicked }, "World '" .. worldName .. "' was deleted by Admin", emitLoadProgress)
		elseif kicked ~= player then
			Remotes.WorldSystemSync:FireClient(kicked, {
				type = "ActionResult",
				action = "DeleteWorld",
				ok = true,
				message = "World '" .. worldName .. "' was deleted by Admin",
				worldId = worldId,
			})
		end
	end

	Remotes.WorldSystemSync:FireClient(player, {
		type = "ActionResult",
		action = "DeleteWorld",
		ok = true,
		message = "Deleted world: " .. worldName,
		worldId = worldId,
	})

	for _, p in Players:GetPlayers() do
		sendSnapshot(p)
	end
end

CoinsService.setWalletChangedCallback(function(p: Player)
	if CoinsService.getCoins(p.UserId) >= 100 then
		AchievementsService.recordProgress(p, "rich_coins", 1)
	end
	sendSnapshot(p)
end)
CoinsService.bindReceiptHandler()
buildMenuBackdrop()

WorldAccessService.bindSubServerMeta(function(worldId: string): (string?, string?, number?)
	local mesh = SubServerMeshService.getWorldEntry(worldId)
	local modeLabel = if SubServerMeshService.isDedicatedWorldSubServer()
		then "Private Sub-Server"
		elseif SubServerMeshService.isStudio() then "Studio Sub-Server"
		else "Lobby Hub"
	local subId = string.sub(SubServerMeshService.getSubServerId(), 1, 8)
	local count = if mesh then mesh.playerCount else countLocalWorldPlayers(worldId, nil)
	return modeLabel, subId, count
end)

WorldAccessService.bindEvictionHandler(function(player: Player, reason: string)
	leaveOrReturnToHub(player, reason)
end)

WorldAccessService.bindPersistence(
	function(worldId: string, ownerUserId: number, ownerName: string, members: { [string]: boolean }, salePriceCoins: number?, extra: WorldAccessService.PersistedAccessPayload?)
		local rec = fetchWorldRecord(worldId)
		if not rec then
			return
		end
		rec.ownerUserId = ownerUserId
		rec.ownerName = ownerName
		rec.members = members
		rec.salePriceCoins = salePriceCoins
		if extra then
			rec.restrictedVisitors = extra.restrictedVisitors
			rec.bannedUsers = extra.bannedUsers
			rec.maxPlayers = extra.maxPlayers
			rec.isOpen = extra.isOpen
			rec.visitorDefaultRole = extra.visitorDefaultRole
		end
		saveWorldRecord(rec, true)
		publishWorldMeshHeartbeat(worldId)
		SubServerMeshService.broadcastWorldSettings(worldId, {
			isOpen = rec.isOpen ~= false,
			maxPlayers = WorldSystemTypes.clampMaxPlayers(rec.maxPlayers),
			visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(rec.visitorDefaultRole),
			ownerUserId = rec.ownerUserId,
			ownerName = rec.ownerName,
			salePriceCoins = rec.salePriceCoins,
		})
		scheduleHubSnapshotBroadcast()
	end,
	function(worldId: string, newOwnerId: number, newOwnerName: string, members: { [string]: boolean }, salePriceCoins: number?, extra: WorldAccessService.PersistedAccessPayload?): boolean
		local rec = fetchWorldRecord(worldId)
		if not rec then
			return false
		end
		local prevOwnerId = rec.ownerUserId
		local prevOwnerName = rec.ownerName
		local prevMembers = rec.members
		local prevRestricted = rec.restrictedVisitors
		local prevBanned = rec.bannedUsers
		local prevSalePrice = rec.salePriceCoins

		rec.ownerUserId = newOwnerId
		rec.ownerName = newOwnerName
		rec.members = members
		rec.salePriceCoins = salePriceCoins
		if extra then
			rec.restrictedVisitors = extra.restrictedVisitors
			rec.bannedUsers = extra.bannedUsers
		end

		if not saveWorldRecord(rec, true) then
			rec.ownerUserId = prevOwnerId
			rec.ownerName = prevOwnerName
			rec.members = prevMembers
			rec.restrictedVisitors = prevRestricted
			rec.bannedUsers = prevBanned
			rec.salePriceCoins = prevSalePrice
			worldsById[worldId] = rec
			upsertDirectoryEntry(rec, false)
			return false
		end

		if prevOwnerId ~= 0 and prevOwnerId ~= newOwnerId then
			CoinsService.removeOwnedWorld(prevOwnerId, worldId)
		end
		if newOwnerId ~= 0 then
			CoinsService.addOwnedWorld(newOwnerId, worldId)
		end

		publishWorldMeshHeartbeat(worldId)
		SubServerMeshService.broadcastWorldSettings(worldId, {
			isOpen = rec.isOpen ~= false,
			maxPlayers = WorldSystemTypes.clampMaxPlayers(rec.maxPlayers),
			visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(rec.visitorDefaultRole),
			ownerUserId = rec.ownerUserId,
			ownerName = rec.ownerName,
			salePriceCoins = rec.salePriceCoins,
		})
		scheduleHubSnapshotBroadcast()
		return true
	end
)

SubServerMeshService.bindCallbacks({
	onRemoteInvite = function(targetUserId: number, worldId: string, worldName: string, fromUserId: number, fromName: string)
		local target = Players:GetPlayerByUserId(targetUserId)
		if target and target.Parent and targetUserId ~= fromUserId then
			Remotes.PauseSync:FireClient(target, {
				type = "WorldInvite",
				worldId = worldId,
				worldName = worldName,
				fromUserId = fromUserId,
				fromName = fromName,
			})
		end
	end,
	onRemoteKick = function(worldId: string, targetUserId: number, ban: boolean, reason: string)
		local target = Players:GetPlayerByUserId(targetUserId)
		if target and target.Parent and tostring(target:GetAttribute("ActiveWorldId") or "") == worldId then
			if ban then
				local rec = fetchWorldRecord(worldId, true)
				if rec then
					WorldAccessService.registerWorld(rec.worldId, rec.ownerUserId, rec.ownerName, rec.members, rec.salePriceCoins, {
						maxPlayers = rec.maxPlayers,
						isOpen = rec.isOpen,
						visitorDefaultRole = rec.visitorDefaultRole,
						restrictedVisitors = rec.restrictedVisitors,
						bannedUsers = rec.bannedUsers,
					})
				end
			end
			leaveOrReturnToHub(target, reason)
		end
	end,
	onRemoteWorldSettings = function(worldId: string, settings: { [string]: any })
		worldsById[worldId] = nil
		local rec = fetchWorldRecord(worldId, true)
		if rec and WorldAccessService.getWorldState(worldId) then
			WorldAccessService.registerWorld(rec.worldId, rec.ownerUserId, rec.ownerName, rec.members, rec.salePriceCoins, {
				maxPlayers = rec.maxPlayers,
				isOpen = rec.isOpen,
				visitorDefaultRole = rec.visitorDefaultRole,
				restrictedVisitors = rec.restrictedVisitors,
				bannedUsers = rec.bannedUsers,
			})
			WorldAccessService.syncWorldAttributesAndRoster(worldId)
		end
		if settings.evictVisitors == true then
			for _, p in Players:GetPlayers() do
				if tostring(p:GetAttribute("ActiveWorldId") or "") == worldId and p:GetAttribute("GameMode") == "Playing" then
					if WorldAccessService.getPlayerRoleInWorld(p.UserId, worldId) ~= "operator" then
						leaveOrReturnToHub(p, "World ditutup oleh Operator.")
					end
				end
			end
		end
	end,
	onRemoteWorldDeleted = function(worldId: string)
		local toEvict: { Player } = {}
		for _, p in Players:GetPlayers() do
			if tostring(p:GetAttribute("ActiveWorldId") or "") == worldId then
				table.insert(toEvict, p)
			end
		end
		for _, p in toEvict do
			leaveOrReturnToHub(p, "World ini telah dihapus oleh Admin.")
		end
		WorldApi.unloadWorld(worldId)
		loadedWorldIds[worldId] = nil
		worldsById[worldId] = nil
		WorldAccessService.unregisterWorld(worldId)
	end,
	onTeleportFailed = function(player: Player, errMsg: string)
		emitLoadProgress(player, "world_load", "done", "", "", 100)
		emitLoadProgress(player, "world_leave", "done", "", "", 100)
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "JoinWorld",
			ok = false,
			message = errMsg,
		})
	end,
})
SubServerMeshService.start()

local function handlePlayerJoined(player: Player)
	player:SetAttribute("GameMode", "Menu")
	player:SetAttribute("ActiveWorldId", "")
	player:SetAttribute("ActiveWorldName", "")
	player:SetAttribute("ActiveWorldOwnerId", 0)
	player:SetAttribute("ActiveWorldOwnerName", "")
	player:SetAttribute("ActiveWorldRole", "")
	player:SetAttribute("ActiveWorldSalePrice", 0)
	player:SetAttribute("ActiveWorldMaxPlayers", WorldSystemTypes.DEFAULT_MAX_PLAYERS)
	player:SetAttribute("ActiveWorldIsOpen", true)
	player:SetAttribute("ActiveWorldVisitorDefault", "visitor")
	CoinsService.loadPlayer(player)
	refreshPlayerFriendsAsync(player)

	player:GetAttributeChangedSignal("GameMode"):Connect(function()
		SubServerMeshService.publishPlayerPresence(player, true)
	end)
	player:GetAttributeChangedSignal("ActiveWorldId"):Connect(function()
		SubServerMeshService.publishPlayerPresence(player, true)
	end)
	SubServerMeshService.publishPlayerPresence(player, true)

	local joinWorldId, returnReason = SubServerMeshService.resolveJoinWorldIdForServer(player)
	if joinWorldId and joinWorldId ~= "" then
		task.spawn(function()
			-- Brief yield so LocalPlayer & Remotes listeners finish initializing after server transfer
			task.wait(0.25)
			if not player.Parent then
				return
			end
			emitLoadProgress(player, "world_load", "chunks", "Terhubung ke Private Sub-Server", "Memuat data world...", 20)
			local ok, msg = enterWorldLocal(player, joinWorldId)
			Remotes.WorldSystemSync:FireClient(player, {
				type = "ActionResult",
				action = "JoinWorld",
				ok = ok,
				message = msg,
				worldId = joinWorldId,
			})
			sendSnapshot(player)
			if not ok then
				task.wait(1.2)
				if player.Parent then
					leaveOrReturnToHub(player, msg)
				end
			end
		end)
	elseif returnReason and returnReason ~= "" then
		task.spawn(function()
			task.wait(0.4)
			if player.Parent then
				Remotes.WorldSystemSync:FireClient(player, {
					type = "ActionResult",
					action = "LeaveToMenu",
					ok = false,
					message = returnReason,
				})
				sendSnapshot(player)
			end
		end)
	end

	task.defer(sendSnapshot, player)
	scheduleHubSnapshotBroadcast()
end

Players.PlayerAdded:Connect(handlePlayerJoined)

for _, player in Players:GetPlayers() do
	if not player:GetAttribute("GameMode") then
		handlePlayerJoined(player)
	else
		CoinsService.loadPlayer(player)
		refreshPlayerFriendsAsync(player)
		SubServerMeshService.publishPlayerPresence(player, true)
		task.defer(sendSnapshot, player)
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	local wid = player:GetAttribute("ActiveWorldId")
	if type(wid) == "string" and wid ~= "" then
		player:SetAttribute("GameMode", "Menu")
		player:SetAttribute("ActiveWorldId", "")
		flushDirtyWorld(wid)
		publishWorldMeshHeartbeat(wid)
		if countLocalWorldPlayers(wid, player.UserId) == 0 then
			WorldApi.unloadWorld(wid)
			loadedWorldIds[wid] = nil
		end
	end
	SubServerMeshService.removePlayerPresence(player.UserId)
	CoinsService.unloadPlayer(player)
	friendIdsCache[player.UserId] = nil
	scheduleHubSnapshotBroadcast()
end)

Remotes.WorldSystemAction.OnServerEvent:Connect(function(player: Player, payload: any)
	if type(payload) ~= "table" then
		return
	end
	local action = payload.action
	if type(action) ~= "string" then
		return
	end

	if action == "RequestState" then
		loadPublicDirectory(payload.forceRefresh == true)
		if payload.forceRefresh == true then
			SubServerMeshService.refreshClusterCache(true)
		end
		sendSnapshot(player)
	elseif action == "CheckWorldName" then
		local rawName = tostring(payload.name or "")
		local valid, _, canon, errMsg = WorldSystemTypes.validateWorldName(rawName)
		if not valid then
			Remotes.WorldSystemSync:FireClient(player, {
				type = "NameCheckResult",
				query = rawName,
				available = false,
				message = errMsg,
			})
			return
		end
		local taken = isWorldNameTaken(canon)
		Remotes.WorldSystemSync:FireClient(player, {
			type = "NameCheckResult",
			query = rawName,
			available = not taken,
			message = if taken then "Already taken" else "Available",
		})
	elseif action == "CreateWorld" then
		handleCreateWorld(player, tostring(payload.name or ""), payload)
	elseif action == "DeleteWorld" then
		handleDeleteWorld(player, tostring(payload.worldId or ""))
	elseif action == "JoinWorld" then
		local wid = tostring(payload.worldId or "")
		if wid == "" then
			return
		end
		local ok, msg, teleporting = routePlayerToWorld(player, wid)
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "JoinWorld",
			ok = ok,
			teleporting = teleporting,
			message = msg,
			worldId = wid,
		})
		sendSnapshot(player)
	elseif action == "LeaveToMenu" then
		emitLoadProgress(player, "world_leave", "dots", "Saving level & data...", "Returning to hub menu...", nil)
		leaveOrReturnToHub(player, nil)
	elseif action == "TopUpCoins" then
		local packId = tonumber(payload.packId) or 0
		local ok, msg = CoinsService.processTopUpRequest(player, packId)
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "TopUpCoins",
			ok = ok,
			message = msg,
		})
		sendSnapshot(player)
	elseif action == "TradeCoins" then
		if TradeService.isTrading(player) then
			Remotes.WorldSystemSync:FireClient(player, {
				type = "ActionResult",
				action = "TradeCoins",
				ok = false,
				message = "Finish or cancel active player trade first.",
			})
			return
		end
		local targetUserId = tonumber(payload.targetUserId) or 0
		local amount = tonumber(payload.amount) or 0
		local ok, msg = CoinsService.tradeCoins(player, targetUserId, amount)
		Remotes.WorldSystemSync:FireClient(player, {
			type = "ActionResult",
			action = "TradeCoins",
			ok = ok,
			message = msg,
		})
		sendSnapshot(player)
		if ok then
			local target = Players:GetPlayerByUserId(targetUserId)
			if target and target.Parent then
				Remotes.WorldSystemSync:FireClient(target, {
					type = "ActionResult",
					action = "TradeCoins",
					ok = true,
					message = string.format("+%d Coins received from %s", math.floor(amount), player.DisplayName),
				})
				sendSnapshot(target)
			end
		end
	elseif action == "SearchMultiplayers" then
		SubServerMeshService.refreshClusterCache(true)
		local counts = getOnlineWorldCounts()
		local liveMeshMap = SubServerMeshService.getAllLiveWorldEntries()
		local rawQuery = tostring(payload.query or "")
		local trimmedQuery = (rawQuery:gsub("^%s+", ""):gsub("%s+$", ""))

		local results: { WorldSystemTypes.WorldSummary } = {}
		if trimmedQuery == "" then
			-- Default Multiplayer view: max 10 random active online sub-servers
			results = collectRandomMultiplayerWorlds(player.UserId, counts, liveMeshMap, WorldSystemTypes.MAX_RANDOM_MULTIPLAYER)
		else
			-- Search by world name (supports friends' worlds and offline players' worlds via sharded dir + canonical index)
			loadPublicDirectory(false)
			local lowerQuery = string.lower(trimmedQuery)
			local seen: { [string]: boolean } = {}
			local exactId: string? = nil

			local exactRec = lookupWorldByCanonicalName(trimmedQuery)
			if exactRec and exactRec.ownerUserId ~= player.UserId then
				exactId = exactRec.worldId
				seen[exactRec.worldId] = true
				table.insert(results, recordToSummary(exactRec, counts, liveMeshMap, player.UserId))
			end

			for wid, liveEntry in liveMeshMap do
				if not seen[wid] and liveEntry.ownerUserId ~= player.UserId then
					if string.find(string.lower(liveEntry.name), lowerQuery, 1, true) then
						seen[wid] = true
						local meta = meshEntryToDirectoryFallback(liveEntry, directoryById[wid])
						table.insert(results, recordToSummary(meta, counts, liveMeshMap, player.UserId))
					end
				end
			end

			for _, entry in directoryCache do
				if not seen[entry.worldId] and entry.ownerUserId ~= player.UserId then
					if string.find(string.lower(entry.name), lowerQuery, 1, true) then
						seen[entry.worldId] = true
						table.insert(results, recordToSummary(entry, counts, liveMeshMap, player.UserId))
					end
				end
			end

			for wid, rec in worldsById do
				if not seen[wid] and rec.ownerUserId ~= player.UserId then
					if string.find(string.lower(rec.name), lowerQuery, 1, true) then
						seen[wid] = true
						table.insert(results, recordToSummary(rec, counts, liveMeshMap, player.UserId))
					end
				end
			end

			table.sort(results, function(a, b)
				if exactId then
					if a.worldId == exactId then return true end
					if b.worldId == exactId then return false end
				end
				if a.isOnline ~= b.isOnline then
					return a.isOnline
				end
				if a.playerCount ~= b.playerCount then
					return a.playerCount > b.playerCount
				end
				return a.updatedAt > b.updatedAt
			end)

			while #results > MULTIPLAYER_SEARCH_RESULT_CAP do
				table.remove(results)
			end
		end

		Remotes.WorldSystemSync:FireClient(player, {
			type = "MultiplayerResults",
			worlds = results,
		})
	end
end)

-- Heartbeat active hosted worlds to MemoryStore every 6s & autosave every 30s
task.spawn(function()
	local ticks = 0
	while true do
		task.wait(6)
		ticks += 1
		local counts = getOnlineWorldCounts()
		for worldId in counts do
			publishWorldMeshHeartbeat(worldId)
		end
		if ticks % 5 == 0 then
			flushAllDirtyWorlds()
		end
	end
end)

game:BindToClose(function()
	flushAllDirtyWorlds()
	for wid in loadedWorldIds do
		SubServerMeshService.clearWorldPresence(wid)
	end
	for _, p in Players:GetPlayers() do
		CoinsService.unloadPlayer(p)
	end
end)
