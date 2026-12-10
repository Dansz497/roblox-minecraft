--!strict
-- AchievementsService.luau
-- Server-authoritative player achievement tracking, unlock notifications, and persistence.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PauseSystemTypes = require(Shared:WaitForChild("types"):WaitForChild("PauseSystemTypes"))
local Remotes = require(script.Parent.Parent.network.Remotes)

export type PlayerAchievements = { [string]: PauseSystemTypes.AchievementProgress }

local ACH_STORE_NAME = "Bloxcraft_Achievements_v1"
local achStore: DataStore? = nil
do
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(ACH_STORE_NAME)
	end)
	if ok then
		achStore = store
	end
end

local AchievementsService = {}
local profiles: { [number]: PlayerAchievements } = {}

local function normalizeMap(raw: any): PlayerAchievements
	local out: PlayerAchievements = {}
	for _, def in PauseSystemTypes.ACHIEVEMENTS do
		local r = if type(raw) == "table" then raw[def.id] else nil
		local count = if type(r) == "table" and type(r.count) == "number" then math.max(0, math.floor(r.count)) else 0
		local unlockedAt = if type(r) == "table" and type(r.unlockedAt) == "number" then r.unlockedAt else nil
		out[def.id] = {
			count = math.min(count, def.goal),
			unlockedAt = unlockedAt,
		}
	end
	return out
end

local function saveAsync(userId: number, map: PlayerAchievements)
	if not achStore then return end
	pcall(function()
		(achStore :: DataStore):SetAsync("ach_" .. tostring(userId), map)
	end)
end

function AchievementsService.loadPlayer(player: Player): PlayerAchievements
	local existing = profiles[player.UserId]
	if existing then
		return existing
	end
	local map = normalizeMap(nil)
	if achStore then
		local ok, raw = pcall(function()
			return (achStore :: DataStore):GetAsync("ach_" .. tostring(player.UserId))
		end)
		if ok and raw ~= nil then
			map = normalizeMap(raw)
		end
	end
	profiles[player.UserId] = map
	return map
end

function AchievementsService.unloadPlayer(player: Player)
	local map = profiles[player.UserId]
	if map then
		saveAsync(player.UserId, map)
		profiles[player.UserId] = nil
	end
end

function AchievementsService.getSnapshot(player: Player): PlayerAchievements
	local map = AchievementsService.loadPlayer(player)
	local copy: PlayerAchievements = {}
	for k, v in map do
		copy[k] = { count = v.count, unlockedAt = v.unlockedAt }
	end
	return copy
end

function AchievementsService.sync(player: Player)
	if not player.Parent then return end
	Remotes.PauseSync:FireClient(player, {
		type = "Achievements",
		progress = AchievementsService.getSnapshot(player),
	})
end

function AchievementsService.recordProgress(player: Player, id: string, delta: number?)
	if not player or not player.Parent then return end
	local def = PauseSystemTypes.findAchievement(id)
	if not def then return end

	local map = AchievementsService.loadPlayer(player)
	local entry = map[id]
	if not entry then
		entry = { count = 0, unlockedAt = nil }
		map[id] = entry
	end
	if entry.unlockedAt ~= nil then return end

	local nextCount = math.clamp(entry.count + (delta or 1), 0, def.goal)
	if nextCount == entry.count then return end
	entry.count = nextCount

	if nextCount >= def.goal then
		entry.unlockedAt = os.time()
		task.spawn(saveAsync, player.UserId, map)
		Remotes.PauseSync:FireClient(player, {
			type = "AchievementUnlocked",
			id = id,
			title = def.title,
		})
	end
	AchievementsService.sync(player)
end

Players.PlayerRemoving:Connect(function(player)
	AchievementsService.unloadPlayer(player)
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		local map = profiles[player.UserId]
		if map then
			saveAsync(player.UserId, map)
		end
	end
end)

return AchievementsService
