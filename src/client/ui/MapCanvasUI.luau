--!strict
-- Minecraft 1.21.1 Filled Map HUD card & Cartography Table preview renderer.
-- Uses EditableImage (nearest-neighbor Pixelated 128x128 display) with a 32x32 Frame grid fallback,
-- authentic parchment frame, directional player markers, and Remotes.MapSync + LocalPlayer/InventoryState binding.

local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local ClientSettings = require(script.Parent.Parent.state.ClientSettings)
local InventoryState = require(script.Parent.Parent.state.InventoryState)
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)
local ResponsiveUI = require(script.Parent.ResponsiveUI)

local FILLED_MAP_ID = if InventoryTypes.ByName.filled_map then InventoryTypes.ByName.filled_map.id else 3130
local DEFAULT_GRID = 64
local FALLBACK_GRID = 32
local CARD_SIZE = 144
local CANVAS_SIZE = 128
local CANVAS_OFFSET = 8

local rgb = Color3.fromRGB
local PARCHMENT_OUTER = rgb(146, 120, 74)
local PARCHMENT_BEVEL_LIGHT = rgb(228, 211, 163)
local PARCHMENT_BEVEL_DARK = rgb(168, 141, 90)
local PARCHMENT_PAPER = rgb(214, 196, 145)

export type PlayerMarker = {
	userId: number?,
	name: string?,
	nx: number,
	nz: number,
	yawDeg: number,
	offMap: boolean?,
}

export type MapPayload = {
	mapId: number,
	worldId: string?,
	dimension: string?,
	centerX: number?,
	centerZ: number?,
	scale: number?,
	locked: boolean?,
	mapLocked: boolean?,
	gridSize: number?,
	version: number?,
	pixels: buffer?,
	pixelsHex: string?,
	marker: PlayerMarker?,
	markers: { PlayerMarker }?,
}

export type CanvasView = {
	root: Frame,
	canvasHolder: Frame,
	pixelImg: ImageLabel,
	editable: EditableImage?,
	editableGridSize: number,
	gridContainer: Frame?,
	gridCells: { Frame }?,
	markerPool: { Frame },
	lockBadge: Frame,
	metaLabel: TextLabel,
	destroy: () -> (),
}

export type MapRendererHandle = {
	gui: ScreenGui,
	card: Frame,
	view: CanvasView,
	setMapData: (payload: MapPayload?) -> (),
	refreshVisibility: () -> (),
	destroy: () -> (),
}

local MapCanvasUI = {}

local cachedMaps: { [number]: MapPayload } = {}
local latestMapId: number? = nil
local singletonRenderer: MapRendererHandle? = nil

local function hexNibble(b: number): number
	if b >= 48 and b <= 57 then
		return b - 48
	elseif b >= 97 and b <= 102 then
		return b - 87
	elseif b >= 65 and b <= 70 then
		return b - 55
	end
	return -1
end

local function decodePixelsIntoRgba(mapData: any): (buffer?, number)
	if type(mapData) ~= "table" then
		return nil, DEFAULT_GRID
	end

	local rawBuf = mapData.pixels
	local rawHex = mapData.pixelsHex
	local grid = if type(mapData.gridSize) == "number" and mapData.gridSize > 0
		then math.floor(mapData.gridSize)
		else DEFAULT_GRID

	if typeof(rawBuf) == "buffer" then
		local len = buffer.len(rawBuf)
		local inferred = math.round(math.sqrt(len / 4))
		if inferred > 0 and inferred * inferred * 4 == len then
			return rawBuf, inferred
		end
		-- Support 3-byte RGB buffer if supplied directly
		local inferred3 = math.round(math.sqrt(len / 3))
		if inferred3 > 0 and inferred3 * inferred3 * 3 == len then
			local rgba = buffer.create(inferred3 * inferred3 * 4)
			for i = 0, inferred3 * inferred3 - 1 do
				local src = i * 3
				local dst = i * 4
				buffer.writeu8(rgba, dst, buffer.readu8(rawBuf, src))
				buffer.writeu8(rgba, dst + 1, buffer.readu8(rawBuf, src + 1))
				buffer.writeu8(rgba, dst + 2, buffer.readu8(rawBuf, src + 2))
				buffer.writeu8(rgba, dst + 3, 255)
			end
			return rgba, inferred3
		end
	elseif type(rawHex) == "string" and #rawHex >= 6 then
		local totalPx = math.floor(#rawHex / 6)
		local inferred = math.round(math.sqrt(totalPx))
		if inferred > 0 then
			grid = inferred
		end
		local count = grid * grid
		local rgba = buffer.create(count * 4)
		local maxCount = math.min(count, totalPx)
		for i = 0, maxCount - 1 do
			local pos = i * 6 + 1
			local c0 = string.byte(rawHex, pos)
			if c0 == 45 then -- '-' = unexplored
				buffer.writeu32(rgba, i * 4, 0)
			else
				local r1 = hexNibble(c0)
				local r2 = hexNibble(string.byte(rawHex, pos + 1))
				local g1 = hexNibble(string.byte(rawHex, pos + 2))
				local g2 = hexNibble(string.byte(rawHex, pos + 3))
				local b1 = hexNibble(string.byte(rawHex, pos + 4))
				local b2 = hexNibble(string.byte(rawHex, pos + 5))
				if r1 >= 0 and r2 >= 0 and g1 >= 0 and g2 >= 0 and b1 >= 0 and b2 >= 0 then
					local dst = i * 4
					buffer.writeu8(rgba, dst, r1 * 16 + r2)
					buffer.writeu8(rgba, dst + 1, g1 * 16 + g2)
					buffer.writeu8(rgba, dst + 2, b1 * 16 + b2)
					buffer.writeu8(rgba, dst + 3, 255)
				end
			end
		end
		return rgba, grid
	end

	return nil, grid
end

local function createFallbackArrow(parent: GuiObject): Frame
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(10, 10)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.ZIndex = 12
	holder.Parent = parent

	-- Crisp Minecraft-style directional triangle pointer (white fill with dark outline)
	local tip = Instance.new("Frame")
	tip.BorderSizePixel = 0
	tip.BackgroundColor3 = rgb(255, 255, 255)
	tip.Size = UDim2.fromOffset(2, 2)
	tip.Position = UDim2.fromOffset(4, 1)
	tip.ZIndex = 13
	tip.Parent = holder

	local mid = Instance.new("Frame")
	mid.BorderSizePixel = 0
	mid.BackgroundColor3 = rgb(255, 255, 255)
	mid.Size = UDim2.fromOffset(4, 3)
	mid.Position = UDim2.fromOffset(3, 3)
	mid.ZIndex = 13
	mid.Parent = holder

	local base = Instance.new("Frame")
	base.BorderSizePixel = 0
	base.BackgroundColor3 = rgb(235, 235, 235)
	base.Size = UDim2.fromOffset(6, 3)
	base.Position = UDim2.fromOffset(2, 6)
	base.ZIndex = 13
	base.Parent = holder

	local stroke = Instance.new("UIStroke")
	stroke.Color = rgb(24, 24, 24)
	stroke.Thickness = 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = base

	return holder
end

local function createMarkerNode(parent: GuiObject): Frame
	local node = Instance.new("Frame")
	node.Name = "PlayerMarker"
	node.BackgroundTransparency = 1
	node.Size = UDim2.fromOffset(12, 12)
	node.AnchorPoint = Vector2.new(0.5, 0.5)
	node.ZIndex = 10
	node.Visible = false
	node.Parent = parent

	local img = Instance.new("ImageLabel")
	img.Name = "Icon"
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Size = UDim2.fromScale(1, 1)
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.ScaleType = Enum.ScaleType.Stretch
	img.ZIndex = 11
	img.Visible = false
	img.Parent = node

	local fb = createFallbackArrow(node)
	fb.Name = "Fallback"
	fb.Position = UDim2.fromScale(0.5, 0.5)

	return node
end

local function createParchmentCard(parent: GuiObject, useScaleSizing: boolean): CanvasView
	local card = Instance.new("Frame")
	card.Name = "FilledMapCard"
	card.BorderSizePixel = 0
	card.BackgroundColor3 = PARCHMENT_OUTER
	if useScaleSizing then
		card.Size = UDim2.fromScale(1, 1)
	else
		card.Size = UDim2.fromOffset(CARD_SIZE, CARD_SIZE)
	end
	card.ZIndex = 1
	card.Parent = parent

	local cornerPad = Instance.new("UIAspectRatioConstraint")
	cornerPad.AspectRatio = 1
	cornerPad.Parent = card

	local bgTex = McTexturePack.getMapDecorationIconContent("map_background")
	if bgTex then
		local bgImg = Instance.new("ImageLabel")
		bgImg.Name = "ParchmentBg"
		bgImg.BackgroundTransparency = 1
		bgImg.BorderSizePixel = 0
		bgImg.Size = UDim2.fromScale(1, 1)
		bgImg.ImageContent = bgTex
		bgImg.ResampleMode = Enum.ResamplerMode.Pixelated
		bgImg.ScaleType = Enum.ScaleType.Stretch
		bgImg.ZIndex = 1
		bgImg.Parent = card
	else
		local outerStroke = Instance.new("UIStroke")
		outerStroke.Color = rgb(58, 45, 25)
		outerStroke.Thickness = 2
		outerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outerStroke.Parent = card

		local bevel = Instance.new("Frame")
		bevel.BorderSizePixel = 0
		bevel.BackgroundColor3 = PARCHMENT_BEVEL_LIGHT
		bevel.Position = UDim2.fromScale(0.02, 0.02)
		bevel.Size = UDim2.fromScale(0.96, 0.96)
		bevel.ZIndex = 1
		bevel.Parent = card

		local paper = Instance.new("Frame")
		paper.BorderSizePixel = 0
		paper.BackgroundColor3 = PARCHMENT_PAPER
		paper.Position = UDim2.fromScale(0.04, 0.04)
		paper.Size = UDim2.fromScale(0.92, 0.92)
		paper.ZIndex = 2
		paper.Parent = card

		local innerStroke = Instance.new("UIStroke")
		innerStroke.Color = PARCHMENT_BEVEL_DARK
		innerStroke.Thickness = 1
		innerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		innerStroke.Parent = paper
	end

	local canvasHolder = Instance.new("Frame")
	canvasHolder.Name = "MapPixels"
	canvasHolder.BackgroundTransparency = 1
	canvasHolder.ClipsDescendants = true
	if useScaleSizing then
		canvasHolder.Position = UDim2.fromScale(CANVAS_OFFSET / CARD_SIZE, CANVAS_OFFSET / CARD_SIZE)
		canvasHolder.Size = UDim2.fromScale(CANVAS_SIZE / CARD_SIZE, CANVAS_SIZE / CARD_SIZE)
	else
		canvasHolder.Position = UDim2.fromOffset(CANVAS_OFFSET, CANVAS_OFFSET)
		canvasHolder.Size = UDim2.fromOffset(CANVAS_SIZE, CANVAS_SIZE)
	end
	canvasHolder.ZIndex = 4
	canvasHolder.Parent = card

	local pixelImg = Instance.new("ImageLabel")
	pixelImg.Name = "EditableMapCanvas"
	pixelImg.BackgroundTransparency = 1
	pixelImg.BorderSizePixel = 0
	pixelImg.Size = UDim2.fromScale(1, 1)
	pixelImg.ResampleMode = Enum.ResamplerMode.Pixelated
	pixelImg.ScaleType = Enum.ScaleType.Stretch
	pixelImg.ZIndex = 5
	pixelImg.Visible = false
	pixelImg.Parent = canvasHolder

	local lockBadge = Instance.new("Frame")
	lockBadge.Name = "LockedBadge"
	lockBadge.BorderSizePixel = 0
	lockBadge.BackgroundColor3 = rgb(52, 52, 58)
	lockBadge.BackgroundTransparency = 0.2
	lockBadge.AnchorPoint = Vector2.new(1, 0)
	lockBadge.Position = UDim2.new(1, -4, 0, 4)
	lockBadge.Size = UDim2.fromOffset(14, 14)
	lockBadge.ZIndex = 15
	lockBadge.Visible = false
	lockBadge.Parent = card

	local lockTxt = Instance.new("TextLabel")
	lockTxt.BackgroundTransparency = 1
	lockTxt.Size = UDim2.fromScale(1, 1)
	lockTxt.Font = Enum.Font.Arcade
	lockTxt.TextSize = 9
	lockTxt.TextColor3 = rgb(255, 224, 110)
	lockTxt.Text = "L"
	lockTxt.ZIndex = 16
	lockTxt.Parent = lockBadge

	local metaLabel = Instance.new("TextLabel")
	metaLabel.Name = "MapMeta"
	metaLabel.BackgroundTransparency = 1
	metaLabel.AnchorPoint = Vector2.new(0, 1)
	metaLabel.Position = UDim2.new(0, 5, 1, -2)
	metaLabel.Size = UDim2.new(1, -10, 0, 10)
	metaLabel.Font = Enum.Font.Arcade
	metaLabel.TextSize = 8
	metaLabel.TextColor3 = rgb(72, 56, 32)
	metaLabel.TextXAlignment = Enum.TextXAlignment.Left
	metaLabel.Text = ""
	metaLabel.ZIndex = 15
	metaLabel.Parent = card

	local view: CanvasView = {
		root = card,
		canvasHolder = canvasHolder,
		pixelImg = pixelImg,
		editable = nil,
		editableGridSize = 0,
		gridContainer = nil,
		gridCells = nil,
		markerPool = {},
		lockBadge = lockBadge,
		metaLabel = metaLabel,
		destroy = function() end,
	}

	view.destroy = function()
		if view.editable then
			pcall(function()
				(view.editable :: EditableImage):Destroy()
			end)
			view.editable = nil
		end
		if view.root and view.root.Parent then
			pcall(function()
				view.root:Destroy()
			end)
		end
	end

	card.Destroying:Connect(function()
		if view.editable then
			pcall(function()
				(view.editable :: EditableImage):Destroy()
			end)
			view.editable = nil
		end
	end)

	return view
end

local function ensureEditable(view: CanvasView, gridSize: number): EditableImage?
	if view.editable and view.editableGridSize == gridSize then
		return view.editable
	end
	if not McTexturePack.isAvailable() then
		return nil
	end
	if view.editable then
		pcall(function()
			(view.editable :: EditableImage):Destroy()
		end)
		view.editable = nil
		view.editableGridSize = 0
	end
	local created: EditableImage? = nil
	local ok = pcall(function()
		local img = AssetService:CreateEditableImage({ Size = Vector2.new(gridSize, gridSize) })
		created = img
		view.pixelImg.ImageContent = Content.fromObject(img)
	end)
	if ok and created then
		view.editable = created
		view.editableGridSize = gridSize
		view.pixelImg.Visible = true
		if view.gridContainer then
			view.gridContainer.Visible = false
		end
		return created
	end
	if created then
		pcall(function()
			(created :: EditableImage):Destroy()
		end)
	end
	return nil
end

local function ensureGridFallback(view: CanvasView): { Frame }
	if view.gridCells and view.gridContainer then
		view.gridContainer.Visible = true
		return view.gridCells
	end
	local container = Instance.new("Frame")
	container.Name = "GridFallback"
	container.BackgroundTransparency = 1
	container.Size = UDim2.fromScale(1, 1)
	container.ZIndex = 5
	container.Parent = view.canvasHolder

	local cells = table.create(FALLBACK_GRID * FALLBACK_GRID)
	local cellScale = 1 / FALLBACK_GRID
	for gz = 0, FALLBACK_GRID - 1 do
		for gx = 0, FALLBACK_GRID - 1 do
			local cell = Instance.new("Frame")
			cell.BorderSizePixel = 0
			cell.BackgroundTransparency = 1
			cell.Position = UDim2.fromScale(gx * cellScale, gz * cellScale)
			cell.Size = UDim2.fromScale(cellScale + 0.001, cellScale + 0.001)
			cell.ZIndex = 5
			cell.Parent = container
			cells[gz * FALLBACK_GRID + gx + 1] = cell
		end
	end

	view.gridContainer = container
	view.gridCells = cells
	view.pixelImg.Visible = false
	return cells
end

local function renderGridFallback(view: CanvasView, rgba: buffer, gridSize: number)
	local cells = ensureGridFallback(view)
	local step = math.max(1, gridSize / FALLBACK_GRID)
	for gz = 0, FALLBACK_GRID - 1 do
		local sy0 = math.floor(gz * step)
		local sy1 = math.min(gridSize - 1, math.floor((gz + 1) * step) - 1)
		if sy1 < sy0 then sy1 = sy0 end
		for gx = 0, FALLBACK_GRID - 1 do
			local sx0 = math.floor(gx * step)
			local sx1 = math.min(gridSize - 1, math.floor((gx + 1) * step) - 1)
			if sx1 < sx0 then sx1 = sx0 end
			local rSum, gSum, bSum, count = 0, 0, 0, 0
			for sy = sy0, sy1 do
				for sx = sx0, sx1 do
					local idx = (sy * gridSize + sx) * 4
					if buffer.readu8(rgba, idx + 3) > 0 then
						rSum += buffer.readu8(rgba, idx)
						gSum += buffer.readu8(rgba, idx + 1)
						bSum += buffer.readu8(rgba, idx + 2)
						count += 1
					end
				end
			end
			local cell = cells[gz * FALLBACK_GRID + gx + 1]
			if count > 0 then
				cell.BackgroundColor3 = rgb(
					math.round(rSum / count),
					math.round(gSum / count),
					math.round(bSum / count)
				)
				cell.BackgroundTransparency = 0
			else
				cell.BackgroundTransparency = 1
			end
		end
	end
end

local function updateMarkers(view: CanvasView, markers: { PlayerMarker })
	for i, m in markers do
		local node = view.markerPool[i]
		if not node then
			node = createMarkerNode(view.canvasHolder)
			view.markerPool[i] = node
		end
		local px = math.clamp((m.nx + 1) * 0.5, 0.04, 0.96)
		local pz = math.clamp((m.nz + 1) * 0.5, 0.04, 0.96)
		node.Position = UDim2.fromScale(px, pz)
		node.Rotation = if m.offMap then 0 else (m.yawDeg or 0)
		node.Visible = true

		local icon = node:FindFirstChild("Icon") :: ImageLabel?
		local fb = node:FindFirstChild("Fallback") :: Frame?
		local texKey = if m.offMap then "decorations/player_off_map" else "decorations/player"
		local tex = McTexturePack.getMapDecorationIconContent(texKey)
		if icon and tex then
			icon.ImageContent = tex
			icon.Visible = true
			if fb then fb.Visible = false end
		else
			if icon then icon.Visible = false end
			if fb then fb.Visible = true end
		end
	end

	for i = #markers + 1, #view.markerPool do
		view.markerPool[i].Visible = false
	end
end

local function applyMapDataToView(view: CanvasView, mapData: any)
	if type(mapData) ~= "table" then
		view.lockBadge.Visible = false
		view.metaLabel.Text = ""
		updateMarkers(view, {})
		return
	end

	local rgba, gridSize = decodePixelsIntoRgba(mapData)
	if rgba then
		local ed = ensureEditable(view, gridSize)
		if ed then
			pcall(function()
				ed:WritePixelsBuffer(Vector2.zero, Vector2.new(gridSize, gridSize), rgba)
			end)
		else
			renderGridFallback(view, rgba, gridSize)
		end
	end

	local markers: { PlayerMarker } = {}
	if type(mapData.markers) == "table" then
		for _, m in mapData.markers do
			if type(m) == "table" and type(m.nx) == "number" and type(m.nz) == "number" then
				table.insert(markers, m :: PlayerMarker)
			end
		end
	elseif type(mapData.marker) == "table" then
		local m = mapData.marker
		if type(m.nx) == "number" and type(m.nz) == "number" then
			table.insert(markers, m :: PlayerMarker)
		end
	end
	updateMarkers(view, markers)

	local isLocked = mapData.locked == true or mapData.mapLocked == true
	view.lockBadge.Visible = isLocked
	local idNum = tonumber(mapData.mapId)
	local scaleNum = tonumber(mapData.scale)
	if idNum then
		if scaleNum ~= nil then
			view.metaLabel.Text = string.format("#%d (1:%d)", idNum, bit32.lshift(1, math.clamp(math.floor(scaleNum), 0, 4)))
		else
			view.metaLabel.Text = string.format("#%d", idNum)
		end
	else
		view.metaLabel.Text = ""
	end
end

function MapCanvasUI.renderPreviewInto(parent: Frame, mapData: any): CanvasView
	local old = parent:FindFirstChild("FilledMapCard")
	if old then
		pcall(function()
			old:Destroy()
		end)
	end
	local view = createParchmentCard(parent, true)
	applyMapDataToView(view, mapData)
	return view
end

local function parseHeldAttr(val: any): (number?, number?)
	if type(val) == "number" then
		return val, nil
	elseif type(val) == "string" then
		if val == "filled_map" then
			return FILLED_MAP_ID, nil
		end
		local num = tonumber(val)
		if num then
			return num, nil
		end
		if string.sub(val, 1, 1) == "{" then
			local ok, decoded = pcall(function()
				return HttpService:JSONDecode(val)
			end)
			if ok and type(decoded) == "table" then
				local id = tonumber(decoded.itemId)
				local mid = tonumber(decoded.mapId)
				return id, mid
			end
		end
	end
	return nil, nil
end

local function getHeldFilledMapInfo(player: Player): (boolean, number?)
	local mainStack = InventoryState.getSelectedItem()
	if mainStack and mainStack.itemId == FILLED_MAP_ID then
		return true, mainStack.mapId
	end
	local offStack = InventoryState.getOffhandItem()
	if offStack and offStack.itemId == FILLED_MAP_ID then
		return true, offStack.mapId
	end

	-- Also check LocalPlayer attributes (HeldItem/OffhandItem or MainHandItemId/OffhandItemId)
	local heldId, heldMapId = parseHeldAttr(player:GetAttribute("HeldItem"))
	if heldId == FILLED_MAP_ID then
		local attrMapId = heldMapId or tonumber(player:GetAttribute("HeldMapId")) or tonumber(player:GetAttribute("ActiveMapId"))
		return true, attrMapId
	end

	local offId, offMapId = parseHeldAttr(player:GetAttribute("OffhandItem"))
	if offId == FILLED_MAP_ID then
		local attrMapId = offMapId or tonumber(player:GetAttribute("OffhandMapId")) or tonumber(player:GetAttribute("ActiveMapId"))
		return true, attrMapId
	end

	if tonumber(player:GetAttribute("MainHandItemId")) == FILLED_MAP_ID then
		local attrMapId = tonumber(player:GetAttribute("HeldMapId")) or tonumber(player:GetAttribute("ActiveMapId"))
		return true, attrMapId
	end

	if tonumber(player:GetAttribute("OffhandItemId")) == FILLED_MAP_ID then
		local attrMapId = tonumber(player:GetAttribute("OffhandMapId")) or tonumber(player:GetAttribute("ActiveMapId"))
		return true, attrMapId
	end

	return false, nil
end

function MapCanvasUI.createRenderer(): MapRendererHandle
	if singletonRenderer then
		return singletonRenderer
	end

	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "MinecraftFilledMapHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	if player then
		local pg = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
		if pg then
			gui.Parent = pg
		end
	end

	local holder = Instance.new("Frame")
	holder.Name = "MapCardAnchor"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(1, 1)
	holder.Position = UDim2.new(1, -12, 1, -12)
	holder.Size = UDim2.fromOffset(CARD_SIZE, CARD_SIZE)
	holder.Visible = false
	holder.Parent = gui

	local uiScale = Instance.new("UIScale")
	uiScale.Parent = holder

	local view = createParchmentCard(holder, false)
	local currentPayload: MapPayload? = nil
	local conns: { RBXScriptConnection } = {}
	local destroyed = false

	local function updateLayout()
		if destroyed then
			return
		end
		local vx, vy, _ = ResponsiveUI.getViewport()
		local touchActive = ClientSettings.isTouchscreenActive(ResponsiveUI.isTouchPrimary())
		local scale = 1
		if vx < 720 or vy < 480 then
			scale = math.clamp(math.min(vx, vy) / 480, 0.72, 1.0)
		elseif vx >= 1600 and vy >= 900 then
			scale = 1.15
		end
		uiScale.Scale = scale
		local bottomOffset = if touchActive then -172 else -12
		holder.Position = UDim2.new(1, -12, 1, bottomOffset)
	end

	local function refreshVisibility()
		if destroyed then
			return
		end
		if not player then
			holder.Visible = false
			return
		end
		if InventoryState.isMenuOpen() then
			holder.Visible = false
			return
		end
		local holding, heldMapId = getHeldFilledMapInfo(player)
		if not holding then
			holder.Visible = false
			return
		end
		local targetId = heldMapId or latestMapId
		if targetId and cachedMaps[targetId] then
			currentPayload = cachedMaps[targetId]
			applyMapDataToView(view, currentPayload)
		elseif currentPayload then
			applyMapDataToView(view, currentPayload)
		end
		holder.Visible = true
	end

	local function ingestPayload(payload: MapPayload?)
		if type(payload) ~= "table" or type(payload.mapId) ~= "number" then
			return
		end
		local prev = cachedMaps[payload.mapId]
		if prev then
			-- Merge marker-only updates onto cached terrain pixels
			if not payload.pixelsHex and not payload.pixels then
				payload.pixelsHex = prev.pixelsHex
				payload.pixels = prev.pixels
			end
		end
		cachedMaps[payload.mapId] = payload
		latestMapId = payload.mapId
		currentPayload = payload
		applyMapDataToView(view, payload)
		refreshVisibility()
	end

	updateLayout()
	ResponsiveUI.watchViewport(updateLayout)
	table.insert(conns, ResponsiveUI.OnTouchModeChanged:Connect(updateLayout))
	table.insert(conns, ClientSettings.OnChanged:Connect(function(key)
		if key == "touchscreenMode" then
			updateLayout()
		end
	end))
	table.insert(conns, InventoryState.OnSelectedSlotChanged:Connect(refreshVisibility))
	table.insert(conns, InventoryState.OnSlotChanged:Connect(function()
		refreshVisibility()
	end))
	table.insert(conns, InventoryState.OnMenuStateChanged:Connect(refreshVisibility))

	if player then
		for _, attrName in {
			"HeldItem",
			"OffhandItem",
			"MainHandItemId",
			"OffhandItemId",
			"HeldMapId",
			"OffhandMapId",
			"ActiveMapId",
		} do
			table.insert(conns, player:GetAttributeChangedSignal(attrName):Connect(refreshVisibility))
		end
	end

	local function connectMapSync(re: Instance?)
		if re and re:IsA("RemoteEvent") then
			table.insert(conns, re.OnClientEvent:Connect(function(payload: any)
				if type(payload) == "table" then
					ingestPayload(payload :: MapPayload)
				end
			end))
		end
	end

	local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
	local mapSync = if remotesFolder then remotesFolder:FindFirstChild("MapSync") else nil
	if mapSync then
		connectMapSync(mapSync)
	else
		task.spawn(function()
			local rf = ReplicatedStorage:WaitForChild("Remotes", 10)
			local ms = if rf then rf:WaitForChild("MapSync", 10) else nil
			connectMapSync(ms)
		end)
	end

	local handle: MapRendererHandle
	handle = {
		gui = gui,
		card = holder,
		view = view,
		setMapData = function(payload: MapPayload?)
			if payload then
				ingestPayload(payload)
			else
				currentPayload = nil
				holder.Visible = false
			end
		end,
		refreshVisibility = refreshVisibility,
		destroy = function()
			destroyed = true
			for _, c in conns do
				c:Disconnect()
			end
			table.clear(conns)
			view.destroy()
			if gui and gui.Parent then
				gui:Destroy()
			end
			if singletonRenderer == handle then
				singletonRenderer = nil
			end
		end,
	}

	singletonRenderer = handle
	refreshVisibility()
	return handle
end

-- Auto-connect cleanly on client runtime
if RunService:IsClient() and Players.LocalPlayer then
	task.defer(function()
		if not singletonRenderer then
			MapCanvasUI.createRenderer()
		end
	end)
end

return MapCanvasUI
