--!strict
-- Authoritative world access control (operator / member / visitor) and Coins-only world ownership sale.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PauseSystemTypes = require(ReplicatedStorage.Shared.types.PauseSystemTypes)
local WorldSystemTypes = require(ReplicatedStorage.Shared.types.WorldSystemTypes)
local CoinsService = require(script.Parent.Parent.systems.CoinsService)

export type WorldRole = WorldSystemTypes.WorldRole

export type WorldAccessOptions = {
	maxPlayers: number?,
	isOpen: boolean?,
	visitorDefaultRole: string?,
	restrictedVisitors: { [string]: boolean }?,
	bannedUsers: { [string]: string }?,
}

export type PersistedAccessPayload = {
	members: { [string]: boolean },
	restrictedVisitors: { [string]: boolean },
	bannedUsers: { [string]: string },
	salePriceCoins: number?,
	maxPlayers: number,
	isOpen: boolean,
	visitorDefaultRole: WorldRole,
}

export type WorldAccessRecord = {
	worldId: string,
	ownerUserId: number,
	ownerName: string,
	members: { [number]: boolean },
	restrictedVisitors: { [number]: boolean },
	bannedUsers: { [number]: string },
	salePriceCoins: number?,
	maxPlayers: number,
	isOpen: boolean,
	visitorDefaultRole: WorldRole,
}

type OwnershipCommitFn = (worldId: string, newOwnerId: number, newOwnerName: string, members: { [string]: boolean }, salePriceCoins: number?, extra: PersistedAccessPayload?) -> boolean
type AccessChangedFn = (worldId: string, ownerUserId: number, ownerName: string, members: { [string]: boolean }, salePriceCoins: number?, extra: PersistedAccessPayload?) -> ()
type SubServerMetaFn = (worldId: string) -> (string?, string?, number?)

local WorldAccessService = {}

local worldStates: { [string]: WorldAccessRecord } = {}
local pendingOffers: { [number]: PauseSystemTypes.WorldSaleOffer } = {} -- buyerUserId -> active offer
local lastDeniedToastAt: { [number]: number } = {}
local commitOwnershipFn: OwnershipCommitFn? = nil
local accessChangedFn: AccessChangedFn? = nil
local rosterSyncFn: ((string) -> ())? = nil
local denialNotifierFn: ((Player, string) -> ())? = nil
local subServerMetaFn: SubServerMetaFn? = nil
local evictionHandlerFn: ((Player, string) -> ())? = nil

local function parseMembersMap(rawMembers: { [string]: boolean }?): { [number]: boolean }
	local out: { [number]: boolean } = {}
	if type(rawMembers) ~= "table" then
		return out
	end
	for k, v in rawMembers do
		if v == true then
			local uid = tonumber(k)
			if uid and uid ~= 0 then
				out[math.floor(uid)] = true
			end
		end
	end
	return out
end

local function parseBannedMap(rawBanned: { [string]: string }?): { [number]: string }
	local out: { [number]: string } = {}
	if type(rawBanned) ~= "table" then
		return out
	end
	for k, v in rawBanned do
		local uid = tonumber(k)
		if uid and uid ~= 0 and type(v) == "string" then
			out[math.floor(uid)] = v
		end
	end
	return out
end

local function exportBoolNumberMap(map: { [number]: boolean }, ownerUserId: number): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for uid, flag in map do
		if flag == true and uid ~= ownerUserId then
			out[tostring(uid)] = true
		end
	end
	return out
end

local function exportBannedStringMap(map: { [number]: string }, ownerUserId: number): { [string]: string }
	local out: { [string]: string } = {}
	for uid, name in map do
		if uid ~= ownerUserId and type(name) == "string" then
			out[tostring(uid)] = name
		end
	end
	return out
end

local function buildPersistedPayload(st: WorldAccessRecord): PersistedAccessPayload
	return {
		members = exportBoolNumberMap(st.members, st.ownerUserId),
		restrictedVisitors = exportBoolNumberMap(st.restrictedVisitors, st.ownerUserId),
		bannedUsers = exportBannedStringMap(st.bannedUsers, st.ownerUserId),
		salePriceCoins = st.salePriceCoins,
		maxPlayers = st.maxPlayers,
		isOpen = st.isOpen,
		visitorDefaultRole = st.visitorDefaultRole,
	}
end

local function notifyAccessChanged(st: WorldAccessRecord)
	local payload = buildPersistedPayload(st)
	if accessChangedFn then
		accessChangedFn(st.worldId, st.ownerUserId, st.ownerName, payload.members, st.salePriceCoins, payload)
	end
end

function WorldAccessService.exportMembersStringMap(worldId: string): { [string]: boolean }
	local st = worldStates[worldId]
	if not st then
		return {}
	end
	return exportBoolNumberMap(st.members, st.ownerUserId)
end

function WorldAccessService.bindPersistence(
	onAccessChanged: AccessChangedFn,
	onCommitOwnership: OwnershipCommitFn
)
	accessChangedFn = onAccessChanged
	commitOwnershipFn = onCommitOwnership
end

function WorldAccessService.bindRosterSync(fn: (string) -> ())
	rosterSyncFn = fn
end

function WorldAccessService.bindDenialNotifier(fn: (Player, string) -> ())
	denialNotifierFn = fn
end

function WorldAccessService.bindSubServerMeta(fn: SubServerMetaFn)
	subServerMetaFn = fn
end

function WorldAccessService.bindEvictionHandler(fn: (Player, string) -> ())
	evictionHandlerFn = fn
end

function WorldAccessService.evictPlayer(player: Player, reason: string)
	if evictionHandlerFn then
		evictionHandlerFn(player, reason)
	end
end

function WorldAccessService.registerWorld(
	worldId: string,
	ownerUserId: number,
	ownerName: string,
	rawMembers: { [string]: boolean }?,
	salePriceCoins: number?,
	opts: WorldAccessOptions?
)
	if worldId == "" then
		return
	end
	local parsedPrice: number? = nil
	if type(salePriceCoins) == "number" and math.isfinite(salePriceCoins) and salePriceCoins >= 1 then
		parsedPrice = math.floor(salePriceCoins)
	end
	local members = parseMembersMap(rawMembers)
	members[ownerUserId] = nil
	local restricted = parseMembersMap(if opts then opts.restrictedVisitors else nil)
	restricted[ownerUserId] = nil
	local banned = parseBannedMap(if opts then opts.bannedUsers else nil)
	banned[ownerUserId] = nil

	local prev = worldStates[worldId]
	local maxPlayers = WorldSystemTypes.clampMaxPlayers(if opts and opts.maxPlayers ~= nil then opts.maxPlayers elseif prev then prev.maxPlayers else WorldSystemTypes.DEFAULT_MAX_PLAYERS)
	local isOpen = if opts and opts.isOpen ~= nil then (opts.isOpen ~= false) elseif prev then prev.isOpen else true
	local defaultRole = WorldSystemTypes.normalizeVisitorDefaultRole(
		if opts and opts.visitorDefaultRole ~= nil then opts.visitorDefaultRole elseif prev then prev.visitorDefaultRole else "visitor"
	)

	worldStates[worldId] = {
		worldId = worldId,
		ownerUserId = ownerUserId,
		ownerName = ownerName,
		members = members,
		restrictedVisitors = restricted,
		bannedUsers = banned,
		salePriceCoins = parsedPrice,
		maxPlayers = maxPlayers,
		isOpen = isOpen,
		visitorDefaultRole = defaultRole,
	}
end

function WorldAccessService.unregisterWorld(worldId: string)
	worldStates[worldId] = nil
	for buyerId, offer in pendingOffers do
		if offer.worldId == worldId then
			pendingOffers[buyerId] = nil
		end
	end
end

function WorldAccessService.getWorldState(worldId: string): WorldAccessRecord?
	return worldStates[worldId]
end

function WorldAccessService.resolveRoleFromData(
	userId: number,
	ownerUserId: number,
	rawMembers: { [string]: boolean }?,
	visitorDefaultRole: string?,
	rawRestricted: { [string]: boolean }?
): WorldRole
	if userId == 0 then
		return "visitor"
	end
	if ownerUserId ~= 0 and userId == ownerUserId then
		return "operator"
	end
	local uidStr = tostring(userId)
	if type(rawMembers) == "table" and rawMembers[uidStr] == true then
		return "member"
	end
	if visitorDefaultRole == "member" then
		if type(rawRestricted) == "table" and rawRestricted[uidStr] == true then
			return "visitor"
		end
		return "member"
	end
	return "visitor"
end

function WorldAccessService.getPlayerRoleInWorld(userId: number, worldId: string): WorldRole
	if worldId == "" or userId == 0 then
		return "visitor"
	end
	local st = worldStates[worldId]
	if st then
		if st.ownerUserId ~= 0 and userId == st.ownerUserId then
			return "operator"
		end
		if st.members[userId] == true then
			return "member"
		end
		if st.visitorDefaultRole == "member" and st.restrictedVisitors[userId] ~= true then
			return "member"
		end
		return "visitor"
	end
	-- Fallback before registerWorld settles on server startup
	local online = Players:GetPlayerByUserId(userId)
	if online and tostring(online:GetAttribute("ActiveWorldId") or "") == worldId then
		local attrOwner = tonumber(online:GetAttribute("ActiveWorldOwnerId")) or 0
		if attrOwner ~= 0 and attrOwner == userId then
			return "operator"
		end
	end
	return "visitor"
end

function WorldAccessService.getPlayerRole(player: Player): WorldRole
	local wid = tostring(player:GetAttribute("ActiveWorldId") or "")
	if wid == "" then
		return "visitor"
	end
	return WorldAccessService.getPlayerRoleInWorld(player.UserId, wid)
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

function WorldAccessService.canPlayerEnterWorld(
	userId: number,
	ownerUserId: number,
	isOpen: boolean,
	maxPlayers: number,
	currentOtherPlayers: number,
	rawBannedUsers: { [string]: string }?
): (boolean, string?)
	local uidStr = tostring(userId)
	if userId ~= ownerUserId and type(rawBannedUsers) == "table" and rawBannedUsers[uidStr] ~= nil then
		return false, "Kamu diblokir dari world ini oleh Operator."
	end
	local cappedMax = WorldSystemTypes.clampMaxPlayers(maxPlayers)
	if currentOtherPlayers >= WorldSystemTypes.MAX_WORLD_PLAYERS then
		return false, string.format("Server world penuh (%d/%d pemain).", currentOtherPlayers, WorldSystemTypes.MAX_WORLD_PLAYERS)
	end
	if userId ~= ownerUserId then
		if isOpen == false then
			return false, "World ini sedang ditutup oleh Operator."
		end
		if currentOtherPlayers >= cappedMax then
			return false, string.format("World penuh (%d/%d pemain maksimal diatur Operator).", currentOtherPlayers, cappedMax)
		end
	end
	return true, nil
end

function WorldAccessService.syncPlayerRoleAttribute(player: Player)
	local wid = tostring(player:GetAttribute("ActiveWorldId") or "")
	if wid == "" or player:GetAttribute("GameMode") ~= "Playing" then
		player:SetAttribute("ActiveWorldRole", "")
		return
	end
	local st = worldStates[wid]
	if st then
		player:SetAttribute("ActiveWorldOwnerId", st.ownerUserId)
		player:SetAttribute("ActiveWorldOwnerName", st.ownerName)
		player:SetAttribute("ActiveWorldSalePrice", st.salePriceCoins or 0)
		player:SetAttribute("ActiveWorldMaxPlayers", st.maxPlayers)
		player:SetAttribute("ActiveWorldIsOpen", st.isOpen)
		player:SetAttribute("ActiveWorldVisitorDefault", st.visitorDefaultRole)
	end
	local role = WorldAccessService.getPlayerRoleInWorld(player.UserId, wid)
	player:SetAttribute("ActiveWorldRole", role)
end

function WorldAccessService.syncWorldAttributesAndRoster(worldId: string)
	if worldId == "" then
		return
	end
	for _, p in Players:GetPlayers() do
		if tostring(p:GetAttribute("ActiveWorldId") or "") == worldId then
			WorldAccessService.syncPlayerRoleAttribute(p)
		end
	end
	if rosterSyncFn then
		rosterSyncFn(worldId)
	end
end

function WorldAccessService.canModify(player: Player): boolean
	if player:GetAttribute("GameMode") ~= "Playing" then
		return false
	end
	local wid = tostring(player:GetAttribute("ActiveWorldId") or "")
	if wid == "" then
		return false
	end
	local role = WorldAccessService.getPlayerRoleInWorld(player.UserId, wid)
	return role == "operator" or role == "member"
end

function WorldAccessService.notifyDenied(player: Player)
	local now = os.clock()
	local prev = lastDeniedToastAt[player.UserId]
	if prev and now - prev < 2.2 then
		return
	end
	lastDeniedToastAt[player.UserId] = now
	local msg = "Pengunjung hanya bisa melihat. Minta akses Anggota atau beli Op pakai Coins."
	if denialNotifierFn then
		denialNotifierFn(player, msg)
	end
end

function WorldAccessService.checkModifyOrNotify(player: Player): boolean
	if WorldAccessService.canModify(player) then
		return true
	end
	WorldAccessService.notifyDenied(player)
	return false
end

function WorldAccessService.getAccessInfoForPlayer(player: Player): PauseSystemTypes.WorldAccessInfo
	local wid = tostring(player:GetAttribute("ActiveWorldId") or "")
	local wName = tostring(player:GetAttribute("ActiveWorldName") or "")
	local st = if wid ~= "" then worldStates[wid] else nil
	local ownerId = if st then st.ownerUserId else (tonumber(player:GetAttribute("ActiveWorldOwnerId")) or 0)
	local ownerName = if st then st.ownerName else tostring(player:GetAttribute("ActiveWorldOwnerName") or "")

	local bannedList: { PauseSystemTypes.BannedPlayerInfo } = {}
	if st then
		for uid, uname in st.bannedUsers do
			table.insert(bannedList, { userId = uid, name = uname })
		end
		table.sort(bannedList, function(a, b)
			return a.name < b.name
		end)
	end

	local modeLabel: string? = nil
	local subId: string? = nil
	local clusterCount: number? = nil
	if subServerMetaFn and wid ~= "" then
		modeLabel, subId, clusterCount = subServerMetaFn(wid)
	end
	local currentPlayers = clusterCount or (if wid ~= "" then countLocalWorldPlayers(wid) else 0)

	return {
		worldId = wid,
		worldName = wName,
		ownerUserId = ownerId,
		ownerName = ownerName,
		myRole = WorldAccessService.getPlayerRole(player),
		salePriceCoins = if st then st.salePriceCoins else nil,
		maxPlayers = if st then st.maxPlayers else (tonumber(player:GetAttribute("ActiveWorldMaxPlayers")) or WorldSystemTypes.DEFAULT_MAX_PLAYERS),
		isOpen = if st then st.isOpen else (player:GetAttribute("ActiveWorldIsOpen") ~= false),
		visitorDefaultRole = if st then st.visitorDefaultRole else WorldSystemTypes.normalizeVisitorDefaultRole(player:GetAttribute("ActiveWorldVisitorDefault")),
		currentPlayers = currentPlayers,
		subServerMode = modeLabel,
		subServerId = subId,
		bannedUsers = bannedList,
	}
end

function WorldAccessService.setWorldSettings(
	actor: Player,
	patch: {
		isOpen: boolean?,
		maxPlayers: number?,
		visitorDefaultRole: string?,
	}
): (boolean, string, WorldAccessRecord?)
	local wid = tostring(actor:GetAttribute("ActiveWorldId") or "")
	local st = if wid ~= "" then worldStates[wid] else nil
	if not st then
		return false, "World aktif tidak ditemukan", nil
	end
	if st.ownerUserId ~= actor.UserId then
		return false, "Hanya Operator pemilik world yang bisa mengubah pengaturan server world", nil
	end

	if patch.isOpen ~= nil then
		st.isOpen = (patch.isOpen == true)
	end
	if patch.maxPlayers ~= nil then
		local rawN = tonumber(patch.maxPlayers)
		if not rawN or not math.isfinite(rawN) then
			return false, "Masukkan batas pemain 1 - 30", nil
		end
		st.maxPlayers = WorldSystemTypes.clampMaxPlayers(rawN)
	end
	if patch.visitorDefaultRole ~= nil then
		local nextDefault = WorldSystemTypes.normalizeVisitorDefaultRole(patch.visitorDefaultRole)
		if nextDefault ~= st.visitorDefaultRole then
			st.visitorDefaultRole = nextDefault
			-- Reset explicit demote overrides when operator switches default policy cleanly
			if nextDefault == "member" then
				st.restrictedVisitors = {}
			end
		end
	end

	notifyAccessChanged(st)
	WorldAccessService.syncWorldAttributesAndRoster(wid)

	local statusStr = if st.isOpen then "TERBUKA" else "DITUTUP"
	local defStr = if st.visitorDefaultRole == "member" then "Anggota (Boleh Bangun)" else "Pengunjung (Lihat Saja)"
	return true, string.format("Disimpan: %s · Maks %d Pemain · Default: %s", statusStr, st.maxPlayers, defStr), st
end

function WorldAccessService.banOrKickPlayer(actor: Player, targetUserId: number, targetDisplayName: string?, isBan: boolean): (boolean, string)
	if type(targetUserId) ~= "number" or not math.isfinite(targetUserId) or targetUserId == 0 then
		return false, "Pemain tujuan tidak valid"
	end
	targetUserId = math.floor(targetUserId)
	local wid = tostring(actor:GetAttribute("ActiveWorldId") or "")
	local st = if wid ~= "" then worldStates[wid] else nil
	if not st then
		return false, "World aktif tidak ditemukan"
	end
	if st.ownerUserId ~= actor.UserId then
		return false, "Hanya Operator yang bisa mengeluarkan atau memblokir pemain"
	end
	if targetUserId == st.ownerUserId then
		return false, "Operator pemilik world tidak bisa dikeluarkan"
	end

	local label = if type(targetDisplayName) == "string" and targetDisplayName ~= "" then targetDisplayName else ("User " .. tostring(targetUserId))
	local online = Players:GetPlayerByUserId(targetUserId)
	if online then
		label = online.DisplayName
	end

	if isBan then
		st.bannedUsers[targetUserId] = label
		st.members[targetUserId] = nil
		notifyAccessChanged(st)
		WorldAccessService.syncWorldAttributesAndRoster(wid)
		return true, string.format("%s diblokir (Ban) dan dikeluarkan dari world.", label)
	end
	return true, string.format("%s dikeluarkan dari world.", label)
end

function WorldAccessService.unbanPlayer(actor: Player, targetUserId: number): (boolean, string)
	if type(targetUserId) ~= "number" or not math.isfinite(targetUserId) or targetUserId == 0 then
		return false, "Target UserId tidak valid"
	end
	targetUserId = math.floor(targetUserId)
	local wid = tostring(actor:GetAttribute("ActiveWorldId") or "")
	local st = if wid ~= "" then worldStates[wid] else nil
	if not st then
		return false, "World aktif tidak ditemukan"
	end
	if st.ownerUserId ~= actor.UserId then
		return false, "Hanya Operator yang bisa membuka blokir pemain"
	end
	local prevName = st.bannedUsers[targetUserId]
	if not prevName then
		return false, "Pemain tidak ada di daftar blokir"
	end
	st.bannedUsers[targetUserId] = nil
	notifyAccessChanged(st)
	WorldAccessService.syncWorldAttributesAndRoster(wid)
	return true, string.format("Blokir untuk %s berhasil dibuka.", prevName)
end

function WorldAccessService.setMemberAccess(actor: Player, targetUserId: number, allowMember: boolean): (boolean, string)
	if type(targetUserId) ~= "number" or not math.isfinite(targetUserId) or targetUserId == 0 then
		return false, "Target pemain tidak valid"
	end
	targetUserId = math.floor(targetUserId)
	local wid = tostring(actor:GetAttribute("ActiveWorldId") or "")
	local st = if wid ~= "" then worldStates[wid] else nil
	if not st then
		return false, "World aktif tidak ditemukan"
	end
	if st.ownerUserId ~= actor.UserId then
		return false, "Hanya Operator pemilik world yang bisa atur akses"
	end
	if targetUserId == st.ownerUserId then
		return false, "Status Operator pemilik tidak bisa diubah gratis. Jual pakai Coins untuk pindah Op."
	end

	if allowMember then
		st.members[targetUserId] = true
		st.restrictedVisitors[targetUserId] = nil
	else
		st.members[targetUserId] = nil
		if st.visitorDefaultRole == "member" then
			st.restrictedVisitors[targetUserId] = true
		else
			st.restrictedVisitors[targetUserId] = nil
		end
	end

	notifyAccessChanged(st)
	WorldAccessService.syncWorldAttributesAndRoster(wid)

	local target = Players:GetPlayerByUserId(targetUserId)
	local targetLabel = if target then target.DisplayName else ("User " .. tostring(targetUserId))
	if allowMember then
		return true, string.format("%s sekarang menjadi Anggota (bisa membangun/hancurkan).", targetLabel)
	end
	return true, string.format("%s dikembalikan ke Pengunjung.", targetLabel)
end

function WorldAccessService.setWorldSalePrice(actor: Player, rawPrice: any): (boolean, string)
	local wid = tostring(actor:GetAttribute("ActiveWorldId") or "")
	local st = if wid ~= "" then worldStates[wid] else nil
	if not st then
		return false, "World aktif tidak ditemukan"
	end
	if st.ownerUserId ~= actor.UserId then
		return false, "Hanya Operator pemilik world yang bisa pasang harga jual Coins"
	end
	if type(rawPrice) ~= "number" or not math.isfinite(rawPrice) then
		return false, "Masukkan harga Coins yang valid"
	end
	local price = math.floor(rawPrice)
	if price ~= rawPrice or price < 0 or price > PauseSystemTypes.MAX_WORLD_SALE_PRICE then
		return false, string.format("Harga Coins harus bulat 0 - %d", PauseSystemTypes.MAX_WORLD_SALE_PRICE)
	end

	if price == 0 then
		st.salePriceCoins = nil
	else
		st.salePriceCoins = price
	end

	notifyAccessChanged(st)
	WorldAccessService.syncWorldAttributesAndRoster(wid)

	if st.salePriceCoins then
		return true, string.format("Operator world dijual seharga %d Coins!", st.salePriceCoins)
	end
	return true, "Penjualan world dibatalkan."
end

function WorldAccessService.createOperatorOffer(seller: Player, targetUserId: number, rawPrice: any): (boolean, string, PauseSystemTypes.WorldSaleOffer?)
	if type(targetUserId) ~= "number" or not math.isfinite(targetUserId) or targetUserId == 0 then
		return false, "Pemain tujuan tidak valid", nil
	end
	targetUserId = math.floor(targetUserId)
	if targetUserId == seller.UserId then
		return false, "Tidak bisa menjual Operator ke diri sendiri", nil
	end
	if type(rawPrice) ~= "number" or not math.isfinite(rawPrice) then
		return false, "Masukkan harga Coins yang valid", nil
	end
	local price = math.floor(rawPrice)
	if price ~= rawPrice or price < 1 or price > PauseSystemTypes.MAX_WORLD_SALE_PRICE then
		return false, string.format("Jual world wajib pakai Coins (1 - %d)", PauseSystemTypes.MAX_WORLD_SALE_PRICE), nil
	end

	local wid = tostring(seller:GetAttribute("ActiveWorldId") or "")
	local st = if wid ~= "" then worldStates[wid] else nil
	if not st then
		return false, "World aktif tidak ditemukan", nil
	end
	if st.ownerUserId ~= seller.UserId then
		return false, "Hanya Operator pemilik world yang bisa menjual world", nil
	end

	local buyer = Players:GetPlayerByUserId(targetUserId)
	if not buyer or not buyer.Parent or tostring(buyer:GetAttribute("ActiveWorldId") or "") ~= wid then
		return false, "Pembeli harus online di dalam world ini", nil
	end

	local offer: PauseSystemTypes.WorldSaleOffer = {
		worldId = wid,
		worldName = tostring(seller:GetAttribute("ActiveWorldName") or wid),
		sellerUserId = seller.UserId,
		sellerName = seller.DisplayName,
		priceCoins = price,
		expiresAt = os.time() + PauseSystemTypes.WORLD_SALE_OFFER_TIMEOUT_SEC,
	}
	pendingOffers[buyer.UserId] = offer
	return true, string.format("Tawaran jual Operator (%d Coins) dikirim ke %s.", price, buyer.DisplayName), offer
end

function WorldAccessService.purchaseOperatorWithCoins(
	buyer: Player,
	worldId: string,
	expectedPrice: number?,
	expectedSellerId: number?
): (boolean, string, number?)
	local wid = if worldId ~= "" then worldId else tostring(buyer:GetAttribute("ActiveWorldId") or "")
	local st = if wid ~= "" then worldStates[wid] else nil
	if not st then
		return false, "World aktif tidak ditemukan", nil
	end
	if tostring(buyer:GetAttribute("ActiveWorldId") or "") ~= wid then
		return false, "Masuk ke world ini terlebih dahulu untuk membeli Operator", nil
	end
	if st.ownerUserId == buyer.UserId then
		return false, "Kamu sudah menjadi Operator pemilik world ini", nil
	end
	if expectedSellerId and expectedSellerId ~= st.ownerUserId then
		return false, "Pemilik world sudah berubah", nil
	end

	local price = expectedPrice
	if not price then
		price = st.salePriceCoins
	elseif st.salePriceCoins and not expectedSellerId and st.salePriceCoins ~= price then
		return false, "Harga jual world baru saja diperbarui oleh pemilik", nil
	end
	if type(price) ~= "number" or not math.isfinite(price) or price < 1 or math.floor(price) ~= price then
		return false, "World ini tidak sedang dijual (hanya beli Operator dengan Coins >= 1)", nil
	end

	local sellerId = st.ownerUserId
	local sellerName = st.ownerName
	if sellerId == 0 or sellerId == buyer.UserId then
		return false, "Pemilik world tidak valid untuk transaksi", nil
	end

	-- Strict Coins-only purchase (no Robux, no free ownership transfer)
	local paid, payMsg = CoinsService.transferCoinsForPurchase(buyer, sellerId, price)
	if not paid then
		return false, payMsg, nil
	end

	local prevMembers = table.clone(st.members)
	local prevRestricted = table.clone(st.restrictedVisitors)
	local prevSale = st.salePriceCoins

	st.ownerUserId = buyer.UserId
	st.ownerName = buyer.DisplayName
	st.members[buyer.UserId] = nil
	st.restrictedVisitors[buyer.UserId] = nil
	st.bannedUsers[buyer.UserId] = nil
	-- Former operator automatically loses operator & build access unless re-invited as Anggota
	st.members[sellerId] = nil
	if st.visitorDefaultRole == "member" then
		st.restrictedVisitors[sellerId] = true
	end
	st.salePriceCoins = nil

	local payload = buildPersistedPayload(st)
	local persisted = true
	if commitOwnershipFn then
		persisted = commitOwnershipFn(wid, st.ownerUserId, st.ownerName, payload.members, nil, payload)
	end
	if not persisted then
		-- Revert in-memory access state and refund Coins symmetrically
		st.ownerUserId = sellerId
		st.ownerName = sellerName
		st.members = prevMembers
		st.restrictedVisitors = prevRestricted
		st.salePriceCoins = prevSale
		local sellerPlayer = Players:GetPlayerByUserId(sellerId)
		if sellerPlayer then
			CoinsService.transferCoinsForPurchase(sellerPlayer, buyer.UserId, price)
		end
		return false, "Gagal menyimpan pemindahan kepemilikan world", nil
	end

	-- Clear any queued offers targeting this world now that operator changed
	for uid, offer in pendingOffers do
		if offer.worldId == wid then
			pendingOffers[uid] = nil
		end
	end

	WorldAccessService.syncWorldAttributesAndRoster(wid)
	return true, string.format(
		"Berhasil! Kamu membeli status Operator '%s' seharga %d Coins. %s kini Pengunjung.",
		tostring(buyer:GetAttribute("ActiveWorldName") or "World"),
		price,
		sellerName
	), sellerId
end

function WorldAccessService.respondOperatorOffer(buyer: Player, worldId: string, accept: boolean): (boolean, string, number?)
	local offer = pendingOffers[buyer.UserId]
	if not offer or (worldId ~= "" and offer.worldId ~= worldId) then
		return false, "Tawaran Operator sudah tidak berlaku", nil
	end
	pendingOffers[buyer.UserId] = nil

	if os.time() > offer.expiresAt then
		return false, "Tawaran pembelian Operator sudah kedaluwarsa", offer.sellerUserId
	end
	if not accept then
		return true, "Tawaran pembelian world ditolak.", offer.sellerUserId
	end

	return WorldAccessService.purchaseOperatorWithCoins(buyer, offer.worldId, offer.priceCoins, offer.sellerUserId)
end

function WorldAccessService.getPendingOfferForPlayer(player: Player): PauseSystemTypes.WorldSaleOffer?
	local offer = pendingOffers[player.UserId]
	if offer and os.time() > offer.expiresAt then
		pendingOffers[player.UserId] = nil
		return nil
	end
	return offer
end

function WorldAccessService.onPlayerRemoving(player: Player)
	pendingOffers[player.UserId] = nil
	lastDeniedToastAt[player.UserId] = nil
end

return WorldAccessService
