--!strict
-- Pure Luau shared types, normalization, and economy constants for Bloxcraft World System.

export type WorldRole = "visitor" | "member" | "operator"

export type WorldSummary = {
	worldId: string,
	name: string,
	ownerUserId: number,
	ownerName: string,
	mode: string,
	format: string,
	seed: number,
	createdAt: number,
	updatedAt: number,
	sizeMB: number,
	playerCount: number,
	maxPlayers: number,
	isOpen: boolean,
	visitorDefaultRole: WorldRole,
	isOnline: boolean,
	isPrivateSubServer: boolean?,
	myRole: WorldRole?,
	salePriceCoins: number?,
}

export type CoinPack = {
	id: number,
	coins: number,
	robux: number,
	label: string,
	productId: number,
}

export type OnlinePlayerInfo = {
	userId: number,
	name: string,
	displayName: string,
	worldId: string?,
	worldName: string?,
}

export type ClusterSummary = {
	serverRole: "Hub" | "World",
	subServerId: string,
	totalSubServers: number,
	totalPlayers: number,
}

export type WorldSystemSnapshot = {
	isAdmin: boolean,
	coins: number,
	freeWorldAvailable: boolean,
	createWorldCost: number,
	activeWorldId: string,
	activeWorldName: string,
	myWorlds: { WorldSummary },
	friendsWorlds: { WorldSummary },
	multiplayerWorlds: { WorldSummary },
	onlinePlayers: { OnlinePlayerInfo },
	clusterInfo: ClusterSummary?,
	coinPacks: { CoinPack }?,
}

local WorldSystemTypes = {}

WorldSystemTypes.CREATE_WORLD_COST = 100
WorldSystemTypes.SKYBLOCK_SLOT_CHUNKS = 64 -- 64 chunks = 1024 blocks between active island slots
WorldSystemTypes.MAX_NAME_LEN = 24
WorldSystemTypes.MIN_WORLD_PLAYERS = 1
WorldSystemTypes.MAX_WORLD_PLAYERS = 30
WorldSystemTypes.DEFAULT_MAX_PLAYERS = 30
WorldSystemTypes.MAX_RANDOM_MULTIPLAYER = 10

function WorldSystemTypes.clampMaxPlayers(raw: any): number
	local n = tonumber(raw)
	if not n or not math.isfinite(n) then
		return WorldSystemTypes.DEFAULT_MAX_PLAYERS
	end
	return math.clamp(math.floor(n + 0.5), WorldSystemTypes.MIN_WORLD_PLAYERS, WorldSystemTypes.MAX_WORLD_PLAYERS)
end

function WorldSystemTypes.normalizeVisitorDefaultRole(raw: any): WorldRole
	if raw == "member" then
		return "member"
	end
	return "visitor"
end

WorldSystemTypes.COIN_PACKS = {
	{ id = 1, coins = 380, robux = 80, label = "380 Coins", productId = 3731282436 },
	{ id = 2, coins = 1080, robux = 240, label = "1080 Coins", productId = 3731283118 },
	{ id = 3, coins = 1780, robux = 400, label = "1780 Coins", productId = 3731283562 },
}

-- Canonical key blocks exact duplicates and lookalike world names across all players.
function WorldSystemTypes.canonicalWorldKey(name: string): string
	local lowered = string.lower(name)
	local stripped = string.gsub(lowered, "[%s_%-]+", "")
	-- Fold common visual lookalikes (0->o, 1->i, 3->e, 4->a, 5->s, 7->t)
	local folded = stripped
		:gsub("0", "o")
		:gsub("1", "i")
		:gsub("3", "e")
		:gsub("4", "a")
		:gsub("5", "s")
		:gsub("7", "t")
	return folded
end

function WorldSystemTypes.validateWorldName(raw: string): (boolean, string, string, string)
	if type(raw) ~= "string" then
		return false, "", "", "Invalid name"
	end
	local trimmed = string.upper((raw:gsub("^%s+", ""):gsub("%s+$", "")))
	if #trimmed == 0 then
		return false, trimmed, "", "Enter a world name"
	end
	if #trimmed > WorldSystemTypes.MAX_NAME_LEN then
		return false, trimmed, "", "Max 24 characters"
	end
	if not string.match(trimmed, "^[%w%s_%-]+$") then
		return false, trimmed, "", "Letters, numbers, _, -, space only"
	end
	local canonical = WorldSystemTypes.canonicalWorldKey(trimmed)
	if #canonical < 1 then
		return false, trimmed, canonical, "Need at least 1 letter or number"
	end
	return true, trimmed, canonical, ""
end

return table.freeze(WorldSystemTypes)
