--!strict
-- Authoritative Keep Inventory rules:
-- 1) Default ON (keeps inventory, armor, and score on death; XP always resets as hunger-refill trade-off)
-- 2) Admin Event toggle override (Admins via Settings or /gamerule keepInventory true|false)
-- 3) PvP Wager ("Taruhan PvP") duel exception (Keep Inventory OFF until duel finishes)
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local PauseSystemTypes = require(ReplicatedStorage.Shared.types.PauseSystemTypes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)

type ActiveWager = {
	opponentUserId: number,
	opponentName: string,
	startedAt: number,
}

type PendingChallenge = {
	fromUserId: number,
	fromName: string,
	expiresAt: number,
}

type NotifierFn = (targetPlayer: Player?, payload: { [string]: any }) -> ()

local RULES_STORE_NAME = "Bloxcraft_GameRules_v1"
local RULES_KEY = "rules_v1"

local rulesStore: DataStore? = nil
do
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(RULES_STORE_NAME)
	end)
	if ok then
		rulesStore = store
	end
end

local KeepInventoryService = {}

local keepInventoryEnabled: boolean = PauseSystemTypes.DEFAULT_KEEP_INVENTORY
local eventLabel: string = ""
local activeWagers: { [number]: ActiveWager } = {}
local pendingChallenges: { [number]: PendingChallenge } = {}
local notifier: NotifierFn? = nil

local function emit(target: Player?, payload: { [string]: any })
	if notifier then
		notifier(target, payload)
	end
end

local function isDataStoreUnavailableError(err: any): boolean
	local s = string.lower(tostring(err or ""))
	return string.find(s, "studio", 1, true) ~= nil
		or string.find(s, "api", 1, true) ~= nil
		or string.find(s, "http", 1, true) ~= nil
		or string.find(s, "403", 1, true) ~= nil
end

function KeepInventoryService.shouldKeepOnDeath(player: Player): boolean
	if AdminConfig.isVerifiedCreative(player) then
		return true
	end
	if activeWagers[player.UserId] ~= nil then
		return false
	end
	local ruleOverride = workspace:GetAttribute("GameRule_keepInventory")
	if type(ruleOverride) == "boolean" then
		return ruleOverride
	end
	return keepInventoryEnabled
end

local function syncPlayerAttributes(player: Player)
	local wager = activeWagers[player.UserId]
	player:SetAttribute("PvpWagerActive", wager ~= nil)
	player:SetAttribute("PvpWagerOpponentId", if wager then wager.opponentUserId else 0)
	player:SetAttribute("PvpWagerOpponentName", if wager then wager.opponentName else "")
	player:SetAttribute("KeepInventoryEffective", KeepInventoryService.shouldKeepOnDeath(player))
end

local function broadcastRuleSync(toastMsg: string?)
	workspace:SetAttribute("KeepInventoryEnabled", keepInventoryEnabled)
	workspace:SetAttribute("KeepInventoryEventLabel", eventLabel)
	for _, p in Players:GetPlayers() do
		syncPlayerAttributes(p)
	end
	emit(nil, {
		type = "RuleSync",
		keepInventoryEnabled = keepInventoryEnabled,
		eventLabel = eventLabel,
		toast = toastMsg,
		toastOk = keepInventoryEnabled,
	})
end

function KeepInventoryService.bindNotifier(fn: NotifierFn)
	notifier = fn
end

function KeepInventoryService.isDefaultRuleEnabled(): boolean
	return keepInventoryEnabled
end

function KeepInventoryService.getEventLabel(): string
	return eventLabel
end

function KeepInventoryService.getStatusForPlayer(player: Player): PauseSystemTypes.PvpWagerStatus
	local wager = activeWagers[player.UserId]
	local ch = pendingChallenges[player.UserId]
	if ch and os.time() > ch.expiresAt then
		pendingChallenges[player.UserId] = nil
		ch = nil
	end
	return {
		active = wager ~= nil,
		opponentUserId = if wager then wager.opponentUserId else nil,
		opponentName = if wager then wager.opponentName else nil,
		incomingFromUserId = if ch then ch.fromUserId else nil,
		incomingFromName = if ch then ch.fromName else nil,
		incomingExpiresAt = if ch then ch.expiresAt else nil,
	}
end

function KeepInventoryService.setAdminRule(player: Player, enabled: boolean, reason: string?): (boolean, string)
	if not AdminConfig.isAdminUserId(player.UserId) then
		return false, "Hanya Admin yang dapat mengubah aturan Keep Inventory."
	end
	local cleanReason = ""
	if type(reason) == "string" then
		cleanReason = string.sub((string.gsub(reason, "^%s*(.-)%s*$", "%1")), 1, 48)
	end

	keepInventoryEnabled = enabled == true
	eventLabel = if not keepInventoryEnabled and cleanReason ~= "" then cleanReason elseif not keepInventoryEnabled then "Admin Event" else ""

	local savedEnabled = keepInventoryEnabled
	local savedLabel = eventLabel
	local savedBy = player.UserId
	local msg = if keepInventoryEnabled
		then "Admin Event selesai: Keep Inventory kembali ON (Default)."
		else string.format("Admin Event (%s): Keep Inventory sementara OFF!", eventLabel)
	broadcastRuleSync(msg)

	if rulesStore then
		task.spawn(function()
			local ok, err = pcall(function()
				(rulesStore :: DataStore):UpdateAsync(RULES_KEY, function(old)
					local data = if type(old) == "table" then table.clone(old) else {}
					data.keepInventory = savedEnabled
					data.eventLabel = savedLabel
					data.updatedAt = os.time()
					data.updatedBy = savedBy
					return data
				end)
			end)
			if not ok and not isDataStoreUnavailableError(err) then
				warn("[KeepInventoryService] Rule persist failed:", err)
			end
		end)
	end

	return true, msg
end

local function canWagerTogether(a: Player, b: Player): (boolean, string)
	if a == b or a.UserId == b.UserId then
		return false, "Tidak bisa menantang diri sendiri."
	end
	if a:GetAttribute("GameMode") ~= "Playing" or b:GetAttribute("GameMode") ~= "Playing" then
		return false, "Kedua pemain harus berada di dalam World."
	end
	local wa = tostring(a:GetAttribute("ActiveWorldId") or "")
	local wb = tostring(b:GetAttribute("ActiveWorldId") or "")
	if wa == "" or wa ~= wb then
		return false, "Pemain target tidak berada di World yang sama."
	end
	if AdminConfig.isVerifiedCreative(a) or AdminConfig.isVerifiedCreative(b) then
		return false, "Pemain dalam Creative Mode tidak bisa ikut Taruhan PvP."
	end
	if activeWagers[a.UserId] then
		return false, "Kamu masih memiliki Taruhan PvP aktif."
	end
	if activeWagers[b.UserId] then
		return false, b.DisplayName .. " sedang dalam Taruhan PvP lain."
	end
	local humA = a.Character and a.Character:FindFirstChildOfClass("Humanoid")
	local humB = b.Character and b.Character:FindFirstChildOfClass("Humanoid")
	if not humA or humA.Health <= 0 or not humB or humB.Health <= 0 then
		return false, "Kedua pemain harus hidup untuk memulai Taruhan PvP."
	end
	return true, ""
end

function KeepInventoryService.sendChallenge(challenger: Player, targetUserId: number): (boolean, string)
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		return false, "Pemain target sedang offline."
	end
	local ok, reason = canWagerTogether(challenger, target)
	if not ok then
		return false, reason
	end

	local now = os.time()
	local existing = pendingChallenges[target.UserId]
	if existing and existing.expiresAt > now and existing.fromUserId ~= challenger.UserId then
		return false, target.DisplayName .. " masih memiliki tantangan tertunda."
	end

	local expiresAt = now + PauseSystemTypes.PVP_CHALLENGE_TIMEOUT_SEC
	pendingChallenges[target.UserId] = {
		fromUserId = challenger.UserId,
		fromName = challenger.DisplayName,
		expiresAt = expiresAt,
	}

	emit(target, {
		type = "PvpChallenge",
		fromUserId = challenger.UserId,
		fromName = challenger.DisplayName,
		expiresAt = expiresAt,
	})
	return true, string.format("Tantangan Taruhan PvP terkirim ke %s.", target.DisplayName)
end

function KeepInventoryService.respondChallenge(target: Player, fromUserId: number, accept: boolean): (boolean, string)
	local ch = pendingChallenges[target.UserId]
	if not ch or ch.fromUserId ~= fromUserId then
		return false, "Tantangan Taruhan PvP tidak ditemukan atau sudah berakhir."
	end
	pendingChallenges[target.UserId] = nil

	local challenger = Players:GetPlayerByUserId(fromUserId)
	if os.time() > ch.expiresAt then
		emit(target, { type = "PvpWagerSync", status = KeepInventoryService.getStatusForPlayer(target) })
		return false, "Tantangan Taruhan PvP sudah kedaluwarsa."
	end

	if not accept then
		if challenger then
			emit(challenger, {
				type = "ActionResult",
				action = "RespondPvpChallenge",
				ok = false,
				message = target.DisplayName .. " menolak tantangan Taruhan PvP.",
			})
		end
		emit(target, { type = "PvpWagerSync", status = KeepInventoryService.getStatusForPlayer(target) })
		return true, "Tantangan Taruhan PvP ditolak."
	end

	if not challenger then
		emit(target, { type = "PvpWagerSync", status = KeepInventoryService.getStatusForPlayer(target) })
		return false, "Penantang sudah keluar."
	end

	local ok, reason = canWagerTogether(challenger, target)
	if not ok then
		emit(target, { type = "PvpWagerSync", status = KeepInventoryService.getStatusForPlayer(target) })
		return false, reason
	end

	local now = os.time()
	activeWagers[challenger.UserId] = {
		opponentUserId = target.UserId,
		opponentName = target.DisplayName,
		startedAt = now,
	}
	activeWagers[target.UserId] = {
		opponentUserId = challenger.UserId,
		opponentName = challenger.DisplayName,
		startedAt = now,
	}
	syncPlayerAttributes(challenger)
	syncPlayerAttributes(target)

	emit(challenger, {
		type = "PvpWagerSync",
		status = KeepInventoryService.getStatusForPlayer(challenger),
		toast = string.format("Taruhan PvP dimulai vs %s! Keep Inventory OFF!", target.DisplayName),
		toastOk = false,
	})
	emit(target, {
		type = "PvpWagerSync",
		status = KeepInventoryService.getStatusForPlayer(target),
		toast = string.format("Taruhan PvP dimulai vs %s! Keep Inventory OFF!", challenger.DisplayName),
		toastOk = false,
	})
	return true, string.format("Taruhan PvP dimulai melawan %s!", challenger.DisplayName)
end

local function clearDuelBetween(loser: Player, winnerUserId: number, loserMsg: string, winnerMsg: string)
	activeWagers[loser.UserId] = nil
	activeWagers[winnerUserId] = nil
	syncPlayerAttributes(loser)
	emit(loser, {
		type = "PvpWagerSync",
		status = KeepInventoryService.getStatusForPlayer(loser),
		toast = loserMsg,
		toastOk = false,
	})

	local winner = Players:GetPlayerByUserId(winnerUserId)
	if winner then
		syncPlayerAttributes(winner)
		emit(winner, {
			type = "PvpWagerSync",
			status = KeepInventoryService.getStatusForPlayer(winner),
			toast = winnerMsg,
			toastOk = true,
		})
	end
end

function KeepInventoryService.onPlayerDied(victim: Player, _killerPlayer: Player?)
	local wager = activeWagers[victim.UserId]
	if not wager then
		return
	end
	clearDuelBetween(
		victim,
		wager.opponentUserId,
		string.format("Kamu kalah Taruhan PvP vs %s! Keep Inventory kembali normal.", wager.opponentName),
		string.format("Menang Taruhan PvP! %s gugur dan itemnya terjatuh!", victim.DisplayName)
	)
end

-- If a player disconnects or quits to Menu mid-wager, forfeit and drop their items to prevent combat logging.
function KeepInventoryService.forfeitWager(player: Player, dropInventory: boolean)
	local wager = activeWagers[player.UserId]
	if not wager then
		return
	end
	if dropInventory then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		ServerInventory.dropAllOnDeath(player, if root then root.Position else nil)
		player:SetAttribute("XpLevel", 0)
		player:SetAttribute("XpProgress", 0)
		player:SetAttribute("Score", 0)
		player:SetAttribute("ResetStatsOnNextSpawn", true)
	end
	clearDuelBetween(
		player,
		wager.opponentUserId,
		"Kamu menyerah dari Taruhan PvP. Keep Inventory kembali normal.",
		string.format("%s keluar/menyerah! Taruhan PvP selesai.", player.DisplayName)
	)
end

function KeepInventoryService.onPlayerAdded(player: Player)
	player:GetAttributeChangedSignal("CreativeMode"):Connect(function()
		if AdminConfig.isVerifiedCreative(player) and activeWagers[player.UserId] then
			KeepInventoryService.forfeitWager(player, false)
		else
			syncPlayerAttributes(player)
		end
	end)
	player:GetAttributeChangedSignal("GameMode"):Connect(function()
		if player:GetAttribute("GameMode") ~= "Playing" and activeWagers[player.UserId] then
			KeepInventoryService.forfeitWager(player, true)
		end
	end)
	player.Chatted:Connect(function(msg: string)
		local lower = string.lower(msg)
		local arg, tail = string.match(lower, "^/gamerule%s+keepinventory%s+(%S+)(.*)$")
		if arg then
			local enabled = arg == "true" or arg == "on" or arg == "1"
			local disabled = arg == "false" or arg == "off" or arg == "0"
			if not enabled and not disabled then
				emit(player, {
					type = "ActionResult",
					action = "SetKeepInventory",
					ok = false,
					message = "Gunakan: /gamerule keepInventory true|false [event]",
				})
				return
			end
			local rawTail = if type(tail) == "string" and #tail > 0
				then string.sub(msg, #msg - #tail + 1)
				else ""
			local ok, feedback = KeepInventoryService.setAdminRule(player, enabled, rawTail)
			emit(player, {
				type = "ActionResult",
				action = "SetKeepInventory",
				ok = ok,
				message = feedback,
			})
		elseif string.match(lower, "^/gamerule%s+keepinventory%s*$") then
			emit(player, {
				type = "ActionResult",
				action = "SetKeepInventory",
				ok = true,
				message = string.format(
					"Rule keepInventory = %s (Effective: %s)",
					tostring(keepInventoryEnabled),
					tostring(KeepInventoryService.shouldKeepOnDeath(player))
				),
			})
		end
	end)
	syncPlayerAttributes(player)
end

function KeepInventoryService.onPlayerRemoving(player: Player)
	pendingChallenges[player.UserId] = nil
	for targetId, ch in pendingChallenges do
		if ch.fromUserId == player.UserId then
			pendingChallenges[targetId] = nil
			local target = Players:GetPlayerByUserId(targetId)
			if target then
				emit(target, { type = "PvpWagerSync", status = KeepInventoryService.getStatusForPlayer(target) })
			end
		end
	end
	KeepInventoryService.forfeitWager(player, true)
end

-- Load persisted game rules once on require
task.spawn(function()
	if rulesStore then
		local ok, saved = pcall(function()
			return (rulesStore :: DataStore):GetAsync(RULES_KEY)
		end)
		if ok and type(saved) == "table" and type(saved.keepInventory) == "boolean" then
			keepInventoryEnabled = saved.keepInventory
			eventLabel = if not keepInventoryEnabled and type(saved.eventLabel) == "string" then saved.eventLabel else ""
		end
	end
	broadcastRuleSync(nil)
end)

Players.PlayerAdded:Connect(KeepInventoryService.onPlayerAdded)
for _, existingPlayer in Players:GetPlayers() do
	KeepInventoryService.onPlayerAdded(existingPlayer)
end

return KeepInventoryService
