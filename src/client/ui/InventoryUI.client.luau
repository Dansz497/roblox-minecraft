--!strict
-- Minecraft-styled pixel UI: Player Inventory (armor + 2x2 craft), 3x3 Crafting Table,
-- Furnace, hover tooltips, carried cursor stack, and Death Screen.
-- Uses identical Window.calculateScale pixel sizing and palette as HUD.client.luau.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local PotionData = require(ReplicatedStorage.Shared.data.PotionData)
local RecipeData = require(ReplicatedStorage.Shared.data.RecipeData)
local HudSprites = require(script.Parent.Parent.ui.HudSprites)
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)
local ArmorVisuals = require(script.Parent.Parent.effects.ArmorVisuals)
local ClientSettings = require(script.Parent.Parent.state.ClientSettings)
local InventoryState = require(script.Parent.Parent.state.InventoryState)
local LoadingState = require(script.Parent.Parent.state.LoadingState)
local BeaconUI = require(script.Parent.BeaconUI)
local RecipeBookUI = require(script.Parent.RecipeBookUI)
local ResponsiveUI = require(script.Parent.ResponsiveUI)
local SlotGestureController = require(script.Parent.SlotGestureController)
local WorkstationUI = require(script.Parent.WorkstationUI)

ArmorVisuals.initWorldSync()

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local respawnRemote = remotes:WaitForChild("RespawnRequest") :: RemoteEvent

local rgb = Color3.fromRGB
local box = HudSprites.box
local FONT = Enum.Font.Arcade

local uiScaleVal = 1
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MinecraftContainerUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 10
screenGui.Parent = player:WaitForChild("PlayerGui")

local root = Instance.new("Frame")
root.BackgroundTransparency = 1
root.Parent = screenGui
local uiScale = Instance.new("UIScale")
uiScale.Parent = root

local recipeBookOpen = false
local ghostSlots: { [number]: number } = {}
local WS_MODES: { [string]: boolean } = {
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
local currentMode: string = "None"
local anchorCenter: Frame? = nil

local function isTouchscreenUi(): boolean
	return ClientSettings.isTouchscreenActive(ResponsiveUI.isTouchPrimary())
end

local function rescale()
	local vx, vy, topSafe = ResponsiveUI.getViewport()
	local compact = vx < 820 or vy < 520 or ResponsiveUI.isTouchEnabled()
	local needW = if currentMode == "Merchant" then 280 elseif currentMode == "Beacon" then 234 elseif recipeBookOpen then 358 else 182
	local needH = if currentMode == "Beacon" then 222 else 166
	local fit = math.min((vx - 10) / needW, (vy - topSafe - 8) / needH)
	local s = 1
	if compact then
		s = math.clamp(math.floor(fit * 20) / 20, 0.95, 3)
	else
		while vx / (s + 1) >= 320 and vy / (s + 1) >= 240 do
			s += 1
		end
		if recipeBookOpen then
			s = math.max(1, math.min(s, math.floor(fit)))
		end
	end
	uiScaleVal = s
	uiScale.Scale = s
	root.Size = UDim2.fromOffset(math.floor(vx / s), math.floor(vy / s))
	if anchorCenter then
		anchorCenter.Position = UDim2.new(0.5, 0, 0.5, math.floor(topSafe / (2 * s)))
	end
end
ResponsiveUI.watchViewport(function()
	rescale()
end)

local function text(parent: GuiObject, x: number, y: number, w: number, h: number, str: string, color: Color3, size: number?, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	l.Font = FONT
	l.TextSize = size or 8
	l.TextColor3 = color
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.Text = str
	l.Parent = parent
	return l
end

-- Classic Minecraft #C6C6C6 container panel with black rim + #FFF/#555 3D bevels
local function mcPanel(parent: GuiObject, x: number, y: number, w: number, h: number, bgColor: Color3?): Frame
	local outer = box(parent, x, y, w, h, rgb(0, 0, 0))
	local top = box(outer, 1, 1, w - 3, 2, rgb(255, 255, 255))
	local left = box(outer, 1, 1, 2, h - 3, rgb(255, 255, 255))
	local bot = box(outer, 2, h - 3, w - 3, 2, rgb(85, 85, 85))
	local right = box(outer, w - 3, 2, 2, h - 3, rgb(85, 85, 85))
	local body = box(outer, 3, 3, w - 6, h - 6, bgColor or rgb(198, 198, 198))
	body.Name = "Body"
	top.ZIndex, left.ZIndex, bot.ZIndex, right.ZIndex, body.ZIndex = 2, 2, 2, 2, 1
	return outer
end

export type TooltipInfo = BeaconUI.TooltipInfo
local hoverProvider: (() -> TooltipInfo?)? = nil

type InteractiveSlot = {
	frame: Frame,
	btn: TextButton,
	hl: Frame,
	view: HudSprites.SlotDisplay,
	emptyIcon: ImageLabel?,
	ghostHolder: Frame,
	ghostView: HudSprites.SlotDisplay,
	setHover: (fn: (() -> TooltipInfo?)?) -> (),
}

local function mcSlot(parent: GuiObject, x: number, y: number, size: number, emptyIconKey: string?, onClick: (button: number) -> ()): InteractiveSlot
	local frame = box(parent, x, y, size, size, rgb(139, 139, 139))
	frame.BackgroundTransparency = 1
	frame.ZIndex = 3
	local slotBg = Instance.new("ImageLabel")
	slotBg.BorderSizePixel = 0
	slotBg.BackgroundTransparency = 1
	slotBg.Size = UDim2.fromScale(1, 1)
	slotBg.ZIndex = 1
	slotBg.Parent = frame
	if not McTexturePack.applyGuiSprite(slotBg, "slot") then
		frame.BackgroundTransparency = 0
	end

	local off = math.floor((size - 16) / 2)
	local emptyIcon: ImageLabel? = nil
	if emptyIconKey then
		local iconImg = Instance.new("ImageLabel")
		iconImg.Name = "EmptySlotIcon"
		iconImg.BorderSizePixel = 0
		iconImg.BackgroundTransparency = 1
		iconImg.Position = UDim2.fromOffset(off, off)
		iconImg.Size = UDim2.fromOffset(16, 16)
		iconImg.ZIndex = 2
		iconImg.Parent = frame
		McTexturePack.applyGuiSprite(iconImg, emptyIconKey)
		emptyIcon = iconImg
	end

	local ghostHolder = box(frame, off, off, 16, 16, rgb(255, 110, 110))
	ghostHolder.BackgroundTransparency = 0.68
	ghostHolder.ZIndex = 2
	ghostHolder.Visible = false
	local ghostView = HudSprites.createSlotContent(ghostHolder, 2)

	local contentHolder = box(frame, off, off, 16, 16, rgb(0, 0, 0))
	contentHolder.BackgroundTransparency = 1
	contentHolder.ZIndex = 3
	local view = HudSprites.createSlotContent(contentHolder, 4)

	local hl = box(frame, 1, 1, size - 2, size - 2, rgb(255, 255, 255))
	hl.BackgroundTransparency = 0.55
	hl.ZIndex = 10
	hl.Visible = false

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.ZIndex = 11
	btn.Parent = frame

	local localHoverFn: (() -> TooltipInfo?)? = nil
	btn.MouseEnter:Connect(function()
		hl.Visible = true
		hoverProvider = localHoverFn
	end)
	btn.MouseLeave:Connect(function()
		hl.Visible = false
		if hoverProvider == localHoverFn then
			hoverProvider = nil
		end
	end)
	btn.Activated:Connect(function(inputObj: InputObject)
		if not isTouchscreenUi() then
			return
		end
		if inputObj and (inputObj.UserInputType == Enum.UserInputType.Touch or inputObj.UserInputType == Enum.UserInputType.MouseButton1) then
			return
		end
		onClick(0)
	end)
	btn.MouseButton2Click:Connect(function()
		if not isTouchscreenUi() then
			return
		end
		onClick(1)
	end)

	return {
		frame = frame,
		btn = btn,
		hl = hl,
		view = view,
		emptyIcon = emptyIcon,
		ghostHolder = ghostHolder,
		ghostView = ghostView,
		setHover = function(fn)
			localHoverFn = fn
		end,
	}
end

-- Dim backdrop
local backdrop = box(root, 0, 0, 0, 0, rgb(0, 0, 0))
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundTransparency = 0.45
backdrop.Visible = false

local modalGate = Instance.new("TextButton")
modalGate.Size = UDim2.fromScale(1, 1)
modalGate.BackgroundTransparency = 1
modalGate.AutoButtonColor = false
modalGate.Selectable = false
modalGate.Text = ""
modalGate.Modal = false
modalGate.ZIndex = 0
modalGate.Parent = backdrop

anchorCenter = box(backdrop, 0, 0, 0, 0, rgb(0, 0, 0))
assert(anchorCenter)
anchorCenter.BackgroundTransparency = 1
anchorCenter.Position = UDim2.fromScale(0.5, 0.5)
anchorCenter.ZIndex = 1

local window = mcPanel(anchorCenter, -88, -83, 176, 166)
window.ZIndex = 2

local closeWinFrame = mcPanel(window, 161, 3, 12, 12, rgb(172, 62, 62))
closeWinFrame.ZIndex = 12
local closeWinLbl = text(closeWinFrame, 0, 2, 12, 9, "X", rgb(255, 255, 255), 7, Enum.TextXAlignment.Center)
closeWinLbl.ZIndex = 13
local closeWinBtn = Instance.new("TextButton")
closeWinBtn.Size = UDim2.fromScale(1, 1)
closeWinBtn.BackgroundTransparency = 1
closeWinBtn.Text = ""
closeWinBtn.ZIndex = 14
closeWinBtn.Parent = closeWinFrame

---------------------------------------------------------
-- Recipe Book Drawer + Touch Gestures + Drop Outside
---------------------------------------------------------
local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local uiSlots: { [number]: InteractiveSlot } = {}
local craft3Slots: { [number]: InteractiveSlot } = {}
local beaconUI: BeaconUI.BeaconUIHandle = nil :: any
local workstationUI: WorkstationUI.WorkstationUIHandle = nil :: any

local function refreshGhostSlots()
	for idx = 41, 49 do
		local ghostId = ghostSlots[idx]
		local st = InventoryState.getSlot(idx)
		local showGhost = ghostId ~= nil and st == nil
		if uiSlots[idx] then
			uiSlots[idx].ghostHolder.Visible = showGhost
			if showGhost and ghostId then
				HudSprites.updateSlotContent(uiSlots[idx].ghostView, ghostId, 1, nil, InventoryTypes.Items)
			end
		end
		if craft3Slots[idx] then
			craft3Slots[idx].ghostHolder.Visible = showGhost
			if showGhost and ghostId then
				HudSprites.updateSlotContent(craft3Slots[idx].ghostView, ghostId, 1, nil, InventoryTypes.Items)
			end
		end
	end
end

local function clearGhostSlots()
	if next(ghostSlots) ~= nil then
		ghostSlots = {}
		refreshGhostSlots()
	end
end

local function getDropAimDir(): Vector3?
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.LookVector else nil
end

local isCursorOutsidePanels: (tapPos: Vector2?, fromInput: boolean) -> boolean
local recipeBookButtons: { { holder: Frame, img: ImageLabel, fallback: Frame } } = {}

local findSlotTargetAt: (pos: Vector2, fromInput: boolean) -> SlotGestureController.SlotTarget?

local recipeBook = RecipeBookUI.create(assert(anchorCenter), {
	player = player,
	createMcPanel = mcPanel,
	createText = text,
	getGridSize = function(): number
		return if currentMode == "Crafting" then 3 else 2
	end,
	isFurnaceMode = function(): boolean
		return currentMode == "Furnace"
	end,
	getUiScale = function(): number
		return uiScaleVal
	end,
	onHoverChanged = function(provider)
		hoverProvider = provider
	end,
	onRecipeSelected = function(recipeIndex: number, recipe: RecipeData.Recipe, isCraftable: boolean, fits: boolean)
		clearGhostSlots()
		local gridSize = if currentMode == "Crafting" then 3 else 2
		if fits and isCraftable then
			local shiftHeld = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			InventoryState.applyRecipe(recipeIndex, gridSize, shiftHeld)
		elseif fits then
			ghostSlots = RecipeData.getPlacementSlots(recipe, gridSize)
			refreshGhostSlots()
		end
	end,
	onClearGhost = clearGhostSlots,
	onCatalogDropAtScreenPos = function(itemId: number, count: number, screenPos: Vector2, fromInput: boolean): boolean
		if findSlotTargetAt then
			local target = findSlotTargetAt(screenPos, fromInput)
			if target and target.kind == "slot" and target.index and ((target.index >= 1 and target.index <= 40) or target.index == InventoryTypes.OFFHAND_SLOT) then
				InventoryState.catalogGiveToSlot(itemId, count, target.index)
				return true
			end
		end
		return false
	end,
})

local function refreshRecipeBookButtonVisuals()
	local key = if recipeBookOpen then "recipe_btn_hl" else "recipe_btn"
	for _, b in recipeBookButtons do
		if McTexturePack.applyGuiSprite(b.img, key) then
			b.fallback.Visible = false
		else
			b.fallback.Visible = true
			b.fallback.BackgroundColor3 = if recipeBookOpen then rgb(78, 168, 72) else rgb(58, 132, 54)
		end
	end
end

local function setRecipeBookOpen(open: boolean)
	local canOpen = currentMode == "Inventory" or currentMode == "Crafting" or currentMode == "Furnace"
	recipeBookOpen = open and canOpen
	recipeBook.setVisible(recipeBookOpen)
	window.Position = UDim2.fromOffset(if recipeBookOpen then 1 else -88, -83)
	if not recipeBookOpen then
		clearGhostSlots()
	end
	refreshRecipeBookButtonVisuals()
	rescale()
end

local function makeRecipeBookButton(parent: GuiObject, x: number, y: number)
	local holder = box(parent, x, y, 20, 18, rgb(0, 0, 0))
	holder.BackgroundTransparency = 1
	holder.ZIndex = 6
	local fallback = box(holder, 1, 1, 18, 16, rgb(58, 132, 54))
	fallback.ZIndex = 6
	local fbLbl = text(fallback, 0, 4, 18, 8, "BK", rgb(255, 255, 255), 7, Enum.TextXAlignment.Center)
	fbLbl.ZIndex = 7
	local img = Instance.new("ImageLabel")
	img.BorderSizePixel = 0
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.ZIndex = 7
	img.Parent = holder
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.ZIndex = 9
	btn.Parent = holder
	ResponsiveUI.bindActivate(btn, function()
		setRecipeBookOpen(not recipeBookOpen)
	end)
	table.insert(recipeBookButtons, { holder = holder, img = img, fallback = fallback })
	refreshRecipeBookButtonVisuals()
end

isCursorOutsidePanels = function(tapPos: Vector2?, fromInput: boolean): boolean
	local pos = tapPos or UserInputService:GetMouseLocation()
	local sg = root:FindFirstAncestorOfClass("ScreenGui")
	local igInset = sg ~= nil and sg.IgnoreGuiInset == true
	if window.Visible and ResponsiveUI.isPointInGui(window, pos, igInset, fromInput) then return false end
	if beaconUI and beaconUI.frame.Visible and ResponsiveUI.isPointInGui(beaconUI.frame, pos, igInset, fromInput) then return false end
	if workstationUI and workstationUI.frame.Visible and ResponsiveUI.isPointInGui(workstationUI.frame, pos, igInset, fromInput) then return false end
	if recipeBook.containsScreenPoint(pos, igInset, fromInput) then return false end
	return true
end

local allRegisteredTargets: { SlotGestureController.SlotTarget } = {}
local hoveredTarget: SlotGestureController.SlotTarget? = nil
local resolveSlotView: ((SlotGestureController.SlotTarget) -> any)? = nil
local restoreSlotNormalRender: ((SlotGestureController.SlotTarget) -> ())? = nil

type QuickCraftState = {
	button: number,
	containerKind: string,
	containerKey: string?,
	targets: { SlotGestureController.SlotTarget },
	visitedIds: { [string]: boolean },
	anchorTarget: SlotGestureController.SlotTarget,
}

local quickCraftState: QuickCraftState? = nil
local touchEvenSplitPreview: QuickCraftState? = nil
local lastLeftClick: { time: number, slotId: string, expectCarriedAfterTap: boolean }? = nil
local lastShiftMove: { time: number, slotId: string, itemId: number, potionId: string?, section: string, containerKey: string? }? = nil

local function getActiveContainerKey(): string?
	if currentMode == "Chest" then
		local s = InventoryState.getChest()
		return s and s.key
	elseif currentMode == "Furnace" then
		local s = InventoryState.getFurnace()
		return s and s.key
	elseif currentMode == "Beacon" then
		local s = InventoryState.getBeacon()
		return s and s.key
	elseif WS_MODES[currentMode] then
		local _, ws = InventoryState.getWorkstation()
		return if type(ws) == "table" and type(ws.key) == "string" then ws.key else nil
	end
	return nil
end

local function isShiftDownNow(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
end

local function isTargetEligibleForQuickCraft(t: SlotGestureController.SlotTarget, carried: InventoryTypes.ItemStack): boolean
	if t.kind == "output" or t.kind == "beacon" or t.kind == "ws" then
		return false
	end
	if t.kind == "slot" and t.index then
		if t.index >= 37 and t.index <= 40 and not InventoryTypes.isArmorAllowedInSlot(carried.itemId, t.index) then
			return false
		end
	elseif t.kind == "furnace" and t.furnaceKey == "fuel" then
		if not RecipeData.FuelTicks[carried.itemId] then
			return false
		end
	end
	local cur = t.getStack()
	if not cur then
		return true
	end
	if cur.durability ~= nil or carried.durability ~= nil then
		return false
	end
	local def = InventoryTypes.Items[carried.itemId]
	local maxStack = (def and def.maxStack) or 64
	return cur.itemId == carried.itemId and cur.potionId == carried.potionId and cur.count < maxStack
end

local carriedHolder = box(root, 0, 0, 16, 16, rgb(0, 0, 0))
carriedHolder.BackgroundTransparency = 1
carriedHolder.ZIndex = 70
local carriedView = HudSprites.createSlotContent(carriedHolder, 70)

local function clearQuickCraftVisuals(qc: QuickCraftState?)
	if not qc then return end
	for _, t in qc.targets do
		t.highlight.BackgroundColor3 = rgb(255, 255, 255)
		t.highlight.BackgroundTransparency = 0.55
		t.highlight.Visible = (t == hoveredTarget)
		if restoreSlotNormalRender then
			restoreSlotNormalRender(t)
		end
	end
	local c = InventoryState.getCarried()
	HudSprites.updateSlotContent(carriedView, c and c.itemId, c and c.count, c and c.durability, InventoryTypes.Items)
end

local function renderQuickCraftPreview(qc: QuickCraftState)
	local carried = InventoryState.getCarried()
	if not carried or #qc.targets == 0 then return end
	local def = InventoryTypes.Items[carried.itemId]
	local maxStack = (def and def.maxStack) or 64
	local perSlot = if qc.button == 0 then math.max(1, math.floor(carried.count / #qc.targets)) else 1
	local remaining = carried.count

	for _, t in qc.targets do
		local view = if resolveSlotView then resolveSlotView(t) else nil
		t.highlight.BackgroundColor3 = rgb(200, 235, 255)
		t.highlight.BackgroundTransparency = 0.45
		t.highlight.Visible = true
		if view then
			local cur = t.getStack()
			local curCount = if cur then cur.count else 0
			local cap = if (t.kind == "slot" and t.index and t.index >= 37 and t.index <= 40) then 1 else maxStack
			local add = math.min(perSlot, cap - curCount, remaining)
			if add > 0 then
				HudSprites.updateSlotContent(view, carried.itemId, curCount + add, carried.durability, InventoryTypes.Items)
				if t.kind == "slot" and t.index and uiSlots[t.index] and uiSlots[t.index].emptyIcon then
					(uiSlots[t.index].emptyIcon :: ImageLabel).Visible = false
				end
				remaining -= add
			end
		end
	end
	HudSprites.updateSlotContent(carriedView, carried.itemId, math.max(0, remaining), carried.durability, InventoryTypes.Items)
end

local function cancelQuickCraft()
	if quickCraftState then
		local qc = quickCraftState
		quickCraftState = nil
		clearQuickCraftVisuals(qc)
	end
	if touchEvenSplitPreview then
		local tp = touchEvenSplitPreview
		touchEvenSplitPreview = nil
		clearQuickCraftVisuals(tp)
	end
end

findSlotTargetAt = function(pos: Vector2, fromInput: boolean): SlotGestureController.SlotTarget?
	for _, t in allRegisteredTargets do
		if ResponsiveUI.isHierarchyVisible(t.btn) and ResponsiveUI.isPointInGui(t.btn, pos, true, fromInput) then
			return t
		end
	end
	return nil
end

local gestureCtrl = SlotGestureController.create(root, {
	getUiScale = function(): number
		return uiScaleVal
	end,
	isActive = function(): boolean
		return currentMode ~= "None" and isTouchscreenUi()
	end,
	hasCarried = function(): boolean
		return InventoryState.getCarried() ~= nil
	end,
	getCarried = InventoryState.getCarried,
	isOutsidePanels = isCursorOutsidePanels,
	moveOrSwapSlot = function(fromIdx: number, toIdx: number)
		clearGhostSlots()
		InventoryState.moveOrSwapSlot(fromIdx, toIdx)
	end,
	moveOrSwapTargets = function(src: SlotGestureController.SlotTarget, dst: SlotGestureController.SlotTarget)
		clearGhostSlots()
		if src.kind == "slot" and dst.kind == "slot" and src.index and dst.index then
			InventoryState.moveOrSwapSlot(src.index, dst.index)
		elseif currentMode == "Beacon" and (src.kind == "beacon" or dst.kind == "beacon") then
			local bSnap = InventoryState.getBeacon()
			if bSnap then
				InventoryState.clickBeaconPayment(bSnap.key, 0, false)
			end
		elseif currentMode == "Chest" or currentMode == "Furnace" then
			local cKey = getActiveContainerKey()
			local fromKind = if src.kind == "slot" then "inv" else src.kind
			local fromKey = if src.kind == "furnace" then src.furnaceKey else src.index
			local toKind = if dst.kind == "slot" then "inv" else dst.kind
			local toKey = if dst.kind == "furnace" then dst.furnaceKey else dst.index
			if cKey and fromKey ~= nil and toKey ~= nil then
				InventoryState.moveOrSwapContainerSlots(currentMode, cKey, fromKind, fromKey, toKind, toKey)
			end
		end
	end,
	splitSlotToCarried = function(fromIdx: number, splitCount: number)
		clearGhostSlots()
		InventoryState.splitSlotToCarried(fromIdx, splitCount)
	end,
	splitContainerSlotToCarried = function(src: SlotGestureController.SlotTarget, splitCount: number)
		clearGhostSlots()
		local cKey = getActiveContainerKey()
		local slotKey = if src.kind == "furnace" then src.furnaceKey else src.index
		if cKey and slotKey ~= nil and (currentMode == "Chest" or currentMode == "Furnace") then
			InventoryState.splitContainerSlotToCarried(currentMode, cKey, slotKey, splitCount)
		end
	end,
	dropSlotCount = function(slotIdx: number, countOrAll: boolean | number)
		InventoryState.dropSlot(slotIdx, countOrAll, getDropAimDir())
	end,
	dropTargetOutside = function(src: SlotGestureController.SlotTarget)
		if src.kind == "slot" and src.index then
			InventoryState.dropSlot(src.index, true, getDropAimDir())
		elseif src.kind == "chest" and src.index and currentMode == "Chest" then
			local cKey = getActiveContainerKey()
			if cKey then
				InventoryState.dropChestSlot(cKey, src.index, true, getDropAimDir())
			end
		end
	end,
	dropCarriedOutside = function(singleOnly: boolean)
		InventoryState.dropCarried(singleOnly, getDropAimDir())
	end,
	onDoubleTapConsolidate = function(target: SlotGestureController.SlotTarget)
		clearGhostSlots()
		if target.kind == "slot" and target.index then
			local st = InventoryState.getSlot(target.index) or InventoryState.getCarried()
			if st and InventoryTypes.getEquipTargetSlot(st.itemId) ~= nil then
				InventoryState.equipFromSlot(target.index)
				return
			end
		end
		local cKind = if currentMode == "Chest" or currentMode == "Furnace" then currentMode else nil
		local cKey = getActiveContainerKey()
		InventoryState.pickupAll(cKind, cKey)
	end,
	isEligibleForEvenSplit = function(target: SlotGestureController.SlotTarget): boolean
		local c = InventoryState.getCarried()
		return c ~= nil and isTargetEligibleForQuickCraft(target, c)
	end,
	onPreviewEvenSplit = function(targets: { SlotGestureController.SlotTarget })
		if touchEvenSplitPreview then
			clearQuickCraftVisuals(touchEvenSplitPreview)
		end
		if #targets >= 2 then
			touchEvenSplitPreview = {
				button = 0,
				containerKind = currentMode,
				containerKey = getActiveContainerKey(),
				targets = table.clone(targets),
				visitedIds = {},
				anchorTarget = targets[1],
			}
			renderQuickCraftPreview(touchEvenSplitPreview)
		else
			touchEvenSplitPreview = nil
		end
	end,
	onClearEvenSplitPreview = function()
		if touchEvenSplitPreview then
			local tp = touchEvenSplitPreview
			touchEvenSplitPreview = nil
			clearQuickCraftVisuals(tp)
		end
	end,
	commitEvenSplit = function(targets: { SlotGestureController.SlotTarget })
		if touchEvenSplitPreview then
			local tp = touchEvenSplitPreview
			touchEvenSplitPreview = nil
			clearQuickCraftVisuals(tp)
		end
		clearGhostSlots()
		local wireTargets: { { kind: string, key: number | string } } = {}
		for _, t in targets do
			if t.kind == "slot" and t.index then
				table.insert(wireTargets, { kind = "inv", key = t.index })
			elseif t.kind == "chest" and t.index then
				table.insert(wireTargets, { kind = "chest", key = t.index })
			elseif t.kind == "furnace" and t.furnaceKey then
				table.insert(wireTargets, { kind = "furnace", key = t.furnaceKey })
			end
		end
		if #wireTargets >= 2 then
			local cKind = if currentMode == "Chest" or currentMode == "Furnace" then currentMode else nil
			local cKey = getActiveContainerKey()
			InventoryState.quickCraft(0, cKind, cKey, wireTargets)
		end
	end,
})

local origRegisterSlot = gestureCtrl.registerSlot
gestureCtrl.registerSlot = function(target: SlotGestureController.SlotTarget)
	origRegisterSlot(target)
	table.insert(allRegisteredTargets, target)
	target.btn.MouseEnter:Connect(function()
		hoveredTarget = target
	end)
	target.btn.MouseLeave:Connect(function()
		if hoveredTarget == target then
			hoveredTarget = nil
		end
	end)
end

ResponsiveUI.bindActivate(modalGate, function(tapPos)
	if not isTouchscreenUi() or gestureCtrl.wasHandledRecently() then return end
	if currentMode ~= "None" and InventoryState.getCarried() ~= nil and isCursorOutsidePanels(tapPos, tapPos ~= nil) then
		InventoryState.dropCarried(false, getDropAimDir())
	end
end, function()
	if not isTouchscreenUi() or gestureCtrl.wasHandledRecently() then return end
	if currentMode ~= "None" and InventoryState.getCarried() ~= nil and isCursorOutsidePanels(nil, false) then
		InventoryState.dropCarried(true, getDropAimDir())
	end
end)

window.Active = true

-- Sub-mode top panels inside 176x166 window
local invHeader = box(window, 0, 0, 176, 82, rgb(0, 0, 0))
invHeader.BackgroundTransparency = 1
invHeader.ZIndex = 3

local craftHeader = box(window, 0, 0, 176, 82, rgb(0, 0, 0))
craftHeader.BackgroundTransparency = 1
craftHeader.ZIndex = 3
craftHeader.Visible = false

local furnaceHeader = box(window, 0, 0, 176, 82, rgb(0, 0, 0))
furnaceHeader.BackgroundTransparency = 1
furnaceHeader.ZIndex = 3
furnaceHeader.Visible = false

local chestHeader = box(window, 0, 0, 176, 82, rgb(0, 0, 0))
chestHeader.BackgroundTransparency = 1
chestHeader.ZIndex = 3
chestHeader.Visible = false

---------------------------------------------------------
-- Shared Main (10..36) + Hotbar (1..9) + Armor (37..40) + Craft (41..49) slots
---------------------------------------------------------
local function isShift(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
end

local hoveredSlotIndex: number? = nil

local function onInvSlotActivate(slotIndex: number, btn: number)
	clearGhostSlots()
	if isShift() and slotIndex >= 1 and slotIndex <= 36 then
		if currentMode == "Beacon" then
			local snap = InventoryState.getBeacon()
			if snap then
				InventoryState.shiftMoveToBeacon(snap.key, slotIndex)
				return
			end
		elseif WS_MODES[currentMode] then
			local cKey = getActiveContainerKey()
			if cKey then
				InventoryState.sendWorkstationAction("WsShiftInv", cKey, slotIndex)
				return
			end
		end
	end
	InventoryState.clickSlot(slotIndex, btn, isShift())
end

local function registerInventoryGesture(id: string, slotIndex: number, s: InteractiveSlot)
	gestureCtrl.registerSlot({
		id = id,
		kind = "slot",
		index = slotIndex,
		frame = s.frame,
		btn = s.btn,
		highlight = s.hl,
		canDrag = true,
		getStack = function()
			return InventoryState.getSlot(slotIndex)
		end,
		onTap = function(btn)
			onInvSlotActivate(slotIndex, btn)
		end,
	})
end

local function makeInventorySlot(parent: GuiObject, slotIndex: number, x: number, y: number, hint: string?)
	local s = mcSlot(parent, x, y, 18, hint, function(btn)
		onInvSlotActivate(slotIndex, btn)
	end)
	s.setHover(function()
		return InventoryState.getSlot(slotIndex)
	end)
	s.btn.MouseEnter:Connect(function()
		hoveredSlotIndex = slotIndex
	end)
	s.btn.MouseLeave:Connect(function()
		if hoveredSlotIndex == slotIndex then
			hoveredSlotIndex = nil
		end
	end)
	registerInventoryGesture("inv_" .. tostring(slotIndex), slotIndex, s)
	uiSlots[slotIndex] = s
end

-- 27 Main Inventory slots (8, 84) + 9 Hotbar slots (8, 142) inside shared container host
local sharedInvHost = box(window, 8, 84, 162, 76, rgb(0, 0, 0))
sharedInvHost.BackgroundTransparency = 1
sharedInvHost.ZIndex = 3
for row = 0, 2 do
	for col = 0, 8 do
		makeInventorySlot(sharedInvHost, 10 + row * 9 + col, col * 18, row * 18)
	end
end
for col = 0, 8 do
	makeInventorySlot(sharedInvHost, col + 1, col * 18, 58)
end

---------------------------------------------------------
-- Inventory Mode Header: Armor + Player Silhouette + Offhand + 2x2 Craft
---------------------------------------------------------
local armorEmptyIcons = {
	"empty_armor_slot_helmet",
	"empty_armor_slot_chestplate",
	"empty_armor_slot_leggings",
	"empty_armor_slot_boots",
}
for i = 0, 3 do
	makeInventorySlot(invHeader, 37 + i, 8, 8 + i * 18, armorEmptyIcons[i + 1])
end

-- Offhand slot (InventoryMenu.java line 80: slot at (77, 62) with empty_armor_slot_shield)
makeInventorySlot(invHeader, InventoryTypes.OFFHAND_SLOT, 77, 62, "empty_armor_slot_shield")

-- Player box (26, 8, 49x70): live Roblox character ViewportFrame + fitted armor & held items
local pBox = box(invHeader, 26, 8, 49, 70, rgb(0, 0, 0))
pBox.ZIndex = 4

local previewVp = Instance.new("ViewportFrame")
previewVp.Position = UDim2.fromOffset(1, 1)
previewVp.Size = UDim2.fromOffset(47, 58)
previewVp.BackgroundTransparency = 1
previewVp.Ambient = rgb(195, 195, 195)
previewVp.LightColor = rgb(255, 255, 255)
previewVp.LightDirection = Vector3.new(0.4, -0.7, 1.0)
previewVp.ZIndex = 5
previewVp.Parent = pBox

local previewWorld = Instance.new("WorldModel")
previewWorld.Parent = previewVp

local previewCam = Instance.new("Camera")
previewCam.FieldOfView = 32
previewCam.Parent = previewVp
previewVp.CurrentCamera = previewCam

local previewChar: Model? = nil
local previewNeck: Instance? = nil
local previewWaist: Instance? = nil
local previewCenter = Vector3.zero

local statReadout = text(pBox, 2, 60, 45, 9, "DEF 0", rgb(190, 190, 190), 8, Enum.TextXAlignment.Center)
statReadout.ZIndex = 6

text(invHeader, 97, 6, 70, 9, "Crafting", rgb(64, 64, 64)).ZIndex = 4
for row = 0, 1 do
	for col = 0, 1 do
		makeInventorySlot(invHeader, 41 + row * 3 + col, 97 + col * 18, 18 + row * 18)
	end
end
text(invHeader, 136, 31, 14, 12, "->", rgb(85, 85, 85), 8, Enum.TextXAlignment.Center).ZIndex = 4
local invCraftOut = mcSlot(invHeader, 151, 27, 18, nil, function()
	InventoryState.craft(2, isShift())
end)
invCraftOut.setHover(function()
	local r = InventoryState.getCraftPreview(2)
	return if r then { itemId = r.itemId, count = r.count } else nil
end)
gestureCtrl.registerSlot({
	id = "inv_craft_out",
	kind = "output",
	frame = invCraftOut.frame,
	btn = invCraftOut.btn,
	highlight = invCraftOut.hl,
	canDrag = false,
	getStack = function()
		return nil
	end,
	onTap = function()
		InventoryState.craft(2, isShift())
	end,
})

makeRecipeBookButton(invHeader, 104, 61)

---------------------------------------------------------
-- 3x3 Crafting Table Header
---------------------------------------------------------
text(craftHeader, 28, 6, 80, 9, "Crafting", rgb(64, 64, 64)).ZIndex = 4
text(craftHeader, 8, 72, 80, 9, "Inventory", rgb(64, 64, 64)).ZIndex = 4
makeRecipeBookButton(craftHeader, 5, 34)
for row = 0, 2 do
	for col = 0, 2 do
		local idx = 41 + row * 3 + col
		local s = mcSlot(craftHeader, 30 + col * 18, 17 + row * 18, 18, nil, function(btn)
			clearGhostSlots()
			InventoryState.clickSlot(idx, btn, isShift())
		end)
		s.setHover(function()
			local st = InventoryState.getSlot(idx)
			return if st then { itemId = st.itemId, count = st.count, durability = st.durability, potionId = st.potionId } else nil
		end)
		s.btn.MouseEnter:Connect(function()
			hoveredSlotIndex = idx
		end)
		s.btn.MouseLeave:Connect(function()
			if hoveredSlotIndex == idx then
				hoveredSlotIndex = nil
			end
		end)
		registerInventoryGesture("craft3_" .. tostring(idx), idx, s)
		craft3Slots[idx] = s
	end
end
text(craftHeader, 90, 39, 22, 12, "->", rgb(85, 85, 85), 10, Enum.TextXAlignment.Center).ZIndex = 4
local tableCraftOut = mcSlot(craftHeader, 120, 31, 24, nil, function()
	InventoryState.craft(3, isShift())
end)
tableCraftOut.setHover(function()
	local r = InventoryState.getCraftPreview(3)
	return if r then { itemId = r.itemId, count = r.count } else nil
end)
gestureCtrl.registerSlot({
	id = "table_craft_out",
	kind = "output",
	frame = tableCraftOut.frame,
	btn = tableCraftOut.btn,
	highlight = tableCraftOut.hl,
	canDrag = false,
	getStack = function()
		return nil
	end,
	onTap = function()
		InventoryState.craft(3, isShift())
	end,
})

---------------------------------------------------------
-- Furnace Header
---------------------------------------------------------
local furnaceTitleLbl = text(furnaceHeader, 62, 6, 90, 9, "Furnace", rgb(64, 64, 64))
furnaceTitleLbl.ZIndex = 4
text(furnaceHeader, 8, 72, 80, 9, "Inventory", rgb(64, 64, 64)).ZIndex = 4
makeRecipeBookButton(furnaceHeader, 5, 34)

local burnBg = box(furnaceHeader, 58, 36, 14, 14, rgb(110, 110, 110))
burnBg.BackgroundTransparency = 0.45
burnBg.ZIndex = 4
local burnFill = Instance.new("ImageLabel")
burnFill.BorderSizePixel = 0
burnFill.BackgroundTransparency = 1
burnFill.Position = UDim2.fromOffset(0, 14)
burnFill.Size = UDim2.fromOffset(14, 0)
burnFill.ZIndex = 5
burnFill.Visible = false
burnFill.Parent = burnBg

local cookBg = box(furnaceHeader, 81, 35, 24, 16, rgb(125, 125, 125))
cookBg.BackgroundTransparency = 0.5
cookBg.ZIndex = 4
local cookFill = Instance.new("ImageLabel")
cookFill.BorderSizePixel = 0
cookFill.BackgroundTransparency = 1
cookFill.Position = UDim2.fromOffset(0, 0)
cookFill.Size = UDim2.fromOffset(0, 16)
cookFill.ZIndex = 5
cookFill.Visible = false
cookFill.Parent = cookBg

local fSlots: { [string]: InteractiveSlot } = {}
local function makeFurnaceSlot(kind: string, x: number, y: number, size: number)
	local s = mcSlot(furnaceHeader, x, y, size, nil, function(btn)
		local snap = InventoryState.getFurnace()
		if snap then
			InventoryState.clickFurnace(snap.key, kind, btn)
		end
	end)
	s.setHover(function()
		local snap = InventoryState.getFurnace()
		local st = if not snap then nil elseif kind == "input" then snap.input elseif kind == "fuel" then snap.fuel else snap.output
		return if st then { itemId = st.itemId, count = st.count, durability = st.durability, potionId = st.potionId } else nil
	end)
	gestureCtrl.registerSlot({
		id = "furnace_" .. kind,
		kind = if kind == "output" then "output" else "furnace",
		furnaceKey = kind,
		frame = s.frame,
		btn = s.btn,
		highlight = s.hl,
		canDrag = kind ~= "output",
		getStack = function()
			local snap = InventoryState.getFurnace()
			return if not snap then nil elseif kind == "input" then snap.input elseif kind == "fuel" then snap.fuel else snap.output
		end,
		onTap = function(btn)
			local snap = InventoryState.getFurnace()
			if snap then
				InventoryState.clickFurnace(snap.key, kind, btn)
			end
		end,
	})
	fSlots[kind] = s
end
makeFurnaceSlot("input", 56, 17, 18)
makeFurnaceSlot("fuel", 56, 53, 18)
makeFurnaceSlot("output", 114, 32, 22)

---------------------------------------------------------
-- Chest Header (27 slots: 3x9)
---------------------------------------------------------
local chestTitleLbl = text(chestHeader, 8, 6, 120, 9, "Chest", rgb(64, 64, 64))
chestTitleLbl.ZIndex = 4
text(chestHeader, 8, 72, 80, 9, "Inventory", rgb(64, 64, 64)).ZIndex = 4
local cSlots: { [number]: InteractiveSlot } = {}
for row = 0, 2 do
	for col = 0, 8 do
		local cIdx = row * 9 + col + 1
		local s = mcSlot(chestHeader, 8 + col * 18, 17 + row * 18, 18, nil, function(btn)
			local snap = InventoryState.getChest()
			if snap then
				InventoryState.clickChest(snap.key, cIdx, btn, isShift())
			end
		end)
		s.setHover(function()
			local snap = InventoryState.getChest()
			local st = snap and snap.slots[tostring(cIdx)]
			return if st then { itemId = st.itemId, count = st.count, durability = st.durability, potionId = st.potionId } else nil
		end)
		gestureCtrl.registerSlot({
			id = "chest_" .. tostring(cIdx),
			kind = "chest",
			index = cIdx,
			frame = s.frame,
			btn = s.btn,
			highlight = s.hl,
			canDrag = true,
			getStack = function()
				local snap = InventoryState.getChest()
				return snap and snap.slots[tostring(cIdx)]
			end,
			onTap = function(btn)
				local snap = InventoryState.getChest()
				if snap then
					InventoryState.clickChest(snap.key, cIdx, btn, isShift())
				end
			end,
		})
		cSlots[cIdx] = s
	end
end

local setContainerModeFn: ((mode: string) -> ())? = nil

beaconUI = BeaconUI.create({
	parent = assert(anchorCenter),
	box = box,
	mcPanel = mcPanel,
	mcText = text,
	mcSlot = mcSlot,
	registerSlotTarget = function(target)
		gestureCtrl.registerSlot(target)
	end,
	setHoverProvider = function(fn)
		hoverProvider = fn
	end,
	clearHoverProvider = function(fn)
		if hoverProvider == fn then
			hoverProvider = nil
		end
	end,
	onPaymentActivate = function(btn: number)
		local snap = InventoryState.getBeacon()
		if snap then
			InventoryState.clickBeaconPayment(snap.key, btn, isShift())
		end
	end,
	onRequestClose = function()
		hoveredSlotIndex = nil
		hoveredTarget = nil
		if setContainerModeFn then
			setContainerModeFn("None")
		end
	end,
})

workstationUI = WorkstationUI.create({
	parent = assert(anchorCenter),
	box = box,
	mcPanel = mcPanel,
	mcText = text,
	mcSlot = mcSlot,
	registerSlotTarget = function(target)
		gestureCtrl.registerSlot(target)
	end,
	setHoverProvider = function(fn)
		hoverProvider = fn
	end,
	clearHoverProvider = function(fn)
		if hoverProvider == fn then
			hoverProvider = nil
		end
	end,
	getCursorStack = InventoryState.getCarried,
	sharedInvHost = sharedInvHost,
	onAction = function(actionName: string, ...: any)
		local args = { ... }
		if actionName == "WorkstationClick" then
			local modeName, key, slotKey, btn = args[1], args[2], args[3], args[4]
			if modeName == "Brewing" then
				InventoryState.sendWorkstationAction("BrewClick", key, slotKey, btn)
			else
				InventoryState.sendWorkstationAction("WsClick", key, slotKey, btn)
			end
		elseif actionName == "AnvilRename" then
			InventoryState.sendWorkstationAction("WsSelect", args[1], args[2])
		elseif actionName == "EnchantSelect" then
			InventoryState.sendWorkstationAction("WsSelect", args[1], args[2])
		elseif actionName == "StonecutterSelect" then
			InventoryState.sendWorkstationAction("WsSelect", args[1], args[2])
		elseif actionName == "LoomSelect" then
			InventoryState.sendWorkstationAction("WsSelect", args[1], args[2])
		elseif actionName == "MerchantSelect" then
			InventoryState.sendWorkstationAction("WsSelect", args[1], args[2])
		elseif actionName == "LecternPage" then
			InventoryState.sendWorkstationAction("LecternAction", args[1], if args[3] == "next" then "Next" else "Prev")
		elseif actionName == "LecternTakeBook" then
			InventoryState.sendWorkstationAction("LecternAction", args[1], "TakeBook")
		end
	end,
	onRequestClose = function()
		hoveredSlotIndex = nil
		hoveredTarget = nil
		if setContainerModeFn then
			setContainerModeFn("None")
		end
	end,
})

resolveSlotView = function(target: SlotGestureController.SlotTarget): any?
	if target.kind == "slot" and target.index then
		if currentMode == "Crafting" and craft3Slots[target.index] then
			return craft3Slots[target.index].view
		end
		if uiSlots[target.index] then
			return uiSlots[target.index].view
		end
	elseif target.kind == "chest" and target.index and cSlots[target.index] then
		return cSlots[target.index].view
	elseif target.kind == "furnace" and target.furnaceKey and fSlots[target.furnaceKey] then
		return fSlots[target.furnaceKey].view
	elseif target.kind == "beacon" then
		return beaconUI.paySlot.view
	elseif target.kind == "ws" and target.subKind then
		return workstationUI.getSlotView(target.subKind)
	end
	return nil
end

restoreSlotNormalRender = function(target: SlotGestureController.SlotTarget)
	if target.kind == "beacon" then
		beaconUI.restorePaySlot()
		return
	elseif target.kind == "ws" and target.subKind then
		workstationUI.restoreSlot(target.subKind)
		return
	end
	local view = if resolveSlotView then resolveSlotView(target) else nil
	if not view then return end
	local st = target.getStack()
	HudSprites.updateSlotContent(view, st and st.itemId, st and st.count, st and st.durability, InventoryTypes.Items)
	if target.kind == "slot" and target.index and uiSlots[target.index] and uiSlots[target.index].emptyIcon then
		(uiSlots[target.index].emptyIcon :: ImageLabel).Visible = (st == nil or st.count <= 0)
	end
end

---------------------------------------------------------
-- Minecraft Tooltip + DeathScreen
---------------------------------------------------------
local tipBox = box(root, 0, 0, 120, 26, rgb(0, 0, 0))
tipBox.ZIndex = 60
tipBox.Visible = false
local tipInnerBorder = box(tipBox, 1, 1, 118, 24, rgb(80, 0, 255))
tipInnerBorder.ZIndex = 61
local tipBg = box(tipBox, 2, 2, 116, 22, rgb(16, 0, 16))
tipBg.ZIndex = 62
local tipTitle = text(tipBg, 3, 2, 110, 9, "", rgb(255, 255, 255), 8)
tipTitle.ZIndex = 63
local tipSub = text(tipBg, 3, 11, 110, 9, "", rgb(170, 170, 170), 8)
tipSub.ZIndex = 63

-- DeathScreen (DeathScreen.java)
local deathScreen = box(root, 0, 0, 0, 0, rgb(100, 12, 12))
deathScreen.Size = UDim2.fromScale(1, 1)
deathScreen.BackgroundTransparency = 0.35
deathScreen.ZIndex = 80
deathScreen.Visible = false

local deathCenter = box(deathScreen, 0, 0, 0, 0, rgb(0, 0, 0))
deathCenter.BackgroundTransparency = 1
deathCenter.Position = UDim2.fromScale(0.5, 0.35)
deathCenter.ZIndex = 81
text(deathCenter, -100, -10, 200, 22, "You Died!", rgb(255, 255, 255), 16, Enum.TextXAlignment.Center).ZIndex = 82
local deathScore = text(deathCenter, -100, 18, 200, 10, "Score: 0", rgb(255, 255, 85), 8, Enum.TextXAlignment.Center)
deathScore.ZIndex = 82

local respawnFrame = mcPanel(deathCenter, -60, 40, 120, 20, rgb(110, 110, 110))
respawnFrame.ZIndex = 82
local respawnLabel = text(respawnFrame, 0, 6, 120, 9, "Respawn", rgb(255, 255, 255), 8, Enum.TextXAlignment.Center)
respawnLabel.ZIndex = 85
local respawnBtn = Instance.new("TextButton")
respawnBtn.Size = UDim2.fromScale(1, 1)
respawnBtn.BackgroundTransparency = 1
respawnBtn.Selectable = false
respawnBtn.Text = ""
respawnBtn.Modal = true
respawnBtn.ZIndex = 86
respawnBtn.Parent = respawnFrame
ResponsiveUI.bindActivate(respawnBtn, function()
	LoadingState.begin("respawn", {
		mode = "terrain",
		title = "Loading terrain...",
		subtitle = "Respawning...",
		minDuration = 0.45,
		timeout = 8,
	})
	respawnRemote:FireServer()
end)

UserInputService.InputBegan:Connect(function(input: InputObject)
	if currentMode == "None" or deathScreen.Visible or InventoryState.isFrontMenuOpen() or InventoryState.isPauseMenuOpen() or InventoryState.isPlayerInteractOpen() then
		return
	end
	if isTouchscreenUi() or UserInputService:GetFocusedTextBox() then
		return
	end

	local ut = input.UserInputType
	if ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.MouseButton2 and ut ~= Enum.UserInputType.MouseButton3 then
		return
	end

	local pos = Vector2.new(input.Position.X, input.Position.Y)
	local target = findSlotTargetAt(pos, true)
	if not target then
		if isCursorOutsidePanels(pos, true) and InventoryState.getCarried() ~= nil then
			if ut == Enum.UserInputType.MouseButton1 then
				InventoryState.dropCarried(false, getDropAimDir())
			elseif ut == Enum.UserInputType.MouseButton2 then
				InventoryState.dropCarried(true, getDropAimDir())
			end
		end
		return
	end

	if ut == Enum.UserInputType.MouseButton3 then
		if target.kind == "slot" and target.index and AdminConfig.isCreative(player) and InventoryState.getCarried() == nil and target.getStack() ~= nil then
			InventoryState.middleCloneSlot(target.index)
		end
		return
	end

	local btn = if ut == Enum.UserInputType.MouseButton1 then 0 else 1
	local now = os.clock()

	if isShiftDownNow() then
		local st = target.getStack()
		if btn == 0 and lastShiftMove and (now - lastShiftMove.time) < 0.35 and lastShiftMove.slotId == target.id then
			InventoryState.quickMoveMatching(lastShiftMove.itemId, lastShiftMove.potionId, lastShiftMove.section, lastShiftMove.containerKey)
			lastShiftMove = nil
			return
		end
		if st and (target.kind == "slot" or target.kind == "chest") then
			local sec: string? = nil
			local cKey: string? = nil
			if target.kind == "chest" then
				sec = "chest"
				cKey = getActiveContainerKey()
			elseif target.kind == "slot" and target.index then
				sec = if target.index <= 9 then "hotbar" elseif target.index <= 36 then "main" else nil
			end
			if sec then
				lastShiftMove = { time = now, slotId = target.id, itemId = st.itemId, potionId = st.potionId, section = sec, containerKey = cKey }
			else
				lastShiftMove = nil
			end
		else
			lastShiftMove = nil
		end
		target.onTap(btn)
		return
	end

	local carried = InventoryState.getCarried()
	if btn == 0 and lastLeftClick and (now - lastLeftClick.time) < 0.35 and lastLeftClick.slotId == target.id and target.kind ~= "output" then
		if carried ~= nil or lastLeftClick.expectCarriedAfterTap then
			cancelQuickCraft()
			lastLeftClick = nil
			if target.kind == "slot" and target.index then
				local checkSt = carried or target.getStack()
				if checkSt and InventoryTypes.getEquipTargetSlot(checkSt.itemId) ~= nil then
					InventoryState.equipFromSlot(target.index)
					return
				end
			end
			local cKind = if currentMode == "Chest" or currentMode == "Furnace" then currentMode else nil
			InventoryState.pickupAll(cKind, getActiveContainerKey())
			return
		end
	end

	if not carried then
		if btn == 0 then
			lastLeftClick = {
				time = now,
				slotId = target.id,
				expectCarriedAfterTap = (target.kind ~= "output" and target.getStack() ~= nil),
			}
		else
			lastLeftClick = nil
		end
		target.onTap(btn)
		return
	end

	if btn == 0 then
		lastLeftClick = {
			time = now,
			slotId = target.id,
			expectCarriedAfterTap = false,
		}
	else
		lastLeftClick = nil
	end

	if target.kind == "output" or not isTargetEligibleForQuickCraft(target, carried) then
		target.onTap(btn)
		return
	end

	cancelQuickCraft()
	quickCraftState = {
		button = btn,
		containerKind = currentMode,
		containerKey = getActiveContainerKey(),
		targets = { target },
		visitedIds = { [target.id] = true },
		anchorTarget = target,
	}
	renderQuickCraftPreview(quickCraftState :: QuickCraftState)
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
	if not quickCraftState or input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	local qc = quickCraftState
	local carried = InventoryState.getCarried()
	if currentMode == "None" or not carried or carried.count <= 0 then
		cancelQuickCraft()
		return
	end
	local pos = Vector2.new(input.Position.X, input.Position.Y)
	local t = findSlotTargetAt(pos, true)
	if t and not qc.visitedIds[t.id] and isTargetEligibleForQuickCraft(t, carried) then
		if qc.button == 1 or #qc.targets < carried.count then
			qc.visitedIds[t.id] = true
			table.insert(qc.targets, t)
			renderQuickCraftPreview(qc)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if not quickCraftState then
		return
	end
	local expectedType = if quickCraftState.button == 0 then Enum.UserInputType.MouseButton1 else Enum.UserInputType.MouseButton2
	if input.UserInputType ~= expectedType then
		return
	end
	local qc = quickCraftState
	quickCraftState = nil
	clearQuickCraftVisuals(qc)

	if #qc.targets >= 2 then
		local wireTargets: { { kind: string, key: number | string } } = {}
		for _, t in qc.targets do
			if t.kind == "slot" and t.index then
				table.insert(wireTargets, { kind = "inv", key = t.index })
			elseif t.kind == "chest" and t.index then
				table.insert(wireTargets, { kind = "chest", key = t.index })
			elseif t.kind == "furnace" and t.furnaceKey then
				table.insert(wireTargets, { kind = "furnace", key = t.furnaceKey })
			end
		end
		if #wireTargets >= 2 then
			local cKind = if qc.containerKind == "Chest" or qc.containerKind == "Furnace" then qc.containerKind else nil
			InventoryState.quickCraft(qc.button, cKind, qc.containerKey, wireTargets)
		else
			qc.anchorTarget.onTap(qc.button)
		end
	else
		qc.anchorTarget.onTap(qc.button)
	end
end)

---------------------------------------------------------
-- Sync & Render Updates
---------------------------------------------------------
local function getEquippedArmorIds(): ArmorVisuals.EquippedArmor
	local s37 = InventoryState.getSlot(37)
	local s38 = InventoryState.getSlot(38)
	local s39 = InventoryState.getSlot(39)
	local s40 = InventoryState.getSlot(40)
	local main = InventoryState.getSelectedItem()
	local off = InventoryState.getOffhandItem()
	return {
		helmet = s37 and s37.itemId or nil,
		chestplate = s38 and s38.itemId or nil,
		leggings = s39 and s39.itemId or nil,
		boots = s40 and s40.itemId or nil,
		mainhand = main and main.itemId or nil,
		offhand = off and off.itemId or nil,
	}
end

local function findRigJoint(char: Model, partName: string, jointName: string): Instance?
	local part = char:FindFirstChild(partName)
	local j = part and part:FindFirstChild(jointName)
	if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
		return j
	end
	return nil
end

local function applyPreviewArmor()
	if previewChar then
		ArmorVisuals.applyArmor(previewChar, getEquippedArmorIds())
	end
end

local function rebuildCharacterPreview()
	if previewChar then
		previewChar:Destroy()
		previewChar = nil
		previewNeck = nil
		previewWaist = nil
	end
	local sourceChar = player.Character
	if not sourceChar or not sourceChar.Parent then
		return
	end
	-- Wait until real R15/R6 limbs have populated instead of latching an empty spawn stub.
	if not sourceChar:FindFirstChild("Head") or not (sourceChar:FindFirstChild("UpperTorso") or sourceChar:FindFirstChild("Torso")) then
		return
	end
	local clone = ArmorVisuals.cloneCharacterForPreview(sourceChar)
	if not clone then
		return
	end
	clone:PivotTo(CFrame.identity)
	clone.Parent = previewWorld
	ArmorVisuals.applyArmor(clone, getEquippedArmorIds())

	local cf, size = clone:GetBoundingBox()
	local frameH = math.clamp(size.Y, 4.2, 8.5)
	local dist = (frameH * 0.58) / math.tan(math.rad(previewCam.FieldOfView * 0.5))
	previewCenter = cf.Position
	previewCam.CFrame = CFrame.lookAt(previewCenter + Vector3.new(0, frameH * 0.03, -dist), previewCenter)

	previewChar = clone
	previewNeck = findRigJoint(clone, "Head", "Neck") or findRigJoint(clone, "Torso", "Neck")
	previewWaist = findRigJoint(clone, "UpperTorso", "Waist")
end

local recipeRefreshQueued = false
local function queueRecipeBookRefresh()
	if not recipeBookOpen or recipeRefreshQueued then return end
	recipeRefreshQueued = true
	task.defer(function()
		recipeRefreshQueued = false
		if recipeBookOpen then
			recipeBook.refresh()
		end
	end)
end

local function refreshSlot(idx: number)
	local st = InventoryState.getSlot(idx)
	local id = st and st.itemId
	local cnt = st and st.count
	local dur = st and st.durability
	if uiSlots[idx] then
		HudSprites.updateSlotContent(uiSlots[idx].view, id, cnt, dur, InventoryTypes.Items)
		if uiSlots[idx].emptyIcon then
			(uiSlots[idx].emptyIcon :: ImageLabel).Visible = (id == nil or (cnt or 0) <= 0)
		end
	end
	if craft3Slots[idx] then
		HudSprites.updateSlotContent(craft3Slots[idx].view, id, cnt, dur, InventoryTypes.Items)
	end
	if (idx >= 37 and idx <= 40) or idx == InventoryTypes.OFFHAND_SLOT or idx == InventoryState.getSelectedSlotIndex() then
		applyPreviewArmor()
	end
	if idx >= 41 and idx <= 49 then
		local r2 = InventoryState.getCraftPreview(2)
		HudSprites.updateSlotContent(invCraftOut.view, r2 and r2.itemId, r2 and r2.count, nil, InventoryTypes.Items)
		local r3 = InventoryState.getCraftPreview(3)
		HudSprites.updateSlotContent(tableCraftOut.view, r3 and r3.itemId, r3 and r3.count, nil, InventoryTypes.Items)
		refreshGhostSlots()
	end
	queueRecipeBookRefresh()
end

local function refreshFurnace(snap: InventoryState.FurnaceSnapshot?)
	if not snap then return end
	local rawTitle = (snap :: any).title
	furnaceTitleLbl.Text = if type(rawTitle) == "string" and rawTitle ~= "" then rawTitle else "Furnace"
	local map = { input = snap.input, fuel = snap.fuel, output = snap.output }
	for k, slot in fSlots do
		local st = map[k]
		HudSprites.updateSlotContent(slot.view, st and st.itemId, st and st.count, st and st.durability, InventoryTypes.Items)
	end
	local bRatio = if snap.burnTotal > 0 then math.clamp(snap.burnTime / snap.burnTotal, 0, 1) else 0
	local fh = math.round(14 * bRatio)
	burnFill.Position = UDim2.fromOffset(0, 14 - fh)
	burnFill.Size = UDim2.fromOffset(14, fh)
	if fh > 0 then
		if McTexturePack.applyGuiSprite(burnFill, "furnace_lit", 1, fh / 14, true) then
			burnFill.BackgroundTransparency = 1
		else
			burnFill.BackgroundColor3 = rgb(255, 150, 30)
			burnFill.BackgroundTransparency = 0
			burnFill.Visible = true
		end
	else
		burnFill.Visible = false
	end

	local cRatio = if snap.cookTotal > 0 then math.clamp(snap.cookTime / snap.cookTotal, 0, 1) else 0
	local cw = math.round(24 * cRatio)
	cookFill.Size = UDim2.fromOffset(cw, 16)
	if cw > 0 then
		if McTexturePack.applyGuiSprite(cookFill, "furnace_burn", cw / 24, 1) then
			cookFill.BackgroundTransparency = 1
		else
			cookFill.BackgroundColor3 = rgb(255, 255, 255)
			cookFill.BackgroundTransparency = 0
			cookFill.Visible = true
		end
	else
		cookFill.Visible = false
	end
end

local function refreshChest(snap: InventoryState.ChestSnapshot?)
	if not snap then return end
	local rawTitle = (snap :: any).title
	chestTitleLbl.Text = if type(rawTitle) == "string" and rawTitle ~= "" then rawTitle else "Chest"
	for i = 1, 27 do
		local st = snap.slots[tostring(i)]
		HudSprites.updateSlotContent(cSlots[i].view, st and st.itemId, st and st.count, st and st.durability, InventoryTypes.Items)
	end
end

local function syncCursorState(forceRelock: boolean?)
	local touchPrimary = ClientSettings.isTouchscreenActive(ResponsiveUI.isTouchPrimary())
	local inPlaying = player:GetAttribute("GameMode") == "Playing"
	local menuOpen = (not inPlaying)
		or InventoryState.isMenuOpen()
		or GuiService.MenuIsOpen
		or (player:GetAttribute("IsSleeping") == true)
	if touchPrimary then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	elseif menuOpen then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	else
		pcall(function()
			if GuiService.SelectedObject ~= nil then
				GuiService.SelectedObject = nil
			end
		end)
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		if forceRelock then
			task.defer(function()
				syncCursorState(false)
			end)
			task.delay(0.05, function()
				syncCursorState(false)
			end)
		end
	end
end

local function refreshMenuState()
	local open = currentMode ~= "None" or deathScreen.Visible
	InventoryState.setMenuOpen(open)
	syncCursorState(not open)
end

local function setContainerMode(mode: string)
	if currentMode ~= "None" and mode == "None" then
		InventoryState.closeContainer()
	end
	currentMode = mode
	cancelQuickCraft()
	hoveredTarget = nil
	lastLeftClick = nil
	lastShiftMove = nil
	gestureCtrl.reset()
	clearGhostSlots()
	local isWs = WS_MODES[mode] == true
	backdrop.Visible = mode ~= "None"
	modalGate.Modal = mode ~= "None"
	window.Visible = mode ~= "None" and mode ~= "Beacon" and not isWs
	beaconUI.setVisible(mode == "Beacon")
	if isWs then
		local _, wsSnap = InventoryState.getWorkstation()
		workstationUI.setVisibleMode(mode, wsSnap)
	else
		workstationUI.setVisibleMode(nil, nil)
		sharedInvHost.Visible = true
		if mode == "Beacon" then
			sharedInvHost.Parent = beaconUI.frame
			sharedInvHost.Position = UDim2.fromOffset(36, 137)
		else
			sharedInvHost.Parent = window
			sharedInvHost.Position = UDim2.fromOffset(8, 84)
		end
	end
	invHeader.Visible = mode == "Inventory"
	craftHeader.Visible = mode == "Crafting"
	furnaceHeader.Visible = mode == "Furnace"
	chestHeader.Visible = mode == "Chest"
	if mode == "Inventory" then
		rebuildCharacterPreview()
	elseif mode == "None" then
		hoverProvider = nil
		tipBox.Visible = false
		recipeRefreshQueued = false
	end
	if mode == "None" or mode == "Chest" or mode == "Beacon" or isWs then
		setRecipeBookOpen(false)
	elseif recipeBookOpen then
		setRecipeBookOpen(true)
	else
		refreshRecipeBookButtonVisuals()
		rescale()
	end
	refreshMenuState()
end
setContainerModeFn = setContainerMode

ResponsiveUI.bindActivate(closeWinBtn, function()
	hoveredSlotIndex = nil
	setContainerMode("None")
end)

InventoryState.OnInventoryToggleRequest:Connect(function()
	if deathScreen.Visible or InventoryState.isFrontMenuOpen() then return end
	if currentMode ~= "None" then
		hoveredSlotIndex = nil
		setContainerMode("None")
	elseif not InventoryState.isMenuOpen() then
		setContainerMode("Inventory")
	end
end)

InventoryState.OnMenuStateChanged:Connect(function()
	if currentMode ~= "None" and (InventoryState.isPauseMenuOpen() or InventoryState.isFrontMenuOpen() or InventoryState.isPlayerInteractOpen()) then
		cancelQuickCraft()
		hoveredSlotIndex = nil
		hoveredTarget = nil
		setContainerMode("None")
		return
	end
	if not InventoryState.isMenuOpen() then
		syncCursorState(true)
	end
end)

InventoryState.OnSlotChanged:Connect(refreshSlot)
InventoryState.OnSelectedSlotChanged:Connect(applyPreviewArmor)
for i = 1, 50 do
	refreshSlot(i)
end

InventoryState.OnCarriedChanged:Connect(function()
	local c = InventoryState.getCarried()
	HudSprites.updateSlotContent(carriedView, c and c.itemId, c and c.count, c and c.durability, InventoryTypes.Items)
end)

InventoryState.OnOpenContainer:Connect(function(kind: string, state: any)
	if deathScreen.Visible or InventoryState.isFrontMenuOpen() then return end
	if kind == "Crafting" then
		setContainerMode("Crafting")
	elseif kind == "Furnace" then
		refreshFurnace(state)
		if currentMode ~= "Furnace" then
			setContainerMode("Furnace")
		end
	elseif kind == "Chest" then
		refreshChest(state)
		if currentMode ~= "Chest" then
			setContainerMode("Chest")
		end
	elseif kind == "Beacon" then
		beaconUI.refresh(state)
		if currentMode ~= "Beacon" then
			setContainerMode("Beacon")
		end
	elseif WS_MODES[kind] then
		if currentMode ~= kind then
			setContainerMode(kind)
		else
			workstationUI.refresh(state)
		end
	elseif kind == "None" then
		setContainerMode("None")
	end
end)

player:GetAttributeChangedSignal("Armor"):Connect(function()
	statReadout.Text = "DEF " .. tostring(player:GetAttribute("Armor") or 0)
end)

local function hookCharacter(char: Model)
	deathScreen.Visible = false
	refreshMenuState()
	task.defer(rebuildCharacterPreview)
	if LoadingState.isActive("respawn") then
		LoadingState.finish("respawn")
	end
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	hum.Died:Connect(function()
		setContainerMode("None")
		deathScore.Text = "Score: " .. tostring(player:GetAttribute("Score") or 0)
		deathScreen.Visible = true
		refreshMenuState()
	end)
end

if player.Character then hookCharacter(player.Character) end
player.CharacterAdded:Connect(hookCharacter)
player.CharacterAppearanceLoaded:Connect(function()
	task.defer(rebuildCharacterPreview)
end)
player:GetAttributeChangedSignal("SkinPreset"):Connect(function()
	task.delay(0.25, rebuildCharacterPreview)
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if ClientSettings.isCapturingBind()
		or GuiService.MenuIsOpen
		or player:GetAttribute("GameMode") ~= "Playing"
		or deathScreen.Visible
		or InventoryState.isFrontMenuOpen()
		or InventoryState.isPauseMenuOpen()
		or InventoryState.isPlayerInteractOpen()
		or InventoryState.isLoadingOpen()
	then
		return
	end
	if UserInputService:GetFocusedTextBox() then return end
	local blockMouse1Ui = processed
		and input.UserInputType == Enum.UserInputType.MouseButton1
		and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter
	if blockMouse1Ui then return end

	if ClientSettings.matchesInput("inventory", input) then
		if currentMode ~= "None" then
			cancelQuickCraft()
			hoveredSlotIndex = nil
			hoveredTarget = nil
			setContainerMode("None")
		elseif not InventoryState.isMenuOpen() then
			setContainerMode("Inventory")
		end
	elseif currentMode ~= "None" and ClientSettings.matchesInput("drop", input) then
		local ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
		local aimDir = getDropAimDir()
		if hoveredTarget and hoveredTarget.kind == "slot" and hoveredTarget.index and InventoryState.getSlot(hoveredTarget.index) ~= nil then
			InventoryState.dropSlot(hoveredTarget.index, ctrl, aimDir)
		elseif hoveredTarget and hoveredTarget.kind == "chest" and hoveredTarget.index then
			local snap = InventoryState.getChest()
			if snap and snap.slots[tostring(hoveredTarget.index)] then
				InventoryState.dropChestSlot(snap.key, hoveredTarget.index, ctrl, aimDir)
			end
		elseif hoveredSlotIndex ~= nil and InventoryState.getSlot(hoveredSlotIndex) ~= nil then
			InventoryState.dropSlot(hoveredSlotIndex, ctrl, aimDir)
		elseif InventoryState.getCarried() ~= nil then
			InventoryState.dropCarried(not ctrl, aimDir)
		end
	elseif currentMode ~= "None" and ClientSettings.matchesInput("swapOffhand", input) then
		if hoveredTarget and hoveredTarget.kind == "slot" and hoveredTarget.index then
			InventoryState.swapOffhand(hoveredTarget.index)
		elseif hoveredSlotIndex ~= nil then
			InventoryState.swapOffhand(hoveredSlotIndex)
		end
	elseif currentMode ~= "None" and hoveredTarget then
		local hotbarSlot = ClientSettings.getHotbarSlotForInput(input)
		if hotbarSlot then
			if hoveredTarget.kind == "slot" and hoveredTarget.index and hoveredTarget.index ~= hotbarSlot then
				InventoryState.swapWithHotbar(hotbarSlot, "inv", hoveredTarget.index)
			elseif hoveredTarget.kind == "chest" and hoveredTarget.index then
				local snap = InventoryState.getChest()
				if snap then
					InventoryState.swapWithHotbar(hotbarSlot, "chest", hoveredTarget.index, "Chest", snap.key)
				end
			elseif hoveredTarget.kind == "furnace" and hoveredTarget.furnaceKey and hoveredTarget.furnaceKey ~= "output" then
				local snap = InventoryState.getFurnace()
				if snap then
					InventoryState.swapWithHotbar(hotbarSlot, "furnace", hoveredTarget.furnaceKey, "Furnace", snap.key)
				end
			end
			return
		end
	end
	if input.KeyCode == Enum.KeyCode.F4 and AdminConfig.isAdminUserId(player.UserId) then
		InventoryState.toggleCreative()
	elseif input.KeyCode == Enum.KeyCode.Escape and currentMode ~= "None" then
		cancelQuickCraft()
		hoveredSlotIndex = nil
		hoveredTarget = nil
		setContainerMode("None")
	end
end)

local RARITY_COLORS: { [string]: Color3 } = {
	uncommon = rgb(255, 255, 85),
	rare = rgb(85, 255, 255),
	epic = rgb(255, 85, 255),
}

local function showTooltipBox(gx: number, gy: number, titleText: string, sub: string, titleColor: Color3)
	local lines = string.split(sub, "\n")
	local maxSubLen = 0
	for _, ln in lines do
		if #ln > maxSubLen then maxSubLen = #ln end
	end
	local titleW = #titleText * 6 + 8
	local subW = if sub ~= "" then maxSubLen * 5 + 8 else 0
	local w = math.max(titleW, subW, 48)
	local subLines = if sub ~= "" then #lines else 0
	local subH = subLines * 10
	local h = if sub ~= "" then (16 + subH) else 16
	tipTitle.Text = titleText
	tipTitle.TextColor3 = titleColor
	tipSub.Text = sub
	tipSub.Visible = sub ~= ""
	tipBox.Size = UDim2.fromOffset(w, h)
	tipInnerBorder.Size = UDim2.fromOffset(w - 2, h - 2)
	tipBg.Size = UDim2.fromOffset(w - 4, h - 4)
	tipTitle.Size = UDim2.fromOffset(w - 8, 9)
	tipSub.Size = UDim2.fromOffset(w - 8, math.max(9, subH))
	local tx = math.min(gx + 8, math.floor(root.AbsoluteSize.X / uiScaleVal) - w - 2)
	local ty = math.max(2, gy - h - 4)
	tipBox.Position = UDim2.fromOffset(tx, ty)
	tipBox.Visible = true
end

GuiService.MenuOpened:Connect(function()
	syncCursorState(false)
end)
GuiService.MenuClosed:Connect(function()
	syncCursorState(true)
end)
GuiService:GetPropertyChangedSignal("MenuIsOpen"):Connect(function()
	syncCursorState(not GuiService.MenuIsOpen)
end)
UserInputService.WindowFocused:Connect(function()
	syncCursorState(true)
end)
player:GetAttributeChangedSignal("GameMode"):Connect(function()
	syncCursorState(true)
end)
player:GetAttributeChangedSignal("IsSleeping"):Connect(function()
	syncCursorState(true)
end)

RunService:BindToRenderStep("McMenuCursor", Enum.RenderPriority.Last.Value, function()
	local touchPrimary = ClientSettings.isTouchscreenActive(ResponsiveUI.isTouchPrimary())
	syncCursorState(false)

	if currentMode == "None" then
		hoveredSlotIndex = nil
		carriedHolder.Visible = false
		tipBox.Visible = false
		return
	end
	local mouse = UserInputService:GetMouseLocation()
	local gx = math.floor(mouse.X / uiScaleVal)
	local gy = math.floor(mouse.Y / uiScaleVal)

	if currentMode == "Inventory" and previewChar and not touchPrimary then
		local boxCenter = pBox.AbsolutePosition + pBox.AbsoluteSize * 0.5
		local relX = math.clamp((mouse.X - boxCenter.X) / math.max(1, pBox.AbsoluteSize.X * 1.4), -1, 1)
		local relY = math.clamp((mouse.Y - boxCenter.Y) / math.max(1, pBox.AbsoluteSize.Y * 1.4), -1, 1)
		local yaw = relX * math.rad(32)
		local pitch = -relY * math.rad(22)
		previewChar:PivotTo(CFrame.Angles(0, yaw * 0.45, 0))
		if previewWaist then
			(previewWaist :: any).Transform = CFrame.Angles(pitch * 0.2, yaw * 0.25, 0)
		end
		if previewNeck then
			(previewNeck :: any).Transform = CFrame.Angles(pitch * 0.85, yaw * 0.5, 0)
		end
	end

	local carried = InventoryState.getCarried()
	carriedHolder.Visible = carried ~= nil and not gestureCtrl.isDragging()
	carriedHolder.Position = UDim2.fromOffset(gx - 8, if touchPrimary then math.max(2, gy - 18) else gy - 8)

	local info = if hoverProvider and not carried then hoverProvider() else nil
	if info then
		local tTitle, tSub, tColor = WorkstationUI.buildTooltipLines(info :: any, info.customTitle, info.customSub)
		showTooltipBox(gx, gy, tTitle, tSub or "", info.customColor or tColor or rgb(255, 255, 255))
	else
		tipBox.Visible = false
	end
end)
