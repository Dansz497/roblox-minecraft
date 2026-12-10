--!strict
-- PauseSystemServer.server.luau
-- Authoritative server handlers for Player Marketplace (Coins), Achievements sync,
-- World Invites, Dressing Room skins, and Player/Bug Reports.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AdminConfig = require(Shared:WaitForChild("config"):WaitForChild("AdminConfig"))
local InventoryTypes = require(Shared:WaitForChild("types"):WaitForChild("InventoryTypes"))
local PauseSystemTypes = require(Shared:WaitForChild("types"):WaitForChild("PauseSystemTypes"))

local ServerFolder = script.Parent.Parent
local AchievementsService = require(ServerFolder:WaitForChild("systems"):WaitForChild("AchievementsService"))
local CoinsService = require(ServerFolder:WaitForChild("systems"):WaitForChild("CoinsService"))
local KeepInventoryService = require(ServerFolder:WaitForChild("systems"):WaitForChild("KeepInventoryService"))
local MarketplaceMailboxService = require(ServerFolder:WaitForChild("systems"):WaitForChild("MarketplaceMailboxService"))
local Remotes = require(ServerFolder:WaitForChild("network"):WaitForChild("Remotes"))
local ServerInventory = require(ServerFolder:WaitForChild("inventory"):WaitForChild("ServerInventory"))
local SubServerMeshService = require(ServerFolder:WaitForChild("world"):WaitForChild("SubServerMeshService"))
local TradeService = require(ServerFolder:WaitForChild("systems"):WaitForChild("TradeService"))
local WorldAccessService = require(ServerFolder:WaitForChild("world"):WaitForChild("WorldAccessService"))

local MARKET_STORE_NAME = "Bloxcraft_Marketplace_v1"
local LEGACY_MARKET_KEY = "__market_listings_v1"
local MARKET_SHARD_COUNT = 16
local MARKET_CLIENT_CAP = 160
local REPORTS_STORE_NAME = "Bloxcraft_Reports_v1"
local REPORT_SHARD_COUNT = 8

local marketStore: DataStore? = nil
local reportsStore: DataStore? = nil
do
	local ok1, s1 = pcall(function()
		return DataStoreService:GetDataStore(MARKET_STORE_NAME)
	end)
	if ok1 then marketStore = s1 end

	local ok2, s2 = pcall(function()
		return DataStoreService:GetDataStore(REPORTS_STORE_NAME)
	end)
	if ok2 then reportsStore = s2 end
end

type ReportRecord = {
	reportId: string,
	reporterUserId: number,
	reporterName: string,
	targetUserId: number,
	targetName: string,
	worldId: string,
	category: string,
	details: string,
	createdAt: number,
}

local listings: { PauseSystemTypes.MarketListing } = {}
local shardListings: { [number]: { PauseSystemTypes.MarketListing } } = {}
local legacyListings: { PauseSystemTypes.MarketListing } = {}
for idx = 0, MARKET_SHARD_COUNT - 1 do
	shardListings[idx] = {}
end

local reportsLog: { ReportRecord } = {}
local lastInviteAt: { [number]: number } = {}
local lastReportAt: { [number]: number } = {}
local originalBodyColors: { [Instance]: { [string]: Color3 } } = {}
local busyListings: { [string]: boolean } = {}
local listingsBroadcastScheduled = false

local function shardIndexFor(keyId: string, shardCount: number): number
	local h = 2166136261
	for i = 1, #keyId do
		h = bit32.bxor(h, string.byte(keyId, i))
		h = (h * 16777619) % 4294967296
	end
	return h % shardCount
end

local function marketShardKey(shardIdx: number): string
	return string.format("__market_shard_%02d", shardIdx)
end

local function reportShardKey(ts: number, reportId: string): string
	local dateTag = tostring(os.date("!%Y%m%d", ts))
	return string.format("__reports_%s_%02d", dateTag, shardIndexFor(reportId, REPORT_SHARD_COUNT))
end

local function findListingIndexIn(list: { PauseSystemTypes.MarketListing }, listingId: string): number?
	for idx, entry in list do
		if entry.listingId == listingId then
			return idx
		end
	end
	return nil
end

local function parseListingsRaw(raw: any): { PauseSystemTypes.MarketListing }
	local parsed: { PauseSystemTypes.MarketListing } = {}
	if type(raw) ~= "table" then
		return parsed
	end
	for _, entry in raw do
		local normalized = MarketplaceMailboxService.normalizeListing(entry)
		if normalized then
			table.insert(parsed, normalized)
		end
	end
	return parsed
end

local function rebuildListingsCache()
	local merged: { PauseSystemTypes.MarketListing } = {}
	local seen: { [string]: boolean } = {}
	for shardIdx = 0, MARKET_SHARD_COUNT - 1 do
		local bucket = shardListings[shardIdx]
		if bucket then
			for _, item in bucket do
				if not seen[item.listingId] then
					seen[item.listingId] = true
					table.insert(merged, item)
				end
			end
		end
	end
	for _, item in legacyListings do
		if not seen[item.listingId] then
			seen[item.listingId] = true
			table.insert(merged, item)
		end
	end
	table.sort(merged, function(a, b)
		return a.createdAt > b.createdAt
	end)
	while #merged > MARKET_CLIENT_CAP do
		table.remove(merged)
	end
	listings = merged
end

local function resolveTargetShardForListing(listingId: string): (number, string?)
	if findListingIndexIn(legacyListings, listingId) then
		return -1, LEGACY_MARKET_KEY
	end
	local shardIdx = shardIndexFor(listingId, MARKET_SHARD_COUNT)
	return shardIdx, nil
end

-- Atomic sharded DataStore marketplace mutation (with in-memory fallback when DataStore unavailable)
local function commitShardMutation(
	shardIdx: number,
	mutator: (current: { PauseSystemTypes.MarketListing }) -> (boolean, any),
	keyOverride: string?
): (boolean, any)
	local isLegacy = (keyOverride == LEGACY_MARKET_KEY)
	local dsKey = keyOverride or marketShardKey(shardIdx)

	if not marketStore then
		local src = if isLegacy then legacyListings else (shardListings[shardIdx] or {})
		local current = parseListingsRaw(src)
		local shouldCommit, result = mutator(current)
		if shouldCommit then
			if isLegacy then
				legacyListings = current
			else
				shardListings[shardIdx] = current
			end
			rebuildListingsCache()
			return true, result
		end
		return false, result
	end

	local aborted = false
	local resultPayload: any = nil
	local latestBucket: { PauseSystemTypes.MarketListing }? = nil

	local ok, err = pcall(function()
		(marketStore :: DataStore):UpdateAsync(dsKey, function(rawOld)
			local current = parseListingsRaw(rawOld)
			local shouldCommit, res = mutator(current)
			resultPayload = res
			latestBucket = current
			if not shouldCommit then
				aborted = true
				return nil
			end
			aborted = false
			return current
		end)
	end)

	if not ok then
		warn("[PauseSystem] Marketplace DataStore UpdateAsync failed:", dsKey, err)
		return false, "Marketplace temporarily unavailable — try again"
	end

	if latestBucket ~= nil then
		if isLegacy then
			legacyListings = latestBucket
		else
			shardListings[shardIdx] = latestBucket
		end
		rebuildListingsCache()
	end

	if aborted then
		return false, resultPayload
	end
	return true, resultPayload
end

local function restoreListingAsync(entry: PauseSystemTypes.MarketListing)
	local shardIdx = shardIndexFor(entry.listingId, MARKET_SHARD_COUNT)
	commitShardMutation(shardIdx, function(current)
		if findListingIndexIn(current, entry.listingId) then
			return false, "Already present"
		end
		table.insert(current, 1, entry)
		return true, entry
	end)
end

local function broadcastListings()
	if listingsBroadcastScheduled then
		return
	end
	listingsBroadcastScheduled = true
	task.delay(0.25, function()
		listingsBroadcastScheduled = false
		for _, p in Players:GetPlayers() do
			if p.Parent then
				Remotes.PauseSync:FireClient(p, {
					type = "MarketListings",
					listings = listings,
				})
			end
		end
	end)
end

KeepInventoryService.bindNotifier(function(targetPlayer: Player?, payload: { [string]: any })
	if targetPlayer then
		Remotes.PauseSync:FireClient(targetPlayer, payload)
	else
		for _, p in Players:GetPlayers() do
			Remotes.PauseSync:FireClient(p, payload)
		end
	end
end)

MarketplaceMailboxService.bindSync(function(player: Player, items: { PauseSystemTypes.MailItem }, toastMsg: string?)
	Remotes.PauseSync:FireClient(player, {
		type = "MailboxSync",
		mailItems = items,
	})
	if toastMsg and toastMsg ~= "" then
		Remotes.PauseSync:FireClient(player, {
			type = "Toast",
			ok = true,
			message = toastMsg,
		})
	end
end)

local sweepInProgress = false
local function sweepExpiredListings(nowOverride: number?)
	if sweepInProgress then return end
	sweepInProgress = true
	local now = nowOverride or os.time()

	local expiredTotal: { PauseSystemTypes.MarketListing } = {}
	local function sweepTarget(shardIdx: number, bucket: { PauseSystemTypes.MarketListing }, keyOverride: string?)
		local hasExpired = false
		for _, entry in bucket do
			if entry.expiresAt <= now and not busyListings[entry.listingId] then
				hasExpired = true
				break
			end
		end
		if not hasExpired then
			return
		end
		local committed, expiredList = commitShardMutation(shardIdx, function(current)
			local expired: { PauseSystemTypes.MarketListing } = {}
			local kept: { PauseSystemTypes.MarketListing } = {}
			for _, entry in current do
				if entry.expiresAt <= now and not busyListings[entry.listingId] then
					table.insert(expired, entry)
				else
					table.insert(kept, entry)
				end
			end
			if #expired == 0 then
				return false, expired
			end
			table.clear(current)
			for _, item in kept do
				table.insert(current, item)
			end
			return true, expired
		end, keyOverride)
		if committed and type(expiredList) == "table" then
			for _, ex in expiredList do
				table.insert(expiredTotal, ex)
			end
		end
	end

	for shardIdx = 0, MARKET_SHARD_COUNT - 1 do
		sweepTarget(shardIdx, shardListings[shardIdx] or {}, nil)
	end
	if #legacyListings > 0 then
		sweepTarget(-1, legacyListings, LEGACY_MARKET_KEY)
	end

	sweepInProgress = false
	if #expiredTotal > 0 then
		MarketplaceMailboxService.deliverExpiredListings(expiredTotal, now)
		broadcastListings()
	end
end

-- Load all 16 sharded marketplace keys (+ legacy key fallback once), then start 30s expiration sweep
task.spawn(function()
	if marketStore then
		local pending = MARKET_SHARD_COUNT + 1

		for shardIdx = 0, MARKET_SHARD_COUNT - 1 do
			task.spawn(function()
				local ok, raw = pcall(function()
					return (marketStore :: DataStore):GetAsync(marketShardKey(shardIdx))
				end)
				if ok and type(raw) == "table" and #(shardListings[shardIdx] or {}) == 0 then
					shardListings[shardIdx] = parseListingsRaw(raw)
				end
				pending -= 1
			end)
		end

		task.spawn(function()
			local ok, raw = pcall(function()
				return (marketStore :: DataStore):GetAsync(LEGACY_MARKET_KEY)
			end)
			if ok and type(raw) == "table" and #legacyListings == 0 then
				legacyListings = parseListingsRaw(raw)
			end
			pending -= 1
		end)

		local deadline = os.clock() + 2.0
		while pending > 0 and os.clock() < deadline do
			task.wait(0.05)
		end
		rebuildListingsCache()
	end
	sweepExpiredListings()
	while true do
		task.wait(30)
		sweepExpiredListings()
	end
end)

local function buildWorldRosterFor(player: Player): { PauseSystemTypes.WorldMemberInfo }
	local activeId = tostring(player:GetAttribute("ActiveWorldId") or "")
	local ownerId = tonumber(player:GetAttribute("ActiveWorldOwnerId")) or 0
	if activeId == "" then
		return {}
	end
	local members: { PauseSystemTypes.WorldMemberInfo } = {}
	for _, p in Players:GetPlayers() do
		if tostring(p:GetAttribute("ActiveWorldId") or "") == activeId then
			local role = WorldAccessService.getPlayerRoleInWorld(p.UserId, activeId)
			table.insert(members, {
				userId = p.UserId,
				name = p.Name,
				displayName = p.DisplayName,
				isOwner = (role == "operator") or (ownerId ~= 0 and p.UserId == ownerId),
				role = role,
			})
		end
	end
	local roleRank: { [string]: number } = { operator = 3, member = 2, visitor = 1 }
	table.sort(members, function(a, b)
		local ra = roleRank[tostring(a.role or "visitor")] or 1
		local rb = roleRank[tostring(b.role or "visitor")] or 1
		if ra ~= rb then
			return ra > rb
		end
		if a.isOwner ~= b.isOwner then
			return a.isOwner
		end
		return a.displayName < b.displayName
	end)
	return members
end

local function pushWorldRosterToPlayer(p: Player)
	Remotes.PauseSync:FireClient(p, {
		type = "WorldRoster",
		members = buildWorldRosterFor(p),
		worldAccess = WorldAccessService.getAccessInfoForPlayer(p),
	})
end

local function syncWorldRosterToAll()
	for _, p in Players:GetPlayers() do
		pushWorldRosterToPlayer(p)
	end
end

WorldAccessService.bindDenialNotifier(function(player: Player, msg: string)
	Remotes.PauseSync:FireClient(player, {
		type = "Toast",
		ok = false,
		message = msg,
	})
end)

WorldAccessService.bindRosterSync(function(worldId: string)
	for _, p in Players:GetPlayers() do
		if tostring(p:GetAttribute("ActiveWorldId") or "") == worldId then
			pushWorldRosterToPlayer(p)
		end
	end
end)

local function applyCharacterSkin(player: Player, character: Model)
	local presetId = tostring(player:GetAttribute("SkinPreset") or "default")
	local bodyColors = character:FindFirstChildOfClass("BodyColors") or character:WaitForChild("BodyColors", 2) :: BodyColors?
	if not bodyColors then
		bodyColors = Instance.new("BodyColors")
		bodyColors.Parent = character
	end
	if not originalBodyColors[character] then
		originalBodyColors[character] = {
			Head = bodyColors.HeadColor3,
			Torso = bodyColors.TorsoColor3,
			LeftArm = bodyColors.LeftArmColor3,
			RightArm = bodyColors.RightArmColor3,
			LeftLeg = bodyColors.LeftLegColor3,
			RightLeg = bodyColors.RightLegColor3,
		}
	end

	if presetId == "default" then
		local orig = originalBodyColors[character]
		if orig then
			bodyColors.HeadColor3 = orig.Head
			bodyColors.TorsoColor3 = orig.Torso
			bodyColors.LeftArmColor3 = orig.LeftArm
			bodyColors.RightArmColor3 = orig.RightArm
			bodyColors.LeftLegColor3 = orig.LeftLeg
			bodyColors.RightLegColor3 = orig.RightLeg
		end
		return
	end

	local preset = PauseSystemTypes.findSkinPreset(presetId)
	if not preset then return end
	bodyColors.HeadColor3 = preset.headColor
	bodyColors.TorsoColor3 = preset.torsoColor
	bodyColors.LeftArmColor3 = preset.armColor
	bodyColors.RightArmColor3 = preset.armColor
	bodyColors.LeftLegColor3 = preset.legColor
	bodyColors.RightLegColor3 = preset.legColor
end

local function hookPlayer(player: Player)
	if player:GetAttribute("SkinPreset") == nil then
		player:SetAttribute("SkinPreset", "default")
	end
	AchievementsService.loadPlayer(player)

	player.CharacterAdded:Connect(function(char)
		task.defer(applyCharacterSkin, player, char)
		char.Destroying:Connect(function()
			originalBodyColors[char] = nil
		end)
	end)
	if player.Character then
		task.defer(applyCharacterSkin, player, player.Character)
	end

	player:GetAttributeChangedSignal("ActiveWorldId"):Connect(function()
		task.defer(syncWorldRosterToAll)
	end)

	task.defer(function()
		sweepExpiredListings()
		local mailItems = select(1, MarketplaceMailboxService.getMailbox(player.UserId))
		Remotes.PauseSync:FireClient(player, {
			type = "FullSync",
			listings = listings,
			achievements = AchievementsService.getSnapshot(player),
			members = buildWorldRosterFor(player),
			worldAccess = WorldAccessService.getAccessInfoForPlayer(player),
			clusterOnlinePlayers = SubServerMeshService.getClusterPlayers(player.UserId, nil, 40),
			worldSaleOffer = WorldAccessService.getPendingOfferForPlayer(player),
			keepInventoryEnabled = KeepInventoryService.isDefaultRuleEnabled(),
			eventLabel = KeepInventoryService.getEventLabel(),
			mailItems = mailItems,
			pvpWager = KeepInventoryService.getStatusForPlayer(player),
		})
	end)
end

for _, p in Players:GetPlayers() do
	hookPlayer(p)
end
Players.PlayerAdded:Connect(hookPlayer)
Players.PlayerRemoving:Connect(function(player: Player)
	TradeService.cancelForPlayer(player, "Partner trade keluar server.")
	KeepInventoryService.onPlayerRemoving(player)
	MarketplaceMailboxService.onPlayerRemoving(player)
	WorldAccessService.onPlayerRemoving(player)
	task.defer(syncWorldRosterToAll)
end)

local function sendResult(player: Player, action: string, ok: boolean, message: string)
	Remotes.PauseSync:FireClient(player, {
		type = "ActionResult",
		action = action,
		ok = ok,
		message = message,
	})
end

local function findListingIndex(listingId: string): number?
	for idx, entry in listings do
		if entry.listingId == listingId then
			return idx
		end
	end
	return nil
end

local function isValidCategory(cat: string): boolean
	for _, allowed in PauseSystemTypes.REPORT_CATEGORIES do
		if allowed == cat then
			return true
		end
	end
	return false
end

local TRADING_BLOCKED_PAUSE_ACTIONS: { [string]: boolean } = {
	ListItem = true,
	BuyListing = true,
	CancelListing = true,
	ClaimMail = true,
}

Remotes.TradeAction.OnServerEvent:Connect(function(player: Player, payload: any)
	TradeService.handleAction(player, payload)
end)

Remotes.PauseAction.OnServerEvent:Connect(function(player: Player, payload: any)
	if type(payload) ~= "table" or type(payload.action) ~= "string" then
		return
	end
	local action = payload.action
	if TRADING_BLOCKED_PAUSE_ACTIONS[action] and TradeService.isTrading(player) then
		sendResult(player, action, false, "Finish or cancel active player trade first")
		return
	end

	if action == "RequestPauseData" then
		sweepExpiredListings()
		local mailItems, pruned = MarketplaceMailboxService.getMailbox(player.UserId)
		Remotes.PauseSync:FireClient(player, {
			type = "FullSync",
			listings = listings,
			achievements = AchievementsService.getSnapshot(player),
			members = buildWorldRosterFor(player),
			worldAccess = WorldAccessService.getAccessInfoForPlayer(player),
			clusterOnlinePlayers = SubServerMeshService.getClusterPlayers(player.UserId, nil, 40),
			worldSaleOffer = WorldAccessService.getPendingOfferForPlayer(player),
			keepInventoryEnabled = KeepInventoryService.isDefaultRuleEnabled(),
			eventLabel = KeepInventoryService.getEventLabel(),
			mailItems = mailItems,
			pvpWager = KeepInventoryService.getStatusForPlayer(player),
		})
		if pruned > 0 then
			Remotes.PauseSync:FireClient(player, {
				type = "Toast",
				ok = false,
				message = string.format("%d item di Pesan kedaluwarsa (>3 hari) dan hangus.", pruned),
			})
		end

	elseif action == "ListItem" then
		if AdminConfig.isVerifiedCreative(player) then
			sendResult(player, action, false, "Disable Creative Mode to sell items on Marketplace")
			return
		end
		sweepExpiredListings()
		local slotIndex = tonumber(payload.slotIndex)
		local count = tonumber(payload.count)
		local price = tonumber(payload.priceCoins)
		if not (slotIndex and count and price) then
			sendResult(player, action, false, "Invalid listing input")
			return
		end
		slotIndex = math.floor(slotIndex)
		count = math.floor(count)
		price = math.floor(price)
		if slotIndex < 1 or slotIndex > 36 or count < 1 or price < 1 or price > PauseSystemTypes.MAX_LISTING_PRICE then
			sendResult(player, action, false, "Invalid slot, quantity, or price (1..1,000,000)")
			return
		end

		local state = ServerInventory.getState(player)
		local stack = state and state.slots[slotIndex]
		if not stack or stack.count < count then
			sendResult(player, action, false, "Not enough items in selected slot")
			return
		end
		local def = InventoryTypes.Items[stack.itemId]
		if not def then
			sendResult(player, action, false, "Unknown item")
			return
		end

		local ownCount = 0
		for _, entry in listings do
			if entry.sellerUserId == player.UserId then
				ownCount += 1
			end
		end
		if ownCount >= PauseSystemTypes.MAX_LISTINGS_PER_PLAYER then
			sendResult(player, action, false, string.format("Max %d active listings reached", PauseSystemTypes.MAX_LISTINGS_PER_PLAYER))
			return
		end

		local itemId = stack.itemId
		local durability = stack.durability
		if not ServerInventory.consumeSlot(player, slotIndex, count) then
			sendResult(player, action, false, "Failed to lock item for sale")
			return
		end

		local listedAt = os.time()
		local entry: PauseSystemTypes.MarketListing = {
			listingId = HttpService:GenerateGUID(false),
			sellerUserId = player.UserId,
			sellerName = player.DisplayName,
			itemId = itemId,
			count = count,
			durability = durability,
			priceCoins = price,
			createdAt = listedAt,
			expiresAt = listedAt + PauseSystemTypes.MARKET_EXPIRE_SEC,
		}

		local targetShard = shardIndexFor(entry.listingId, MARKET_SHARD_COUNT)
		local committed, commitRes = commitShardMutation(targetShard, function(current)
			local ownInShard = 0
			for _, existing in current do
				if existing.sellerUserId == player.UserId then
					ownInShard += 1
				end
			end
			if ownInShard >= PauseSystemTypes.MAX_LISTINGS_PER_PLAYER then
				return false, string.format("Max %d active listings reached", PauseSystemTypes.MAX_LISTINGS_PER_PLAYER)
			end
			table.insert(current, 1, entry)
			return true, entry
		end)

		if not committed then
			if player.Parent then
				ServerInventory.giveItem(player, itemId, count, durability)
			end
			sendResult(player, action, false, tostring(commitRes or "Failed to list item"))
			return
		end

		AchievementsService.recordProgress(player, "market_seller", 1)
		broadcastListings()
		sendResult(player, action, true, string.format("Listed %dx %s for %d Coins", count, def.displayName, price))

	elseif action == "BuyListing" then
		local listingId = tostring(payload.listingId or "")
		if listingId == "" then
			sendResult(player, action, false, "Listing no longer available")
			return
		end
		if busyListings[listingId] then
			sendResult(player, action, false, "Listing purchase already in progress")
			return
		end
		local cachedIdx = findListingIndex(listingId)
		if cachedIdx then
			local cachedEntry = listings[cachedIdx]
			if cachedEntry.sellerUserId == player.UserId then
				sendResult(player, action, false, "Use Cancel for your own listing")
				return
			end
			if not ServerInventory.canFit(player, cachedEntry.itemId, cachedEntry.count) then
				sendResult(player, action, false, "Inventory full — free a slot first")
				return
			end
		end

		busyListings[listingId] = true
		local shardIdx, keyOverride = resolveTargetShardForListing(listingId)
		local removed, mutRes = commitShardMutation(shardIdx, function(current)
			local idx = findListingIndexIn(current, listingId)
			if not idx then
				return false, "Listing no longer available"
			end
			local targetEntry = current[idx]
			if targetEntry.expiresAt <= os.time() then
				return false, "Listing expired (>3 hari) & pindah ke Pesan penjual"
			end
			if targetEntry.sellerUserId == player.UserId then
				return false, "Use Cancel for your own listing"
			end
			table.remove(current, idx)
			return true, targetEntry
		end, keyOverride)
		if not removed and string.find(tostring(mutRes or ""), "expired", 1, true) then
			task.defer(sweepExpiredListings)
		end

		if not removed then
			busyListings[listingId] = nil
			sendResult(player, action, false, tostring(mutRes or "Listing no longer available"))
			return
		end

		local entry = mutRes :: PauseSystemTypes.MarketListing
		if not player.Parent or not ServerInventory.canFit(player, entry.itemId, entry.count) then
			restoreListingAsync(entry)
			busyListings[listingId] = nil
			broadcastListings()
			if player.Parent then
				sendResult(player, action, false, "Inventory full — free a slot first")
			end
			return
		end

		local paid, payMsg = CoinsService.transferCoinsForPurchase(player, entry.sellerUserId, entry.priceCoins)
		if not paid then
			restoreListingAsync(entry)
			busyListings[listingId] = nil
			broadcastListings()
			if player.Parent then
				sendResult(player, action, false, payMsg)
			end
			return
		end

		ServerInventory.giveItem(player, entry.itemId, entry.count, entry.durability)
		busyListings[listingId] = nil
		broadcastListings()

		local def = InventoryTypes.Items[entry.itemId]
		local itemName = if def then def.displayName else ("Item #" .. tostring(entry.itemId))
		sendResult(player, action, true, string.format("Bought %dx %s for %d Coins", entry.count, itemName, entry.priceCoins))

		local onlineSeller = Players:GetPlayerByUserId(entry.sellerUserId)
		if onlineSeller then
			Remotes.PauseSync:FireClient(onlineSeller, {
				type = "Toast",
				ok = true,
				message = string.format("+%d Coins: %s bought your %dx %s", entry.priceCoins, player.DisplayName, entry.count, itemName),
			})
		end

	elseif action == "CancelListing" then
		local listingId = tostring(payload.listingId or "")
		if listingId == "" then
			sendResult(player, action, false, "Listing not found")
			return
		end
		if busyListings[listingId] then
			sendResult(player, action, false, "Listing transaction in progress")
			return
		end
		local cachedIdx = findListingIndex(listingId)
		if cachedIdx then
			local cachedEntry = listings[cachedIdx]
			if cachedEntry.sellerUserId ~= player.UserId then
				sendResult(player, action, false, "Only seller can cancel")
				return
			end
			if not ServerInventory.canFit(player, cachedEntry.itemId, cachedEntry.count) then
				sendResult(player, action, false, "Inventory full — free a slot first")
				return
			end
		end

		busyListings[listingId] = true
		local shardIdx, keyOverride = resolveTargetShardForListing(listingId)
		local removed, mutRes = commitShardMutation(shardIdx, function(current)
			local idx = findListingIndexIn(current, listingId)
			if not idx then
				return false, "Listing not found"
			end
			local targetEntry = current[idx]
			if targetEntry.expiresAt <= os.time() then
				return false, "Listing expired (>3 hari) & pindah ke Pesan"
			end
			if targetEntry.sellerUserId ~= player.UserId then
				return false, "Only seller can cancel"
			end
			table.remove(current, idx)
			return true, targetEntry
		end, keyOverride)

		if not removed then
			busyListings[listingId] = nil
			sendResult(player, action, false, tostring(mutRes or "Listing not found"))
			return
		end

		local entry = mutRes :: PauseSystemTypes.MarketListing
		if not player.Parent or not ServerInventory.canFit(player, entry.itemId, entry.count) then
			restoreListingAsync(entry)
			busyListings[listingId] = nil
			broadcastListings()
			if player.Parent then
				sendResult(player, action, false, "Inventory full — free a slot first")
			end
			return
		end

		ServerInventory.giveItem(player, entry.itemId, entry.count, entry.durability)
		busyListings[listingId] = nil
		broadcastListings()
		sendResult(player, action, true, "Listing canceled & item returned")

	elseif action == "ApplySkin" then
		local presetId = tostring(payload.presetId or "default")
		if not PauseSystemTypes.findSkinPreset(presetId) then
			sendResult(player, action, false, "Unknown skin preset")
			return
		end
		player:SetAttribute("SkinPreset", presetId)
		if player.Character then
			applyCharacterSkin(player, player.Character)
		end
		local preset = PauseSystemTypes.findSkinPreset(presetId)
		sendResult(player, action, true, "Applied skin: " .. (preset and preset.name or presetId))

	elseif action == "InvitePlayer" then
		local targetUserId = tonumber(payload.targetUserId) or 0
		local activeWorldId = tostring(player:GetAttribute("ActiveWorldId") or "")
		local activeWorldName = tostring(player:GetAttribute("ActiveWorldName") or "")
		if activeWorldId == "" then
			sendResult(player, action, false, "Join a world before inviting")
			return
		end
		if targetUserId == 0 or targetUserId == player.UserId then
			sendResult(player, action, false, "Target player is invalid")
			return
		end
		local now = os.clock()
		if lastInviteAt[player.UserId] and now - lastInviteAt[player.UserId] < 3 then
			sendResult(player, action, false, "Please wait a moment before sending another invite")
			return
		end
		local localTarget = Players:GetPlayerByUserId(math.floor(targetUserId))
		if localTarget then
			if tostring(localTarget:GetAttribute("ActiveWorldId") or "") == activeWorldId then
				sendResult(player, action, false, localTarget.DisplayName .. " is already in your world")
				return
			end
			lastInviteAt[player.UserId] = now
			Remotes.PauseSync:FireClient(localTarget, {
				type = "WorldInvite",
				worldId = activeWorldId,
				worldName = activeWorldName,
				fromUserId = player.UserId,
				fromName = player.DisplayName,
			})
			sendResult(player, action, true, "Sent world invite to " .. localTarget.DisplayName)
			return
		end

		-- Cross-server cluster invite via O(1) presence lookup + MessagingService
		local targetUidFloor = math.floor(targetUserId)
		local targetDisplayName: string? = nil
		local targetWid: string? = nil
		local presence = SubServerMeshService.getUserPresence(targetUidFloor)
		if presence then
			targetDisplayName = presence.displayName
			targetWid = if presence.worldId ~= "" then presence.worldId else nil
		else
			local clusterPlayers = SubServerMeshService.getClusterPlayers(player.UserId, nil, 40)
			for _, cp in clusterPlayers do
				if cp.userId == targetUidFloor then
					targetDisplayName = cp.displayName
					targetWid = cp.worldId
					break
				end
			end
		end
		if not targetDisplayName then
			sendResult(player, action, false, "Target player is not online in cluster")
			return
		end
		if targetWid == activeWorldId then
			sendResult(player, action, false, targetDisplayName .. " is already in your world")
			return
		end
		lastInviteAt[player.UserId] = now
		SubServerMeshService.broadcastGlobalInvite(targetUidFloor, activeWorldId, activeWorldName, player.UserId, player.DisplayName)
		sendResult(player, action, true, "Undangan lintas server dikirim ke " .. targetDisplayName)

	elseif action == "UpdateWorldSettings" then
		local activeWorldId = tostring(player:GetAttribute("ActiveWorldId") or "")
		local ok, message, st = WorldAccessService.setWorldSettings(player, {
			isOpen = if payload.isOpen ~= nil then (payload.isOpen == true) else nil,
			maxPlayers = if payload.maxPlayers ~= nil then tonumber(payload.maxPlayers) else nil,
			visitorDefaultRole = if type(payload.visitorDefaultRole) == "string" then payload.visitorDefaultRole else nil,
		})
		sendResult(player, action, ok, message)
		if ok and st then
			local evict = payload.evictVisitors == true
			SubServerMeshService.broadcastWorldSettings(st.worldId, {
				isOpen = st.isOpen,
				maxPlayers = st.maxPlayers,
				visitorDefaultRole = st.visitorDefaultRole,
				ownerUserId = st.ownerUserId,
				ownerName = st.ownerName,
				salePriceCoins = st.salePriceCoins,
				evictVisitors = evict,
			})
			if evict then
				local toEvict: { Player } = {}
				for _, p in Players:GetPlayers() do
					if p ~= player and tostring(p:GetAttribute("ActiveWorldId") or "") == activeWorldId and p:GetAttribute("GameMode") == "Playing" then
						if p.UserId ~= st.ownerUserId then
							table.insert(toEvict, p)
						end
					end
				end
				for _, p in toEvict do
					WorldAccessService.evictPlayer(p, "World ditutup oleh Operator.")
				end
			end
		end

	elseif action == "KickWorldPlayer" then
		local targetUserId = tonumber(payload.targetUserId) or 0
		local isBan = payload.ban == true
		local activeWorldId = tostring(player:GetAttribute("ActiveWorldId") or "")
		local ok, message = WorldAccessService.banOrKickPlayer(player, targetUserId, tostring(payload.targetName or ""), isBan)
		sendResult(player, action, ok, message)
		if ok and activeWorldId ~= "" then
			local reason = if isBan then "Kamu diblokir (Ban) dari world ini oleh Operator." else "Kamu dikeluarkan dari world oleh Operator."
			local localTarget = Players:GetPlayerByUserId(math.floor(targetUserId))
			if localTarget and tostring(localTarget:GetAttribute("ActiveWorldId") or "") == activeWorldId then
				WorldAccessService.evictPlayer(localTarget, reason)
			else
				SubServerMeshService.broadcastKickFromWorld(activeWorldId, math.floor(targetUserId), isBan, reason)
			end
		end

	elseif action == "UnbanWorldPlayer" then
		local targetUserId = tonumber(payload.targetUserId) or 0
		local ok, message = WorldAccessService.unbanPlayer(player, targetUserId)
		sendResult(player, action, ok, message)

	elseif action == "SetMemberAccess" then
		local targetUserId = tonumber(payload.targetUserId) or 0
		local allowMember = payload.allow == true
		local ok, message = WorldAccessService.setMemberAccess(player, targetUserId, allowMember)
		sendResult(player, action, ok, message)
		if ok then
			local targetPlayer = Players:GetPlayerByUserId(math.floor(targetUserId))
			if targetPlayer and targetPlayer ~= player then
				Remotes.PauseSync:FireClient(targetPlayer, {
					type = "Toast",
					ok = allowMember,
					message = if allowMember
						then (player.DisplayName .. " memberimu akses Anggota di world ini.")
						else (player.DisplayName .. " mengubah statusmu menjadi Pengunjung."),
				})
			end
		end

	elseif action == "SetWorldSalePrice" then
		local ok, message = WorldAccessService.setWorldSalePrice(player, payload.priceCoins)
		sendResult(player, action, ok, message)

	elseif action == "OfferWorldOperator" then
		local targetUserId = tonumber(payload.targetUserId) or 0
		local ok, message, offer = WorldAccessService.createOperatorOffer(player, targetUserId, payload.priceCoins)
		sendResult(player, action, ok, message)
		if ok and offer then
			local buyer = Players:GetPlayerByUserId(math.floor(targetUserId))
			if buyer then
				Remotes.PauseSync:FireClient(buyer, {
					type = "WorldSaleOffer",
					offer = offer,
				})
				Remotes.PauseSync:FireClient(buyer, {
					type = "Toast",
					ok = true,
					message = string.format("%s menawarkan Operator world seharga %d Coins!", player.DisplayName, offer.priceCoins),
				})
			end
		end

	elseif action == "BuyWorldOperator" then
		local worldId = tostring(payload.worldId or player:GetAttribute("ActiveWorldId") or "")
		local expectedPrice = if type(payload.expectedPrice) == "number" then payload.expectedPrice else nil
		local ok, message, sellerId = WorldAccessService.purchaseOperatorWithCoins(player, worldId, expectedPrice, nil)
		sendResult(player, action, ok, message)
		if ok and sellerId then
			local sellerPlayer = Players:GetPlayerByUserId(sellerId)
			if sellerPlayer then
				Remotes.PauseSync:FireClient(sellerPlayer, {
					type = "Toast",
					ok = true,
					message = player.DisplayName .. " membeli status Operator world ini dengan Coins! Statusmu kini Pengunjung.",
				})
			end
		end

	elseif action == "RespondWorldOffer" then
		local worldId = tostring(payload.worldId or "")
		local accept = payload.accept == true
		local ok, message, sellerId = WorldAccessService.respondOperatorOffer(player, worldId, accept)
		sendResult(player, action, ok, message)
		if sellerId then
			local sellerPlayer = Players:GetPlayerByUserId(sellerId)
			if sellerPlayer then
				if accept and ok then
					Remotes.PauseSync:FireClient(sellerPlayer, {
						type = "Toast",
						ok = true,
						message = player.DisplayName .. " membeli status Operator world ini dengan Coins! Statusmu kini Pengunjung.",
					})
				elseif not accept then
					Remotes.PauseSync:FireClient(sellerPlayer, {
						type = "Toast",
						ok = false,
						message = player.DisplayName .. " menolak tawaran Operator.",
					})
				end
			end
		end

	elseif action == "SubmitReport" then
		local category = tostring(payload.category or "")
		local details = tostring(payload.details or ""):gsub("^%s+", ""):gsub("%s+$", "")
		local targetUserId = tonumber(payload.targetUserId) or 0
		if not isValidCategory(category) then
			sendResult(player, action, false, "Select a valid report category")
			return
		end
		if #details < 4 then
			sendResult(player, action, false, "Please write at least 4 characters")
			return
		end
		if #details > PauseSystemTypes.MAX_REPORT_LEN then
			details = string.sub(details, 1, PauseSystemTypes.MAX_REPORT_LEN)
		end
		local now = os.clock()
		if lastReportAt[player.UserId] and now - lastReportAt[player.UserId] < 15 then
			sendResult(player, action, false, "Please wait 15s between reports")
			return
		end
		lastReportAt[player.UserId] = now

		local targetPlayer = if targetUserId ~= 0 then Players:GetPlayerByUserId(targetUserId) else nil
		local record: ReportRecord = {
			reportId = HttpService:GenerateGUID(false),
			reporterUserId = player.UserId,
			reporterName = player.DisplayName,
			targetUserId = targetUserId,
			targetName = if targetPlayer then targetPlayer.DisplayName else (if targetUserId ~= 0 then tostring(targetUserId) else "General / World"),
			worldId = tostring(player:GetAttribute("ActiveWorldId") or ""),
			category = category,
			details = details,
			createdAt = os.time(),
		}
		table.insert(reportsLog, record)
		if #reportsLog > 100 then
			table.remove(reportsLog, 1)
		end
		print(string.format("[Report] %s (%d) reported %s [%s]: %s", record.reporterName, record.reporterUserId, record.targetName, record.category, record.details))

		if reportsStore then
			local shardKey = reportShardKey(record.createdAt, record.reportId)
			task.spawn(function()
				pcall(function()
					(reportsStore :: DataStore):UpdateAsync(shardKey, function(old)
						local arr = if type(old) == "table" then old else {}
						table.insert(arr, record)
						while #arr > 80 do
							table.remove(arr, 1)
						end
						return arr
					end)
				end)
			end)
		end

		sendResult(player, action, true, "Report submitted. Thank you!")

	elseif action == "SetKeepInventory" then
		local reason = if type(payload.reason) == "string" then payload.reason else nil
		local ok, message = KeepInventoryService.setAdminRule(player, payload.enabled == true, reason)
		sendResult(player, action, ok, message)

	elseif action == "RequestMailbox" then
		sweepExpiredListings()
		local items, pruned = MarketplaceMailboxService.getMailbox(player.UserId)
		Remotes.PauseSync:FireClient(player, {
			type = "MailboxSync",
			mailItems = items,
		})
		if pruned > 0 then
			sendResult(player, action, false, string.format("%d item di Pesan kedaluwarsa (>3 hari) dan hangus.", pruned))
		end

	elseif action == "ClaimMail" then
		local mailId = tostring(payload.mailId or "")
		local ok, message, updatedItems = MarketplaceMailboxService.claimMail(player, mailId)
		Remotes.PauseSync:FireClient(player, {
			type = "MailboxSync",
			mailItems = updatedItems,
		})
		sendResult(player, action, ok, message)

	elseif action == "SendPvpChallenge" then
		local targetUserId = tonumber(payload.targetUserId) or 0
		local ok, message = KeepInventoryService.sendChallenge(player, targetUserId)
		sendResult(player, action, ok, message)

	elseif action == "RespondPvpChallenge" then
		local fromUserId = tonumber(payload.fromUserId) or 0
		local ok, message = KeepInventoryService.respondChallenge(player, fromUserId, payload.accept == true)
		sendResult(player, action, ok, message)

	elseif action == "ForfeitPvp" then
		KeepInventoryService.forfeitWager(player, true)
		sendResult(player, action, true, "Menyerah dari Taruhan PvP.")
	end
end)
