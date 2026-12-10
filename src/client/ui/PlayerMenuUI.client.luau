--!strict
-- PlayerMenuUI.client.luau
-- Minecraft-styled Right-Click Player Menu (Trade & Challenge PvP),
-- incoming Trade banner, and 2-player Live Trade Window (Items + Coins).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InventoryTypes = require(Shared:WaitForChild("types"):WaitForChild("InventoryTypes"))
local McConstants = require(Shared:WaitForChild("config"):WaitForChild("McConstants"))
local PauseSystemTypes = require(Shared:WaitForChild("types"):WaitForChild("PauseSystemTypes"))

local ClientFolder = script.Parent.Parent
local HudSprites = require(ClientFolder:WaitForChild("ui"):WaitForChild("HudSprites"))
local InventoryState = require(ClientFolder:WaitForChild("state"):WaitForChild("InventoryState"))
local McTexturePack = require(ClientFolder:WaitForChild("textures"):WaitForChild("McTexturePack"))
local ResponsiveUI = require(ClientFolder:WaitForChild("ui"):WaitForChild("ResponsiveUI"))
local HudNotifications = require(ClientFolder:WaitForChild("ui"):WaitForChild("HudNotifications"))

local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local TradeAction = RemotesFolder:WaitForChild("TradeAction") :: RemoteEvent
local TradeSync = RemotesFolder:WaitForChild("TradeSync") :: RemoteEvent
local PauseAction = RemotesFolder:WaitForChild("PauseAction") :: RemoteEvent
local PauseSync = RemotesFolder:WaitForChild("PauseSync") :: RemoteEvent

local rgb = Color3.fromRGB
local FONT = Enum.Font.Code

local C_BLACK = rgb(0, 0, 0)
local C_WHITE = rgb(255, 255, 255)
local C_PANEL = rgb(198, 198, 198)
local C_PANEL_HI = rgb(255, 255, 255)
local C_PANEL_LO = rgb(85, 85, 85)
local C_DARK_TEXT = rgb(48, 48, 48)
local C_SLOT = rgb(139, 139, 139)
local C_SLOT_HI = rgb(255, 255, 255)
local C_SLOT_LO = rgb(55, 55, 55)
local C_GOLD = rgb(255, 215, 64)
local C_GREEN = rgb(60, 138, 48)
local C_GREEN_HI = rgb(104, 196, 86)
local C_GREEN_LO = rgb(34, 82, 26)
local C_GREEN_HOV = rgb(78, 166, 62)
local C_RED = rgb(164, 44, 44)
local C_RED_HI = rgb(214, 90, 90)
local C_RED_LO = rgb(98, 22, 22)
local C_RED_HOV = rgb(192, 58, 58)
local C_DARK = rgb(92, 92, 92)
local C_DARK_HI = rgb(146, 146, 146)
local C_DARK_LO = rgb(44, 44, 44)
local C_DARK_HOV = rgb(116, 116, 116)
local C_DIM_GOLD = rgb(208, 148, 28)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BloxcraftPlayerMenuGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 26
screenGui.Parent = PlayerGui

local function addStroke(parent: GuiObject, color: Color3, thickness: number): UIStroke
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = parent
	return st
end

local function px(parent: GuiObject, x: number, y: number, w: number, h: number, col: Color3, z: number): Frame
	local f = Instance.new("Frame")
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = col
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function makeBevel(frame: Frame, bg: Color3, hi: Color3, lo: Color3, rim: Color3?)
	frame.BackgroundColor3 = bg
	frame.BorderSizePixel = 0
	local bz = frame.ZIndex
	if rim then
		addStroke(frame, rim, 2)
	end
	local top = Instance.new("Frame")
	top.Size = UDim2.new(1, 0, 0, 3)
	top.BackgroundColor3 = hi
	top.BorderSizePixel = 0
	top.ZIndex = bz + 1
	top.Parent = frame
	local left = Instance.new("Frame")
	left.Size = UDim2.new(0, 3, 1, 0)
	left.BackgroundColor3 = hi
	left.BorderSizePixel = 0
	left.ZIndex = bz + 1
	left.Parent = frame
	local bot = Instance.new("Frame")
	bot.Position = UDim2.new(0, 0, 1, -3)
	bot.Size = UDim2.new(1, 0, 0, 3)
	bot.BackgroundColor3 = lo
	bot.BorderSizePixel = 0
	bot.ZIndex = bz + 1
	bot.Parent = frame
	local right = Instance.new("Frame")
	right.Position = UDim2.new(1, -3, 0, 0)
	right.Size = UDim2.new(0, 3, 1, 0)
	right.BackgroundColor3 = lo
	right.BorderSizePixel = 0
	right.ZIndex = bz + 1
	right.Parent = frame
end

local function makeLabel(
	parent: GuiObject,
	text: string,
	pos: UDim2,
	size: UDim2,
	color: Color3,
	textSize: number,
	align: Enum.TextXAlignment?,
	z: number?
): TextLabel
	local l = Instance.new("TextLabel")
	l.Position = pos
	l.Size = size
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.Text = text
	l.TextSize = textSize
	l.TextColor3 = color
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.ZIndex = z or (parent.ZIndex + 2)
	l.Parent = parent
	return l
end

type StylePalette = { bg: Color3, hi: Color3, lo: Color3, hov: Color3, txt: Color3 }
local BTN_STYLES: { [string]: StylePalette } = {
	Green = { bg = C_GREEN, hi = C_GREEN_HI, lo = C_GREEN_LO, hov = C_GREEN_HOV, txt = C_WHITE },
	Red = { bg = C_RED, hi = C_RED_HI, lo = C_RED_LO, hov = C_RED_HOV, txt = C_WHITE },
	Dark = { bg = C_DARK, hi = C_DARK_HI, lo = C_DARK_LO, hov = C_DARK_HOV, txt = C_WHITE },
	Light = { bg = C_PANEL, hi = C_PANEL_HI, lo = C_PANEL_LO, hov = rgb(216, 216, 216), txt = C_DARK_TEXT },
}

local function makeMcButton(
	parent: GuiObject,
	text: string,
	pos: UDim2,
	size: UDim2,
	style: string,
	textSize: number?,
	z: number?
): (TextButton, TextLabel)
	local pal = BTN_STYLES[style] or BTN_STYLES.Dark
	local btn = Instance.new("TextButton")
	btn.Position = pos
	btn.Size = size
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.ZIndex = z or (parent.ZIndex + 2)
	btn.Parent = parent
	makeBevel(btn :: any, pal.bg, pal.hi, pal.lo, C_BLACK)

	local lbl = makeLabel(btn, text, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), pal.txt, textSize or 15, Enum.TextXAlignment.Center, btn.ZIndex + 3)
	if style ~= "Light" then
		local st = Instance.new("UIStroke")
		st.Color = rgb(24, 24, 24)
		st.Thickness = 1.2
		st.Parent = lbl
	end

	btn.MouseEnter:Connect(function()
		local cur = BTN_STYLES[btn:GetAttribute("StyleName") :: string or style] or pal
		btn.BackgroundColor3 = cur.hov
	end)
	btn.MouseLeave:Connect(function()
		local cur = BTN_STYLES[btn:GetAttribute("StyleName") :: string or style] or pal
		btn.BackgroundColor3 = cur.bg
	end)
	btn:SetAttribute("StyleName", style)
	return btn, lbl
end

local function restyleButton(btn: TextButton, lbl: TextLabel, style: string, text: string)
	local pal = BTN_STYLES[style] or BTN_STYLES.Dark
	btn:SetAttribute("StyleName", style)
	btn.BackgroundColor3 = pal.bg
	lbl.TextColor3 = pal.txt
	lbl.Text = text
	for _, child in btn:GetChildren() do
		if child:IsA("Frame") then
			if child.Position.X.Offset == 0 and child.Position.Y.Offset == 0 then
				child.BackgroundColor3 = pal.hi
			else
				child.BackgroundColor3 = pal.lo
			end
		end
	end
end

--------------------------------------------------------------------------------
-- Toast notification
--------------------------------------------------------------------------------
local function showToast(msg: string, ok: boolean)
	HudNotifications.show(msg, if ok then rgb(92, 224, 92) else rgb(235, 88, 88))
end

--------------------------------------------------------------------------------
-- Tooltip for Trade Offer & Inventory Picker slots
--------------------------------------------------------------------------------
type TradeHoverData = { itemId: number, count: number, durability: number?, note: string? }
local activeHoverData: TradeHoverData? = nil

local tipFrame = Instance.new("Frame")
tipFrame.Size = UDim2.fromOffset(180, 38)
tipFrame.BackgroundColor3 = rgb(16, 4, 26)
tipFrame.BackgroundTransparency = 0.08
tipFrame.BorderSizePixel = 0
tipFrame.Visible = false
tipFrame.ZIndex = 95
tipFrame.Parent = screenGui
addStroke(tipFrame, rgb(86, 20, 168), 2)
local tipTitle = makeLabel(tipFrame, "", UDim2.fromOffset(8, 4), UDim2.new(1, -16, 0, 16), C_WHITE, 13, Enum.TextXAlignment.Left, 96)
local tipSub = makeLabel(tipFrame, "", UDim2.fromOffset(8, 20), UDim2.new(1, -16, 0, 14), rgb(180, 180, 180), 11, Enum.TextXAlignment.Left, 96)

--------------------------------------------------------------------------------
-- Scaled 36x36 Slot helper reusing HudSprites
--------------------------------------------------------------------------------
type TradeSlotTile = {
	frame: Frame,
	btn: TextButton,
	view: HudSprites.SlotDisplay,
	highlight: Frame,
	badgeLbl: TextLabel,
	setHover: (data: TradeHoverData?) -> (),
}

local function makeTradeSlotTile(
	parent: GuiObject,
	x: number,
	y: number,
	onClick: (button: number) -> ()
): TradeSlotTile
	local frame = Instance.new("Frame")
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(36, 36)
	frame.BackgroundColor3 = C_SLOT
	frame.BorderSizePixel = 0
	frame.ZIndex = parent.ZIndex + 2
	frame.Parent = parent

	-- 2px inset bevel for classic MC slot look
	px(frame, 0, 0, 36, 2, C_SLOT_LO, frame.ZIndex + 1)
	px(frame, 0, 0, 2, 36, C_SLOT_LO, frame.ZIndex + 1)
	px(frame, 1, 34, 35, 2, C_SLOT_HI, frame.ZIndex + 1)
	px(frame, 34, 1, 2, 35, C_SLOT_HI, frame.ZIndex + 1)

	local spriteHolder = Instance.new("Frame")
	spriteHolder.Position = UDim2.fromOffset(2, 2)
	spriteHolder.Size = UDim2.fromOffset(16, 16)
	spriteHolder.BackgroundTransparency = 1
	spriteHolder.ZIndex = frame.ZIndex + 2
	spriteHolder.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Scale = 2
	scale.Parent = spriteHolder

	local view = HudSprites.createSlotContent(spriteHolder, frame.ZIndex + 2)

	local highlight = Instance.new("Frame")
	highlight.Position = UDim2.fromOffset(2, 2)
	highlight.Size = UDim2.fromOffset(32, 32)
	highlight.BackgroundColor3 = C_WHITE
	highlight.BackgroundTransparency = 0.72
	highlight.BorderSizePixel = 0
	highlight.Visible = false
	highlight.ZIndex = frame.ZIndex + 8
	highlight.Parent = frame

	local badgeLbl = makeLabel(frame, "", UDim2.fromOffset(2, 1), UDim2.fromOffset(32, 12), C_GOLD, 10, Enum.TextXAlignment.Left, frame.ZIndex + 9)
	badgeLbl.Visible = false

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.ZIndex = frame.ZIndex + 10
	btn.Parent = frame

	local myHover: TradeHoverData? = nil
	btn.MouseEnter:Connect(function()
		highlight.Visible = true
		activeHoverData = myHover
	end)
	btn.MouseLeave:Connect(function()
		highlight.Visible = false
		if activeHoverData == myHover then
			activeHoverData = nil
		end
	end)
	ResponsiveUI.bindActivate(btn, function() onClick(0) end, function() onClick(1) end)

	return {
		frame = frame,
		btn = btn,
		view = view,
		highlight = highlight,
		badgeLbl = badgeLbl,
		setHover = function(data: TradeHoverData?)
			local wasHovered = activeHoverData == myHover and myHover ~= nil
			myHover = data
			if wasHovered then
				activeHoverData = data
			end
		end,
	}
end

--------------------------------------------------------------------------------
-- State shared across Player Menu, Trade Banner, and Live Trade Window
--------------------------------------------------------------------------------
local currentTargetUserId = 0
local pendingIncomingPvp: { fromUserId: number, fromName: string, expiresAt: number }? = nil
local pendingTradeReq: { fromUserId: number, fromName: string, expiresAt: number }? = nil

type TradeOfferItem = { slotIndex: number?, itemId: number, count: number, durability: number? }
type TradeSideSnapshot = { userId: number, displayName: string, coins: number, ready: boolean, items: { TradeOfferItem } }
type ActiveTradeSnapshot = { sessionId: string, you: TradeSideSnapshot, partner: TradeSideSnapshot }

local activeTrade: ActiveTradeSnapshot? = nil

--------------------------------------------------------------------------------
-- 1) RIGHT-CLICK PLAYER MENU MODAL
--------------------------------------------------------------------------------
local menuBackdrop = Instance.new("Frame")
menuBackdrop.Size = UDim2.fromScale(1, 1)
menuBackdrop.BackgroundColor3 = C_BLACK
menuBackdrop.BackgroundTransparency = 0.48
menuBackdrop.Visible = false
menuBackdrop.Active = false
menuBackdrop.ZIndex = 20
menuBackdrop.Parent = screenGui

local menuModalGate = Instance.new("TextButton")
menuModalGate.Name = "MenuModalGate"
menuModalGate.Size = UDim2.fromScale(1, 1)
menuModalGate.BackgroundTransparency = 1
menuModalGate.AutoButtonColor = false
menuModalGate.Selectable = false
menuModalGate.Text = ""
menuModalGate.Modal = false
menuModalGate.ZIndex = 0
menuModalGate.Parent = menuBackdrop

local menuPanel = Instance.new("Frame")
menuPanel.AnchorPoint = Vector2.new(0.5, 0.5)
menuPanel.Position = UDim2.fromScale(0.5, 0.5)
menuPanel.Size = UDim2.fromOffset(424, 286)
menuPanel.ZIndex = 22
menuPanel.Parent = menuBackdrop
local menuPanelScale = Instance.new("UIScale")
menuPanelScale.Parent = menuPanel
makeBevel(menuPanel, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)

local menuTitleLbl = makeLabel(menuPanel, "Player Menu", UDim2.fromOffset(14, 10), UDim2.fromOffset(290, 24), C_DARK_TEXT, 19, Enum.TextXAlignment.Left, 26)
local menuDistLbl = makeLabel(menuPanel, "", UDim2.fromOffset(306, 12), UDim2.fromOffset(70, 20), rgb(70, 70, 70), 13, Enum.TextXAlignment.Right, 26)
local menuCloseXBtn = makeMcButton(menuPanel, "X", UDim2.fromOffset(384, 8), UDim2.fromOffset(28, 26), "Red", 14, 26)

-- Left Avatar Viewport Card
local previewCard = Instance.new("Frame")
previewCard.Position = UDim2.fromOffset(14, 42)
previewCard.Size = UDim2.fromOffset(138, 194)
previewCard.ZIndex = 24
previewCard.Parent = menuPanel
makeBevel(previewCard, rgb(42, 42, 42), rgb(82, 82, 82), rgb(20, 20, 20), C_BLACK)

local avatarVp = Instance.new("ViewportFrame")
avatarVp.Position = UDim2.fromOffset(8, 8)
avatarVp.Size = UDim2.fromOffset(122, 146)
avatarVp.BackgroundTransparency = 1
avatarVp.Ambient = rgb(195, 195, 195)
avatarVp.LightColor = rgb(255, 250, 240)
avatarVp.LightDirection = Vector3.new(-1, -1, -1)
avatarVp.ZIndex = 26
avatarVp.Parent = previewCard

local rigModel = Instance.new("Model")
rigModel.Parent = avatarVp
local rigFacing = CFrame.Angles(0, math.rad(-22), 0)
local function makeRigPart(name: string, sz: Vector3, offset: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = sz
	p.CFrame = CFrame.new(offset) * rigFacing
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.Parent = rigModel
	return p
end

local rigParts = {
	Torso = makeRigPart("Torso", Vector3.new(1.5, 2.0, 0.8), Vector3.zero, rgb(18, 144, 156)),
	Head = makeRigPart("Head", Vector3.new(1.4, 1.4, 1.4), Vector3.new(0, 1.75, 0), rgb(206, 154, 118)),
	LeftArm = makeRigPart("LeftArm", Vector3.new(0.7, 2.0, 0.8), Vector3.new(-1.15, 0, 0), rgb(206, 154, 118)),
	RightArm = makeRigPart("RightArm", Vector3.new(0.7, 2.0, 0.8), Vector3.new(1.15, 0, 0), rgb(206, 154, 118)),
	LeftLeg = makeRigPart("LeftLeg", Vector3.new(0.72, 2.0, 0.8), Vector3.new(-0.38, -2.02, 0), rgb(56, 52, 146)),
	RightLeg = makeRigPart("RightLeg", Vector3.new(0.72, 2.0, 0.8), Vector3.new(0.38, -2.02, 0), rgb(56, 52, 146)),
}
local eyeParts: { Part } = {}
for i, xOff in { -0.32, 0.32 } do
	local eye = Instance.new("Part")
	eye.Name = "Eye" .. tostring(i)
	eye.Size = Vector3.new(0.24, 0.2, 0.06)
	eye.CFrame = CFrame.new(xOff, 1.82, 0.71)
	eye.Color = rgb(42, 68, 148)
	eye.Material = Enum.Material.SmoothPlastic
	eye.Anchored = true
	eye.Parent = rigModel
	eyeParts[i] = eye
end
local vpCam = Instance.new("Camera")
vpCam.CFrame = CFrame.lookAt(Vector3.new(0.55, 0.45, 7.2), Vector3.new(0, -0.1, 0))
vpCam.FieldOfView = 42
vpCam.Parent = avatarVp
avatarVp.CurrentCamera = vpCam

local targetHandleLbl = makeLabel(previewCard, "@player", UDim2.fromOffset(6, 158), UDim2.fromOffset(126, 16), rgb(210, 210, 210), 12, Enum.TextXAlignment.Center, 26)
local targetStatusLbl = makeLabel(previewCard, "Siap Interaksi", UDim2.fromOffset(6, 174), UDim2.fromOffset(126, 16), C_GOLD, 11, Enum.TextXAlignment.Center, 26)

-- Right Action Column
local infoBox = Instance.new("Frame")
infoBox.Position = UDim2.fromOffset(162, 42)
infoBox.Size = UDim2.fromOffset(248, 66)
infoBox.BackgroundColor3 = rgb(58, 58, 58)
infoBox.BorderSizePixel = 0
infoBox.ZIndex = 24
infoBox.Parent = menuPanel
addStroke(infoBox, C_BLACK, 2)
local infoLbl = makeLabel(infoBox, "", UDim2.fromOffset(10, 6), UDim2.fromOffset(228, 54), C_WHITE, 13, Enum.TextXAlignment.Left, 26)
infoLbl.TextWrapped = true

local tradeMenuBtn, tradeMenuLbl = makeMcButton(menuPanel, "Trade (Item & Coins)", UDim2.fromOffset(162, 118), UDim2.fromOffset(248, 44), "Green", 16, 25)
local pvpMenuBtn, pvpMenuLbl = makeMcButton(menuPanel, "Challenge PvP (Taruhan)", UDim2.fromOffset(162, 170), UDim2.fromOffset(248, 44), "Dark", 15, 25)
local cancelMenuBtn = makeMcButton(menuPanel, "Tutup [Esc]", UDim2.fromOffset(162, 224), UDim2.fromOffset(248, 40), "Light", 15, 25)
local footerHintLbl = makeLabel(menuPanel, "Klik kanan player lain untuk menu cepat", UDim2.fromOffset(14, 244), UDim2.fromOffset(140, 28), rgb(76, 76, 76), 11, Enum.TextXAlignment.Left, 26)
footerHintLbl.TextWrapped = true

local function closePlayerMenu()
	if menuBackdrop.Visible then
		menuBackdrop.Visible = false
		menuBackdrop.Active = false
		menuModalGate.Modal = false
		currentTargetUserId = 0
		InventoryState.setPlayerMenuOpen(false)
	end
end

local function applySkinToPreview(presetId: string)
	local preset = PauseSystemTypes.findSkinPreset(presetId) or PauseSystemTypes.SKIN_PRESETS[1]
	local hasTex = McTexturePack.applyPlayerRigTextures(rigParts, preset.id)
	for _, eye in eyeParts do
		eye.Transparency = if hasTex then 1 else 0
	end
	if not hasTex then
		rigParts.Head.Color = preset.headColor
		rigParts.Torso.Color = preset.torsoColor
		rigParts.LeftArm.Color = preset.armColor
		rigParts.RightArm.Color = preset.armColor
		rigParts.LeftLeg.Color = preset.legColor
		rigParts.RightLeg.Color = preset.legColor
	end
end

local function refreshPlayerMenu()
	if not menuBackdrop.Visible then return end
	local target = if currentTargetUserId ~= 0 then Players:GetPlayerByUserId(currentTargetUserId) else nil
	if not target or LocalPlayer:GetAttribute("GameMode") ~= "Playing" then
		closePlayerMenu()
		return
	end

	menuTitleLbl.Text = target.DisplayName
	targetHandleLbl.Text = "@" .. target.Name
	applySkinToPreview(tostring(target:GetAttribute("SkinPreset") or "default"))

	local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tgRoot = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local dist = if myRoot and tgRoot then (myRoot.Position - tgRoot.Position).Magnitude else 999
	menuDistLbl.Text = if dist < 999 then string.format("%.1f st", dist) else "--"

	local inWagerWithTarget = LocalPlayer:GetAttribute("PvpWagerActive") == true
		and tonumber(LocalPlayer:GetAttribute("PvpWagerOpponentId")) == target.UserId
	local inOtherWager = LocalPlayer:GetAttribute("PvpWagerActive") == true and not inWagerWithTarget
	local hasIncomingFromTarget = pendingIncomingPvp ~= nil
		and pendingIncomingPvp.fromUserId == target.UserId
		and os.time() <= pendingIncomingPvp.expiresAt

	if inWagerWithTarget then
		targetStatusLbl.Text = "DUEL PVP AKTIF!"
		targetStatusLbl.TextColor3 = rgb(255, 110, 110)
		infoLbl.Text = "Taruhan PvP aktif vs " .. target.DisplayName .. ". Keep Inventory OFF selama duel!"
		restyleButton(pvpMenuBtn, pvpMenuLbl, "Red", "Menyerah PvP (Forfeit)")
	elseif hasIncomingFromTarget then
		targetStatusLbl.Text = "MENANTANGMU PVP"
		targetStatusLbl.TextColor3 = C_GOLD
		infoLbl.Text = target.DisplayName .. " menantangmu Taruhan PvP. Terima atau ajak Trade!"
		restyleButton(pvpMenuBtn, pvpMenuLbl, "Green", "Terima Challenge PvP!")
	elseif inOtherWager then
		targetStatusLbl.Text = "Kamu Sedang Duel"
		targetStatusLbl.TextColor3 = rgb(255, 160, 90)
		infoLbl.Text = "Selesaikan Taruhan PvP aktifmu dulu sebelum menantang pemain lain."
		restyleButton(pvpMenuBtn, pvpMenuLbl, "Dark", "Challenge PvP (Sibuk)")
	else
		targetStatusLbl.Text = "Siap Trade & Duel"
		targetStatusLbl.TextColor3 = rgb(140, 240, 140)
		infoLbl.Text = "Trade tukar item & Coins secara aman, atau Challenge duel Taruhan PvP (Keep Inv OFF)."
		restyleButton(pvpMenuBtn, pvpMenuLbl, "Dark", "Challenge PvP (Taruhan)")
	end
end

local function openPlayerMenuFor(targetUserId: number)
	if LocalPlayer:GetAttribute("GameMode") ~= "Playing" then return end
	if activeTrade ~= nil or InventoryState.isMenuOpen() then return end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target or target == LocalPlayer then return end

	currentTargetUserId = targetUserId
	menuBackdrop.Visible = true
	menuBackdrop.Active = true
	menuModalGate.Modal = true
	InventoryState.setPlayerMenuOpen(true)
	refreshPlayerMenu()
end

InventoryState.OnOpenPlayerMenu:Connect(openPlayerMenuFor)

menuCloseXBtn.Activated:Connect(closePlayerMenu)
cancelMenuBtn.Activated:Connect(closePlayerMenu)

tradeMenuBtn.Activated:Connect(function()
	local tid = currentTargetUserId
	if tid == 0 then return end
	TradeAction:FireServer({ action = "RequestTrade", targetUserId = tid })
	closePlayerMenu()
end)

pvpMenuBtn.Activated:Connect(function()
	local tid = currentTargetUserId
	if tid == 0 then return end
	local inWagerWithTarget = LocalPlayer:GetAttribute("PvpWagerActive") == true
		and tonumber(LocalPlayer:GetAttribute("PvpWagerOpponentId")) == tid
	if inWagerWithTarget then
		PauseAction:FireServer({ action = "ForfeitPvp" })
	elseif pendingIncomingPvp and pendingIncomingPvp.fromUserId == tid and os.time() <= pendingIncomingPvp.expiresAt then
		PauseAction:FireServer({ action = "RespondPvpChallenge", fromUserId = tid, accept = true })
		pendingIncomingPvp = nil
	else
		PauseAction:FireServer({ action = "SendPvpChallenge", targetUserId = tid })
	end
	closePlayerMenu()
end)

--------------------------------------------------------------------------------
-- 2) INCOMING TRADE BANNER (Stacks cleanly below BloxcraftPauseGui banners)
--------------------------------------------------------------------------------
local tradeBanner = Instance.new("Frame")
tradeBanner.AnchorPoint = Vector2.new(0.5, 0)
tradeBanner.Position = UDim2.new(0.5, 0, 0, 62)
tradeBanner.Size = UDim2.fromOffset(470, 68)
tradeBanner.Visible = false
tradeBanner.ZIndex = 70
tradeBanner.Parent = screenGui
makeBevel(tradeBanner, rgb(34, 62, 34), rgb(84, 150, 84), rgb(18, 36, 18), C_GOLD)

local tradeBannerTitle = makeLabel(tradeBanner, "Permintaan Trade!", UDim2.fromOffset(12, 6), UDim2.fromOffset(250, 22), C_GOLD, 15, Enum.TextXAlignment.Left, 74)
local tradeBannerSub = makeLabel(tradeBanner, "", UDim2.fromOffset(12, 30), UDim2.fromOffset(250, 28), C_WHITE, 12, Enum.TextXAlignment.Left, 74)
tradeBannerSub.TextWrapped = true
local acceptTradeBannerBtn = makeMcButton(tradeBanner, "Terima", UDim2.new(1, -196, 0, 14), UDim2.fromOffset(90, 38), "Green", 14, 74)
local declineTradeBannerBtn = makeMcButton(tradeBanner, "Tolak", UDim2.new(1, -100, 0, 14), UDim2.fromOffset(88, 38), "Red", 14, 74)

local bannerBaseTopY = 62
local function computeBannerY(): number
	local topY = bannerBaseTopY
	local pauseGui = PlayerGui:FindFirstChild("BloxcraftPauseGui")
	if pauseGui then
		local insetY = if pauseGui:IsA("ScreenGui") and not pauseGui.IgnoreGuiInset then GuiService:GetGuiInset().Y else 0
		for _, child in pauseGui:GetChildren() do
			if child:IsA("Frame") and child.Visible and child.AnchorPoint.X > 0.4 and child.AbsoluteSize.Y >= 40 and child.AbsoluteSize.Y <= 120 then
				local bottom = child.AbsolutePosition.Y + insetY + child.AbsoluteSize.Y + 8
				if bottom > topY then
					topY = math.floor(bottom)
				end
			end
		end
	end
	return topY
end

acceptTradeBannerBtn.Activated:Connect(function()
	local req = pendingTradeReq
	if not req then return end
	pendingTradeReq = nil
	tradeBanner.Visible = false
	TradeAction:FireServer({ action = "RespondTrade", fromUserId = req.fromUserId, accept = true })
end)

declineTradeBannerBtn.Activated:Connect(function()
	local req = pendingTradeReq
	if not req then return end
	pendingTradeReq = nil
	tradeBanner.Visible = false
	TradeAction:FireServer({ action = "RespondTrade", fromUserId = req.fromUserId, accept = false })
end)

--------------------------------------------------------------------------------
-- 3) LIVE 2-PLAYER TRADE WINDOW (12+12 Offers + Coins + 36 Inventory Picker)
--------------------------------------------------------------------------------
local tradeBackdrop = Instance.new("Frame")
tradeBackdrop.Size = UDim2.fromScale(1, 1)
tradeBackdrop.BackgroundColor3 = C_BLACK
tradeBackdrop.BackgroundTransparency = 0.48
tradeBackdrop.Visible = false
tradeBackdrop.Active = false
tradeBackdrop.ZIndex = 30
tradeBackdrop.Parent = screenGui

local tradeModalGate = Instance.new("TextButton")
tradeModalGate.Name = "TradeModalGate"
tradeModalGate.Size = UDim2.fromScale(1, 1)
tradeModalGate.BackgroundTransparency = 1
tradeModalGate.AutoButtonColor = false
tradeModalGate.Selectable = false
tradeModalGate.Text = ""
tradeModalGate.Modal = false
tradeModalGate.ZIndex = 0
tradeModalGate.Parent = tradeBackdrop

local tradePanel = Instance.new("Frame")
tradePanel.AnchorPoint = Vector2.new(0.5, 0.5)
tradePanel.Position = UDim2.fromScale(0.5, 0.5)
tradePanel.Size = UDim2.fromOffset(694, 444)
tradePanel.ZIndex = 32
tradePanel.Parent = tradeBackdrop
local tradePanelScale = Instance.new("UIScale")
tradePanelScale.Parent = tradePanel
local tradeBannerScale = Instance.new("UIScale")
tradeBannerScale.Parent = tradeBanner

ResponsiveUI.watchViewport(function(vpX, vpY, topSafe)
	local compact = vpX < 920 or vpY < 520 or ResponsiveUI.isTouchEnabled()
	local topClear = if compact then (topSafe + 48) else 62
	bannerBaseTopY = topClear
	local centerY = math.round(topClear + (vpY - topClear) * 0.5)

	tradeBannerScale.Scale = math.clamp((vpX - 24) / 470, 0.52, 1)
	menuPanelScale.Scale = ResponsiveUI.fitScale(vpX, vpY, topClear, 424, 286, 0.42, 1.1, 16, 16)
	menuPanel.Position = UDim2.new(0.5, 0, 0, centerY)
	tradePanelScale.Scale = ResponsiveUI.fitScale(vpX, vpY, topClear, 694, 444, 0.38, 1.05, 14, 14)
	tradePanel.Position = UDim2.new(0.5, 0, 0, centerY)
	if tradeBanner.Visible then
		tradeBanner.Position = UDim2.new(0.5, 0, 0, computeBannerY())
	end
end)
makeBevel(tradePanel, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)

local tradeHeaderLbl = makeLabel(tradePanel, "Trade", UDim2.fromOffset(14, 8), UDim2.fromOffset(390, 26), C_DARK_TEXT, 19, Enum.TextXAlignment.Left, 36)
local myCoinsLbl = makeLabel(tradePanel, "Saldo: 0 Coins", UDim2.fromOffset(406, 8), UDim2.fromOffset(168, 26), rgb(138, 92, 0), 14, Enum.TextXAlignment.Right, 36)
local cancelTradeBtn = makeMcButton(tradePanel, "Cancel [Esc]", UDim2.fromOffset(582, 7), UDim2.fromOffset(98, 28), "Red", 13, 36)

-- Left Offer Panel: YOU
local youBox = Instance.new("Frame")
youBox.Position = UDim2.fromOffset(14, 40)
youBox.Size = UDim2.fromOffset(326, 174)
youBox.ZIndex = 34
youBox.Parent = tradePanel
makeBevel(youBox, rgb(164, 164, 164), rgb(212, 212, 212), rgb(96, 96, 96), C_BLACK)

local youTitleLbl = makeLabel(youBox, "Tawaran Kamu", UDim2.fromOffset(10, 6), UDim2.fromOffset(180, 18), C_DARK_TEXT, 14, Enum.TextXAlignment.Left, 37)
local youReadyPill = px(youBox, 214, 6, 102, 18, rgb(110, 110, 110), 37)
local youReadyLbl = makeLabel(youReadyPill, "BELUM SIAP", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C_WHITE, 11, Enum.TextXAlignment.Center, 38)

local youOfferTiles: { TradeSlotTile } = {}
for i = 1, 12 do
	local col = (i - 1) % 4
	local row = math.floor((i - 1) / 4)
	local idx = i
	youOfferTiles[i] = makeTradeSlotTile(youBox, 10 + col * 39, 28 + row * 39, function(mouseBtn)
		if not activeTrade then return end
		local entry = activeTrade.you.items[idx]
		if not entry or not entry.slotIndex then return end
		local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
		if mouseBtn == 1 or shift then
			TradeAction:FireServer({ action = "SetTradeSlot", slotIndex = entry.slotIndex, count = 0 })
		else
			TradeAction:FireServer({ action = "SetTradeSlot", slotIndex = entry.slotIndex, delta = -1 })
		end
	end)
end

makeLabel(youBox, "Tawar Coins:", UDim2.fromOffset(172, 28), UDim2.fromOffset(144, 16), C_DARK_TEXT, 12, Enum.TextXAlignment.Left, 37)
local coinsInputBox = Instance.new("TextBox")
coinsInputBox.Position = UDim2.fromOffset(172, 46)
coinsInputBox.Size = UDim2.fromOffset(142, 24)
coinsInputBox.BackgroundColor3 = rgb(28, 28, 28)
coinsInputBox.BorderSizePixel = 0
coinsInputBox.Font = FONT
coinsInputBox.TextSize = 14
coinsInputBox.TextColor3 = C_GOLD
coinsInputBox.PlaceholderText = "0 Coins"
coinsInputBox.Text = "0"
coinsInputBox.ClearTextOnFocus = false
coinsInputBox.ZIndex = 38
coinsInputBox.Parent = youBox
addStroke(coinsInputBox, C_BLACK, 2)

local coinDeltas = { { "-100", -100, 172, 74 }, { "-10", -10, 208, 74 }, { "+10", 10, 244, 74 }, { "+100", 100, 280, 74 } }
for _, cd in coinDeltas do
	local cBtn = makeMcButton(youBox, cd[1], UDim2.fromOffset(cd[3], cd[4]), UDim2.fromOffset(34, 24), "Dark", 11, 37)
	cBtn.Activated:Connect(function()
		if not activeTrade then return end
		local nextCoins = math.max(0, activeTrade.you.coins + cd[2])
		TradeAction:FireServer({ action = "SetTradeCoins", amount = nextCoins })
	end)
end

local clearOfferBtn = makeMcButton(youBox, "Reset Coins", UDim2.fromOffset(172, 102), UDim2.fromOffset(142, 24), "Light", 12, 37)
clearOfferBtn.Activated:Connect(function()
	TradeAction:FireServer({ action = "SetTradeCoins", amount = 0 })
end)
makeLabel(youBox, "Klik slot kiri: -1 / Shift: Hapus", UDim2.fromOffset(10, 149), UDim2.fromOffset(306, 18), rgb(64, 64, 64), 11, Enum.TextXAlignment.Left, 37)

coinsInputBox.FocusLost:Connect(function()
	local n = math.max(0, math.floor(tonumber(coinsInputBox.Text) or 0))
	TradeAction:FireServer({ action = "SetTradeCoins", amount = n })
end)

-- Right Offer Panel: PARTNER
local partnerBox = Instance.new("Frame")
partnerBox.Position = UDim2.fromOffset(354, 40)
partnerBox.Size = UDim2.fromOffset(326, 174)
partnerBox.ZIndex = 34
partnerBox.Parent = tradePanel
makeBevel(partnerBox, rgb(164, 164, 164), rgb(212, 212, 212), rgb(96, 96, 96), C_BLACK)

local partnerTitleLbl = makeLabel(partnerBox, "Tawaran Partner", UDim2.fromOffset(10, 6), UDim2.fromOffset(180, 18), C_DARK_TEXT, 14, Enum.TextXAlignment.Left, 37)
local partnerReadyPill = px(partnerBox, 214, 6, 102, 18, rgb(110, 110, 110), 37)
local partnerReadyLbl = makeLabel(partnerReadyPill, "BELUM SIAP", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C_WHITE, 11, Enum.TextXAlignment.Center, 38)

local partnerOfferTiles: { TradeSlotTile } = {}
for i = 1, 12 do
	local col = (i - 1) % 4
	local row = math.floor((i - 1) / 4)
	partnerOfferTiles[i] = makeTradeSlotTile(partnerBox, 10 + col * 39, 28 + row * 39, function() end)
end

local partnerCoinsCard = Instance.new("Frame")
partnerCoinsCard.Position = UDim2.fromOffset(172, 34)
partnerCoinsCard.Size = UDim2.fromOffset(142, 64)
partnerCoinsCard.BackgroundColor3 = rgb(52, 52, 52)
partnerCoinsCard.BorderSizePixel = 0
partnerCoinsCard.ZIndex = 36
partnerCoinsCard.Parent = partnerBox
addStroke(partnerCoinsCard, C_BLACK, 2)
makeLabel(partnerCoinsCard, "Partner Menawarkan:", UDim2.fromOffset(8, 6), UDim2.fromOffset(126, 16), rgb(200, 200, 200), 11, Enum.TextXAlignment.Left, 38)
local partnerCoinsValLbl = makeLabel(partnerCoinsCard, "0 Coins", UDim2.fromOffset(8, 28), UDim2.fromOffset(126, 26), C_GOLD, 16, Enum.TextXAlignment.Left, 38)
makeLabel(partnerBox, "Slot kanan hanya baca", UDim2.fromOffset(172, 106), UDim2.fromOffset(144, 18), rgb(64, 64, 64), 11, Enum.TextXAlignment.Left, 37)
makeLabel(partnerBox, "Kedua pihak SIAP = langsung tukar!", UDim2.fromOffset(10, 149), UDim2.fromOffset(306, 18), rgb(44, 88, 44), 11, Enum.TextXAlignment.Left, 37)

-- Middle Ready & Status Strip
local readyBtn, readyBtnLbl = makeMcButton(tradePanel, "SIAP TRADE", UDim2.fromOffset(14, 220), UDim2.fromOffset(224, 34), "Green", 15, 36)
local antiScamLbl = makeLabel(tradePanel, "Anti-Scam: Perubahan tawaran otomatis reset status SIAP (0.6s jeda).", UDim2.fromOffset(248, 220), UDim2.fromOffset(432, 34), C_DARK_TEXT, 12, Enum.TextXAlignment.Left, 36)
antiScamLbl.TextWrapped = true

readyBtn.Activated:Connect(function()
	if not activeTrade then return end
	TradeAction:FireServer({ action = "ToggleReady", ready = not activeTrade.you.ready })
end)

cancelTradeBtn.Activated:Connect(function()
	TradeAction:FireServer({ action = "CancelTrade" })
end)

-- Bottom Inventory Picker (1..36: main 3x9 + hotbar 1x9)
local invPickerLbl = makeLabel(tradePanel, "Inventory Kamu (LMB: +1 | Shift+LMB: Semua | RMB: -1)", UDim2.fromOffset(14, 258), UDim2.fromOffset(666, 16), C_DARK_TEXT, 12, Enum.TextXAlignment.Left, 36)
invPickerLbl.TextWrapped = false

local invPickerTiles: { [number]: TradeSlotTile } = {}
local pickerStartX = 168
for idx = 1, McConstants.STORAGE_SLOTS do
	local col, rowY: number
	if idx <= McConstants.HOTBAR_SIZE then
		col = idx - 1
		rowY = 398
	else
		local m = idx - McConstants.HOTBAR_SIZE - 1
		col = m % 9
		rowY = 278 + math.floor(m / 9) * 38
	end
	local slotIndex = idx
	invPickerTiles[slotIndex] = makeTradeSlotTile(tradePanel, pickerStartX + col * 40, rowY, function(mouseBtn)
		if not activeTrade then return end
		local st = InventoryState.getSlot(slotIndex)
		if not st or st.count <= 0 then return end
		local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
		if mouseBtn == 1 then
			TradeAction:FireServer({ action = "SetTradeSlot", slotIndex = slotIndex, delta = if shift then -st.count else -1 })
		elseif shift then
			TradeAction:FireServer({ action = "SetTradeSlot", slotIndex = slotIndex, count = st.count })
		else
			TradeAction:FireServer({ action = "SetTradeSlot", slotIndex = slotIndex, delta = 1 })
		end
	end)
end

--------------------------------------------------------------------------------
-- Render / Sync Trade Window & Remotes
--------------------------------------------------------------------------------
local function renderTradeWindow()
	local tr = activeTrade
	local isOpen = tr ~= nil and LocalPlayer:GetAttribute("GameMode") == "Playing"
	tradeBackdrop.Visible = isOpen
	tradeBackdrop.Active = isOpen
	tradeModalGate.Modal = isOpen
	InventoryState.setTradeWindowOpen(isOpen)
	if not isOpen or not tr then
		activeHoverData = nil
		tipFrame.Visible = false
		return
	end

	closePlayerMenu()

	local myBal = tonumber(LocalPlayer:GetAttribute("Coins")) or 0
	tradeHeaderLbl.Text = "Trade dengan " .. tr.partner.displayName
	myCoinsLbl.Text = string.format("Saldo: %d Coins", myBal)

	youTitleLbl.Text = "Kamu: " .. tr.you.displayName
	partnerTitleLbl.Text = tr.partner.displayName

	youReadyPill.BackgroundColor3 = if tr.you.ready then C_GREEN else rgb(110, 110, 110)
	youReadyLbl.Text = if tr.you.ready then "SIAP!" else "BELUM SIAP"
	partnerReadyPill.BackgroundColor3 = if tr.partner.ready then C_GREEN else rgb(110, 110, 110)
	partnerReadyLbl.Text = if tr.partner.ready then "SIAP!" else "BELUM SIAP"

	if tr.you.ready then
		restyleButton(readyBtn, readyBtnLbl, "Dark", if tr.partner.ready then "Memproses..." else "Batalkan SIAP")
	else
		restyleButton(readyBtn, readyBtnLbl, "Green", if tr.partner.ready then "SIAP & TUKAR!" else "SIAP TRADE")
	end

	if not coinsInputBox:IsFocused() then
		coinsInputBox.Text = tostring(tr.you.coins)
	end
	partnerCoinsValLbl.Text = string.format("%d Coins", tr.partner.coins)

	local offeredBySlot: { [number]: number } = {}
	for _, item in tr.you.items do
		if item.slotIndex then
			offeredBySlot[item.slotIndex] = item.count
		end
	end

	for i = 1, 12 do
		local entry = tr.you.items[i]
		local tile = youOfferTiles[i]
		if entry then
			HudSprites.updateSlotContent(tile.view, entry.itemId, entry.count, entry.durability, InventoryTypes.Items)
			tile.setHover({ itemId = entry.itemId, count = entry.count, durability = entry.durability, note = "Klik: -1 | Shift/RMB: Hapus" })
		else
			HudSprites.updateSlotContent(tile.view, nil, nil, nil, InventoryTypes.Items)
			tile.setHover(nil)
		end

		local pEntry = tr.partner.items[i]
		local pTile = partnerOfferTiles[i]
		if pEntry then
			HudSprites.updateSlotContent(pTile.view, pEntry.itemId, pEntry.count, pEntry.durability, InventoryTypes.Items)
			pTile.setHover({ itemId = pEntry.itemId, count = pEntry.count, durability = pEntry.durability, note = "Tawaran dari " .. tr.partner.displayName })
		else
			HudSprites.updateSlotContent(pTile.view, nil, nil, nil, InventoryTypes.Items)
			pTile.setHover(nil)
		end
	end

	for slotIndex = 1, McConstants.STORAGE_SLOTS do
		local tile = invPickerTiles[slotIndex]
		local st = InventoryState.getSlot(slotIndex)
		local offered = offeredBySlot[slotIndex] or 0
		if st and st.count > 0 then
			local remain = math.max(0, st.count - offered)
			HudSprites.updateSlotContent(tile.view, st.itemId, st.count, st.durability, InventoryTypes.Items)
			if offered > 0 then
				tile.frame.BackgroundColor3 = rgb(120, 152, 114)
				tile.badgeLbl.Text = "-" .. tostring(offered)
				tile.badgeLbl.Visible = true
				tile.setHover({ itemId = st.itemId, count = st.count, durability = st.durability, note = string.format("Ditawarkan: %d (Sisa %d)", offered, remain) })
			else
				tile.frame.BackgroundColor3 = C_SLOT
				tile.badgeLbl.Visible = false
				tile.setHover({ itemId = st.itemId, count = st.count, durability = st.durability, note = "LMB: +1 | Shift+LMB: Semua" })
			end
		else
			tile.frame.BackgroundColor3 = C_SLOT
			tile.badgeLbl.Visible = false
			HudSprites.updateSlotContent(tile.view, nil, nil, nil, InventoryTypes.Items)
			tile.setHover(nil)
		end
	end
end

TradeSync.OnClientEvent:Connect(function(msg: any)
	if type(msg) ~= "table" then return end
	if msg.type == "TradeRequest" then
		local fromId = tonumber(msg.fromUserId) or 0
		if fromId ~= 0 then
			pendingTradeReq = {
				fromUserId = fromId,
				fromName = tostring(msg.fromName or "Player"),
				expiresAt = tonumber(msg.expiresAt) or (os.time() + PauseSystemTypes.PVP_CHALLENGE_TIMEOUT_SEC),
			}
			tradeBannerTitle.Text = "Ajakan Trade: " .. pendingTradeReq.fromName
			tradeBanner.Position = UDim2.new(0.5, 0, 0, computeBannerY())
			tradeBanner.Visible = true
			showToast(pendingTradeReq.fromName .. " mengajakmu Trade!", true)
		end
	elseif msg.type == "SessionOpen" or msg.type == "SessionUpdate" then
		pendingTradeReq = nil
		tradeBanner.Visible = false
		if type(msg.you) == "table" and type(msg.partner) == "table" then
			activeTrade = {
				sessionId = tostring(msg.sessionId or ""),
				you = msg.you,
				partner = msg.partner,
			}
			renderTradeWindow()
		end
	elseif msg.type == "SessionClosed" then
		activeTrade = nil
		renderTradeWindow()
		if type(msg.message) == "string" and msg.message ~= "" then
			showToast(msg.message, msg.ok == true)
		end
	elseif msg.type == "TradeToast" then
		if type(msg.message) == "string" and msg.message ~= "" then
			showToast(msg.message, msg.ok == true)
		end
	end
end)

PauseSync.OnClientEvent:Connect(function(msg: any)
	if type(msg) ~= "table" then return end
	if msg.type == "PvpChallenge" then
		local fromId = tonumber(msg.fromUserId) or 0
		if fromId ~= 0 then
			pendingIncomingPvp = {
				fromUserId = fromId,
				fromName = tostring(msg.fromName or "Player"),
				expiresAt = tonumber(msg.expiresAt) or (os.time() + PauseSystemTypes.PVP_CHALLENGE_TIMEOUT_SEC),
			}
			refreshPlayerMenu()
		end
	elseif msg.type == "PvpWagerSync" and type(msg.status) == "table" then
		local st = msg.status
		if st.active or not st.incomingFromUserId then
			pendingIncomingPvp = nil
		elseif type(st.incomingFromUserId) == "number" then
			pendingIncomingPvp = {
				fromUserId = st.incomingFromUserId,
				fromName = tostring(st.incomingFromName or "Player"),
				expiresAt = tonumber(st.incomingExpiresAt) or (os.time() + PauseSystemTypes.PVP_CHALLENGE_TIMEOUT_SEC),
			}
		end
		refreshPlayerMenu()
	elseif msg.type == "FullSync" and type(msg.pvpWager) == "table" then
		local st = msg.pvpWager
		if st.incomingFromUserId and not st.active then
			pendingIncomingPvp = {
				fromUserId = st.incomingFromUserId,
				fromName = tostring(st.incomingFromName or "Player"),
				expiresAt = tonumber(st.incomingExpiresAt) or (os.time() + PauseSystemTypes.PVP_CHALLENGE_TIMEOUT_SEC),
			}
		else
			pendingIncomingPvp = nil
		end
		refreshPlayerMenu()
	elseif msg.type == "ActionResult" then
		if msg.action == "SendPvpChallenge" or msg.action == "RespondPvpChallenge" or msg.action == "ForfeitPvp" then
			if type(msg.message) == "string" and msg.message ~= "" then
				showToast(msg.message, msg.ok == true)
			end
		end
	end
end)

InventoryState.OnSlotChanged:Connect(function()
	if activeTrade then
		renderTradeWindow()
	end
end)

LocalPlayer:GetAttributeChangedSignal("Coins"):Connect(function()
	if activeTrade then
		renderTradeWindow()
	end
end)

LocalPlayer:GetAttributeChangedSignal("PvpWagerActive"):Connect(refreshPlayerMenu)

LocalPlayer:GetAttributeChangedSignal("GameMode"):Connect(function()
	if LocalPlayer:GetAttribute("GameMode") ~= "Playing" then
		closePlayerMenu()
		pendingTradeReq = nil
		tradeBanner.Visible = false
		if activeTrade then
			TradeAction:FireServer({ action = "CancelTrade" })
			activeTrade = nil
			renderTradeWindow()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, _processed)
	if UserInputService:GetFocusedTextBox() then return end
	if input.KeyCode == Enum.KeyCode.Escape then
		if menuBackdrop.Visible then
			closePlayerMenu()
		elseif activeTrade then
			TradeAction:FireServer({ action = "CancelTrade" })
		end
	end
end)

--------------------------------------------------------------------------------
-- Heartbeat / RenderStepped: countdowns, banner stacking, tooltip positioning
--------------------------------------------------------------------------------
local lastPeriodicAt = 0
RunService.RenderStepped:Connect(function()
	local nowClock = os.clock()
	if nowClock - lastPeriodicAt >= 0.25 then
		lastPeriodicAt = nowClock
		local nowUnix = os.time()
		if pendingTradeReq then
			local rem = pendingTradeReq.expiresAt - nowUnix
			if rem <= 0 or LocalPlayer:GetAttribute("GameMode") ~= "Playing" or activeTrade ~= nil then
				pendingTradeReq = nil
				tradeBanner.Visible = false
			else
				tradeBannerSub.Text = string.format("%s menawarkan Trade item/Coins (%ds)", pendingTradeReq.fromName, rem)
				tradeBanner.Position = UDim2.new(0.5, 0, 0, computeBannerY())
				tradeBanner.Visible = true
			end
		end
		if pendingIncomingPvp and nowUnix > pendingIncomingPvp.expiresAt then
			pendingIncomingPvp = nil
		end
		if menuBackdrop.Visible then
			refreshPlayerMenu()
		end
	end

	if tradeBackdrop.Visible and activeHoverData then
		local def = InventoryTypes.Items[activeHoverData.itemId]
		if def then
			tipTitle.Text = def.displayName
			local subParts = { "x" .. tostring(activeHoverData.count) }
			if def.maxDurability and activeHoverData.durability then
				table.insert(subParts, string.format("%d/%d", activeHoverData.durability, def.maxDurability))
			end
			if activeHoverData.note then
				table.insert(subParts, activeHoverData.note)
			end
			tipSub.Text = table.concat(subParts, " • ")
			local w = math.clamp(math.max(#tipTitle.Text * 8, #tipSub.Text * 6) + 20, 150, 320)
			tipFrame.Size = UDim2.fromOffset(w, 38)
			local m = UserInputService:GetMouseLocation()
			tipFrame.Position = UDim2.fromOffset(math.floor(m.X) + 14, math.floor(m.Y) - 42)
			tipFrame.Visible = true
		else
			tipFrame.Visible = false
		end
	else
		tipFrame.Visible = false
	end
end)
