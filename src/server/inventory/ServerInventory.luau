--!strict
-- Server-authoritative player inventory (slots 1..40, crafting 41..49), drops, and XP orbs.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local PotionData = require(ReplicatedStorage.Shared.data.PotionData)
local RecipeData = require(ReplicatedStorage.Shared.data.RecipeData)
local AchievementsService = require(script.Parent.Parent.systems.AchievementsService)
local Remotes = require(script.Parent.Parent.network.Remotes)

export type ItemStack = InventoryTypes.ItemStack
export type DropOptions = {
	velocity: Vector3?,
	throwerUserId: number?,
	throwerDelay: number?,
	defaultDelay: number?,
	noJitter: boolean?,
	potionId: string?,
	metaStack: ItemStack?,
}

type PlayerInvState = {
	slots: { [number]: ItemStack? }, -- 1..9 hotbar, 10..36 main, 37..40 armor, 41..49 crafting grid
	carried: ItemStack?,
	selected: number,
}

type DropPhysics = {
	vel: Vector3,
	grounded: boolean,
	baseY: number,
	lastFloorCheckBucket: number,
}

local ServerInventory = {}
local states: { [Player]: PlayerInvState } = {}
local dropPhysics: { [BasePart]: DropPhysics } = {}
local xpCollector: ((Player, number) -> ())? = nil

local DROP_GRAVITY = 44 -- studs/s^2 (~14.7 MC blocks/s^2)
local DROP_HALF_SIZE = 0.45
local PICKUP_RADIUS = 4.5
local DEFAULT_PICKUP_DELAY = 0.5
local THROWER_PICKUP_DELAY = 2.0 -- Player.java:705 setPickUpDelay(40) = 40 ticks

local worldFolderCache: Instance? = nil
local worldRayParams = RaycastParams.new()
worldRayParams.FilterType = Enum.RaycastFilterType.Include
worldRayParams.RespectCanCollide = true

local function getWorldRayParams(): (RaycastParams, boolean)
	local wf = workspace:FindFirstChild("World")
	if wf ~= worldFolderCache then
		worldFolderCache = wf
		worldRayParams.FilterDescendantsInstances = if wf then { wf } else {}
	end
	return worldRayParams, wf ~= nil
end

local dropsFolder = workspace:FindFirstChild("Drops") :: Folder?
if not dropsFolder then
	dropsFolder = Instance.new("Folder")
	dropsFolder.Name = "Drops"
	dropsFolder.Parent = workspace
end

function ServerInventory.setXpCollector(fn: (Player, number) -> ())
	xpCollector = fn
end

local function cloneStack(s: ItemStack?): ItemStack?
	return InventoryTypes.cloneStack(s)
end

local function makeStack(itemId: number, count: number, durability: number?, potionId: string?): ItemStack
	local def = InventoryTypes.Items[itemId]
	local dur = durability or (def and def.maxDurability)
	local pid = potionId
	if not pid and def and (def.name == "potion" or def.name == "splash_potion" or def.name == "lingering_potion") then
		pid = PotionData.defaultForItemName(def.name)
	end
	return { itemId = itemId, count = count, durability = dur, potionId = pid }
end

local function canMergeStack(cur: ItemStack, itemId: number, potionId: string?): boolean
	if InventoryTypes.hasRichMeta(cur) then
		return false
	end
	return cur.itemId == itemId and cur.potionId == potionId
end

local function shouldSkipUnbreaking(stack: ItemStack, isArmor: boolean): boolean
	local lvl = stack.enchants and stack.enchants.unbreaking or 0
	if lvl <= 0 then
		return false
	end
	if isArmor then
		return math.random() >= (0.6 + 0.4 / (lvl + 1))
	end
	return math.random() >= (1 / (lvl + 1))
end

local function refreshPlayerArmor(player: Player, state: PlayerInvState)
	local defense = 0
	local toughness = 0
	for slot = 37, 40 do
		local stack = state.slots[slot]
		player:SetAttribute("ArmorSlot" .. tostring(slot), if stack and stack.count > 0 then stack.itemId else 0)
		if stack then
			local def = InventoryTypes.Items[stack.itemId]
			if def then
				defense += def.defense or 0
				toughness += def.toughness or 0
			end
		end
	end
	local chest = state.slots[38]
	local hasElytra = chest ~= nil and chest.count > 0 and InventoryTypes.isElytra(chest.itemId)
	local elytraUsable = hasElytra and ((chest :: ItemStack).durability or 432) > 1
	player:SetAttribute("ElytraEquipped", hasElytra)
	player:SetAttribute("ElytraUsable", elytraUsable)
	player:SetAttribute("Armor", defense)
	player:SetAttribute("Toughness", toughness)
	local mainStack = state.slots[state.selected]
	local offStack = state.slots[McConstants.OFFHAND_SLOT]
	player:SetAttribute("MainHandItemId", if mainStack and mainStack.count > 0 then mainStack.itemId else 0)
	player:SetAttribute("OffhandItemId", if offStack and offStack.count > 0 then offStack.itemId else 0)
end

function ServerInventory.sync(player: Player)
	local state = states[player]
	if not state then return end
	refreshPlayerArmor(player, state)
	-- Serialize slots with string keys for safe Roblox RemoteEvent replication (sparse holes safe).
	local payload: { [string]: ItemStack } = {}
	for idx, stack in state.slots do
		if stack and stack.count > 0 then
			payload[tostring(idx)] = stack
		end
	end
	Remotes.InventorySync:FireClient(player, payload, state.carried, state.selected)
end

function ServerInventory.initPlayer(player: Player)
	local s: PlayerInvState = {
		slots = {},
		carried = nil,
		selected = 1,
	}
	-- Starter survival loadout so every mechanic works immediately
	s.slots[1] = makeStack(101, 1) -- Wooden Sword
	s.slots[2] = makeStack(105, 1) -- Wooden Pickaxe
	s.slots[3] = makeStack(4, 16) -- Oak Planks
	s.slots[4] = makeStack(15, 1) -- Crafting Table
	s.slots[5] = makeStack(210, 5) -- Apple
	s.slots[6] = makeStack(17, 8) -- Torches
	states[player] = s
	ServerInventory.sync(player)
end

function ServerInventory.removePlayer(player: Player)
	states[player] = nil
end

function ServerInventory.getState(player: Player): PlayerInvState?
	return states[player]
end

function ServerInventory.getSelectedItem(player: Player): ItemStack?
	local state = states[player]
	if not state then return nil end
	return state.slots[state.selected]
end

function ServerInventory.getOffhandItem(player: Player): ItemStack?
	local state = states[player]
	if not state then return nil end
	return state.slots[McConstants.OFFHAND_SLOT]
end

function ServerInventory.getSlotStack(player: Player, slotIndex: number): ItemStack?
	local state = states[player]
	return if state then state.slots[slotIndex] else nil
end

function ServerInventory.setSlotStack(player: Player, slotIndex: number, stack: ItemStack?)
	local state = states[player]
	if not state then return end
	state.slots[slotIndex] = stack
end

function ServerInventory.getCarriedStack(player: Player): ItemStack?
	local state = states[player]
	return if state then state.carried else nil
end

function ServerInventory.setCarriedStack(player: Player, stack: ItemStack?)
	local state = states[player]
	if not state then return end
	state.carried = stack
end

function ServerInventory.setSelectedSlot(player: Player, slot: number)
	local state = states[player]
	if not state then return end
	if slot < 1 or slot > McConstants.HOTBAR_SIZE or slot ~= math.floor(slot) then return end
	state.selected = slot
	local mainStack = state.slots[state.selected]
	player:SetAttribute("MainHandItemId", if mainStack and mainStack.count > 0 then mainStack.itemId else 0)
end

function ServerInventory.getArmorStats(player: Player): (number, number)
	local state = states[player]
	if not state then return 0, 0 end
	local defense, toughness = 0, 0
	for slot = 37, 40 do
		local stack = state.slots[slot]
		if stack then
			local def = InventoryTypes.Items[stack.itemId]
			if def then
				defense += def.defense or 0
				toughness += def.toughness or 0
			end
		end
	end
	return defense, toughness
end

function ServerInventory.canFit(player: Player, itemId: number, count: number, potionId: string?): boolean
	local state = states[player]
	local def = InventoryTypes.Items[itemId]
	if not state or not def or count <= 0 then return false end
	local remaining = count
	local maxStack = def.maxStack
	for idx = 1, McConstants.STORAGE_SLOTS do
		local cur = state.slots[idx]
		if not cur then
			remaining -= maxStack
		elseif maxStack > 1 and canMergeStack(cur, itemId, potionId) and cur.count < maxStack then
			remaining -= (maxStack - cur.count)
		end
		if remaining <= 0 then
			return true
		end
	end
	return false
end

local function insertIntoSlotMap(slotMap: { [number]: ItemStack? }, itemId: number, count: number, durability: number?, potionId: string?): number
	local def = InventoryTypes.Items[itemId]
	if not def or count <= 0 then
		return count
	end
	local remaining = count
	local maxStack = def.maxStack

	-- Fill existing partial stacks (hotbar 1..9 first, then main 10..36)
	if maxStack > 1 then
		for idx = 1, McConstants.STORAGE_SLOTS do
			local cur = slotMap[idx]
			if cur and canMergeStack(cur, itemId, potionId) and cur.count < maxStack then
				local take = math.min(remaining, maxStack - cur.count)
				cur.count += take
				remaining -= take
				if remaining <= 0 then
					break
				end
			end
		end
	end

	-- Empty slots
	while remaining > 0 do
		local emptySlot: number? = nil
		for idx = 1, McConstants.STORAGE_SLOTS do
			if not slotMap[idx] then
				emptySlot = idx
				break
			end
		end
		if not emptySlot then
			break
		end
		local put = math.min(remaining, maxStack)
		slotMap[emptySlot] = makeStack(itemId, put, durability, potionId)
		remaining -= put
	end

	return remaining
end

local function insertFullStackIntoSlotMap(slotMap: { [number]: ItemStack? }, src: ItemStack): number
	local def = InventoryTypes.Items[src.itemId]
	if not def or src.count <= 0 then
		return src.count
	end
	local remaining = src.count
	local maxStack = def.maxStack

	if maxStack > 1 then
		for idx = 1, McConstants.STORAGE_SLOTS do
			local cur = slotMap[idx]
			if cur and InventoryTypes.canMergeStacks(cur, src) and cur.count < maxStack then
				local take = math.min(remaining, maxStack - cur.count)
				cur.count += take
				remaining -= take
				if remaining <= 0 then
					break
				end
			end
		end
	end

	while remaining > 0 do
		local emptySlot: number? = nil
		for idx = 1, McConstants.STORAGE_SLOTS do
			if not slotMap[idx] then
				emptySlot = idx
				break
			end
		end
		if not emptySlot then
			break
		end
		local put = math.min(remaining, maxStack)
		local placed = InventoryTypes.cloneStack(src) :: ItemStack
		placed.count = put
		if not placed.durability and def.maxDurability then
			placed.durability = def.maxDurability
		end
		slotMap[emptySlot] = placed
		remaining -= put
	end

	return remaining
end

function ServerInventory.giveItem(player: Player, itemId: number, count: number, durability: number?, potionId: string?): number
	local state = states[player]
	local def = InventoryTypes.Items[itemId]
	if not state or not def or count <= 0 then return count end
	local remaining = insertIntoSlotMap(state.slots, itemId, count, durability, potionId)
	ServerInventory.sync(player)
	return remaining
end

function ServerInventory.giveStack(player: Player, src: ItemStack): number
	local state = states[player]
	if not state or src.count <= 0 then return src.count end
	local remaining = insertFullStackIntoSlotMap(state.slots, src)
	ServerInventory.sync(player)
	return remaining
end

function ServerInventory.canFitTrade(player: Player, removeCountsBySlot: { [number]: number }, incomingStacks: { ItemStack }): boolean
	local state = states[player]
	if not state then
		return false
	end
	local simSlots: { [number]: ItemStack? } = {}
	for idx = 1, McConstants.STORAGE_SLOTS do
		local st = state.slots[idx]
		if st and st.count > 0 then
			local take = math.max(0, math.floor(removeCountsBySlot[idx] or 0))
			local remCount = st.count - take
			if remCount > 0 then
				simSlots[idx] = { itemId = st.itemId, count = remCount, durability = st.durability, potionId = st.potionId }
			end
		end
	end
	for _, inc in incomingStacks do
		if inc.count > 0 then
			local left = insertIntoSlotMap(simSlots, inc.itemId, inc.count, inc.durability, inc.potionId)
			if left > 0 then
				return false
			end
		end
	end
	return true
end

function ServerInventory.executeTradeItemSwap(
	playerA: Player,
	countsBySlotA: { [number]: number },
	playerB: Player,
	countsBySlotB: { [number]: number }
): (boolean, string)
	local stateA = states[playerA]
	local stateB = states[playerB]
	if not stateA or not stateB then
		return false, "Inventory tidak siap"
	end

	local function collectOffer(state: PlayerInvState, map: { [number]: number }): (boolean, { ItemStack } | string)
		local out: { ItemStack } = {}
		for slotIdx, rawQty in map do
			local idx = math.floor(slotIdx)
			local qty = math.floor(rawQty)
			if idx ~= slotIdx or idx < 1 or idx > McConstants.STORAGE_SLOTS or qty <= 0 then
				return false, "Slot penawaran tidak valid"
			end
			local st = state.slots[idx]
			if not st or st.count < qty then
				return false, "Jumlah item berubah sebelum Trade selesai"
			end
			table.insert(out, { itemId = st.itemId, count = qty, durability = st.durability, potionId = st.potionId })
		end
		return true, out
	end

	local okA, resA = collectOffer(stateA, countsBySlotA)
	if not okA then
		return false, playerA.DisplayName .. ": " .. tostring(resA)
	end
	local okB, resB = collectOffer(stateB, countsBySlotB)
	if not okB then
		return false, playerB.DisplayName .. ": " .. tostring(resB)
	end

	local offeredA = resA :: { ItemStack }
	local offeredB = resB :: { ItemStack }

	if not ServerInventory.canFitTrade(playerA, countsBySlotA, offeredB) then
		return false, playerA.DisplayName .. " tidak punya cukup slot kosong!"
	end
	if not ServerInventory.canFitTrade(playerB, countsBySlotB, offeredA) then
		return false, playerB.DisplayName .. " tidak punya cukup slot kosong!"
	end

	for slotIdx, qty in countsBySlotA do
		local st = stateA.slots[slotIdx] :: ItemStack
		st.count -= qty
		if st.count <= 0 then
			stateA.slots[slotIdx] = nil
		end
	end
	for slotIdx, qty in countsBySlotB do
		local st = stateB.slots[slotIdx] :: ItemStack
		st.count -= qty
		if st.count <= 0 then
			stateB.slots[slotIdx] = nil
		end
	end

	for _, st in offeredB do
		insertIntoSlotMap(stateA.slots, st.itemId, st.count, st.durability, st.potionId)
	end
	for _, st in offeredA do
		insertIntoSlotMap(stateB.slots, st.itemId, st.count, st.durability, st.potionId)
	end

	ServerInventory.sync(playerA)
	ServerInventory.sync(playerB)
	return true, "Item ditukar"
end

function ServerInventory.cycleHeldPotion(player: Player): boolean
	local state = states[player]
	if not state then return false end
	local stack = state.slots[state.selected]
	local def = stack and InventoryTypes.Items[stack.itemId]
	if not stack or not def then return false end
	if def.name ~= "potion" and def.name ~= "splash_potion" and def.name ~= "lingering_potion" then
		return false
	end
	stack.potionId = PotionData.nextPotionId(def.name, stack.potionId)
	ServerInventory.sync(player)
	return true
end

function ServerInventory.consumeSlot(player: Player, slotIndex: number, amount: number): boolean
	local state = states[player]
	if not state then return false end
	local stack = state.slots[slotIndex]
	if not stack or stack.count < amount then return false end
	stack.count -= amount
	if stack.count <= 0 then
		state.slots[slotIndex] = nil
	end
	ServerInventory.sync(player)
	return true
end

function ServerInventory.consumeSelected(player: Player, amount: number): boolean
	local state = states[player]
	if not state then return false end
	return ServerInventory.consumeSlot(player, state.selected, amount)
end

function ServerInventory.consumeOffhand(player: Player, amount: number): boolean
	return ServerInventory.consumeSlot(player, McConstants.OFFHAND_SLOT, amount)
end

function ServerInventory.consumeTotem(player: Player): number?
	local state = states[player]
	if not state then return nil end
	for _, slotIdx in { state.selected, McConstants.OFFHAND_SLOT } do
		local st = state.slots[slotIdx]
		local def = st and InventoryTypes.Items[st.itemId]
		if st and st.count > 0 and def and def.name == "totem_of_undying" then
			local id = st.itemId
			ServerInventory.consumeSlot(player, slotIdx, 1)
			return id
		end
	end
	return nil
end

function ServerInventory.hasItem(player: Player, itemId: number): boolean
	local state = states[player]
	if not state then return false end
	for idx = 1, McConstants.STORAGE_SLOTS do
		local st = state.slots[idx]
		if st and st.itemId == itemId and st.count > 0 then
			return true
		end
	end
	return false
end

function ServerInventory.consumeItem(player: Player, itemId: number, amount: number): boolean
	local state = states[player]
	if not state or amount <= 0 then return false end
	local have = 0
	for idx = 1, McConstants.STORAGE_SLOTS do
		local st = state.slots[idx]
		if st and st.itemId == itemId then
			have += st.count
			if have >= amount then break end
		end
	end
	if have < amount then return false end
	local remaining = amount
	for idx = 1, McConstants.STORAGE_SLOTS do
		if remaining <= 0 then break end
		local st = state.slots[idx]
		if st and st.itemId == itemId and st.count > 0 then
			local take = math.min(st.count, remaining)
			st.count -= take
			remaining -= take
			if st.count <= 0 then
				state.slots[idx] = nil
			end
		end
	end
	ServerInventory.sync(player)
	return true
end

function ServerInventory.replaceSlot(player: Player, slot: number, newItemId: number): boolean
	local state = states[player]
	if not state then return false end
	local cur = state.slots[slot]
	if not cur or cur.count <= 0 then return false end
	if cur.count == 1 then
		state.slots[slot] = makeStack(newItemId, 1)
		ServerInventory.sync(player)
		return true
	end
	cur.count -= 1
	local leftover = ServerInventory.giveItem(player, newItemId, 1)
	if leftover > 0 then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			ServerInventory.spawnDrop(root.Position + root.CFrame.LookVector * 2, newItemId, leftover)
		end
	end
	ServerInventory.sync(player)
	return true
end

function ServerInventory.replaceSelected(player: Player, newItemId: number): boolean
	local state = states[player]
	if not state then return false end
	return ServerInventory.replaceSlot(player, state.selected, newItemId)
end

function ServerInventory.replaceOffhand(player: Player, newItemId: number): boolean
	return ServerInventory.replaceSlot(player, McConstants.OFFHAND_SLOT, newItemId)
end

function ServerInventory.damageTool(player: Player, slotIndex: number, dmg: number)
	local state = states[player]
	if not state then return end
	local stack = state.slots[slotIndex]
	if not stack or not stack.durability then return end
	local applied = 0
	for _ = 1, dmg do
		if not shouldSkipUnbreaking(stack, false) then
			applied += 1
		end
	end
	if applied <= 0 then return end
	if InventoryTypes.isElytra(stack.itemId) then
		stack.durability = math.max(1, stack.durability - applied)
	else
		stack.durability -= applied
		if stack.durability <= 0 then
			state.slots[slotIndex] = nil
		end
	end
	ServerInventory.sync(player)
end

function ServerInventory.damageArmor(player: Player, rawDamage: number)
	local state = states[player]
	if not state or rawDamage <= 0 then return end
	local armorDmg = math.max(1, math.floor(rawDamage / 4))
	local changed = false
	for slot = 37, 40 do
		local stack = state.slots[slot]
		if stack and stack.durability and not InventoryTypes.isElytra(stack.itemId) then
			local applied = 0
			for _ = 1, armorDmg do
				if not shouldSkipUnbreaking(stack, true) then
					applied += 1
				end
			end
			if applied > 0 then
				stack.durability -= applied
				if stack.durability <= 0 then
					state.slots[slot] = nil
				end
				changed = true
			end
		end
	end
	if changed then
		ServerInventory.sync(player)
	end
end

function ServerInventory.applyMendingXp(player: Player, amount: number): number
	local state = states[player]
	if not state or amount <= 0 then return amount end
	local slotsToCheck = { state.selected, McConstants.OFFHAND_SLOT, 37, 38, 39, 40 }
	local candidates: { ItemStack } = {}
	for _, sIdx in slotsToCheck do
		local st = state.slots[sIdx]
		local def = st and InventoryTypes.Items[st.itemId]
		if st and def and def.maxDurability and st.durability and st.durability < def.maxDurability then
			if st.enchants and (st.enchants.mending or 0) > 0 then
				table.insert(candidates, st)
			end
		end
	end
	if #candidates == 0 then return amount end
	local chosen = candidates[math.random(1, #candidates)]
	local def = InventoryTypes.Items[chosen.itemId]
	local maxDur = (def and def.maxDurability) or (chosen.durability :: number)
	local missing = maxDur - (chosen.durability :: number)
	local heal = math.min(missing, amount * 2)
	chosen.durability = (chosen.durability :: number) + heal
	local usedXp = math.ceil(heal / 2)
	ServerInventory.sync(player)
	return math.max(0, amount - usedXp)
end

function ServerInventory.spawnDrop(pos: Vector3, itemId: number, count: number, durability: number?, opts: DropOptions?)
	local def = InventoryTypes.Items[itemId]
	if not def or count <= 0 or not dropsFolder then return end

	local noJitter = opts ~= nil and opts.noJitter == true
	local spawnPos = if noJitter
		then pos
		else pos + Vector3.new((math.random() - 0.5) * 1.2, 0.8, (math.random() - 0.5) * 1.2)

	local part = Instance.new("Part")
	part.Name = "ItemDrop_" .. def.name
	part.Size = Vector3.new(0.9, 0.9, 0.9)
	part.Position = spawnPos
	part.Color = def.iconColor
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.Anchored = true
	part:SetAttribute("DropKind", "Item")
	part:SetAttribute("ItemId", itemId)
	part:SetAttribute("Count", count)
	if durability then
		part:SetAttribute("Durability", durability)
	end
	if opts and opts.potionId then
		part:SetAttribute("PotionId", opts.potionId)
	end
	if opts and opts.metaStack and InventoryTypes.hasRichMeta(opts.metaStack) then
		local copy = InventoryTypes.cloneStack(opts.metaStack) :: ItemStack
		copy.count = 1
		copy.itemId = itemId
		local ok, json = pcall(function()
			return HttpService:JSONEncode(copy)
		end)
		if ok and type(json) == "string" then
			part:SetAttribute("ItemMetaJson", json)
		end
	end
	part:SetAttribute("SpawnTime", os.clock())
	part:SetAttribute("BaseY", spawnPos.Y)
	part:SetAttribute("DefaultDelay", if opts and opts.defaultDelay then opts.defaultDelay else DEFAULT_PICKUP_DELAY)
	if opts and opts.throwerUserId then
		part:SetAttribute("ThrowerUserId", opts.throwerUserId)
		part:SetAttribute("ThrowerDelay", opts.throwerDelay or THROWER_PICKUP_DELAY)
	end

	local initialVel = if opts and opts.velocity
		then opts.velocity
		else Vector3.new((math.random() - 0.5) * 5, 4.5 + math.random() * 2, (math.random() - 0.5) * 5)
	dropPhysics[part] = {
		vel = initialVel,
		grounded = false,
		baseY = spawnPos.Y,
		lastFloorCheckBucket = -1,
	}
	part.Destroying:Connect(function()
		dropPhysics[part] = nil
	end)
	part.Parent = dropsFolder
end

-- Throws an item forward from eye height along aimDir (Minecraft Player.drop physics).
local function throwFromPlayer(player: Player, itemId: number, count: number, durability: number?, aimDir: Vector3?, potionId: string?, metaStack: ItemStack?)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	local head = char and char:FindFirstChild("Head") :: BasePart?
	local eyePos = if head then head.Position else root.Position + Vector3.new(0, 1.5, 0)
	local origin = eyePos - Vector3.new(0, 0.9, 0) -- MC eyeY - 0.3 blocks

	local dir = root.CFrame.LookVector
	if typeof(aimDir) == "Vector3" then
		local v = aimDir :: Vector3
		if math.isfinite(v.X) and math.isfinite(v.Y) and math.isfinite(v.Z) and v.Magnitude > 0.01 then
			dir = v.Unit
		end
	end

	-- Prevent spawning inside wall when player stands pressed against blocks
	local params, hasWorld = getWorldRayParams()
	local horizSpeed = 18 -- MC 0.3 blocks/tick = 6 b/s = 18 studs/s
	if hasWorld then
		local wallHit = workspace:Raycast(origin, dir * 1.6, params)
		if wallHit then
			origin += dir * math.max(0, wallHit.Distance - DROP_HALF_SIZE - 0.05)
			horizSpeed = 4
		else
			origin += dir * 1.1
		end
	else
		origin += dir * 1.1
	end

	local throwVel = dir * horizSpeed + Vector3.new(
		(math.random() - 0.5) * 1.4,
		math.clamp(dir.Y * 6 + 5.5, 2.5, 11) + math.random() * 1.2,
		(math.random() - 0.5) * 1.4
	)
	ServerInventory.spawnDrop(origin, itemId, count, durability, {
		velocity = throwVel,
		throwerUserId = player.UserId,
		throwerDelay = THROWER_PICKUP_DELAY,
		defaultDelay = DEFAULT_PICKUP_DELAY,
		noJitter = true,
		potionId = potionId,
		metaStack = metaStack,
	})
end

function ServerInventory.throwDrop(player: Player, itemId: number, count: number, durability: number?, aimDir: Vector3?, potionId: string?, metaStack: ItemStack?)
	throwFromPlayer(player, itemId, count, durability, aimDir, potionId, metaStack)
end

function ServerInventory.dropFromSlot(player: Player, slotIndex: number?, dropSpec: boolean | number, aimDir: Vector3?): boolean
	local state = states[player]
	if not state then return false end
	local slot = if type(slotIndex) == "number" then math.floor(slotIndex) else state.selected
	if slot ~= (slotIndex or state.selected) or slot < 1 or slot > 50 then return false end
	local stack = state.slots[slot]
	if not stack or stack.count <= 0 then return false end
	local dropCount = if type(dropSpec) == "number"
		then math.clamp(math.floor(dropSpec), 1, stack.count)
		elseif dropSpec == true then stack.count
		else 1
	local metaCopy = cloneStack(stack)
	local itemId, dur, potId = stack.itemId, stack.durability, stack.potionId
	if not ServerInventory.consumeSlot(player, slot, dropCount) then
		return false
	end
	throwFromPlayer(player, itemId, dropCount, dur, aimDir, potId, metaCopy)
	return true
end

function ServerInventory.dropCarriedItem(player: Player, singleOnly: boolean, aimDir: Vector3?): boolean
	local state = states[player]
	if not state or not state.carried or state.carried.count <= 0 then return false end
	local carried = state.carried
	local dropCount = if singleOnly then 1 else carried.count
	local metaCopy = cloneStack(carried)
	local itemId, dur, potId = carried.itemId, carried.durability, carried.potionId
	carried.count -= dropCount
	if carried.count <= 0 then
		state.carried = nil
	end
	ServerInventory.sync(player)
	throwFromPlayer(player, itemId, dropCount, dur, aimDir, potId, metaCopy)
	return true
end

function ServerInventory.spawnXpOrb(pos: Vector3, amount: number)
	if amount <= 0 or not dropsFolder then return end
	local orb = Instance.new("Part")
	orb.Name = "XpOrb"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(0.65, 0.65, 0.65)
	orb.Position = pos + Vector3.new((math.random() - 0.5) * 1.2, 0.8, (math.random() - 0.5) * 1.2)
	orb.Color = Color3.fromRGB(128, 255, 32)
	orb.Material = Enum.Material.Neon
	orb.CanCollide = false
	orb.Anchored = true
	orb:SetAttribute("DropKind", "XP")
	orb:SetAttribute("XpAmount", amount)
	orb:SetAttribute("SpawnTime", os.clock())
	orb:SetAttribute("BaseY", orb.Position.Y)
	orb.Parent = dropsFolder
end

function ServerInventory.clearCraftingGrid(player: Player, dropIfFull: boolean)
	local state = states[player]
	if not state then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?

	if state.carried then
		local leftover = ServerInventory.giveStack(player, state.carried)
		if leftover > 0 and dropIfFull and root then
			ServerInventory.spawnDrop(root.Position + root.CFrame.LookVector * 3, state.carried.itemId, leftover, state.carried.durability, {
				potionId = state.carried.potionId,
				metaStack = state.carried,
			})
		end
		state.carried = nil
	end

	for slot = 41, 49 do
		local st = state.slots[slot]
		if st then
			state.slots[slot] = nil
			local leftover = ServerInventory.giveStack(player, st)
			if leftover > 0 and dropIfFull and root then
				ServerInventory.spawnDrop(root.Position + root.CFrame.LookVector * 3, st.itemId, leftover, st.durability, {
					potionId = st.potionId,
					metaStack = st,
				})
			end
		end
	end
	ServerInventory.sync(player)
end

-- Safely returns items from crafting grid / cursor back into storage on keep-inventory death
-- without dropping or deleting items that do not fit.
function ServerInventory.returnCraftingToInventory(player: Player)
	local state = states[player]
	if not state then return end
	if state.carried and state.carried.count > 0 then
		local left = ServerInventory.giveStack(player, state.carried)
		if left <= 0 then
			state.carried = nil
		else
			state.carried.count = left
		end
	end
	for slot = 41, 49 do
		local st = state.slots[slot]
		if st and st.count > 0 then
			local left = ServerInventory.giveStack(player, st)
			if left <= 0 then
				state.slots[slot] = nil
			else
				st.count = left
			end
		end
	end
	ServerInventory.sync(player)
end

function ServerInventory.dropAllOnDeath(player: Player, pos: Vector3?)
	local state = states[player]
	if not state then return end
	for idx, stack in state.slots do
		if pos and stack and stack.count > 0 then
			ServerInventory.spawnDrop(pos, stack.itemId, stack.count, stack.durability, {
				potionId = stack.potionId,
				metaStack = stack,
			})
		end
		state.slots[idx] = nil
	end
	if state.carried then
		if pos and state.carried.count > 0 then
			ServerInventory.spawnDrop(pos, state.carried.itemId, state.carried.count, state.carried.durability, {
				potionId = state.carried.potionId,
				metaStack = state.carried,
			})
		end
		state.carried = nil
	end
	ServerInventory.sync(player)
end

-- Crafting grid (slots 41..44 for 2x2 or 41..49 for 3x3)
function ServerInventory.craft(player: Player, gridSize: number, craftAll: boolean)
	local state = states[player]
	if not state then return end
	local size = if gridSize == 3 then 3 else 2

	local function getGridIds(): { number }
		local ids = table.create(size * size, 0)
		for row = 0, size - 1 do
			for col = 0, size - 1 do
				local slotIdx = 41 + row * 3 + col
				local s = state.slots[slotIdx]
				ids[row * size + col + 1] = if s then s.itemId else 0
			end
		end
		return ids
	end

	local craftedTimes = 0
	local maxCrafts = if craftAll then 64 else 1
	while craftedTimes < maxCrafts do
		local result = RecipeData.match(getGridIds(), size)
		if not result then break end

		if not craftAll then
			if state.carried then
				local def = InventoryTypes.Items[result.itemId]
				local maxStack = (def and def.maxStack) or 64
				if state.carried.itemId ~= result.itemId or state.carried.count + result.count > maxStack then
					break
				end
				state.carried.count += result.count
			else
				state.carried = makeStack(result.itemId, result.count)
			end
		else
			local leftover = ServerInventory.giveItem(player, result.itemId, result.count)
			if leftover > 0 then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					ServerInventory.spawnDrop(root.Position + Vector3.new(0, 2, 0), result.itemId, leftover)
				end
			end
		end

		for row = 0, size - 1 do
			for col = 0, size - 1 do
				local slotIdx = 41 + row * 3 + col
				local s = state.slots[slotIdx]
				if s then
					s.count -= 1
					if s.count <= 0 then
						state.slots[slotIdx] = nil
					end
				end
			end
		end
		craftedTimes += 1
		local craftedDef = InventoryTypes.Items[result.itemId]
		if result.itemId == 15 then
			AchievementsService.recordProgress(player, "craft_table", 1)
		elseif craftedDef and craftedDef.toolType == "pickaxe" then
			AchievementsService.recordProgress(player, "craft_pick", 1)
		end
	end

	if craftedTimes > 0 then
		ServerInventory.sync(player)
	end
end

local function canFulfillRecipeSet(state: PlayerInvState, placement: { [number]: number }): boolean
	local reservedFromSlot: { [number]: number } = {}
	for craftSlot, reqId in placement do
		local curCraft = state.slots[craftSlot]
		local foundInvSlot: number? = nil
		for invIdx = 10, 36 do
			local st = state.slots[invIdx]
			if st and (st.count - (reservedFromSlot[invIdx] or 0)) > 0 and RecipeData.matchesItemTag(st.itemId, reqId) then
				if not curCraft or canMergeStack(curCraft, st.itemId, st.potionId) then
					local def = InventoryTypes.Items[st.itemId]
					local maxStack = (def and def.maxStack) or 64
					local curCnt = if curCraft then curCraft.count else 0
					if curCnt < maxStack then
						foundInvSlot = invIdx
						break
					end
				end
			end
		end
		if not foundInvSlot then
			for invIdx = 1, 9 do
				local st = state.slots[invIdx]
				if st and (st.count - (reservedFromSlot[invIdx] or 0)) > 0 and RecipeData.matchesItemTag(st.itemId, reqId) then
					if not curCraft or canMergeStack(curCraft, st.itemId, st.potionId) then
						local def = InventoryTypes.Items[st.itemId]
						local maxStack = (def and def.maxStack) or 64
						local curCnt = if curCraft then curCraft.count else 0
						if curCnt < maxStack then
							foundInvSlot = invIdx
							break
						end
					end
				end
			end
		end
		if not foundInvSlot then
			return false
		end
		reservedFromSlot[foundInvSlot] = (reservedFromSlot[foundInvSlot] or 0) + 1
	end
	return true
end

local function consumeOneMatchingFromStorage(state: PlayerInvState, reqId: number, curCraft: ItemStack?): ItemStack?
	local function tryTake(invIdx: number): ItemStack?
		local st = state.slots[invIdx]
		if not st or st.count <= 0 or not RecipeData.matchesItemTag(st.itemId, reqId) then
			return nil
		end
		if curCraft and not canMergeStack(curCraft, st.itemId, st.potionId) then
			return nil
		end
		local taken = makeStack(st.itemId, 1, st.durability, st.potionId)
		st.count -= 1
		if st.count <= 0 then
			state.slots[invIdx] = nil
		end
		return taken
	end
	for invIdx = 10, 36 do
		local taken = tryTake(invIdx)
		if taken then return taken end
	end
	for invIdx = 1, 9 do
		local taken = tryTake(invIdx)
		if taken then return taken end
	end
	return nil
end

function ServerInventory.moveOrSwapSlot(player: Player, fromSlot: number, toSlot: number): boolean
	local state = states[player]
	if not state then return false end
	if fromSlot ~= math.floor(fromSlot) or toSlot ~= math.floor(toSlot) then return false end
	if fromSlot < 1 or fromSlot > 50 or toSlot < 1 or toSlot > 50 or fromSlot == toSlot then return false end

	local src = state.slots[fromSlot]
	if not src or src.count <= 0 then return false end
	local dst = state.slots[toSlot]

	if toSlot >= 37 and toSlot <= 40 and not InventoryTypes.isArmorAllowedInSlot(src.itemId, toSlot) then
		return false
	end
	if dst and fromSlot >= 37 and fromSlot <= 40 and not InventoryTypes.isArmorAllowedInSlot(dst.itemId, fromSlot) then
		return false
	end

	if not dst then
		state.slots[toSlot] = src
		state.slots[fromSlot] = nil
	elseif canMergeStack(dst, src.itemId, src.potionId) then
		local def = InventoryTypes.Items[dst.itemId]
		local maxStack = (def and def.maxStack) or 64
		local space = maxStack - dst.count
		if space > 0 then
			local add = math.min(space, src.count)
			dst.count += add
			src.count -= add
			if src.count <= 0 then
				state.slots[fromSlot] = nil
			end
		else
			state.slots[toSlot] = src
			state.slots[fromSlot] = dst
		end
	else
		state.slots[toSlot] = src
		state.slots[fromSlot] = dst
	end
	ServerInventory.sync(player)
	return true
end

function ServerInventory.splitSlotToCarried(player: Player, fromSlot: number, splitCount: number): boolean
	local state = states[player]
	if not state or state.carried ~= nil then return false end
	if type(fromSlot) ~= "number" or type(splitCount) ~= "number" then return false end
	local slot = math.floor(fromSlot)
	if slot ~= fromSlot or slot < 1 or slot > 50 then return false end
	local src = state.slots[slot]
	if not src or src.count <= 0 then return false end
	local take = math.clamp(math.floor(splitCount), 1, src.count)
	state.carried = makeStack(src.itemId, take, src.durability, src.potionId)
	src.count -= take
	if src.count <= 0 then
		state.slots[slot] = nil
	end
	ServerInventory.sync(player)
	return true
end

function ServerInventory.applyRecipe(player: Player, recipeIndex: number, gridSize: number, fillMax: boolean): boolean
	local state = states[player]
	if not state then return false end
	local idx = math.floor(recipeIndex)
	local recipe = RecipeData.Recipes[idx]
	local size = if gridSize == 3 then 3 else 2
	if not recipe or not RecipeData.fitsGrid(recipe, size) then
		return false
	end

	local placement = RecipeData.getPlacementSlots(recipe, size)
	local sameRecipeInGrid = true
	local hasAnyInGrid = false
	for slot = 41, 49 do
		local st = state.slots[slot]
		local reqId = placement[slot]
		if st and st.count > 0 then
			hasAnyInGrid = true
			if not reqId or not RecipeData.matchesItemTag(st.itemId, reqId) then
				sameRecipeInGrid = false
				break
			end
		elseif reqId then
			sameRecipeInGrid = false
		end
	end

	if hasAnyInGrid and not sameRecipeInGrid then
		for slot = 41, 49 do
			local st = state.slots[slot]
			if st and st.count > 0 then
				local leftover = ServerInventory.giveItem(player, st.itemId, st.count, st.durability, st.potionId)
				if leftover > 0 then
					st.count = leftover
					ServerInventory.sync(player)
					return false
				end
				state.slots[slot] = nil
			end
		end
	end

	local maxSets = if fillMax then 64 else 1
	local placedSets = 0
	for _ = 1, maxSets do
		if not canFulfillRecipeSet(state, placement) then
			break
		end
		for craftSlot, reqId in placement do
			local curCraft = state.slots[craftSlot]
			local taken = consumeOneMatchingFromStorage(state, reqId, curCraft)
			if taken then
				if curCraft then
					curCraft.count += 1
				else
					state.slots[craftSlot] = taken
				end
			end
		end
		placedSets += 1
	end

	ServerInventory.sync(player)
	return placedSets > 0
end

function ServerInventory.handleSlotClick(player: Player, slotIndex: number, button: number, shift: boolean)
	local state = states[player]
	if not state or slotIndex < 1 or slotIndex > 50 or slotIndex ~= math.floor(slotIndex) then return end

	local cur = state.slots[slotIndex]
	local carried = state.carried

	if shift and cur then
		local def = InventoryTypes.Items[cur.itemId]
		local eqSlot = InventoryTypes.getEquipTargetSlot(cur.itemId)
		-- Quick move: armor/shield/totem -> equipment slot, equipment/craft -> storage, storage <-> hotbar
		if (slotIndex >= 37 and slotIndex <= 40) or slotIndex == McConstants.OFFHAND_SLOT then
			local left = ServerInventory.giveStack(player, cur)
			if left > 0 then
				cur.count = left
				state.slots[slotIndex] = cur
			else
				state.slots[slotIndex] = nil
			end
		elseif eqSlot and slotIndex <= 36 and not state.slots[eqSlot] then
			state.slots[eqSlot] = cur
			state.slots[slotIndex] = nil
		elseif slotIndex <= 9 or slotIndex >= 41 then
			-- Move into main 10..36
			for target = 10, 36 do
				local ts = state.slots[target]
				if not ts then
					state.slots[target] = cur
					state.slots[slotIndex] = nil
					break
				elseif canMergeStack(ts, cur.itemId, cur.potionId) and def and ts.count < def.maxStack then
					local take = math.min(cur.count, def.maxStack - ts.count)
					ts.count += take
					cur.count -= take
					if cur.count <= 0 then
						state.slots[slotIndex] = nil
						break
					end
				end
			end
		else
			-- Main 10..36 -> Hotbar 1..9
			for target = 1, 9 do
				local ts = state.slots[target]
				if not ts then
					state.slots[target] = cur
					state.slots[slotIndex] = nil
					break
				elseif canMergeStack(ts, cur.itemId, cur.potionId) and def and ts.count < def.maxStack then
					local take = math.min(cur.count, def.maxStack - ts.count)
					ts.count += take
					cur.count -= take
					if cur.count <= 0 then
						state.slots[slotIndex] = nil
						break
					end
				end
			end
		end
		ServerInventory.sync(player)
		return
	end

	-- Right click: split half or place 1
	if button == 1 then
		if not carried then
			if cur and cur.count > 0 then
				local take = math.ceil(cur.count / 2)
				local split = cloneStack(cur) :: ItemStack
				split.count = take
				state.carried = split
				cur.count -= take
				if cur.count <= 0 then
					state.slots[slotIndex] = nil
				end
			end
		else
			if slotIndex >= 37 and slotIndex <= 40 and not InventoryTypes.isArmorAllowedInSlot(carried.itemId, slotIndex) then
				return
			end
			if not cur then
				local placed = cloneStack(carried) :: ItemStack
				placed.count = 1
				state.slots[slotIndex] = placed
				carried.count -= 1
				if carried.count <= 0 then state.carried = nil end
			elseif canMergeStack(cur, carried.itemId, carried.potionId) then
				local def = InventoryTypes.Items[cur.itemId]
				if def and cur.count < def.maxStack then
					cur.count += 1
					carried.count -= 1
					if carried.count <= 0 then state.carried = nil end
				end
			end
		end
		ServerInventory.sync(player)
		return
	end

	-- Left click: pick / merge / swap
	if not carried then
		if cur then
			state.carried = cloneStack(cur)
			state.slots[slotIndex] = nil
		end
	else
		if slotIndex >= 37 and slotIndex <= 40 and not InventoryTypes.isArmorAllowedInSlot(carried.itemId, slotIndex) then
			return
		end
		if not cur then
			state.slots[slotIndex] = cloneStack(carried)
			state.carried = nil
		elseif canMergeStack(cur, carried.itemId, carried.potionId) then
			local def = InventoryTypes.Items[cur.itemId]
			local maxStack = (def and def.maxStack) or 64
			local space = maxStack - cur.count
			if space > 0 then
				local add = math.min(space, carried.count)
				cur.count += add
				carried.count -= add
				if carried.count <= 0 then state.carried = nil end
			else
				state.slots[slotIndex] = carried
				state.carried = cur
			end
		else
			state.slots[slotIndex] = carried
			state.carried = cur
		end
	end

	ServerInventory.sync(player)
end

local function isStackEligibleForQuickCraft(cur: ItemStack?, carried: ItemStack, maxStack: number): boolean
	if not cur then
		return true
	end
	if cur.durability ~= nil or carried.durability ~= nil then
		return false
	end
	return canMergeStack(cur, carried.itemId, carried.potionId) and cur.count < maxStack
end

function ServerInventory.quickCraft(player: Player, mode: number, slotIndices: { number })
	local state = states[player]
	if not state or not state.carried or state.carried.count <= 0 then return end
	if mode ~= 0 and mode ~= 1 then return end
	if type(slotIndices) ~= "table" then return end

	local carried = state.carried
	local def = InventoryTypes.Items[carried.itemId]
	local maxStack = (def and def.maxStack) or 64

	local seen: { [number]: boolean } = {}
	local validSlots: { number } = {}
	for _, rawSlot in slotIndices do
		if type(rawSlot) ~= "number" then continue end
		local slot = math.floor(rawSlot)
		if slot ~= rawSlot or slot < 1 or slot > 50 or seen[slot] then continue end
		if slot >= 37 and slot <= 40 and not InventoryTypes.isArmorAllowedInSlot(carried.itemId, slot) then
			continue
		end
		if slot >= 37 and slot <= 40 and maxStack == 1 and #validSlots >= 1 then
			continue
		end
		if isStackEligibleForQuickCraft(state.slots[slot], carried, maxStack) then
			seen[slot] = true
			table.insert(validSlots, slot)
			if #validSlots >= carried.count or #validSlots >= 50 then
				break
			end
		end
	end

	if #validSlots == 0 then return end
	local perSlot = if mode == 0 then math.max(1, math.floor(carried.count / #validSlots)) else 1

	for _, slot in validSlots do
		if carried.count <= 0 then break end
		local cur = state.slots[slot]
		local curCount = if cur then cur.count else 0
		local cap = if (slot >= 37 and slot <= 40) then 1 else maxStack
		local add = math.min(perSlot, cap - curCount, carried.count)
		if add > 0 then
			if cur then
				cur.count += add
			else
				state.slots[slot] = makeStack(carried.itemId, add, carried.durability, carried.potionId)
			end
			carried.count -= add
		end
	end

	if carried.count <= 0 then
		state.carried = nil
	end
	ServerInventory.sync(player)
end

function ServerInventory.pickupAll(player: Player)
	local state = states[player]
	if not state or not state.carried then return end
	local carried = state.carried
	if carried.count <= 0 or carried.durability ~= nil then return end
	local def = InventoryTypes.Items[carried.itemId]
	local maxStack = (def and def.maxStack) or 64
	if maxStack <= 1 or carried.count >= maxStack then return end

	local ranges = { { 1, 36 }, { 41, 50 } }
	for pass = 1, 2 do
		local partialOnly = (pass == 1)
		for _, r in ranges do
			for slot = r[1], r[2] do
				if carried.count >= maxStack then break end
				local cur = state.slots[slot]
				if cur and cur.count > 0 and cur.durability == nil and canMergeStack(cur, carried.itemId, carried.potionId) then
					if not partialOnly or cur.count < maxStack then
						local take = math.min(maxStack - carried.count, cur.count)
						if take > 0 then
							carried.count += take
							cur.count -= take
							if cur.count <= 0 then
								state.slots[slot] = nil
							end
						end
					end
				end
			end
		end
	end

	ServerInventory.sync(player)
end

function ServerInventory.quickMoveMatching(player: Player, itemId: number, potionId: string?, fromSection: string)
	local state = states[player]
	if not state then return end
	local def = InventoryTypes.Items[itemId]
	if not def then return end
	local maxStack = def.maxStack or 64

	local srcMin, srcMax, dstMin, dstMax: number
	if fromSection == "hotbar" then
		srcMin, srcMax, dstMin, dstMax = 1, 9, 10, 36
	elseif fromSection == "main" then
		srcMin, srcMax, dstMin, dstMax = 10, 36, 1, 9
	else
		return
	end

	for src = srcMin, srcMax do
		local cur = state.slots[src]
		if cur and cur.count > 0 and cur.itemId == itemId and cur.potionId == potionId then
			if cur.durability == nil then
				for dst = dstMin, dstMax do
					local ts = state.slots[dst]
					if ts and ts.durability == nil and canMergeStack(ts, cur.itemId, cur.potionId) and ts.count < maxStack then
						local add = math.min(cur.count, maxStack - ts.count)
						ts.count += add
						cur.count -= add
						if cur.count <= 0 then
							state.slots[src] = nil
							break
						end
					end
				end
			end
			if state.slots[src] then
				for dst = dstMin, dstMax do
					if not state.slots[dst] then
						state.slots[dst] = cur
						state.slots[src] = nil
						break
					end
				end
			end
		end
	end

	ServerInventory.sync(player)
end

function ServerInventory.swapSlotWithHotbar(player: Player, slotIndex: number, hotbarSlot: number)
	local state = states[player]
	if not state then return end
	if slotIndex ~= math.floor(slotIndex) or hotbarSlot ~= math.floor(hotbarSlot) then return end
	if slotIndex < 1 or slotIndex > 50 or hotbarSlot < 1 or hotbarSlot > 9 then return end
	if slotIndex == hotbarSlot then return end

	local hotItem = state.slots[hotbarSlot]
	if slotIndex >= 37 and slotIndex <= 40 then
		if hotItem and not InventoryTypes.isArmorAllowedInSlot(hotItem.itemId, slotIndex) then
			return
		end
	end

	local targetItem = state.slots[slotIndex]
	state.slots[slotIndex] = hotItem
	state.slots[hotbarSlot] = targetItem
	ServerInventory.sync(player)
end

function ServerInventory.swapOffhand(player: Player, targetSlot: number?)
	local state = states[player]
	if not state then return end
	local offSlot = McConstants.OFFHAND_SLOT
	local slot = if type(targetSlot) == "number" then math.floor(targetSlot) else state.selected
	if slot < 1 or slot > 50 or slot == offSlot then return end
	local offItem = state.slots[offSlot]
	if slot >= 37 and slot <= 40 then
		if offItem and not InventoryTypes.isArmorAllowedInSlot(offItem.itemId, slot) then
			return
		end
	end
	local cur = state.slots[slot]
	state.slots[slot] = offItem
	state.slots[offSlot] = cur
	ServerInventory.sync(player)
end

function ServerInventory.equipFromSlot(player: Player, slotIndex: number?): boolean
	local state = states[player]
	if not state then return false end
	local slot = if type(slotIndex) == "number" then math.floor(slotIndex) else state.selected
	if slot < 1 or slot > 50 then return false end

	-- Case 1: item is currently in state.slots[slot] (e.g. world right-click or direct equip)
	local cur = state.slots[slot]
	if cur and cur.count > 0 then
		local eqSlot = InventoryTypes.getEquipTargetSlot(cur.itemId)
		if eqSlot then
			if eqSlot == slot then
				local left = ServerInventory.giveItem(player, cur.itemId, cur.count, cur.durability, cur.potionId)
				state.slots[slot] = if left > 0 then makeStack(cur.itemId, left, cur.durability, cur.potionId) else nil
				ServerInventory.sync(player)
				return true
			end
			local prev = state.slots[eqSlot]
			if slot >= 37 and slot <= 40 and prev and not InventoryTypes.isArmorAllowedInSlot(prev.itemId, slot) then
				return false
			end
			state.slots[eqSlot] = cur
			state.slots[slot] = prev
			ServerInventory.sync(player)
			return true
		end
	end

	-- Case 2: mobile/UI double-tap where Tap 1 picked up the item from `slot` into `state.carried`
	local carried = state.carried
	if carried and carried.count > 0 then
		local eqSlot = InventoryTypes.getEquipTargetSlot(carried.itemId)
		if eqSlot then
			if slot == eqSlot then
				-- Double-tapped the equipped armor/offhand slot itself -> unequip to storage
				local left = ServerInventory.giveItem(player, carried.itemId, carried.count, carried.durability, carried.potionId)
				state.carried = if left > 0 then makeStack(carried.itemId, left, carried.durability, carried.potionId) else nil
				ServerInventory.sync(player)
				return true
			else
				local prev = state.slots[eqSlot]
				state.slots[eqSlot] = carried
				if not state.slots[slot] and (slot < 37 or slot > 40 or (prev and InventoryTypes.isArmorAllowedInSlot(prev.itemId, slot))) then
					state.slots[slot] = prev
					state.carried = nil
				else
					state.carried = prev
				end
				ServerInventory.sync(player)
				return true
			end
		end
	end

	return false
end

function ServerInventory.isHoldingShield(player: Player): boolean
	local state = states[player]
	if not state then return false end
	for _, slotIdx in { state.selected, McConstants.OFFHAND_SLOT } do
		local st = state.slots[slotIdx]
		local def = st and InventoryTypes.Items[st.itemId]
		if st and st.count > 0 and def and def.name == "shield" then
			return true
		end
	end
	return false
end

function ServerInventory.damageShield(player: Player, rawDamage: number)
	local state = states[player]
	if not state or rawDamage < 3 then return end
	local shieldDmg = 1 + math.floor(rawDamage)
	for _, slotIdx in { state.selected, McConstants.OFFHAND_SLOT } do
		local st = state.slots[slotIdx]
		local def = st and InventoryTypes.Items[st.itemId]
		if st and st.count > 0 and def and def.name == "shield" then
			ServerInventory.damageTool(player, slotIdx, shieldDmg)
			return
		end
	end
end

function ServerInventory.cloneStackToCarried(player: Player, slotIndex: number)
	local state = states[player]
	if not state or state.carried ~= nil then return end
	if slotIndex ~= math.floor(slotIndex) or slotIndex < 1 or slotIndex > 50 then return end
	local cur = state.slots[slotIndex]
	if not cur or cur.count <= 0 then return end
	local def = InventoryTypes.Items[cur.itemId]
	local maxStack = (def and def.maxStack) or 64
	state.carried = makeStack(cur.itemId, maxStack, cur.durability, cur.potionId)
	ServerInventory.sync(player)
end

function ServerInventory.catalogGiveToSlot(player: Player, itemId: number, count: number, targetSlot: number)
	local state = states[player]
	if not state then return end
	local def = InventoryTypes.Items[itemId]
	if not def then return end
	if targetSlot ~= math.floor(targetSlot) or (targetSlot < 1 or (targetSlot > 40 and targetSlot ~= McConstants.OFFHAND_SLOT)) then return end
	if targetSlot >= 37 and targetSlot <= 40 then
		if not InventoryTypes.isArmorAllowedInSlot(itemId, targetSlot) then
			return
		end
	end
	local maxStack = if targetSlot >= 37 and targetSlot <= 40 then 1 else (def.maxStack or 64)
	local qty = math.clamp(math.floor(count), 1, maxStack)
	local cur = state.slots[targetSlot]
	if cur and cur.itemId == itemId and cur.durability == nil and cur.potionId == nil and cur.count < maxStack and qty == 1 then
		cur.count = math.min(maxStack, cur.count + 1)
	else
		state.slots[targetSlot] = makeStack(itemId, qty)
	end
	ServerInventory.sync(player)
end

function ServerInventory.pickBlock(player: Player, itemId: number, allowCreativeSpawn: boolean)
	local state = states[player]
	if not state then return end
	local def = InventoryTypes.Items[itemId]
	if not def then return end

	for h = 1, 9 do
		local st = state.slots[h]
		if st and st.itemId == itemId and st.count > 0 then
			state.selected = h
			ServerInventory.sync(player)
			return
		end
	end

	for m = 10, 36 do
		local st = state.slots[m]
		if st and st.itemId == itemId and st.count > 0 then
			local targetHotbar = state.selected
			if state.slots[targetHotbar] ~= nil then
				for h = 1, 9 do
					if state.slots[h] == nil then
						targetHotbar = h
						break
					end
				end
			end
			local prev = state.slots[targetHotbar]
			state.slots[targetHotbar] = st
			state.slots[m] = prev
			state.selected = targetHotbar
			ServerInventory.sync(player)
			return
		end
	end

	if allowCreativeSpawn then
		local targetHotbar = state.selected
		if state.slots[targetHotbar] ~= nil then
			for h = 1, 9 do
				if state.slots[h] == nil then
					targetHotbar = h
					break
				end
			end
		end
		state.slots[targetHotbar] = makeStack(itemId, 1)
		state.selected = targetHotbar
		ServerInventory.sync(player)
	end
end

-- Physics, spinning + pickup loop for Drops folder
local function stepDropPhysics(item: BasePart, phys: DropPhysics, age: number, stepDt: number)
	local params, hasWorld = getWorldRayParams()
	local pos = item.Position

	if not phys.grounded then
		if not hasWorld then
			phys.grounded = true
			phys.baseY = pos.Y
			item:SetAttribute("BaseY", pos.Y)
			return
		end

		local vx = phys.vel.X
		local vy = math.max(phys.vel.Y - DROP_GRAVITY * stepDt, -64)
		local vz = phys.vel.Z

		-- Separate horizontal (XZ) sweep from vertical (Y) sweep so hitting a wall never arrests vertical gravity
		local nextX, nextZ = pos.X, pos.Z
		local horizMove = Vector3.new(vx * stepDt, 0, vz * stepDt)
		local horizDist = horizMove.Magnitude
		if horizDist > 0.0005 then
			local hHit = workspace:Raycast(pos, horizMove.Unit * (horizDist + DROP_HALF_SIZE), params)
			if hHit and math.abs(hHit.Normal.Y) <= 0.5 then
				local hNorm = Vector3.new(hHit.Normal.X, 0, hHit.Normal.Z)
				if hNorm.Magnitude > 0.01 then
					hNorm = hNorm.Unit
					local vn = vx * hNorm.X + vz * hNorm.Z
					if vn < 0 then
						vx -= hNorm.X * vn
						vz -= hNorm.Z * vn
					end
					vx *= 0.35
					vz *= 0.35
					local safePos = hHit.Position + hNorm * (DROP_HALF_SIZE + 0.03)
					nextX = safePos.X
					nextZ = safePos.Z
				else
					nextX += horizMove.X
					nextZ += horizMove.Z
				end
			else
				nextX += horizMove.X
				nextZ += horizMove.Z
			end
		end

		local nextY = pos.Y + vy * stepDt
		local dy = nextY - pos.Y
		if dy <= 0 then
			local vHit = workspace:Raycast(Vector3.new(nextX, pos.Y, nextZ), Vector3.new(0, dy - DROP_HALF_SIZE, 0), params)
			if vHit and vHit.Normal.Y > 0.5 then
				nextY = vHit.Position.Y + DROP_HALF_SIZE
				phys.grounded = true
				phys.vel = Vector3.zero
				phys.baseY = nextY
				item:SetAttribute("BaseY", nextY)
			else
				phys.vel = Vector3.new(vx, vy, vz)
			end
		else
			local cHit = workspace:Raycast(Vector3.new(nextX, pos.Y, nextZ), Vector3.new(0, dy + DROP_HALF_SIZE, 0), params)
			if cHit and cHit.Normal.Y < -0.5 then
				nextY = cHit.Position.Y - DROP_HALF_SIZE
				vy = 0
			end
			phys.vel = Vector3.new(vx, vy, vz)
		end

		local nextPos = Vector3.new(nextX, nextY, nextZ)
		if nextPos.Y < -64 then
			dropPhysics[item] = nil
			item:Destroy()
			return
		end
		item.CFrame = CFrame.new(nextPos) * CFrame.Angles(0, age * 2, 0)
	else
		-- Wake up if support block underneath was mined (Minecraft ItemEntity behavior)
		local bucket = math.floor(age * 4)
		if hasWorld and bucket ~= phys.lastFloorCheckBucket then
			phys.lastFloorCheckBucket = bucket
			local floorHit = workspace:Raycast(
				Vector3.new(pos.X, phys.baseY, pos.Z),
				Vector3.new(0, -(DROP_HALF_SIZE + 0.35), 0),
				params
			)
			if not floorHit then
				phys.grounded = false
				phys.vel = Vector3.new(0, -1, 0)
				item.CFrame = CFrame.new(pos.X, phys.baseY, pos.Z) * CFrame.Angles(0, age * 2, 0)
				return
			end
		end
		local bob = math.sin(age * 3) * 0.15
		item.CFrame = CFrame.new(pos.X, phys.baseY + bob, pos.Z) * CFrame.Angles(0, age * 2, 0)
	end
end

function ServerInventory.step(dt: number)
	local now = os.clock()
	local stepDt = math.min(dt, 0.05)
	for _, item in dropsFolder:GetChildren() do
		if not item:IsA("BasePart") then continue end
		local spawnTime = tonumber(item:GetAttribute("SpawnTime")) or 0
		local age = now - spawnTime
		if age > 120 then
			dropPhysics[item] = nil
			item:Destroy()
			continue
		end

		local phys = dropPhysics[item]
		if phys then
			stepDropPhysics(item, phys, age, stepDt)
			if not item.Parent then continue end
		else
			local baseY = tonumber(item:GetAttribute("BaseY")) or item.Position.Y
			local bob = math.sin(age * 3) * 0.15
			item.CFrame = CFrame.new(item.Position.X, baseY + bob, item.Position.Z) * CFrame.Angles(0, age * 2, 0)
		end

		local defaultDelay = tonumber(item:GetAttribute("DefaultDelay")) or DEFAULT_PICKUP_DELAY
		if age < defaultDelay then continue end
		local throwerId = tonumber(item:GetAttribute("ThrowerUserId")) or 0
		local throwerDelay = tonumber(item:GetAttribute("ThrowerDelay")) or THROWER_PICKUP_DELAY

		for _, player in Players:GetPlayers() do
			if throwerId ~= 0 and player.UserId == throwerId and age < throwerDelay then
				continue
			end
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if root and hum and hum.Health > 0 and (root.Position - item.Position).Magnitude <= PICKUP_RADIUS then
				local kind = item:GetAttribute("DropKind")
				if kind == "XP" then
					local xpAmt = tonumber(item:GetAttribute("XpAmount")) or 1
					xpAmt = ServerInventory.applyMendingXp(player, xpAmt)
					if xpAmt > 0 and xpCollector then
						xpCollector(player, xpAmt)
					end
					item:Destroy()
					break
				elseif kind == "Item" then
					local id = tonumber(item:GetAttribute("ItemId")) or 0
					local count = tonumber(item:GetAttribute("Count")) or 0
					local dur = item:GetAttribute("Durability")
					local pot = item:GetAttribute("PotionId")
					local metaJson = item:GetAttribute("ItemMetaJson")
					local left = count
					if type(metaJson) == "string" and metaJson ~= "" then
						local ok, parsed = pcall(function()
							return HttpService:JSONDecode(metaJson)
						end)
						if ok and type(parsed) == "table" then
							local fullStack = parsed :: ItemStack
							fullStack.itemId = id
							fullStack.count = count
							if type(dur) == "number" then fullStack.durability = dur end
							if type(pot) == "string" then fullStack.potionId = pot end
							left = ServerInventory.giveStack(player, fullStack)
						else
							left = ServerInventory.giveItem(player, id, count, if type(dur) == "number" then dur else nil, if type(pot) == "string" then pot else nil)
						end
					else
						left = ServerInventory.giveItem(
							player,
							id,
							count,
							if type(dur) == "number" then dur else nil,
							if type(pot) == "string" then pot else nil
						)
					end
					if left <= 0 then
						dropPhysics[item] = nil
						item:Destroy()
						break
					else
						item:SetAttribute("Count", left)
					end
				end
			end
		end
	end
end

return ServerInventory
