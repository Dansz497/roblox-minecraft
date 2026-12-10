--!strict
-- Handles 3-day Marketplace unsold expiration -> Seller Mailbox delivery,
-- and 3-day Mailbox unclaimed permanent expiration + atomic claim into inventory.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local PauseSystemTypes = require(ReplicatedStorage.Shared.types.PauseSystemTypes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)

local MAIL_STORE_NAME = "Bloxcraft_Mailbox_v1"

local mailStore: DataStore? = nil
do
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(MAIL_STORE_NAME)
	end)
	if ok then
		mailStore = store
	end
end

local MarketplaceMailboxService = {}

local mailboxCache: { [number]: { PauseSystemTypes.MailItem } } = {}
local mailSyncFn: ((player: Player, items: { PauseSystemTypes.MailItem }, toastMsg: string?) -> ())? = nil
local claimLocks: { [number]: boolean } = {}
local storeUnavailable = false

local function isApiUnavailable(err: any): boolean
	local s = string.lower(tostring(err or ""))
	return string.find(s, "studio", 1, true) ~= nil
		or string.find(s, "api", 1, true) ~= nil
		or string.find(s, "http", 1, true) ~= nil
		or string.find(s, "403", 1, true) ~= nil
end

local function mailKey(userId: number): string
	return "mail_" .. tostring(userId)
end

local function normalizeMail(raw: any): PauseSystemTypes.MailItem?
	if type(raw) ~= "table" then return nil end
	local itemId = tonumber(raw.itemId)
	local count = tonumber(raw.count)
	if not itemId or not InventoryTypes.Items[itemId] or not count or count <= 0 then
		return nil
	end
	local returnedAt = tonumber(raw.returnedAt) or os.time()
	local expiresAt = tonumber(raw.expiresAt) or (returnedAt + PauseSystemTypes.MAIL_EXPIRE_SEC)
	return {
		mailId = tostring(raw.mailId or ""),
		itemId = math.floor(itemId),
		count = math.floor(count),
		durability = if type(raw.durability) == "number" then raw.durability else nil,
		reason = tostring(raw.reason or "MarketExpired"),
		title = tostring(raw.title or InventoryTypes.Items[itemId].displayName),
		returnedAt = returnedAt,
		expiresAt = expiresAt,
	}
end

local function cloneMailList(list: { PauseSystemTypes.MailItem }): { PauseSystemTypes.MailItem }
	local out = table.create(#list)
	for i, m in list do
		out[i] = table.clone(m)
	end
	return out
end

-- Runs an atomic transform over a player's Mailbox (with automatic >3 day expiration pruning).
-- Returns (ok, latestList, prunedCount, extraResult). Aborts DataStore write when no write is needed.
local function commitMailboxMutation(
	userId: number,
	now: number,
	mutator: (current: { PauseSystemTypes.MailItem }) -> ({ PauseSystemTypes.MailItem }?, boolean, any?)
): (boolean, { PauseSystemTypes.MailItem }, number, any?)
	local prunedCount = 0
	local extraResult: any = nil
	local latestList: { PauseSystemTypes.MailItem } = mailboxCache[userId] or {}
	local rejectedByMutator = false

	local function applyTransform(raw: any): { PauseSystemTypes.MailItem }?
		prunedCount = 0
		extraResult = nil
		rejectedByMutator = false
		local list: { PauseSystemTypes.MailItem } = {}
		if type(raw) == "table" then
			for _, entry in raw do
				local m = normalizeMail(entry)
				if m then
					if m.expiresAt <= now then
						prunedCount += 1
					else
						table.insert(list, m)
					end
				end
			end
		end
		local nextList, shouldSave, extra = mutator(list)
		extraResult = extra
		if not nextList then
			rejectedByMutator = true
			latestList = list
			return nil
		end
		while #nextList > PauseSystemTypes.MAX_MAIL_ITEMS do
			table.remove(nextList, 1)
		end
		latestList = nextList
		if not shouldSave and prunedCount == 0 then
			return nil -- Skip DataStore write completely when unchanged
		end
		return nextList
	end

	if mailStore and not storeUnavailable then
		local committed: { PauseSystemTypes.MailItem }? = nil
		local ok, err = pcall(function()
			committed = (mailStore :: DataStore):UpdateAsync(mailKey(userId), function(old)
				return applyTransform(old)
			end)
		end)
		if ok then
			local finalList = committed or latestList
			mailboxCache[userId] = cloneMailList(finalList)
			return not rejectedByMutator, finalList, prunedCount, extraResult
		elseif isApiUnavailable(err) then
			storeUnavailable = true
		else
			warn("[MailboxService] UpdateAsync error:", err)
			return false, mailboxCache[userId] or {}, 0, nil
		end
	end

	-- Offline Studio fallback
	local res = applyTransform(mailboxCache[userId] or {})
	mailboxCache[userId] = cloneMailList(latestList)
	if rejectedByMutator then
		return false, latestList, prunedCount, extraResult
	end
	return true, res or latestList, prunedCount, extraResult
end

function MarketplaceMailboxService.bindSync(fn: (player: Player, items: { PauseSystemTypes.MailItem }, toastMsg: string?) -> ())
	mailSyncFn = fn
end

function MarketplaceMailboxService.normalizeListing(raw: any): PauseSystemTypes.MarketListing?
	if type(raw) ~= "table" then return nil end
	local listingId = tostring(raw.listingId or "")
	local itemId = tonumber(raw.itemId)
	local count = tonumber(raw.count)
	local price = tonumber(raw.priceCoins)
	if listingId == "" or not itemId or not count or count <= 0 or not price or price <= 0 then
		return nil
	end
	local createdAt = tonumber(raw.createdAt) or os.time()
	local expiresAt = tonumber(raw.expiresAt) or (createdAt + PauseSystemTypes.MARKET_EXPIRE_SEC)
	return {
		listingId = listingId,
		sellerUserId = tonumber(raw.sellerUserId) or 0,
		sellerName = tostring(raw.sellerName or "Player"),
		itemId = math.floor(itemId),
		count = math.floor(count),
		durability = if type(raw.durability) == "number" then raw.durability else nil,
		priceCoins = math.floor(price),
		createdAt = createdAt,
		expiresAt = expiresAt,
	}
end

function MarketplaceMailboxService.deliverExpiredListings(expiredListings: { PauseSystemTypes.MarketListing }, nowOverride: number?)
	local now = nowOverride or os.time()
	if #expiredListings == 0 then return end

	-- Group deliveries per seller so each seller gets a single atomic UpdateAsync call
	local bySeller: { [number]: { PauseSystemTypes.MarketListing } } = {}
	for _, entry in expiredListings do
		local uid = entry.sellerUserId
		if uid ~= 0 then
			if not bySeller[uid] then
				bySeller[uid] = {}
			end
			table.insert(bySeller[uid], entry)
		end
	end

	for uid, batch in bySeller do
		local deliveredCount = 0
		local ok, updatedList = commitMailboxMutation(uid, now, function(current)
			deliveredCount = 0
			local seenIds: { [string]: boolean } = {}
			for _, m in current do
				seenIds[m.mailId] = true
			end
			for _, listing in batch do
				local mailId = "mkt_" .. listing.listingId
				if not seenIds[mailId] then
					local returnedAt = listing.expiresAt
					local mailExpiresAt = returnedAt + PauseSystemTypes.MAIL_EXPIRE_SEC
					-- Do not append mail that has already exceeded the 3-day claim window
					if mailExpiresAt > now then
						local def = InventoryTypes.Items[listing.itemId]
						table.insert(current, {
							mailId = mailId,
							itemId = listing.itemId,
							count = listing.count,
							durability = listing.durability,
							reason = "MarketExpired",
							title = string.format("%s x%d (Market >3h tidak laku)", def and def.displayName or "Item", listing.count),
							returnedAt = returnedAt,
							expiresAt = mailExpiresAt,
						})
						seenIds[mailId] = true
						deliveredCount += 1
					end
				end
			end
			return current, deliveredCount > 0, deliveredCount
		end)

		if ok and deliveredCount > 0 then
			local onlineSeller = Players:GetPlayerByUserId(uid)
			if onlineSeller and mailSyncFn then
				mailSyncFn(
					onlineSeller,
					updatedList,
					string.format("%d item Marketplace kembali ke Pesan (klaim dalam 3 hari atau hangus!).", deliveredCount)
				)
			end
		end
	end
end

function MarketplaceMailboxService.getMailbox(userId: number, nowOverride: number?): ({ PauseSystemTypes.MailItem }, number)
	local now = nowOverride or os.time()
	local ok, list, prunedCount = commitMailboxMutation(userId, now, function(current)
		return current, false, nil
	end)
	if not ok then
		return mailboxCache[userId] or {}, 0
	end
	return list, prunedCount
end

-- Helper primarily for testing or admin-validated mail injection when needed.
function MarketplaceMailboxService.pushMail(userId: number, item: PauseSystemTypes.MailItem, nowOverride: number?): boolean
	local now = nowOverride or os.time()
	local ok, updatedList = commitMailboxMutation(userId, now, function(current)
		for _, m in current do
			if m.mailId == item.mailId then
				return nil, false, nil
			end
		end
		table.insert(current, item)
		return current, true, nil
	end)
	if ok then
		local p = Players:GetPlayerByUserId(userId)
		if p and mailSyncFn then
			mailSyncFn(p, updatedList, nil)
		end
	end
	return ok
end

function MarketplaceMailboxService.claimMail(player: Player, mailId: string, nowOverride: number?): (boolean, string, { PauseSystemTypes.MailItem })
	if type(mailId) ~= "string" or mailId == "" then
		return false, "Mail ID tidak valid.", mailboxCache[player.UserId] or {}
	end
	if claimLocks[player.UserId] then
		return false, "Permintaan klaim sedang diproses...", mailboxCache[player.UserId] or {}
	end
	claimLocks[player.UserId] = true

	local now = nowOverride or os.time()
	local removedItem: PauseSystemTypes.MailItem? = nil
	local commitOk, updatedList, prunedCount, reason = commitMailboxMutation(player.UserId, now, function(list)
		removedItem = nil
		for i, m in list do
			if m.mailId == mailId then
				if m.expiresAt <= now then
					table.remove(list, i)
					return list, true, "expired"
				end
				if not ServerInventory.canFit(player, m.itemId, m.count) then
					return nil, false, "full"
				end
				removedItem = table.remove(list, i)
				return list, true, "claimed"
			end
		end
		return nil, false, "missing"
	end)

	if reason == "full" then
		claimLocks[player.UserId] = nil
		return false, "Inventory penuh! Kosongkan slot sebelum klaim.", updatedList
	end

	if not commitOk or not removedItem then
		claimLocks[player.UserId] = nil
		local msg = if reason == "expired" or prunedCount > 0
			then "Item di pesan sudah kedaluwarsa (>3 hari tidak diklaim) dan hangus!"
			else "Pesan tidak ditemukan atau sudah hangus."
		return false, msg, updatedList
	end

	-- Re-verify inventory space after UpdateAsync yield; rollback mail item if somehow filled meanwhile
	if not ServerInventory.canFit(player, removedItem.itemId, removedItem.count) then
		commitMailboxMutation(player.UserId, now, function(list)
			table.insert(list, removedItem :: PauseSystemTypes.MailItem)
			return list, true, nil
		end)
		local restored = mailboxCache[player.UserId] or {}
		claimLocks[player.UserId] = nil
		return false, "Inventory penuh saat klaim! Item dikembalikan ke pesan.", restored
	end

	local leftover = ServerInventory.giveItem(player, removedItem.itemId, removedItem.count, removedItem.durability)
	if leftover > 0 then
		warn("[MailboxService] Unexpected leftover on claim:", leftover)
	end

	claimLocks[player.UserId] = nil
	local def = InventoryTypes.Items[removedItem.itemId]
	local itemName = if def then def.displayName else ("Item #" .. tostring(removedItem.itemId))
	return true, string.format("Berhasil klaim %s x%d dari Pesan!", itemName, removedItem.count), updatedList
end

function MarketplaceMailboxService.onPlayerRemoving(player: Player)
	claimLocks[player.UserId] = nil
	mailboxCache[player.UserId] = nil
end

return MarketplaceMailboxService
