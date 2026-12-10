--!strict
-- CoinsService.luau
-- Server-authoritative currency: minted ONLY via Robux MarketplaceService receipts, tradeable player-to-player.

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldSystemTypes = require(Shared:WaitForChild("types"):WaitForChild("WorldSystemTypes"))

export type PlayerWallet = {
	coins: number,
	pendingCoinDelta: number,
	freeWorldUsed: boolean,
	ownedWorldIds: { string },
	removedWorldIds: { [string]: boolean },
	processedReceipts: { [string]: boolean },
	dirty: boolean,
	loaded: boolean,
	unloaded: boolean,
}

local CoinsService = {}

local WALLET_STORE_NAME = "Bloxcraft_PlayerWallet_v1"
local MAX_PROCESSED_RECEIPTS = 128
local DEV_PRODUCT_CACHE_TTL_SEC = 60
local DEV_PRODUCT_RETRY_TTL_SEC = 10
local TOPUP_PROMPT_COOLDOWN_SEC = 1.5

local walletStore: DataStore? = nil
do
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(WALLET_STORE_NAME)
	end)
	if ok then
		walletStore = store
	else
		warn("[CoinsService] DataStore unavailable, using in-memory wallet fallback:", store)
	end
end

local profiles: { [number]: PlayerWallet } = {}
local pendingOfflineCredits: { [number]: number } = {}
local loadingWallets: { [number]: boolean } = {}
local savingWallets: { [number]: boolean } = {}
local unloadingWallets: { [number]: boolean } = {}
local transferLocks: { [number]: boolean } = {}
local topUpPromptCooldown: { [number]: number } = {}
local inFlightReceipts: { [string]: boolean } = {}
local receiptBound = false
local onWalletChangedCallback: ((Player) -> ())? = nil

local resolvedProductByPackId: { [number]: number } = {}
local resolvedPackByProductId: { [number]: WorldSystemTypes.CoinPack } = {}
local productInfoCache: { [number]: { isForSale: boolean, priceInRobux: number? } } = {}
local lastCatalogSyncClock = -1

local function defaultWallet(): PlayerWallet
	return {
		coins = 0,
		pendingCoinDelta = 0,
		freeWorldUsed = false,
		ownedWorldIds = {},
		removedWorldIds = {},
		processedReceipts = {},
		dirty = false,
		loaded = false,
		unloaded = false,
	}
end

local function applyCoinDelta(w: PlayerWallet, delta: number)
	if delta == 0 then
		return
	end
	local nextCoins = math.max(0, w.coins + delta)
	local appliedDelta = nextCoins - w.coins
	w.coins = nextCoins
	w.pendingCoinDelta += appliedDelta
	if appliedDelta ~= 0 then
		w.dirty = true
	end
end

local function appendUniqueStrings(dst: { string }, src: { string })
	local seen: { [string]: boolean } = {}
	for _, s in dst do
		seen[s] = true
	end
	for _, s in src do
		if type(s) == "string" and s ~= "" and not seen[s] then
			seen[s] = true
			table.insert(dst, s)
		end
	end
end

local function insertReceiptSource(dst: { [string]: boolean }, countRef: { count: number }, src: any)
	if type(src) ~= "table" then
		return
	end
	for key, val in src do
		if countRef.count >= MAX_PROCESSED_RECEIPTS then
			break
		end
		if type(key) == "string" and key ~= "" and val == true then
			if not dst[key] then
				dst[key] = true
				countRef.count += 1
			end
		elseif type(key) == "number" and type(val) == "string" and val ~= "" then
			if not dst[val] then
				dst[val] = true
				countRef.count += 1
			end
		end
	end
end

local function mergeReceiptMaps(primary: any, secondary: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local countRef = { count = 0 }
	insertReceiptSource(out, countRef, primary)
	insertReceiptSource(out, countRef, secondary)
	return out
end

local function normalizeWallet(raw: any): PlayerWallet
	local w = defaultWallet()
	if type(raw) ~= "table" then
		return w
	end
	if type(raw.coins) == "number" and math.isfinite(raw.coins) and raw.coins >= 0 then
		w.coins = math.floor(raw.coins)
	end
	if type(raw.freeWorldUsed) == "boolean" then
		w.freeWorldUsed = raw.freeWorldUsed
	end
	if type(raw.ownedWorldIds) == "table" then
		for _, id in raw.ownedWorldIds do
			if type(id) == "string" and id ~= "" then
				table.insert(w.ownedWorldIds, id)
			end
		end
	end
	if type(raw.processedReceipts) == "table" then
		w.processedReceipts = mergeReceiptMaps(raw.processedReceipts, nil)
	end
	return w
end

local function syncAttributes(player: Player, w: PlayerWallet)
	player:SetAttribute("Coins", w.coins)
	player:SetAttribute("FreeWorldAvailable", not w.freeWorldUsed)
end

local function commitWalletUpdateAsync(
	userId: number,
	w: PlayerWallet,
	purchaseKey: string?,
	purchaseCoins: number
): (boolean, boolean)
	while savingWallets[userId] do
		task.wait(0.05)
	end
	if purchaseKey and w.processedReceipts[purchaseKey] then
		return true, false
	end

	local isReceipt = purchaseKey ~= nil and purchaseKey ~= ""
	if not walletStore then
		local grantedNow = false
		if isReceipt and purchaseKey then
			applyCoinDelta(w, purchaseCoins)
			w.processedReceipts[purchaseKey] = true
			grantedNow = true
		end
		w.pendingCoinDelta = 0
		w.loaded = true
		w.dirty = false
		return true, grantedNow
	end

	if not isReceipt and not w.dirty and w.pendingCoinDelta == 0 and next(w.removedWorldIds) == nil then
		return true, false
	end

	savingWallets[userId] = true

	local deltaToFlush = w.pendingCoinDelta
	local freeUsedSnapshot = w.freeWorldUsed
	local ownedSnapshot = table.clone(w.ownedWorldIds)
	local removedSnapshot = table.clone(w.removedWorldIds)
	local receiptsSnapshot = table.clone(w.processedReceipts)
	if isReceipt and purchaseKey then
		receiptsSnapshot[purchaseKey] = true
	end

	local grantedNow = false
	local mergedCoins = w.coins
	local mergedFreeUsed = freeUsedSnapshot
	local mergedOwned = ownedSnapshot
	local mergedReceipts = receiptsSnapshot

	local ok, err = pcall(function()
		(walletStore :: DataStore):UpdateAsync("wallet_" .. tostring(userId), function(rawOld)
			grantedNow = false
			local remote = if rawOld ~= nil then normalizeWallet(rawOld) else nil
			local baseCoins = if remote ~= nil then remote.coins else 0
			local credit = 0
			if isReceipt and purchaseKey then
				local alreadyInStore = remote ~= nil and remote.processedReceipts[purchaseKey] == true
				if not alreadyInStore then
					credit = purchaseCoins
					grantedNow = true
				end
			end

			local nextCoins = math.max(0, baseCoins + deltaToFlush + credit)
			local nextFree = freeUsedSnapshot or (if remote ~= nil then remote.freeWorldUsed else false)

			local nextOwned: { string } = {}
			if remote ~= nil then
				for _, id in remote.ownedWorldIds do
					if not removedSnapshot[id] then
						table.insert(nextOwned, id)
					end
				end
			end
			appendUniqueStrings(nextOwned, ownedSnapshot)

			local nextReceipts = mergeReceiptMaps(
				receiptsSnapshot,
				if remote ~= nil then remote.processedReceipts else nil
			)

			mergedCoins = nextCoins
			mergedFreeUsed = nextFree
			mergedOwned = nextOwned
			mergedReceipts = nextReceipts

			return {
				coins = nextCoins,
				freeWorldUsed = nextFree,
				ownedWorldIds = nextOwned,
				processedReceipts = nextReceipts,
			}
		end)
	end)

	savingWallets[userId] = nil

	if not ok then
		warn("[CoinsService] Failed to commit wallet for", userId, purchaseKey or "save", err)
		return false, false
	end

	local prevCoins = w.coins
	w.pendingCoinDelta -= deltaToFlush
	w.coins = math.max(0, mergedCoins + w.pendingCoinDelta)
	w.loaded = true
	w.freeWorldUsed = mergedFreeUsed
	w.ownedWorldIds = mergedOwned
	for id in removedSnapshot do
		w.removedWorldIds[id] = nil
	end
	w.processedReceipts = mergeReceiptMaps(w.processedReceipts, mergedReceipts)
	if isReceipt and purchaseKey then
		w.processedReceipts[purchaseKey] = true
	end

	if not isReceipt and profiles[userId] == w and not w.unloaded then
		local onlinePlr = Players:GetPlayerByUserId(userId)
		if onlinePlr then
			syncAttributes(onlinePlr, w)
			if w.coins ~= prevCoins and onWalletChangedCallback then
				task.spawn(onWalletChangedCallback, onlinePlr)
			end
		end
	end

	if w.pendingCoinDelta ~= 0 or next(w.removedWorldIds) ~= nil then
		w.dirty = true
		if not isReceipt or not w.unloaded then
			local chainedOk = commitWalletUpdateAsync(userId, w, nil, 0)
			return chainedOk, grantedNow
		end
	end
	w.dirty = false
	return true, grantedNow
end

local function saveWalletAsync(userId: number, w: PlayerWallet): boolean
	local ok = commitWalletUpdateAsync(userId, w, nil, 0)
	return ok
end

function CoinsService.setWalletChangedCallback(cb: (Player) -> ())
	onWalletChangedCallback = cb
end

function CoinsService.loadPlayer(player: Player): PlayerWallet
	local userId = player.UserId
	while loadingWallets[userId] or unloadingWallets[userId] do
		task.wait(0.03)
	end

	local existing = profiles[userId]
	if existing and existing.loaded and not existing.unloaded then
		local offlineCredit = pendingOfflineCredits[userId]
		if offlineCredit and offlineCredit > 0 then
			pendingOfflineCredits[userId] = nil
			applyCoinDelta(existing, offlineCredit)
			task.spawn(saveWalletAsync, userId, existing)
		end
		syncAttributes(player, existing)
		return existing
	end

	loadingWallets[userId] = true
	local w = if existing and not existing.unloaded then existing else defaultWallet()
	local loadedFromStore = false
	if walletStore then
		local ok, raw = pcall(function()
			return (walletStore :: DataStore):GetAsync("wallet_" .. tostring(userId))
		end)
		if ok and raw ~= nil then
			local remote = normalizeWallet(raw)
			local preservedDelta = w.pendingCoinDelta
			w.coins = math.max(0, remote.coins + preservedDelta)
			w.freeWorldUsed = w.freeWorldUsed or remote.freeWorldUsed
			w.ownedWorldIds = remote.ownedWorldIds
			w.processedReceipts = mergeReceiptMaps(w.processedReceipts, remote.processedReceipts)
			loadedFromStore = true
		elseif ok then
			loadedFromStore = true
		else
			warn("[CoinsService] DataStore read failed for", userId, raw)
		end
	else
		loadedFromStore = true
	end

	w.loaded = loadedFromStore
	w.unloaded = false

	local offlineCredit = pendingOfflineCredits[userId]
	if offlineCredit and offlineCredit > 0 then
		pendingOfflineCredits[userId] = nil
		applyCoinDelta(w, offlineCredit)
		task.spawn(saveWalletAsync, userId, w)
	end

	profiles[userId] = w
	loadingWallets[userId] = nil
	syncAttributes(player, w)
	return w
end

function CoinsService.unloadPlayer(player: Player)
	local userId = player.UserId
	while loadingWallets[userId] or unloadingWallets[userId] do
		task.wait(0.03)
	end
	local w = profiles[userId]
	if not w or w.unloaded then
		return
	end
	unloadingWallets[userId] = true
	if w.dirty or w.pendingCoinDelta ~= 0 or next(w.removedWorldIds) ~= nil then
		saveWalletAsync(userId, w)
	end
	w.unloaded = true
	profiles[userId] = nil
	topUpPromptCooldown[userId] = nil
	unloadingWallets[userId] = nil
end

local function ensureLoadedWallet(player: Player): (PlayerWallet?, string?)
	local w = CoinsService.loadPlayer(player)
	if not w.loaded then
		return nil, "Wallet gagal disinkronkan dari DataStore, coba lagi."
	end
	return w, nil
end

function CoinsService.getWallet(userId: number): PlayerWallet
	local w = profiles[userId]
	if not w then
		w = defaultWallet()
		profiles[userId] = w
	end
	return w
end

function CoinsService.getCoins(userId: number): number
	return CoinsService.getWallet(userId).coins
end

function CoinsService.hasFreeWorld(userId: number): boolean
	return not CoinsService.getWallet(userId).freeWorldUsed
end

function CoinsService.getOwnedWorldIds(userId: number): { string }
	return table.clone(CoinsService.getWallet(userId).ownedWorldIds)
end

function CoinsService.addOwnedWorld(userId: number, worldId: string)
	local w = CoinsService.getWallet(userId)
	w.removedWorldIds[worldId] = nil
	for _, id in w.ownedWorldIds do
		if id == worldId then
			return
		end
	end
	table.insert(w.ownedWorldIds, worldId)
	w.dirty = true
	task.spawn(saveWalletAsync, userId, w)
end

function CoinsService.removeOwnedWorld(userId: number, worldId: string)
	if userId == 0 or worldId == "" then
		return
	end
	local w = profiles[userId]
	if w and not w.unloaded then
		local changed = false
		for i = #w.ownedWorldIds, 1, -1 do
			if w.ownedWorldIds[i] == worldId then
				table.remove(w.ownedWorldIds, i)
				changed = true
			end
		end
		if not w.removedWorldIds[worldId] then
			w.removedWorldIds[worldId] = true
			changed = true
		end
		if changed then
			w.dirty = true
			task.spawn(saveWalletAsync, userId, w)
		end
		return
	end

	if walletStore then
		task.spawn(function()
			pcall(function()
				(walletStore :: DataStore):UpdateAsync("wallet_" .. tostring(userId), function(raw)
					if type(raw) ~= "table" then
						return raw
					end
					local sw = normalizeWallet(raw)
					local filtered: { string } = {}
					for _, id in sw.ownedWorldIds do
						if id ~= worldId then
							table.insert(filtered, id)
						end
					end
					return {
						coins = sw.coins,
						freeWorldUsed = sw.freeWorldUsed,
						ownedWorldIds = filtered,
						processedReceipts = sw.processedReceipts,
					}
				end)
			end)
		end)
	end
end

local function findPackById(packId: number): WorldSystemTypes.CoinPack?
	for _, pack in WorldSystemTypes.COIN_PACKS do
		if pack.id == packId then
			return pack
		end
	end
	return nil
end

local function doesProductNameMatchPack(productName: string, pack: WorldSystemTypes.CoinPack): boolean
	local lower = string.lower(productName)
	if lower == string.lower(pack.label) then
		return true
	end
	local token = tostring(pack.coins) .. " coin"
	return string.find(lower, token, 1, true) ~= nil
end

local function refreshDeveloperProductCacheAsync(force: boolean?)
	local now = os.clock()
	local hasStaticMissing = false
	for _, pack in WorldSystemTypes.COIN_PACKS do
		if pack.productId > 0 then
			resolvedProductByPackId[pack.id] = pack.productId
			resolvedPackByProductId[pack.productId] = pack
		else
			hasStaticMissing = true
		end
	end

	if not hasStaticMissing then
		return
	end

	local allResolved = true
	for _, pack in WorldSystemTypes.COIN_PACKS do
		if (resolvedProductByPackId[pack.id] or 0) <= 0 then
			allResolved = false
			break
		end
	end
	local ttl = if allResolved then DEV_PRODUCT_CACHE_TTL_SEC else DEV_PRODUCT_RETRY_TTL_SEC
	if not force and lastCatalogSyncClock >= 0 and (now - lastCatalogSyncClock) < ttl then
		return
	end
	lastCatalogSyncClock = now

	local okPages, pagesOrErr = pcall(function()
		return MarketplaceService:GetDeveloperProductsAsync()
	end)
	if not okPages or not pagesOrErr then
		return
	end

	local pageReads = 0
	local pages = pagesOrErr :: Pages
	while pageReads < 5 do
		pageReads += 1
		local pageItems = pages:GetCurrentPage()
		for _, item in pageItems do
			local pid = tonumber(item.ProductId) or 0
			local price = tonumber(item.PriceInRobux) or 0
			local pname = tostring(item.Name or "")
			if pid > 0 then
				for _, pack in WorldSystemTypes.COIN_PACKS do
					if (resolvedProductByPackId[pack.id] or 0) <= 0
						and price == pack.robux
						and doesProductNameMatchPack(pname, pack)
					then
						resolvedProductByPackId[pack.id] = pid
						resolvedPackByProductId[pid] = pack
					end
				end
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
end

local function resolvePackProductIdAsync(pack: WorldSystemTypes.CoinPack): number
	if pack.productId > 0 then
		resolvedProductByPackId[pack.id] = pack.productId
		resolvedPackByProductId[pack.productId] = pack
		return pack.productId
	end
	local cached = resolvedProductByPackId[pack.id]
	if cached and cached > 0 then
		return cached
	end
	refreshDeveloperProductCacheAsync(false)
	return resolvedProductByPackId[pack.id] or 0
end

local function resolvePackByProductIdAsync(productId: number): WorldSystemTypes.CoinPack?
	if productId <= 0 then
		return nil
	end
	local cached = resolvedPackByProductId[productId]
	if cached then
		return cached
	end
	for _, pack in WorldSystemTypes.COIN_PACKS do
		if pack.productId == productId then
			resolvedPackByProductId[productId] = pack
			return pack
		end
	end
	refreshDeveloperProductCacheAsync(true)
	return resolvedPackByProductId[productId]
end

local function validateDeveloperProductForPrompt(productId: number): (boolean, string?)
	local cached = productInfoCache[productId]
	if cached then
		if not cached.isForSale then
			return false, "Developer Product sedang off-sale di Creator Dashboard."
		end
		return true, nil
	end

	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(productId, Enum.InfoType.Product)
	end)
	if not ok or type(info) ~= "table" then
		-- Allow PromptProductPurchase to handle transient lookup outages rather than false-rejecting valid IDs
		return true, nil
	end

	local isForSale = info.IsForSale ~= false
	productInfoCache[productId] = {
		isForSale = isForSale,
		priceInRobux = tonumber(info.PriceInRobux),
	}
	if not isForSale then
		return false, "Developer Product sedang off-sale di Creator Dashboard."
	end
	return true, nil
end

function CoinsService.getCoinPacks(allowFetch: boolean?): { WorldSystemTypes.CoinPack }
	if allowFetch then
		refreshDeveloperProductCacheAsync(false)
	else
		task.spawn(refreshDeveloperProductCacheAsync, false)
	end
	local list: { WorldSystemTypes.CoinPack } = {}
	for _, pack in WorldSystemTypes.COIN_PACKS do
		local pid = if pack.productId > 0 then pack.productId else (resolvedProductByPackId[pack.id] or 0)
		table.insert(list, {
			id = pack.id,
			coins = pack.coins,
			robux = pack.robux,
			label = pack.label,
			productId = pid,
		})
	end
	return list
end

function CoinsService.consumeWorldCreationCost(player: Player): (boolean, string, boolean)
	local w, loadErr = ensureLoadedWallet(player)
	if not w then
		return false, loadErr :: string, false
	end

	if not w.freeWorldUsed then
		w.freeWorldUsed = true
		w.dirty = true
		syncAttributes(player, w)
		task.spawn(saveWalletAsync, player.UserId, w)
		return true, "Free starter world slot used", true
	end

	local cost = WorldSystemTypes.CREATE_WORLD_COST
	if w.coins < cost then
		return false, string.format("Not enough Coins (%d/%d). Top-Up first!", w.coins, cost), false
	end

	applyCoinDelta(w, -cost)
	syncAttributes(player, w)
	task.spawn(saveWalletAsync, player.UserId, w)
	return true, string.format("Spent %d Coins", cost), false
end

function CoinsService.refundWorldCreation(player: Player, usedFreeSlot: boolean)
	local w = CoinsService.loadPlayer(player)
	if usedFreeSlot then
		w.freeWorldUsed = false
		w.dirty = true
	else
		applyCoinDelta(w, WorldSystemTypes.CREATE_WORLD_COST)
	end
	syncAttributes(player, w)
	task.spawn(saveWalletAsync, player.UserId, w)
end

function CoinsService.processTopUpRequest(player: Player, packId: number): (boolean, string, number?)
	local pack = findPackById(packId)
	if not pack then
		return false, "Invalid coin pack", nil
	end

	local now = os.clock()
	local prevPrompt = topUpPromptCooldown[player.UserId]
	if prevPrompt and (now - prevPrompt) < TOPUP_PROMPT_COOLDOWN_SEC then
		return false, "Tunggu sebentar sebelum membuka prompt Top-Up lagi.", nil
	end
	topUpPromptCooldown[player.UserId] = now

	local _, loadErr = ensureLoadedWallet(player)
	if loadErr then
		return false, loadErr, nil
	end

	local productId = resolvePackProductIdAsync(pack)
	if productId <= 0 then
		return false, string.format(
			"Top-Up %s butuh Developer Product Robux (%d R$) di Creator Dashboard atau productId di WorldSystemTypes.",
			pack.label,
			pack.robux
		), nil
	end

	local productOk, productErr = validateDeveloperProductForPrompt(productId)
	if not productOk then
		return false, productErr or "Developer Product tidak aktif.", nil
	end

	local ok, err = pcall(function()
		MarketplaceService:PromptProductPurchase(player, productId)
	end)
	if not ok then
		return false, "PromptProductPurchase failed: " .. tostring(err), nil
	end
	return true, "Complete Robux purchase in prompt.", nil
end

function CoinsService.getPlayerCoins(player: Player): number
	local w = CoinsService.loadPlayer(player)
	return w.coins
end

function CoinsService.exchangeCoinsAtomic(playerA: Player, coinsFromA: number, playerB: Player, coinsFromB: number): (boolean, string)
	if playerA == playerB or playerA.UserId == playerB.UserId then
		return false, "Cannot trade with yourself"
	end
	if type(coinsFromA) ~= "number" or type(coinsFromB) ~= "number"
		or not (math.isfinite(coinsFromA) and math.isfinite(coinsFromB))
	then
		return false, "Invalid coin amounts"
	end
	local aOut = math.floor(coinsFromA)
	local bOut = math.floor(coinsFromB)
	if aOut ~= coinsFromA or bOut ~= coinsFromB or aOut < 0 or bOut < 0 then
		return false, "Coins must be whole non-negative integers"
	end
	if aOut == 0 and bOut == 0 then
		return true, "OK"
	end

	local wA, errA = ensureLoadedWallet(playerA)
	if not wA then
		return false, errA :: string
	end
	local wB, errB = ensureLoadedWallet(playerB)
	if not wB then
		return false, errB :: string
	end
	if wA.coins < aOut then
		return false, string.format("%s does not have enough Coins (%d/%d)", playerA.DisplayName, wA.coins, aOut)
	end
	if wB.coins < bOut then
		return false, string.format("%s does not have enough Coins (%d/%d)", playerB.DisplayName, wB.coins, bOut)
	end

	local netA = bOut - aOut
	local netB = aOut - bOut
	if netA == 0 and netB == 0 then
		return true, "OK"
	end

	applyCoinDelta(wA, netA)
	applyCoinDelta(wB, netB)
	syncAttributes(playerA, wA)
	syncAttributes(playerB, wB)
	task.spawn(saveWalletAsync, playerA.UserId, wA)
	task.spawn(saveWalletAsync, playerB.UserId, wB)
	if onWalletChangedCallback then
		onWalletChangedCallback(playerA)
		onWalletChangedCallback(playerB)
	end
	return true, "Coins swapped"
end

function CoinsService.tradeCoins(sender: Player, targetUserId: number, rawAmount: number): (boolean, string)
	if type(targetUserId) ~= "number" or type(rawAmount) ~= "number" then
		return false, "Invalid trade parameters"
	end
	if not (math.isfinite(targetUserId) and math.isfinite(rawAmount)) then
		return false, "Invalid numeric trade values"
	end
	if sender.UserId == targetUserId then
		return false, "Cannot trade Coins with yourself"
	end
	local amount = math.floor(rawAmount)
	if amount ~= rawAmount or amount <= 0 then
		return false, "Trade amount must be a positive whole number"
	end

	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		return false, "Recipient player must be online in server"
	end

	local senderWallet, errS = ensureLoadedWallet(sender)
	if not senderWallet then
		return false, errS :: string
	end
	local targetWallet, errT = ensureLoadedWallet(target)
	if not targetWallet then
		return false, errT :: string
	end

	if senderWallet.coins < amount then
		return false, string.format("Insufficient Coins (%d/%d)", senderWallet.coins, amount)
	end

	-- Atomic in-memory delta swap preserves total Coin supply
	applyCoinDelta(senderWallet, -amount)
	applyCoinDelta(targetWallet, amount)

	syncAttributes(sender, senderWallet)
	syncAttributes(target, targetWallet)

	task.spawn(saveWalletAsync, sender.UserId, senderWallet)
	task.spawn(saveWalletAsync, target.UserId, targetWallet)

	if onWalletChangedCallback then
		onWalletChangedCallback(sender)
		onWalletChangedCallback(target)
	end

	return true, string.format("Traded %d Coins to %s", amount, target.DisplayName)
end

-- Atomic marketplace Coins transfer (supports online & offline sellers without minting Coins).
function CoinsService.transferCoinsForPurchase(buyer: Player, sellerUserId: number, rawAmount: number): (boolean, string)
	if type(sellerUserId) ~= "number" or type(rawAmount) ~= "number" then
		return false, "Invalid purchase parameters"
	end
	if not (math.isfinite(sellerUserId) and math.isfinite(rawAmount)) then
		return false, "Invalid numeric purchase values"
	end
	if buyer.UserId == sellerUserId then
		return false, "Cannot buy your own listing"
	end
	local amount = math.floor(rawAmount)
	if amount ~= rawAmount or amount <= 0 then
		return false, "Invalid Coins price"
	end

	while transferLocks[buyer.UserId] do
		task.wait(0.03)
	end
	transferLocks[buyer.UserId] = true

	local buyerWallet, buyerErr = ensureLoadedWallet(buyer)
	if not buyerWallet then
		transferLocks[buyer.UserId] = nil
		return false, buyerErr :: string
	end
	if buyerWallet.coins < amount then
		transferLocks[buyer.UserId] = nil
		return false, string.format("Not enough Coins (%d/%d)", buyerWallet.coins, amount)
	end

	local onlineSeller = Players:GetPlayerByUserId(sellerUserId)
	if onlineSeller then
		local sellerWallet, sellerErr = ensureLoadedWallet(onlineSeller)
		if not sellerWallet then
			transferLocks[buyer.UserId] = nil
			return false, sellerErr :: string
		end
		applyCoinDelta(buyerWallet, -amount)
		applyCoinDelta(sellerWallet, amount)
		transferLocks[buyer.UserId] = nil

		syncAttributes(buyer, buyerWallet)
		syncAttributes(onlineSeller, sellerWallet)
		task.spawn(saveWalletAsync, buyer.UserId, buyerWallet)
		task.spawn(saveWalletAsync, onlineSeller.UserId, sellerWallet)
		if onWalletChangedCallback then
			onWalletChangedCallback(buyer)
			onWalletChangedCallback(onlineSeller)
		end
		return true, string.format("Paid %d Coins", amount)
	end

	applyCoinDelta(buyerWallet, -amount)

	if walletStore then
		local ok, err = pcall(function()
			(walletStore :: DataStore):UpdateAsync("wallet_" .. tostring(sellerUserId), function(raw)
				local sw = normalizeWallet(raw)
				sw.coins += amount
				return {
					coins = sw.coins,
					freeWorldUsed = sw.freeWorldUsed,
					ownedWorldIds = sw.ownedWorldIds,
					processedReceipts = sw.processedReceipts,
				}
			end)
		end)
		if not ok then
			applyCoinDelta(buyerWallet, amount)
			transferLocks[buyer.UserId] = nil
			return false, "Failed to credit seller: " .. tostring(err)
		end
	else
		pendingOfflineCredits[sellerUserId] = (pendingOfflineCredits[sellerUserId] or 0) + amount
	end

	transferLocks[buyer.UserId] = nil
	syncAttributes(buyer, buyerWallet)
	task.spawn(saveWalletAsync, buyer.UserId, buyerWallet)
	if onWalletChangedCallback then
		onWalletChangedCallback(buyer)
	end
	return true, string.format("Paid %d Coins", amount)
end

function CoinsService.handleReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	if type(receiptInfo) ~= "table"
		or type(receiptInfo.PlayerId) ~= "number"
		or type(receiptInfo.ProductId) ~= "number"
		or type(receiptInfo.PurchaseId) ~= "string"
		or receiptInfo.PurchaseId == ""
	then
		warn("[CoinsService] Malformed receipt rejected")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player or not player.Parent then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local pack = resolvePackByProductIdAsync(receiptInfo.ProductId)
	if not pack then
		warn("[CoinsService] Unknown ProductId in ProcessReceipt:", receiptInfo.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if receiptInfo.CurrencyType ~= nil and receiptInfo.CurrencyType ~= Enum.CurrencyType.Robux then
		warn("[CoinsService] Non-Robux CurrencyType rejected:", receiptInfo.CurrencyType)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if not RunService:IsStudio() then
		if type(receiptInfo.CurrencySpent) ~= "number" or receiptInfo.CurrencySpent <= 0 then
			warn("[CoinsService] Invalid live CurrencySpent rejected:", receiptInfo.CurrencySpent)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
	end

	local purchaseKey = receiptInfo.PurchaseId
	if inFlightReceipts[purchaseKey] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	inFlightReceipts[purchaseKey] = true

	local w = CoinsService.loadPlayer(player)
	if w.processedReceipts[purchaseKey] then
		inFlightReceipts[purchaseKey] = nil
		syncAttributes(player, w)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local committed, grantedNow = commitWalletUpdateAsync(player.UserId, w, purchaseKey, pack.coins)
	inFlightReceipts[purchaseKey] = nil

	if not committed then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	syncAttributes(player, w)
	if grantedNow and onWalletChangedCallback then
		onWalletChangedCallback(player)
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function CoinsService.bindReceiptHandler()
	if receiptBound then
		return
	end
	receiptBound = true
	task.spawn(refreshDeveloperProductCacheAsync, false)

	MarketplaceService.ProcessReceipt = function(receiptInfo)
		return CoinsService.handleReceipt(receiptInfo)
	end
end

return CoinsService
