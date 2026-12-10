--!strict
-- MainMenuUI.client.luau
-- Bloxcraft Roblox Edition Main Menu, Top-Right Coins (Top-Up),
-- 3-Tab World Menu (Worlds / Friends / Multiplayers), and Skyblock World Creator.

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AdminConfig = require(Shared:WaitForChild("config"):WaitForChild("AdminConfig"))
local WorldSystemTypes = require(Shared:WaitForChild("types"):WaitForChild("WorldSystemTypes"))

local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local WorldSystemAction = RemotesFolder:WaitForChild("WorldSystemAction") :: RemoteEvent
local WorldSystemSync = RemotesFolder:WaitForChild("WorldSystemSync") :: RemoteEvent

local ClientSettings = require(script.Parent.Parent:WaitForChild("state"):WaitForChild("ClientSettings"))
local InventoryState = require(script.Parent.Parent:WaitForChild("state"):WaitForChild("InventoryState"))
local LoadingState = require(script.Parent.Parent:WaitForChild("state"):WaitForChild("LoadingState"))
local McTexturePack = require(script.Parent.Parent:WaitForChild("textures"):WaitForChild("McTexturePack"))
local ControlsMenu = require(script.Parent:WaitForChild("ControlsMenu"))
local ResponsiveUI = require(script.Parent:WaitForChild("ResponsiveUI"))
local HudNotifications = require(script.Parent:WaitForChild("HudNotifications"))

local listLoadingUntil = os.clock() + 3.5
local checkingNameUntil = 0

-- Palette matching authentic Minecraft UI & mockups
local C_BLACK = Color3.fromRGB(0, 0, 0)
local C_WHITE = Color3.fromRGB(255, 255, 255)
local C_PANEL = Color3.fromRGB(198, 198, 198)
local C_PANEL_HI = Color3.fromRGB(255, 255, 255)
local C_PANEL_LO = Color3.fromRGB(85, 85, 85)
local C_BTN = Color3.fromRGB(115, 115, 115)
local C_BTN_HOVER = Color3.fromRGB(130, 145, 178)
local C_BTN_LIGHT = Color3.fromRGB(210, 210, 210)
local C_BTN_LIGHT_HOVER = Color3.fromRGB(228, 228, 228)
local C_GREEN = Color3.fromRGB(60, 133, 39)
local C_GREEN_HI = Color3.fromRGB(98, 178, 70)
local C_GREEN_LO = Color3.fromRGB(36, 86, 22)
local C_LIST_BG = Color3.fromRGB(16, 16, 16)
local C_ROW_BG = Color3.fromRGB(48, 48, 48)
local C_ROW_HOVER = Color3.fromRGB(72, 72, 82)
local C_TAB_INACTIVE = Color3.fromRGB(122, 122, 122)
local C_GOLD = Color3.fromRGB(252, 209, 22)
local C_GOLD_DARK = Color3.fromRGB(156, 109, 0)
local C_RED = Color3.fromRGB(235, 85, 85)
local C_OK_GREEN = Color3.fromRGB(110, 235, 110)

local FONT_PIXEL = Enum.Font.Code

local SPLASH_QUOTES = {
	"Skyblock Multiplayer!",
	"First World is FREE!",
	"Build & Explore Skyblock!",
	"Built in Roblox Luau!",
	"Unique World Names!",
}

-- State
type ScreenState = "Main" | "WorldMenu" | "Playing"
type TabName = "Worlds" | "Friends" | "Multiplayers"

local currentScreen: ScreenState = "Main"
local activeTab: TabName = "Worlds"
local modalOpen: "None" | "Create" | "Coins" | "Options" | "DeleteConfirm" = "None"

local snapshot: WorldSystemTypes.WorldSystemSnapshot = {
	isAdmin = false,
	coins = 0,
	freeWorldAvailable = true,
	createWorldCost = WorldSystemTypes.CREATE_WORLD_COST,
	activeWorldId = "",
	activeWorldName = "",
	myWorlds = {},
	friendsWorlds = {},
	multiplayerWorlds = {},
	onlinePlayers = {},
}
local pendingDeleteWorld: WorldSystemTypes.WorldSummary? = nil
local multiplayerDisplayList: { WorldSystemTypes.WorldSummary } = {}
local lastNameCheckQuery = ""
local nameAvailable = false
local nameStatusText = "Enter a unique world name"
local checkToken = 0
local syncVisibility: () -> ()

-- Build ScreenGui
local gui = Instance.new("ScreenGui")
gui.Name = "BloxcraftMenuGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 25
gui.Parent = PlayerGui

-- Helper builders
local function addStroke(parent: GuiObject, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function makeBevel(parent: GuiObject, bg: Color3, hi: Color3, lo: Color3, border: Color3)
	parent.BackgroundColor3 = bg
	parent.BorderSizePixel = 0
	addStroke(parent, border, 2)

	local top = Instance.new("Frame")
	top.Size = UDim2.new(1, 0, 0, 2)
	top.BackgroundColor3 = hi
	top.BorderSizePixel = 0
	top.ZIndex = parent.ZIndex + 1
	top.Parent = parent

	local left = Instance.new("Frame")
	left.Size = UDim2.new(0, 2, 1, 0)
	left.BackgroundColor3 = hi
	left.BorderSizePixel = 0
	left.ZIndex = parent.ZIndex + 1
	left.Parent = parent

	local bottom = Instance.new("Frame")
	bottom.Position = UDim2.new(0, 0, 1, -2)
	bottom.Size = UDim2.new(1, 0, 0, 2)
	bottom.BackgroundColor3 = lo
	bottom.BorderSizePixel = 0
	bottom.ZIndex = parent.ZIndex + 1
	bottom.Parent = parent

	local right = Instance.new("Frame")
	right.Position = UDim2.new(1, -2, 0, 0)
	right.Size = UDim2.new(0, 2, 1, 0)
	right.BackgroundColor3 = lo
	right.BorderSizePixel = 0
	right.ZIndex = parent.ZIndex + 1
	right.Parent = parent
end

local function makeShadowText(parent: GuiObject, text: string, size: number, color: Color3, align: Enum.TextXAlignment?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = FONT_PIXEL
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextSize = size
	lbl.TextXAlignment = align or Enum.TextXAlignment.Center
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.ZIndex = parent.ZIndex + 2
	lbl.Parent = parent

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(28, 28, 28)
	st.Thickness = 1.5
	st.Parent = lbl
	return lbl
end

local function isAdminUser(): boolean
	return AdminConfig.isAdminUserId(LocalPlayer.UserId) or snapshot.isAdmin == true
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
		elseif style == "Red" then Color3.fromRGB(168, 42, 42)
		elseif style == "Light" then C_BTN_LIGHT
		else C_BTN
	local hover = if style == "Green"
		then C_GREEN_HI
		elseif style == "Red" then Color3.fromRGB(204, 58, 58)
		elseif style == "Light" then C_BTN_LIGHT_HOVER
		else C_BTN_HOVER
	local hi = if style == "Green"
		then C_GREEN_HI
		elseif style == "Red" then Color3.fromRGB(220, 98, 98)
		elseif style == "Light" then C_PANEL_HI
		else Color3.fromRGB(165, 165, 165)
	local lo = if style == "Green"
		then C_GREEN_LO
		elseif style == "Red" then Color3.fromRGB(102, 22, 22)
		elseif style == "Light" then C_PANEL_LO
		else Color3.fromRGB(68, 68, 68)
	local txtColor = if style == "Light" then Color3.fromRGB(48, 48, 48) else C_WHITE

	local btn = Instance.new("TextButton")
	btn.Position = pos
	btn.Size = size
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = 10
	btn.Parent = parent

	local texBg: ImageLabel? = nil
	if style == "Dark" then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.ZIndex = 11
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
	lbl.TextSize = textSize or 20
	lbl.TextColor3 = txtColor
	lbl.ZIndex = 12
	lbl.Parent = btn

	if style ~= "Light" then
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(35, 35, 35)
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

local function makeCoinBadge(parent: Instance, pos: UDim2, sizePx: number): Frame
	local coin = Instance.new("Frame")
	coin.Position = pos
	coin.Size = UDim2.fromOffset(sizePx, sizePx)
	coin.BackgroundColor3 = C_GOLD
	coin.BorderSizePixel = 0
	coin.ZIndex = 20
	coin.Parent = parent
	addStroke(coin, C_GOLD_DARK, 2)

	local inner = Instance.new("TextLabel")
	inner.Size = UDim2.fromScale(1, 1)
	inner.BackgroundTransparency = 1
	inner.Font = FONT_PIXEL
	inner.Text = "C"
	inner.TextColor3 = C_GOLD_DARK
	inner.TextSize = math.max(10, math.floor(sizePx * 0.72))
	inner.ZIndex = 21
	inner.Parent = coin
	return coin
end

local function createWorldThumbnail(parent: Instance, size: UDim2, pos: UDim2, seed: number)
	local thumb = Instance.new("Frame")
	thumb.Position = pos
	thumb.Size = size
	thumb.BackgroundColor3 = Color3.fromRGB(115, 178, 240)
	thumb.BorderSizePixel = 0
	thumb.ClipsDescendants = true
	thumb.ZIndex = 14
	thumb.Parent = parent
	addStroke(thumb, C_BLACK, 1)

	local thumbImg = Instance.new("ImageLabel")
	thumbImg.Size = UDim2.fromScale(1, 1)
	thumbImg.BackgroundTransparency = 1
	thumbImg.BorderSizePixel = 0
	thumbImg.ZIndex = 15
	thumbImg.Parent = thumb
	if McTexturePack.applyGuiSprite(thumbImg, "world_thumb_" .. tostring(seed % 3)) then
		return
	end
	thumbImg:Destroy()

	local sunset = Instance.new("Frame")
	sunset.Size = UDim2.new(1, 0, 0.45, 0)
	sunset.Position = UDim2.new(0, 0, 0.55, 0)
	sunset.BackgroundColor3 = if seed % 2 == 0 then Color3.fromRGB(80, 145, 215) else Color3.fromRGB(240, 155, 110)
	sunset.BorderSizePixel = 0
	sunset.ZIndex = 15
	sunset.Parent = thumb

	-- Mini Skyblock floating island silhouette fallback
	local grass = Instance.new("Frame")
	grass.Position = UDim2.fromScale(0.24, 0.56)
	grass.Size = UDim2.fromScale(0.52, 0.14)
	grass.BackgroundColor3 = Color3.fromRGB(102, 174, 72)
	grass.BorderSizePixel = 0
	grass.ZIndex = 16
	grass.Parent = thumb

	local dirt = Instance.new("Frame")
	dirt.Position = UDim2.fromScale(0.24, 0.70)
	dirt.Size = UDim2.fromScale(0.52, 0.16)
	dirt.BackgroundColor3 = Color3.fromRGB(130, 92, 62)
	dirt.BorderSizePixel = 0
	dirt.ZIndex = 16
	dirt.Parent = thumb

	local trunk = Instance.new("Frame")
	trunk.Position = UDim2.fromScale(0.35, 0.34)
	trunk.Size = UDim2.fromScale(0.08, 0.24)
	trunk.BackgroundColor3 = Color3.fromRGB(104, 76, 46)
	trunk.BorderSizePixel = 0
	trunk.ZIndex = 16
	trunk.Parent = thumb

	local leaves = Instance.new("Frame")
	leaves.Position = UDim2.fromScale(0.24, 0.16)
	leaves.Size = UDim2.fromScale(0.30, 0.22)
	leaves.BackgroundColor3 = if seed % 3 == 0 then Color3.fromRGB(235, 160, 195) else Color3.fromRGB(72, 142, 48)
	leaves.BorderSizePixel = 0
	leaves.ZIndex = 17
	leaves.Parent = thumb
end

-- Root menu dark scrim
local menuBackdropScrim = Instance.new("Frame")
menuBackdropScrim.Size = UDim2.fromScale(1, 1)
menuBackdropScrim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
menuBackdropScrim.BackgroundTransparency = 0.75
menuBackdropScrim.BorderSizePixel = 0
menuBackdropScrim.ZIndex = 1
menuBackdropScrim.Parent = gui

local frontModalGate = Instance.new("TextButton")
frontModalGate.Name = "FrontModalGate"
frontModalGate.Size = UDim2.fromScale(1, 1)
frontModalGate.BackgroundTransparency = 1
frontModalGate.AutoButtonColor = false
frontModalGate.Selectable = false
frontModalGate.Text = ""
frontModalGate.Modal = false
frontModalGate.ZIndex = 0
frontModalGate.Parent = menuBackdropScrim

-- Top-right compact Coins Pill + in-game Menu button inside responsive safe holder
local topHudHolder = Instance.new("Frame")
topHudHolder.AnchorPoint = Vector2.new(1, 0)
topHudHolder.Position = UDim2.new(1, -16, 0, 14)
topHudHolder.Size = UDim2.fromOffset(248, 32)
topHudHolder.BackgroundTransparency = 1
topHudHolder.ZIndex = 30
topHudHolder.Parent = gui
local topHudScale = Instance.new("UIScale")
topHudScale.Parent = topHudHolder

local topRightBar = Instance.new("Frame")
topRightBar.Name = "CoinsBar"
topRightBar.AnchorPoint = Vector2.new(1, 0)
topRightBar.Position = UDim2.new(1, 0, 0, 0)
topRightBar.Size = UDim2.fromOffset(128, 32)
topRightBar.ZIndex = 30
topRightBar.Parent = topHudHolder
makeBevel(topRightBar, Color3.fromRGB(36, 36, 36), Color3.fromRGB(82, 82, 82), Color3.fromRGB(18, 18, 18), C_BLACK)

makeCoinBadge(topRightBar, UDim2.fromOffset(7, 7), 18)

local coinsBalanceLbl = Instance.new("TextLabel")
coinsBalanceLbl.Name = "BalanceLabel"
coinsBalanceLbl.Position = UDim2.fromOffset(30, 0)
coinsBalanceLbl.Size = UDim2.fromOffset(66, 32)
coinsBalanceLbl.BackgroundTransparency = 1
coinsBalanceLbl.Font = FONT_PIXEL
coinsBalanceLbl.Text = "0"
coinsBalanceLbl.TextColor3 = C_GOLD
coinsBalanceLbl.TextSize = 15
coinsBalanceLbl.TextXAlignment = Enum.TextXAlignment.Left
coinsBalanceLbl.ZIndex = 32
coinsBalanceLbl.Parent = topRightBar

local topUpShortcutBtn = makeMcButton(topRightBar, "+", UDim2.fromOffset(99, 4), UDim2.fromOffset(24, 24), "Green", 18)
topUpShortcutBtn.Name = "AddCoinsBtn"
topUpShortcutBtn.ZIndex = 32

-- Compact in-game top-right World Menu button (sits left of Coins pill during gameplay)
local inGameMenuBtn, inGameWorldLbl = makeMcButton(
	topHudHolder,
	"Menu [M]",
	UDim2.new(1, -136, 0, 0),
	UDim2.fromOffset(112, 32),
	"Dark",
	14
)
inGameMenuBtn.AnchorPoint = Vector2.new(1, 0)
inGameMenuBtn.ZIndex = 30
inGameMenuBtn.Visible = false

local function showToast(msg: string, color: Color3?)
	HudNotifications.show(msg, color)
end

--------------------------------------------------------------------------------
-- 1. MAIN MENU SCREEN (BLOXCRAFT ROBLOX EDITION + SINGLE PLAY BUTTON)
--------------------------------------------------------------------------------
local mainMenuFrame = Instance.new("Frame")
mainMenuFrame.Size = UDim2.fromScale(1, 1)
mainMenuFrame.BackgroundTransparency = 1
mainMenuFrame.ZIndex = 5
mainMenuFrame.Parent = gui

-- Chunky 3D blocky title box
local logoHolder = Instance.new("Frame")
logoHolder.AnchorPoint = Vector2.new(0.5, 0)
logoHolder.Position = UDim2.new(0.5, 0, 0.08, 0)
logoHolder.Size = UDim2.fromOffset(680, 150)
logoHolder.BackgroundTransparency = 1
logoHolder.ZIndex = 6
logoHolder.Parent = mainMenuFrame

local logoDepth = Instance.new("TextLabel")
logoDepth.Position = UDim2.fromOffset(5, 7)
logoDepth.Size = UDim2.new(1, 0, 0, 96)
logoDepth.BackgroundTransparency = 1
logoDepth.Font = Enum.Font.Arcade
logoDepth.Text = "BLOXCRAFT"
logoDepth.TextColor3 = Color3.fromRGB(48, 48, 48)
logoDepth.TextScaled = true
logoDepth.ZIndex = 6
logoDepth.Parent = logoHolder

local logoFront = Instance.new("TextLabel")
logoFront.Position = UDim2.fromOffset(0, 0)
logoFront.Size = UDim2.new(1, 0, 0, 96)
logoFront.BackgroundTransparency = 1
logoFront.Font = Enum.Font.Arcade
logoFront.Text = "BLOXCRAFT"
logoFront.TextColor3 = Color3.fromRGB(224, 224, 224)
logoFront.TextScaled = true
logoFront.ZIndex = 7
logoFront.Parent = logoHolder
local logoOutline = Instance.new("UIStroke")
logoOutline.Color = C_BLACK
logoOutline.Thickness = 4
logoOutline.Parent = logoFront

local editionPlaque = Instance.new("Frame")
editionPlaque.AnchorPoint = Vector2.new(0.5, 0)
editionPlaque.Position = UDim2.new(0.5, 0, 0, 100)
editionPlaque.Size = UDim2.fromOffset(290, 32)
editionPlaque.ZIndex = 8
editionPlaque.Parent = logoHolder
makeBevel(editionPlaque, Color3.fromRGB(36, 36, 36), Color3.fromRGB(90, 90, 90), C_BLACK, C_BLACK)
makeShadowText(editionPlaque, "ROBLOX EDITION", 18, Color3.fromRGB(235, 235, 235)).ZIndex = 10

local splashLbl = Instance.new("TextLabel")
splashLbl.AnchorPoint = Vector2.new(0.5, 0.5)
splashLbl.Position = UDim2.new(0.86, 0, 0.78, 0)
splashLbl.Size = UDim2.fromOffset(260, 34)
splashLbl.BackgroundTransparency = 1
splashLbl.Rotation = -16
splashLbl.Font = FONT_PIXEL
splashLbl.Text = SPLASH_QUOTES[math.random(1, #SPLASH_QUOTES)]
splashLbl.TextColor3 = Color3.fromRGB(255, 255, 0)
splashLbl.TextSize = 20
splashLbl.ZIndex = 12
splashLbl.Parent = logoHolder
local splashStroke = Instance.new("UIStroke")
splashStroke.Color = Color3.fromRGB(62, 62, 0)
splashStroke.Thickness = 2
splashStroke.Parent = splashLbl

-- Center Menu Buttons: ONLY PLAY + bottom row (Options... / Quit Game + small icons)
local menuStack = Instance.new("Frame")
menuStack.AnchorPoint = Vector2.new(0.5, 0)
menuStack.Position = UDim2.new(0.5, 0, 0.43, 0)
menuStack.Size = UDim2.fromOffset(476, 170)
menuStack.BackgroundTransparency = 1
menuStack.ZIndex = 8
menuStack.Parent = mainMenuFrame

local playBtn = makeMcButton(menuStack, "PLAY", UDim2.fromOffset(46, 12), UDim2.fromOffset(384, 54), "Dark", 28)

local function applyButtonIcon(btn: TextButton, lbl: TextLabel, spriteKey: string, sizePx: number)
	local icon = Instance.new("ImageLabel")
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromOffset(sizePx, sizePx)
	icon.BackgroundTransparency = 1
	icon.BorderSizePixel = 0
	icon.ZIndex = lbl.ZIndex + 1
	icon.Parent = btn
	if McTexturePack.applyGuiSprite(icon, spriteKey) then
		lbl.Visible = false
	else
		icon:Destroy()
	end
end

local globeBtn, globeLbl = makeMcButton(menuStack, "G", UDim2.fromOffset(0, 114), UDim2.fromOffset(38, 38), "Dark", 18)
local optionsBtn = makeMcButton(menuStack, "Options...", UDim2.fromOffset(46, 114), UDim2.fromOffset(186, 38), "Dark", 18)
local quitBtn = makeMcButton(menuStack, "Quit Game", UDim2.fromOffset(244, 114), UDim2.fromOffset(186, 38), "Dark", 18)
local accessBtn, accessLbl = makeMcButton(menuStack, "A", UDim2.fromOffset(438, 114), UDim2.fromOffset(38, 38), "Dark", 18)
applyButtonIcon(globeBtn, globeLbl, "icon_language", 22)
applyButtonIcon(accessBtn, accessLbl, "icon_accessibility", 22)

-- Version footer matching Minecraft style
local footerLeft = Instance.new("TextLabel")
footerLeft.Position = UDim2.new(0, 12, 1, -28)
footerLeft.Size = UDim2.fromOffset(320, 22)
footerLeft.BackgroundTransparency = 1
footerLeft.Font = FONT_PIXEL
footerLeft.Text = "Bloxcraft Skyblock 1.21"
footerLeft.TextColor3 = C_WHITE
footerLeft.TextSize = 15
footerLeft.TextXAlignment = Enum.TextXAlignment.Left
footerLeft.ZIndex = 8
footerLeft.Parent = mainMenuFrame

local footerRight = Instance.new("TextLabel")
footerRight.AnchorPoint = Vector2.new(1, 1)
footerRight.Position = UDim2.new(1, -12, 1, -6)
footerRight.Size = UDim2.fromOffset(320, 22)
footerRight.BackgroundTransparency = 1
footerRight.Font = FONT_PIXEL
footerRight.Text = "CylorStudio Edition"
footerRight.TextColor3 = Color3.fromRGB(220, 220, 220)
footerRight.TextSize = 14
footerRight.TextXAlignment = Enum.TextXAlignment.Right
footerRight.ZIndex = 8
footerRight.Parent = mainMenuFrame

--------------------------------------------------------------------------------
-- 2. WORLD MENU SCREEN (Worlds | Friends | Multiplayers)
--------------------------------------------------------------------------------
local worldMenuContainer = Instance.new("Frame")
worldMenuContainer.Size = UDim2.fromScale(1, 1)
worldMenuContainer.BackgroundTransparency = 1
worldMenuContainer.ZIndex = 10
worldMenuContainer.Visible = false
worldMenuContainer.Parent = gui

local wmPanel = Instance.new("Frame")
wmPanel.AnchorPoint = Vector2.new(0.5, 0.5)
wmPanel.Position = UDim2.fromScale(0.5, 0.53)
wmPanel.Size = UDim2.fromOffset(720, 444)
wmPanel.ZIndex = 11
wmPanel.Parent = worldMenuContainer
makeBevel(wmPanel, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)

-- Top Tabs Strip sitting cleanly on top edge
local tabStrip = Instance.new("Frame")
tabStrip.Position = UDim2.fromOffset(0, -44)
tabStrip.Size = UDim2.new(1, 0, 0, 44)
tabStrip.BackgroundTransparency = 1
tabStrip.ZIndex = 12
tabStrip.Parent = wmPanel

local leftBumper = Instance.new("Frame")
leftBumper.Position = UDim2.fromOffset(-42, 6)
leftBumper.Size = UDim2.fromOffset(34, 30)
leftBumper.ZIndex = 12
leftBumper.Parent = tabStrip
makeBevel(leftBumper, Color3.fromRGB(58, 58, 58), Color3.fromRGB(100, 100, 100), C_BLACK, C_BLACK)
makeShadowText(leftBumper, "[", 16, C_WHITE).ZIndex = 14

local rightBumper = Instance.new("Frame")
rightBumper.Position = UDim2.new(1, 8, 0, 6)
rightBumper.Size = UDim2.fromOffset(34, 30)
rightBumper.ZIndex = 12
rightBumper.Parent = tabStrip
makeBevel(rightBumper, Color3.fromRGB(58, 58, 58), Color3.fromRGB(100, 100, 100), C_BLACK, C_BLACK)
makeShadowText(rightBumper, "]", 16, C_WHITE).ZIndex = 14

local TAB_SPRITES: { [TabName]: string } = {
	Worlds = "tab_worlds",
	Friends = "tab_friends",
	Multiplayers = "tab_multiplayers",
}

local function addFallbackPixel(parent: Instance, x: number, y: number, w: number, h: number, col: Color3, z: number)
	local px = Instance.new("Frame")
	px.Position = UDim2.fromOffset(x, y)
	px.Size = UDim2.fromOffset(w, h)
	px.BackgroundColor3 = col
	px.BorderSizePixel = 0
	px.ZIndex = z
	px.Parent = parent
end

local function buildTabFallbackIcon(parent: Instance, name: TabName)
	local holder = Instance.new("Frame")
	holder.Position = UDim2.fromOffset(10, 9)
	holder.Size = UDim2.fromOffset(26, 26)
	holder.BackgroundTransparency = 1
	holder.ZIndex = 13
	holder.Parent = parent
	if name == "Worlds" then
		-- Pixel globe fallback
		local rim = Instance.new("Frame")
		rim.Position = UDim2.fromOffset(2, 2)
		rim.Size = UDim2.fromOffset(22, 22)
		rim.BackgroundColor3 = Color3.fromRGB(36, 98, 220)
		rim.BorderSizePixel = 0
		rim.ZIndex = 13
		rim.Parent = holder
		Instance.new("UICorner", rim).CornerRadius = UDim.new(1, 0)
		addStroke(rim, Color3.fromRGB(22, 24, 28), 2)
		addFallbackPixel(rim, 4, 4, 8, 6, Color3.fromRGB(78, 188, 58), 14)
		addFallbackPixel(rim, 12, 10, 7, 7, Color3.fromRGB(64, 166, 46), 14)
		addFallbackPixel(rim, 7, 1, 8, 3, Color3.fromRGB(220, 232, 248), 14)
	elseif name == "Friends" then
		-- Overlapping Steve + Alex heads fallback
		local steve = Instance.new("Frame")
		steve.Position = UDim2.fromOffset(2, 3)
		steve.Size = UDim2.fromOffset(12, 12)
		steve.BackgroundColor3 = Color3.fromRGB(168, 118, 84)
		steve.BorderSizePixel = 0
		steve.ZIndex = 13
		steve.Parent = holder
		addStroke(steve, Color3.fromRGB(24, 24, 24), 1)
		addFallbackPixel(steve, 0, 0, 12, 4, Color3.fromRGB(62, 42, 28), 14)
		addFallbackPixel(steve, 2, 5, 2, 2, Color3.fromRGB(70, 62, 175), 14)
		addFallbackPixel(steve, 8, 5, 2, 2, Color3.fromRGB(70, 62, 175), 14)

		local alex = Instance.new("Frame")
		alex.Position = UDim2.fromOffset(11, 10)
		alex.Size = UDim2.fromOffset(12, 12)
		alex.BackgroundColor3 = Color3.fromRGB(244, 198, 168)
		alex.BorderSizePixel = 0
		alex.ZIndex = 15
		alex.Parent = holder
		addStroke(alex, Color3.fromRGB(24, 24, 24), 1)
		addFallbackPixel(alex, 0, 0, 12, 4, Color3.fromRGB(226, 134, 46), 16)
		addFallbackPixel(alex, 2, 5, 2, 2, Color3.fromRGB(56, 138, 58), 16)
		addFallbackPixel(alex, 8, 5, 2, 2, Color3.fromRGB(56, 138, 58), 16)
	else
		-- Server tower + 2 LAN nodes fallback
		local srv = Instance.new("Frame")
		srv.Position = UDim2.fromOffset(2, 3)
		srv.Size = UDim2.fromOffset(8, 20)
		srv.BackgroundColor3 = Color3.fromRGB(78, 78, 84)
		srv.BorderSizePixel = 0
		srv.ZIndex = 13
		srv.Parent = holder
		addStroke(srv, Color3.fromRGB(24, 24, 24), 1)
		addFallbackPixel(srv, 2, 3, 4, 2, Color3.fromRGB(238, 238, 238), 14)
		addFallbackPixel(srv, 2, 6, 4, 2, Color3.fromRGB(238, 238, 238), 14)
		addFallbackPixel(srv, 2, 14, 3, 3, Color3.fromRGB(110, 235, 70), 14)
		addFallbackPixel(holder, 10, 12, 3, 2, Color3.fromRGB(24, 24, 24), 13)
		addFallbackPixel(holder, 12, 7, 2, 12, Color3.fromRGB(24, 24, 24), 13)
		addFallbackPixel(holder, 12, 7, 3, 2, Color3.fromRGB(24, 24, 24), 13)
		addFallbackPixel(holder, 12, 17, 3, 2, Color3.fromRGB(24, 24, 24), 13)
		for _, sy in { 4, 14 } do
			local mon = Instance.new("Frame")
			mon.Position = UDim2.fromOffset(15, sy)
			mon.Size = UDim2.fromOffset(10, 8)
			mon.BackgroundColor3 = Color3.fromRGB(108, 172, 240)
			mon.BorderSizePixel = 0
			mon.ZIndex = 14
			mon.Parent = holder
			addStroke(mon, Color3.fromRGB(24, 24, 24), 1)
			addFallbackPixel(mon, 0, 5, 10, 3, Color3.fromRGB(76, 160, 56), 15)
		end
	end
end

local function makeTopTab(name: TabName, xPos: number, width: number): (TextButton, TextLabel, TextLabel)
	local tab = Instance.new("TextButton")
	tab.Position = UDim2.fromOffset(xPos, 0)
	tab.Size = UDim2.fromOffset(width, 44)
	tab.AutoButtonColor = false
	tab.Text = ""
	tab.BorderSizePixel = 0
	tab.BackgroundColor3 = C_TAB_INACTIVE
	tab.ZIndex = 12
	tab.Parent = tabStrip
	addStroke(tab, C_BLACK, 2)

	local iconImg = Instance.new("ImageLabel")
	iconImg.Position = UDim2.fromOffset(10, 9)
	iconImg.Size = UDim2.fromOffset(26, 26)
	iconImg.BackgroundTransparency = 1
	iconImg.BorderSizePixel = 0
	iconImg.ZIndex = 13
	iconImg.Parent = tab
	if not McTexturePack.applyGuiSprite(iconImg, TAB_SPRITES[name]) then
		iconImg:Destroy()
		buildTabFallbackIcon(tab, name)
	end

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(42, 4)
	title.Size = UDim2.fromOffset(width - 50, 20)
	title.BackgroundTransparency = 1
	title.Font = FONT_PIXEL
	title.Text = name
	title.TextSize = 17
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = C_WHITE
	title.ZIndex = 13
	title.Parent = tab

	local countLbl = Instance.new("TextLabel")
	countLbl.Position = UDim2.fromOffset(42, 22)
	countLbl.Size = UDim2.fromOffset(width - 50, 18)
	countLbl.BackgroundTransparency = 1
	countLbl.Font = FONT_PIXEL
	countLbl.Text = "0"
	countLbl.TextSize = 14
	countLbl.TextXAlignment = Enum.TextXAlignment.Left
	countLbl.TextColor3 = Color3.fromRGB(220, 220, 220)
	countLbl.ZIndex = 13
	countLbl.Parent = tab

	return tab, title, countLbl
end

local tabWorldsBtn, tabWorldsTitle, tabWorldsCount = makeTopTab("Worlds", 0, 204)
local tabFriendsBtn, tabFriendsTitle, tabFriendsCount = makeTopTab("Friends", 206, 204)
local tabMultiBtn, tabMultiTitle, tabMultiCount = makeTopTab("Multiplayers", 412, 240)

local closeWmBtn = makeMcButton(tabStrip, "X", UDim2.fromOffset(654, 0), UDim2.fromOffset(66, 44), "Dark", 20)
closeWmBtn.ZIndex = 13

-- Inner body area
local wmBody = Instance.new("Frame")
wmBody.Position = UDim2.fromOffset(14, 14)
wmBody.Size = UDim2.new(1, -28, 1, -28)
wmBody.BackgroundTransparency = 1
wmBody.ZIndex = 12
wmBody.Parent = wmPanel

-- Full-width Create New button (Worlds tab) - matches mockup 2 clean layout
local createNewBtn, _createNewBtnLbl = makeMcButton(wmBody, "Create New", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 48), "Light", 22)
createNewBtn.ZIndex = 13

-- Sub-toolbar row for Friends & Multiplayers (search + random shuffle)
local multiSearchRow = Instance.new("Frame")
multiSearchRow.Position = UDim2.fromOffset(0, 0)
multiSearchRow.Size = UDim2.new(1, 0, 0, 44)
multiSearchRow.BackgroundTransparency = 1
multiSearchRow.Visible = false
multiSearchRow.ZIndex = 13
multiSearchRow.Parent = wmBody

local multiSearchBox = Instance.new("TextBox")
multiSearchBox.Position = UDim2.fromOffset(0, 2)
multiSearchBox.Size = UDim2.new(1, -238, 0, 40)
multiSearchBox.BackgroundColor3 = Color3.fromRGB(26, 26, 26)
multiSearchBox.BorderSizePixel = 0
multiSearchBox.Font = FONT_PIXEL
multiSearchBox.PlaceholderText = "Cari nama world (termasuk offline/teman)..."
multiSearchBox.PlaceholderColor3 = Color3.fromRGB(130, 130, 130)
multiSearchBox.Text = ""
multiSearchBox.TextColor3 = C_WHITE
multiSearchBox.TextSize = 16
multiSearchBox.TextXAlignment = Enum.TextXAlignment.Left
multiSearchBox.ClearTextOnFocus = false
multiSearchBox.ZIndex = 14
multiSearchBox.Parent = multiSearchRow
addStroke(multiSearchBox, C_BLACK, 2)
local searchPad = Instance.new("UIPadding")
searchPad.PaddingLeft = UDim.new(0, 10)
searchPad.Parent = multiSearchBox

local multiSearchBtn = makeMcButton(multiSearchRow, "Search", UDim2.new(1, -228, 0, 2), UDim2.fromOffset(98, 40), "Dark", 16)
multiSearchBtn.ZIndex = 14
local multiShuffleBtn = makeMcButton(multiSearchRow, "Random World", UDim2.new(1, -122, 0, 2), UDim2.fromOffset(122, 40), "Green", 15)
multiShuffleBtn.ZIndex = 14

local sectionLabel = Instance.new("TextLabel")
sectionLabel.Position = UDim2.fromOffset(2, 56)
sectionLabel.Size = UDim2.fromOffset(360, 24)
sectionLabel.BackgroundTransparency = 1
sectionLabel.Font = FONT_PIXEL
sectionLabel.Text = "Worlds"
sectionLabel.TextColor3 = Color3.fromRGB(48, 48, 48)
sectionLabel.TextSize = 18
sectionLabel.TextXAlignment = Enum.TextXAlignment.Left
sectionLabel.ZIndex = 13
sectionLabel.Parent = wmBody

local costHintLbl = Instance.new("TextLabel")
costHintLbl.AnchorPoint = Vector2.new(1, 0)
costHintLbl.Position = UDim2.new(1, -2, 0, 56)
costHintLbl.Size = UDim2.fromOffset(300, 24)
costHintLbl.BackgroundTransparency = 1
costHintLbl.Font = FONT_PIXEL
costHintLbl.Text = "1st Skyblock World: FREE!"
costHintLbl.TextColor3 = Color3.fromRGB(34, 108, 22)
costHintLbl.TextSize = 15
costHintLbl.TextXAlignment = Enum.TextXAlignment.Right
costHintLbl.ZIndex = 13
costHintLbl.Parent = wmBody

local worldScroll = Instance.new("ScrollingFrame")
worldScroll.Position = UDim2.fromOffset(0, 84)
worldScroll.Size = UDim2.new(1, 0, 1, -84)
worldScroll.BackgroundColor3 = C_LIST_BG
worldScroll.BorderSizePixel = 0
worldScroll.ScrollBarThickness = 8
worldScroll.ScrollBarImageColor3 = Color3.fromRGB(160, 160, 160)
worldScroll.CanvasSize = UDim2.fromOffset(0, 0)
worldScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
worldScroll.ZIndex = 13
worldScroll.Parent = wmBody
addStroke(worldScroll, Color3.fromRGB(40, 40, 40), 2)

local worldListLayout = Instance.new("UIListLayout")
worldListLayout.Padding = UDim.new(0, 8)
worldListLayout.SortOrder = Enum.SortOrder.LayoutOrder
worldListLayout.Parent = worldScroll
ResponsiveUI.enableTouchScroll(worldScroll, nil, function()
	return modalOpen == "None"
end)

local worldScrollPad = Instance.new("UIPadding")
worldScrollPad.PaddingTop = UDim.new(0, 8)
worldScrollPad.PaddingBottom = UDim.new(0, 8)
worldScrollPad.PaddingLeft = UDim.new(0, 8)
worldScrollPad.PaddingRight = UDim.new(0, 8)
worldScrollPad.Parent = worldScroll

local emptyListLbl = Instance.new("TextLabel")
emptyListLbl.Position = UDim2.fromOffset(12, 110)
emptyListLbl.Size = UDim2.new(1, -24, 0, 60)
emptyListLbl.BackgroundTransparency = 1
emptyListLbl.Font = FONT_PIXEL
emptyListLbl.TextWrapped = true
emptyListLbl.Text = ""
emptyListLbl.TextColor3 = Color3.fromRGB(185, 185, 185)
emptyListLbl.TextSize = 16
emptyListLbl.ZIndex = 16
emptyListLbl.Visible = false
emptyListLbl.Parent = wmBody

--------------------------------------------------------------------------------
-- 3. MODALS (Create New World / Coins Top-Up / Options / Pause)
--------------------------------------------------------------------------------
local modalOverlay = Instance.new("Frame")
modalOverlay.Size = UDim2.fromScale(1, 1)
modalOverlay.BackgroundColor3 = C_BLACK
modalOverlay.BackgroundTransparency = 0.45
modalOverlay.BorderSizePixel = 0
modalOverlay.ZIndex = 50
modalOverlay.Visible = false
modalOverlay.Parent = gui

local popupModalGate = Instance.new("TextButton")
popupModalGate.Name = "PopupModalGate"
popupModalGate.Size = UDim2.fromScale(1, 1)
popupModalGate.BackgroundTransparency = 1
popupModalGate.AutoButtonColor = false
popupModalGate.Selectable = false
popupModalGate.Text = ""
popupModalGate.Modal = false
popupModalGate.ZIndex = 0
popupModalGate.Parent = modalOverlay

-- 3A. Create New World Modal
local createMaxPlayers = WorldSystemTypes.DEFAULT_MAX_PLAYERS
local createIsOpen = true
local createVisitorDefault: WorldSystemTypes.WorldRole = "visitor"

local createModal = Instance.new("Frame")
createModal.AnchorPoint = Vector2.new(0.5, 0.5)
createModal.Position = UDim2.fromScale(0.5, 0.5)
createModal.Size = UDim2.fromOffset(470, 390)
createModal.ZIndex = 52
createModal.Visible = false
createModal.Parent = modalOverlay
makeBevel(createModal, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)

local cmTitle = Instance.new("TextLabel")
cmTitle.Position = UDim2.fromOffset(18, 12)
cmTitle.Size = UDim2.new(1, -36, 0, 28)
cmTitle.BackgroundTransparency = 1
cmTitle.Font = FONT_PIXEL
cmTitle.Text = "Create New Skyblock World"
cmTitle.TextColor3 = Color3.fromRGB(36, 36, 36)
cmTitle.TextSize = 20
cmTitle.TextXAlignment = Enum.TextXAlignment.Left
cmTitle.ZIndex = 54
cmTitle.Parent = createModal

local namePrompt = Instance.new("TextLabel")
namePrompt.Position = UDim2.fromOffset(18, 46)
namePrompt.Size = UDim2.new(1, -36, 0, 20)
namePrompt.BackgroundTransparency = 1
namePrompt.Font = FONT_PIXEL
namePrompt.Text = "World Name (Globally Unique):"
namePrompt.TextColor3 = Color3.fromRGB(55, 55, 55)
namePrompt.TextSize = 15
namePrompt.TextXAlignment = Enum.TextXAlignment.Left
namePrompt.ZIndex = 54
namePrompt.Parent = createModal

local worldNameInput = Instance.new("TextBox")
worldNameInput.Position = UDim2.fromOffset(18, 68)
worldNameInput.Size = UDim2.new(1, -36, 0, 38)
worldNameInput.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
worldNameInput.BorderSizePixel = 0
worldNameInput.Font = FONT_PIXEL
worldNameInput.PlaceholderText = "e.g. SKY_ISLAND_ONE"
worldNameInput.PlaceholderColor3 = Color3.fromRGB(120, 120, 120)
worldNameInput.Text = ""
worldNameInput.TextColor3 = C_WHITE
worldNameInput.TextSize = 18
worldNameInput.TextXAlignment = Enum.TextXAlignment.Left
worldNameInput.ClearTextOnFocus = false
worldNameInput.ZIndex = 54
worldNameInput.Parent = createModal
addStroke(worldNameInput, C_BLACK, 2)
local wnPad = Instance.new("UIPadding")
wnPad.PaddingLeft = UDim.new(0, 10)
wnPad.Parent = worldNameInput

local nameStatusLbl = Instance.new("TextLabel")
nameStatusLbl.Position = UDim2.fromOffset(18, 110)
nameStatusLbl.Size = UDim2.new(1, -36, 0, 20)
nameStatusLbl.BackgroundTransparency = 1
nameStatusLbl.Font = FONT_PIXEL
nameStatusLbl.Text = nameStatusText
nameStatusLbl.TextColor3 = Color3.fromRGB(70, 70, 70)
nameStatusLbl.TextSize = 14
nameStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
nameStatusLbl.ZIndex = 54
nameStatusLbl.Parent = createModal

-- Private Server Initial Settings Row
local serverCfgCard = Instance.new("Frame")
serverCfgCard.Position = UDim2.fromOffset(18, 134)
serverCfgCard.Size = UDim2.new(1, -36, 0, 88)
serverCfgCard.BackgroundColor3 = Color3.fromRGB(54, 54, 54)
serverCfgCard.BorderSizePixel = 0
serverCfgCard.ZIndex = 54
serverCfgCard.Parent = createModal
addStroke(serverCfgCard, C_BLACK, 2)

local maxPLabel = makeShadowText(serverCfgCard, "Max Pemain (1-30):", 14, C_WHITE, Enum.TextXAlignment.Left)
maxPLabel.Position = UDim2.fromOffset(10, 8)
maxPLabel.Size = UDim2.fromOffset(170, 26)
maxPLabel.ZIndex = 55

local maxMinusBtn = makeMcButton(serverCfgCard, "-5", UDim2.fromOffset(184, 7), UDim2.fromOffset(38, 28), "Dark", 13)
maxMinusBtn.ZIndex = 55
local maxStepDownBtn = makeMcButton(serverCfgCard, "-", UDim2.fromOffset(226, 7), UDim2.fromOffset(32, 28), "Dark", 15)
maxStepDownBtn.ZIndex = 55
local maxValueLbl = makeShadowText(serverCfgCard, "30", 16, C_OK_GREEN, Enum.TextXAlignment.Center)
maxValueLbl.Position = UDim2.fromOffset(262, 7)
maxValueLbl.Size = UDim2.fromOffset(44, 28)
maxValueLbl.ZIndex = 55
local maxStepUpBtn = makeMcButton(serverCfgCard, "+", UDim2.fromOffset(310, 7), UDim2.fromOffset(32, 28), "Dark", 15)
maxStepUpBtn.ZIndex = 55
local maxPlusBtn = makeMcButton(serverCfgCard, "+5", UDim2.fromOffset(346, 7), UDim2.fromOffset(38, 28), "Dark", 13)
maxPlusBtn.ZIndex = 55

local openToggleBtn, openToggleLbl = makeMcButton(serverCfgCard, "Status: TERBUKA", UDim2.fromOffset(10, 46), UDim2.fromOffset(198, 32), "Green", 13)
openToggleBtn.ZIndex = 55
local defRoleToggleBtn, defRoleToggleLbl = makeMcButton(serverCfgCard, "Pengunjung: Lihat", UDim2.fromOffset(216, 46), UDim2.fromOffset(208, 32), "Dark", 13)
defRoleToggleBtn.ZIndex = 55

local function refreshCreateServerConfigUI()
	maxValueLbl.Text = tostring(createMaxPlayers)
	if createIsOpen then
		openToggleBtn.BackgroundColor3 = C_GREEN
		openToggleLbl.Text = "World: TERBUKA"
	else
		openToggleBtn.BackgroundColor3 = Color3.fromRGB(162, 52, 52)
		openToggleLbl.Text = "World: DITUTUP"
	end
	if createVisitorDefault == "member" then
		defRoleToggleBtn.BackgroundColor3 = Color3.fromRGB(58, 128, 72)
		defRoleToggleLbl.Text = "Default: Anggota"
	else
		defRoleToggleBtn.BackgroundColor3 = Color3.fromRGB(82, 82, 82)
		defRoleToggleLbl.Text = "Default: Pengunjung"
	end
end

local infoCard = Instance.new("Frame")
infoCard.Position = UDim2.fromOffset(18, 228)
infoCard.Size = UDim2.new(1, -36, 0, 82)
infoCard.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
infoCard.BorderSizePixel = 0
infoCard.ZIndex = 54
infoCard.Parent = createModal
addStroke(infoCard, C_BLACK, 2)

local formatInfoLbl = makeShadowText(infoCard, "Server: Dedicated Private Sub-Server", 14, C_WHITE, Enum.TextXAlignment.Left)
formatInfoLbl.Position = UDim2.fromOffset(12, 10)
formatInfoLbl.Size = UDim2.new(1, -24, 0, 22)
formatInfoLbl.ZIndex = 55

local priceInfoLbl = makeShadowText(infoCard, "Cost: FREE (1st World)", 16, C_OK_GREEN, Enum.TextXAlignment.Left)
priceInfoLbl.Position = UDim2.fromOffset(12, 42)
priceInfoLbl.Size = UDim2.new(1, -120, 0, 24)
priceInfoLbl.ZIndex = 55

local quickTopUpInCreateBtn = makeMcButton(infoCard, "+ Top-Up", UDim2.new(1, -98, 0, 38), UDim2.fromOffset(86, 30), "Green", 14)
quickTopUpInCreateBtn.ZIndex = 56
quickTopUpInCreateBtn.Visible = false

local submitCreateBtn, submitCreateLbl = makeMcButton(createModal, "Create World", UDim2.fromOffset(18, 328), UDim2.fromOffset(212, 44), "Green", 18)
submitCreateBtn.ZIndex = 54
local cancelCreateBtn = makeMcButton(createModal, "Cancel", UDim2.fromOffset(240, 328), UDim2.fromOffset(212, 44), "Dark", 18)
cancelCreateBtn.ZIndex = 54

-- 3B. Coins Top-Up Modal
local coinsModal = Instance.new("Frame")
coinsModal.AnchorPoint = Vector2.new(0.5, 0.5)
coinsModal.Position = UDim2.fromScale(0.5, 0.5)
coinsModal.Size = UDim2.fromOffset(520, 306)
coinsModal.ZIndex = 52
coinsModal.Visible = false
coinsModal.Parent = modalOverlay
makeBevel(coinsModal, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)

local cmHeader = Instance.new("TextLabel")
cmHeader.Position = UDim2.fromOffset(18, 12)
cmHeader.Size = UDim2.new(1, -90, 0, 28)
cmHeader.BackgroundTransparency = 1
cmHeader.Font = FONT_PIXEL
cmHeader.Text = "Top-Up Coins"
cmHeader.TextColor3 = Color3.fromRGB(36, 36, 36)
cmHeader.TextSize = 20
cmHeader.TextXAlignment = Enum.TextXAlignment.Left
cmHeader.ZIndex = 54
cmHeader.Parent = coinsModal

local closeCoinsBtn = makeMcButton(coinsModal, "X", UDim2.new(1, -46, 0, 10), UDim2.fromOffset(32, 30), "Dark", 16)
closeCoinsBtn.ZIndex = 54

local coinsNoteLbl = Instance.new("TextLabel")
coinsNoteLbl.Position = UDim2.fromOffset(18, 46)
coinsNoteLbl.Size = UDim2.new(1, -36, 0, 22)
coinsNoteLbl.BackgroundTransparency = 1
coinsNoteLbl.Font = FONT_PIXEL
coinsNoteLbl.Text = "Coins only mint via authenticated Robux Top-Up."
coinsNoteLbl.TextColor3 = Color3.fromRGB(50, 50, 50)
coinsNoteLbl.TextSize = 13
coinsNoteLbl.TextXAlignment = Enum.TextXAlignment.Left
coinsNoteLbl.ZIndex = 54
coinsNoteLbl.Parent = coinsModal

-- Top-Up packs area
local topUpArea = Instance.new("Frame")
topUpArea.Position = UDim2.fromOffset(18, 74)
topUpArea.Size = UDim2.new(1, -36, 1, -90)
topUpArea.BackgroundColor3 = C_LIST_BG
topUpArea.BorderSizePixel = 0
topUpArea.ZIndex = 53
topUpArea.Parent = coinsModal
addStroke(topUpArea, C_BLACK, 2)

local topUpLayout = Instance.new("UIListLayout")
topUpLayout.Padding = UDim.new(0, 8)
topUpLayout.Parent = topUpArea
local topUpPad = Instance.new("UIPadding")
topUpPad.PaddingTop = UDim.new(0, 10)
topUpPad.PaddingLeft = UDim.new(0, 10)
topUpPad.PaddingRight = UDim.new(0, 10)
topUpPad.Parent = topUpArea

local topUpBusyUntil = 0
local topUpSubLabelsByPackId: { [number]: TextLabel } = {}

local function formatPackRobuxSub(pack: WorldSystemTypes.CoinPack): string
	if pack.productId > 0 then
		return string.format("%d Robux", pack.robux)
	end
	return string.format("%d Robux (ProductId belum diatur)", pack.robux)
end

local function refreshTopUpPackRows()
	local packs = snapshot.coinPacks or WorldSystemTypes.COIN_PACKS
	for _, pack in packs do
		local lbl = topUpSubLabelsByPackId[pack.id]
		if lbl then
			lbl.Text = formatPackRobuxSub(pack)
		end
	end
end

for _, pack in WorldSystemTypes.COIN_PACKS do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 54)
	row.BackgroundColor3 = C_ROW_BG
	row.BorderSizePixel = 0
	row.ZIndex = 54
	row.Parent = topUpArea
	addStroke(row, Color3.fromRGB(80, 80, 80), 1)

	makeCoinBadge(row, UDim2.fromOffset(10, 14), 26).ZIndex = 55
	local title = makeShadowText(row, pack.label, 18, C_GOLD, Enum.TextXAlignment.Left)
	title.Position = UDim2.fromOffset(46, 4)
	title.Size = UDim2.fromOffset(210, 24)
	title.ZIndex = 55

	local sub = makeShadowText(row, formatPackRobuxSub(pack), 13, Color3.fromRGB(205, 205, 205), Enum.TextXAlignment.Left)
	sub.Position = UDim2.fromOffset(46, 28)
	sub.Size = UDim2.fromOffset(290, 20)
	sub.ZIndex = 55
	topUpSubLabelsByPackId[pack.id] = sub

	local buyBtn = makeMcButton(row, "Top-Up", UDim2.new(1, -110, 0, 10), UDim2.fromOffset(98, 34), "Green", 15)
	buyBtn.ZIndex = 55
	buyBtn.Activated:Connect(function()
		if os.clock() < topUpBusyUntil then
			return
		end
		topUpBusyUntil = os.clock() + 3
		WorldSystemAction:FireServer({ action = "TopUpCoins", packId = pack.id })
	end)
end

-- 3C. Options / Controls Modal
local infoModal = Instance.new("Frame")
infoModal.AnchorPoint = Vector2.new(0.5, 0.5)
infoModal.Position = UDim2.fromScale(0.5, 0.5)
infoModal.Size = UDim2.fromOffset(640, 430)
infoModal.ZIndex = 52
infoModal.Visible = false
infoModal.Parent = modalOverlay
makeBevel(infoModal, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)

local infoModalTitle = Instance.new("TextLabel")
infoModalTitle.Position = UDim2.fromOffset(18, 12)
infoModalTitle.Size = UDim2.new(1, -36, 0, 28)
infoModalTitle.BackgroundTransparency = 1
infoModalTitle.Font = FONT_PIXEL
infoModalTitle.Text = "Controls"
infoModalTitle.TextColor3 = Color3.fromRGB(36, 36, 36)
infoModalTitle.TextSize = 20
infoModalTitle.TextXAlignment = Enum.TextXAlignment.Left
infoModalTitle.ZIndex = 54
infoModalTitle.Parent = infoModal

local infoControlsHost = Instance.new("Frame")
infoControlsHost.Position = UDim2.fromOffset(14, 46)
infoControlsHost.Size = UDim2.new(1, -28, 1, -58)
infoControlsHost.BackgroundTransparency = 1
infoControlsHost.ZIndex = 53
infoControlsHost.Parent = infoModal

local controlsModalCtrl = ControlsMenu.mount(infoControlsHost, {
	baseZIndex = 54,
	onPageChanged = function(_page, title)
		infoModalTitle.Text = title
	end,
	onClose = function()
		modalOpen = "None"
		syncVisibility()
	end,
})

-- 3D. Admin Confirm Delete World Modal
local deleteModal = Instance.new("Frame")
deleteModal.AnchorPoint = Vector2.new(0.5, 0.5)
deleteModal.Position = UDim2.fromScale(0.5, 0.5)
deleteModal.Size = UDim2.fromOffset(440, 240)
deleteModal.ZIndex = 52
deleteModal.Visible = false
deleteModal.Parent = modalOverlay
makeBevel(deleteModal, C_PANEL, C_PANEL_HI, C_PANEL_LO, C_BLACK)

local deleteModalTitle = Instance.new("TextLabel")
deleteModalTitle.Position = UDim2.fromOffset(18, 12)
deleteModalTitle.Size = UDim2.new(1, -36, 0, 28)
deleteModalTitle.BackgroundTransparency = 1
deleteModalTitle.Font = FONT_PIXEL
deleteModalTitle.Text = "Delete World (Admin)"
deleteModalTitle.TextColor3 = Color3.fromRGB(145, 24, 24)
deleteModalTitle.TextSize = 20
deleteModalTitle.TextXAlignment = Enum.TextXAlignment.Left
deleteModalTitle.ZIndex = 54
deleteModalTitle.Parent = deleteModal

local deleteModalBody = Instance.new("TextLabel")
deleteModalBody.Position = UDim2.fromOffset(18, 48)
deleteModalBody.Size = UDim2.new(1, -36, 0, 118)
deleteModalBody.BackgroundTransparency = 1
deleteModalBody.Font = FONT_PIXEL
deleteModalBody.TextWrapped = true
deleteModalBody.Text = ""
deleteModalBody.TextColor3 = Color3.fromRGB(48, 48, 48)
deleteModalBody.TextSize = 15
deleteModalBody.TextXAlignment = Enum.TextXAlignment.Left
deleteModalBody.TextYAlignment = Enum.TextYAlignment.Top
deleteModalBody.ZIndex = 54
deleteModalBody.Parent = deleteModal

local confirmDeleteBtn = makeMcButton(deleteModal, "Delete", UDim2.fromOffset(18, 182), UDim2.fromOffset(196, 42), "Red", 18)
confirmDeleteBtn.ZIndex = 54
local cancelDeleteBtn = makeMcButton(deleteModal, "Cancel", UDim2.fromOffset(226, 182), UDim2.fromOffset(196, 42), "Dark", 18)
cancelDeleteBtn.ZIndex = 54

--------------------------------------------------------------------------------
-- RENDER / SYNC FUNCTIONS
--------------------------------------------------------------------------------
local function formatUnixDate(ts: number): string
	local dt = os.date("*t", ts)
	if type(dt) == "table" then
		local yy = string.format("%02d", dt.year % 100)
		return string.format("%02d/%02d/%s", dt.month, dt.day, yy)
	end
	return "11/13/26"
end

local function refreshWorldList()
	for _, child in worldScroll:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local ci = snapshot.clusterInfo
	local clusterLabel = if ci
		then string.format("%d Sub-Server · %d Online", math.max(1, ci.totalSubServers), math.max(0, ci.totalPlayers))
		else ""

	local isAdmin = isAdminUser()
	local rows: { WorldSystemTypes.WorldSummary } = {}
	if activeTab == "Worlds" then
		rows = snapshot.myWorlds
		createNewBtn.Visible = true
		multiSearchRow.Visible = false
		sectionLabel.Text = if clusterLabel ~= "" then ("Worlds (" .. clusterLabel .. ")") else "Worlds"
		costHintLbl.Visible = true
		_createNewBtnLbl.Text = if isAdmin then "+ Create New (Admin Free)" else "Create New"
		if isAdmin then
			costHintLbl.Text = "Admin: Free Unlimited & Delete"
			costHintLbl.TextColor3 = Color3.fromRGB(28, 112, 22)
		elseif snapshot.freeWorldAvailable then
			costHintLbl.Text = "1st World: FREE!"
			costHintLbl.TextColor3 = Color3.fromRGB(28, 112, 22)
		else
			costHintLbl.Text = string.format("New World Cost: %d Coins", snapshot.createWorldCost)
			costHintLbl.TextColor3 = Color3.fromRGB(115, 76, 0)
		end
	elseif activeTab == "Friends" then
		rows = snapshot.friendsWorlds
		createNewBtn.Visible = false
		multiSearchRow.Visible = false
		sectionLabel.Text = "Friends' Worlds"
		costHintLbl.Visible = true
		if isAdmin then
			costHintLbl.Text = "Admin · " .. clusterLabel
			costHintLbl.TextColor3 = Color3.fromRGB(150, 32, 32)
		else
			costHintLbl.Text = clusterLabel
			costHintLbl.TextColor3 = Color3.fromRGB(28, 112, 22)
		end
	else
		rows = multiplayerDisplayList
		createNewBtn.Visible = false
		multiSearchRow.Visible = true
		local hasQuery = string.gsub(multiSearchBox.Text, "%s+", "") ~= ""
		sectionLabel.Text = if hasQuery then "Hasil Pencarian World" else "Multiplayer (Random 10 Online)"
		costHintLbl.Visible = true
		if isAdmin then
			costHintLbl.Text = "Admin · " .. clusterLabel
			costHintLbl.TextColor3 = Color3.fromRGB(150, 32, 32)
		else
			costHintLbl.Text = clusterLabel
			costHintLbl.TextColor3 = Color3.fromRGB(28, 112, 22)
		end
	end

	if #rows == 0 then
		emptyListLbl.Visible = true
		if os.clock() < listLoadingUntil then
			emptyListLbl.Text = "Loading worlds...\n" .. ResponsiveUI.getLoadingDotsText()
		elseif activeTab == "Worlds" then
			emptyListLbl.Text = if isAdmin
				then "No Skyblock worlds yet.\nClick '+ Create New (Admin Free)' above to add one."
				else "You have no Skyblock worlds yet.\nClick 'Create New' above (your 1st world is FREE!)."
		elseif activeTab == "Friends" then
			emptyListLbl.Text = "Belum ada teman yang online di dalam world.\nCari world teman pakai nama world di tab Multiplayers!"
		else
			emptyListLbl.Text = "Tidak ada server multiplayer cocok.\nKetik nama world di atas untuk mencari world offline/teman!"
		end
		return
	end
	emptyListLbl.Visible = false

	for idx, w in rows do
		local row = Instance.new("Frame")
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, 0, 0, 68)
		row.BackgroundColor3 = C_ROW_BG
		row.BorderSizePixel = 0
		row.ZIndex = 14
		row.Parent = worldScroll
		addStroke(row, Color3.fromRGB(85, 85, 85), 1)

		local joinBtn = Instance.new("TextButton")
		joinBtn.Size = if isAdmin then UDim2.new(1, -88, 1, 0) else UDim2.fromScale(1, 1)
		joinBtn.AutoButtonColor = false
		joinBtn.BackgroundTransparency = 1
		joinBtn.BorderSizePixel = 0
		joinBtn.Text = ""
		joinBtn.ZIndex = 16
		joinBtn.Parent = row

		joinBtn.MouseEnter:Connect(function()
			row.BackgroundColor3 = C_ROW_HOVER
		end)
		joinBtn.MouseLeave:Connect(function()
			row.BackgroundColor3 = C_ROW_BG
		end)

		local seedHash = string.byte(w.worldId, 1) or idx
		createWorldThumbnail(row, UDim2.fromOffset(92, 52), UDim2.fromOffset(8, 8), seedHash)

		local textRightReserve = if isAdmin then -340 else -240
		local metaRightOffset = if isAdmin then -94 else -14

		local titleLbl = makeShadowText(row, w.name, 19, C_WHITE, Enum.TextXAlignment.Left)
		titleLbl.Position = UDim2.fromOffset(112, 8)
		titleLbl.Size = UDim2.new(1, textRightReserve, 0, 24)
		titleLbl.ZIndex = 15

		local maxCap = WorldSystemTypes.clampMaxPlayers(w.maxPlayers)
		local isWorldOpen = (w.isOpen ~= false)
		local defRoleText = if w.visitorDefaultRole == "member" then "Anggota" else "Pengunjung"
		local subStr = if activeTab == "Worlds"
			then string.format("Private Sub-Server · Default: %s", defRoleText)
			else string.format("by %s · Default: %s", w.ownerName, defRoleText)
		local subLbl = makeShadowText(row, subStr, 14, Color3.fromRGB(186, 186, 186), Enum.TextXAlignment.Left)
		subLbl.Position = UDim2.fromOffset(112, 36)
		subLbl.Size = UDim2.new(1, textRightReserve, 0, 22)
		subLbl.ZIndex = 15

		local statusStr: string
		local statusColor: Color3
		if not isWorldOpen then
			statusStr = string.format("DITUTUP · %d/%d", w.playerCount, maxCap)
			statusColor = C_RED
		elseif w.playerCount >= maxCap then
			statusStr = string.format("PENUH · %d/%d", w.playerCount, maxCap)
			statusColor = C_GOLD
		elseif w.playerCount > 0 then
			statusStr = string.format("TERBUKA · %d/%d", w.playerCount, maxCap)
			statusColor = C_OK_GREEN
		else
			statusStr = string.format("TERBUKA · 0/%d", maxCap)
			statusColor = Color3.fromRGB(205, 205, 205)
		end

		local dateLbl = makeShadowText(row, statusStr, 14, statusColor, Enum.TextXAlignment.Right)
		dateLbl.AnchorPoint = Vector2.new(1, 0)
		dateLbl.Position = UDim2.new(1, metaRightOffset, 0, 10)
		dateLbl.Size = UDim2.fromOffset(145, 22)
		dateLbl.ZIndex = 15

		local metaRight = string.format("%s · %.2fMB", formatUnixDate(w.updatedAt), w.sizeMB)
		local sizeLbl = makeShadowText(row, metaRight, 13, Color3.fromRGB(180, 180, 180), Enum.TextXAlignment.Right)
		sizeLbl.AnchorPoint = Vector2.new(1, 0)
		sizeLbl.Position = UDim2.new(1, metaRightOffset, 0, 36)
		sizeLbl.Size = UDim2.fromOffset(145, 22)
		sizeLbl.ZIndex = 15

		joinBtn.Activated:Connect(function()
			if ResponsiveUI.wasRecentlyDragged(worldScroll) then return end
			LoadingState.begin("world_load", {
				mode = "chunks",
				title = "Menghubungkan ke Private Sub-Server...",
				subtitle = w.name,
				percentage = 6,
				minDuration = 0.65,
				timeout = 30,
			})
			WorldSystemAction:FireServer({ action = "JoinWorld", worldId = w.worldId })
		end)

		if isAdmin then
			local deleteBtn = makeMcButton(row, "Delete", UDim2.new(1, -84, 0.5, -16), UDim2.fromOffset(74, 32), "Red", 14)
			deleteBtn.ZIndex = 18
			deleteBtn.Activated:Connect(function()
				if ResponsiveUI.wasRecentlyDragged(worldScroll) then return end
				pendingDeleteWorld = w
				modalOpen = "DeleteConfirm"
				syncVisibility()
			end)
		end
	end
end

local function updateTabsVisual()
	tabWorldsCount.Text = tostring(#snapshot.myWorlds)
	tabFriendsCount.Text = tostring(#snapshot.friendsWorlds)
	tabMultiCount.Text = tostring(#snapshot.multiplayerWorlds)

	local function styleTab(btn: TextButton, title: TextLabel, cnt: TextLabel, active: boolean)
		btn.BackgroundColor3 = if active then C_PANEL else C_TAB_INACTIVE
		title.TextColor3 = if active then Color3.fromRGB(48, 48, 48) else C_WHITE
		cnt.TextColor3 = if active then Color3.fromRGB(48, 48, 48) else Color3.fromRGB(220, 220, 220)
	end
	styleTab(tabWorldsBtn, tabWorldsTitle, tabWorldsCount, activeTab == "Worlds")
	styleTab(tabFriendsBtn, tabFriendsTitle, tabFriendsCount, activeTab == "Friends")
	styleTab(tabMultiBtn, tabMultiTitle, tabMultiCount, activeTab == "Multiplayers")
	refreshWorldList()
end

local function refreshCreateModalPrice()
	if isAdminUser() then
		priceInfoLbl.Text = "Cost: FREE (Admin Unlimited)"
		priceInfoLbl.TextColor3 = C_OK_GREEN
		quickTopUpInCreateBtn.Visible = false
	elseif snapshot.freeWorldAvailable then
		priceInfoLbl.Text = "Cost: FREE (1st World Starter Gift)"
		priceInfoLbl.TextColor3 = C_OK_GREEN
		quickTopUpInCreateBtn.Visible = false
	else
		local cost = snapshot.createWorldCost
		priceInfoLbl.Text = string.format("Cost: %d Coins (You have %d)", cost, snapshot.coins)
		if snapshot.coins >= cost then
			priceInfoLbl.TextColor3 = C_GOLD
			quickTopUpInCreateBtn.Visible = false
		else
			priceInfoLbl.TextColor3 = C_RED
			quickTopUpInCreateBtn.Visible = true
		end
	end

	local canAfford = isAdminUser() or snapshot.freeWorldAvailable or snapshot.coins >= snapshot.createWorldCost
	local canSubmit = nameAvailable and canAfford
	submitCreateBtn.BackgroundColor3 = if canSubmit then C_GREEN else Color3.fromRGB(90, 90, 90)
	submitCreateLbl.TextColor3 = if canSubmit then C_WHITE else Color3.fromRGB(165, 165, 165)
end

syncVisibility = function()
	local inPlaying = LocalPlayer:GetAttribute("GameMode") == "Playing"
	if inPlaying and currentScreen == "Main" and modalOpen == "None" then
		currentScreen = "Playing"
	elseif not inPlaying and currentScreen == "Playing" then
		currentScreen = "Main"
	end

	local showFrontScreen = currentScreen ~= "Playing"
	menuBackdropScrim.Visible = showFrontScreen
	menuBackdropScrim.Active = showFrontScreen
	frontModalGate.Modal = showFrontScreen
	mainMenuFrame.Visible = currentScreen == "Main"
	worldMenuContainer.Visible = currentScreen == "WorldMenu"
	inGameMenuBtn.Visible = inPlaying and showFrontScreen == false

	local worldNameAttr = tostring(LocalPlayer:GetAttribute("ActiveWorldName") or "")
	if ResponsiveUI.isTouchEnabled() then
		inGameWorldLbl.Text = "Pause"
	elseif worldNameAttr ~= "" then
		inGameWorldLbl.Text = string.sub(worldNameAttr, 1, 10) .. " [M]"
	else
		inGameWorldLbl.Text = string.format("Menu [%s]", ClientSettings.getBindLabel("worldMenu"))
	end

	modalOverlay.Visible = modalOpen ~= "None"
	modalOverlay.Active = modalOpen ~= "None"
	popupModalGate.Modal = modalOpen ~= "None"
	createModal.Visible = modalOpen == "Create"
	coinsModal.Visible = modalOpen == "Coins"
	infoModal.Visible = modalOpen == "Options"
	deleteModal.Visible = modalOpen == "DeleteConfirm"

	if modalOpen ~= "Options" then
		controlsModalCtrl.cancelCapture()
	end

	if modalOpen == "Create" then
		refreshCreateModalPrice()
	elseif modalOpen == "DeleteConfirm" and pendingDeleteWorld then
		deleteModalBody.Text = string.format(
			"Delete '%s' permanently?\nOwner: %s\n\nAll saved blocks and its name reservation will be erased. This cannot be undone.",
			pendingDeleteWorld.name,
			pendingDeleteWorld.ownerName
		)
	end

	coinsBalanceLbl.Text = tostring(snapshot.coins)

	local menuActive = showFrontScreen or modalOpen ~= "None"
	if menuActive then
		InventoryState.setPauseMenuOpen(false)
	end
	InventoryState.setFrontMenuOpen(menuActive)
end

local logoScale = Instance.new("UIScale")
logoScale.Parent = logoHolder
local menuStackScale = Instance.new("UIScale")
menuStackScale.Parent = menuStack
local wmScale = Instance.new("UIScale")
wmScale.Parent = wmPanel
local createModalScale = Instance.new("UIScale")
createModalScale.Parent = createModal
local coinsModalScale = Instance.new("UIScale")
coinsModalScale.Parent = coinsModal
local infoModalScale = Instance.new("UIScale")
infoModalScale.Parent = infoModal
local deleteModalScale = Instance.new("UIScale")
deleteModalScale.Parent = deleteModal

local function updateResponsiveLayout(vpX: number, vpY: number, topSafe: number)
	local compact = vpX < 920 or vpY < 520 or ResponsiveUI.isTouchEnabled()
	if ResponsiveUI.isTouchEnabled() then
		inGameMenuBtn.Size = UDim2.fromOffset(82, 32)
		inGameMenuBtn.Position = UDim2.new(1, -134, 0, 0)
	else
		inGameMenuBtn.Size = UDim2.fromOffset(112, 32)
		inGameMenuBtn.Position = UDim2.new(1, -136, 0, 0)
	end
	local menuBtnW = if ResponsiveUI.isTouchEnabled() then 216 else 248
	local neededTopW = if inGameMenuBtn.Visible then menuBtnW else 128
	local topY, topRightPad, sTop = ResponsiveUI.getTopRightHudLayout(vpX, vpY, topSafe, neededTopW, 32, compact)
	topHudScale.Scale = sTop
	topHudHolder.Position = UDim2.new(1, -topRightPad, 0, topY)

	local topHudBottom = topY + math.ceil(32 * sTop) + 6
	local topClear = math.max(topHudBottom, math.min(topSafe + 4, 48))

	-- Main menu stage: compact top-right Coins pill leaves wide space for BLOXCRAFT logo
	local footerClear = if vpX < 560 then 22 else 28
	local topPillClearX = math.ceil(128 * sTop) + topRightPad + 14
	local mainTopSide = math.max(if compact then topHudBottom else (topSafe + 6), 20)
	local availSideH = math.max(180, vpY - mainTopSide - footerClear)
	local maxSideW = vpX - topPillClearX * 2
	local sLogoSide = if maxSideW >= 440 then math.min(maxSideW / 680, availSideH / 315) else 0

	local availBelowH = math.max(180, vpY - topHudBottom - footerClear)
	local sLogoBelow = math.min((vpX - 24) / 680, availBelowH / 315)

	local useSide = (sLogoSide >= 0.7) and (availSideH > availBelowH + 20) and (sLogoSide >= sLogoBelow * 0.88)
	local mainTop = if useSide then mainTopSide else topHudBottom
	local availMainH = if useSide then availSideH else availBelowH
	local sLogo = math.clamp(if useSide then sLogoSide else sLogoBelow, 0.45, 1.28)
	local sStack = math.clamp(math.min((vpX - 24) / 496, availMainH / 335), 0.52, 1.05)
	logoScale.Scale = sLogo
	menuStackScale.Scale = sStack

	local logoH = 150 * sLogo
	local stackH = 170 * sStack
	local gap = math.clamp((availMainH - logoH - stackH) * 0.24, 8, 34)
	local blockH = logoH + gap + stackH
	local blockTop = mainTop + math.max(4, (availMainH - blockH) * 0.30)
	logoHolder.Position = UDim2.new(0.5, 0, 0, math.round(blockTop))
	menuStack.Position = UDim2.new(0.5, 0, 0, math.round(blockTop + logoH + gap))

	footerRight.Visible = vpX >= 560
	footerLeft.TextSize = if vpX < 560 then 12 else 15
	footerLeft.Size = UDim2.fromOffset(math.min(320, vpX - 24), 22)

	-- World Menu panel (includes 44px top tabStrip above wmPanel top)
	local hideBumpers = vpX < 680
	leftBumper.Visible = not hideBumpers
	rightBumper.Visible = not hideBumpers
	local wmNeedW = if hideBumpers then 728 else 812
	local wmAvailH = math.max(160, vpY - topClear - 10)
	local sWm = math.clamp(math.min((vpX - 16) / wmNeedW, wmAvailH / 498), 0.36, 1.05)
	wmScale.Scale = sWm
	local wmCenterY = topClear + wmAvailH * 0.5 + 22 * sWm
	wmPanel.Position = UDim2.new(0.5, 0, 0, math.round(wmCenterY))

	-- Modals centered cleanly inside safe region below topHudHolder
	local modalCenterY = topClear + (vpY - topClear) * 0.5
	local function fitModal(modal: Frame, scale: UIScale, dw: number, dh: number)
		scale.Scale = ResponsiveUI.fitScale(vpX, vpY, topClear, dw, dh, 0.42, 1.05, 18, 16)
		modal.Position = UDim2.new(0.5, 0, 0, math.round(modalCenterY))
	end
	fitModal(createModal, createModalScale, 470, 390)
	fitModal(coinsModal, coinsModalScale, 520, 306)
	fitModal(infoModal, infoModalScale, 640, 430)
	fitModal(deleteModal, deleteModalScale, 440, 240)
end

local refreshResponsiveLayout = ResponsiveUI.watchViewport(updateResponsiveLayout)
syncVisibility = (function(baseFn)
	return function()
		baseFn()
		refreshResponsiveLayout()
	end
end)(syncVisibility)

--------------------------------------------------------------------------------
-- BUTTON HANDLERS & INPUT
--------------------------------------------------------------------------------
playBtn.Activated:Connect(function()
	currentScreen = "WorldMenu"
	activeTab = "Worlds"
	listLoadingUntil = os.clock() + 4
	LoadingState.begin("dir_fetch", {
		mode = "dots",
		title = "Memuat Data World & Sub-Server...",
		subtitle = "Sinkronisasi directory & cluster...",
		minDuration = 0.25,
		timeout = 8,
	})
	WorldSystemAction:FireServer({ action = "RequestState", forceRefresh = false })
	updateTabsVisual()
	syncVisibility()
end)

closeWmBtn.Activated:Connect(function()
	if LocalPlayer:GetAttribute("GameMode") == "Playing" then
		currentScreen = "Playing"
	else
		currentScreen = "Main"
	end
	syncVisibility()
end)

tabWorldsBtn.Activated:Connect(function()
	activeTab = "Worlds"
	updateTabsVisual()
end)

tabFriendsBtn.Activated:Connect(function()
	activeTab = "Friends"
	listLoadingUntil = os.clock() + 4
	WorldSystemAction:FireServer({ action = "RequestState", forceRefresh = false })
	updateTabsVisual()
end)

tabMultiBtn.Activated:Connect(function()
	activeTab = "Multiplayers"
	multiplayerDisplayList = snapshot.multiplayerWorlds
	listLoadingUntil = os.clock() + 4
	WorldSystemAction:FireServer({ action = "SearchMultiplayers", query = multiSearchBox.Text, shuffle = false })
	updateTabsVisual()
end)

multiSearchBtn.Activated:Connect(function()
	listLoadingUntil = os.clock() + 4
	updateTabsVisual()
	WorldSystemAction:FireServer({ action = "SearchMultiplayers", query = multiSearchBox.Text, shuffle = false })
end)

multiSearchBox.FocusLost:Connect(function(enterPressed)
	if enterPressed and activeTab == "Multiplayers" then
		listLoadingUntil = os.clock() + 4
		updateTabsVisual()
		WorldSystemAction:FireServer({ action = "SearchMultiplayers", query = multiSearchBox.Text, shuffle = false })
	end
end)

multiShuffleBtn.Activated:Connect(function()
	multiSearchBox.Text = ""
	listLoadingUntil = os.clock() + 4
	updateTabsVisual()
	WorldSystemAction:FireServer({ action = "SearchMultiplayers", query = "", shuffle = true })
end)

topUpShortcutBtn.Activated:Connect(function()
	InventoryState.setPauseMenuOpen(false)
	modalOpen = "Coins"
	syncVisibility()
end)

closeCoinsBtn.Activated:Connect(function()
	modalOpen = "None"
	syncVisibility()
end)

createNewBtn.Activated:Connect(function()
	worldNameInput.Text = ""
	nameAvailable = false
	nameStatusText = "Enter a unique world name"
	nameStatusLbl.Text = nameStatusText
	nameStatusLbl.TextColor3 = Color3.fromRGB(70, 70, 70)
	createMaxPlayers = WorldSystemTypes.DEFAULT_MAX_PLAYERS
	createIsOpen = true
	createVisitorDefault = "visitor"
	refreshCreateServerConfigUI()
	modalOpen = "Create"
	syncVisibility()
end)

maxMinusBtn.Activated:Connect(function()
	createMaxPlayers = WorldSystemTypes.clampMaxPlayers(createMaxPlayers - 5)
	refreshCreateServerConfigUI()
end)

maxStepDownBtn.Activated:Connect(function()
	createMaxPlayers = WorldSystemTypes.clampMaxPlayers(createMaxPlayers - 1)
	refreshCreateServerConfigUI()
end)

maxStepUpBtn.Activated:Connect(function()
	createMaxPlayers = WorldSystemTypes.clampMaxPlayers(createMaxPlayers + 1)
	refreshCreateServerConfigUI()
end)

maxPlusBtn.Activated:Connect(function()
	createMaxPlayers = WorldSystemTypes.clampMaxPlayers(createMaxPlayers + 5)
	refreshCreateServerConfigUI()
end)

openToggleBtn.Activated:Connect(function()
	createIsOpen = not createIsOpen
	refreshCreateServerConfigUI()
end)

defRoleToggleBtn.Activated:Connect(function()
	createVisitorDefault = if createVisitorDefault == "visitor" then "member" else "visitor"
	refreshCreateServerConfigUI()
end)

cancelCreateBtn.Activated:Connect(function()
	modalOpen = "None"
	syncVisibility()
end)

quickTopUpInCreateBtn.Activated:Connect(function()
	modalOpen = "Coins"
	syncVisibility()
end)

worldNameInput:GetPropertyChangedSignal("Text"):Connect(function()
	local txt = worldNameInput.Text
	local upper = string.upper(txt)
	if txt ~= upper then
		worldNameInput.Text = upper
		return
	end
	checkToken += 1
	local myToken = checkToken
	nameAvailable = false
	refreshCreateModalPrice()

	if string.gsub(txt, "%s+", "") == "" then
		checkingNameUntil = 0
		nameStatusLbl.Text = "Enter a unique world name"
		nameStatusLbl.TextColor3 = Color3.fromRGB(70, 70, 70)
		return
	end

	checkingNameUntil = os.clock() + 4
	nameStatusLbl.Text = "Checking availability " .. ResponsiveUI.getLoadingDotsText()
	nameStatusLbl.TextColor3 = Color3.fromRGB(80, 80, 110)

	task.delay(0.18, function()
		if checkToken ~= myToken then
			return
		end
		lastNameCheckQuery = upper
		WorldSystemAction:FireServer({ action = "CheckWorldName", name = upper })
	end)
end)

submitCreateBtn.Activated:Connect(function()
	local canAfford = isAdminUser() or snapshot.freeWorldAvailable or snapshot.coins >= snapshot.createWorldCost
	local canSubmit = nameAvailable and canAfford
	if not canSubmit then
		if not nameAvailable then
			showToast(nameStatusLbl.Text, C_RED)
		else
			showToast(string.format("Need %d Coins! Use Top-Up.", snapshot.createWorldCost), C_RED)
		end
		return
	end
	local worldName = string.upper(worldNameInput.Text)
	LoadingState.begin("world_load", {
		mode = "chunks",
		title = "Membuat Private Server World...",
		subtitle = worldName,
		percentage = 2,
		minDuration = 0.65,
		timeout = 30,
	})
	WorldSystemAction:FireServer({
		action = "CreateWorld",
		name = worldName,
		maxPlayers = createMaxPlayers,
		isOpen = createIsOpen,
		visitorDefaultRole = createVisitorDefault,
	})
end)

confirmDeleteBtn.Activated:Connect(function()
	local target = pendingDeleteWorld
	pendingDeleteWorld = nil
	modalOpen = "None"
	syncVisibility()
	if target and target.worldId ~= "" then
		LoadingState.begin("world_delete", {
			mode = "dots",
			title = "Deleting world...",
			subtitle = target.name,
			minDuration = 0.3,
			timeout = 10,
		})
		WorldSystemAction:FireServer({ action = "DeleteWorld", worldId = target.worldId })
	end
end)

cancelDeleteBtn.Activated:Connect(function()
	pendingDeleteWorld = nil
	modalOpen = "None"
	syncVisibility()
end)

optionsBtn.Activated:Connect(function()
	controlsModalCtrl.open("Controls")
	modalOpen = "Options"
	syncVisibility()
end)

globeBtn.Activated:Connect(function()
	showToast("Region: Global Multiplayer Skyblock", C_WHITE)
end)

accessBtn.Activated:Connect(function()
	showToast("Pixel UI Scale Active · Font: High Contrast", C_WHITE)
end)

quitBtn.Activated:Connect(function()
	showToast("Close Roblox window or Alt+F4 to quit", C_GOLD)
end)

ClientSettings.OnBindChanged:Connect(function()
	if inGameMenuBtn.Visible then
		inGameWorldLbl.Text = string.format("Menu [%s]", ClientSettings.getBindLabel("worldMenu"))
	end
end)

inGameMenuBtn.Activated:Connect(function()
	if currentScreen ~= "Playing" or modalOpen ~= "None" then
		modalOpen = "None"
		currentScreen = "Playing"
		syncVisibility()
	end
	InventoryState.requestPauseToggle()
end)

InventoryState.OnWorldMenuRequest:Connect(function()
	modalOpen = "None"
	currentScreen = "WorldMenu"
	WorldSystemAction:FireServer({ action = "RequestState", forceRefresh = false })
	updateTabsVisual()
	syncVisibility()
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if ClientSettings.isCapturingBind() or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
		return
	end
	if gp and input.UserInputType == Enum.UserInputType.MouseButton1 and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape and LocalPlayer:GetAttribute("GameMode") == "Playing" and (modalOpen ~= "None" or currentScreen ~= "Playing") then
		modalOpen = "None"
		currentScreen = "Playing"
		syncVisibility()
		return
	end
	if ClientSettings.matchesInput("worldMenu", input) and LocalPlayer:GetAttribute("GameMode") == "Playing" then
		if modalOpen ~= "None" or currentScreen ~= "Playing" then
			modalOpen = "None"
			currentScreen = "Playing"
			syncVisibility()
			return
		end
		InventoryState.requestPauseToggle()
	end
end)

--------------------------------------------------------------------------------
-- SERVER SYNC & MENU CAMERA PANORAMA
--------------------------------------------------------------------------------
WorldSystemSync.OnClientEvent:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.type == "LoadProgress" then
		local op = tostring(msg.op or "world_load")
		local mode = tostring(msg.mode or "chunks")
		if mode == "done" then
			LoadingState.finish(op)
		else
			local incomingPct = if type(msg.percentage) == "number" then msg.percentage else nil
			local activeEntry = LoadingState.getActive()
			if incomingPct ~= nil and activeEntry and activeEntry.id == op and activeEntry.mode == "chunks" and mode == "chunks" and activeEntry.percentage ~= nil then
				incomingPct = math.max(incomingPct, activeEntry.percentage :: number)
			end
			local patch = {
				mode = mode :: LoadingState.LoadingMode,
				title = if type(msg.title) == "string" then msg.title else nil,
				subtitle = if type(msg.subtitle) == "string" then msg.subtitle else nil,
				percentage = incomingPct,
				reason = if type(msg.reason) == "string" then msg.reason :: LoadingState.TransitionReason else nil,
			}
			if LoadingState.isActive(op) then
				LoadingState.update(op, patch)
			else
				LoadingState.begin(op, {
					mode = patch.mode,
					title = patch.title,
					subtitle = patch.subtitle,
					percentage = patch.percentage,
					reason = patch.reason,
					minDuration = 0.45,
					timeout = 25,
				})
			end
		end
	elseif msg.type == "Snapshot" and type(msg.snapshot) == "table" then
		LoadingState.finish("boot_snapshot")
		LoadingState.finish("dir_fetch")
		listLoadingUntil = 0
		snapshot = msg.snapshot
		if (string.gsub(multiSearchBox.Text, "%s+", "")) == "" then
			multiplayerDisplayList = snapshot.multiplayerWorlds
		end
		refreshTopUpPackRows()
		updateTabsVisual()
		refreshCreateModalPrice()
		syncVisibility()
	elseif msg.type == "NameCheckResult" then
		checkingNameUntil = 0
		if tostring(msg.query or "") == worldNameInput.Text or tostring(msg.query or "") == lastNameCheckQuery then
			nameAvailable = msg.available == true
			nameStatusLbl.Text = tostring(msg.message or "")
			nameStatusLbl.TextColor3 = if nameAvailable then Color3.fromRGB(28, 128, 28) else Color3.fromRGB(190, 32, 32)
			refreshCreateModalPrice()
		end
	elseif msg.type == "ActionResult" then
		local ok = msg.ok == true
		local text = tostring(msg.message or "")
		if msg.action == "TopUpCoins" and not ok then
			topUpBusyUntil = 0
		end
		if msg.action == "LeaveToMenu" then
			LoadingState.finish("world_leave", true)
		end
		if text ~= "" then
			showToast(text, if ok then C_OK_GREEN else C_RED)
		end
		if (msg.action == "CreateWorld" or msg.action == "JoinWorld") and ok then
			if msg.teleporting == true then
				modalOpen = "None"
				if LoadingState.isActive("world_load") then
					LoadingState.update("world_load", {
						mode = "chunks",
						title = "Memindahkan ke Private Sub-Server...",
						subtitle = text,
						percentage = 85,
					})
				end
				return
			end
			modalOpen = "None"
			currentScreen = "Playing"
			syncVisibility()
			-- Keep LoadingScreen up until LoadingUI confirms client terrain/spawn chunks replicated
			if LoadingState.isActive("world_load") then
				LoadingState.update("world_load", {
					mode = "terrain",
					title = "Loading terrain...",
					percentage = 100,
				})
			end
		elseif msg.action == "DeleteWorld" then
			LoadingState.finish("world_delete")
			if ok and type(msg.worldId) == "string" then
				for i = #multiplayerDisplayList, 1, -1 do
					if multiplayerDisplayList[i].worldId == msg.worldId then
						table.remove(multiplayerDisplayList, i)
					end
				end
				updateTabsVisual()
				syncVisibility()
			end
		elseif (msg.action == "CreateWorld" or msg.action == "JoinWorld") and not ok then
			LoadingState.finish("world_load", true)
			if msg.action == "CreateWorld" and text == "Already taken" then
				nameAvailable = false
				nameStatusLbl.Text = "Already taken"
				nameStatusLbl.TextColor3 = Color3.fromRGB(190, 32, 32)
				refreshCreateModalPrice()
			end
		end
	elseif msg.type == "MultiplayerResults" and type(msg.worlds) == "table" then
		listLoadingUntil = 0
		multiplayerDisplayList = msg.worlds
		if activeTab == "Multiplayers" then
			refreshWorldList()
		end
	end
end)

LocalPlayer:GetAttributeChangedSignal("GameMode"):Connect(function()
	local mode = LocalPlayer:GetAttribute("GameMode")
	if mode == "Playing" then
		currentScreen = "Playing"
	elseif currentScreen == "Playing" then
		currentScreen = "Main"
	end
	syncVisibility()
end)

LocalPlayer:GetAttributeChangedSignal("Coins"):Connect(function()
	local c = tonumber(LocalPlayer:GetAttribute("Coins"))
	if c then
		snapshot.coins = c
		coinsBalanceLbl.Text = tostring(c)
	end
end)

MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, _productId: number, isPurchased: boolean)
	if userId ~= LocalPlayer.UserId then
		return
	end
	topUpBusyUntil = 0
	if isPurchased then
		showToast("Memverifikasi struk Robux di server...", C_GOLD)
		WorldSystemAction:FireServer({ action = "RequestState" })
	end
end)

-- Menu panorama camera & animations
local camAngle = 0
local savedCameraRestored = true
RunService.RenderStepped:Connect(function(dt: number)
	-- Splash text pulse
	local pulse = 1 + math.sin(os.clock() * 4.5) * 0.05
	splashLbl.TextSize = math.floor(20 * pulse + 0.5)

	-- Inline Minecraft LoadingDotsText animations for async list / name fetches
	local now = os.clock()
	if emptyListLbl.Visible and now < listLoadingUntil then
		emptyListLbl.Text = "Loading worlds...\n" .. ResponsiveUI.getLoadingDotsText(now)
	end
	if createModal.Visible and now < checkingNameUntil then
		nameStatusLbl.Text = "Checking availability " .. ResponsiveUI.getLoadingDotsText(now)
	end

	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if LocalPlayer:GetAttribute("GameMode") ~= "Playing" then
		savedCameraRestored = false
		cam.CameraType = Enum.CameraType.Scriptable
		camAngle += dt * 0.14
		local center = Vector3.new(-592, 152, -592)
		local eye = center + Vector3.new(math.cos(camAngle) * 34, 10, math.sin(camAngle) * 34)
		cam.CFrame = CFrame.lookAt(eye, center)
	elseif not savedCameraRestored then
		savedCameraRestored = true
		cam.CameraType = Enum.CameraType.Custom
	end
end)

syncVisibility()
if not LoadingState.isActive("world_load") then
	LoadingState.begin("boot_snapshot", {
		mode = "progress",
		title = "Memuat Data World & Server...",
		subtitle = "Menghubungkan sub-server mesh...",
		progress = 0.3,
		minDuration = 0.25,
		timeout = 10,
	})
end
WorldSystemAction:FireServer({ action = "RequestState", forceRefresh = false })
