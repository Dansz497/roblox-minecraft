--!strict
-- Minecraft 1.21.1 Recipe Book + Item Catalog drawer (RecipeBookComponent.java & RecipeBookPage.java).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local RecipeData = require(ReplicatedStorage.Shared.data.RecipeData)
local HudSprites = require(script.Parent.HudSprites)
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)
local ResponsiveUI = require(script.Parent.ResponsiveUI)
local InventoryState = require(script.Parent.Parent.state.InventoryState)

export type RecipeTabId = "All" | "Gear" | "Blocks" | "Misc" | "Items"

export type TooltipInfo = { itemId: number, count: number, durability: number? }

export type RecipeBookCallbacks = {
	player: Player,
	createMcPanel: (parent: GuiObject, x: number, y: number, w: number, h: number, bg: Color3?) -> Frame,
	createText: (parent: GuiObject, x: number, y: number, w: number, h: number, str: string, col: Color3, sz: number?, align: Enum.TextXAlignment?) -> TextLabel,
	getGridSize: () -> number,
	isFurnaceMode: () -> boolean,
	getUiScale: () -> number,
	onHoverChanged: (provider: (() -> TooltipInfo?)?) -> (),
	onRecipeSelected: (recipeIndex: number, recipe: RecipeData.Recipe, isCraftable: boolean, fits: boolean) -> (),
	onClearGhost: () -> (),
	onCatalogDropAtScreenPos: ((itemId: number, count: number, screenPos: Vector2, fromInput: boolean) -> boolean)?,
}

type DisplayEntry = {
	kind: "recipe" | "smelt",
	recipeIndex: number,
	recipe: RecipeData.Recipe?,
	smeltInputId: number?,
	smeltResultId: number?,
	resultId: number,
	resultCount: number,
	craftable: boolean,
	fits: boolean,
	category: "Gear" | "Blocks" | "Misc",
}

local ITEMS_PER_PAGE = 20
local POOL_COLS = 6
local POOL_PITCH = 19
local POOL_SIZE = 48

local rgb = Color3.fromRGB
local box = HudSprites.box

local TAB_DEFS: { { id: RecipeTabId, iconItemId: number, title: string } } = {
	{ id = "All", iconItemId = 15, title = "Search All" },
	{ id = "Gear", iconItemId = 103, title = "Equipment" },
	{ id = "Blocks", iconItemId = 4, title = "Blocks" },
	{ id = "Misc", iconItemId = 210, title = "Misc & Food" },
	{ id = "Items", iconItemId = 204, title = "Items Catalog" },
}

local RecipeBookUI = {}

function RecipeBookUI.create(parentAnchor: Frame, cb: RecipeBookCallbacks)
	local ALL_ITEM_IDS = InventoryTypes.AllIds
	local panel = cb.createMcPanel(parentAnchor, -150, -83, 147, 166)
	panel.Name = "RecipeBookPanel"
	panel.ZIndex = 2
	panel.Active = true
	panel.Visible = false

	local currentTab: RecipeTabId = "All"
	local craftableOnly = false
	local searchQuery = ""
	local currentPage = 0
	local totalPages = 1
	local selectedEntryKey: string? = nil

	local displayEntries: { DisplayEntry } = {}
	local filteredItemIds: { number } = ALL_ITEM_IDS
	local poolItemIds: { [number]: number? } = {}

	-- Search header (RecipeBookComponent.java:101)
	local searchIcon = Instance.new("ImageLabel")
	searchIcon.BorderSizePixel = 0
	searchIcon.BackgroundTransparency = 1
	searchIcon.Position = UDim2.fromOffset(7, 11)
	searchIcon.Size = UDim2.fromOffset(12, 12)
	searchIcon.ZIndex = 5
	searchIcon.Parent = panel
	if not McTexturePack.applyGuiSprite(searchIcon, "icon_search") then
		cb.createText(panel, 7, 13, 12, 10, "?", rgb(70, 70, 70), 8, Enum.TextXAlignment.Center).ZIndex = 5
	end

	local searchBg = box(panel, 21, 11, 86, 13, rgb(32, 32, 32))
	searchBg.ZIndex = 4
	local searchBox = Instance.new("TextBox")
	searchBox.Position = UDim2.fromOffset(3, 1)
	searchBox.Size = UDim2.fromOffset(80, 11)
	searchBox.BackgroundTransparency = 1
	searchBox.Font = Enum.Font.Arcade
	searchBox.TextSize = 8
	searchBox.TextColor3 = rgb(255, 255, 255)
	searchBox.PlaceholderText = "Search..."
	searchBox.PlaceholderColor3 = rgb(140, 140, 140)
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.ClearTextOnFocus = false
	searchBox.Text = ""
	searchBox.ZIndex = 5
	searchBox.Parent = searchBg

	-- Craftable Filter Button (RecipeBookComponent.java:109)
	local filterHolder = box(panel, 112, 10, 26, 16, rgb(92, 138, 72))
	filterHolder.BackgroundTransparency = 1
	filterHolder.ZIndex = 5
	local filterImg = Instance.new("ImageLabel")
	filterImg.BorderSizePixel = 0
	filterImg.BackgroundTransparency = 1
	filterImg.Size = UDim2.fromScale(1, 1)
	filterImg.ZIndex = 5
	filterImg.Parent = filterHolder
	local filterFallback = cb.createText(filterHolder, 0, 4, 26, 9, "All", rgb(255, 255, 255), 7, Enum.TextXAlignment.Center)
	filterFallback.ZIndex = 6
	local filterBtn = Instance.new("TextButton")
	filterBtn.Size = UDim2.fromScale(1, 1)
	filterBtn.BackgroundTransparency = 1
	filterBtn.Text = ""
	filterBtn.ZIndex = 7
	filterBtn.Parent = filterHolder

	local function refreshFilterVisual()
		local showFilter = currentTab ~= "Items" and not cb.isFurnaceMode()
		filterHolder.Visible = showFilter
		if not showFilter then
			return
		end
		local spriteKey = if craftableOnly then "recipe_filter_on" else "recipe_filter_off"
		if McTexturePack.applyGuiSprite(filterImg, spriteKey) then
			filterHolder.BackgroundTransparency = 1
			filterFallback.Visible = false
		else
			filterHolder.BackgroundTransparency = 0
			filterHolder.BackgroundColor3 = if craftableOnly then rgb(74, 152, 62) else rgb(115, 115, 115)
			filterFallback.Text = if craftableOnly then "Can" else "All"
			filterFallback.Visible = true
		end
	end

	-- 5x4 Recipe Page Grid (RecipeBookPage.java:53-55)
	local recipeGridContainer = box(panel, 0, 28, 147, 134, rgb(0, 0, 0))
	recipeGridContainer.BackgroundTransparency = 1
	recipeGridContainer.ZIndex = 3
	local rebuild: () -> ()

	type RecipeCell = {
		root: Frame,
		bgImg: ImageLabel,
		view: HudSprites.SlotDisplay,
		btn: TextButton,
		selBorder: UIStroke,
		entryIdx: number?,
	}
	local recipeCells: { RecipeCell } = {}

	local infoLbl = cb.createText(recipeGridContainer, 8, 104, 131, 11, "Tap recipe to fill", rgb(60, 60, 60), 7, Enum.TextXAlignment.Center)
	infoLbl.TextTruncate = Enum.TextTruncate.AtEnd
	infoLbl.ZIndex = 5

	-- Pagination buttons (RecipeBookPage.java:57-60)
	local prevHolder = box(recipeGridContainer, 36, 116, 12, 17, rgb(120, 120, 120))
	prevHolder.BackgroundTransparency = 1
	prevHolder.ZIndex = 5
	local prevImg = Instance.new("ImageLabel")
	prevImg.BorderSizePixel = 0
	prevImg.BackgroundTransparency = 1
	prevImg.Size = UDim2.fromScale(1, 1)
	prevImg.ZIndex = 5
	prevImg.Parent = prevHolder
	if not McTexturePack.applyGuiSprite(prevImg, "recipe_prev") then
		cb.createText(prevHolder, 0, 4, 12, 9, "<", rgb(40, 40, 40), 8, Enum.TextXAlignment.Center).ZIndex = 6
	end
	local prevBtn = Instance.new("TextButton")
	prevBtn.Size = UDim2.fromScale(1, 1)
	prevBtn.BackgroundTransparency = 1
	prevBtn.Text = ""
	prevBtn.ZIndex = 7
	prevBtn.Parent = prevHolder

	local pageLbl = cb.createText(recipeGridContainer, 50, 120, 47, 9, "1 / 1", rgb(255, 255, 255), 8, Enum.TextXAlignment.Center)
	pageLbl.TextStrokeTransparency = 0.25
	pageLbl.TextStrokeColor3 = rgb(0, 0, 0)
	pageLbl.ZIndex = 5

	local nextHolder = box(recipeGridContainer, 99, 116, 12, 17, rgb(120, 120, 120))
	nextHolder.BackgroundTransparency = 1
	nextHolder.ZIndex = 5
	local nextImg = Instance.new("ImageLabel")
	nextImg.BorderSizePixel = 0
	nextImg.BackgroundTransparency = 1
	nextImg.Size = UDim2.fromScale(1, 1)
	nextImg.ZIndex = 5
	nextImg.Parent = nextHolder
	if not McTexturePack.applyGuiSprite(nextImg, "recipe_next") then
		cb.createText(nextHolder, 0, 4, 12, 9, ">", rgb(40, 40, 40), 8, Enum.TextXAlignment.Center).ZIndex = 6
	end
	local nextBtn = Instance.new("TextButton")
	nextBtn.Size = UDim2.fromScale(1, 1)
	nextBtn.BackgroundTransparency = 1
	nextBtn.Text = ""
	nextBtn.ZIndex = 7
	nextBtn.Parent = nextHolder

	-- Items Catalog Container (replaces old bottom "Items" bar)
	local itemsContainer = box(panel, 0, 28, 147, 134, rgb(0, 0, 0))
	itemsContainer.BackgroundTransparency = 1
	itemsContainer.ZIndex = 3
	itemsContainer.Visible = false

	local catalogScroll = Instance.new("ScrollingFrame")
	catalogScroll.Position = UDim2.fromOffset(10, 2)
	catalogScroll.Size = UDim2.fromOffset(127, 114)
	catalogScroll.BackgroundColor3 = rgb(85, 85, 85)
	catalogScroll.BorderSizePixel = 0
	catalogScroll.ScrollBarThickness = 5
	catalogScroll.ScrollBarImageColor3 = rgb(198, 198, 198)
	catalogScroll.CanvasSize = UDim2.fromOffset(0, 0)
	catalogScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	catalogScroll.ElasticBehavior = Enum.ElasticBehavior.Never
	catalogScroll.ClipsDescendants = true
	catalogScroll.Active = true
	catalogScroll.ZIndex = 4
	catalogScroll.Parent = itemsContainer

	local itemsHintLbl = cb.createText(itemsContainer, 8, 120, 131, 10, "Browse (/gamemode creative)", rgb(72, 72, 72), 7, Enum.TextXAlignment.Center)
	itemsHintLbl.ZIndex = 5

	local poolSlots: { { frame: Frame, view: HudSprites.SlotDisplay, btn: TextButton } } = {}

	local function canGiveCatalog(): boolean
		return AdminConfig.isCreative(cb.player)
	end

	local function refreshItemsHint()
		itemsHintLbl.Text = if canGiveCatalog()
			then string.format("Creative (%d): Tap +1 / RClick x64", #filteredItemIds)
			else string.format("Items (%d) · /gamemode c", #filteredItemIds)
	end

	local function refreshItemsPool()
		local total = #filteredItemIds
		local winH = catalogScroll.AbsoluteWindowSize.Y
		local s = if winH > 0 then winH / catalogScroll.Size.Y.Offset else math.max(1, cb.getUiScale())
		local topRow = math.max(0, math.floor((catalogScroll.CanvasPosition.Y / s) / POOL_PITCH))
		local startIdx = topRow * POOL_COLS
		for p = 1, POOL_SIZE do
			local slot = poolSlots[p]
			local listIdx = startIdx + p
			local itemId = if listIdx <= total then filteredItemIds[listIdx] else nil
			poolItemIds[p] = itemId
			if itemId then
				local zero = listIdx - 1
				local row = math.floor(zero / POOL_COLS)
				local col = zero % POOL_COLS
				slot.frame.Position = UDim2.fromOffset(col * POOL_PITCH + 2, row * POOL_PITCH + 2)
				slot.frame.Visible = true
				HudSprites.updateSlotContent(slot.view, itemId, 1, nil, InventoryTypes.Items)
			else
				slot.frame.Visible = false
			end
		end
	end

	local catalogDragHolder = box(panel, 0, 0, 16, 16, rgb(0, 0, 0))
	catalogDragHolder.BackgroundTransparency = 1
	catalogDragHolder.ZIndex = 75
	catalogDragHolder.Visible = false
	local catalogDragView = HudSprites.createSlotContent(catalogDragHolder, 75)

	local catDragInput: InputObject? = nil
	local catDragItemId: number? = nil
	local catDragStart = Vector2.zero
	local catDraggingActive = false
	local catDragCanceled = false
	local lastCatDragEndedAt = 0

	local function updateCatalogDragPos(screenPos: Vector2)
		local s = math.max(0.25, cb.getUiScale())
		local relX = (screenPos.X - panel.AbsolutePosition.X) / s
		local relY = (screenPos.Y - panel.AbsolutePosition.Y) / s
		catalogDragHolder.Position = UDim2.fromOffset(math.floor(relX - 8), math.floor(relY - 18))
	end

	local function finishCatalogDrag(screenPos: Vector2)
		local itemId = catDragItemId
		local wasDragging = catDraggingActive
		catDragInput = nil
		catDragItemId = nil
		catDraggingActive = false
		catDragCanceled = false
		catalogDragHolder.Visible = false
		if wasDragging and itemId and cb.onCatalogDropAtScreenPos then
			lastCatDragEndedAt = os.clock()
			local def = InventoryTypes.Items[itemId]
			local qty = if def then (def.maxStack or 64) else 64
			cb.onCatalogDropAtScreenPos(itemId, qty, screenPos, true)
		end
	end

	UserInputService.InputChanged:Connect(function(input)
		if not catDragInput or catDragCanceled then return end
		local matches = (input == catDragInput)
			or (catDragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
		if not matches then return end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		local delta = pos - catDragStart
		if not catDraggingActive then
			if math.abs(delta.Y) > 12 and math.abs(delta.Y) > math.abs(delta.X) * 1.2 then
				catDragCanceled = true
				return
			elseif delta.X > 10 or delta.Magnitude > 14 then
				local itemId = catDragItemId
				if itemId and canGiveCatalog() then
					catDraggingActive = true
					local def = InventoryTypes.Items[itemId]
					HudSprites.updateSlotContent(catalogDragView, itemId, if def then (def.maxStack or 64) else 64, nil, InventoryTypes.Items)
					catalogDragHolder.Visible = true
				else
					catDragCanceled = true
					return
				end
			end
		end
		if catDraggingActive then
			updateCatalogDragPos(pos)
		end
	end)

	UserInputService.TouchMoved:Connect(function(input)
		if not catDragInput or catDragCanceled or input ~= catDragInput then return end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		local delta = pos - catDragStart
		if not catDraggingActive then
			if math.abs(delta.Y) > 12 and math.abs(delta.Y) > math.abs(delta.X) * 1.2 then
				catDragCanceled = true
				return
			elseif delta.X > 10 or delta.Magnitude > 14 then
				local itemId = catDragItemId
				if itemId and canGiveCatalog() then
					catDraggingActive = true
					local def = InventoryTypes.Items[itemId]
					HudSprites.updateSlotContent(catalogDragView, itemId, if def then (def.maxStack or 64) else 64, nil, InventoryTypes.Items)
					catalogDragHolder.Visible = true
				else
					catDragCanceled = true
					return
				end
			end
		end
		if catDraggingActive then
			updateCatalogDragPos(pos)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if catDragInput and (input == catDragInput or (catDragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
			finishCatalogDrag(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)

	UserInputService.TouchEnded:Connect(function(input)
		if catDragInput and input == catDragInput then
			finishCatalogDrag(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)

	for p = 1, POOL_SIZE do
		local f = box(catalogScroll, 0, 0, 18, 18, rgb(139, 139, 139))
		f.BackgroundTransparency = 1
		f.ZIndex = 4
		f.Visible = false
		local sbg = Instance.new("ImageLabel")
		sbg.BorderSizePixel = 0
		sbg.BackgroundTransparency = 1
		sbg.Size = UDim2.fromScale(1, 1)
		sbg.ZIndex = 4
		sbg.Parent = f
		if not McTexturePack.applyGuiSprite(sbg, "slot") then
			f.BackgroundTransparency = 0
		end
		local holder = box(f, 1, 1, 16, 16, rgb(0, 0, 0))
		holder.BackgroundTransparency = 1
		holder.ZIndex = 5
		local view = HudSprites.createSlotContent(holder, 5)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromScale(1, 1)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.ZIndex = 7
		btn.Parent = f

		local hoverFn = function(): TooltipInfo?
			local id = poolItemIds[p]
			return if id then { itemId = id, count = 1 } else nil
		end
		btn.MouseEnter:Connect(function() cb.onHoverChanged(hoverFn) end)
		btn.MouseLeave:Connect(function() cb.onHoverChanged(nil) end)
		btn.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			local itemId = poolItemIds[p]
			if not itemId or not canGiveCatalog() then return end
			catDragInput = input
			catDragItemId = itemId
			catDragStart = Vector2.new(input.Position.X, input.Position.Y)
			catDraggingActive = false
			catDragCanceled = false
		end)
		ResponsiveUI.bindActivate(btn, function()
			if (os.clock() - lastCatDragEndedAt) < 0.16 or catDraggingActive then return end
			local itemId = poolItemIds[p]
			if not itemId or not canGiveCatalog() then return end
			local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			local def = InventoryTypes.Items[itemId]
			InventoryState.catalogGive(itemId, if shift and def then def.maxStack else 1)
		end, function()
			if (os.clock() - lastCatDragEndedAt) < 0.16 or catDraggingActive then return end
			local itemId = poolItemIds[p]
			if not itemId or not canGiveCatalog() then return end
			local def = InventoryTypes.Items[itemId]
			InventoryState.catalogGive(itemId, if def then def.maxStack else 64)
		end)
		poolSlots[p] = { frame = f, view = view, btn = btn }
	end

	catalogScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(refreshItemsPool)
	catalogScroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(refreshItemsPool)
	ResponsiveUI.enableTouchScroll(catalogScroll, refreshItemsPool)

	local lastGridSwipeAt = 0
	local function refreshRecipePage()
		totalPages = math.max(1, math.ceil(#displayEntries / ITEMS_PER_PAGE))
		if currentPage >= totalPages then
			currentPage = totalPages - 1
		end
		if currentPage < 0 then
			currentPage = 0
		end

		local offset = currentPage * ITEMS_PER_PAGE
		for i = 1, ITEMS_PER_PAGE do
			local cell = recipeCells[i]
			local eIdx = offset + i
			local entry = if eIdx <= #displayEntries then displayEntries[eIdx] else nil
			cell.entryIdx = if entry then eIdx else nil
			if entry then
				cell.root.Visible = true
				HudSprites.updateSlotContent(cell.view, entry.resultId, entry.resultCount, nil, InventoryTypes.Items)
				local spriteKey = if entry.craftable then "recipe_slot_ok" else "recipe_slot_no"
				if not McTexturePack.applyGuiSprite(cell.bgImg, spriteKey) then
					cell.root.BackgroundTransparency = 0
					cell.root.BackgroundColor3 = if entry.craftable then rgb(98, 138, 86) else rgb(120, 82, 82)
				else
					cell.root.BackgroundTransparency = 1
				end
				local eKey = entry.kind .. ":" .. tostring(entry.recipeIndex)
				cell.selBorder.Enabled = (selectedEntryKey == eKey)
			else
				cell.root.Visible = false
				cell.selBorder.Enabled = false
			end
		end

		prevHolder.Visible = totalPages > 1 and currentPage > 0
		nextHolder.Visible = totalPages > 1 and currentPage < totalPages - 1
		pageLbl.Text = string.format("%d / %d", currentPage + 1, totalPages)
	end

	for i = 1, ITEMS_PER_PAGE do
		local zero = i - 1
		local col = zero % 5
		local row = math.floor(zero / 5)
		local rootCell = box(recipeGridContainer, 11 + col * 25, 2 + row * 25, 25, 25, rgb(139, 139, 139))
		rootCell.BackgroundTransparency = 1
		rootCell.ZIndex = 4

		local bgImg = Instance.new("ImageLabel")
		bgImg.BorderSizePixel = 0
		bgImg.BackgroundTransparency = 1
		bgImg.Size = UDim2.fromScale(1, 1)
		bgImg.ZIndex = 4
		bgImg.Parent = rootCell

		local selBorder = Instance.new("UIStroke")
		selBorder.Color = rgb(255, 235, 95)
		selBorder.Thickness = 1.5
		selBorder.Enabled = false
		selBorder.Parent = rootCell

		local holder = box(rootCell, 4, 4, 16, 16, rgb(0, 0, 0))
		holder.BackgroundTransparency = 1
		holder.ZIndex = 5
		local view = HudSprites.createSlotContent(holder, 5)

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromScale(1, 1)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.ZIndex = 7
		btn.Parent = rootCell

		local cell: RecipeCell = {
			root = rootCell,
			bgImg = bgImg,
			view = view,
			btn = btn,
			selBorder = selBorder,
			entryIdx = nil,
		}
		local hoverFn = function(): TooltipInfo?
			local e = cell.entryIdx and displayEntries[cell.entryIdx]
			return if e then { itemId = e.resultId, count = e.resultCount } else nil
		end
		btn.MouseEnter:Connect(function() cb.onHoverChanged(hoverFn) end)
		btn.MouseLeave:Connect(function() cb.onHoverChanged(nil) end)

		ResponsiveUI.bindActivate(btn, function()
			if (os.clock() - lastGridSwipeAt) < 0.16 then return end
			local e = cell.entryIdx and displayEntries[cell.entryIdx]
			if not e then return end
			selectedEntryKey = e.kind .. ":" .. tostring(e.recipeIndex)
			local resDef = InventoryTypes.Items[e.resultId]
			local resName = if resDef then resDef.displayName else ("Item #" .. tostring(e.resultId))
			if e.kind == "smelt" and e.smeltInputId then
				local inDef = InventoryTypes.Items[e.smeltInputId]
				local inName = if inDef then inDef.displayName else "?"
				infoLbl.Text = string.format("%s <- Smelt %s", resName, inName)
			elseif e.recipe then
				if not e.fits then
					infoLbl.Text = string.format("Needs 3x3 Table: %s", resName)
				else
					local summary = RecipeData.formatIngredientsSummary(e.recipe)
					infoLbl.Text = if e.craftable
						then string.format("%s (%s)", resName, summary)
						else string.format("Need: %s", summary)
				end
				cb.onRecipeSelected(e.recipeIndex, e.recipe, e.craftable, e.fits)
			end
			refreshRecipePage()
		end)
		recipeCells[i] = cell
	end

	ResponsiveUI.bindActivate(prevBtn, function()
		if currentPage > 0 then
			currentPage -= 1
			refreshRecipePage()
		end
	end)
	ResponsiveUI.bindActivate(nextBtn, function()
		if currentPage < totalPages - 1 then
			currentPage += 1
			refreshRecipePage()
		end
	end)

	-- Touch swipe anywhere across recipe book grid to turn pages cleanly on mobile
	do
		local gridSwipeInput: InputObject? = nil
		local gridSwipeStart = Vector2.zero
		UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch or gridSwipeInput ~= nil then
				return
			end
			if not ResponsiveUI.isHierarchyVisible(recipeGridContainer) then
				return
			end
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			local sg = recipeGridContainer:FindFirstAncestorOfClass("ScreenGui")
			local igInset = sg ~= nil and sg.IgnoreGuiInset == true
			if ResponsiveUI.isPointInGui(recipeGridContainer, pos, igInset, true) then
				gridSwipeInput = input
				gridSwipeStart = pos
			end
		end)
		local function handleGridSwipeEnd(input: InputObject)
			if gridSwipeInput ~= input then
				return
			end
			gridSwipeInput = nil
			if not ResponsiveUI.isHierarchyVisible(recipeGridContainer) then
				return
			end
			local delta = Vector2.new(input.Position.X, input.Position.Y) - gridSwipeStart
			if math.abs(delta.X) < 24 and math.abs(delta.Y) < 24 then
				return
			end
			lastGridSwipeAt = os.clock()
			local primary = if math.abs(delta.X) >= math.abs(delta.Y) then delta.X else delta.Y
			if primary < 0 then
				if currentPage < totalPages - 1 then
					currentPage += 1
					refreshRecipePage()
				end
			else
				if currentPage > 0 then
					currentPage -= 1
					refreshRecipePage()
				end
			end
		end
		UserInputService.TouchEnded:Connect(handleGridSwipeEnd)
		UserInputService.InputEnded:Connect(handleGridSwipeEnd)
	end

	-- Left Side Category Tabs (RecipeBookTabButton.java)
	local tabWidgets: { [RecipeTabId]: { root: Frame, bg: ImageLabel } } = {}
	for i, def in TAB_DEFS do
		local yPos = 4 + (i - 1) * 28
		local tabFrame = box(panel, -26, yPos, 29, 27, rgb(160, 160, 160))
		tabFrame.BackgroundTransparency = 1
		tabFrame.ZIndex = 1
		local tabBg = Instance.new("ImageLabel")
		tabBg.BorderSizePixel = 0
		tabBg.BackgroundTransparency = 1
		tabBg.Size = UDim2.fromScale(1, 1)
		tabBg.ZIndex = 1
		tabBg.Parent = tabFrame

		local iconHolder = box(tabFrame, 7, 5, 16, 16, rgb(0, 0, 0))
		iconHolder.BackgroundTransparency = 1
		iconHolder.ZIndex = 3
		local iconView = HudSprites.createSlotContent(iconHolder, 3)
		HudSprites.updateSlotContent(iconView, def.iconItemId, 1, nil, InventoryTypes.Items)

		local tabBtn = Instance.new("TextButton")
		tabBtn.Size = UDim2.fromScale(1, 1)
		tabBtn.BackgroundTransparency = 1
		tabBtn.Text = ""
		tabBtn.ZIndex = 5
		tabBtn.Parent = tabFrame
		tabWidgets[def.id] = { root = tabFrame, bg = tabBg }

		ResponsiveUI.bindActivate(tabBtn, function()
			if currentTab ~= def.id then
				currentTab = def.id
				currentPage = 0
				cb.onClearGhost()
			end
			rebuild()
		end)
		tabBtn:SetAttribute("TabId", def.id)
	end

	local function updateTabsVisual()
		for _, def in TAB_DEFS do
			local w = tabWidgets[def.id]
			local sel = def.id == currentTab
			w.root.Position = UDim2.fromOffset(if sel then -29 else -26, w.root.Position.Y.Offset)
			w.root.Size = UDim2.fromOffset(if sel then 32 else 29, 27)
			w.root.ZIndex = if sel then 3 else 1
			local sprite = if sel then "recipe_tab_sel" else "recipe_tab"
			if McTexturePack.applyGuiSprite(w.bg, sprite) then
				w.root.BackgroundTransparency = 1
			else
				w.root.BackgroundTransparency = 0
				w.root.BackgroundColor3 = if sel then rgb(198, 198, 198) else rgb(140, 140, 140)
			end
		end
	end

	local function matchesQuery(itemId: number, q: string): boolean
		if q == "" then return true end
		local def = InventoryTypes.Items[itemId]
		if not def then return false end
		return string.find(string.lower(def.displayName), q, 1, true) ~= nil
			or string.find(string.lower(def.name), q, 1, true) ~= nil
	end

	rebuild = function()
		updateTabsVisual()
		refreshFilterVisual()
		local isItems = currentTab == "Items"
		recipeGridContainer.Visible = not isItems
		itemsContainer.Visible = isItems

		local q = string.lower(string.gsub(searchQuery, "^%s*(.-)%s*$", "%1"))

		if isItems then
			if q == "" then
				filteredItemIds = ALL_ITEM_IDS
			else
				local list: { number } = {}
				for _, id in ALL_ITEM_IDS do
					if matchesQuery(id, q) then
						table.insert(list, id)
					end
				end
				filteredItemIds = list
			end
			local rows = math.ceil(#filteredItemIds / POOL_COLS)
			catalogScroll.CanvasSize = UDim2.fromOffset(0, rows * POOL_PITCH + 4)
			catalogScroll.CanvasPosition = Vector2.zero
			refreshItemsHint()
			refreshItemsPool()
			return
		end

		local nextList: { DisplayEntry } = {}
		local availCounts = RecipeData.collectAvailableCounts(InventoryState.getAllSlots())

		if cb.isFurnaceMode() and currentTab == "All" then
			local smeltIds: { number } = {}
			for inId in RecipeData.Smelting do
				table.insert(smeltIds, inId)
			end
			table.sort(smeltIds)
			for _, inId in smeltIds do
				local sm = RecipeData.Smelting[inId]
				if matchesQuery(sm.resultId, q) or matchesQuery(inId, q) then
					local hasInput = (availCounts[RecipeData.normalizeTagId(inId)] or 0) > 0
					table.insert(nextList, {
						kind = "smelt",
						recipeIndex = inId,
						smeltInputId = inId,
						smeltResultId = sm.resultId,
						resultId = sm.resultId,
						resultCount = 1,
						craftable = hasInput,
						fits = true,
						category = "Misc",
					})
				end
			end
		else
			local gridSize = cb.getGridSize()
			for idx, recipe in RecipeData.Recipes do
				local cat = RecipeData.getCategory(recipe)
				if currentTab == "All" or cat == currentTab then
					if matchesQuery(recipe.result.itemId, q) then
						local fits = RecipeData.fitsGrid(recipe, gridSize)
						local craftable = fits and RecipeData.canCraftFromCounts(recipe, availCounts, gridSize)
						if not craftableOnly or craftable then
							table.insert(nextList, {
								kind = "recipe",
								recipeIndex = idx,
								recipe = recipe,
								resultId = recipe.result.itemId,
								resultCount = recipe.result.count,
								craftable = craftable,
								fits = fits,
								category = cat,
							})
						end
					end
				end
			end
			table.sort(nextList, function(a, b)
				if a.craftable ~= b.craftable then
					return a.craftable
				end
				if a.fits ~= b.fits then
					return a.fits
				end
				return a.recipeIndex < b.recipeIndex
			end)
		end

		displayEntries = nextList
		refreshRecipePage()
	end

	ResponsiveUI.bindActivate(filterBtn, function()
		craftableOnly = not craftableOnly
		currentPage = 0
		rebuild()
	end)

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = searchBox.Text
		currentPage = 0
		rebuild()
	end)

	cb.player:GetAttributeChangedSignal("CreativeMode"):Connect(function()
		if panel.Visible and currentTab == "Items" then
			refreshItemsHint()
		end
	end)

	local api = {}
	api.panel = panel
	function api.setVisible(vis: boolean)
		panel.Visible = vis
		if vis then
			rebuild()
		end
	end
	function api.isVisible(): boolean
		return panel.Visible
	end
	function api.refresh()
		if panel.Visible then
			rebuild()
		end
	end
	function api.setTab(tab: RecipeTabId)
		if currentTab ~= tab then
			currentTab = tab
			currentPage = 0
		end
		if panel.Visible then
			rebuild()
		end
	end
	function api.containsScreenPoint(pos: Vector2, ignoreInset: boolean, fromInput: boolean): boolean
		if not panel.Visible then
			return false
		end
		if ResponsiveUI.isPointInGui(panel, pos, ignoreInset, fromInput) then
			return true
		end
		for _, w in tabWidgets do
			if ResponsiveUI.isPointInGui(w.root, pos, ignoreInset, fromInput) then
				return true
			end
		end
		return false
	end

	return api
end

return RecipeBookUI
