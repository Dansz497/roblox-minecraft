--!strict
-- Server-authoritative workstation & Villager Merchant state machine (Anvil, Enchanting, Brewing, Smithing, Stonecutter, Grindstone, Loom, Cartography, Merchant, Lectern, EnderChest).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local EnchantAnvilData = require(ReplicatedStorage.Shared.data.EnchantAnvilData)
local ItemComponentCatalog = require(ReplicatedStorage.Shared.data.ItemComponentCatalog)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local RecipeData = require(ReplicatedStorage.Shared.data.RecipeData)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local Remotes = require(script.Parent.Parent.network.Remotes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)

type ItemStack = InventoryTypes.ItemStack

export type WorkstationDeps = {
	getBlock: (bx: number, by: number, bz: number) -> number,
	setBlock: (bx: number, by: number, bz: number, id: number) -> (),
	spendXpLevels: (player: Player, levels: number) -> boolean,
	addXpPoints: (player: Player, points: number) -> (),
	recordAchievement: (player: Player, id: string) -> (),
	playBlockSound: (bx: number, by: number, bz: number, kind: string) -> (),
	triggerLecternPulse: ((bx: number, by: number, bz: number) -> ())?,
	zoomMap: ((mapId: number) -> (number?, boolean))?,
	lockMap: ((mapId: number) -> boolean)?,
	createMapClone: ((src: ItemStack) -> ItemStack?)?,
}

type BrewingStandEntity = {
	key: string,
	bx: number,
	by: number,
	bz: number,
	fuel: number,
	maxFuel: number,
	brewTime: number,
	maxBrewTime: number,
	slots: { [string]: ItemStack }, -- b1, b2, b3, ing, fuel
	viewers: { [Player]: boolean },
}

type LecternEntity = {
	key: string,
	bx: number,
	by: number,
	bz: number,
	title: string,
	pages: { string },
	page: number,
	bookItem: ItemStack?,
	viewers: { [Player]: boolean },
}

type PlayerSession = {
	mode: string,
	key: string,
	bx: number,
	by: number,
	bz: number,
	slots: { [string]: ItemStack },
	-- Anvil
	renameText: string?,
	-- Enchanting
	bookshelves: number?,
	-- Stonecutter / Loom
	selectedIndex: number?,
	selectedPattern: string?,
	-- Merchant
	mobModel: Model?,
	profession: string?,
	traderLevel: number?,
	traderXp: number?,
	offers: { EnchantAnvilData.VillagerOffer }?,
	selectedOffer: number?,
}

local WorkstationService = {}

local deps: WorkstationDeps? = nil
local sessions: { [Player]: PlayerSession } = {}
local brewingStands: { [string]: BrewingStandEntity } = {}
local lecterns: { [string]: LecternEntity } = {}
local enderChests: { [number]: { [number]: ItemStack } } = {}
local enderStore: DataStore? = nil

do
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore("Bloxcraft_EnderChest_v1")
	end)
	if ok then
		enderStore = ds
	end
end

local function blockKey(bx: number, by: number, bz: number): string
	return string.format("%d,%d,%d", bx, by, bz)
end

local function isPotionBottle(id: number): boolean
	return id == 3140 or id == 3269 or id == 3272 or id == 3141 -- potion, splash, lingering, glass_bottle
end

-- Returns an item safely back into storage or drops at player's feet
local function returnStackToPlayer(player: Player, st: ItemStack?)
	if not st or st.count <= 0 then return end
	local left = ServerInventory.giveStack(player, st)
	if left > 0 then
		local copy = InventoryTypes.cloneStack(st) :: ItemStack
		copy.count = left
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			ServerInventory.spawnDrop(root.Position + root.CFrame.LookVector * 2, copy.itemId, left, copy.durability, {
				potionId = copy.potionId,
				metaStack = copy,
			})
		end
	end
end

local function countBookshelves(bx: number, by: number, bz: number): number
	if not deps then return 0 end
	local bs = 0
	for dx = -2, 2 do
		for dz = -2, 2 do
			if math.abs(dx) == 2 or math.abs(dz) == 2 then
				local ox = if dx >= 1 then 1 elseif dx <= -1 then -1 else 0
				local oz = if dz >= 1 then 1 elseif dz <= -1 then -1 else 0
				for dy = 0, 1 do
					if deps.getBlock(bx + dx, by + dy, bz + dz) == EnchantAnvilData.BOOKSHELF_BLOCK_ID then
						if deps.getBlock(bx + ox, by + dy, bz + oz) == 0 then
							bs += 1
						end
					end
				end
			end
		end
	end
	return math.min(bs, 15)
end

local function getEnchantSeed(player: Player): number
	local cur = tonumber(player:GetAttribute("EnchantSeed"))
	if cur and cur > 0 then return cur end
	local fresh = math.random(1, 2147483640)
	player:SetAttribute("EnchantSeed", fresh)
	return fresh
end

local function rotateEnchantSeed(player: Player): number
	local fresh = math.random(1, 2147483640)
	player:SetAttribute("EnchantSeed", fresh)
	return fresh
end

-- Build snapshot sent via OpenContainer (3rd arg `state`)
local function buildSnapshot(player: Player, sess: PlayerSession): { [string]: any }
	local slotsCopy: { [string]: any } = {}
	for k, v in sess.slots do
		slotsCopy[k] = v
	end
	local snap: { [string]: any } = {
		mode = sess.mode,
		key = sess.key,
		slots = slotsCopy,
	}
	if sess.mode == "Anvil" then
		local isCreative = AdminConfig.isVerifiedCreative(player)
		local res = EnchantAnvilData.computeAnvilResult(sess.slots.inputA, sess.slots.inputB, sess.renameText, isCreative)
		snap.renameText = sess.renameText or ""
		snap.cost = res.cost
		snap.tooExpensive = res.tooExpensive
		snap.creative = isCreative
		snap.playerLevel = tonumber(player:GetAttribute("XpLevel")) or 0
		snap.canAfford = isCreative or (snap.playerLevel >= res.cost)
		snap.out = res.output
		slotsCopy.output = res.output
	elseif sess.mode == "Enchanting" then
		local bs = countBookshelves(sess.bx, sess.by, sess.bz)
		sess.bookshelves = bs
		snap.bookshelves = bs
		snap.xpLevel = tonumber(player:GetAttribute("XpLevel")) or 0
		snap.offers = EnchantAnvilData.buildEnchantOffers(getEnchantSeed(player), sess.slots.item, bs)
	elseif sess.mode == "Smithing" then
		local t, b, a = sess.slots.template, sess.slots.base, sess.slots.addition
		local out: ItemStack? = nil
		if t and b and a then
			local tr = RecipeData.matchSmithingTransform(t.itemId, b.itemId, a.itemId)
			if tr then
				out = InventoryTypes.cloneStack(b) :: ItemStack
				out.itemId = tr.resultId
				local resDef = InventoryTypes.Items[tr.resultId]
				if resDef and resDef.maxDurability and b.durability then
					local bDef = InventoryTypes.Items[b.itemId]
					local bMax = (bDef and bDef.maxDurability) or resDef.maxDurability
					local missing = math.max(0, bMax - b.durability)
					out.durability = math.max(1, resDef.maxDurability - missing)
				end
			else
				local trim = RecipeData.matchSmithingTrim(t.itemId, b.itemId, a.itemId)
				if trim then
					out = InventoryTypes.cloneStack(b) :: ItemStack
					local patDef = ItemComponentCatalog.TRIM_PATTERN_BY_ITEM_ID[t.itemId]
					local matDef = ItemComponentCatalog.TRIM_MATERIAL_BY_ITEM_ID[a.itemId]
					out.trimPattern = if patDef then patDef.id else trim.pattern
					out.trimMaterial = if matDef then matDef.id else trim.material
				end
			end
		end
		snap.out = out
		slotsCopy.output = out
	elseif sess.mode == "Stonecutter" then
		local inp = sess.slots.input
		local recipes = if inp then RecipeData.getStonecuttingOutputs(inp.itemId) else {}
		snap.recipes = recipes
		local idx = sess.selectedIndex or 1
		snap.selectedIndex = idx
		local picked = recipes[idx]
		local out = if picked then { itemId = picked.resultId, count = picked.count } else nil
		snap.out = out
		slotsCopy.output = out
	elseif sess.mode == "Grindstone" then
		local res = EnchantAnvilData.computeGrindstoneResult(sess.slots.inputA, sess.slots.inputB)
		snap.out = res.output
		slotsCopy.output = res.output
		snap.xpRefund = res.maxXp
	elseif sess.mode == "Loom" then
		local patList: { string } = {}
		for pid in ItemComponentCatalog.BANNER_PATTERNS do
			if pid ~= "base" then
				table.insert(patList, pid)
			end
		end
		table.sort(patList)
		snap.patterns = patList
		snap.selectedPattern = sess.selectedPattern or patList[1]
		local out = EnchantAnvilData.computeLoomResult(sess.slots.banner, sess.slots.dye, sess.slots.pattern, snap.selectedPattern)
		snap.out = out
		slotsCopy.output = out
	elseif sess.mode == "Cartography" then
		local act = EnchantAnvilData.computeCartographyAction(sess.slots.map, sess.slots.addition)
		snap.cartographyAction = act
		local out: ItemStack? = nil
		if act and sess.slots.map then
			local copy = InventoryTypes.cloneStack(sess.slots.map) :: ItemStack
			copy.count = 1
			if act == "ZOOM" then
				copy.mapScale = math.min(4, (copy.mapScale or 0) + 1)
			elseif act == "LOCK" then
				copy.mapLocked = true
			elseif act == "CLONE" then
				copy.count = 2
			end
			out = copy
		end
		snap.out = out
		slotsCopy.output = out
	elseif sess.mode == "Merchant" then
		snap.profession = sess.profession or "farmer"
		snap.traderLevel = sess.traderLevel or 1
		snap.traderXp = sess.traderXp or 0
		local rawOffers = sess.offers or {}
		local uiOffers: { any } = {}
		for _, off in rawOffers do
			table.insert(uiOffers, {
				costA = { itemId = off.costAId, count = off.costACount },
				costB = if off.costBId then { itemId = off.costBId, count = off.costBCount or 1 } else nil,
				result = { itemId = off.resultId, count = off.resultCount, enchants = off.resultEnchants, potionId = off.resultPotionId },
				uses = off.uses,
				maxUses = off.maxUses,
				outOfStock = off.uses >= off.maxUses,
			})
		end
		snap.offers = uiOffers
		snap.selectedOffer = sess.selectedOffer or 1
		local offer = rawOffers[snap.selectedOffer]
		local out: ItemStack? = nil
		if offer and offer.uses < offer.maxUses then
			local a = sess.slots.buy1
			local b = sess.slots.buy2
			local hasA = a ~= nil and a.itemId == offer.costAId and a.count >= offer.costACount
			local hasB = (offer.costBId == nil) or (b ~= nil and b.itemId == offer.costBId and b.count >= (offer.costBCount or 1))
			if hasA and hasB then
				out = {
					itemId = offer.resultId,
					count = offer.resultCount,
					enchants = offer.resultEnchants,
					potionId = offer.resultPotionId,
				}
			end
		end
		snap.out = out
		slotsCopy.output = out
	end
	return snap
end

local function sendSession(player: Player)
	local sess = sessions[player]
	if not sess then return end
	Remotes.OpenContainer:FireClient(player, sess.mode, sess.key, buildSnapshot(player, sess))
end

local function sendBrewingUpdate(be: BrewingStandEntity)
	local payload = {
		mode = "Brewing",
		key = be.key,
		slots = be.slots,
		fuel = be.fuel,
		fuelTotal = be.maxFuel,
		fuelProgress = if be.maxFuel > 0 then be.fuel / be.maxFuel else 0,
		brewTime = be.brewTime,
		brewTotal = be.maxBrewTime,
		brewProgress = if be.brewTime > 0 then (be.maxBrewTime - be.brewTime) / be.maxBrewTime else 0,
	}
	for viewer in be.viewers do
		if viewer.Parent then
			Remotes.OpenContainer:FireClient(viewer, "Brewing", be.key, payload)
		else
			be.viewers[viewer] = nil
		end
	end
end

local function sendLecternUpdate(le: LecternEntity)
	local payload = {
		mode = "Lectern",
		key = le.key,
		title = le.title,
		pages = le.pages,
		page = le.page,
		totalPages = #le.pages,
		hasBook = le.bookItem ~= nil,
	}
	for viewer in le.viewers do
		if viewer.Parent then
			Remotes.OpenContainer:FireClient(viewer, "Lectern", le.key, payload)
		else
			le.viewers[viewer] = nil
		end
	end
end

local function getOrCreateBrewingStand(bx: number, by: number, bz: number): BrewingStandEntity
	local k = blockKey(bx, by, bz)
	local existing = brewingStands[k]
	if existing then return existing end
	local created: BrewingStandEntity = {
		key = k, bx = bx, by = by, bz = bz,
		fuel = 0, maxFuel = 20, brewTime = 0, maxBrewTime = 400,
		slots = {}, viewers = {},
	}
	brewingStands[k] = created
	return created
end

local function getOrCreateLectern(bx: number, by: number, bz: number): LecternEntity
	local k = blockKey(bx, by, bz)
	local existing = lecterns[k]
	if existing then return existing end
	local created: LecternEntity = {
		key = k, bx = bx, by = by, bz = bz,
		title = "Book",
		pages = {
			"Minecraft Crafting & Exploration Journal.\n\nCollect Blaze Powder for Brewing Stands, Lapis Lazuli for Enchanting Tables, and Netherite Upgrade Templates in Bastion Remnants.",
			"Tips:\n- Place up to 15 Bookshelves in a 5x5 ring 1 block away around your Enchanting Table.\n- Combine enchanted books in an Anvil.\n- Charge Respawn Anchors in the Nether with Glowstone.",
		},
		page = 1,
		bookItem = { itemId = 3232, count = 1 },
		viewers = {},
	}
	lecterns[k] = created
	return created
end

-- Generic slot click-exchange helper (reused across all non-persistent & Brewing sessions)
local function exchangeSlotWithCarried(
	player: Player,
	slotMap: { [string]: ItemStack },
	slotKey: string,
	button: number,
	allowedFn: ((ItemStack) -> boolean)?
): boolean
	local cur = slotMap[slotKey]
	local carried = ServerInventory.getCarriedStack(player)
	if button == 1 then
		if not carried then
			if cur and cur.count > 0 then
				local take = math.ceil(cur.count / 2)
				local split = InventoryTypes.cloneStack(cur) :: ItemStack
				split.count = take
				ServerInventory.setCarriedStack(player, split)
				cur.count -= take
				if cur.count <= 0 then slotMap[slotKey] = nil end
				return true
			end
		else
			if allowedFn and not allowedFn(carried) then return false end
			if not cur then
				local placed = InventoryTypes.cloneStack(carried) :: ItemStack
				placed.count = 1
				slotMap[slotKey] = placed
				carried.count -= 1
				if carried.count <= 0 then ServerInventory.setCarriedStack(player, nil) end
				return true
			elseif InventoryTypes.canMergeStacks(cur, carried) then
				local def = InventoryTypes.Items[cur.itemId]
				local maxStack = (def and def.maxStack) or 64
				if cur.count < maxStack then
					cur.count += 1
					carried.count -= 1
					if carried.count <= 0 then ServerInventory.setCarriedStack(player, nil) end
					return true
				end
			end
		end
	else
		if not carried then
			if cur then
				ServerInventory.setCarriedStack(player, InventoryTypes.cloneStack(cur))
				slotMap[slotKey] = nil
				return true
			end
		else
			if allowedFn and not allowedFn(carried) then return false end
			if not cur then
				slotMap[slotKey] = InventoryTypes.cloneStack(carried) :: ItemStack
				ServerInventory.setCarriedStack(player, nil)
				return true
			elseif InventoryTypes.canMergeStacks(cur, carried) then
				local def = InventoryTypes.Items[cur.itemId]
				local maxStack = (def and def.maxStack) or 64
				if cur.count < maxStack then
					local add = math.min(carried.count, maxStack - cur.count)
					cur.count += add
					carried.count -= add
					if carried.count <= 0 then ServerInventory.setCarriedStack(player, nil) end
					return true
				end
			else
				slotMap[slotKey] = InventoryTypes.cloneStack(carried) :: ItemStack
				ServerInventory.setCarriedStack(player, InventoryTypes.cloneStack(cur))
				return true
			end
		end
	end
	return false
end

function WorkstationService.init(d: WorkstationDeps)
	deps = d
end

function WorkstationService.closeViewer(player: Player)
	local sess = sessions[player]
	if sess then
		sessions[player] = nil
		for _, st in sess.slots do
			returnStackToPlayer(player, st)
		end
	end
	for _, be in brewingStands do
		be.viewers[player] = nil
	end
	for _, le in lecterns do
		le.viewers[player] = nil
	end
end

function WorkstationService.openBlockStation(player: Player, mode: string, bx: number, by: number, bz: number)
	WorkstationService.closeViewer(player)
	if mode == "Brewing" then
		local be = getOrCreateBrewingStand(bx, by, bz)
		be.viewers[player] = true
		sendBrewingUpdate(be)
		return
	elseif mode == "Lectern" then
		local le = getOrCreateLectern(bx, by, bz)
		le.viewers[player] = true
		sendLecternUpdate(le)
		return
	end
	local sess: PlayerSession = {
		mode = mode,
		key = blockKey(bx, by, bz),
		bx = bx, by = by, bz = bz,
		slots = {},
		renameText = "",
		selectedIndex = 1,
	}
	sessions[player] = sess
	sendSession(player)
end

function WorkstationService.openMerchant(player: Player, mobModel: Model)
	WorkstationService.closeViewer(player)
	local prof = tostring(mobModel:GetAttribute("Profession") or mobModel:GetAttribute("MobKind") or "farmer")
	if mobModel:GetAttribute("MobKind") == "WanderingTrader" then
		prof = "wandering_trader"
	elseif prof == "Villager" then
		local profPool = { "farmer", "librarian", "armorer", "cleric", "cartographer" }
		local seedNum = tonumber(mobModel:GetAttribute("Seed")) or (player.UserId + math.floor(os.clock()))
		prof = profPool[(seedNum % #profPool) + 1]
		mobModel:SetAttribute("Profession", prof)
	end
	local lvl = tonumber(mobModel:GetAttribute("TraderLevel")) or 1
	local xp = tonumber(mobModel:GetAttribute("TraderXp")) or 0
	local offersJson = mobModel:GetAttribute("OffersJson")
	local offers: { EnchantAnvilData.VillagerOffer }? = nil
	if type(offersJson) == "string" and offersJson ~= "" then
		local ok, parsed = pcall(function() return HttpService:JSONDecode(offersJson) end)
		if ok and type(parsed) == "table" then
			offers = parsed
		end
	end
	if not offers then
		offers = EnchantAnvilData.generateVillagerOffers(player.UserId + lvl * 31, prof, lvl)
		local ok, encoded = pcall(function() return HttpService:JSONEncode(offers) end)
		if ok and type(encoded) == "string" then
			mobModel:SetAttribute("OffersJson", encoded)
		end
	end
	local sess: PlayerSession = {
		mode = "Merchant",
		key = "mob_" .. tostring(os.clock()),
		bx = 0, by = 0, bz = 0,
		slots = {},
		mobModel = mobModel,
		profession = prof,
		traderLevel = lvl,
		traderXp = xp,
		offers = offers,
		selectedOffer = 1,
	}
	sessions[player] = sess
	sendSession(player)
end

-- Ender Chest persistent storage
local function getOrLoadEnderChest(userId: number): { [number]: ItemStack }
	local cached = enderChests[userId]
	if cached then return cached end
	local slots: { [number]: ItemStack } = {}
	if enderStore then
		local ok, raw = pcall(function()
			return (enderStore :: DataStore):GetAsync("ec_" .. tostring(userId))
		end)
		if ok and type(raw) == "table" then
			for idxStr, st in raw do
				local idx = tonumber(idxStr)
				if idx and idx >= 1 and idx <= 27 and type(st) == "table" and type(st.itemId) == "number" then
					slots[idx] = st :: ItemStack
				end
			end
		end
	end
	enderChests[userId] = slots
	return slots
end

function WorkstationService.getEnderChestSlots(player: Player): { [number]: ItemStack }
	return getOrLoadEnderChest(player.UserId)
end

function WorkstationService.saveEnderChest(userId: number)
	local slots = enderChests[userId]
	if not slots or not enderStore then return end
	local payload: { [string]: ItemStack } = {}
	for i = 1, 27 do
		if slots[i] and slots[i].count > 0 then
			payload[tostring(i)] = slots[i]
		end
	end
	pcall(function()
		(enderStore :: DataStore):SetAsync("ec_" .. tostring(userId), payload)
	end)
end

Players.PlayerRemoving:Connect(function(player)
	WorkstationService.closeViewer(player)
	WorkstationService.saveEnderChest(player.UserId)
	enderChests[player.UserId] = nil
end)

-- Take output action shared pattern across Anvil / Smithing / Stonecutter / Grindstone / Loom / Cartography / Merchant
local function takeOutputToCursorOrInv(player: Player, outStack: ItemStack, shift: boolean): boolean
	local copy = InventoryTypes.cloneStack(outStack) :: ItemStack
	if shift then
		local leftover = ServerInventory.giveStack(player, copy)
		return leftover < copy.count
	end
	local carried = ServerInventory.getCarriedStack(player)
	if not carried then
		ServerInventory.setCarriedStack(player, copy)
		return true
	elseif InventoryTypes.canMergeStacks(carried, copy) then
		local def = InventoryTypes.Items[copy.itemId]
		local maxStack = (def and def.maxStack) or 64
		if carried.count + copy.count <= maxStack then
			carried.count += copy.count
			return true
		end
	end
	return false
end

function WorkstationService.handleAction(player: Player, action: string, a1: any, a2: any, a3: any)
	-- Brewing stand persistent block entity
	if action == "BrewClick" then
		local bKey = tostring(a1)
		local slotKey = tostring(a2)
		if slotKey == "b1" then slotKey = "bottle1"
		elseif slotKey == "b2" then slotKey = "bottle2"
		elseif slotKey == "b3" then slotKey = "bottle3"
		elseif slotKey == "ing" then slotKey = "ingredient"
		end
		local button = tonumber(a3) or 0
		local be = brewingStands[bKey]
		if not be then return end
		local allowed: ((ItemStack) -> boolean)? = nil
		if slotKey == "fuel" then
			allowed = function(s) return s.itemId == 3144 end
		elseif slotKey == "bottle1" or slotKey == "bottle2" or slotKey == "bottle3" then
			allowed = function(s) return isPotionBottle(s.itemId) end
		elseif slotKey ~= "ingredient" then
			return
		end
		if exchangeSlotWithCarried(player, be.slots, slotKey, button, allowed) then
			be.brewTime = 0
			ServerInventory.sync(player)
			sendBrewingUpdate(be)
		end
		return
	elseif action == "LecternAction" then
		local lKey = tostring(a1)
		local sub = tostring(a2)
		local le = lecterns[lKey]
		if not le then return end
		if sub == "Next" and le.page < #le.pages then
			le.page += 1
			if deps and deps.triggerLecternPulse then deps.triggerLecternPulse(le.bx, le.by, le.bz) end
		elseif sub == "Prev" and le.page > 1 then
			le.page -= 1
			if deps and deps.triggerLecternPulse then deps.triggerLecternPulse(le.bx, le.by, le.bz) end
		elseif sub == "TakeBook" and le.bookItem then
			returnStackToPlayer(player, le.bookItem)
			le.bookItem = nil
			le.viewers[player] = nil
			Remotes.OpenContainer:FireClient(player, "None", nil, nil)
			return
		end
		sendLecternUpdate(le)
		return
	end

	local sess = sessions[player]
	if not sess or sess.key ~= tostring(a1) then return end

	if action == "WsClick" then
		local slotKey = tostring(a2)
		local button = tonumber(a3) or 0
		if slotKey == "output" or slotKey == "out" then
			local snap = buildSnapshot(player, sess)
			local outStack = snap.out :: ItemStack?
			if not outStack then return end
			local isCreative = AdminConfig.isVerifiedCreative(player)
			if sess.mode == "Anvil" then
				local cost = tonumber(snap.cost) or 0
				if snap.tooExpensive or cost <= 0 then return end
				if not isCreative and deps and not deps.spendXpLevels(player, cost) then
					return
				end
				if not takeOutputToCursorOrInv(player, outStack, false) then return end
				local res = EnchantAnvilData.computeAnvilResult(sess.slots.inputA, sess.slots.inputB, sess.renameText, isCreative)
				sess.slots.inputA = nil
				if res.materialConsumed > 0 and sess.slots.inputB then
					sess.slots.inputB.count -= res.materialConsumed
					if sess.slots.inputB.count <= 0 then sess.slots.inputB = nil end
				elseif sess.slots.inputB then
					sess.slots.inputB.count -= 1
					if sess.slots.inputB.count <= 0 then sess.slots.inputB = nil end
				end
				sess.renameText = ""
				if deps then
					deps.playBlockSound(sess.bx, sess.by, sess.bz, "anvil_use")
					if not isCreative and math.random() < 0.12 then
						local curId = deps.getBlock(sess.bx, sess.by, sess.bz)
						if curId == 1388 then
							deps.setBlock(sess.bx, sess.by, sess.bz, 1389)
						elseif curId == 1389 then
							deps.setBlock(sess.bx, sess.by, sess.bz, 1390)
						elseif curId == 1390 then
							deps.setBlock(sess.bx, sess.by, sess.bz, 0)
							WorkstationService.closeViewer(player)
							Remotes.OpenContainer:FireClient(player, "None", nil, nil)
							ServerInventory.sync(player)
							return
						end
					end
				end
			elseif sess.mode == "Smithing" then
				if not takeOutputToCursorOrInv(player, outStack, false) then return end
				if sess.slots.template and sess.slots.base and sess.slots.addition then
					if outStack.itemId ~= sess.slots.base.itemId and deps then
						deps.recordAchievement(player, "smithing_netherite")
					end
					for _, k in { "template", "base", "addition" } do
						sess.slots[k].count -= 1
						if sess.slots[k].count <= 0 then sess.slots[k] = nil end
					end
				end
			elseif sess.mode == "Stonecutter" then
				if not takeOutputToCursorOrInv(player, outStack, false) then return end
				if sess.slots.input then
					sess.slots.input.count -= 1
					if sess.slots.input.count <= 0 then sess.slots.input = nil end
				end
			elseif sess.mode == "Grindstone" then
				local xp = tonumber(snap.xpRefund) or 0
				if not takeOutputToCursorOrInv(player, outStack, false) then return end
				sess.slots.inputA = nil
				sess.slots.inputB = nil
				if xp > 0 and deps then
					deps.addXpPoints(player, xp)
				end
			elseif sess.mode == "Loom" then
				if not takeOutputToCursorOrInv(player, outStack, false) then return end
				if sess.slots.banner then
					sess.slots.banner.count -= 1
					if sess.slots.banner.count <= 0 then sess.slots.banner = nil end
				end
				if sess.slots.dye then
					sess.slots.dye.count -= 1
					if sess.slots.dye.count <= 0 then sess.slots.dye = nil end
				end
			elseif sess.mode == "Cartography" then
				local cAct = snap.cartographyAction
				if not cAct then return end
				if cAct == "LOCK" and sess.slots.map and sess.slots.map.mapId and deps and deps.lockMap then
					deps.lockMap(sess.slots.map.mapId)
				elseif cAct == "ZOOM" and sess.slots.map and sess.slots.map.mapId and deps and deps.zoomMap then
					deps.zoomMap(sess.slots.map.mapId)
				elseif cAct == "CLONE" and deps and deps.createMapClone and sess.slots.map then
					local cloned = deps.createMapClone(sess.slots.map)
					if cloned then outStack = cloned end
				end
				if not takeOutputToCursorOrInv(player, outStack, false) then return end
				if sess.slots.map then
					sess.slots.map.count -= 1
					if sess.slots.map.count <= 0 then sess.slots.map = nil end
				end
				if sess.slots.addition then
					sess.slots.addition.count -= 1
					if sess.slots.addition.count <= 0 then sess.slots.addition = nil end
				end
			elseif sess.mode == "Merchant" then
				local offer = (sess.offers or {})[sess.selectedOffer or 1]
				if not offer or offer.uses >= offer.maxUses then return end
				if not takeOutputToCursorOrInv(player, outStack, false) then return end
				if sess.slots.buy1 then
					sess.slots.buy1.count -= offer.costACount
					if sess.slots.buy1.count <= 0 then sess.slots.buy1 = nil end
				end
				if offer.costBId and sess.slots.buy2 then
					sess.slots.buy2.count -= (offer.costBCount or 1)
					if sess.slots.buy2.count <= 0 then sess.slots.buy2 = nil end
				end
				offer.uses += 1
				sess.traderXp = (sess.traderXp or 0) + offer.xpReward
				if (sess.traderXp or 0) >= ((sess.traderLevel or 1) * 15) and (sess.traderLevel or 1) < 5 then
					sess.traderLevel = (sess.traderLevel or 1) + 1
					if sess.mobModel then
						sess.mobModel:SetAttribute("TraderLevel", sess.traderLevel)
					end
				end
				if deps then
					deps.addXpPoints(player, offer.xpReward)
				end
			end
			ServerInventory.sync(player)
			sendSession(player)
			return
		end

		local allowed: ((ItemStack) -> boolean)? = nil
		if sess.mode == "Enchanting" and slotKey == "lapis" then
			allowed = function(s) return s.itemId == EnchantAnvilData.LAPIS_ID end
		end
		if exchangeSlotWithCarried(player, sess.slots, slotKey, button, allowed) then
			ServerInventory.sync(player)
			sendSession(player)
		end

	elseif action == "WsSelect" then
		if sess.mode == "Enchanting" then
			local opt = math.floor(tonumber(a2) or 0)
			if opt < 1 or opt > 3 then return end
			local st = sess.slots.item
			local lap = sess.slots.lapis
			local isCreative = AdminConfig.isVerifiedCreative(player)
			if not st or not EnchantAnvilData.isStackEnchantable(st) then return end
			local bs = countBookshelves(sess.bx, sess.by, sess.bz)
			local offers = EnchantAnvilData.buildEnchantOffers(getEnchantSeed(player), st, bs)
			local offer = offers[opt]
			if not offer or offer.cost <= 0 or #offer.results == 0 then return end
			local curLvl = tonumber(player:GetAttribute("XpLevel")) or 0
			if not isCreative then
				if curLvl < offer.cost then return end
				if not lap or lap.itemId ~= EnchantAnvilData.LAPIS_ID or lap.count < offer.lapisCost then return end
				if deps and not deps.spendXpLevels(player, offer.lapisCost) then
					return
				end
				lap.count -= offer.lapisCost
				if lap.count <= 0 then sess.slots.lapis = nil end
			end
			if st.itemId == 3092 or (InventoryTypes.Items[st.itemId] and InventoryTypes.Items[st.itemId].name == "book") then
				st.itemId = EnchantAnvilData.ENCHANTED_BOOK_ID
				st.storedEnchants = {}
				for _, res in offer.results do
					(st.storedEnchants :: { [string]: number })[res.id] = res.level
				end
			else
				st.enchants = {}
				for _, res in offer.results do
					(st.enchants :: { [string]: number })[res.id] = res.level
				end
			end
			rotateEnchantSeed(player)
			if deps then
				deps.recordAchievement(player, "enchanter")
				deps.playBlockSound(sess.bx, sess.by, sess.bz, "enchant")
			end
			sendSession(player)
		elseif sess.mode == "Stonecutter" then
			sess.selectedIndex = math.max(1, math.floor(tonumber(a2) or 1))
			sendSession(player)
		elseif sess.mode == "Loom" then
			sess.selectedPattern = tostring(a2)
			sendSession(player)
		elseif sess.mode == "Merchant" then
			sess.selectedOffer = math.max(1, math.floor(tonumber(a2) or 1))
			sendSession(player)
		elseif sess.mode == "Anvil" then
			sess.renameText = string.sub(tostring(a2 or ""), 1, 50)
			sendSession(player)
		end

	elseif action == "WsShiftInv" then
		local invSlot = math.floor(tonumber(a2) or 0)
		local st = ServerInventory.getSlotStack(player, invSlot)
		if not st or st.count <= 0 then return end
		local targetKey: string? = nil
		if sess.mode == "Anvil" then
			targetKey = if not sess.slots.inputA then "inputA" elseif not sess.slots.inputB then "inputB" else nil
		elseif sess.mode == "Enchanting" then
			targetKey = if st.itemId == EnchantAnvilData.LAPIS_ID and not sess.slots.lapis then "lapis" elseif not sess.slots.item then "item" else nil
		elseif sess.mode == "Smithing" then
			targetKey = if not sess.slots.template then "template" elseif not sess.slots.base then "base" elseif not sess.slots.addition then "addition" else nil
		elseif sess.mode == "Stonecutter" then
			targetKey = if not sess.slots.input then "input" else nil
		elseif sess.mode == "Grindstone" then
			targetKey = if not sess.slots.inputA then "inputA" elseif not sess.slots.inputB then "inputB" else nil
		elseif sess.mode == "Loom" then
			targetKey = if not sess.slots.banner then "banner" elseif not sess.slots.dye then "dye" elseif not sess.slots.pattern then "pattern" else nil
		elseif sess.mode == "Cartography" then
			targetKey = if st.itemId == EnchantAnvilData.FILLED_MAP_ID and not sess.slots.map then "map" elseif not sess.slots.addition then "addition" else nil
		elseif sess.mode == "Merchant" then
			targetKey = if not sess.slots.buy1 then "buy1" elseif not sess.slots.buy2 then "buy2" else nil
		end
		if targetKey then
			sess.slots[targetKey] = InventoryTypes.cloneStack(st) :: ItemStack
			ServerInventory.setSlotStack(player, invSlot, nil)
			ServerInventory.sync(player)
			sendSession(player)
		end
	end
end

-- 20 TPS tick for persistent Brewing Stands (400 ticks per potion cycle, 20 brews per Blaze Powder)
function WorkstationService.tick()
	for _, be in brewingStands do
		local changed = false
		local ing = be.slots.ingredient
		local canBrew = false
		if ing then
			for _, bk in { "bottle1", "bottle2", "bottle3" } do
				local b = be.slots[bk]
				if b and RecipeData.matchBrewing(b.itemId, b.potionId, ing.itemId) then
					canBrew = true
					break
				end
			end
		end

		if be.fuel <= 0 and be.slots.fuel and be.slots.fuel.itemId == 3144 then
			be.fuel = 20
			be.slots.fuel.count -= 1
			if be.slots.fuel.count <= 0 then be.slots.fuel = nil end
			changed = true
		end

		if canBrew and be.fuel > 0 then
			if be.brewTime == 0 then
				be.brewTime = be.maxBrewTime
			else
				be.brewTime -= 1
				if be.brewTime <= 0 then
					be.brewTime = 0
					be.fuel = math.max(0, be.fuel - 1)
					for _, bk in { "bottle1", "bottle2", "bottle3" } do
						local b = be.slots[bk]
						if b then
							local m = RecipeData.matchBrewing(b.itemId, b.potionId, ing.itemId)
							if m then
								b.itemId = m.toItemId
								b.potionId = m.toPotion
							end
						end
					end
					ing.count -= 1
					if ing.count <= 0 then be.slots.ingredient = nil end
					for viewer in be.viewers do
						if viewer.Parent and deps then
							deps.recordAchievement(viewer, "local_brewery")
						end
					end
					if deps then
						deps.playBlockSound(be.bx, be.by, be.bz, "brew")
					end
				end
			end
			changed = true
		elseif be.brewTime > 0 then
			be.brewTime = 0
			changed = true
		end

		if changed and next(be.viewers) ~= nil then
			sendBrewingUpdate(be)
		end
	end
end

function WorkstationService.onBlockBroken(bx: number, by: number, bz: number): { ItemStack }
	local k = blockKey(bx, by, bz)
	local drops: { ItemStack } = {}
	local be = brewingStands[k]
	if be then
		for viewer in be.viewers do
			Remotes.OpenContainer:FireClient(viewer, "None", nil)
		end
		brewingStands[k] = nil
		for _, st in be.slots do
			if st and st.count > 0 then table.insert(drops, st) end
		end
	end
	local le = lecterns[k]
	if le then
		for viewer in le.viewers do
			Remotes.OpenContainer:FireClient(viewer, "None", nil)
		end
		if le.bookItem then table.insert(drops, le.bookItem) end
		lecterns[k] = nil
	end
	return drops
end

return WorkstationService
