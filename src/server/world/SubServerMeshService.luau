--!strict
-- SubServerMeshService.luau
-- Dedicated per-world Private Reserved Sub-Servers + cross-server mesh (MemoryStore + MessagingService + TeleportService).
-- Supports ratusan pemain serentak dengan kapasitas ter-isolasi maksimal 30 pemain per Private Server World,
-- serta fallback terintegrasi untuk pengujian Roblox Studio.

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PauseSystemTypes = require(Shared:WaitForChild("types"):WaitForChild("PauseSystemTypes"))
local WorldSystemTypes = require(Shared:WaitForChild("types"):WaitForChild("WorldSystemTypes"))

export type WorldMeshEntry = {
	worldId: string,
	name: string,
	ownerUserId: number,
	ownerName: string,
	accessCode: string,
	privateServerId: string,
	jobId: string,
	playerCount: number,
	maxPlayers: number,
	isOpen: boolean,
	visitorDefaultRole: WorldSystemTypes.WorldRole,
	updatedAt: number,
	pendingUntil: number?,
}

export type ClusterNodePlayer = {
	userId: number,
	name: string,
	displayName: string,
	worldId: string,
	worldName: string,
}

export type ClusterNodeEntry = {
	serverId: string,
	role: "Hub" | "World",
	worldId: string,
	worldName: string,
	playerCount: number,
	updatedAt: number,
	players: { ClusterNodePlayer }?,
}

export type UserPresenceEntry = {
	userId: number,
	name: string,
	displayName: string,
	worldId: string,
	worldName: string,
	serverId: string,
	updatedAt: number,
}

export type MeshCallbacks = {
	onRemoteInvite: ((targetUserId: number, worldId: string, worldName: string, fromUserId: number, fromName: string) -> ())?,
	onRemoteKick: ((worldId: string, targetUserId: number, ban: boolean, reason: string) -> ())?,
	onRemoteWorldSettings: ((worldId: string, settings: { [string]: any }) -> ())?,
	onRemoteWorldDeleted: ((worldId: string) -> ())?,
	onTeleportFailed: ((player: Player, errMsg: string) -> ())?,
}

local ACTIVE_WORLDS_MAP = "Bloxcraft_ActiveWorlds_v2"
local SERVER_BINDS_MAP = "Bloxcraft_ServerBinds_v2"
local CLUSTER_NODES_MAP = "Bloxcraft_ClusterNodes_v2"
local ONLINE_USERS_MAP = "Bloxcraft_OnlineUsers_v2"
local MESH_TOPIC = "Bloxcraft_SubServerBus_v2"

local ENTRY_TTL_SEC = 55
local BIND_TTL_SEC = 600
local NODE_TTL_SEC = 45
local USER_PRESENCE_TTL_SEC = 48
local STALE_AFTER_SEC = 42
local HEARTBEAT_INTERVAL_SEC = 6
local CLUSTER_CACHE_TTL_SEC = 4.0
local MIN_FORCE_REFRESH_SEC = 1.5
local PRESENCE_CACHE_TTL_SEC = 4.0
local SORTED_MAP_PAGE_SIZE = 100
local SORTED_MAP_MAX_PAGES = 25
local CLUSTER_PLAYERS_SAMPLE_LIMIT = 40
local BATCH_PRESENCE_CONCURRENCY_CAP = 60

local IS_STUDIO = RunService:IsStudio()
local IS_RESERVED_SERVER = (not IS_STUDIO) and (game.PrivateServerId ~= "") and (game.PrivateServerOwnerId == 0)
local SERVER_ID = if game.JobId ~= "" then game.JobId else ("studio-" .. string.sub(HttpService:GenerateGUID(false), 1, 8))

local worldsMap: MemoryStoreSortedMap? = nil
local bindsMap: MemoryStoreHashMap? = nil
local nodesMap: MemoryStoreSortedMap? = nil
local onlineUsersMap: MemoryStoreHashMap? = nil
local memoryStoreAvailable = false
local messagingAvailable = false

do
	local okW, wRes = pcall(function()
		return MemoryStoreService:GetSortedMap(ACTIVE_WORLDS_MAP)
	end)
	local okB, bRes = pcall(function()
		return MemoryStoreService:GetHashMap(SERVER_BINDS_MAP)
	end)
	local okN, nRes = pcall(function()
		return MemoryStoreService:GetSortedMap(CLUSTER_NODES_MAP)
	end)
	local okU, uRes = pcall(function()
		return MemoryStoreService:GetHashMap(ONLINE_USERS_MAP)
	end)
	if okW and okB and okN and wRes and bRes and nRes then
		worldsMap = wRes
		bindsMap = bRes
		nodesMap = nRes
		if okU and uRes then
			onlineUsersMap = uRes
		end
		memoryStoreAvailable = true
	else
		warn("[SubServerMeshService] MemoryStore unavailable (using local cluster fallback):", wRes or bRes or nRes)
	end
end

local SubServerMeshService = {}

local callbacks: MeshCallbacks = {}
local assignedWorldId: string? = nil
local assignedAccessCode: string? = nil

-- Local cluster fallback / cache (also tracks active simulation in Studio)
local cachedWorldEntries: { [string]: WorldMeshEntry } = {}
local cachedNodeEntries: { [string]: ClusterNodeEntry } = {}
local localUsersPresence: { [number]: UserPresenceEntry } = {}
local userPresenceCache: { [number]: { entry: UserPresenceEntry?, fetchedAt: number } } = {}
local localBindTable: { [string]: any } = {}
local lastClusterFetchAt = 0
local lastNodePublishAt = 0
local lastPresencePublishAt: { [number]: number } = {}
local started = false

local function nowUnix(): number
	return os.time()
end

local function isFresh(updatedAt: number?): boolean
	return type(updatedAt) == "number" and (nowUnix() - updatedAt) <= STALE_AFTER_SEC
end

local function cloneWorldEntry(e: WorldMeshEntry): WorldMeshEntry
	return {
		worldId = e.worldId,
		name = e.name,
		ownerUserId = e.ownerUserId,
		ownerName = e.ownerName,
		accessCode = e.accessCode,
		privateServerId = e.privateServerId,
		jobId = e.jobId,
		playerCount = e.playerCount,
		maxPlayers = e.maxPlayers,
		isOpen = e.isOpen,
		visitorDefaultRole = e.visitorDefaultRole,
		updatedAt = e.updatedAt,
		pendingUntil = e.pendingUntil,
	}
end

function SubServerMeshService.isStudio(): boolean
	return IS_STUDIO
end

function SubServerMeshService.isDedicatedWorldSubServer(): boolean
	return IS_RESERVED_SERVER
end

function SubServerMeshService.getServerRole(): "Hub" | "World"
	if IS_RESERVED_SERVER or (assignedWorldId ~= nil and assignedWorldId ~= "") then
		return "World"
	end
	return "Hub"
end

function SubServerMeshService.getSubServerId(): string
	return SERVER_ID
end

function SubServerMeshService.getAssignedWorldId(): string?
	return assignedWorldId
end

function SubServerMeshService.bindCallbacks(cb: MeshCallbacks)
	callbacks = cb
end

local function publishBusEvent(kind: string, body: { [string]: any })
	local packet = table.clone(body)
	packet._kind = kind
	packet._sender = SERVER_ID
	packet._ts = nowUnix()

	if not messagingAvailable then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			MessagingService:PublishAsync(MESH_TOPIC, packet)
		end)
		if not ok then
			warn("[SubServerMeshService] PublishAsync failed:", kind, err)
		end
	end)
end

local function presenceKey(userId: number): string
	return "u_" .. tostring(userId)
end

local function readPlayerPresenceEntry(player: Player): UserPresenceEntry
	local isPlaying = player:GetAttribute("GameMode") == "Playing"
	local wid = if isPlaying then tostring(player:GetAttribute("ActiveWorldId") or "") else ""
	local wName = if isPlaying then tostring(player:GetAttribute("ActiveWorldName") or "") else ""
	return {
		userId = player.UserId,
		name = player.Name,
		displayName = player.DisplayName,
		worldId = wid,
		worldName = wName,
		serverId = SERVER_ID,
		updatedAt = nowUnix(),
	}
end

function SubServerMeshService.publishPlayerPresence(player: Player, force: boolean?)
	local uid = player.UserId
	if not player.Parent then
		return
	end
	local now = os.clock()
	if not force and lastPresencePublishAt[uid] and (now - lastPresencePublishAt[uid]) < 3.0 then
		-- Always update fast in-memory copy even when network write is throttled
		local fastEntry = readPlayerPresenceEntry(player)
		localUsersPresence[uid] = fastEntry
		userPresenceCache[uid] = { entry = fastEntry, fetchedAt = now }
		return
	end
	lastPresencePublishAt[uid] = now

	local entry = readPlayerPresenceEntry(player)
	localUsersPresence[uid] = entry
	userPresenceCache[uid] = { entry = entry, fetchedAt = now }

	if memoryStoreAvailable and onlineUsersMap then
		local key = presenceKey(uid)
		task.spawn(function()
			pcall(function()
				(onlineUsersMap :: MemoryStoreHashMap):SetAsync(key, entry, USER_PRESENCE_TTL_SEC)
			end)
		end)
	end
end

function SubServerMeshService.removePlayerPresence(userId: number)
	localUsersPresence[userId] = nil
	userPresenceCache[userId] = nil
	lastPresencePublishAt[userId] = nil
	if memoryStoreAvailable and onlineUsersMap then
		local key = presenceKey(userId)
		task.spawn(function()
			pcall(function()
				(onlineUsersMap :: MemoryStoreHashMap):RemoveAsync(key)
			end)
		end)
	end
end

function SubServerMeshService.getUserPresence(userId: number): UserPresenceEntry?
	if userId == 0 then
		return nil
	end
	local localPlayer = Players:GetPlayerByUserId(userId)
	if localPlayer and localPlayer.Parent then
		local live = readPlayerPresenceEntry(localPlayer)
		localUsersPresence[userId] = live
		return live
	end

	local localMem = localUsersPresence[userId]
	if localMem and isFresh(localMem.updatedAt) then
		return localMem
	end

	local now = os.clock()
	local cached = userPresenceCache[userId]
	if cached and (now - cached.fetchedAt) <= PRESENCE_CACHE_TTL_SEC then
		if cached.entry and isFresh(cached.entry.updatedAt) then
			return cached.entry
		end
		return nil
	end

	if memoryStoreAvailable and onlineUsersMap then
		local ok, raw = pcall(function()
			return (onlineUsersMap :: MemoryStoreHashMap):GetAsync(presenceKey(userId))
		end)
		if ok and type(raw) == "table" and type(raw.userId) == "number" and isFresh(raw.updatedAt) then
			local parsed: UserPresenceEntry = {
				userId = raw.userId,
				name = tostring(raw.name or ""),
				displayName = tostring(raw.displayName or raw.name or "Player"),
				worldId = tostring(raw.worldId or ""),
				worldName = tostring(raw.worldName or ""),
				serverId = tostring(raw.serverId or ""),
				updatedAt = raw.updatedAt,
			}
			userPresenceCache[userId] = { entry = parsed, fetchedAt = os.clock() }
			return parsed
		end
		userPresenceCache[userId] = { entry = nil, fetchedAt = os.clock() }
	end
	return nil
end

function SubServerMeshService.getUsersPresenceBatch(userIds: { number }): { [number]: UserPresenceEntry }
	local result: { [number]: UserPresenceEntry } = {}
	local toFetch: { number } = {}
	local queued: { [number]: boolean } = {}
	local now = os.clock()

	for _, uid in userIds do
		if type(uid) == "number" and uid ~= 0 and not queued[uid] then
			queued[uid] = true
			local localPlayer = Players:GetPlayerByUserId(uid)
			if localPlayer and localPlayer.Parent then
				local live = readPlayerPresenceEntry(localPlayer)
				localUsersPresence[uid] = live
				result[uid] = live
			elseif localUsersPresence[uid] and isFresh(localUsersPresence[uid].updatedAt) then
				result[uid] = localUsersPresence[uid]
			else
				local cached = userPresenceCache[uid]
				if cached and (now - cached.fetchedAt) <= PRESENCE_CACHE_TTL_SEC then
					if cached.entry and isFresh(cached.entry.updatedAt) then
						result[uid] = cached.entry
					end
				elseif memoryStoreAvailable and onlineUsersMap and #toFetch < BATCH_PRESENCE_CONCURRENCY_CAP then
					table.insert(toFetch, uid)
				end
			end
		end
	end

	if #toFetch == 0 then
		return result
	end

	local remaining = #toFetch
	for _, uid in toFetch do
		task.spawn(function()
			local ok, raw = pcall(function()
				return (onlineUsersMap :: MemoryStoreHashMap):GetAsync(presenceKey(uid))
			end)
			if ok and type(raw) == "table" and type(raw.userId) == "number" and isFresh(raw.updatedAt) then
				local parsed: UserPresenceEntry = {
					userId = raw.userId,
					name = tostring(raw.name or ""),
					displayName = tostring(raw.displayName or raw.name or "Player"),
					worldId = tostring(raw.worldId or ""),
					worldName = tostring(raw.worldName or ""),
					serverId = tostring(raw.serverId or ""),
					updatedAt = raw.updatedAt,
				}
				userPresenceCache[uid] = { entry = parsed, fetchedAt = os.clock() }
				result[uid] = parsed
			else
				userPresenceCache[uid] = { entry = nil, fetchedAt = os.clock() }
			end
			remaining -= 1
		end)
	end

	local deadline = os.clock() + 1.2
	while remaining > 0 and os.clock() < deadline do
		task.wait(0.05)
	end

	return result
end

local function publishAllLocalPlayersPresence(force: boolean?)
	for _, p in Players:GetPlayers() do
		SubServerMeshService.publishPlayerPresence(p, force)
	end
end

local function publishLocalServerNode(force: boolean?)
	local now = os.clock()
	if not force and (now - lastNodePublishAt) < 2.0 then
		return
	end
	lastNodePublishAt = now

	local role = SubServerMeshService.getServerRole()
	local activeWid = assignedWorldId or ""
	local activeWName = ""
	if activeWid ~= "" and cachedWorldEntries[activeWid] then
		activeWName = cachedWorldEntries[activeWid].name
	else
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("GameMode") == "Playing" then
				local wid = tostring(p:GetAttribute("ActiveWorldId") or "")
				if wid ~= "" then
					if activeWid == "" then
						activeWid = wid
					end
					if wid == activeWid then
						activeWName = tostring(p:GetAttribute("ActiveWorldName") or "")
						break
					end
				end
			end
		end
	end

	-- Keep node entry strictly scalar (~120B) so 1,000+ CCU never bloats ClusterNodes SortedMap
	local node: ClusterNodeEntry = {
		serverId = SERVER_ID,
		role = role,
		worldId = activeWid,
		worldName = activeWName,
		playerCount = #Players:GetPlayers(),
		updatedAt = nowUnix(),
		players = nil,
	}
	cachedNodeEntries[SERVER_ID] = node

	if memoryStoreAvailable and nodesMap then
		task.spawn(function()
			pcall(function()
				(nodesMap :: MemoryStoreSortedMap):SetAsync(SERVER_ID, node, NODE_TTL_SEC)
			end)
		end)
	end
	publishAllLocalPlayersPresence(force)
end

function SubServerMeshService.publishWorldHeartbeat(info: {
	worldId: string,
	name: string,
	ownerUserId: number,
	ownerName: string,
	playerCount: number,
	maxPlayers: number,
	isOpen: boolean,
	visitorDefaultRole: WorldSystemTypes.WorldRole,
	accessCode: string?,
})
	if info.worldId == "" then
		return
	end
	local prev = cachedWorldEntries[info.worldId]
	local accessCode = if type(info.accessCode) == "string" and info.accessCode ~= ""
		then info.accessCode
		elseif assignedWorldId == info.worldId and assignedAccessCode then assignedAccessCode
		elseif prev and prev.accessCode ~= "" then prev.accessCode
		else (if IS_STUDIO then ("studio-sub-" .. info.worldId) else "")

	local entry: WorldMeshEntry = {
		worldId = info.worldId,
		name = info.name,
		ownerUserId = info.ownerUserId,
		ownerName = info.ownerName,
		accessCode = accessCode,
		privateServerId = if game.PrivateServerId ~= "" then game.PrivateServerId elseif prev then prev.privateServerId else SERVER_ID,
		jobId = SERVER_ID,
		playerCount = math.max(0, info.playerCount),
		maxPlayers = WorldSystemTypes.clampMaxPlayers(info.maxPlayers),
		isOpen = info.isOpen ~= false,
		visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(info.visitorDefaultRole),
		updatedAt = nowUnix(),
	}
	cachedWorldEntries[info.worldId] = entry
	if IS_RESERVED_SERVER or assignedWorldId == info.worldId then
		assignedWorldId = info.worldId
		if entry.accessCode ~= "" then
			assignedAccessCode = entry.accessCode
		end
	end

	if memoryStoreAvailable and worldsMap then
		task.spawn(function()
			pcall(function()
				(worldsMap :: MemoryStoreSortedMap):UpdateAsync(info.worldId, function(old)
					local merged = table.clone(entry)
					if type(old) == "table" then
						if merged.accessCode == "" and type(old.accessCode) == "string" then
							merged.accessCode = old.accessCode
						end
					end
					return merged
				end, ENTRY_TTL_SEC)
			end)
			if game.PrivateServerId ~= "" and bindsMap then
				pcall(function()
					(bindsMap :: MemoryStoreHashMap):SetAsync("psid_" .. game.PrivateServerId, info.worldId, BIND_TTL_SEC)
				end)
			end
		end)
	end
	publishLocalServerNode(false)
end

function SubServerMeshService.clearWorldPresence(worldId: string)
	if worldId == "" then
		return
	end
	cachedWorldEntries[worldId] = nil
	if memoryStoreAvailable and worldsMap then
		task.spawn(function()
			pcall(function()
				(worldsMap :: MemoryStoreSortedMap):RemoveAsync(worldId)
			end)
		end)
	end
	publishBusEvent("DirectoryRefresh", { worldId = worldId })
end

local function readSortedMapAll(sortedMap: MemoryStoreSortedMap, maxPages: number?): (boolean, { any })
	local allItems: { any } = {}
	local pageLimit = maxPages or SORTED_MAP_MAX_PAGES
	local exclusiveLowerBound: string? = nil

	for _page = 1, pageLimit do
		local okPage, items = pcall(function()
			if exclusiveLowerBound ~= nil then
				return sortedMap:GetRangeAsync(Enum.SortDirection.Ascending, SORTED_MAP_PAGE_SIZE, exclusiveLowerBound)
			else
				return sortedMap:GetRangeAsync(Enum.SortDirection.Ascending, SORTED_MAP_PAGE_SIZE)
			end
		end)
		if not okPage or type(items) ~= "table" then
			return #allItems > 0, allItems
		end
		for _, pair in items do
			table.insert(allItems, pair)
		end
		if #items < SORTED_MAP_PAGE_SIZE then
			break
		end
		local lastPair = items[#items]
		local nextBound = if type(lastPair) == "table" and type(lastPair.key) == "string" then lastPair.key else nil
		if not nextBound or nextBound == exclusiveLowerBound then
			break
		end
		exclusiveLowerBound = nextBound
	end
	return true, allItems
end

-- Exposed for deterministic verification of sorted-map pagination (>100 items)
function SubServerMeshService._readSortedMapPaginated(sortedMap: any, maxPages: number?): (boolean, { any })
	return readSortedMapAll(sortedMap :: MemoryStoreSortedMap, maxPages)
end

local clusterRefreshInFlight = false

function SubServerMeshService.refreshClusterCache(force: boolean?)
	local now = os.clock()
	local ttl = if force then MIN_FORCE_REFRESH_SEC else CLUSTER_CACHE_TTL_SEC
	if (now - lastClusterFetchAt) < ttl then
		return
	end
	if clusterRefreshInFlight then
		local waitUntil = os.clock() + 1.2
		while clusterRefreshInFlight and os.clock() < waitUntil do
			task.wait(0.05)
		end
		return
	end

	clusterRefreshInFlight = true
	lastClusterFetchAt = now
	publishLocalServerNode(false)

	if not memoryStoreAvailable then
		clusterRefreshInFlight = false
		return
	end

	local pending = (if worldsMap then 1 else 0) + (if nodesMap then 1 else 0)

	if worldsMap then
		task.spawn(function()
			local okW, itemsW = readSortedMapAll(worldsMap :: MemoryStoreSortedMap, SORTED_MAP_MAX_PAGES)
			if okW then
				local freshMap: { [string]: WorldMeshEntry } = {}
				for _, pair in itemsW do
					local val = pair and pair.value
					if type(val) == "table" and type(val.worldId) == "string" and isFresh(val.updatedAt) then
						freshMap[val.worldId] = val :: WorldMeshEntry
					end
				end
				-- Preserve active worlds hosted locally in this process so they don't flicker out before async writes settle
				for wid, entry in cachedWorldEntries do
					if entry.jobId == SERVER_ID and isFresh(entry.updatedAt) and not freshMap[wid] then
						freshMap[wid] = entry
					end
				end
				cachedWorldEntries = freshMap
			end
			pending -= 1
		end)
	end

	if nodesMap then
		task.spawn(function()
			local okN, itemsN = readSortedMapAll(nodesMap :: MemoryStoreSortedMap, SORTED_MAP_MAX_PAGES)
			if okN then
				local freshNodes: { [string]: ClusterNodeEntry } = {}
				for _, pair in itemsN do
					local val = pair and pair.value
					if type(val) == "table" and type(val.serverId) == "string" and isFresh(val.updatedAt) then
						freshNodes[val.serverId] = val :: ClusterNodeEntry
					end
				end
				if cachedNodeEntries[SERVER_ID] then
					freshNodes[SERVER_ID] = cachedNodeEntries[SERVER_ID]
				end
				cachedNodeEntries = freshNodes
			end
			pending -= 1
		end)
	end

	local deadline = os.clock() + 2.0
	while pending > 0 and os.clock() < deadline do
		task.wait(0.05)
	end
	clusterRefreshInFlight = false
end

function SubServerMeshService.getWorldEntry(worldId: string): WorldMeshEntry?
	SubServerMeshService.refreshClusterCache(false)
	local e = cachedWorldEntries[worldId]
	if e and isFresh(e.updatedAt) then
		return cloneWorldEntry(e)
	end
	return nil
end

function SubServerMeshService.getAllLiveWorldEntries(): { [string]: WorldMeshEntry }
	SubServerMeshService.refreshClusterCache(false)
	local out: { [string]: WorldMeshEntry } = {}
	for wid, e in cachedWorldEntries do
		if isFresh(e.updatedAt) then
			out[wid] = cloneWorldEntry(e)
		end
	end
	return out
end

function SubServerMeshService.getClusterSummary(): WorldSystemTypes.ClusterSummary
	SubServerMeshService.refreshClusterCache(false)
	local serverCount = 0
	local playerCount = 0
	for _, node in cachedNodeEntries do
		if isFresh(node.updatedAt) then
			serverCount += 1
			playerCount += math.max(0, node.playerCount or 0)
		end
	end
	if serverCount == 0 then
		serverCount = 1
		playerCount = #Players:GetPlayers()
	end
	return {
		serverRole = SubServerMeshService.getServerRole(),
		subServerId = string.sub(SERVER_ID, 1, 10),
		totalSubServers = serverCount,
		totalPlayers = playerCount,
	}
end

function SubServerMeshService.getClusterPlayers(
	excludeUserId: number?,
	friendIds: { [number]: boolean }?,
	maxTotal: number?
): { PauseSystemTypes.ClusterPlayerInfo }
	SubServerMeshService.refreshClusterCache(false)
	local cap = math.max(1, maxTotal or CLUSTER_PLAYERS_SAMPLE_LIMIT)
	local out: { PauseSystemTypes.ClusterPlayerInfo } = {}
	local seen: { [number]: boolean } = {}

	local function pushInfo(info: PauseSystemTypes.ClusterPlayerInfo)
		if info.userId == excludeUserId or seen[info.userId] or #out >= cap then
			return
		end
		seen[info.userId] = true
		table.insert(out, info)
	end

	-- 1. Local players first for instant same-server accuracy
	for _, p in Players:GetPlayers() do
		if p.UserId ~= excludeUserId then
			local isPlaying = p:GetAttribute("GameMode") == "Playing"
			local wid = if isPlaying then tostring(p:GetAttribute("ActiveWorldId") or "") else ""
			local wName = if isPlaying then tostring(p:GetAttribute("ActiveWorldName") or "") else ""
			pushInfo({
				userId = p.UserId,
				name = p.Name,
				displayName = p.DisplayName,
				worldId = if wid ~= "" then wid else nil,
				worldName = if wName ~= "" then wName else nil,
				serverId = SERVER_ID,
			})
		end
	end

	-- 2. Online friends via O(1) HashMap presence lookups (not capped out by Hub crowd)
	if friendIds and #out < cap then
		local queryIds: { number } = {}
		for fid in friendIds do
			if fid ~= excludeUserId and not seen[fid] then
				table.insert(queryIds, fid)
			end
		end
		if #queryIds > 0 then
			local presences = SubServerMeshService.getUsersPresenceBatch(queryIds)
			for _, pr in presences do
				pushInfo({
					userId = pr.userId,
					name = pr.name,
					displayName = pr.displayName,
					worldId = if pr.worldId ~= "" then pr.worldId else nil,
					worldName = if pr.worldName ~= "" then pr.worldName else nil,
					serverId = pr.serverId,
				})
				if #out >= cap then
					break
				end
			end
		end
	end

	-- 3. Fill remaining sample slots from cached online presences and active world hosts
	if #out < cap then
		for _, pr in localUsersPresence do
			if isFresh(pr.updatedAt) then
				pushInfo({
					userId = pr.userId,
					name = pr.name,
					displayName = pr.displayName,
					worldId = if pr.worldId ~= "" then pr.worldId else nil,
					worldName = if pr.worldName ~= "" then pr.worldName else nil,
					serverId = pr.serverId,
				})
				if #out >= cap then
					break
				end
			end
		end
	end

	if #out < cap then
		for _, entry in cachedWorldEntries do
			if isFresh(entry.updatedAt) and entry.ownerUserId > 0 and entry.playerCount > 0 then
				pushInfo({
					userId = entry.ownerUserId,
					name = entry.ownerName,
					displayName = entry.ownerName,
					worldId = entry.worldId,
					worldName = entry.name,
					serverId = entry.jobId,
				})
				if #out >= cap then
					break
				end
			end
		end
	end

	table.sort(out, function(a, b)
		return a.displayName < b.displayName
	end)
	return out
end

-- Verifies dedicated private server startup worldId from TeleportData + MemoryStore server binding.
function SubServerMeshService.resolveJoinWorldIdForServer(player: Player): (string?, string?)
	local okJoin, joinData = pcall(function()
		return player:GetJoinData()
	end)
	local tpData = if okJoin and type(joinData) == "table" then joinData.TeleportData else nil

	if type(tpData) == "table" and tpData.kind == "ReturnHub" then
		local reason = if type(tpData.reason) == "string" and tpData.reason ~= "" then tpData.reason else nil
		return nil, reason
	end

	if assignedWorldId and assignedWorldId ~= "" then
		return assignedWorldId, nil
	end

	-- 1. Check PrivateServerId bind in MemoryStore (authoritative across reconnects)
	if IS_RESERVED_SERVER and memoryStoreAvailable and bindsMap and game.PrivateServerId ~= "" then
		local okP, psWid = pcall(function()
			return (bindsMap :: MemoryStoreHashMap):GetAsync("psid_" .. game.PrivateServerId)
		end)
		if okP and type(psWid) == "string" and psWid ~= "" then
			assignedWorldId = psWid
			return psWid, nil
		end
	end

	-- 2. Check TeleportData paired with server-side MemoryStore reserve-code bind
	if type(tpData) == "table" and tpData.kind == "JoinWorld" and type(tpData.worldId) == "string" and tpData.worldId ~= "" then
		local claimedWid = tpData.worldId :: string
		local accessCode = if type(tpData.accessCode) == "string" then tpData.accessCode else ""
		if IS_RESERVED_SERVER then
			if memoryStoreAvailable and bindsMap and accessCode ~= "" then
				local okB, bindRecord = pcall(function()
					return (bindsMap :: MemoryStoreHashMap):GetAsync("bind_" .. accessCode)
				end)
				if okB and type(bindRecord) == "table" and bindRecord.worldId == claimedWid then
					assignedWorldId = claimedWid
					assignedAccessCode = accessCode
					pcall(function()
						(bindsMap :: MemoryStoreHashMap):SetAsync("psid_" .. game.PrivateServerId, claimedWid, BIND_TTL_SEC)
					end)
					return claimedWid, nil
				end
			end
			-- Fallback if MemoryStore read timed out on boot: trust same-universe TeleportData inside ReservedServer
			assignedWorldId = claimedWid
			if accessCode ~= "" then
				assignedAccessCode = accessCode
			end
			return claimedWid, nil
		end
	end

	return nil, nil
end

function SubServerMeshService.acquireWorldSubServer(worldMeta: {
	worldId: string,
	name: string,
	ownerUserId: number,
	ownerName: string,
	maxPlayers: number,
	isOpen: boolean,
	visitorDefaultRole: WorldSystemTypes.WorldRole,
}): (boolean, string, WorldMeshEntry?)
	local wid = worldMeta.worldId
	if wid == "" then
		return false, "Invalid worldId", nil
	end

	-- Check cached/live entry first
	local existing = SubServerMeshService.getWorldEntry(wid)
	if existing and existing.accessCode ~= "" and isFresh(existing.updatedAt) then
		return true, "Reused active private sub-server", existing
	end

	if IS_STUDIO then
		local simEntry: WorldMeshEntry = {
			worldId = wid,
			name = worldMeta.name,
			ownerUserId = worldMeta.ownerUserId,
			ownerName = worldMeta.ownerName,
			accessCode = "studio-sub-" .. wid,
			privateServerId = "studio-ps-" .. wid,
			jobId = SERVER_ID,
			playerCount = if existing then existing.playerCount else 0,
			maxPlayers = WorldSystemTypes.clampMaxPlayers(worldMeta.maxPlayers),
			isOpen = worldMeta.isOpen ~= false,
			visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(worldMeta.visitorDefaultRole),
			updatedAt = nowUnix(),
		}
		cachedWorldEntries[wid] = simEntry
		localBindTable["bind_" .. simEntry.accessCode] = { worldId = wid }
		return true, "Studio simulated sub-server ready", simEntry
	end

	-- Live Roblox: two-phase reservation lock (never yield inside UpdateAsync)
	local wonLock = false
	if memoryStoreAvailable and worldsMap then
		for attempt = 1, 6 do
			local gotCode: WorldMeshEntry? = nil
			local waitOther = false
			local nowTs = nowUnix()

			local okU, resultU = pcall(function()
				return (worldsMap :: MemoryStoreSortedMap):UpdateAsync(wid, function(old)
					if type(old) == "table" then
						if type(old.accessCode) == "string" and old.accessCode ~= "" and isFresh(old.updatedAt) then
							gotCode = old :: WorldMeshEntry
							return old
						end
						if type(old.pendingUntil) == "number" and old.pendingUntil > nowTs and old.jobId ~= SERVER_ID then
							waitOther = true
							return old
						end
					end
					wonLock = true
					return {
						worldId = wid,
						name = worldMeta.name,
						ownerUserId = worldMeta.ownerUserId,
						ownerName = worldMeta.ownerName,
						accessCode = "",
						privateServerId = "",
						jobId = SERVER_ID,
						playerCount = 0,
						maxPlayers = WorldSystemTypes.clampMaxPlayers(worldMeta.maxPlayers),
						isOpen = worldMeta.isOpen ~= false,
						visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(worldMeta.visitorDefaultRole),
						updatedAt = nowTs,
						pendingUntil = nowTs + 6,
					}
				end, ENTRY_TTL_SEC)
			end)

			if okU and gotCode then
				cachedWorldEntries[wid] = gotCode
				return true, "Joined active private sub-server", gotCode
			end
			if okU and wonLock then
				break
			end
			if waitOther or attempt < 6 then
				task.wait(0.35)
			else
				break
			end
			local _ = resultU
		end
	end

	-- Reserve fresh Roblox Private Server
	local okReserve, accessCodeOrErr, privateServerId = pcall(function()
		return TeleportService:ReserveServerAsync(game.PlaceId)
	end)
	if not okReserve or type(accessCodeOrErr) ~= "string" or accessCodeOrErr == "" then
		if memoryStoreAvailable and worldsMap and wonLock then
			pcall(function()
				(worldsMap :: MemoryStoreSortedMap):RemoveAsync(wid)
			end)
		end
		return false, "Gagal membuat Private Server: " .. tostring(accessCodeOrErr), nil
	end

	local newCode = accessCodeOrErr :: string
	local newPsId = tostring(privateServerId or "")
	local freshEntry: WorldMeshEntry = {
		worldId = wid,
		name = worldMeta.name,
		ownerUserId = worldMeta.ownerUserId,
		ownerName = worldMeta.ownerName,
		accessCode = newCode,
		privateServerId = newPsId,
		jobId = SERVER_ID,
		playerCount = 0,
		maxPlayers = WorldSystemTypes.clampMaxPlayers(worldMeta.maxPlayers),
		isOpen = worldMeta.isOpen ~= false,
		visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(worldMeta.visitorDefaultRole),
		updatedAt = nowUnix(),
	}
	cachedWorldEntries[wid] = freshEntry

	if memoryStoreAvailable and worldsMap and bindsMap then
		pcall(function()
			(bindsMap :: MemoryStoreHashMap):SetAsync("bind_" .. newCode, {
				worldId = wid,
				ownerUserId = worldMeta.ownerUserId,
				createdAt = nowUnix(),
			}, BIND_TTL_SEC)
		end)
		pcall(function()
			(worldsMap :: MemoryStoreSortedMap):SetAsync(wid, freshEntry, ENTRY_TTL_SEC)
		end)
	end

	publishBusEvent("DirectoryRefresh", { worldId = wid })
	return true, "Reserved dedicated private sub-server", freshEntry
end

function SubServerMeshService.teleportPlayersToWorld(
	players: { Player },
	worldMeta: {
		worldId: string,
		name: string,
		ownerUserId: number,
		ownerName: string,
		maxPlayers: number,
		isOpen: boolean,
		visitorDefaultRole: WorldSystemTypes.WorldRole,
	},
	emitProgressFn: ((Player, string, string, string, string, number?) -> ())?
): (boolean, string)
	if #players == 0 then
		return false, "No players to teleport"
	end

	if emitProgressFn then
		for _, p in players do
			emitProgressFn(p, "world_load", "chunks", "Menyiapkan Private Sub-Server...", worldMeta.name, 22)
		end
	end

	local okAcq, acqMsg, entry = SubServerMeshService.acquireWorldSubServer(worldMeta)
	if not okAcq or not entry then
		if emitProgressFn then
			for _, p in players do
				emitProgressFn(p, "world_load", "done", "", "", 100)
			end
		end
		return false, acqMsg
	end

	if IS_STUDIO then
		return true, "Studio simulation ready"
	end

	if emitProgressFn then
		for _, p in players do
			emitProgressFn(p, "world_load", "chunks", "Menghubungkan ke Private Server...", worldMeta.name, 65)
		end
	end

	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = entry.accessCode
	options:SetTeleportData({
		kind = "JoinWorld",
		worldId = worldMeta.worldId,
		worldName = worldMeta.name,
		accessCode = entry.accessCode,
		fromServerId = SERVER_ID,
	})

	local okTp, tpErr = pcall(function()
		return TeleportService:TeleportAsync(game.PlaceId, players, options)
	end)
	if not okTp then
		if emitProgressFn then
			for _, p in players do
				emitProgressFn(p, "world_load", "done", "", "", 100)
			end
		end
		return false, "Gagal pindah ke Private Server: " .. tostring(tpErr)
	end

	return true, "Menghubungkan ke Private Sub-Server " .. worldMeta.name .. "..."
end

function SubServerMeshService.teleportPlayersToHub(
	players: { Player },
	reasonMessage: string?,
	emitProgressFn: ((Player, string, string, string, string, number?) -> ())?
): (boolean, string)
	if #players == 0 then
		return true, "No players"
	end

	if emitProgressFn then
		for _, p in players do
			emitProgressFn(p, "world_leave", "dots", "Menyimpan data & kembali ke Lobby...", reasonMessage or "Menghubungkan ke Hub Server...", nil)
		end
	end

	if IS_STUDIO or not IS_RESERVED_SERVER then
		return true, "Returned to Menu"
	end

	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({
		kind = "ReturnHub",
		reason = reasonMessage or "Kembali ke Lobby Hub.",
		fromServerId = SERVER_ID,
	})

	local okTp, tpErr = pcall(function()
		return TeleportService:TeleportAsync(game.PlaceId, players, options)
	end)
	if not okTp then
		return false, "Gagal kembali ke Hub Server: " .. tostring(tpErr)
	end
	return true, reasonMessage or "Returning to Lobby..."
end

function SubServerMeshService.broadcastWorldSettings(worldId: string, settings: {
	isOpen: boolean,
	maxPlayers: number,
	visitorDefaultRole: WorldSystemTypes.WorldRole,
	ownerUserId: number?,
	ownerName: string?,
	salePriceCoins: number?,
	evictVisitors: boolean?,
})
	local existing = cachedWorldEntries[worldId]
	if existing then
		existing.isOpen = settings.isOpen
		existing.maxPlayers = WorldSystemTypes.clampMaxPlayers(settings.maxPlayers)
		existing.visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(settings.visitorDefaultRole)
		existing.updatedAt = nowUnix()
	end
	lastClusterFetchAt = 0
	publishBusEvent("WorldSettingsChanged", {
		worldId = worldId,
		isOpen = settings.isOpen,
		maxPlayers = WorldSystemTypes.clampMaxPlayers(settings.maxPlayers),
		visitorDefaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(settings.visitorDefaultRole),
		ownerUserId = settings.ownerUserId,
		ownerName = settings.ownerName,
		salePriceCoins = settings.salePriceCoins,
		evictVisitors = settings.evictVisitors == true,
	})
end

function SubServerMeshService.broadcastGlobalInvite(targetUserId: number, worldId: string, worldName: string, fromUserId: number, fromName: string)
	publishBusEvent("GlobalInvite", {
		targetUserId = targetUserId,
		worldId = worldId,
		worldName = worldName,
		fromUserId = fromUserId,
		fromName = fromName,
	})
end

function SubServerMeshService.broadcastKickFromWorld(worldId: string, targetUserId: number, ban: boolean, reason: string)
	publishBusEvent("KickPlayer", {
		worldId = worldId,
		targetUserId = targetUserId,
		ban = ban,
		reason = reason,
	})
end

function SubServerMeshService.broadcastWorldDeleted(worldId: string)
	SubServerMeshService.clearWorldPresence(worldId)
	publishBusEvent("WorldDeleted", {
		worldId = worldId,
	})
end

function SubServerMeshService.start()
	if started then
		return
	end
	started = true

	-- Try subscribing cross-server mesh topic
	task.spawn(function()
		local okSub, errSub = pcall(function()
			MessagingService:SubscribeAsync(MESH_TOPIC, function(message: any)
				local data = if type(message) == "table" then message.Data else nil
				if type(data) ~= "table" or data._sender == SERVER_ID then
					return
				end
				lastClusterFetchAt = 0
				local kind = data._kind
				if kind == "GlobalInvite" then
					if callbacks.onRemoteInvite then
						callbacks.onRemoteInvite(
							tonumber(data.targetUserId) or 0,
							tostring(data.worldId or ""),
							tostring(data.worldName or "World"),
							tonumber(data.fromUserId) or 0,
							tostring(data.fromName or "Player")
						)
					end
				elseif kind == "KickPlayer" then
					if callbacks.onRemoteKick then
						callbacks.onRemoteKick(
							tostring(data.worldId or ""),
							tonumber(data.targetUserId) or 0,
							data.ban == true,
							tostring(data.reason or "Kamu dikeluarkan oleh Operator world.")
						)
					end
				elseif kind == "WorldSettingsChanged" then
					if callbacks.onRemoteWorldSettings then
						callbacks.onRemoteWorldSettings(tostring(data.worldId or ""), data)
					end
				elseif kind == "WorldDeleted" then
					local wid = tostring(data.worldId or "")
					cachedWorldEntries[wid] = nil
					if callbacks.onRemoteWorldDeleted then
						callbacks.onRemoteWorldDeleted(wid)
					end
				end
			end)
		end)
		if okSub then
			messagingAvailable = true
		else
			warn("[SubServerMeshService] MessagingService unavailable:", errSub)
		end
	end)

	TeleportService.TeleportInitFailed:Connect(function(player: Player, teleportResult: Enum.TeleportResult, errorMessage: string)
		local msg = string.format("Teleport gagal (%s): %s", teleportResult.Name, errorMessage)
		warn("[SubServerMeshService]", player.Name, msg)
		if callbacks.onTeleportFailed then
			callbacks.onTeleportFailed(player, msg)
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		SubServerMeshService.removePlayerPresence(player.UserId)
	end)

	game:BindToClose(function()
		for _, p in Players:GetPlayers() do
			SubServerMeshService.removePlayerPresence(p.UserId)
		end
		if memoryStoreAvailable and nodesMap then
			pcall(function()
				(nodesMap :: MemoryStoreSortedMap):RemoveAsync(SERVER_ID)
			end)
		end
	end)

	-- Periodic node + world heartbeat
	task.spawn(function()
		while true do
			task.wait(HEARTBEAT_INTERVAL_SEC)
			publishLocalServerNode(false)
		end
	end)

	publishLocalServerNode(true)
end

return SubServerMeshService
