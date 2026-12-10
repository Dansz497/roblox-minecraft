--!strict
-- Client mirror of authoritative ServerInventory + UI modal state coordination.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local RecipeData = require(ReplicatedStorage.Shared.data.RecipeData)

export type ItemStack = InventoryTypes.ItemStack
export type FurnaceSnapshot = {
	key: string,
	input: ItemStack?,
	fuel: ItemStack?,
	output: ItemStack?,
	burnTime: number,
	burnTotal: number,
	cookTime: number,
	cookTotal: number,
}
export type ChestSnapshot = {
	key: string,
	slots: { [string]: ItemStack? },
}
export type BeaconSnapshot = {
	key: string,
	bx: number,
	by: number,
	bz: number,
	levels: number,
	beamActive: boolean,
	primary: string?,
	secondary: string?,
	payment: ItemStack?,
}

local InventoryState = {}

local slots: { [number]: ItemStack? } = {}
local carried: ItemStack? = nil
local selectedSlot = 1
local menuOpen = false
local frontMenuOpen = true
local pauseMenuOpen = false
local playerMenuOpen = false
local tradeWindowOpen = false
local loadingOpen = false
local activeFurnace: FurnaceSnapshot? = nil
local activeChest: ChestSnapshot? = nil
local activeBeacon: BeaconSnapshot? = nil
local activeWorkstation: any = nil
local activeWorkstationMode: string? = nil

local WORKSTATION_MODES: { [string]: boolean } = {
	Anvil = true,
	Enchanting = true,
	Brewing = true,
	Smithing = true,
	Stonecutter = true,
	Grindstone = true,
	Loom = true,
	Cartography = true,
	Merchant = true,
	Lectern = true,
}

local onSlotChanged = Instance.new("BindableEvent")
local onSelectedSlotChanged = Instance.new("BindableEvent")
local onCarriedChanged = Instance.new("BindableEvent")
local onOpenContainer = Instance.new("BindableEvent")
local onMenuStateChanged = Instance.new("BindableEvent")
local onPauseToggleRequest = Instance.new("BindableEvent")
local onWorldMenuRequest = Instance.new("BindableEvent")
local onOpenPlayerMenu = Instance.new("BindableEvent")
local onInventoryToggleRequest = Instance.new("BindableEvent")
local onTouchMineChanged = Instance.new("BindableEvent")
local onTouchUseChanged = Instance.new("BindableEvent")
local onDropSelectedRequest = Instance.new("BindableEvent")
local onTouchCrouchChanged = Instance.new("BindableEvent")
local onTouchJumpChanged = Instance.new("BindableEvent")
local onTouchSprintChanged = Instance.new("BindableEvent")
local touchCrouching = false
local touchJumping = false
local touchSprinting = false
local touchMoveVector = Vector2.zero

InventoryState.OnSlotChanged = onSlotChanged.Event
InventoryState.OnSelectedSlotChanged = onSelectedSlotChanged.Event
InventoryState.OnCarriedChanged = onCarriedChanged.Event
InventoryState.OnOpenContainer = onOpenContainer.Event
InventoryState.OnMenuStateChanged = onMenuStateChanged.Event
InventoryState.OnPauseToggleRequest = onPauseToggleRequest.Event
InventoryState.OnWorldMenuRequest = onWorldMenuRequest.Event
InventoryState.OnOpenPlayerMenu = onOpenPlayerMenu.Event
InventoryState.OnInventoryToggleRequest = onInventoryToggleRequest.Event
InventoryState.OnTouchMineChanged = onTouchMineChanged.Event
InventoryState.OnTouchUseChanged = onTouchUseChanged.Event
InventoryState.OnDropSelectedRequest = onDropSelectedRequest.Event
InventoryState.OnTouchCrouchChanged = onTouchCrouchChanged.Event
InventoryState.OnTouchJumpChanged = onTouchJumpChanged.Event
InventoryState.OnTouchSprintChanged = onTouchSprintChanged.Event

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local invSync = remotes:WaitForChild("InventorySync") :: RemoteEvent
local invAction = remotes:WaitForChild("InventoryAction") :: RemoteEvent
local openContainer = remotes:WaitForChild("OpenContainer") :: RemoteEvent

invSync.OnClientEvent:Connect(function(payload: { [string]: ItemStack }, newCarried: ItemStack?, newSelected: number)
	local updated: { [number]: boolean } = {}
	for i = 1, 50 do
		local stack = payload[tostring(i)]
		local prev = slots[i]
		local same = (prev == nil and stack == nil)
			or (
				prev ~= nil
				and stack ~= nil
				and prev.itemId == stack.itemId
				and prev.count == stack.count
				and prev.durability == stack.durability
				and prev.potionId == stack.potionId
			)
		if not same then
			slots[i] = stack
			updated[i] = true
		end
	end
	for i in updated do
		onSlotChanged:Fire(i, slots[i])
	end

	carried = newCarried
	onCarriedChanged:Fire(carried)

	if newSelected and newSelected >= 1 and newSelected <= InventoryTypes.HOTBAR_SIZE and selectedSlot ~= newSelected then
		selectedSlot = newSelected
		onSelectedSlotChanged:Fire(selectedSlot)
	end
end)

openContainer.OnClientEvent:Connect(function(kind: string, _key: string?, state: any)
	if kind == "Furnace" then
		activeFurnace = state
	elseif kind == "Chest" then
		activeChest = state
	elseif kind == "Beacon" then
		activeBeacon = state
	elseif WORKSTATION_MODES[kind] then
		activeWorkstationMode = kind
		activeWorkstation = state
	elseif kind == "None" then
		activeFurnace = nil
		activeChest = nil
		activeBeacon = nil
		activeWorkstation = nil
		activeWorkstationMode = nil
	end
	onOpenContainer:Fire(kind, state)
end)

function InventoryState.getSlot(index: number): ItemStack?
	return slots[index]
end

function InventoryState.getAllSlots(): { [number]: ItemStack? }
	return slots
end

function InventoryState.getCarried(): ItemStack?
	return carried
end

function InventoryState.getFurnace(): FurnaceSnapshot?
	return activeFurnace
end

function InventoryState.getChest(): ChestSnapshot?
	return activeChest
end

function InventoryState.isFrontMenuOpen(): boolean
	return frontMenuOpen
end

function InventoryState.setFrontMenuOpen(open: boolean)
	if frontMenuOpen ~= open then
		frontMenuOpen = open
		onMenuStateChanged:Fire(InventoryState.isMenuOpen())
	end
end

function InventoryState.isPauseMenuOpen(): boolean
	return pauseMenuOpen
end

function InventoryState.setPauseMenuOpen(open: boolean)
	if pauseMenuOpen ~= open then
		pauseMenuOpen = open
		onMenuStateChanged:Fire(InventoryState.isMenuOpen())
	end
end

function InventoryState.requestPauseToggle()
	onPauseToggleRequest:Fire()
end

function InventoryState.requestWorldMenu()
	onWorldMenuRequest:Fire()
end

function InventoryState.requestToggleInventory()
	onInventoryToggleRequest:Fire()
end

function InventoryState.setTouchMineActive(active: boolean)
	onTouchMineChanged:Fire(active)
end

function InventoryState.setTouchUseActive(active: boolean, released: boolean?)
	onTouchUseChanged:Fire(active, released == true)
end

function InventoryState.requestDropSelected()
	onDropSelectedRequest:Fire()
end

function InventoryState.setTouchCrouch(active: boolean)
	if touchCrouching ~= active then
		touchCrouching = active
		onTouchCrouchChanged:Fire(active)
	end
end

function InventoryState.isTouchCrouching(): boolean
	return touchCrouching
end

function InventoryState.setTouchJumpActive(active: boolean)
	if touchJumping ~= active then
		touchJumping = active
		onTouchJumpChanged:Fire(active)
	end
end

function InventoryState.isTouchJumping(): boolean
	return touchJumping
end

function InventoryState.setTouchSprint(active: boolean)
	if touchSprinting ~= active then
		touchSprinting = active
		onTouchSprintChanged:Fire(active)
	end
end

function InventoryState.isTouchSprinting(): boolean
	return touchSprinting
end

function InventoryState.setTouchMoveVector(vec: Vector2)
	if vec.Magnitude > 1 then
		touchMoveVector = vec.Unit
	else
		touchMoveVector = vec
	end
end

function InventoryState.getTouchMoveVector(): Vector2
	return touchMoveVector
end

function InventoryState.openPlayerMenu(targetUserId: number)
	if type(targetUserId) == "number" and targetUserId ~= 0 then
		onOpenPlayerMenu:Fire(math.floor(targetUserId))
	end
end

function InventoryState.setPlayerMenuOpen(open: boolean)
	if playerMenuOpen ~= open then
		playerMenuOpen = open
		onMenuStateChanged:Fire(InventoryState.isMenuOpen())
	end
end

function InventoryState.setTradeWindowOpen(open: boolean)
	if tradeWindowOpen ~= open then
		tradeWindowOpen = open
		onMenuStateChanged:Fire(InventoryState.isMenuOpen())
	end
end

function InventoryState.isPlayerInteractOpen(): boolean
	return playerMenuOpen or tradeWindowOpen
end

function InventoryState.setLoadingOpen(open: boolean)
	if loadingOpen ~= open then
		loadingOpen = open
		onMenuStateChanged:Fire(InventoryState.isMenuOpen())
	end
end

function InventoryState.isLoadingOpen(): boolean
	return loadingOpen
end

function InventoryState.isMenuOpen(): boolean
	return menuOpen or frontMenuOpen or pauseMenuOpen or playerMenuOpen or tradeWindowOpen or loadingOpen
end

function InventoryState.setMenuOpen(open: boolean)
	if menuOpen ~= open then
		menuOpen = open
		onMenuStateChanged:Fire(InventoryState.isMenuOpen())
	end
end

function InventoryState.getSelectedSlotIndex(): number
	return selectedSlot
end

function InventoryState.getSelectedItem(): ItemStack?
	return slots[selectedSlot]
end

function InventoryState.getOffhandItem(): ItemStack?
	return slots[InventoryTypes.OFFHAND_SLOT]
end

function InventoryState.hasItem(itemId: number): boolean
	for _, stack in slots do
		if stack and stack.itemId == itemId and stack.count > 0 then
			return true
		end
	end
	return false
end

function InventoryState.setSelectedSlot(index: number)
	if index < 1 or index > InventoryTypes.HOTBAR_SIZE then return end
	if selectedSlot ~= index then
		selectedSlot = index
		onSelectedSlotChanged:Fire(selectedSlot)
	end
	invAction:FireServer("Select", index)
end

function InventoryState.cycleSelectedSlot(delta: number)
	local newIndex = selectedSlot + delta
	if newIndex > InventoryTypes.HOTBAR_SIZE then
		newIndex = 1
	elseif newIndex < 1 then
		newIndex = InventoryTypes.HOTBAR_SIZE
	end
	InventoryState.setSelectedSlot(newIndex)
end

function InventoryState.clickSlot(slotIndex: number, button: number, shift: boolean)
	invAction:FireServer("Click", slotIndex, button, shift)
end

function InventoryState.moveOrSwapSlot(fromSlot: number, toSlot: number)
	invAction:FireServer("MoveSlot", fromSlot, toSlot)
end

function InventoryState.splitSlotToCarried(fromSlot: number, splitCount: number)
	invAction:FireServer("SplitSlot", fromSlot, splitCount)
end

function InventoryState.applyRecipe(recipeIndex: number, gridSize: number, fillMax: boolean?)
	invAction:FireServer("ApplyRecipe", recipeIndex, gridSize, fillMax == true)
end

function InventoryState.craft(gridSize: number, craftAll: boolean)
	invAction:FireServer("Craft", gridSize, craftAll)
end

function InventoryState.clickFurnace(key: string, slotKind: string, button: number)
	invAction:FireServer("FurnaceClick", key, slotKind, button)
end

function InventoryState.clickChest(key: string, slotIndex: number, button: number, shift: boolean)
	invAction:FireServer("ChestClick", key, slotIndex, button, shift)
end

function InventoryState.getBeacon(): BeaconSnapshot?
	return activeBeacon
end

function InventoryState.clickBeaconPayment(key: string, button: number, shift: boolean)
	invAction:FireServer("BeaconClick", key, button, shift)
end

function InventoryState.shiftMoveToBeacon(key: string, invSlot: number)
	invAction:FireServer("BeaconShiftFromInv", key, invSlot)
end

function InventoryState.confirmBeaconPowers(key: string, primary: string?, secondary: string?)
	invAction:FireServer("BeaconConfirm", key, primary, secondary)
end

function InventoryState.getWorkstation(): (string?, any)
	return activeWorkstationMode, activeWorkstation
end

function InventoryState.sendWorkstationAction(action: string, ...: any)
	invAction:FireServer(action, ...)
end

function InventoryState.closeContainer()
	activeFurnace = nil
	activeChest = nil
	activeBeacon = nil
	activeWorkstation = nil
	activeWorkstationMode = nil
	invAction:FireServer("Close")
end

function InventoryState.dropSlot(slotIndex: number, dropSpec: boolean | number, aimDir: Vector3?)
	invAction:FireServer("Drop", slotIndex, dropSpec, aimDir)
end

function InventoryState.dropCarried(singleOnly: boolean, aimDir: Vector3?)
	invAction:FireServer("DropCarried", singleOnly, aimDir)
end

function InventoryState.dropSelected(dropAll: boolean, aimDir: Vector3?)
	invAction:FireServer("Drop", selectedSlot, dropAll, aimDir)
end

function InventoryState.eatHeld(useOffhand: boolean?)
	invAction:FireServer("Eat", useOffhand == true)
end

function InventoryState.swapOffhand(targetSlot: number?)
	invAction:FireServer("SwapOffhand", targetSlot)
end

function InventoryState.equipFromSlot(slotIndex: number?)
	invAction:FireServer("EquipSlot", slotIndex)
end

function InventoryState.useSpawnEgg(surfacePos: Vector3, normalY: number?, spawnerCoords: Vector3?)
	invAction:FireServer("SpawnEgg", surfacePos, normalY or 1, spawnerCoords)
end

function InventoryState.catalogGive(itemId: number, count: number?)
	invAction:FireServer("CatalogGive", itemId, count or 1)
end

function InventoryState.toggleCreative(enabled: boolean?)
	invAction:FireServer("ToggleCreative", enabled)
end

function InventoryState.cycleHeldPotion()
	invAction:FireServer("CyclePotion")
end

function InventoryState.quickCraft(mode: number, containerKind: string?, containerKey: string?, targets: { { kind: string, key: number | string } })
	invAction:FireServer("QuickCraft", {
		mode = mode,
		containerKind = containerKind,
		containerKey = containerKey,
		targets = targets,
	})
end

function InventoryState.pickupAll(containerKind: string?, containerKey: string?)
	invAction:FireServer("PickupAll", containerKind, containerKey)
end

function InventoryState.quickMoveMatching(itemId: number, potionId: string?, section: string, containerKey: string?)
	invAction:FireServer("QuickMoveAll", {
		itemId = itemId,
		potionId = potionId,
		section = section,
		containerKey = containerKey,
	})
end

function InventoryState.swapWithHotbar(hotbarSlot: number, targetKind: string, targetSlot: number | string, containerKind: string?, containerKey: string?)
	invAction:FireServer("HotbarSwap", hotbarSlot, {
		kind = targetKind,
		slot = targetSlot,
		containerKind = containerKind,
		containerKey = containerKey,
	})
end

function InventoryState.dropChestSlot(cKey: string, slotIndex: number, dropAll: boolean, aimDir: Vector3?)
	invAction:FireServer("DropChest", cKey, slotIndex, { dropAll = dropAll, aimDir = aimDir })
end

function InventoryState.middleCloneSlot(slotIndex: number)
	invAction:FireServer("MiddleClone", slotIndex)
end

function InventoryState.splitContainerSlotToCarried(containerKind: string, containerKey: string, slotKey: number | string, splitCount: number)
	invAction:FireServer("SplitContainerSlot", {
		containerKind = containerKind,
		containerKey = containerKey,
		slotKey = slotKey,
		splitCount = splitCount,
	})
end

function InventoryState.moveOrSwapContainerSlots(
	containerKind: string,
	containerKey: string,
	fromKind: string,
	fromKey: number | string,
	toKind: string,
	toKey: number | string
)
	invAction:FireServer("MoveContainerSlot", {
		containerKind = containerKind,
		containerKey = containerKey,
		fromKind = fromKind,
		fromKey = fromKey,
		toKind = toKind,
		toKey = toKey,
	})
end

function InventoryState.catalogGiveToSlot(itemId: number, count: number, targetSlot: number)
	invAction:FireServer("CatalogGiveSlot", itemId, count, targetSlot)
end

function InventoryState.pickBlock(itemId: number)
	for h = 1, InventoryTypes.HOTBAR_SIZE do
		local st = slots[h]
		if st and st.itemId == itemId and st.count > 0 then
			if selectedSlot ~= h then
				selectedSlot = h
				onSelectedSlotChanged:Fire(selectedSlot)
			end
			break
		end
	end
	invAction:FireServer("PickBlock", itemId)
end

function InventoryState.getCraftPreview(gridSize: number): RecipeData.RecipeOutput?
	local ids = table.create(gridSize * gridSize, 0)
	for row = 0, gridSize - 1 do
		for col = 0, gridSize - 1 do
			local st = slots[41 + row * 3 + col]
			ids[row * gridSize + col + 1] = if st then st.itemId else 0
		end
	end
	return RecipeData.match(ids, gridSize)
end

return InventoryState
