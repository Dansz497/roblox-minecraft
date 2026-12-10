--!strict
-- PauseMenuUI.client.luau
-- Minecraft Bedrock-style Pause Menu: Resume, Settings, Item Marketplace (Coins),
-- Save & Quit, Center Character + Dressing Room, Right Active World + Invite,
-- and Bottom-Left Achievements & Report icon buttons.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AdminConfig = require(Shared:WaitForChild("config"):WaitForChild("AdminConfig"))
local InventoryTypes = require(Shared:WaitForChild("types"):WaitForChild("InventoryTypes"))
local PauseSystemTypes = require(Shared:WaitForChild("types"):WaitForChild("PauseSystemTypes"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PauseAction = Remotes:WaitForChild("PauseAction") :: RemoteEvent
local PauseSync = Remotes:WaitForChild("PauseSync") :: RemoteEvent
local WorldSystemAction = Remotes:WaitForChild("WorldSystemAction") :: RemoteEvent

local ClientSettings = require(script.Parent.Parent:WaitForChild("state"):WaitForChild("ClientSettings"))
local InventoryState = require(script.Parent.Parent:WaitForChild("state"):WaitForChild("InventoryState"))
local LoadingState = require(script.Parent.Parent:WaitForChild("state"):WaitForChild("LoadingState"))
local McTexturePack = require(script.Parent.Parent:WaitForChild("textures"):WaitForChild("McTexturePack"))
local ArmorVisuals = require(script.Parent.Parent:WaitForChild("effects"):WaitForChild("ArmorVisuals"))
local ResponsiveUI = require(script.Parent:WaitForChild("ResponsiveUI"))
local ControlsMenu = require(script.Parent:WaitForChild("ControlsMenu"))
local HudNotifications = require(script.Parent:WaitForChild("HudNotifications"))

local pauseDataLoadingUntil = 0
local mailboxLoadingUntil = 0
local activeMarketEmptyLbl: TextLabel? = nil
local activeMailboxEmptyLbl: TextLabel? = nil

-- Palette matching MainMenuUI & Minecraft Bedrock Pause Menu
local C_BLACK = Color3.fromRGB(0, 0, 0)
local C_WHITE = Color3.fromRGB(255, 255, 255)
local C_TEXT_DARK = Color3.fromRGB(48, 48, 48)
local C_PANEL = Color3.fromRGB(198, 198, 198)
local C_PANEL_HI = Color3.fromRGB(255, 255, 255)
local C_PANEL_LO = Color3.fromRGB(85, 85, 85)
local C_RIGHT_PANEL = Color3.fromRGB(112, 112, 112)
local C_RIGHT_ROW = Color3.fromRGB(72, 72, 72)
local C_BTN = Color3.fromRGB(115, 115, 115)
local C_BTN_HOVER = Color3.fromRGB(130, 145, 178)
local C_BTN_LIGHT = Color3.fromRGB(210, 210, 210)
local C_BTN_LIGHT_HOVER = Color3.fromRGB(232, 236, 245)
local C_GREEN = Color3.fromRGB(60, 133, 39)
local C_GREEN_HI = Color3.fromRGB(98, 178, 70)
local C_GREEN_LO = Color3.fromRGB(36, 86, 22)
local C_RED = Color3.fromRGB(210, 62, 62)
local C_RED_LO = Color3.fromRGB(120, 32, 32)
local C_GOLD = Color3.fromRGB(252, 209, 22)
local C_GOLD_DARK = Color3.fromRGB(145, 98, 0)
local C_LIST_BG = Color3.fromRGB(20, 20, 20)
local C_ROW_BG = Color3.fromRGB(52, 52, 52)
local C_OK_GREEN = Color3.fromRGB(110, 235, 110)

local FONT_PIXEL = Enum.Font.Code

type SubScreen = "Home" | "Settings" | "Controls" | "Marketplace" | "DressingRoom" | "Invite" | "Achievements" | "Report" | "Mailbox" | "PvpWager" | "WorldSettings"

local pauseOpen = false
local activeSub: SubScreen = "Home"
local activeControlsCtrl: ControlsMenu.ControlsController? = nil
local marketTab: "Browse" | "Sell" = "Browse"
local marketSearchQuery = ""
local marketListings: { PauseSystemTypes.MarketListing } = {}
local mailboxItems: { PauseSystemTypes.MailItem } = {}
local achievementMap: { [string]: PauseSystemTypes.AchievementProgress } = {}
local worldMembers: { PauseSystemTypes.WorldMemberInfo } = {}
local clusterOnlinePlayers: { PauseSystemTypes.ClusterPlayerInfo } = {}
local worldAccess: PauseSystemTypes.WorldAccessInfo? = nil
local salePriceDraft = ""
local pendingWorldOffer: PauseSystemTypes.WorldSaleOffer? = nil
local keepInvRuleEnabled = PauseSystemTypes.DEFAULT_KEEP_INVENTORY
local keepInvEventLabel = ""
local pvpStatus: PauseSystemTypes.PvpWagerStatus = { active = false }
local selectedSellSlot: number? = nil
local sellQty = 1
local reportTargetUserId = 0
local reportCategory = PauseSystemTypes.REPORT_CATEGORIES[1]
local pendingInvite: { worldId: string, worldName: string, fromName: string }? = nil
local pendingPvpChallenge: { fromUserId: number, fromName: string, expiresAt: number }? = nil

-- Root ScreenGui
local gui = Instance.new("ScreenGui")
gui.Name = "BloxcraftPauseGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 22
gui.Parent = PlayerGui

-- Dim full-screen scrim (unscaled so dark dim always fills entire screen)
local overlay = Instance.new("Frame")
overlay.Name = "PauseOverlay"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
overlay.BackgroundTransparency = 0.45
overlay.BorderSizePixel = 0
overlay.Visible = false
overlay.Active = false
overlay.ZIndex = 1
overlay.Parent = gui

local pauseModalGate = Instance.new("TextButton")
pauseModalGate.Name = "PauseModalGate"
pauseModalGate.Size = UDim2.fromScale(1, 1)
pauseModalGate.BackgroundTransparency = 1
pauseModalGate.AutoButtonColor = false
pauseModalGate.Selectable = false
pauseModalGate.Text = ""
pauseModalGate.Modal = false
pauseModalGate.ZIndex = 0
pauseModalGate.Parent = overlay

local pauseStage = Instance.new("Frame")
pauseStage.Name = "PauseStage"
pauseStage.AnchorPoint = Vector2.new(0.5, 0.5)
pauseStage.Position = UDim2.fromScale(0.5, 0.5)
pauseStage.Size = UDim2.fromOffset(920, 500)
pauseStage.BackgroundTransparency = 1
pauseStage.ZIndex = 3
pauseStage.Parent = overlay

local scaleObj = Instance.new("UIScale")
scaleObj.Parent = pauseStage
local bannerTopY = 62

-- UI Helpers
local function addStroke(inst: GuiObject, color: Color3, thickness: number?)
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness or 2
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = inst
end

local function makeBevel(frame: GuiObject, bg: Color3, hi: Color3, lo: Color3, borderColor: Color3?)
	frame.BackgroundColor3 = bg
	frame.BorderSizePixel = 0
	local z = frame.ZIndex + 1

	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, 2)
	topBar.BackgroundColor3 = hi
	topBar.BorderSizePixel = 0
	topBar.ZIndex = z
	topBar.Parent = frame

	local leftBar = Instance.new("Frame")
	leftBar.Size = UDim2.new(0, 2, 1, 0)
	leftBar.BackgroundColor3 = hi
	leftBar.BorderSizePixel = 0
	leftBar.ZIndex = z
	leftBar.Parent = frame

	local botBar = Instance.new("Frame")
	botBar.Position = UDim2.new(0, 0, 1, -2)
	botBar.Size = UDim2.new(1, 0, 0, 2)
	botBar.BackgroundColor3 = lo
	botBar.BorderSizePixel = 0
	botBar.ZIndex = z
	botBar.Parent = frame

	local rightBar = Instance.new("Frame")
	rightBar.Position = UDim2.new(1, -2, 0, 0)
	rightBar.Size = UDim2.new(0, 2, 1, 0)
	rightBar.BackgroundColor3 = lo
	rightBar.BorderSizePixel = 0
	rightBar.ZIndex = z
	rightBar.Parent = frame

	if borderColor then
		addStroke(frame, borderColor, 2)
	end
end

local function makeMcButton(
	parent: Instance,
	text: string,
	pos: UDim2,
	size: UDim2,
	style: "Dark" | "Light" | "Green" | "Red",
	textSize: number?
): (TextButton, TextLabel)
	local base = if style == "Green"
		then C_GREEN
		elseif style == "Red" then C_RED
		elseif style == "Light" then C_BTN_LIGHT
		else C_BTN
	local hover = if style == "Green"
		then C_GREEN_HI
		elseif style == "Red" then Color3.fromRGB(235, 86, 86)
		elseif style == "Light" then C_BTN_LIGHT_HOVER
		else C_BTN_HOVER
	local hi = if style == "Green"
		then C_GREEN_HI
		elseif style == "Red" then Color3.fromRGB(245, 130, 130)
		elseif style == "Light" then C_PANEL_HI
		else Color3.fromRGB(165, 165, 165)
	local lo = if style == "Green"
		then C_GREEN_LO
		elseif style == "Red" then C_RED_LO
		elseif style == "Light" then C_PANEL_LO
		else Color3.fromRGB(68, 68, 68)
	local txtColor = if style == "Light" then C_TEXT_DARK else C_WHITE

	local btn = Instance.new("TextButton")
	btn.Position = pos
	btn.Size = size
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = 12
	btn.Parent = parent

	local texBg: ImageLabel? = nil
	if style == "Dark" then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.ZIndex = 13
		img.Parent = btn
		if McTexturePack.applyWidgetButton(img, "normal") then
			btn.BackgroundTransparency = 1
			btn.BorderSizePixel = 0
			texBg = img
		else
			img:Destroy()
		end
	end
	if not texBg then
		makeBevel(btn, base, hi, lo, C_BLACK)
	end

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = FONT_PIXEL
	lbl.Text = text
	lbl.TextSize = textSize or 18
	lbl.TextColor3 = txtColor
	lbl.ZIndex = 14
	lbl.Parent = btn

	if style ~= "Light" then
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(32, 32, 32)
		st.Thickness = 1.4
		st.Parent = lbl
	end

	btn.MouseEnter:Connect(function()
		if texBg then
			McTexturePack.applyWidgetButton(texBg, "hover")
		else
			btn.BackgroundColor3 = hover
		end
		if style == "Dark" then
			lbl.TextColor3 = Color3.fromRGB(255, 255, 160)
		end
	end)
	btn.MouseLeave:Connect(function()
		if texBg then
			McTexturePack.applyWidgetButton(texBg, "normal")
		else
			btn.BackgroundColor3 = base
		end
		lbl.TextColor3 = txtColor
	end)

	return btn, lbl
end

local function makeLabel(parent: Instance, text: string, pos: UDim2, size: UDim2, color: Color3, textSize: number, align: Enum.TextXAlignment?, z: number?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Position = pos
	lbl.Size = size
	lbl.BackgroundTransparency = 1
	lbl.Font = FONT_PIXEL
	lbl.Text = tostring(text or "")
	lbl.TextColor3 = color
	lbl.TextSize = textSize
	lbl.TextXAlignment = align or Enum.TextXAlignment.Left
	lbl.ZIndex = z or 15
	lbl.Parent = parent
	return lbl
end

local function px(parent: Instance, x: number, y: number, w: number, h: number, c: Color3, z: number)
	local f = Instance.new("Frame")
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = c
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
end

local function setSpriteIcon(img: ImageLabel, key: string)
	local ok = McTexturePack.applyGuiSprite(img, key)
	img.ScaleType = Enum.ScaleType.Fit
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	if not ok then
		img.Visible = true
		task.delay(0.4, function()
			if img.Parent then
				McTexturePack.applyGuiSprite(img, key)
				img.ScaleType = Enum.ScaleType.Fit
				img.ResampleMode = Enum.ResamplerMode.Pixelated
			end
		end)
	end
end

local function makeSpriteIcon(parent: Instance, key: string, pos: UDim2, size: UDim2, z: number): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = "Sprite_" .. key
	img.Position = pos
	img.Size = size
	img.BackgroundTransparency = 1
	img.ZIndex = z
	img.Parent = parent
	setSpriteIcon(img, key)
	return img
end

--------------------------------------------------------------------------------
-- WORLD INVITE, OPERATOR OFFER & CHALLENGE BANNERS (outside Pause overlay)
--------------------------------------------------------------------------------
local function showToast(msg: string, color: Color3?)
	HudNotifications.show(msg, color)
end

local inviteBanner = Instance.new("Frame")
inviteBanner.AnchorPoint = Vector2.new(0.5, 0)
inviteBanner.Position = UDim2.new(0.5, 0, 0, 62)
inviteBanner.Size = UDim2.fromOffset(420, 74)
inviteBanner.Visible = false
inviteBanner.ZIndex = 88
inviteBanner.Parent = gui
makeBevel(inviteBanner, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)
local inviteTitleLbl = makeLabel(inviteBanner, "World Invite", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 22), C_TEXT_DARK, 16, Enum.TextXAlignment.Left, 90)
local acceptInviteBtn = makeMcButton(inviteBanner, "Accept & Join", UDim2.fromOffset(12, 36), UDim2.fromOffset(230, 28), "Green", 14)
acceptInviteBtn.ZIndex = 90
local declineInviteBtn = makeMcButton(inviteBanner, "Decline", UDim2.fromOffset(252, 36), UDim2.fromOffset(156, 28), "Dark", 14)
declineInviteBtn.ZIndex = 90

local pvpBanner = Instance.new("Frame")
pvpBanner.AnchorPoint = Vector2.new(0.5, 0)
pvpBanner.Position = UDim2.new(0.5, 0, 0, 62)
pvpBanner.Size = UDim2.fromOffset(440, 78)
pvpBanner.Visible = false
pvpBanner.ZIndex = 89
pvpBanner.Parent = gui
makeBevel(pvpBanner, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)
local pvpTitleLbl = makeLabel(pvpBanner, "Taruhan PvP Challenge (Keep Inv OFF)", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 22), C_RED, 15, Enum.TextXAlignment.Left, 91)
local acceptPvpBtn = makeMcButton(pvpBanner, "Terima Taruhan", UDim2.fromOffset(12, 38), UDim2.fromOffset(238, 28), "Red", 14)
acceptPvpBtn.ZIndex = 91
local declinePvpBtn = makeMcButton(pvpBanner, "Tolak", UDim2.fromOffset(260, 38), UDim2.fromOffset(168, 28), "Dark", 14)
declinePvpBtn.ZIndex = 91

local worldOfferBanner = Instance.new("Frame")
worldOfferBanner.AnchorPoint = Vector2.new(0.5, 0)
worldOfferBanner.Position = UDim2.new(0.5, 0, 0, 62)
worldOfferBanner.Size = UDim2.fromOffset(440, 78)
worldOfferBanner.Visible = false
worldOfferBanner.ZIndex = 90
worldOfferBanner.Parent = gui
makeBevel(worldOfferBanner, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)
local worldOfferTitleLbl = makeLabel(worldOfferBanner, "Tawaran Operator World", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 22), C_TEXT_DARK, 15, Enum.TextXAlignment.Left, 92)
local acceptOfferBtn = makeMcButton(worldOfferBanner, "Beli Operator (Coins)", UDim2.fromOffset(12, 38), UDim2.fromOffset(248, 28), "Green", 14)
acceptOfferBtn.ZIndex = 92
local declineOfferBtn = makeMcButton(worldOfferBanner, "Tolak", UDim2.fromOffset(270, 38), UDim2.fromOffset(158, 28), "Dark", 14)
declineOfferBtn.ZIndex = 92

--------------------------------------------------------------------------------
-- PAUSE HOME LAYER (Matches Minecraft Bedrock Pause Reference)
--------------------------------------------------------------------------------
local homeLayer = Instance.new("Frame")
homeLayer.Name = "PauseHomeLayer"
homeLayer.Size = UDim2.fromScale(1, 1)
homeLayer.BackgroundTransparency = 1
homeLayer.ZIndex = 5
homeLayer.Parent = pauseStage

-- Left Panel: 4 classic Pause Menu buttons inside dark-edged beveled card
local leftCard = Instance.new("Frame")
leftCard.AnchorPoint = Vector2.new(0, 0.5)
leftCard.Position = UDim2.new(0.055, 0, 0.45, 0)
leftCard.Size = UDim2.fromOffset(274, 228)
leftCard.ZIndex = 8
leftCard.Parent = homeLayer
makeBevel(leftCard, Color3.fromRGB(130, 130, 130), C_PANEL_HI, C_PANEL_LO, C_BLACK)

local resumeBtn, resumeLbl = makeMcButton(leftCard, "Resume Game", UDim2.fromOffset(10, 10), UDim2.fromOffset(254, 46), "Light", 18)
local settingsBtn, settingsLbl = makeMcButton(leftCard, "Settings", UDim2.fromOffset(10, 62), UDim2.fromOffset(254, 46), "Light", 18)
local marketplaceBtn, marketplaceLbl = makeMcButton(leftCard, "Marketplace", UDim2.fromOffset(10, 114), UDim2.fromOffset(254, 46), "Light", 18)
local saveQuitBtn, saveQuitLbl = makeMcButton(leftCard, "Save & Quit", UDim2.fromOffset(10, 166), UDim2.fromOffset(254, 46), "Light", 18)

-- Center: 3D Roblox Character Viewport + Dressing Room button
local avatarHolder = Instance.new("Frame")
avatarHolder.AnchorPoint = Vector2.new(0.5, 0.5)
avatarHolder.Position = UDim2.new(0.51, 0, 0.46, 0)
avatarHolder.Size = UDim2.fromOffset(170, 240)
avatarHolder.BackgroundTransparency = 1
avatarHolder.ZIndex = 8
avatarHolder.Parent = homeLayer

type AvatarPreviewState = {
	viewport: ViewportFrame,
	worldModel: WorldModel,
	cam: Camera,
	clone: Model?,
}

local function createRobloxAvatarPreview(parent: Instance, pos: UDim2, size: UDim2, z: number?): AvatarPreviewState
	local vp = Instance.new("ViewportFrame")
	vp.Position = pos
	vp.Size = size
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(195, 195, 195)
	vp.LightColor = Color3.fromRGB(255, 255, 255)
	vp.LightDirection = Vector3.new(-1, -2, -2)
	vp.ZIndex = z or 10
	vp.Parent = parent

	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = vp

	local cam = Instance.new("Camera")
	cam.FieldOfView = 38
	cam.CFrame = CFrame.lookAt(Vector3.new(0.4, 0.6, -7.2), Vector3.new(0, 0.2, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam

	return {
		viewport = vp,
		worldModel = worldModel,
		cam = cam,
		clone = nil,
	}
end

local homeAvatarPreview = createRobloxAvatarPreview(avatarHolder, UDim2.fromOffset(5, 0), UDim2.fromOffset(160, 196), 10)
local activeSubAvatarPreview: AvatarPreviewState? = nil
local dressingRoomBtn = makeMcButton(avatarHolder, "Dressing Room", UDim2.fromOffset(11, 200), UDim2.fromOffset(148, 36), "Light", 15)

-- Right Panel: Active World, Role Badges (MC sprites), Coins-only Operator Sale, Invite, & Roster
local rightPanel = Instance.new("Frame")
rightPanel.AnchorPoint = Vector2.new(1, 0.5)
rightPanel.Position = UDim2.new(1, -22, 0.56, 0)
rightPanel.Size = UDim2.fromOffset(290, 396)
rightPanel.ZIndex = 8
rightPanel.Parent = homeLayer
makeBevel(rightPanel, C_RIGHT_PANEL, Color3.fromRGB(162, 162, 162), Color3.fromRGB(56, 56, 56), C_BLACK)

local rightWorldTitleLbl = makeLabel(rightPanel, "My World", UDim2.fromOffset(10, 6), UDim2.new(1, -122, 0, 22), C_WHITE, 16, Enum.TextXAlignment.Left, 12)
rightWorldTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

local myRolePill = Instance.new("Frame")
myRolePill.AnchorPoint = Vector2.new(1, 0)
myRolePill.Position = UDim2.new(1, -10, 0, 5)
myRolePill.Size = UDim2.fromOffset(104, 24)
myRolePill.BackgroundColor3 = Color3.fromRGB(48, 48, 48)
myRolePill.BorderSizePixel = 0
myRolePill.ZIndex = 12
myRolePill.Parent = rightPanel
addStroke(myRolePill, C_BLACK, 1.5)
local myRoleIcon = makeSpriteIcon(myRolePill, "role_operator", UDim2.fromOffset(4, 3), UDim2.fromOffset(18, 18), 14)
local myRoleLbl = makeLabel(myRolePill, "Operator", UDim2.fromOffset(25, 0), UDim2.new(1, -28, 1, 0), C_GOLD, 11, Enum.TextXAlignment.Left, 14)

-- Owner / Host Card with Minecraft Operator Crown sprite
local ownerRow = Instance.new("Frame")
ownerRow.Position = UDim2.fromOffset(10, 32)
ownerRow.Size = UDim2.new(1, -20, 0, 36)
ownerRow.ZIndex = 10
ownerRow.Parent = rightPanel
makeBevel(ownerRow, C_RIGHT_ROW, Color3.fromRGB(108, 108, 108), Color3.fromRGB(42, 42, 42), C_BLACK)

local hostGreenIcon = Instance.new("Frame")
hostGreenIcon.Position = UDim2.fromOffset(5, 5)
hostGreenIcon.Size = UDim2.fromOffset(26, 26)
hostGreenIcon.BackgroundColor3 = Color3.fromRGB(110, 195, 52)
hostGreenIcon.BorderSizePixel = 0
hostGreenIcon.ZIndex = 12
hostGreenIcon.Parent = ownerRow
addStroke(hostGreenIcon, C_BLACK, 2)
px(hostGreenIcon, 5, 5, 16, 5, Color3.fromRGB(165, 232, 88), 13)
px(hostGreenIcon, 5, 12, 16, 9, Color3.fromRGB(72, 148, 32), 13)

local hostNameLbl = makeLabel(ownerRow, LocalPlayer.DisplayName, UDim2.fromOffset(38, 0), UDim2.new(1, -74, 1, 0), C_WHITE, 14, Enum.TextXAlignment.Left, 12)
hostNameLbl.TextTruncate = Enum.TextTruncate.AtEnd

local crownBadge = Instance.new("Frame")
crownBadge.Position = UDim2.new(1, -31, 0, 4)
crownBadge.Size = UDim2.fromOffset(28, 28)
crownBadge.BackgroundColor3 = C_RIGHT_ROW
crownBadge.BorderSizePixel = 0
crownBadge.ZIndex = 12
crownBadge.Parent = ownerRow
addStroke(crownBadge, C_BLACK, 2)
makeSpriteIcon(crownBadge, "role_operator", UDim2.fromOffset(4, 4), UDim2.fromOffset(20, 20), 14)

-- Coins-only Operator Sale / Buy Bar
local saleBar = Instance.new("Frame")
saleBar.Position = UDim2.fromOffset(10, 72)
saleBar.Size = UDim2.new(1, -20, 0, 36)
saleBar.BackgroundTransparency = 1
saleBar.ZIndex = 10
saleBar.Parent = rightPanel

local saleOwnerBar = Instance.new("Frame")
saleOwnerBar.Size = UDim2.fromScale(1, 1)
saleOwnerBar.BackgroundColor3 = Color3.fromRGB(58, 58, 58)
saleOwnerBar.BorderSizePixel = 0
saleOwnerBar.ZIndex = 11
saleOwnerBar.Parent = saleBar
addStroke(saleOwnerBar, C_BLACK, 2)
makeSpriteIcon(saleOwnerBar, "role_make_op", UDim2.fromOffset(5, 9), UDim2.fromOffset(18, 18), 13)

local salePriceBox = Instance.new("TextBox")
salePriceBox.Position = UDim2.fromOffset(27, 4)
salePriceBox.Size = UDim2.new(1, -138, 0, 28)
salePriceBox.BackgroundColor3 = Color3.fromRGB(26, 26, 26)
salePriceBox.BorderSizePixel = 0
salePriceBox.Font = FONT_PIXEL
salePriceBox.PlaceholderText = "Coins..."
salePriceBox.PlaceholderColor3 = Color3.fromRGB(145, 145, 145)
salePriceBox.Text = ""
salePriceBox.TextColor3 = C_GOLD
salePriceBox.TextSize = 13
salePriceBox.ClearTextOnFocus = false
salePriceBox.ZIndex = 13
salePriceBox.Parent = saleOwnerBar
addStroke(salePriceBox, Color3.fromRGB(95, 95, 95), 1)
salePriceBox:GetPropertyChangedSignal("Text"):Connect(function()
	salePriceDraft = salePriceBox.Text
end)

local setSaleBtn = makeMcButton(saleOwnerBar, "Jual Op", UDim2.new(1, -108, 0, 3), UDim2.fromOffset(60, 30), "Green", 12)
setSaleBtn.ZIndex = 13
local cancelSaleBtn = makeMcButton(saleOwnerBar, "Batal", UDim2.new(1, -45, 0, 3), UDim2.fromOffset(42, 30), "Red", 12)
cancelSaleBtn.ZIndex = 13

local saleVisitorBar = Instance.new("Frame")
saleVisitorBar.Size = UDim2.fromScale(1, 1)
saleVisitorBar.BackgroundTransparency = 1
saleVisitorBar.Visible = false
saleVisitorBar.ZIndex = 11
saleVisitorBar.Parent = saleBar

local buyOpBtn, buyOpLbl = makeMcButton(saleVisitorBar, "Beli Operator", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), "Green", 13)
buyOpBtn.ZIndex = 12
makeSpriteIcon(buyOpBtn, "role_make_op", UDim2.fromOffset(8, 9), UDim2.fromOffset(18, 18), 15)

local lockedStatusPill = Instance.new("Frame")
lockedStatusPill.Size = UDim2.fromScale(1, 1)
lockedStatusPill.BackgroundColor3 = Color3.fromRGB(54, 54, 54)
lockedStatusPill.BorderSizePixel = 0
lockedStatusPill.ZIndex = 11
lockedStatusPill.Parent = saleVisitorBar
addStroke(lockedStatusPill, C_BLACK, 2)
local lockedStatusIcon = makeSpriteIcon(lockedStatusPill, "icon_locked", UDim2.fromOffset(7, 8), UDim2.fromOffset(16, 20), 13)
local lockedStatusLbl = makeLabel(lockedStatusPill, "Pengunjung (Butuh Anggota)", UDim2.fromOffset(28, 0), UDim2.new(1, -34, 1, 0), Color3.fromRGB(220, 220, 220), 12, Enum.TextXAlignment.Left, 13)

local inviteToGameBtn, inviteToGameLbl = makeMcButton(rightPanel, "Invite", UDim2.fromOffset(10, 112), UDim2.new(0.48, -12, 0, 34), "Light", 14)
local worldConfigBtn = makeMcButton(rightPanel, "Server World", UDim2.new(0.48, 2, 0, 112), UDim2.new(0.52, -12, 0, 34), "Green", 14)
worldConfigBtn.Visible = false

local playersHeaderLbl = makeLabel(rightPanel, "Players in World", UDim2.fromOffset(12, 150), UDim2.new(1, -24, 0, 18), Color3.fromRGB(232, 232, 232), 12, Enum.TextXAlignment.Left, 12)
playersHeaderLbl.TextTruncate = Enum.TextTruncate.AtEnd
local rosterScroll = Instance.new("ScrollingFrame")
rosterScroll.Position = UDim2.fromOffset(10, 170)
rosterScroll.Size = UDim2.new(1, -20, 1, -178)
rosterScroll.BackgroundColor3 = Color3.fromRGB(82, 82, 82)
rosterScroll.BorderSizePixel = 0
rosterScroll.ScrollBarThickness = 5
rosterScroll.CanvasSize = UDim2.new()
rosterScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
rosterScroll.ZIndex = 10
rosterScroll.Parent = rightPanel
addStroke(rosterScroll, C_BLACK, 2)
local rosterLayout = Instance.new("UIListLayout")
rosterLayout.Padding = UDim.new(0, 4)
rosterLayout.Parent = rosterScroll

-- Bottom-Left 4 Square Icon Buttons: Achieve, Mail, PvP Wager & Report
local bottomLeftBar = Instance.new("Frame")
bottomLeftBar.AnchorPoint = Vector2.new(0, 1)
bottomLeftBar.Position = UDim2.new(0.055, 0, 1, -24)
bottomLeftBar.Size = UDim2.fromOffset(244, 66)
bottomLeftBar.BackgroundTransparency = 1
bottomLeftBar.ZIndex = 10
bottomLeftBar.Parent = homeLayer

local achIconBtn = makeMcButton(bottomLeftBar, "", UDim2.fromOffset(0, 0), UDim2.fromOffset(48, 48), "Light", 12)
-- Pixel Gold Trophy icon inside button 1
px(achIconBtn, 14, 10, 20, 12, C_GOLD, 16)
px(achIconBtn, 10, 12, 4, 8, C_GOLD_DARK, 16)
px(achIconBtn, 34, 12, 4, 8, C_GOLD_DARK, 16)
px(achIconBtn, 20, 22, 8, 8, C_GOLD_DARK, 16)
px(achIconBtn, 15, 30, 18, 6, C_GOLD, 16)
px(achIconBtn, 18, 13, 4, 5, Color3.fromRGB(255, 245, 170), 17)
makeLabel(bottomLeftBar, "Achieve", UDim2.fromOffset(-4, 50), UDim2.fromOffset(56, 16), C_WHITE, 12, Enum.TextXAlignment.Center, 12)

local mailIconBtn = makeMcButton(bottomLeftBar, "", UDim2.fromOffset(60, 0), UDim2.fromOffset(48, 48), "Light", 12)
-- Pixel Envelope icon inside button 2
px(mailIconBtn, 9, 13, 30, 22, Color3.fromRGB(244, 240, 225), 16)
px(mailIconBtn, 11, 15, 26, 3, Color3.fromRGB(186, 175, 150), 17)
px(mailIconBtn, 15, 18, 18, 3, Color3.fromRGB(186, 175, 150), 17)
px(mailIconBtn, 21, 21, 6, 4, C_RED, 18)
local mailBadgeFrame = Instance.new("Frame")
mailBadgeFrame.Position = UDim2.fromOffset(30, -4)
mailBadgeFrame.Size = UDim2.fromOffset(22, 18)
mailBadgeFrame.BackgroundColor3 = C_RED
mailBadgeFrame.BorderSizePixel = 0
mailBadgeFrame.Visible = false
mailBadgeFrame.ZIndex = 20
mailBadgeFrame.Parent = mailIconBtn
addStroke(mailBadgeFrame, C_BLACK, 2)
local mailBadgeLbl = makeLabel(mailBadgeFrame, "0", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C_WHITE, 11, Enum.TextXAlignment.Center, 21)
makeLabel(bottomLeftBar, "Pesan", UDim2.fromOffset(56, 50), UDim2.fromOffset(56, 16), C_WHITE, 12, Enum.TextXAlignment.Center, 12)

local pvpIconBtn = makeMcButton(bottomLeftBar, "", UDim2.fromOffset(120, 0), UDim2.fromOffset(48, 48), "Light", 12)
-- Pixel Diamond Sword cross icon inside button 3
px(pvpIconBtn, 11, 31, 6, 6, Color3.fromRGB(110, 74, 38), 16)
px(pvpIconBtn, 15, 27, 6, 6, C_GOLD, 16)
px(pvpIconBtn, 20, 21, 12, 6, Color3.fromRGB(70, 225, 232), 16)
px(pvpIconBtn, 26, 15, 10, 8, Color3.fromRGB(120, 242, 248), 16)
px(pvpIconBtn, 31, 11, 6, 6, Color3.fromRGB(205, 255, 255), 17)
local pvpActiveDot = Instance.new("Frame")
pvpActiveDot.Position = UDim2.fromOffset(34, -2)
pvpActiveDot.Size = UDim2.fromOffset(14, 14)
pvpActiveDot.BackgroundColor3 = C_RED
pvpActiveDot.BorderSizePixel = 0
pvpActiveDot.Visible = false
pvpActiveDot.ZIndex = 20
pvpActiveDot.Parent = pvpIconBtn
addStroke(pvpActiveDot, C_BLACK, 2)
makeLabel(bottomLeftBar, "PvP", UDim2.fromOffset(116, 50), UDim2.fromOffset(56, 16), C_WHITE, 12, Enum.TextXAlignment.Center, 12)

local reportIconBtn = makeMcButton(bottomLeftBar, "", UDim2.fromOffset(180, 0), UDim2.fromOffset(48, 48), "Light", 12)
-- Pixel Report Flag / Alert Shield icon inside button 4
px(reportIconBtn, 12, 9, 24, 24, C_RED, 16)
px(reportIconBtn, 14, 33, 20, 4, C_RED_LO, 16)
px(reportIconBtn, 22, 13, 4, 12, C_WHITE, 17)
px(reportIconBtn, 22, 27, 4, 4, C_WHITE, 17)
makeLabel(bottomLeftBar, "Report", UDim2.fromOffset(176, 50), UDim2.fromOffset(56, 16), C_WHITE, 12, Enum.TextXAlignment.Center, 12)

--------------------------------------------------------------------------------
-- CENTERED SUB-PANELS (Settings / Marketplace / Dressing Room / Invite / Ach / Report)
--------------------------------------------------------------------------------
local subPanel = Instance.new("Frame")
subPanel.AnchorPoint = Vector2.new(0.5, 0.5)
subPanel.Position = UDim2.new(0.5, 0, 0.53, 0)
subPanel.Size = UDim2.fromOffset(720, 430)
subPanel.Visible = false
subPanel.ZIndex = 15
subPanel.Parent = overlay
makeBevel(subPanel, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)
ResponsiveUI.enableTouchScroll(rosterScroll, nil, function()
	return not subPanel.Visible
end)

local subHeader = Instance.new("Frame")
subHeader.Position = UDim2.fromOffset(10, 10)
subHeader.Size = UDim2.new(1, -20, 0, 38)
subHeader.BackgroundTransparency = 1
subHeader.ZIndex = 17
subHeader.Parent = subPanel

local backHomeBtn = makeMcButton(subHeader, "< Back", UDim2.fromOffset(0, 0), UDim2.fromOffset(92, 34), "Dark", 15)
backHomeBtn.ZIndex = 18
local subTitleLbl = makeLabel(subHeader, "Settings", UDim2.fromOffset(106, 0), UDim2.new(1, -260, 0, 34), C_TEXT_DARK, 22, Enum.TextXAlignment.Left, 18)
local subCoinsLbl = makeLabel(subHeader, "0 Coins", UDim2.new(1, -150, 0, 0), UDim2.fromOffset(150, 34), C_GOLD_DARK, 17, Enum.TextXAlignment.Right, 18)

local subBody = Instance.new("Frame")
subBody.Position = UDim2.fromOffset(12, 54)
subBody.Size = UDim2.new(1, -24, 1, -66)
subBody.BackgroundTransparency = 1
subBody.ZIndex = 17
subBody.Parent = subPanel

local function clearChildren(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function makeScrollList(parent: Instance, pos: UDim2, size: UDim2): ScrollingFrame
	local sf = Instance.new("ScrollingFrame")
	sf.Position = pos
	sf.Size = size
	sf.BackgroundColor3 = C_LIST_BG
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 7
	sf.CanvasSize = UDim2.new()
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.ZIndex = 19
	sf.Parent = parent
	addStroke(sf, C_BLACK, 2)
	ResponsiveUI.enableTouchScroll(sf)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = sf
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = sf
	return sf
end

-- Helper to render live Roblox Character + equipped armor inside pause viewports
local function getEquippedArmorIds(): ArmorVisuals.EquippedArmor
	local function getSlotItem(slotIdx: number, attrName: string): number?
		local st = InventoryState.getSlot(slotIdx)
		if st and st.itemId and st.itemId > 0 then
			return st.itemId
		end
		local attr = LocalPlayer:GetAttribute(attrName)
		return if type(attr) == "number" and attr > 0 then attr else nil
	end
	return {
		helmet = getSlotItem(37, "ArmorSlot37"),
		chestplate = getSlotItem(38, "ArmorSlot38"),
		leggings = getSlotItem(39, "ArmorSlot39"),
		boots = getSlotItem(40, "ArmorSlot40"),
	}
end

local function rebuildAvatarPreview(preview: AvatarPreviewState?)
	if not preview then
		return
	end
	local sourceChar = LocalPlayer.Character
	if not sourceChar or not sourceChar.Parent then
		return
	end
	if not sourceChar:FindFirstChild("Head") or not (sourceChar:FindFirstChild("UpperTorso") or sourceChar:FindFirstChild("Torso")) then
		return
	end
	local clone = ArmorVisuals.cloneCharacterForPreview(sourceChar)
	if not clone then
		return
	end
	if preview.clone then
		preview.clone:Destroy()
		preview.clone = nil
	end
	clone:PivotTo(CFrame.identity)
	clone.Parent = preview.worldModel
	ArmorVisuals.applyArmor(clone, getEquippedArmorIds())

	local cf, size = clone:GetBoundingBox()
	local frameH = math.clamp(size.Y, 4.2, 8.5)
	local dist = (frameH * 0.56) / math.tan(math.rad(preview.cam.FieldOfView * 0.5))
	local center = cf.Position
	preview.cam.CFrame = CFrame.lookAt(center + Vector3.new(0.45, frameH * 0.03, -dist), center)
	preview.clone = clone
end

local function refreshAllAvatarPreviews()
	rebuildAvatarPreview(homeAvatarPreview)
	if activeSubAvatarPreview then
		rebuildAvatarPreview(activeSubAvatarPreview)
	end
end

local function refreshCoinsReadout()
	local c = tonumber(LocalPlayer:GetAttribute("Coins")) or 0
	subCoinsLbl.Text = string.format("%d Coins", c)
end

local function cleanupControlsCtrl()
	if activeControlsCtrl then
		activeControlsCtrl.destroy()
		activeControlsCtrl = nil
	end
end

local function closePauseMenu()
	cleanupControlsCtrl()
	pauseOpen = false
	activeSub = "Home"
	InventoryState.setPauseMenuOpen(false)
	pauseModalGate.Modal = false
	overlay.Visible = false
	overlay.Active = false
end

local renderSubPanel: () -> ()
local renderMailbox: () -> ()
local renderPvpWager: () -> ()

local function openSub(sub: SubScreen)
	if sub ~= "Controls" then
		cleanupControlsCtrl()
	end
	activeSub = sub
	homeLayer.Visible = (sub == "Home")
	subPanel.Visible = (sub ~= "Home")
	refreshCoinsReadout()
	if sub ~= "Home" then
		renderSubPanel()
	end
end

local function getRoleAppearance(role: string): (string, string, Color3)
	if role == "operator" then
		return "role_operator", "Operator", C_GOLD
	elseif role == "member" then
		return "role_member", "Anggota", C_OK_GREEN
	end
	return "role_visitor", "Pengunjung", Color3.fromRGB(205, 210, 220)
end

local function refreshHomeRoster()
	local wName = tostring(LocalPlayer:GetAttribute("ActiveWorldName") or "")
	rightWorldTitleLbl.Text = if wName ~= "" then wName else "My World"
	local ownerName = tostring(LocalPlayer:GetAttribute("ActiveWorldOwnerName") or "")
	hostNameLbl.Text = if ownerName ~= "" then ownerName else LocalPlayer.DisplayName

	local myRole = if worldAccess
		then worldAccess.myRole
		else tostring(LocalPlayer:GetAttribute("ActiveWorldRole") or "")
	if myRole ~= "operator" and myRole ~= "member" and myRole ~= "visitor" then
		local ownerId = tonumber(LocalPlayer:GetAttribute("ActiveWorldOwnerId")) or 0
		myRole = if ownerId == LocalPlayer.UserId then "operator" else "visitor"
	end

	local roleSpriteKey, roleLabelText, roleColor = getRoleAppearance(myRole)
	setSpriteIcon(myRoleIcon, roleSpriteKey)
	myRoleLbl.Text = roleLabelText
	myRoleLbl.TextColor3 = roleColor

	local salePrice: number? = if worldAccess and worldAccess.salePriceCoins
		then worldAccess.salePriceCoins
		else (function()
			local attr = tonumber(LocalPlayer:GetAttribute("ActiveWorldSalePrice"))
			return if attr and attr >= 1 then math.floor(attr) else nil
		end)()

	local isOperator = (myRole == "operator")
	saleOwnerBar.Visible = isOperator
	saleVisitorBar.Visible = not isOperator

	worldConfigBtn.Visible = isOperator
	if isOperator then
		inviteToGameBtn.Position = UDim2.fromOffset(10, 112)
		inviteToGameBtn.Size = UDim2.new(0.48, -12, 0, 34)
		inviteToGameLbl.Text = "Invite"
	else
		inviteToGameBtn.Position = UDim2.fromOffset(10, 112)
		inviteToGameBtn.Size = UDim2.new(1, -20, 0, 34)
		inviteToGameLbl.Text = "Invite to Game"
	end

	local maxCap = if worldAccess then math.clamp(math.floor(worldAccess.maxPlayers or 30), 1, 30) else (tonumber(LocalPlayer:GetAttribute("ActiveWorldMaxPlayers")) or 30)
	local worldIsOpen = if worldAccess then (worldAccess.isOpen ~= false) else (LocalPlayer:GetAttribute("ActiveWorldIsOpen") ~= false)

	if isOperator then
		cancelSaleBtn.Visible = (salePrice ~= nil)
		if not salePriceBox:IsFocused() then
			if salePrice then
				salePriceBox.Text = tostring(salePrice)
			elseif salePriceDraft ~= "" then
				salePriceBox.Text = salePriceDraft
			end
		end
	else
		if salePrice then
			buyOpBtn.Visible = true
			lockedStatusPill.Visible = false
			buyOpLbl.Text = string.format("   Beli Op: %d Coins", salePrice)
		else
			buyOpBtn.Visible = false
			lockedStatusPill.Visible = true
			if myRole == "member" then
				setSpriteIcon(lockedStatusIcon, "role_member")
				lockedStatusLbl.Text = "Anggota (Boleh Bangun)"
				lockedStatusLbl.TextColor3 = C_OK_GREEN
			else
				setSpriteIcon(lockedStatusIcon, "icon_locked")
				lockedStatusLbl.Text = "Pengunjung (Butuh Anggota)"
				lockedStatusLbl.TextColor3 = Color3.fromRGB(220, 220, 220)
			end
		end
	end

	clearChildren(rosterScroll)
	local members = worldMembers
	if #members == 0 then
		members = {
			{
				userId = LocalPlayer.UserId,
				name = LocalPlayer.Name,
				displayName = LocalPlayer.DisplayName,
				isOwner = isOperator,
				role = myRole :: PauseSystemTypes.WorldRole,
			},
		}
	end

	playersHeaderLbl.Text = string.format(
		"Pemain (%d/%d) · %s",
		#members,
		maxCap,
		if worldIsOpen then "TERBUKA" else "DITUTUP"
	)
	playersHeaderLbl.TextColor3 = if worldIsOpen then Color3.fromRGB(190, 240, 190) else Color3.fromRGB(245, 165, 165)

	for _, m in members do
		local mRole = tostring(m.role or (if m.isOwner then "operator" else "visitor"))
		local mSprite, mRoleName, mRoleCol = getRoleAppearance(mRole)
		local showOpControls = isOperator and (m.userId ~= LocalPlayer.UserId)

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, if showOpControls then 60 else 34)
		row.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
		row.BorderSizePixel = 0
		row.ZIndex = 12
		row.Parent = rosterScroll
		addStroke(row, C_BLACK, 1)

		makeSpriteIcon(row, mSprite, UDim2.fromOffset(6, 7), UDim2.fromOffset(20, 20), 14)

		local nameRightPad = if showOpControls then 74 else 6
		local tag = if m.userId == LocalPlayer.UserId then " (Kamu)" else ""
		local nameLbl = makeLabel(
			row,
			m.displayName .. tag,
			UDim2.fromOffset(32, 2),
			UDim2.new(1, -(32 + nameRightPad), 0, 16),
			C_WHITE,
			12,
			Enum.TextXAlignment.Left,
			13
		)
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		makeLabel(
			row,
			mRoleName,
			UDim2.fromOffset(32, 17),
			UDim2.new(1, -(32 + nameRightPad), 0, 14),
			mRoleCol,
			10,
			Enum.TextXAlignment.Left,
			13
		)

		if showOpControls then
			local nextAllow = (mRole ~= "member")
			local toggleText = if mRole == "member" then "-Anggota" else "+Anggota"
			local toggleStyle: "Green" | "Red" = if mRole == "member" then "Red" else "Green"
			local accessBtn = makeMcButton(row, toggleText, UDim2.new(1, -72, 0, 4), UDim2.fromOffset(66, 24), toggleStyle, 10)
			accessBtn.ZIndex = 14
			accessBtn.Activated:Connect(function()
				PauseAction:FireServer({
					action = "SetMemberAccess",
					targetUserId = m.userId,
					allow = nextAllow,
				})
			end)

			local kickBtn = makeMcButton(row, "Kick", UDim2.fromOffset(6, 33), UDim2.fromOffset(56, 22), "Dark", 10)
			kickBtn.ZIndex = 14
			kickBtn.Activated:Connect(function()
				PauseAction:FireServer({
					action = "KickWorldPlayer",
					targetUserId = m.userId,
					targetName = m.displayName,
					ban = false,
				})
			end)

			local banBtn = makeMcButton(row, "Ban", UDim2.fromOffset(66, 33), UDim2.fromOffset(54, 22), "Red", 10)
			banBtn.ZIndex = 14
			banBtn.Activated:Connect(function()
				PauseAction:FireServer({
					action = "KickWorldPlayer",
					targetUserId = m.userId,
					targetName = m.displayName,
					ban = true,
				})
			end)

			local offerBtn = makeMcButton(row, "Jual Op", UDim2.new(1, -72, 0, 33), UDim2.fromOffset(66, 22), "Dark", 10)
			offerBtn.ZIndex = 14
			offerBtn.Activated:Connect(function()
				local parsed = tonumber((salePriceBox.Text:gsub("%s+", "")))
				if not parsed or parsed < 1 or math.floor(parsed) ~= parsed then
					showToast("Isi harga Coins (>= 1) di atas lalu tekan Jual Op!", C_GOLD)
					salePriceBox:CaptureFocus()
					return
				end
				PauseAction:FireServer({
					action = "OfferWorldOperator",
					targetUserId = m.userId,
					priceCoins = parsed,
				})
			end)
		end
	end
end

setSaleBtn.Activated:Connect(function()
	local parsed = tonumber((salePriceBox.Text:gsub("%s+", "")))
	if not parsed or parsed < 1 or math.floor(parsed) ~= parsed then
		showToast("Jual Operator hanya pakai Coins bulat >= 1!", C_RED)
		salePriceBox:CaptureFocus()
		return
	end
	PauseAction:FireServer({
		action = "SetWorldSalePrice",
		priceCoins = parsed,
	})
end)

cancelSaleBtn.Activated:Connect(function()
	salePriceDraft = ""
	salePriceBox.Text = ""
	PauseAction:FireServer({
		action = "SetWorldSalePrice",
		priceCoins = 0,
	})
end)

buyOpBtn.Activated:Connect(function()
	local activeId = tostring(LocalPlayer:GetAttribute("ActiveWorldId") or "")
	local expectedPrice = if worldAccess and worldAccess.salePriceCoins
		then worldAccess.salePriceCoins
		else tonumber(LocalPlayer:GetAttribute("ActiveWorldSalePrice"))
	PauseAction:FireServer({
		action = "BuyWorldOperator",
		worldId = activeId,
		expectedPrice = expectedPrice,
	})
end)

--------------------------------------------------------------------------------
-- SUB-PANEL RENDERERS
--------------------------------------------------------------------------------
local function renderSettings()
	subTitleLbl.Text = "Settings"
	local sf = makeScrollList(subBody, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))

	do
		local ctrlRow = Instance.new("Frame")
		ctrlRow.Size = UDim2.new(1, -4, 0, 48)
		ctrlRow.BackgroundColor3 = C_ROW_BG
		ctrlRow.BorderSizePixel = 0
		ctrlRow.ZIndex = 20
		ctrlRow.Parent = sf
		addStroke(ctrlRow, Color3.fromRGB(80, 80, 80), 1)
		makeLabel(ctrlRow, "Controls (Mouse, Key Binds, Sneak/Sprint)", UDim2.fromOffset(12, 0), UDim2.new(0.62, 0, 1, 0), C_WHITE, 15, Enum.TextXAlignment.Left, 21)
		local ctrlBtn = makeMcButton(ctrlRow, "Controls...", UDim2.new(1, -158, 0, 7), UDim2.fromOffset(150, 34), "Green", 15)
		ctrlBtn.ZIndex = 22
		ctrlBtn.Activated:Connect(function()
			openSub("Controls")
		end)
	end

	local function addStepperRow(labelTxt: string, valueStr: string, onMinus: () -> (), onPlus: () -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -4, 0, 44)
		row.BackgroundColor3 = C_ROW_BG
		row.BorderSizePixel = 0
		row.ZIndex = 20
		row.Parent = sf
		addStroke(row, Color3.fromRGB(80, 80, 80), 1)
		makeLabel(row, labelTxt, UDim2.fromOffset(12, 0), UDim2.new(0.55, 0, 1, 0), C_WHITE, 16, Enum.TextXAlignment.Left, 21)

		local minusBtn = makeMcButton(row, "-", UDim2.new(1, -184, 0, 6), UDim2.fromOffset(38, 32), "Dark", 18)
		minusBtn.ZIndex = 22
		local valLbl = makeLabel(row, valueStr, UDim2.new(1, -142, 0, 0), UDim2.fromOffset(92, 44), C_GOLD, 16, Enum.TextXAlignment.Center, 22)
		local plusBtn = makeMcButton(row, "+", UDim2.new(1, -46, 0, 6), UDim2.fromOffset(38, 32), "Dark", 18)
		plusBtn.ZIndex = 22

		minusBtn.Activated:Connect(function()
			onMinus()
			renderSubPanel()
		end)
		plusBtn.Activated:Connect(function()
			onPlus()
			renderSubPanel()
		end)
		return valLbl
	end

	local function addToggleRow(labelTxt: string, state: boolean, onToggle: () -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -4, 0, 44)
		row.BackgroundColor3 = C_ROW_BG
		row.BorderSizePixel = 0
		row.ZIndex = 20
		row.Parent = sf
		addStroke(row, Color3.fromRGB(80, 80, 80), 1)
		makeLabel(row, labelTxt, UDim2.fromOffset(12, 0), UDim2.new(0.65, 0, 1, 0), C_WHITE, 16, Enum.TextXAlignment.Left, 21)

		local tBtn = makeMcButton(row, if state then "ON" else "OFF", UDim2.new(1, -118, 0, 6), UDim2.fromOffset(110, 32), if state then "Green" else "Dark", 16)
		tBtn.ZIndex = 22
		tBtn.Activated:Connect(function()
			onToggle()
			renderSubPanel()
		end)
	end

	local fov = tonumber(ClientSettings.get("fov")) or 70
	addStepperRow("Field of View (FOV)", tostring(fov), function()
		ClientSettings.set("fov", math.clamp(fov - 5, 50, 110))
	end, function()
		ClientSettings.set("fov", math.clamp(fov + 5, 50, 110))
	end)

	local sens = tonumber(ClientSettings.get("mouseSensitivity")) or 1.0
	addStepperRow("Mouse Sensitivity", string.format("%.1fx", sens), function()
		ClientSettings.set("mouseSensitivity", math.max(0.4, math.round((sens - 0.2) * 10) / 10))
	end, function()
		ClientSettings.set("mouseSensitivity", math.min(2.0, math.round((sens + 0.2) * 10) / 10))
	end)

	addToggleRow(string.format("Camera: Third Person (%s)", ClientSettings.getBindLabel("togglePerspective")), ClientSettings.get("thirdPerson") == true, function()
		ClientSettings.set("thirdPerson", not (ClientSettings.get("thirdPerson") == true))
	end)

	addToggleRow("Sprint FOV Boost", ClientSettings.get("sprintFovBoost") ~= false, function()
		ClientSettings.set("sprintFovBoost", not (ClientSettings.get("sprintFovBoost") ~= false))
	end)

	addToggleRow("Show Coordinates", ClientSettings.get("showCoordinates") ~= false, function()
		ClientSettings.set("showCoordinates", not (ClientSettings.get("showCoordinates") ~= false))
	end)

	addToggleRow("Show HUD", ClientSettings.get("showHud") ~= false, function()
		ClientSettings.set("showHud", not (ClientSettings.get("showHud") ~= false))
	end)

	do
		local keepRow = Instance.new("Frame")
		keepRow.Size = UDim2.new(1, -4, 0, 52)
		keepRow.BackgroundColor3 = C_ROW_BG
		keepRow.BorderSizePixel = 0
		keepRow.ZIndex = 20
		keepRow.Parent = sf
		addStroke(keepRow, Color3.fromRGB(80, 80, 80), 1)

		local isAdmin = AdminConfig.isAdminUserId(LocalPlayer.UserId)
		local wagerOn = LocalPlayer:GetAttribute("PvpWagerActive") == true
		local globalOn = workspace:GetAttribute("KeepInventoryEnabled") ~= false
		keepInvRuleEnabled = globalOn

		makeLabel(keepRow, "Keep Inventory (Default ON)", UDim2.fromOffset(12, 4), UDim2.new(0.62, 0, 0, 22), C_WHITE, 16, Enum.TextXAlignment.Left, 21)
		local subDesc = if wagerOn
			then "Saat ini OFF karena Taruhan PvP aktif!"
			elseif not globalOn then string.format("Saat ini OFF (%s)", if keepInvEventLabel ~= "" then keepInvEventLabel else "Admin Event")
			else "Item & Score aman saat mati; XP tetap hilang (ganti hunger penuh)."
		makeLabel(keepRow, subDesc, UDim2.fromOffset(12, 26), UDim2.new(0.65, 0, 0, 18), if wagerOn or not globalOn then C_GOLD else Color3.fromRGB(185, 220, 185), 12, Enum.TextXAlignment.Left, 21)

		if isAdmin then
			local ruleBtn = makeMcButton(
				keepRow,
				if globalOn then "Rule: ON" else "Event: OFF",
				UDim2.new(1, -138, 0, 9),
				UDim2.fromOffset(130, 34),
				if globalOn then "Green" else "Red",
				14
			)
			ruleBtn.ZIndex = 22
			ruleBtn.Activated:Connect(function()
				PauseAction:FireServer({
					action = "SetKeepInventory",
					enabled = not globalOn,
					reason = if globalOn then "Admin Event" else "",
				})
			end)
		else
			local statusTxt = if wagerOn then "OFF (PvP)" elseif globalOn then "ON" else "OFF (Event)"
			local statusCol = if wagerOn or not globalOn then C_RED else C_OK_GREEN
			makeLabel(keepRow, statusTxt, UDim2.new(1, -130, 0, 0), UDim2.fromOffset(120, 52), statusCol, 15, Enum.TextXAlignment.Right, 21)
		end
	end

	local worldRow = Instance.new("Frame")
	worldRow.Size = UDim2.new(1, -4, 0, 48)
	worldRow.BackgroundColor3 = C_ROW_BG
	worldRow.BorderSizePixel = 0
	worldRow.ZIndex = 20
	worldRow.Parent = sf
	makeLabel(worldRow, "Switch or Browse Skyblock Worlds", UDim2.fromOffset(12, 0), UDim2.new(0.6, 0, 1, 0), C_WHITE, 15, Enum.TextXAlignment.Left, 21)
	local switchBtn = makeMcButton(worldRow, "World Directory", UDim2.new(1, -172, 0, 7), UDim2.fromOffset(164, 34), "Light", 15)
	switchBtn.ZIndex = 22
	switchBtn.Activated:Connect(function()
		closePauseMenu()
		InventoryState.requestWorldMenu()
	end)
end

local function formatRemaining(sec: number): string
	if sec <= 0 then
		return "Expired"
	end
	local d = math.floor(sec / 86400)
	local h = math.floor((sec % 86400) / 3600)
	local m = math.floor((sec % 3600) / 60)
	if d > 0 then
		return string.format("%dd %dh", d, h)
	elseif h > 0 then
		return string.format("%dh %dm", h, m)
	end
	return string.format("%dm", math.max(1, m))
end

local function refreshBadgeCounts()
	local nMail = #mailboxItems
	mailBadgeFrame.Visible = nMail > 0
	mailBadgeLbl.Text = if nMail > 99 then "99+" else tostring(nMail)
	pvpActiveDot.Visible = pvpStatus.active or (LocalPlayer:GetAttribute("PvpWagerActive") == true)
end

local function getItemGlyph(def: any): string
	if def and type(def.glyph) == "string" and def.glyph ~= "" then
		return def.glyph
	end
	if def and type(def.displayName) == "string" and def.displayName ~= "" then
		return string.upper(string.sub(def.displayName, 1, 2))
	end
	return "?"
end

local function makeItemIconBox(parent: Instance, itemId: number, def: any, x: number, y: number, size: number, textSize: number)
	local box = Instance.new("Frame")
	box.Position = UDim2.fromOffset(x, y)
	box.Size = UDim2.fromOffset(size, size)
	box.BackgroundColor3 = if def then def.iconColor else C_PANEL
	box.BorderSizePixel = 0
	box.ZIndex = 21
	box.Parent = parent

	local img = Instance.new("ImageLabel")
	img.Position = UDim2.fromOffset(2, 2)
	img.Size = UDim2.new(1, -4, 1, -4)
	img.BackgroundTransparency = 1
	img.ZIndex = 22
	img.Parent = box
	if McTexturePack.applyItemIcon(img, itemId) then
		local slotBg = Instance.new("ImageLabel")
		slotBg.Size = UDim2.fromScale(1, 1)
		slotBg.BackgroundTransparency = 1
		slotBg.ZIndex = 21
		slotBg.Parent = box
		if McTexturePack.applyGuiSprite(slotBg, "slot") then
			box.BackgroundTransparency = 1
		else
			slotBg:Destroy()
			box.BackgroundColor3 = Color3.fromRGB(139, 139, 139)
			addStroke(box, C_BLACK, 1)
		end
	else
		img:Destroy()
		addStroke(box, C_BLACK, 2)
		makeLabel(box, getItemGlyph(def), UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C_WHITE, textSize, Enum.TextXAlignment.Center, 22)
	end
end

local function renderMarketplace()
	subTitleLbl.Text = "Marketplace (Coins)"

	local browseTabBtn = makeMcButton(subBody, "Browse Shop", UDim2.fromOffset(0, 0), UDim2.fromOffset(156, 32), if marketTab == "Browse" then "Green" else "Dark", 15)
	local sellTabBtn = makeMcButton(subBody, "Sell Item", UDim2.fromOffset(164, 0), UDim2.fromOffset(146, 32), if marketTab == "Sell" then "Green" else "Dark", 15)
	browseTabBtn.ZIndex = 20
	sellTabBtn.ZIndex = 20

	browseTabBtn.Activated:Connect(function()
		marketTab = "Browse"
		renderSubPanel()
	end)
	sellTabBtn.Activated:Connect(function()
		marketTab = "Sell"
		renderSubPanel()
	end)

	if marketTab == "Browse" then
		local searchBox = Instance.new("TextBox")
		searchBox.Position = UDim2.fromOffset(320, 0)
		searchBox.Size = UDim2.new(1, -320, 0, 32)
		searchBox.BackgroundColor3 = Color3.fromRGB(24, 24, 24)
		searchBox.BorderSizePixel = 0
		searchBox.Font = FONT_PIXEL
		searchBox.PlaceholderText = "Search items or seller..."
		searchBox.Text = marketSearchQuery
		searchBox.TextColor3 = C_WHITE
		searchBox.TextSize = 14
		searchBox.ClearTextOnFocus = false
		searchBox.ZIndex = 20
		searchBox.Parent = subBody
		addStroke(searchBox, C_BLACK, 2)

		local sf = makeScrollList(subBody, UDim2.fromOffset(0, 40), UDim2.new(1, 0, 1, -40))

		local function populateBrowse()
			clearChildren(sf)
			local q = string.lower(marketSearchQuery)
			local myId = LocalPlayer.UserId
			local myCoins = tonumber(LocalPlayer:GetAttribute("Coins")) or 0
			local shown = 0

			for _, entry in marketListings do
				local def = InventoryTypes.Items[entry.itemId]
				local dispName = if def then def.displayName else ("Item #" .. tostring(entry.itemId))
				local match = q == ""
					or string.find(string.lower(dispName), q, 1, true) ~= nil
					or string.find(string.lower(entry.sellerName), q, 1, true) ~= nil
				if match then
					shown += 1
					local row = Instance.new("Frame")
					row.Size = UDim2.new(1, -4, 0, 50)
					row.BackgroundColor3 = C_ROW_BG
					row.BorderSizePixel = 0
					row.ZIndex = 20
					row.Parent = sf
					addStroke(row, Color3.fromRGB(82, 82, 82), 1)

					makeItemIconBox(row, entry.itemId, def, 8, 7, 36, 16)

					makeLabel(row, string.format("%s x%d", dispName, entry.count), UDim2.fromOffset(52, 4), UDim2.new(1, -290, 0, 22), C_WHITE, 15, Enum.TextXAlignment.Left, 21)
					local remSec = (tonumber(entry.expiresAt) or (entry.createdAt + PauseSystemTypes.MARKET_EXPIRE_SEC)) - os.time()
					makeLabel(row, string.format("Seller: %s • %s", entry.sellerName, formatRemaining(remSec)), UDim2.fromOffset(52, 26), UDim2.new(1, -290, 0, 18), Color3.fromRGB(185, 185, 185), 13, Enum.TextXAlignment.Left, 21)

					makeLabel(row, string.format("%d Coins", entry.priceCoins), UDim2.new(1, -220, 0, 0), UDim2.fromOffset(105, 50), C_GOLD, 15, Enum.TextXAlignment.Right, 21)

					local isMine = (entry.sellerUserId == myId)
					if isMine then
						local cancelBtn = makeMcButton(row, "Cancel", UDim2.new(1, -104, 0, 8), UDim2.fromOffset(96, 34), "Red", 14)
						cancelBtn.ZIndex = 22
						cancelBtn.Activated:Connect(function()
							PauseAction:FireServer({ action = "CancelListing", listingId = entry.listingId })
						end)
					else
						local canBuy = myCoins >= entry.priceCoins
						local buyBtn = makeMcButton(row, "Buy", UDim2.new(1, -104, 0, 8), UDim2.fromOffset(96, 34), if canBuy then "Green" else "Dark", 15)
						buyBtn.ZIndex = 22
						buyBtn.Activated:Connect(function()
							PauseAction:FireServer({ action = "BuyListing", listingId = entry.listingId })
						end)
					end
				end
			end

			if shown == 0 then
				local marketMsg = if os.clock() < pauseDataLoadingUntil
					then ("Loading marketplace...\n" .. ResponsiveUI.getLoadingDotsText())
					else "No active item listings found. Use 'Sell Item' to list items for Coins!"
				activeMarketEmptyLbl = makeLabel(sf, marketMsg, UDim2.fromOffset(8, 12), UDim2.new(1, -16, 0, 34), Color3.fromRGB(180, 180, 180), 14, Enum.TextXAlignment.Center, 21)
			else
				activeMarketEmptyLbl = nil
			end
		end

		populateBrowse()
		searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			marketSearchQuery = searchBox.Text
			populateBrowse()
		end)
	else
		-- Sell Item tab: left inventory slot list, right quantity + Coins price controls
		local invScroll = makeScrollList(subBody, UDim2.fromOffset(0, 40), UDim2.new(0.56, -6, 1, -40))
		local sellCard = Instance.new("Frame")
		sellCard.Position = UDim2.new(0.56, 6, 0, 40)
		sellCard.Size = UDim2.new(0.44, -6, 1, -40)
		sellCard.ZIndex = 19
		sellCard.Parent = subBody
		makeBevel(sellCard, C_RIGHT_ROW, Color3.fromRGB(108, 108, 108), Color3.fromRGB(40, 40, 40), C_BLACK)

		local allSlots = InventoryState.getAllSlots()
		local selStack = if selectedSellSlot then allSlots[selectedSellSlot] else nil
		if not selStack then
			selectedSellSlot = nil
			for idx = 1, 36 do
				if allSlots[idx] then
					selectedSellSlot = idx
					selStack = allSlots[idx]
					break
				end
			end
		end

		local countFound = 0
		for idx = 1, 36 do
			local st = allSlots[idx]
			if st and st.count > 0 then
				countFound += 1
				local def = InventoryTypes.Items[st.itemId]
				local isSel = (idx == selectedSellSlot)
				local row = Instance.new("TextButton")
				row.Size = UDim2.new(1, -4, 0, 40)
				row.BackgroundColor3 = if isSel then Color3.fromRGB(56, 108, 56) else C_ROW_BG
				row.BorderSizePixel = 0
				row.Text = ""
				row.AutoButtonColor = false
				row.ZIndex = 20
				row.Parent = invScroll
				addStroke(row, if isSel then C_GOLD else Color3.fromRGB(80, 80, 80), if isSel then 2 else 1)

				makeItemIconBox(row, st.itemId, def, 6, 6, 28, 14)
				makeLabel(row, string.format("%s x%d", if def then def.displayName else tostring(st.itemId), st.count), UDim2.fromOffset(42, 0), UDim2.new(1, -48, 1, 0), C_WHITE, 14, Enum.TextXAlignment.Left, 21)

				row.Activated:Connect(function()
					selectedSellSlot = idx
					sellQty = 1
					renderSubPanel()
				end)
			end
		end
		if countFound == 0 then
			makeLabel(invScroll, "Inventory empty. Mine or gather items first.", UDim2.fromOffset(8, 12), UDim2.new(1, -16, 0, 28), Color3.fromRGB(185, 185, 185), 14, Enum.TextXAlignment.Center, 21)
		end

		if selStack and selectedSellSlot then
			local def = InventoryTypes.Items[selStack.itemId]
			sellQty = math.clamp(sellQty, 1, selStack.count)
			makeLabel(sellCard, "Selected Item:", UDim2.fromOffset(12, 12), UDim2.new(1, -24, 0, 20), Color3.fromRGB(205, 205, 205), 13, Enum.TextXAlignment.Left, 21)
			makeLabel(sellCard, string.format("%s (Have %d)", if def then def.displayName else tostring(selStack.itemId), selStack.count), UDim2.fromOffset(12, 34), UDim2.new(1, -24, 0, 24), C_GOLD, 16, Enum.TextXAlignment.Left, 21)

			makeLabel(sellCard, "Quantity:", UDim2.fromOffset(12, 74), UDim2.fromOffset(120, 22), C_WHITE, 14, Enum.TextXAlignment.Left, 21)
			local qMinus = makeMcButton(sellCard, "-", UDim2.fromOffset(12, 98), UDim2.fromOffset(38, 32), "Dark", 16)
			local qLbl = makeLabel(sellCard, tostring(sellQty), UDim2.fromOffset(54, 98), UDim2.fromOffset(66, 32), C_WHITE, 16, Enum.TextXAlignment.Center, 21)
			local qPlus = makeMcButton(sellCard, "+", UDim2.fromOffset(124, 98), UDim2.fromOffset(38, 32), "Dark", 16)
			local qAll = makeMcButton(sellCard, "Max", UDim2.fromOffset(168, 98), UDim2.fromOffset(56, 32), "Light", 14)

			qMinus.Activated:Connect(function()
				sellQty = math.max(1, sellQty - 1)
				qLbl.Text = tostring(sellQty)
			end)
			qPlus.Activated:Connect(function()
				sellQty = math.min(selStack.count, sellQty + 1)
				qLbl.Text = tostring(sellQty)
			end)
			qAll.Activated:Connect(function()
				sellQty = selStack.count
				qLbl.Text = tostring(sellQty)
			end)

			makeLabel(sellCard, "Price (Coins):", UDim2.fromOffset(12, 144), UDim2.new(1, -24, 0, 22), C_WHITE, 14, Enum.TextXAlignment.Left, 21)
			local priceInput = Instance.new("TextBox")
			priceInput.Position = UDim2.fromOffset(12, 170)
			priceInput.Size = UDim2.new(1, -24, 0, 36)
			priceInput.BackgroundColor3 = Color3.fromRGB(22, 22, 22)
			priceInput.BorderSizePixel = 0
			priceInput.Font = FONT_PIXEL
			priceInput.PlaceholderText = "e.g. 25"
			priceInput.Text = "25"
			priceInput.TextColor3 = C_GOLD
			priceInput.TextSize = 17
			priceInput.ClearTextOnFocus = false
			priceInput.ZIndex = 22
			priceInput.Parent = sellCard
			addStroke(priceInput, C_BLACK, 2)

			local listBtn = makeMcButton(sellCard, "List for Sale", UDim2.new(0, 12, 1, -54), UDim2.new(1, -24, 0, 42), "Green", 16)
			listBtn.ZIndex = 22
			listBtn.Activated:Connect(function()
				if AdminConfig.isCreative(LocalPlayer) then
					showToast("Disable Creative Mode to list items for sale", C_RED)
					return
				end
				local price = math.floor(tonumber(priceInput.Text) or 0)
				if price < 1 then
					showToast("Enter a valid Coins price (>= 1)", C_RED)
					return
				end
				PauseAction:FireServer({
					action = "ListItem",
					slotIndex = selectedSellSlot,
					count = sellQty,
					priceCoins = price,
				})
			end)
		else
			makeLabel(sellCard, "Select an inventory item on the left to sell for Coins.", UDim2.fromOffset(12, 24), UDim2.new(1, -24, 0, 60), Color3.fromRGB(210, 210, 210), 14, Enum.TextXAlignment.Center, 21).TextWrapped = true
		end
	end
end

local function renderDressingRoom()
	subTitleLbl.Text = "Dressing Room"
	local currentPreset = tostring(LocalPlayer:GetAttribute("SkinPreset") or "default")

	local previewBg = Instance.new("Frame")
	previewBg.Position = UDim2.fromOffset(0, 0)
	previewBg.Size = UDim2.new(0, 210, 1, 0)
	previewBg.ZIndex = 19
	previewBg.Parent = subBody
	makeBevel(previewBg, Color3.fromRGB(48, 48, 48), Color3.fromRGB(92, 92, 92), Color3.fromRGB(22, 22, 22), C_BLACK)

	local subAvatar = createRobloxAvatarPreview(previewBg, UDim2.fromOffset(8, 8), UDim2.new(1, -16, 1, -44), 20)
	activeSubAvatarPreview = subAvatar
	rebuildAvatarPreview(subAvatar)
	local activeObj = PauseSystemTypes.findSkinPreset(currentPreset)
	makeLabel(previewBg, activeObj and activeObj.name or "Roblox Avatar", UDim2.new(0, 8, 1, -34), UDim2.new(1, -16, 0, 28), C_GOLD, 15, Enum.TextXAlignment.Center, 22)

	local sf = makeScrollList(subBody, UDim2.fromOffset(222, 0), UDim2.new(1, -222, 1, 0))
	for _, preset in PauseSystemTypes.SKIN_PRESETS do
		local isEq = (preset.id == currentPreset)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -4, 0, 48)
		row.BackgroundColor3 = if isEq then Color3.fromRGB(52, 94, 52) else C_ROW_BG
		row.BorderSizePixel = 0
		row.ZIndex = 20
		row.Parent = sf
		addStroke(row, if isEq then C_GOLD else Color3.fromRGB(80, 80, 80), if isEq then 2 else 1)

		px(row, 10, 10, 12, 28, preset.headColor, 21)
		px(row, 24, 10, 12, 28, preset.torsoColor, 21)
		px(row, 38, 10, 12, 28, preset.legColor, 21)
		makeLabel(row, preset.name, UDim2.fromOffset(62, 0), UDim2.new(1, -180, 1, 0), C_WHITE, 16, Enum.TextXAlignment.Left, 21)

		local eqBtn = makeMcButton(row, if isEq then "Equipped" else "Wear", UDim2.new(1, -112, 0, 7), UDim2.fromOffset(104, 34), if isEq then "Green" else "Light", 14)
		eqBtn.ZIndex = 22
		eqBtn.Activated:Connect(function()
			PauseAction:FireServer({ action = "ApplySkin", presetId = preset.id })
			task.delay(0.18, refreshAllAvatarPreviews)
		end)
	end
end

local function renderInvite()
	subTitleLbl.Text = "Invite to Game (Cross-Server)"
	local activeId = tostring(LocalPlayer:GetAttribute("ActiveWorldId") or "")
	local sf = makeScrollList(subBody, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))

	local count = 0
	local seenUsers: { [number]: boolean } = {}
	local function addInviteRow(uid: number, displayName: string, name: string, sameWorld: boolean, locationTag: string)
		if uid == LocalPlayer.UserId or seenUsers[uid] then
			return
		end
		seenUsers[uid] = true
		count += 1
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -4, 0, 48)
		row.BackgroundColor3 = C_ROW_BG
		row.BorderSizePixel = 0
		row.ZIndex = 20
		row.Parent = sf
		addStroke(row, Color3.fromRGB(80, 80, 80), 1)

		makeLabel(row, displayName .. " (@" .. name .. ")", UDim2.fromOffset(12, 4), UDim2.new(1, -155, 0, 20), C_WHITE, 14, Enum.TextXAlignment.Left, 21)
		makeLabel(row, locationTag, UDim2.fromOffset(12, 25), UDim2.new(1, -155, 0, 16), Color3.fromRGB(175, 195, 220), 11, Enum.TextXAlignment.Left, 21)
		if sameWorld then
			makeLabel(row, "In World", UDim2.new(1, -130, 0, 0), UDim2.fromOffset(120, 48), C_OK_GREEN, 14, Enum.TextXAlignment.Right, 21)
		else
			local invBtn = makeMcButton(row, "Send Invite", UDim2.new(1, -132, 0, 7), UDim2.fromOffset(124, 34), "Green", 14)
			invBtn.ZIndex = 22
			invBtn.Activated:Connect(function()
				PauseAction:FireServer({ action = "InvitePlayer", targetUserId = uid })
			end)
		end
	end

	for _, p in Players:GetPlayers() do
		if p ~= LocalPlayer then
			local pWid = tostring(p:GetAttribute("ActiveWorldId") or "")
			local pWName = tostring(p:GetAttribute("ActiveWorldName") or "")
			local sameWorld = (activeId ~= "" and pWid == activeId)
			local tag = if sameWorld then "Server ini · Dalam World" elseif pWName ~= "" then ("Server ini · di " .. pWName) else "Server ini · Lobby"
			addInviteRow(p.UserId, p.DisplayName, p.Name, sameWorld, tag)
		end
	end

	for _, cp in clusterOnlinePlayers do
		local sameWorld = (activeId ~= "" and cp.worldId == activeId)
		local tag = if sameWorld
			then "Sub-Server ini"
			elseif cp.worldName and cp.worldName ~= "" then ("Sub-Server · di " .. cp.worldName)
			else "Hub Server · Lobby"
		addInviteRow(cp.userId, cp.displayName, cp.name, sameWorld, tag)
	end

	if count == 0 then
		makeLabel(sf, "Belum ada pemain lain yang online di cluster.", UDim2.fromOffset(8, 16), UDim2.new(1, -16, 0, 28), Color3.fromRGB(185, 185, 185), 14, Enum.TextXAlignment.Center, 21)
	end
end

local function renderWorldSettings()
	subTitleLbl.Text = "Pengaturan Private Server World"
	local sf = makeScrollList(subBody, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))

	local myRole = if worldAccess then worldAccess.myRole else tostring(LocalPlayer:GetAttribute("ActiveWorldRole") or "visitor")
	if myRole ~= "operator" then
		makeLabel(sf, "Hanya Operator pemilik world yang bisa mengubah pengaturan server ini.", UDim2.fromOffset(8, 16), UDim2.new(1, -16, 0, 40), C_RED, 15, Enum.TextXAlignment.Center, 21)
		return
	end

	local curOpen = if worldAccess then (worldAccess.isOpen ~= false) else true
	local curMax = if worldAccess then math.clamp(math.floor(worldAccess.maxPlayers or 30), 1, 30) else 30
	local curDef: string = if worldAccess then tostring(worldAccess.visitorDefaultRole or "visitor") else "visitor"
	local curCount = if worldAccess then math.max(1, worldAccess.currentPlayers or #worldMembers) else math.max(1, #worldMembers)
	local subMode = if worldAccess and worldAccess.subServerMode then worldAccess.subServerMode else "Private Sub-Server"
	local subId = if worldAccess and worldAccess.subServerId then worldAccess.subServerId else "-"

	-- Card 1: Info & Status Buka/Tutup World
	local statusCard = Instance.new("Frame")
	statusCard.Size = UDim2.new(1, -4, 0, 118)
	statusCard.BackgroundColor3 = C_ROW_BG
	statusCard.BorderSizePixel = 0
	statusCard.ZIndex = 20
	statusCard.Parent = sf
	addStroke(statusCard, Color3.fromRGB(90, 90, 90), 1)

	makeLabel(statusCard, string.format("%s (%s) · %d / %d Pemain", subMode, subId, curCount, curMax), UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 20), C_GOLD, 14, Enum.TextXAlignment.Left, 21)
	makeLabel(statusCard, "1. Akses Masuk World (Buka / Tutup):", UDim2.fromOffset(12, 30), UDim2.new(1, -24, 0, 20), C_WHITE, 15, Enum.TextXAlignment.Left, 21)

	local openBtn = makeMcButton(
		statusCard,
		if curOpen then "World TERBUKA (Klik u/ Tutup)" else "World TERTUTUP (Klik u/ Buka)",
		UDim2.fromOffset(12, 56),
		UDim2.new(0.49, -14, 0, 48),
		if curOpen then "Green" else "Red",
		13
	)
	openBtn.ZIndex = 22
	openBtn.Activated:Connect(function()
		LoadingState.begin("world_settings", {
			mode = "dots",
			title = "Menyimpan status world...",
			subtitle = if curOpen then "Menutup world untuk pengunjung..." else "Membuka world kembali...",
			minDuration = 0.25,
			timeout = 6,
		})
		PauseAction:FireServer({
			action = "UpdateWorldSettings",
			isOpen = not curOpen,
		})
	end)

	local closeEvictBtn = makeMcButton(statusCard, "Tutup & Keluarkan Pengunjung", UDim2.new(0.51, 2, 0, 56), UDim2.new(0.49, -14, 0, 48), "Red", 12)
	closeEvictBtn.ZIndex = 22
	closeEvictBtn.Activated:Connect(function()
		LoadingState.begin("world_settings", {
			mode = "dots",
			title = "Menutup world...",
			subtitle = "Mengeluarkan semua pengunjung ke Hub...",
			minDuration = 0.3,
			timeout = 8,
		})
		PauseAction:FireServer({
			action = "UpdateWorldSettings",
			isOpen = false,
			evictVisitors = true,
		})
	end)

	-- Card 2: Maksimal Pemain (1 - 30)
	local capCard = Instance.new("Frame")
	capCard.Size = UDim2.new(1, -4, 0, 114)
	capCard.BackgroundColor3 = C_ROW_BG
	capCard.BorderSizePixel = 0
	capCard.ZIndex = 20
	capCard.Parent = sf
	addStroke(capCard, Color3.fromRGB(90, 90, 90), 1)

	makeLabel(capCard, "2. Batas Maksimal Pemain per World (1 - 30):", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 20), C_WHITE, 15, Enum.TextXAlignment.Left, 21)

	local draftCap = curMax
	local capBox = Instance.new("TextBox")
	capBox.Position = UDim2.fromOffset(112, 34)
	capBox.Size = UDim2.fromOffset(64, 34)
	capBox.BackgroundColor3 = Color3.fromRGB(24, 24, 24)
	capBox.BorderSizePixel = 0
	capBox.Font = FONT_PIXEL
	capBox.Text = tostring(draftCap)
	capBox.TextColor3 = C_OK_GREEN
	capBox.TextSize = 18
	capBox.ClearTextOnFocus = false
	capBox.ZIndex = 22
	capBox.Parent = capCard
	addStroke(capBox, C_BLACK, 2)

	local function syncDraftCap(n: number)
		draftCap = math.clamp(math.floor(n + 0.5), 1, 30)
		capBox.Text = tostring(draftCap)
	end

	local m5Btn = makeMcButton(capCard, "-5", UDim2.fromOffset(12, 34), UDim2.fromOffset(44, 34), "Dark", 14)
	m5Btn.ZIndex = 22
	m5Btn.Activated:Connect(function() syncDraftCap(draftCap - 5) end)

	local m1Btn = makeMcButton(capCard, "-", UDim2.fromOffset(62, 34), UDim2.fromOffset(44, 34), "Dark", 16)
	m1Btn.ZIndex = 22
	m1Btn.Activated:Connect(function() syncDraftCap(draftCap - 1) end)

	local p1Btn = makeMcButton(capCard, "+", UDim2.fromOffset(182, 34), UDim2.fromOffset(44, 34), "Dark", 16)
	p1Btn.ZIndex = 22
	p1Btn.Activated:Connect(function() syncDraftCap(draftCap + 1) end)

	local p5Btn = makeMcButton(capCard, "+5", UDim2.fromOffset(232, 34), UDim2.fromOffset(44, 34), "Dark", 14)
	p5Btn.ZIndex = 22
	p5Btn.Activated:Connect(function() syncDraftCap(draftCap + 5) end)

	local applyCapBtn = makeMcButton(capCard, "Terapkan Batas", UDim2.new(1, -162, 0, 34), UDim2.fromOffset(150, 34), "Green", 14)
	applyCapBtn.ZIndex = 22
	applyCapBtn.Activated:Connect(function()
		local parsed = tonumber((capBox.Text:gsub("%s+", ""))) or draftCap
		syncDraftCap(parsed)
		LoadingState.begin("world_settings", {
			mode = "dots",
			title = "Menyimpan batas pemain...",
			subtitle = string.format("Maksimal %d pemain per Private Server", draftCap),
			minDuration = 0.2,
			timeout = 6,
		})
		PauseAction:FireServer({
			action = "UpdateWorldSettings",
			maxPlayers = draftCap,
		})
	end)

	local pxX = 12
	for _, preset in { 1, 5, 10, 20, 30 } do
		local pBtn = makeMcButton(capCard, "Max " .. tostring(preset), UDim2.fromOffset(pxX, 74), UDim2.fromOffset(74, 30), if curMax == preset then "Green" else "Dark", 12)
		pBtn.ZIndex = 22
		pBtn.Activated:Connect(function()
			syncDraftCap(preset)
			LoadingState.begin("world_settings", {
				mode = "dots",
				title = "Menyimpan batas pemain...",
				subtitle = string.format("Maksimal %d pemain", preset),
				minDuration = 0.2,
				timeout = 6,
			})
			PauseAction:FireServer({
				action = "UpdateWorldSettings",
				maxPlayers = preset,
			})
		end)
		pxX += 80
	end

	-- Card 3: Status Default Pengunjung World
	local roleCard = Instance.new("Frame")
	roleCard.Size = UDim2.new(1, -4, 0, 96)
	roleCard.BackgroundColor3 = C_ROW_BG
	roleCard.BorderSizePixel = 0
	roleCard.ZIndex = 20
	roleCard.Parent = sf
	addStroke(roleCard, Color3.fromRGB(90, 90, 90), 1)

	makeLabel(roleCard, "3. Status Default Pengunjung World:", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 20), C_WHITE, 15, Enum.TextXAlignment.Left, 21)

	local defVisBtn = makeMcButton(roleCard, "Pengunjung (Lihat Saja)", UDim2.fromOffset(12, 36), UDim2.new(0.49, -14, 0, 48), if curDef == "visitor" then "Green" else "Dark", 13)
	defVisBtn.ZIndex = 22
	defVisBtn.Activated:Connect(function()
		LoadingState.begin("world_settings", {
			mode = "dots",
			title = "Memperbarui status pengunjung...",
			subtitle = "Default: Pengunjung (Lihat Saja)",
			minDuration = 0.2,
			timeout = 6,
		})
		PauseAction:FireServer({
			action = "UpdateWorldSettings",
			visitorDefaultRole = "visitor",
		})
	end)

	local defMemBtn = makeMcButton(roleCard, "Anggota (Boleh Bangun)", UDim2.new(0.51, 2, 0, 36), UDim2.new(0.49, -14, 0, 48), if curDef == "member" then "Green" else "Dark", 13)
	defMemBtn.ZIndex = 22
	defMemBtn.Activated:Connect(function()
		LoadingState.begin("world_settings", {
			mode = "dots",
			title = "Memperbarui status pengunjung...",
			subtitle = "Default: Anggota (Boleh Bangun)",
			minDuration = 0.2,
			timeout = 6,
		})
		PauseAction:FireServer({
			action = "UpdateWorldSettings",
			visitorDefaultRole = "member",
		})
	end)

	-- Card 4: Banned Visitors List
	local bannedList = if worldAccess and worldAccess.bannedUsers then worldAccess.bannedUsers else {}
	local banHdr = Instance.new("Frame")
	banHdr.Size = UDim2.new(1, -4, 0, 30)
	banHdr.BackgroundColor3 = Color3.fromRGB(48, 48, 48)
	banHdr.BorderSizePixel = 0
	banHdr.ZIndex = 20
	banHdr.Parent = sf
	makeLabel(banHdr, string.format("4. Daftar Diblokir (%d)", #bannedList), UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0), C_WHITE, 14, Enum.TextXAlignment.Left, 21)

	if #bannedList == 0 then
		local emptyBan = Instance.new("Frame")
		emptyBan.Size = UDim2.new(1, -4, 0, 34)
		emptyBan.BackgroundColor3 = C_ROW_BG
		emptyBan.BorderSizePixel = 0
		emptyBan.ZIndex = 20
		emptyBan.Parent = sf
		makeLabel(emptyBan, "Belum ada pemain yang diblokir.", UDim2.fromOffset(12, 0), UDim2.new(1, -24, 1, 0), Color3.fromRGB(185, 185, 185), 13, Enum.TextXAlignment.Left, 21)
	else
		for _, bu in bannedList do
			local brow = Instance.new("Frame")
			brow.Size = UDim2.new(1, -4, 0, 40)
			brow.BackgroundColor3 = C_ROW_BG
			brow.BorderSizePixel = 0
			brow.ZIndex = 20
			brow.Parent = sf
			addStroke(brow, Color3.fromRGB(80, 80, 80), 1)
			makeLabel(brow, bu.name .. " (" .. tostring(bu.userId) .. ")", UDim2.fromOffset(12, 0), UDim2.new(1, -130, 1, 0), C_WHITE, 14, Enum.TextXAlignment.Left, 21)
			local unbanBtn = makeMcButton(brow, "Unban", UDim2.new(1, -112, 0, 5), UDim2.fromOffset(100, 30), "Green", 13)
			unbanBtn.ZIndex = 22
			unbanBtn.Activated:Connect(function()
				PauseAction:FireServer({
					action = "UnbanWorldPlayer",
					targetUserId = bu.userId,
				})
			end)
		end
	end
end

local function renderAchievements()
	local unlockedTotal = 0
	for _, def in PauseSystemTypes.ACHIEVEMENTS do
		local pr = achievementMap[def.id]
		if pr and pr.unlockedAt then
			unlockedTotal += 1
		end
	end
	subTitleLbl.Text = string.format("Achievements (%d/%d)", unlockedTotal, #PauseSystemTypes.ACHIEVEMENTS)

	local sf = makeScrollList(subBody, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
	for _, def in PauseSystemTypes.ACHIEVEMENTS do
		local pr = achievementMap[def.id]
		local cnt = if pr then math.min(pr.count, def.goal) else 0
		local unlocked = (pr ~= nil and pr.unlockedAt ~= nil)

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -4, 0, 54)
		row.BackgroundColor3 = if unlocked then Color3.fromRGB(46, 78, 46) else C_ROW_BG
		row.BorderSizePixel = 0
		row.ZIndex = 20
		row.Parent = sf
		addStroke(row, if unlocked then C_GOLD else Color3.fromRGB(80, 80, 80), if unlocked then 2 else 1)

		local icon = Instance.new("Frame")
		icon.Position = UDim2.fromOffset(8, 9)
		icon.Size = UDim2.fromOffset(36, 36)
		icon.BackgroundColor3 = if unlocked then def.iconColor else Color3.fromRGB(72, 72, 72)
		icon.BorderSizePixel = 0
		icon.ZIndex = 21
		icon.Parent = row
		local taskBg = Instance.new("ImageLabel")
		taskBg.Size = UDim2.fromScale(1, 1)
		taskBg.BackgroundTransparency = 1
		taskBg.ZIndex = 21
		taskBg.Parent = icon
		if McTexturePack.applyGuiSprite(taskBg, if unlocked then "task_obtained" else "task_unobtained") then
			icon.BackgroundTransparency = 1
		else
			taskBg:Destroy()
			addStroke(icon, C_BLACK, 2)
		end
		makeLabel(icon, def.glyph, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C_WHITE, 16, Enum.TextXAlignment.Center, 22)

		makeLabel(row, def.title, UDim2.fromOffset(54, 4), UDim2.new(1, -210, 0, 22), if unlocked then C_GOLD else C_WHITE, 16, Enum.TextXAlignment.Left, 21)
		makeLabel(row, def.description, UDim2.fromOffset(54, 26), UDim2.new(1, -210, 0, 20), Color3.fromRGB(205, 205, 205), 13, Enum.TextXAlignment.Left, 21)

		local statusTxt = if unlocked then "UNLOCKED" else string.format("%d / %d", cnt, def.goal)
		local statusColor = if unlocked then C_OK_GREEN else Color3.fromRGB(185, 185, 185)
		makeLabel(row, statusTxt, UDim2.new(1, -138, 0, 0), UDim2.fromOffset(128, 54), statusColor, 14, Enum.TextXAlignment.Right, 21)
	end
end

local function renderReport()
	subTitleLbl.Text = "Report Player / Bug"

	makeLabel(subBody, "1. Target:", UDim2.fromOffset(0, 2), UDim2.fromOffset(120, 24), C_TEXT_DARK, 15, Enum.TextXAlignment.Left, 19)
	local targetRow = Instance.new("ScrollingFrame")
	targetRow.Position = UDim2.fromOffset(0, 26)
	targetRow.Size = UDim2.new(1, 0, 0, 42)
	targetRow.BackgroundColor3 = C_LIST_BG
	targetRow.BorderSizePixel = 0
	targetRow.ScrollBarThickness = 4
	targetRow.ScrollingDirection = Enum.ScrollingDirection.X
	targetRow.CanvasSize = UDim2.new()
	targetRow.AutomaticCanvasSize = Enum.AutomaticSize.X
	targetRow.ZIndex = 19
	targetRow.Parent = subBody
	addStroke(targetRow, C_BLACK, 2)
	ResponsiveUI.enableTouchScroll(targetRow)
	local tLayout = Instance.new("UIListLayout")
	tLayout.FillDirection = Enum.FillDirection.Horizontal
	tLayout.Padding = UDim.new(0, 6)
	tLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tLayout.Parent = targetRow

	local targets: { { id: number, label: string } } = {
		{ id = 0, label = "General / World / Bug" },
	}
	for _, p in Players:GetPlayers() do
		if p ~= LocalPlayer then
			table.insert(targets, { id = p.UserId, label = p.DisplayName })
		end
	end
	for _, t in targets do
		local selected = (reportTargetUserId == t.id)
		local b = makeMcButton(targetRow, t.label, UDim2.new(), UDim2.fromOffset(170, 30), if selected then "Green" else "Dark", 13)
		b.ZIndex = 21
		b.Activated:Connect(function()
			if ResponsiveUI.wasRecentlyDragged(targetRow) then return end
			reportTargetUserId = t.id
			renderSubPanel()
		end)
	end

	makeLabel(subBody, "2. Category:", UDim2.fromOffset(0, 76), UDim2.fromOffset(140, 24), C_TEXT_DARK, 15, Enum.TextXAlignment.Left, 19)
	local catGrid = Instance.new("Frame")
	catGrid.Position = UDim2.fromOffset(0, 100)
	catGrid.Size = UDim2.new(1, 0, 0, 70)
	catGrid.BackgroundTransparency = 1
	catGrid.ZIndex = 19
	catGrid.Parent = subBody
	local cg = Instance.new("UIGridLayout")
	cg.CellSize = UDim2.fromOffset(224, 30)
	cg.CellPadding = UDim2.fromOffset(8, 6)
	cg.Parent = catGrid

	for _, cat in PauseSystemTypes.REPORT_CATEGORIES do
		local selected = (reportCategory == cat)
		local cb = makeMcButton(catGrid, cat, UDim2.new(), UDim2.fromOffset(224, 30), if selected then "Green" else "Light", 13)
		cb.ZIndex = 21
		cb.Activated:Connect(function()
			reportCategory = cat
			renderSubPanel()
		end)
	end

	makeLabel(subBody, "3. Details (max 300 chars):", UDim2.fromOffset(0, 178), UDim2.fromOffset(300, 24), C_TEXT_DARK, 15, Enum.TextXAlignment.Left, 19)
	local detailBox = Instance.new("TextBox")
	detailBox.Position = UDim2.fromOffset(0, 204)
	detailBox.Size = UDim2.new(1, 0, 0, 96)
	detailBox.BackgroundColor3 = Color3.fromRGB(22, 22, 22)
	detailBox.BorderSizePixel = 0
	detailBox.Font = FONT_PIXEL
	detailBox.PlaceholderText = "Describe what happened..."
	detailBox.Text = ""
	detailBox.TextColor3 = C_WHITE
	detailBox.TextSize = 15
	detailBox.TextWrapped = true
	detailBox.TextYAlignment = Enum.TextYAlignment.Top
	detailBox.TextXAlignment = Enum.TextXAlignment.Left
	detailBox.MultiLine = true
	detailBox.ClearTextOnFocus = false
	detailBox.ZIndex = 20
	detailBox.Parent = subBody
	addStroke(detailBox, C_BLACK, 2)

	local submitBtn = makeMcButton(subBody, "Submit Report", UDim2.new(0.5, -120, 1, -44), UDim2.fromOffset(240, 40), "Red", 17)
	submitBtn.ZIndex = 22
	submitBtn.Activated:Connect(function()
		local txt = detailBox.Text:gsub("^%s+", ""):gsub("%s+$", "")
		if #txt < 4 then
			showToast("Write at least 4 characters before submitting", C_RED)
			return
		end
		PauseAction:FireServer({
			action = "SubmitReport",
			targetUserId = reportTargetUserId,
			category = reportCategory,
			details = txt,
		})
		detailBox.Text = ""
	end)
end

renderSubPanel = function()
	activeSubAvatarPreview = nil
	cleanupControlsCtrl()
	clearChildren(subBody)
	if activeSub == "Settings" then
		renderSettings()
	elseif activeSub == "Controls" then
		activeControlsCtrl = ControlsMenu.mount(subBody, {
			baseZIndex = 20,
			extraCancelTargets = { backHomeBtn },
			onPageChanged = function(_page, title)
				subTitleLbl.Text = title
			end,
			onClose = function()
				openSub("Settings")
			end,
		})
	elseif activeSub == "Marketplace" then
		renderMarketplace()
	elseif activeSub == "DressingRoom" then
		renderDressingRoom()
	elseif activeSub == "Invite" then
		renderInvite()
	elseif activeSub == "WorldSettings" then
		renderWorldSettings()
	elseif activeSub == "Achievements" then
		renderAchievements()
	elseif activeSub == "Report" then
		renderReport()
	elseif activeSub == "Mailbox" then
		renderMailbox()
	elseif activeSub == "PvpWager" then
		renderPvpWager()
	end
end

local subPanelScale = Instance.new("UIScale")
subPanelScale.Parent = subPanel
local inviteScale = Instance.new("UIScale")
inviteScale.Parent = inviteBanner
local pvpScale = Instance.new("UIScale")
pvpScale.Parent = pvpBanner
local worldOfferScale = Instance.new("UIScale")
worldOfferScale.Parent = worldOfferBanner

local function syncBannerPositions()
	local y = bannerTopY
	inviteBanner.Position = UDim2.new(0.5, 0, 0, y)
	if inviteBanner.Visible then
		y += math.round(80 * inviteScale.Scale)
	end
	pvpBanner.Position = UDim2.new(0.5, 0, 0, y)
	if pvpBanner.Visible then
		y += math.round(84 * pvpScale.Scale)
	end
	worldOfferBanner.Position = UDim2.new(0.5, 0, 0, y)
end

local function layoutNavButtons(cardW: number, btnH: number, gap: number, pad: number, fontSize: number)
	local btnW = cardW - pad * 2
	local btns = { resumeBtn, settingsBtn, marketplaceBtn, saveQuitBtn }
	local lbls = { resumeLbl, settingsLbl, marketplaceLbl, saveQuitLbl }
	for i, b in btns do
		b.Position = UDim2.fromOffset(pad, pad + (i - 1) * (btnH + gap))
		b.Size = UDim2.fromOffset(btnW, btnH)
		lbls[i].TextSize = fontSize
	end
	leftCard.Size = UDim2.fromOffset(cardW, pad * 2 + #btns * btnH + (#btns - 1) * gap)
end

ResponsiveUI.watchViewport(function(vpX, vpY, topSafe)
	local compact = vpX < 920 or vpY < 540 or ResponsiveUI.isTouchEnabled()
	local topClear = if compact then math.max(38, topSafe + 2) else 56
	bannerTopY = topClear

	inviteScale.Scale = math.clamp((vpX - 24) / 420, 0.56, 1)
	pvpScale.Scale = math.clamp((vpX - 24) / 440, 0.54, 1)
	worldOfferScale.Scale = math.clamp((vpX - 24) / 440, 0.54, 1)
	syncBannerPositions()

	local portrait = vpX < 580 or vpY > vpX * 1.08
	local centerY = topClear + (vpY - topClear) * 0.5
	if portrait then
		pauseStage.Size = UDim2.fromOffset(500, 660)
		local s = ResponsiveUI.fitScale(vpX, vpY, topClear, 500, 660, 0.45, 1.15, 12, 12)
		scaleObj.Scale = s
		pauseStage.Position = UDim2.new(0.5, 0, 0, math.round(centerY))

		layoutNavButtons(292, 50, 6, 10, 20)
		leftCard.AnchorPoint = Vector2.new(0, 0)
		leftCard.Position = UDim2.fromOffset(10, 10)
		avatarHolder.AnchorPoint = Vector2.new(0, 0)
		avatarHolder.Position = UDim2.fromOffset(314, 10)
		avatarHolder.Size = UDim2.fromOffset(176, 238)
		rightPanel.AnchorPoint = Vector2.new(0.5, 0)
		rightPanel.Position = UDim2.new(0.5, 0, 0, 256)
		rightPanel.Size = UDim2.fromOffset(480, 326)
		bottomLeftBar.AnchorPoint = Vector2.new(0.5, 1)
		bottomLeftBar.Position = UDim2.new(0.5, 0, 1, -6)

		subPanel.Size = UDim2.fromOffset(500, 560)
		subPanelScale.Scale = ResponsiveUI.fitScale(vpX, vpY, topClear, 500, 560, 0.48, 1.15, 12, 12)
	elseif compact then
		pauseStage.Size = UDim2.fromOffset(760, 340)
		local s = ResponsiveUI.fitScale(vpX, vpY, topClear, 760, 340, 0.50, 1.20, 10, 6)
		scaleObj.Scale = s
		pauseStage.Position = UDim2.new(0.5, 0, 0, math.round(centerY))

		layoutNavButtons(282, 52, 6, 8, 20)
		leftCard.AnchorPoint = Vector2.new(0, 0)
		leftCard.Position = UDim2.fromOffset(6, 6)
		avatarHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		avatarHolder.Position = UDim2.fromOffset(374, 166)
		avatarHolder.Size = UDim2.fromOffset(166, 238)
		rightPanel.AnchorPoint = Vector2.new(1, 0.5)
		rightPanel.Position = UDim2.new(1, -6, 0.5, 0)
		rightPanel.Size = UDim2.fromOffset(296, 328)
		bottomLeftBar.AnchorPoint = Vector2.new(0, 0)
		bottomLeftBar.Position = UDim2.fromOffset(12, 260)

		subPanel.Size = UDim2.fromOffset(740, 346)
		subPanelScale.Scale = ResponsiveUI.fitScale(vpX, vpY, topClear, 740, 346, 0.52, 1.15, 10, 6)
	else
		pauseStage.Size = UDim2.fromOffset(920, 500)
		local s = ResponsiveUI.fitScale(vpX, vpY, topClear, 920, 500, 0.42, 1.15, 16, 12)
		scaleObj.Scale = s
		pauseStage.Position = UDim2.new(0.5, 0, 0, math.round(centerY))

		layoutNavButtons(274, 46, 6, 10, 18)
		leftCard.AnchorPoint = Vector2.new(0, 0.5)
		leftCard.Position = UDim2.new(0.035, 0, 0.43, 0)
		avatarHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		avatarHolder.Position = UDim2.new(0.49, 0, 0.46, 0)
		avatarHolder.Size = UDim2.fromOffset(170, 240)
		rightPanel.AnchorPoint = Vector2.new(1, 0.5)
		rightPanel.Position = UDim2.new(0.965, 0, 0.52, 0)
		rightPanel.Size = UDim2.fromOffset(296, 396)
		bottomLeftBar.AnchorPoint = Vector2.new(0, 1)
		bottomLeftBar.Position = UDim2.new(0.035, 0, 1, -14)

		subPanel.Size = UDim2.fromOffset(720, 430)
		subPanelScale.Scale = ResponsiveUI.fitScale(vpX, vpY, topClear, 720, 430, 0.42, 1.05, 16, 16)
	end

	subPanel.Position = UDim2.new(0.5, 0, 0, math.round(centerY))
end)

local function setPauseOpen(open: boolean)
	if open and LocalPlayer:GetAttribute("GameMode") ~= "Playing" then
		open = false
	end
	if not open then
		cleanupControlsCtrl()
	end
	pauseOpen = open
	InventoryState.setPauseMenuOpen(open)
	pauseModalGate.Modal = open
	overlay.Visible = open
	overlay.Active = open
	if open then
		activeSub = "Home"
		homeLayer.Visible = true
		subPanel.Visible = false
		refreshAllAvatarPreviews()
		refreshHomeRoster()
		refreshCoinsReadout()
		refreshBadgeCounts()
		pauseDataLoadingUntil = os.clock() + 4
		PauseAction:FireServer({ action = "RequestPauseData" })
	end
end

--------------------------------------------------------------------------------
-- BUTTON EVENTS & KEYBINDS
--------------------------------------------------------------------------------
resumeBtn.Activated:Connect(function()
	setPauseOpen(false)
end)

settingsBtn.Activated:Connect(function()
	openSub("Settings")
end)

marketplaceBtn.Activated:Connect(function()
	marketTab = "Browse"
	pauseDataLoadingUntil = os.clock() + 3
	PauseAction:FireServer({ action = "RequestPauseData" })
	openSub("Marketplace")
end)

saveQuitBtn.Activated:Connect(function()
	setPauseOpen(false)
	LoadingState.begin("world_leave", {
		mode = "dots",
		title = "Saving level",
		subtitle = "Returning to main menu...",
		minDuration = 0.4,
		timeout = 8,
	})
	WorldSystemAction:FireServer({ action = "LeaveToMenu" })
end)

dressingRoomBtn.Activated:Connect(function()
	openSub("DressingRoom")
end)

inviteToGameBtn.Activated:Connect(function()
	PauseAction:FireServer({ action = "RequestPauseData" })
	openSub("Invite")
end)

worldConfigBtn.Activated:Connect(function()
	PauseAction:FireServer({ action = "RequestPauseData" })
	openSub("WorldSettings")
end)

achIconBtn.Activated:Connect(function()
	openSub("Achievements")
end)

mailIconBtn.Activated:Connect(function()
	mailboxLoadingUntil = os.clock() + 4
	PauseAction:FireServer({ action = "RequestMailbox" })
	openSub("Mailbox")
end)

pvpIconBtn.Activated:Connect(function()
	openSub("PvpWager")
end)

reportIconBtn.Activated:Connect(function()
	openSub("Report")
end)

acceptPvpBtn.Activated:Connect(function()
	local ch = pendingPvpChallenge
	pendingPvpChallenge = nil
	pvpBanner.Visible = false
	if ch then
		PauseAction:FireServer({ action = "RespondPvpChallenge", fromUserId = ch.fromUserId, accept = true })
	end
end)

declinePvpBtn.Activated:Connect(function()
	local ch = pendingPvpChallenge
	pendingPvpChallenge = nil
	pvpBanner.Visible = false
	if ch then
		PauseAction:FireServer({ action = "RespondPvpChallenge", fromUserId = ch.fromUserId, accept = false })
	end
end)

backHomeBtn.Activated:Connect(function()
	if activeSub == "Controls" and activeControlsCtrl then
		if activeControlsCtrl.getPage() ~= "Controls" then
			activeControlsCtrl.open("Controls")
			return
		end
		openSub("Settings")
		return
	end
	openSub("Home")
end)

acceptInviteBtn.Activated:Connect(function()
	local inv = pendingInvite
	pendingInvite = nil
	inviteBanner.Visible = false
	if inv and inv.worldId ~= "" then
		setPauseOpen(false)
		LoadingState.begin("world_load", {
			mode = "chunks",
			title = "Menghubungkan ke Private Sub-Server...",
			subtitle = inv.worldName,
			percentage = 6,
			minDuration = 0.65,
			timeout = 30,
		})
		WorldSystemAction:FireServer({ action = "JoinWorld", worldId = inv.worldId })
	end
end)

declineInviteBtn.Activated:Connect(function()
	pendingInvite = nil
	inviteBanner.Visible = false
	syncBannerPositions()
end)

acceptOfferBtn.Activated:Connect(function()
	local offer = pendingWorldOffer
	pendingWorldOffer = nil
	worldOfferBanner.Visible = false
	syncBannerPositions()
	if offer and offer.worldId ~= "" then
		PauseAction:FireServer({
			action = "RespondWorldOffer",
			worldId = offer.worldId,
			accept = true,
		})
	end
end)

declineOfferBtn.Activated:Connect(function()
	local offer = pendingWorldOffer
	pendingWorldOffer = nil
	worldOfferBanner.Visible = false
	syncBannerPositions()
	if offer and offer.worldId ~= "" then
		PauseAction:FireServer({
			action = "RespondWorldOffer",
			worldId = offer.worldId,
			accept = false,
		})
	end
end)

InventoryState.OnPauseToggleRequest:Connect(function()
	if LocalPlayer:GetAttribute("GameMode") ~= "Playing" or InventoryState.isPlayerInteractOpen() then
		return
	end
	if pauseOpen and activeSub ~= "Home" then
		openSub("Home")
	else
		setPauseOpen(not pauseOpen)
	end
end)

InventoryState.OnMenuStateChanged:Connect(function()
	if pauseOpen and not InventoryState.isPauseMenuOpen() then
		closePauseMenu()
	end
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if ClientSettings.isCapturingBind() or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
		return
	end
	if gp and input.UserInputType == Enum.UserInputType.MouseButton1 and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		return
	end
	if pauseOpen and input.KeyCode == Enum.KeyCode.Escape then
		setPauseOpen(false)
		return
	end
	if ClientSettings.matchesInput("pauseMenu", input) and LocalPlayer:GetAttribute("GameMode") == "Playing" and not InventoryState.isPlayerInteractOpen() then
		if pauseOpen and activeSub ~= "Home" then
			openSub("Home")
		else
			setPauseOpen(not pauseOpen)
		end
	end
end)

renderMailbox = function()
	subTitleLbl.Text = "Pesan / Mailbox"
	makeLabel(
		subBody,
		"Item Marketplace tidak laku (>3 hari) masuk ke sini. Klaim dalam 3 hari atau hangus permanen!",
		UDim2.fromOffset(4, 2),
		UDim2.new(1, -8, 0, 22),
		C_GOLD_DARK,
		13,
		Enum.TextXAlignment.Left,
		19
	)
	local sf = makeScrollList(subBody, UDim2.fromOffset(0, 28), UDim2.new(1, 0, 1, -28))

	local now = os.time()
	local visibleCount = 0
	for _, mail in mailboxItems do
		local remSec = mail.expiresAt - now
		if remSec <= 0 then
			continue
		end
		visibleCount += 1
		local def = InventoryTypes.Items[mail.itemId]
		local dispName = if def then def.displayName else ("Item #" .. tostring(mail.itemId))

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -4, 0, 52)
		row.BackgroundColor3 = C_ROW_BG
		row.BorderSizePixel = 0
		row.ZIndex = 20
		row.Parent = sf
		addStroke(row, Color3.fromRGB(82, 82, 82), 1)

		local icon = Instance.new("Frame")
		icon.Position = UDim2.fromOffset(8, 8)
		icon.Size = UDim2.fromOffset(36, 36)
		icon.BackgroundColor3 = if def then def.iconColor else C_BTN
		icon.BorderSizePixel = 0
		icon.ZIndex = 21
		icon.Parent = row
		addStroke(icon, C_BLACK, 2)
		makeLabel(icon, getItemGlyph(def), UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C_WHITE, 14, Enum.TextXAlignment.Center, 22)

		makeLabel(row, string.format("%s x%d", dispName, mail.count), UDim2.fromOffset(52, 4), UDim2.new(1, -180, 0, 22), C_WHITE, 15, Enum.TextXAlignment.Left, 21)
		local urgent = remSec < 6 * 3600
		makeLabel(
			row,
			string.format("Hangus dlm: %s • %s", formatRemaining(remSec), mail.title),
			UDim2.fromOffset(52, 26),
			UDim2.new(1, -180, 0, 18),
			if urgent then C_RED else Color3.fromRGB(190, 220, 190),
			12,
			Enum.TextXAlignment.Left,
			21
		)

		local claimBtn = makeMcButton(row, "Klaim", UDim2.new(1, -110, 0, 9), UDim2.fromOffset(100, 34), "Green", 15)
		claimBtn.ZIndex = 22
		claimBtn.Activated:Connect(function()
			PauseAction:FireServer({ action = "ClaimMail", mailId = mail.mailId })
		end)
	end

	if visibleCount == 0 then
		local mailMsg = if os.clock() < mailboxLoadingUntil
			then ("Loading mailbox...\n" .. ResponsiveUI.getLoadingDotsText())
			else "Pesan kosong. Item Marketplace yang tidak laku setelah 3 hari akan masuk ke sini."
		activeMailboxEmptyLbl = makeLabel(
			sf,
			mailMsg,
			UDim2.fromOffset(8, 16),
			UDim2.new(1, -16, 0, 34),
			Color3.fromRGB(185, 185, 185),
			14,
			Enum.TextXAlignment.Center,
			21
		)
	else
		activeMailboxEmptyLbl = nil
	end
end

renderPvpWager = function()
	subTitleLbl.Text = "Taruhan PvP"
	local wagerActive = LocalPlayer:GetAttribute("PvpWagerActive") == true or pvpStatus.active
	local oppName = tostring(LocalPlayer:GetAttribute("PvpWagerOpponentName") or pvpStatus.opponentName or "")

	local statusCard = Instance.new("Frame")
	statusCard.Position = UDim2.fromOffset(0, 0)
	statusCard.Size = UDim2.new(1, 0, 0, 68)
	statusCard.ZIndex = 19
	statusCard.Parent = subBody
	makeBevel(
		statusCard,
		if wagerActive then Color3.fromRGB(92, 34, 34) else C_RIGHT_ROW,
		Color3.fromRGB(130, 130, 130),
		Color3.fromRGB(40, 40, 40),
		C_BLACK
	)

	if wagerActive then
		makeLabel(statusCard, "TARUHAN PVP AKTIF vs " .. oppName, UDim2.fromOffset(12, 8), UDim2.new(1, -150, 0, 24), C_GOLD, 16, Enum.TextXAlignment.Left, 21)
		makeLabel(statusCard, "Keep Inventory OFF! Jika mati atau kabur, semua item & XP orb akan jatuh.", UDim2.fromOffset(12, 34), UDim2.new(1, -150, 0, 22), C_WHITE, 13, Enum.TextXAlignment.Left, 21)
		local forfeitBtn = makeMcButton(statusCard, "Menyerah", UDim2.new(1, -126, 0, 16), UDim2.fromOffset(114, 36), "Red", 14)
		forfeitBtn.ZIndex = 22
		forfeitBtn.Activated:Connect(function()
			PauseAction:FireServer({ action = "ForfeitPvp" })
		end)
	elseif pendingPvpChallenge and os.time() <= pendingPvpChallenge.expiresAt then
		local ch = pendingPvpChallenge
		makeLabel(statusCard, string.format("Tantangan masuk dari %s!", ch.fromName), UDim2.fromOffset(12, 8), UDim2.new(1, -210, 0, 24), C_GOLD, 16, Enum.TextXAlignment.Left, 21)
		makeLabel(statusCard, "Menerima akan menonaktifkan Keep Inventory saat duel!", UDim2.fromOffset(12, 34), UDim2.new(1, -210, 0, 22), C_WHITE, 13, Enum.TextXAlignment.Left, 21)
		local accBtn = makeMcButton(statusCard, "Terima", UDim2.new(1, -196, 0, 16), UDim2.fromOffset(90, 36), "Red", 14)
		accBtn.ZIndex = 22
		local decBtn = makeMcButton(statusCard, "Tolak", UDim2.new(1, -100, 0, 16), UDim2.fromOffset(88, 36), "Dark", 14)
		decBtn.ZIndex = 22
		accBtn.Activated:Connect(function()
			pendingPvpChallenge = nil
			pvpBanner.Visible = false
			PauseAction:FireServer({ action = "RespondPvpChallenge", fromUserId = ch.fromUserId, accept = true })
		end)
		decBtn.Activated:Connect(function()
			pendingPvpChallenge = nil
			pvpBanner.Visible = false
			PauseAction:FireServer({ action = "RespondPvpChallenge", fromUserId = ch.fromUserId, accept = false })
		end)
	else
		local globalOn = workspace:GetAttribute("KeepInventoryEnabled") ~= false
		makeLabel(
			statusCard,
			if globalOn then "Keep Inventory: ON (Aman)" else "Keep Inventory: OFF (Admin Event)",
			UDim2.fromOffset(12, 8),
			UDim2.new(1, -24, 0, 24),
			if globalOn then C_OK_GREEN else C_RED,
			16,
			Enum.TextXAlignment.Left,
			21
		)
		makeLabel(statusCard, "Tantang pemain di World ini untuk duel Taruhan PvP (Keep Inventory OFF saat duel).", UDim2.fromOffset(12, 34), UDim2.new(1, -24, 0, 22), C_WHITE, 13, Enum.TextXAlignment.Left, 21)
	end

	local sf = makeScrollList(subBody, UDim2.fromOffset(0, 76), UDim2.new(1, 0, 1, -76))
	local myId = LocalPlayer.UserId
	local others = 0
	for _, m in worldMembers do
		if m.userId ~= myId then
			others += 1
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -4, 0, 48)
			row.BackgroundColor3 = C_ROW_BG
			row.BorderSizePixel = 0
			row.ZIndex = 20
			row.Parent = sf
			addStroke(row, Color3.fromRGB(82, 82, 82), 1)
			makeLabel(row, m.displayName .. (if m.isOwner then " [Owner]" else ""), UDim2.fromOffset(12, 0), UDim2.new(1, -180, 1, 0), C_WHITE, 15, Enum.TextXAlignment.Left, 21)

			local challengeBtn = makeMcButton(row, "Tantang Taruhan", UDim2.new(1, -158, 0, 7), UDim2.fromOffset(148, 34), if wagerActive then "Dark" else "Red", 14)
			challengeBtn.ZIndex = 22
			challengeBtn.Activated:Connect(function()
				PauseAction:FireServer({ action = "SendPvpChallenge", targetUserId = m.userId })
			end)
		end
	end
	if others == 0 then
		makeLabel(sf, "Belum ada pemain lain di World ini untuk ditantang.", UDim2.fromOffset(8, 16), UDim2.new(1, -16, 0, 30), Color3.fromRGB(185, 185, 185), 14, Enum.TextXAlignment.Center, 21)
	end
end

--------------------------------------------------------------------------------
-- REMOTE SYNC & ATTRIBUTE SIGNALS
--------------------------------------------------------------------------------
PauseSync.OnClientEvent:Connect(function(msg: any)
	if type(msg) ~= "table" then return end
	if msg.type == "FullSync" then
		pauseDataLoadingUntil = 0
		mailboxLoadingUntil = 0
		if type(msg.listings) == "table" then marketListings = msg.listings end
		if type(msg.achievements) == "table" then achievementMap = msg.achievements end
		if type(msg.members) == "table" then worldMembers = msg.members end
		if type(msg.clusterOnlinePlayers) == "table" then clusterOnlinePlayers = msg.clusterOnlinePlayers end
		if type(msg.worldAccess) == "table" then worldAccess = msg.worldAccess end
		if type(msg.worldSaleOffer) == "table" then
			local o = msg.worldSaleOffer :: PauseSystemTypes.WorldSaleOffer
			pendingWorldOffer = o
			worldOfferTitleLbl.Text = string.format("%s menawarkan Operator '%s' (%d Coins)", o.sellerName, o.worldName, o.priceCoins)
			worldOfferBanner.Visible = true
			syncBannerPositions()
		elseif msg.worldSaleOffer == nil then
			pendingWorldOffer = nil
			worldOfferBanner.Visible = false
			syncBannerPositions()
		end
		if type(msg.keepInventoryEnabled) == "boolean" then keepInvRuleEnabled = msg.keepInventoryEnabled end
		if type(msg.eventLabel) == "string" then keepInvEventLabel = msg.eventLabel end
		if type(msg.mailItems) == "table" then mailboxItems = msg.mailItems end
		if type(msg.pvpWager) == "table" then
			pvpStatus = msg.pvpWager
			if pvpStatus.incomingFromUserId and pvpStatus.incomingExpiresAt and os.time() <= pvpStatus.incomingExpiresAt then
				pendingPvpChallenge = {
					fromUserId = pvpStatus.incomingFromUserId,
					fromName = tostring(pvpStatus.incomingFromName or "Player"),
					expiresAt = pvpStatus.incomingExpiresAt,
				}
				pvpTitleLbl.Text = string.format("%s menantang Taruhan PvP! (Keep Inv OFF)", pendingPvpChallenge.fromName)
				pvpBanner.Visible = true
				syncBannerPositions()
			end
		end
		refreshBadgeCounts()
		if pauseOpen then
			if activeSub == "Home" then refreshHomeRoster() else renderSubPanel() end
		end
	elseif msg.type == "RuleSync" then
		if type(msg.keepInventoryEnabled) == "boolean" then keepInvRuleEnabled = msg.keepInventoryEnabled end
		if type(msg.eventLabel) == "string" then keepInvEventLabel = msg.eventLabel end
		if type(msg.toast) == "string" and msg.toast ~= "" then
			showToast(msg.toast, if msg.toastOk == true then C_OK_GREEN else C_RED)
		end
		refreshBadgeCounts()
		if pauseOpen and (activeSub == "Settings" or activeSub == "PvpWager") then
			renderSubPanel()
		end
	elseif msg.type == "MailboxSync" and type(msg.mailItems) == "table" then
		mailboxLoadingUntil = 0
		mailboxItems = msg.mailItems
		refreshBadgeCounts()
		if pauseOpen and activeSub == "Mailbox" then
			renderSubPanel()
		end
	elseif msg.type == "PvpChallenge" then
		local fromId = tonumber(msg.fromUserId) or 0
		if fromId ~= 0 then
			pendingPvpChallenge = {
				fromUserId = fromId,
				fromName = tostring(msg.fromName or "Player"),
				expiresAt = tonumber(msg.expiresAt) or (os.time() + PauseSystemTypes.PVP_CHALLENGE_TIMEOUT_SEC),
			}
			pvpTitleLbl.Text = string.format("%s menantang Taruhan PvP! (Keep Inv OFF)", pendingPvpChallenge.fromName)
			pvpBanner.Visible = true
			syncBannerPositions()
			showToast(pendingPvpChallenge.fromName .. " mengajak Taruhan PvP!", C_GOLD)
			if pauseOpen and activeSub == "PvpWager" then
				renderSubPanel()
			end
		end
	elseif msg.type == "PvpWagerSync" then
		if type(msg.status) == "table" then
			pvpStatus = msg.status
			if pvpStatus.active or not pvpStatus.incomingFromUserId then
				pendingPvpChallenge = nil
				pvpBanner.Visible = false
			end
		end
		if type(msg.toast) == "string" and msg.toast ~= "" then
			showToast(msg.toast, if msg.toastOk == true then C_OK_GREEN else C_RED)
		end
		refreshBadgeCounts()
		if pauseOpen and (activeSub == "PvpWager" or activeSub == "Settings") then
			renderSubPanel()
		end
	elseif msg.type == "MarketListings" and type(msg.listings) == "table" then
		pauseDataLoadingUntil = 0
		marketListings = msg.listings
		if pauseOpen and activeSub == "Marketplace" then
			renderSubPanel()
		end
	elseif msg.type == "Achievements" and type(msg.progress) == "table" then
		achievementMap = msg.progress
		if pauseOpen and activeSub == "Achievements" then
			renderSubPanel()
		end
	elseif msg.type == "WorldRoster" and type(msg.members) == "table" then
		worldMembers = msg.members
		if type(msg.worldAccess) == "table" then
			worldAccess = msg.worldAccess
		end
		LoadingState.finish("world_settings")
		if pauseOpen then
			if activeSub == "Home" then
				refreshHomeRoster()
			elseif activeSub == "PvpWager" or activeSub == "WorldSettings" or activeSub == "Invite" then
				renderSubPanel()
			end
		end
	elseif msg.type == "WorldSaleOffer" and type(msg.offer) == "table" then
		local o = msg.offer :: PauseSystemTypes.WorldSaleOffer
		pendingWorldOffer = o
		worldOfferTitleLbl.Text = string.format("%s menawarkan Operator '%s' (%d Coins)", o.sellerName, o.worldName, o.priceCoins)
		worldOfferBanner.Visible = true
		syncBannerPositions()
	elseif msg.type == "AchievementUnlocked" then
		showToast("Achievement Unlocked: " .. tostring(msg.title or ""), C_GOLD)
	elseif msg.type == "WorldInvite" then
		pendingInvite = {
			worldId = tostring(msg.worldId or ""),
			worldName = tostring(msg.worldName or "World"),
			fromName = tostring(msg.fromName or "Player"),
		}
		inviteTitleLbl.Text = string.format("%s invited you to %s", pendingInvite.fromName, pendingInvite.worldName)
		inviteBanner.Visible = true
		syncBannerPositions()
	elseif msg.type == "ActionResult" or msg.type == "Toast" then
		local ok = msg.ok == true
		local text = tostring(msg.message or "")
		if msg.action == "UpdateWorldSettings" or msg.action == "KickWorldPlayer" or msg.action == "UnbanWorldPlayer" then
			LoadingState.finish("world_settings")
			if pauseOpen and activeSub == "WorldSettings" then
				renderSubPanel()
			end
		end
		if text ~= "" then
			showToast(text, if ok then C_OK_GREEN else C_RED)
		end
	elseif msg.type == "SystemChat" then
		local ok = msg.ok == true
		local text = tostring(msg.message or "")
		if text ~= "" then
			showToast(text, if ok then C_OK_GREEN else C_RED)
			pcall(function()
				local channels = game:GetService("TextChatService"):FindFirstChild("TextChannels")
				local rbxGen = channels and channels:FindFirstChild("RBXGeneral")
				if rbxGen and rbxGen:IsA("TextChannel") then
					rbxGen:DisplaySystemMessage(text)
				end
			end)
		end
		if msg.action == "ListItem" and ok and marketTab == "Sell" then
			marketTab = "Browse"
			if pauseOpen and activeSub == "Marketplace" then
				renderSubPanel()
			end
		elseif msg.action == "ApplySkin" and ok and pauseOpen and activeSub == "DressingRoom" then
			renderSubPanel()
		elseif (msg.action == "SetKeepInventory" or msg.action == "ClaimMail") and pauseOpen then
			renderSubPanel()
		end
	end
end)

LocalPlayer:GetAttributeChangedSignal("PvpWagerActive"):Connect(refreshBadgeCounts)
workspace:GetAttributeChangedSignal("KeepInventoryEnabled"):Connect(function()
	keepInvRuleEnabled = workspace:GetAttribute("KeepInventoryEnabled") ~= false
	if pauseOpen and (activeSub == "Settings" or activeSub == "PvpWager") then
		renderSubPanel()
	end
end)

LocalPlayer:GetAttributeChangedSignal("GameMode"):Connect(function()
	if LocalPlayer:GetAttribute("GameMode") ~= "Playing" then
		worldAccess = nil
		worldMembers = {}
		salePriceDraft = ""
		salePriceBox.Text = ""
		pendingWorldOffer = nil
		worldOfferBanner.Visible = false
		syncBannerPositions()
		if LoadingState.isActive("world_leave") then
			LoadingState.finish("world_leave")
		end
		if pauseOpen then
			setPauseOpen(false)
		end
	end
end)

LocalPlayer:GetAttributeChangedSignal("Coins"):Connect(function()
	refreshCoinsReadout()
	if pauseOpen and activeSub == "Marketplace" then
		renderSubPanel()
	end
end)

LocalPlayer:GetAttributeChangedSignal("SkinPreset"):Connect(function()
	refreshAllAvatarPreviews()
end)

for _, attrName in { "ArmorSlot37", "ArmorSlot38", "ArmorSlot39", "ArmorSlot40" } do
	LocalPlayer:GetAttributeChangedSignal(attrName):Connect(refreshAllAvatarPreviews)
end

for _, attrName in { "ActiveWorldRole", "ActiveWorldSalePrice", "ActiveWorldOwnerName", "ActiveWorldOwnerId" } do
	LocalPlayer:GetAttributeChangedSignal(attrName):Connect(function()
		if pauseOpen and activeSub == "Home" then
			refreshHomeRoster()
		end
	end)
end

LocalPlayer.CharacterAdded:Connect(function()
	task.delay(0.25, refreshAllAvatarPreviews)
end)

LocalPlayer.CharacterAppearanceLoaded:Connect(function()
	refreshAllAvatarPreviews()
end)

RunService.RenderStepped:Connect(function(_dt: number)
	local now = os.clock()
	if pauseOpen and activeSub == "Marketplace" and activeMarketEmptyLbl and activeMarketEmptyLbl.Parent and now < pauseDataLoadingUntil then
		activeMarketEmptyLbl.Text = "Loading marketplace...\n" .. ResponsiveUI.getLoadingDotsText(now)
	end
	if pauseOpen and activeSub == "Mailbox" and activeMailboxEmptyLbl and activeMailboxEmptyLbl.Parent and now < mailboxLoadingUntil then
		activeMailboxEmptyLbl.Text = "Loading mailbox...\n" .. ResponsiveUI.getLoadingDotsText(now)
	end
end)
