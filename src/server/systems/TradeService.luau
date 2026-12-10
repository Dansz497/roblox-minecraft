--!strict
-- TradeService.luau
-- Authoritative server-side Player-to-Player live Item + Coins trading with
-- anti-scam ready reset, slot validation, and atomic swap execution.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local McConstants = require(Shared:WaitForChild("config"):WaitForChild("McConstants"))
local PauseSystemTypes = require(Shared:WaitForChild("types"):WaitForChild("PauseSystemTypes"))

local ServerFolder = script.Parent.Parent
local CoinsService = require(ServerFolder:WaitForChild("systems"):WaitForChild("CoinsService"))
local Remotes = require(ServerFolder:WaitForChild("network"):WaitForChild("Remotes"))
local ServerInventory = require(ServerFolder:WaitForChild("inventory"):WaitForChild("ServerInventory"))

export type TradeSlotEntry = {
	slotIndex: number?,
	itemId: number,
	count: number,
	durability: number?,
}

type SideOffer = {
	userId: number,
	slots: { [number]: number }, -- [slotIndex 1..36] -> offered quantity
	coins: number,
	ready: boolean,
}

type TradeSession = {
	sessionId: string,
	playerA: Player,
	playerB: Player,
	offerA: SideOffer,
	offerB: SideOffer,
	lastModifiedAt: number,
}

type PendingTradeRequest = {
	fromUserId: number,
	fromName: string,
	expiresAt: number,
}

local REQUEST_TIMEOUT_SEC = PauseSystemTypes.PVP_CHALLENGE_TIMEOUT_SEC -- 45s
local REQUEST_COOLDOWN_SEC = 3
local MAX_OFFER_SLOTS = 12
local MAX_REQUEST_DISTANCE_STUDS = 30
local READY_LOCKOUT_SEC = 0.6

local TradeService = {}

local activeSessionsByUser: { [number]: TradeSession } = {}
local pendingRequests: { [number]: PendingTradeRequest } = {}
local lastRequestAt: { [number]: number } = {}
local executingSessions: { [string]: boolean } = {}

local function sendToast(player: Player, ok: boolean, message: string)
	if not player.Parent then return end
	Remotes.TradeSync:FireClient(player, {
		type = "TradeToast",
		ok = ok,
		message = message,
	})
end

local function isAlivePlaying(player: Player): boolean
	if not player.Parent or player:GetAttribute("GameMode") ~= "Playing" then
		return false
	end
	if tostring(player:GetAttribute("ActiveWorldId") or "") == "" then
		return false
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function canTradeTogether(a: Player, b: Player, checkDistance: boolean): (boolean, string)
	if a == b or a.UserId == b.UserId then
		return false, "Tidak bisa trade dengan diri sendiri."
	end
	if not isAlivePlaying(a) or not isAlivePlaying(b) then
		return false, "Kedua pemain harus hidup di dalam World."
	end
	local wa = tostring(a:GetAttribute("ActiveWorldId") or "")
	local wb = tostring(b:GetAttribute("ActiveWorldId") or "")
	if wa == "" or wa ~= wb then
		return false, "Pemain target tidak berada di World yang sama."
	end
	if activeSessionsByUser[a.UserId] then
		return false, "Kamu sedang dalam sesi Trade."
	end
	if activeSessionsByUser[b.UserId] then
		return false, b.DisplayName .. " sedang dalam sesi Trade lain."
	end
	if checkDistance then
		local rootA = a.Character and a.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local rootB = b.Character and b.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not rootA or not rootB or (rootA.Position - rootB.Position).Magnitude > MAX_REQUEST_DISTANCE_STUDS then
			return false, "Dekati pemain tersebut untuk melakukan Trade."
		end
	end
	return true, ""
end

local function countMapEntries(map: { [number]: number }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

local function buildSideItems(player: Player, offer: SideOffer, includeSlotIndex: boolean): { TradeSlotEntry }
	local state = ServerInventory.getState(player)
	local list: { TradeSlotEntry } = {}
	if not state then
		table.clear(offer.slots)
		return list
	end

	local indices: { number } = {}
	for slotIdx, qty in offer.slots do
		local st = state.slots[slotIdx]
		if not st or st.count <= 0 or qty <= 0 then
			offer.slots[slotIdx] = nil
		else
			local clamped = math.min(qty, st.count)
			offer.slots[slotIdx] = clamped
			table.insert(indices, slotIdx)
		end
	end
	table.sort(indices)

	for _, slotIdx in indices do
		local st = state.slots[slotIdx] :: ServerInventory.ItemStack
		local qty = offer.slots[slotIdx]
		table.insert(list, {
			slotIndex = if includeSlotIndex then slotIdx else nil,
			itemId = st.itemId,
			count = qty,
			durability = st.durability,
		})
	end
	return list
end

local function syncSessionTo(session: TradeSession, msgType: string)
	local pA, pB = session.playerA, session.playerB
	local oA, oB = session.offerA, session.offerB

	-- Refresh items against current inventory before sending view
	local aPrivateItems = buildSideItems(pA, oA, true)
	local bPrivateItems = buildSideItems(pB, oB, true)
	local aPublicItems = buildSideItems(pA, oA, false)
	local bPublicItems = buildSideItems(pB, oB, false)

	local oACoins = math.clamp(oA.coins, 0, CoinsService.getPlayerCoins(pA))
	local oBCoins = math.clamp(oB.coins, 0, CoinsService.getPlayerCoins(pB))
	oA.coins = oACoins
	oB.coins = oBCoins

	if pA.Parent then
		Remotes.TradeSync:FireClient(pA, {
			type = msgType,
			sessionId = session.sessionId,
			you = {
				userId = pA.UserId,
				displayName = pA.DisplayName,
				coins = oACoins,
				ready = oA.ready,
				items = aPrivateItems,
			},
			partner = {
				userId = pB.UserId,
				displayName = pB.DisplayName,
				coins = oBCoins,
				ready = oB.ready,
				items = bPublicItems,
			},
		})
	end

	if pB.Parent then
		Remotes.TradeSync:FireClient(pB, {
			type = msgType,
			sessionId = session.sessionId,
			you = {
				userId = pB.UserId,
				displayName = pB.DisplayName,
				coins = oBCoins,
				ready = oB.ready,
				items = bPrivateItems,
			},
			partner = {
				userId = pA.UserId,
				displayName = pA.DisplayName,
				coins = oACoins,
				ready = oA.ready,
				items = aPublicItems,
			},
		})
	end
end

local function closeSession(session: TradeSession, ok: boolean, message: string)
	activeSessionsByUser[session.offerA.userId] = nil
	activeSessionsByUser[session.offerB.userId] = nil
	executingSessions[session.sessionId] = nil

	for _, plr in { session.playerA, session.playerB } do
		if plr.Parent then
			plr:SetAttribute("InTrade", nil)
			Remotes.TradeSync:FireClient(plr, {
				type = "SessionClosed",
				sessionId = session.sessionId,
				ok = ok,
				message = message,
			})
		end
	end
end

function TradeService.isTrading(player: Player): boolean
	return activeSessionsByUser[player.UserId] ~= nil
end

function TradeService.cancelForPlayer(player: Player, reason: string?)
	pendingRequests[player.UserId] = nil
	for targetId, req in pendingRequests do
		if req.fromUserId == player.UserId then
			pendingRequests[targetId] = nil
		end
	end

	local session = activeSessionsByUser[player.UserId]
	if session then
		closeSession(session, false, reason or "Trade dibatalkan.")
	end
end

local function executeTrade(session: TradeSession)
	if executingSessions[session.sessionId] then
		return
	end
	executingSessions[session.sessionId] = true

	local pA, pB = session.playerA, session.playerB
	local oA, oB = session.offerA, session.offerB

	if not isAlivePlaying(pA) or not isAlivePlaying(pB) then
		closeSession(session, false, "Trade dibatalkan: pemain tidak valid.")
		return
	end
	local wa = tostring(pA:GetAttribute("ActiveWorldId") or "")
	local wb = tostring(pB:GetAttribute("ActiveWorldId") or "")
	if wa == "" or wa ~= wb then
		closeSession(session, false, "Trade dibatalkan: berbeda World.")
		return
	end

	-- Re-verify coins first before touching inventory
	if CoinsService.getPlayerCoins(pA) < oA.coins or CoinsService.getPlayerCoins(pB) < oB.coins then
		oA.ready = false
		oB.ready = false
		executingSessions[session.sessionId] = nil
		syncSessionTo(session, "SessionUpdate")
		sendToast(pA, false, "Saldo Coins tidak mencukupi!")
		sendToast(pB, false, "Saldo Coins tidak mencukupi!")
		return
	end

	local swapOk, swapMsg = ServerInventory.executeTradeItemSwap(pA, oA.slots, pB, oB.slots)
	if not swapOk then
		oA.ready = false
		oB.ready = false
		executingSessions[session.sessionId] = nil
		syncSessionTo(session, "SessionUpdate")
		sendToast(pA, false, swapMsg)
		sendToast(pB, false, swapMsg)
		return
	end

	-- Items are swapped; apply exact atomic coin difference (verified above)
	if oA.coins > 0 or oB.coins > 0 then
		local coinOk, coinErr = CoinsService.exchangeCoinsAtomic(pA, oA.coins, pB, oB.coins)
		if not coinOk then
			warn("[TradeService] Coin swap mismatch after item swap:", coinErr)
		end
	end

	closeSession(session, true, "Trade berhasil! Item & Coins telah ditukar.")
end

local function getSidePair(session: TradeSession, player: Player): (SideOffer?, SideOffer?)
	if session.playerA == player then
		return session.offerA, session.offerB
	elseif session.playerB == player then
		return session.offerB, session.offerA
	end
	return nil, nil
end

function TradeService.handleAction(player: Player, payload: any)
	if type(payload) ~= "table" then return end
	local action = payload.action
	if type(action) ~= "string" then return end

	if action == "RequestTrade" then
		local targetUserId = tonumber(payload.targetUserId) or 0
		local target = Players:GetPlayerByUserId(targetUserId)
		if not target then
			sendToast(player, false, "Pemain target sedang offline.")
			return
		end

		local nowClock = os.clock()
		if lastRequestAt[player.UserId] and nowClock - lastRequestAt[player.UserId] < REQUEST_COOLDOWN_SEC then
			sendToast(player, false, "Tunggu sebentar sebelum mengajak Trade lagi.")
			return
		end

		local ok, reason = canTradeTogether(player, target, true)
		if not ok then
			sendToast(player, false, reason)
			return
		end

		local now = os.time()
		local existing = pendingRequests[target.UserId]
		if existing and existing.expiresAt > now and existing.fromUserId ~= player.UserId then
			sendToast(player, false, target.DisplayName .. " masih memiliki permintaan Trade lain.")
			return
		end

		lastRequestAt[player.UserId] = nowClock
		local expiresAt = now + REQUEST_TIMEOUT_SEC
		pendingRequests[target.UserId] = {
			fromUserId = player.UserId,
			fromName = player.DisplayName,
			expiresAt = expiresAt,
		}

		Remotes.TradeSync:FireClient(target, {
			type = "TradeRequest",
			fromUserId = player.UserId,
			fromName = player.DisplayName,
			expiresAt = expiresAt,
		})
		sendToast(player, true, "Permintaan Trade terkirim ke " .. target.DisplayName)

	elseif action == "RespondTrade" then
		local fromUserId = tonumber(payload.fromUserId) or 0
		local accept = payload.accept == true
		local req = pendingRequests[player.UserId]
		if not req or req.fromUserId ~= fromUserId then
			sendToast(player, false, "Permintaan Trade tidak ditemukan atau sudah berakhir.")
			return
		end
		pendingRequests[player.UserId] = nil

		local sender = Players:GetPlayerByUserId(fromUserId)
		if os.time() > req.expiresAt then
			sendToast(player, false, "Permintaan Trade sudah kedaluwarsa.")
			return
		end

		if not accept then
			if sender then
				sendToast(sender, false, player.DisplayName .. " menolak permintaan Trade.")
			end
			sendToast(player, true, "Permintaan Trade ditolak.")
			return
		end

		if not sender then
			sendToast(player, false, "Pengajak Trade sudah keluar.")
			return
		end

		local ok, reason = canTradeTogether(sender, player, false)
		if not ok then
			sendToast(player, false, reason)
			return
		end

		-- Close any open chests/furnaces/crafting grids cleanly before locking inventory for trade
		Remotes.OpenContainer:FireClient(sender, "None")
		Remotes.OpenContainer:FireClient(player, "None")
		ServerInventory.clearCraftingGrid(sender, true)
		ServerInventory.clearCraftingGrid(player, true)

		local session: TradeSession = {
			sessionId = HttpService:GenerateGUID(false),
			playerA = sender,
			playerB = player,
			offerA = { userId = sender.UserId, slots = {}, coins = 0, ready = false },
			offerB = { userId = player.UserId, slots = {}, coins = 0, ready = false },
			lastModifiedAt = os.clock(),
		}
		activeSessionsByUser[sender.UserId] = session
		activeSessionsByUser[player.UserId] = session
		pendingRequests[sender.UserId] = nil
		sender:SetAttribute("InTrade", true)
		player:SetAttribute("InTrade", true)

		syncSessionTo(session, "SessionOpen")

	elseif action == "SetTradeSlot" then
		local session = activeSessionsByUser[player.UserId]
		if not session or executingSessions[session.sessionId] then return end
		local myOffer, otherOffer = getSidePair(session, player)
		if not myOffer or not otherOffer then return end

		local rawSlot = tonumber(payload.slotIndex)
		if not rawSlot or rawSlot ~= math.floor(rawSlot) or rawSlot < 1 or rawSlot > McConstants.STORAGE_SLOTS then
			return
		end
		local slotIdx = math.floor(rawSlot)

		local state = ServerInventory.getState(player)
		local stack = state and state.slots[slotIdx]
		local maxAvail = if stack and stack.count > 0 then stack.count else 0

		local curOffered = myOffer.slots[slotIdx] or 0
		local targetQty = curOffered
		if type(payload.delta) == "number" and math.isfinite(payload.delta) then
			targetQty = math.clamp(curOffered + math.floor(payload.delta), 0, maxAvail)
		elseif type(payload.count) == "number" and math.isfinite(payload.count) then
			targetQty = math.clamp(math.floor(payload.count), 0, maxAvail)
		else
			return
		end

		if targetQty == curOffered then
			return
		end
		if curOffered == 0 and targetQty > 0 and countMapEntries(myOffer.slots) >= MAX_OFFER_SLOTS then
			sendToast(player, false, string.format("Maksimal %d slot item per Trade!", MAX_OFFER_SLOTS))
			return
		end

		myOffer.slots[slotIdx] = if targetQty > 0 then targetQty else nil
		myOffer.ready = false
		otherOffer.ready = false
		session.lastModifiedAt = os.clock()
		syncSessionTo(session, "SessionUpdate")

	elseif action == "SetTradeCoins" then
		local session = activeSessionsByUser[player.UserId]
		if not session or executingSessions[session.sessionId] then return end
		local myOffer, otherOffer = getSidePair(session, player)
		if not myOffer or not otherOffer then return end

		local rawAmt = tonumber(payload.amount)
		if not rawAmt or not math.isfinite(rawAmt) then return end
		local amt = math.max(0, math.floor(rawAmt))
		local balance = CoinsService.getPlayerCoins(player)
		if amt > balance then
			amt = balance
			sendToast(player, false, string.format("Maksimal Coins kamu: %d", balance))
		end

		if myOffer.coins == amt then
			return
		end
		myOffer.coins = amt
		myOffer.ready = false
		otherOffer.ready = false
		session.lastModifiedAt = os.clock()
		syncSessionTo(session, "SessionUpdate")

	elseif action == "ToggleReady" then
		local session = activeSessionsByUser[player.UserId]
		if not session or executingSessions[session.sessionId] then return end
		local myOffer, otherOffer = getSidePair(session, player)
		if not myOffer or not otherOffer then return end

		local wantReady = payload.ready == true
		if wantReady and os.clock() - session.lastModifiedAt < READY_LOCKOUT_SEC then
			sendToast(player, false, "Tunggu sebentar setelah tawaran berubah!")
			syncSessionTo(session, "SessionUpdate")
			return
		end

		if myOffer.ready == wantReady then
			return
		end
		myOffer.ready = wantReady
		syncSessionTo(session, "SessionUpdate")

		if myOffer.ready and otherOffer.ready then
			executeTrade(session)
		end

	elseif action == "CancelTrade" then
		local session = activeSessionsByUser[player.UserId]
		if session then
			closeSession(session, false, player.DisplayName .. " membatalkan Trade.")
		end
	end
end

return TradeService
