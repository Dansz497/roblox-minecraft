--!strict
-- Minecraft survival HUD. Port of net.minecraft.client.gui.Gui (1.21.1):
-- renderItemHotbar, renderExperienceBar/Level, renderPlayerHealth (armor, hearts, food, air),
-- renderCrosshair (+ attack indicator), renderSelectedItemName.
-- All coordinates are Minecraft GUI pixels; UIScale applies the GUI scale.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local BeaconData = require(ReplicatedStorage.Shared.data.BeaconData)
local MovementConstants = require(ReplicatedStorage.Shared.config.MovementConstants)
local PotionData = require(ReplicatedStorage.Shared.data.PotionData)
local ClientSettings = require(script.Parent.Parent.state.ClientSettings)
local InventoryState = require(script.Parent.Parent.state.InventoryState)
local HudSprites = require(script.Parent.Parent.ui.HudSprites)
local HudNotifications = require(script.Parent.Parent.ui.HudNotifications)
local ResponsiveUI = require(script.Parent.ResponsiveUI)
local McSound = require(script.Parent.Parent.effects.McSound)
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)

local box = HudSprites.box
local rgb = Color3.fromRGB
local FONT = Enum.Font.Arcade
local MAX_AIR = 300

local player = Players.LocalPlayer

local function isTouchHudActive(): boolean
	return ClientSettings.isTouchscreenActive(ResponsiveUI.isTouchPrimary())
end

for _, t in { Enum.CoreGuiType.Health, Enum.CoreGuiType.Backpack } do
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, false)
end

local gui = Instance.new("ScreenGui")
gui.Name = "MinecraftHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local root = Instance.new("Frame")
root.BackgroundTransparency = 1
root.Parent = gui
local uiScale = Instance.new("UIScale")
uiScale.Parent = root

local bottom: Frame
local coordsBg: Frame
local ruleAlertBg: Frame
local effectHud: Frame
local hudScale = 1
local hudTopY = 20

-- Window.calculateScale(0): keeps crisp MC scaling on desktop and readable touch sizing on phones.
local function rescale()
	local vx, vy, topSafe = ResponsiveUI.getViewport()
	local touchMode = isTouchHudActive()
	local s = 1
	if touchMode or vy < 480 or vx < 640 then
		local needW = if touchMode then 244 else 224
		local maxWFrac = if vx >= 520 and touchMode then 0.62 else 0.94
		local fitW = (vx * maxWFrac) / needW
		local fitH = (vy - topSafe) / 156
		s = math.clamp(math.floor(math.min(fitW, fitH) * 8) / 8, 1, 3)
	else
		while vx / (s + 1) >= 320 and vy / (s + 1) >= 240 do
			s += 1
		end
	end
	hudScale = s
	uiScale.Scale = s
	root.Size = UDim2.fromOffset(math.floor(vx / s), math.floor(vy / s))

	if bottom then
		local portraitTouch = touchMode and vx < 540
		bottom.Position = if portraitTouch then UDim2.new(0.5, 0, 1, -math.ceil(52 / s)) else UDim2.fromScale(0.5, 1)
	end
	if coordsBg and ruleAlertBg then
		hudTopY = math.max(20, math.ceil(topSafe / s) + 2)
		coordsBg.Position = UDim2.fromOffset(4, hudTopY)
		ruleAlertBg.Position = UDim2.fromOffset(4, hudTopY + 15)
		if effectHud then
			effectHud.Position = UDim2.new(1, -4, 0, hudTopY)
		end
	end
end
ResponsiveUI.watchViewport(function()
	rescale()
end)

local function anchor(sx: number, sy: number): Frame
	local f = box(root, 0, 0, 0, 0, rgb(0, 0, 0))
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromScale(sx, sy)
	return f
end
bottom = anchor(0.5, 1) -- (guiWidth / 2, guiHeight)
bottom.ZIndex = 2
local center = anchor(0.5, 0.5) -- (guiWidth / 2, guiHeight / 2)
center.ZIndex = 2

local function label(parent: GuiObject, x: number, y: number, w: number, color: Color3, z: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, 9)
	l.Font = FONT
	l.TextSize = 8
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.Text = ""
	l.ZIndex = z
	l.Parent = parent
	return l
end

-- drawString(shadow=true): shadow at +1,+1, color (c & 0xFCFCFC) >> 2.
local function shadowLabel(parent: GuiObject, x: number, y: number, w: number, z: number): { TextLabel }
	return { label(parent, x, y, w, rgb(255, 255, 255), z + 1), label(parent, x + 1, y + 1, w, rgb(63, 63, 63), z) }
end

local function setText(labels: { TextLabel }, text: string, transparency: number?)
	for _, l in labels do
		l.Text = text
		l.TextTransparency = transparency or 0
	end
end

---------------------------------------------------------
-- Crosshair 15x15 + attack indicator (renderCrosshair)
---------------------------------------------------------
local cross = HudSprites.drawSprite(center, "crosshair", -7, -7, 15, 15)
cross.ZIndex = 2
if not cross.Visible then
	cross.Size = UDim2.fromOffset(15, 15)
	box(cross, 3, 7, 9, 1, rgb(240, 240, 240))
	box(cross, 7, 3, 1, 9, rgb(240, 240, 240))
	cross.Visible = true
end

local attackBg = box(center, -8, 9, 16, 4, rgb(60, 60, 60))
attackBg.BackgroundTransparency = 0.3
local attackFill = box(attackBg, 0, 0, 0, 4, rgb(240, 240, 240))

local eatBg = box(center, -10, 15, 20, 4, rgb(32, 32, 32))
eatBg.BackgroundTransparency = 0.25
eatBg.Visible = false
local eatFill = box(eatBg, 0, 0, 0, 4, rgb(245, 185, 65))

local targetPromptBg = box(center, -56, 22, 112, 12, rgb(16, 16, 16))
targetPromptBg.BackgroundTransparency = 0.35
targetPromptBg.Visible = false
targetPromptBg.ZIndex = 4
local targetPromptStroke = Instance.new("UIStroke")
targetPromptStroke.Color = rgb(0, 0, 0)
targetPromptStroke.Thickness = 1
targetPromptStroke.Transparency = 0.25
targetPromptStroke.Parent = targetPromptBg
local targetPromptLbl = Instance.new("TextLabel")
targetPromptLbl.Size = UDim2.fromScale(1, 1)
targetPromptLbl.BackgroundTransparency = 1
targetPromptLbl.Font = Enum.Font.Code
targetPromptLbl.TextSize = 8
targetPromptLbl.TextColor3 = rgb(255, 255, 160)
targetPromptLbl.TextStrokeTransparency = 0.25
targetPromptLbl.TextStrokeColor3 = rgb(0, 0, 0)
targetPromptLbl.TextXAlignment = Enum.TextXAlignment.Center
targetPromptLbl.TextYAlignment = Enum.TextYAlignment.Center
targetPromptLbl.ZIndex = 5
targetPromptLbl.Text = ""
targetPromptLbl.Parent = targetPromptBg

---------------------------------------------------------
-- Hotbar 182x22 + selection 24x23 (renderItemHotbar)
---------------------------------------------------------
local hotbar = HudSprites.drawSprite(bottom, "hotbar", -91, -22, 182, 22)
hotbar.ZIndex = 1
if not hotbar.Visible then
	hotbar.Size = UDim2.fromOffset(182, 22)
	hotbar.BackgroundColor3 = rgb(36, 36, 36)
	hotbar.BackgroundTransparency = 0.25
	local hbStroke = Instance.new("UIStroke")
	hbStroke.Color = rgb(16, 16, 16)
	hbStroke.Thickness = 1
	hbStroke.Parent = hotbar
	for i = 0, 8 do
		box(hotbar, i * 20 + 2, 2, 18, 18, rgb(76, 76, 76)).BackgroundTransparency = 0.35
	end
	hotbar.Visible = true
end

local selection = HudSprites.drawSprite(bottom, "hotbar_selection", 0, -23, 24, 23)
selection.ZIndex = 2
if not selection.Visible then
	selection.Size = UDim2.fromOffset(24, 23)
	local selStroke = Instance.new("UIStroke")
	selStroke.Color = rgb(240, 240, 240)
	selStroke.Thickness = 1.5
	selStroke.Parent = selection
	selection.Visible = true
end

-- Offhand slot on left of hotbar (Gui.java lines 521-546: hotbar_offhand_left 29x24 at i - 91 - 29, guiHeight - 23)
local offhandFrame = HudSprites.drawSprite(bottom, "hotbar_offhand_left", -120, -23, 29, 24)
offhandFrame.Name = "OffhandHotbar"
offhandFrame.ZIndex = 1
if not offhandFrame.Visible then
	offhandFrame.Size = UDim2.fromOffset(29, 24)
	offhandFrame.BackgroundColor3 = rgb(36, 36, 36)
	offhandFrame.BackgroundTransparency = 0.25
	local ohStroke = Instance.new("UIStroke")
	ohStroke.Color = rgb(16, 16, 16)
	ohStroke.Thickness = 1
	ohStroke.Parent = offhandFrame
	box(offhandFrame, 2, 3, 18, 18, rgb(76, 76, 76)).BackgroundTransparency = 0.35
end
offhandFrame.Visible = false

local offhandHolder = box(bottom, -117, -19, 16, 16, rgb(0, 0, 0))
offhandHolder.Name = "OffhandSlotHolder"
offhandHolder.BackgroundTransparency = 1
offhandHolder.ZIndex = 3
offhandHolder.Visible = false
local offhandView = HudSprites.createSlotContent(offhandHolder, 3)

local offhandBtn = Instance.new("TextButton")
offhandBtn.Name = "OffhandHotbarTap"
offhandBtn.Position = UDim2.fromOffset(-120, -23)
offhandBtn.Size = UDim2.fromOffset(29, 24)
offhandBtn.BackgroundTransparency = 1
offhandBtn.Text = ""
offhandBtn.ZIndex = 7
offhandBtn.Visible = false
offhandBtn.Parent = bottom
ResponsiveUI.bindActivate(offhandBtn, function()
	if not InventoryState.isMenuOpen() then
		InventoryState.swapOffhand()
	end
end)

local slotViews: { HudSprites.SlotDisplay } = {}
local hotbarBtns: { TextButton } = {}
local hotbarDwellBars: { Frame } = {}

local hbTouchInput: InputObject? = nil
local hbTouchSlot: number? = nil
local hbTouchStart = Vector2.zero
local hbTouchCurr = Vector2.zero
local hbTouchStartTime = 0
local hbPhase: "idle" | "down" | "dwell" | "drag" | "done" = "idle"

local hbDragGhost = box(bottom, 0, -38, 16, 16, rgb(0, 0, 0))
hbDragGhost.BackgroundTransparency = 1
hbDragGhost.ZIndex = 20
hbDragGhost.Visible = false
local hbDragGhostView = HudSprites.createSlotContent(hbDragGhost, 20)

local function clearHotbarTouchVisuals()
	for idx = 1, 9 do
		if hotbarDwellBars[idx] then
			hotbarDwellBars[idx].Visible = false
		end
	end
	hbDragGhost.Visible = false
end

local function resetHotbarTouch()
	hbTouchInput = nil
	hbTouchSlot = nil
	hbPhase = "idle"
	clearHotbarTouchVisuals()
end

local function findHotbarSlotAtScreenPos(screenPos: Vector2): number?
	for idx = 1, 9 do
		local btn = hotbarBtns[idx]
		if btn and ResponsiveUI.isPointInGui(btn, screenPos, true, true) then
			return idx
		end
	end
	if offhandBtn.Visible and ResponsiveUI.isPointInGui(offhandBtn, screenPos, true, true) then
		return InventoryTypes.OFFHAND_SLOT
	end
	return nil
end

for i = 0, 8 do
	local slotIndex = i + 1
	local slotHolder = box(bottom, -91 + i * 20 + 3, -19, 16, 16, rgb(0, 0, 0))
	slotHolder.BackgroundTransparency = 1
	slotHolder.ZIndex = 3
	slotViews[slotIndex] = HudSprites.createSlotContent(slotHolder, 3)

	local dwellBar = Instance.new("Frame")
	dwellBar.Name = "DwellBar"
	dwellBar.BorderSizePixel = 0
	dwellBar.AnchorPoint = Vector2.new(0, 1)
	dwellBar.Position = UDim2.fromOffset(-91 + i * 20 + 2, -2)
	dwellBar.Size = UDim2.fromOffset(18, 0)
	dwellBar.BackgroundColor3 = rgb(76, 224, 68)
	dwellBar.BackgroundTransparency = 0.35
	dwellBar.ZIndex = 6
	dwellBar.Visible = false
	dwellBar.Parent = bottom
	hotbarDwellBars[slotIndex] = dwellBar

	local hotbarBtn = Instance.new("TextButton")
	hotbarBtn.Name = "HotbarTap" .. tostring(slotIndex)
	hotbarBtn.Position = UDim2.fromOffset(-91 + i * 20 + 1, -21)
	hotbarBtn.Size = UDim2.fromOffset(20, 20)
	hotbarBtn.BackgroundTransparency = 1
	hotbarBtn.Selectable = false
	hotbarBtn.Text = ""
	hotbarBtn.ZIndex = 7
	hotbarBtn.Parent = bottom
	hotbarBtns[slotIndex] = hotbarBtn

	hotbarBtn.InputBegan:Connect(function(input: InputObject)
		if InventoryState.isMenuOpen() then return end
		local isTouch = input.UserInputType == Enum.UserInputType.Touch
		local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1
		if not isTouch and not isMouse then return end
		if not isTouchHudActive() then
			InventoryState.setSelectedSlot(slotIndex)
			return
		end
		if hbTouchInput ~= nil then return end
		hbTouchInput = input
		hbTouchSlot = slotIndex
		hbTouchStart = Vector2.new(input.Position.X, input.Position.Y)
		hbTouchCurr = hbTouchStart
		hbTouchStartTime = os.clock()
		hbPhase = "down"
		InventoryState.setSelectedSlot(slotIndex)
	end)

	hotbarBtn.Activated:Connect(function()
		if not InventoryState.isMenuOpen() and not isTouchHudActive() then
			InventoryState.setSelectedSlot(slotIndex)
		end
	end)
end

UserInputService.InputChanged:Connect(function(input: InputObject)
	if not hbTouchInput then return end
	if input == hbTouchInput or (hbTouchInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then
		hbTouchCurr = Vector2.new(input.Position.X, input.Position.Y)
	end
end)

UserInputService.TouchMoved:Connect(function(input: InputObject)
	if hbTouchInput and input == hbTouchInput then
		hbTouchCurr = Vector2.new(input.Position.X, input.Position.Y)
	end
end)

local function finishHotbarTouch(endPos: Vector2)
	local srcSlot = hbTouchSlot
	local endedPhase = hbPhase
	resetHotbarTouch()
	if not srcSlot or InventoryState.isMenuOpen() then return end
	if endedPhase == "drag" then
		local dstSlot = findHotbarSlotAtScreenPos(endPos)
		if dstSlot and dstSlot ~= srcSlot then
			InventoryState.moveOrSwapSlot(srcSlot, dstSlot)
			InventoryState.setSelectedSlot(dstSlot)
		elseif not dstSlot then
			local cam = workspace.CurrentCamera
			local aimDir = if cam then cam.CFrame.LookVector else nil
			InventoryState.dropSlot(srcSlot, true, aimDir)
		end
	end
end

UserInputService.InputEnded:Connect(function(input: InputObject)
	if hbTouchInput and (input == hbTouchInput or (hbTouchInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
		finishHotbarTouch(Vector2.new(input.Position.X, input.Position.Y))
	end
end)

UserInputService.TouchEnded:Connect(function(input: InputObject)
	if hbTouchInput and input == hbTouchInput then
		finishHotbarTouch(Vector2.new(input.Position.X, input.Position.Y))
	end
end)

-- Classic Minecraft Bedrock "..." inventory open button beside hotbar on touch screens
local invTouchFrame = box(bottom, 94, -21, 18, 20, rgb(44, 44, 44))
invTouchFrame.BackgroundTransparency = 0.2
invTouchFrame.ZIndex = 5
invTouchFrame.Visible = false
local invTouchStroke = Instance.new("UIStroke")
invTouchStroke.Color = rgb(20, 20, 20)
invTouchStroke.Thickness = 1
invTouchStroke.Parent = invTouchFrame
local invTouchLbl = Instance.new("TextLabel")
invTouchLbl.Size = UDim2.fromScale(1, 1)
invTouchLbl.BackgroundTransparency = 1
invTouchLbl.Font = FONT
invTouchLbl.Text = "..."
invTouchLbl.TextSize = 8
invTouchLbl.TextColor3 = rgb(255, 255, 255)
invTouchLbl.ZIndex = 6
invTouchLbl.Parent = invTouchFrame
local invTouchBtn = Instance.new("TextButton")
invTouchBtn.Size = UDim2.fromScale(1, 1)
invTouchBtn.BackgroundTransparency = 1
invTouchBtn.Text = ""
invTouchBtn.ZIndex = 7
invTouchBtn.Parent = invTouchFrame
ResponsiveUI.bindActivate(invTouchBtn, function()
	InventoryState.requestToggleInventory()
end)

local function refreshSlot(i: number)
	local item = InventoryState.getSlot(i)
	if i == InventoryTypes.OFFHAND_SLOT then
		HudSprites.updateSlotContent(
			offhandView,
			item and item.itemId,
			item and item.count,
			item and item.durability,
			InventoryTypes.Items
		)
		local hasOff = item ~= nil and item.count > 0
		offhandFrame.Visible = hasOff
		offhandHolder.Visible = hasOff
		offhandBtn.Visible = hasOff
		return
	end
	if not slotViews[i] then
		return
	end
	HudSprites.updateSlotContent(
		slotViews[i],
		item and item.itemId,
		item and item.count,
		item and item.durability,
		InventoryTypes.Items
	)
end

local damageTint = box(root, 0, 0, 0, 0, rgb(190, 20, 20))
damageTint.Size = UDim2.fromScale(1, 1)
damageTint.BackgroundTransparency = 1
damageTint.ZIndex = 20

local waterTint = box(root, 0, 0, 0, 0, rgb(28, 76, 175))
waterTint.Size = UDim2.fromScale(1, 1)
waterTint.BackgroundTransparency = 1
waterTint.ZIndex = 0

-- Animated dual-strip burning fire overlay (Minecraft ScreenEffectRenderer.renderFire)
local fireOverlay = Instance.new("Frame")
fireOverlay.Name = "FireOverlay"
fireOverlay.AnchorPoint = Vector2.new(0, 1)
fireOverlay.Position = UDim2.fromScale(0, 1)
fireOverlay.Size = UDim2.fromScale(1, 0.44)
fireOverlay.BackgroundColor3 = rgb(255, 115, 20)
fireOverlay.BackgroundTransparency = 0.62
fireOverlay.BorderSizePixel = 0
fireOverlay.ZIndex = 1
fireOverlay.Visible = false
fireOverlay.Parent = root

local fireGrad = Instance.new("UIGradient")
fireGrad.Rotation = -90
fireGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.25),
	NumberSequenceKeypoint.new(0.45, 0.62),
	NumberSequenceKeypoint.new(1, 1),
})
fireGrad.Parent = fireOverlay

type FlameTongue = {
	frame: Frame,
	inner: Frame,
	baseH: number,
	phase: number,
	speed: number,
}
local flameTongues: { FlameTongue } = {}
local FLAME_COLS = 22
for i = 1, FLAME_COLS do
	local col = Instance.new("Frame")
	col.AnchorPoint = Vector2.new(0, 1)
	col.Position = UDim2.fromScale((i - 1) / FLAME_COLS, 1)
	local baseH = 0.55 + ((i * 37) % 10) * 0.032
	col.Size = UDim2.fromScale(1 / FLAME_COLS + 0.005, baseH)
	col.BackgroundColor3 = if i % 2 == 0 then rgb(255, 132, 22) else rgb(248, 92, 14)
	col.BackgroundTransparency = 0.28
	col.BorderSizePixel = 0
	col.ZIndex = 2
	col.Parent = fireOverlay

	local inner = Instance.new("Frame")
	inner.AnchorPoint = Vector2.new(0.5, 1)
	inner.Position = UDim2.fromScale(0.5, 1)
	inner.Size = UDim2.fromScale(0.62, 0.66)
	inner.BackgroundColor3 = if i % 3 == 0 then rgb(255, 224, 92) else rgb(255, 182, 42)
	inner.BackgroundTransparency = 0.22
	inner.BorderSizePixel = 0
	inner.ZIndex = 3
	inner.Parent = col

	table.insert(flameTongues, {
		frame = col,
		inner = inner,
		baseH = baseH,
		phase = i * 0.95,
		speed = 11 + (i % 5) * 2.1,
	})
end

local dmgAlpha = 0
local damageEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DamageEffect") :: RemoteEvent
damageEvent.OnClientEvent:Connect(function(_rawDamage: any, _hurtYaw: any, _kbVec: any, cause: any, died: any)
	if cause == "shield_block" then
		McSound.playAtPosition(if player.Character and player.Character.PrimaryPart then player.Character.PrimaryPart.Position else Vector3.zero, "Hit")
		return
	elseif cause == "totem" then
		dmgAlpha = 0.25
		HudNotifications.show("Totem of Undying menyelamatkanmu!", rgb(255, 215, 64))
		McSound.playHurt(nil, "generic")
		return
	end
	dmgAlpha = 0.45
	if died == true then
		McSound.playLocalDeath(player.Character)
		return
	end
	local hurtCause = if type(cause) == "string" then cause else nil
	McSound.playHurt(nil, hurtCause)
end)

---------------------------------------------------------
-- Experience bar 182x5 + level (renderExperienceBar/Level)
---------------------------------------------------------
local xpBg = HudSprites.drawSprite(bottom, "xp_bg", -91, -29, 182, 5)
xpBg.ZIndex = 1
if not xpBg.Visible then
	xpBg.Size = UDim2.fromOffset(182, 5)
	xpBg.BackgroundColor3 = rgb(22, 22, 22)
	xpBg.BackgroundTransparency = 0.2
	local xpStroke = Instance.new("UIStroke")
	xpStroke.Color = rgb(0, 0, 0)
	xpStroke.Thickness = 1
	xpStroke.Parent = xpBg
	xpBg.Visible = true
end
local xpClip = Instance.new("ImageLabel")
xpClip.BorderSizePixel = 0
xpClip.BackgroundTransparency = 1
xpClip.Position = UDim2.fromOffset(-91, -29)
xpClip.Size = UDim2.fromOffset(0, 5)
xpClip.ZIndex = 2
xpClip.Visible = false
xpClip.Parent = bottom

local xpLevel: { TextLabel } = {}
for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
	table.insert(xpLevel, label(bottom, -50 + o[1], -35 + o[2], 100, rgb(0, 0, 0), 3))
end
table.insert(xpLevel, label(bottom, -50, -35, 100, rgb(128, 255, 32), 4)) -- 8453920

---------------------------------------------------------
-- Health / armor / food / air (renderPlayerHealth)
---------------------------------------------------------
local heartFb: HudSprites.SpriteFallback = {
	pattern = HudSprites.HEART,
	bgPal = HudSprites.Palettes.heartContainer,
	blinkPal = HudSprites.Palettes.heartContainerBlink,
	fillPals = { HudSprites.Palettes.heartAbsorb, HudSprites.Palettes.heartBlink, HudSprites.Palettes.heart },
}
local armorFb: HudSprites.SpriteFallback = {
	pattern = HudSprites.ARMOR,
	bgPal = HudSprites.Palettes.armorEmpty,
	fillPals = { HudSprites.Palettes.armor },
}
local foodFb: HudSprites.SpriteFallback = {
	pattern = HudSprites.FOOD,
	bgPal = HudSprites.Palettes.foodEmpty,
	fillPals = { HudSprites.Palettes.food },
	fromRight = true,
}

local hearts: { HudSprites.SpriteIcon } = {}
local function heart(i: number): HudSprites.SpriteIcon
	if not hearts[i] then
		hearts[i] = HudSprites.spriteIcon(
			bottom,
			"heart_container",
			{
				{ full = "heart_abs_full", half = "heart_abs_half" },
				{ full = "heart_full_blink" },
				{ full = "heart_full", half = "heart_half" },
			},
			0,
			0,
			heartFb
		)
	end
	return hearts[i]
end

local armor: { HudSprites.SpriteIcon } = {}
local food: { HudSprites.SpriteIcon } = {}
local bubbles: { ImageLabel } = {}
local bursts: { ImageLabel } = {}
for i = 0, 9 do
	armor[i + 1] = HudSprites.spriteIcon(bottom, "armor_empty", { { full = "armor_full", half = "armor_half" } }, -91 + i * 8, 0, armorFb)
	food[i + 1] = HudSprites.spriteIcon(bottom, "food_empty", { { full = "food_full", half = "food_half" } }, 91 - i * 8 - 9, -39, foodFb)
	local bub = HudSprites.drawSprite(bottom, "air", 91 - i * 8 - 9, -49, 9, 9)
	if not bub.Visible then
		bub.Size = UDim2.fromOffset(9, 9)
		HudSprites.draw(bub, HudSprites.AIR, HudSprites.Palettes.air, 0, 0)
	end
	bubbles[i + 1] = bub
	local bst = HudSprites.drawSprite(bottom, "air_bursting", 91 - i * 8 - 9, -49, 9, 9)
	if not bst.Visible then
		bst.Size = UDim2.fromOffset(9, 9)
		HudSprites.draw(bst, HudSprites.AIR_BURSTING, HudSprites.Palettes.air, 0, 0)
	end
	bursts[i + 1] = bst
end

local tooltip = shadowLabel(bottom, -150, -59, 300, 5)
local creativeBadge = shadowLabel(bottom, -75, -35, 150, 4)

ruleAlertBg = box(root, 4, 35, 166, 12, rgb(70, 22, 18))
ruleAlertBg.BackgroundTransparency = 0.25
ruleAlertBg.Visible = false
ruleAlertBg.ZIndex = 4
local ruleAlertLbl = shadowLabel(ruleAlertBg, 4, 2, 158, 5)
ruleAlertLbl[1].TextXAlignment = Enum.TextXAlignment.Left
ruleAlertLbl[2].TextXAlignment = Enum.TextXAlignment.Left

coordsBg = box(root, 4, 20, 118, 13, rgb(0, 0, 0))
coordsBg.BackgroundTransparency = 0.55
coordsBg.ZIndex = 4
local coordsLbl = shadowLabel(coordsBg, 4, 2, 112, 5)
coordsLbl[1].TextXAlignment = Enum.TextXAlignment.Left
coordsLbl[2].TextXAlignment = Enum.TextXAlignment.Left

local HUD_EFFECT_ORDER: { string } = {
	"speed",
	"haste",
	"resistance",
	"leaping",
	"strength",
	"regeneration",
	"fire_resistance",
	"slow_falling",
	"slowness",
	"mining_fatigue",
	"weakness",
	"poison",
}
local HARMFUL_EFFECTS: { [string]: boolean } = {
	slowness = true,
	mining_fatigue = true,
	weakness = true,
	poison = true,
}
local ROMAN_LEVELS = { "I", "II", "III", "IV", "V", "VI" }

effectHud = box(root, 0, 20, 0, 54, rgb(0, 0, 0))
effectHud.BackgroundTransparency = 1
effectHud.AnchorPoint = Vector2.new(1, 0)
effectHud.ZIndex = 4

type EffectBadge = {
	root: Frame,
	border: UIStroke,
	icon: ImageLabel,
	tier: TextLabel,
	timer: TextLabel,
}
local effectBadges: { EffectBadge } = {}
for i = 1, #HUD_EFFECT_ORDER do
	local card = box(effectHud, -i * 26, 0, 24, 24, rgb(24, 24, 24))
	card.BackgroundTransparency = 0.25
	card.Visible = false
	card.ZIndex = 4
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = rgb(138, 138, 138)
	stroke.Parent = card
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.BorderSizePixel = 0
	icon.Position = UDim2.fromOffset(3, 2)
	icon.Size = UDim2.fromOffset(18, 18)
	icon.ResampleMode = Enum.ResamplerMode.Pixelated
	icon.ZIndex = 5
	icon.Parent = card
	local tierLbl = Instance.new("TextLabel")
	tierLbl.BackgroundTransparency = 1
	tierLbl.Position = UDim2.fromOffset(10, 1)
	tierLbl.Size = UDim2.fromOffset(13, 8)
	tierLbl.Font = FONT
	tierLbl.TextSize = 6
	tierLbl.TextColor3 = rgb(255, 255, 160)
	tierLbl.TextXAlignment = Enum.TextXAlignment.Right
	tierLbl.ZIndex = 6
	tierLbl.Parent = card
	local timerLbl = Instance.new("TextLabel")
	timerLbl.BackgroundTransparency = 1
	timerLbl.Position = UDim2.fromOffset(0, 16)
	timerLbl.Size = UDim2.fromOffset(24, 8)
	timerLbl.Font = FONT
	timerLbl.TextSize = 6
	timerLbl.TextColor3 = rgb(235, 235, 235)
	timerLbl.TextXAlignment = Enum.TextXAlignment.Center
	timerLbl.ZIndex = 6
	timerLbl.Parent = card
	effectBadges[i] = { root = card, border = stroke, icon = icon, tier = tierLbl, timer = timerLbl }
end
local effectIconCache: { [string]: Content? } = {}

rescale()

local worldAction = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("WorldAction") :: RemoteEvent
local bedStatusLbl = shadowLabel(bottom, -170, -73, 340, 6)
local bedStatusTimer = 0
local BED_STATUS_COLOR = rgb(255, 255, 170)
bedStatusLbl[1].TextColor3 = BED_STATUS_COLOR

local sleepOverlay = Instance.new("Frame")
sleepOverlay.Name = "BedSleepOverlay"
sleepOverlay.Size = UDim2.fromScale(1, 1)
sleepOverlay.BackgroundColor3 = rgb(6, 8, 18)
sleepOverlay.BackgroundTransparency = 0.45
sleepOverlay.BorderSizePixel = 0
sleepOverlay.ZIndex = 20
sleepOverlay.Visible = false
sleepOverlay.Parent = root

local sleepTitleLbl = shadowLabel(sleepOverlay, -140, -18, 280, 21)
sleepTitleLbl[1].Position = UDim2.new(0.5, -140, 0.44, -18)
sleepTitleLbl[2].Position = UDim2.new(0.5, -139, 0.44, -17)
sleepTitleLbl[1].TextColor3 = rgb(245, 245, 255)

	local leaveBedBtn = Instance.new("TextButton")
leaveBedBtn.Name = "LeaveBedButton"
leaveBedBtn.Size = UDim2.fromOffset(104, 18)
leaveBedBtn.Position = UDim2.new(0.5, -52, 0.55, 0)
leaveBedBtn.Selectable = false
leaveBedBtn.Modal = true
leaveBedBtn.BackgroundColor3 = rgb(108, 108, 108)
leaveBedBtn.BorderColor3 = rgb(28, 28, 28)
leaveBedBtn.BorderSizePixel = 1
leaveBedBtn.Font = FONT
leaveBedBtn.TextSize = 8
leaveBedBtn.TextColor3 = rgb(255, 255, 255)
leaveBedBtn.Text = "Leave Bed"
leaveBedBtn.ZIndex = 22
leaveBedBtn.Parent = sleepOverlay
ResponsiveUI.bindActivate(leaveBedBtn, function()
	worldAction:FireServer("WakeUp")
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gpe: boolean)
	if not player:GetAttribute("IsSleeping") then return end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Escape then
		worldAction:FireServer("WakeUp")
	elseif gpe then
		return
	end
end)

worldAction.OnClientEvent:Connect(function(kind: any, a1: any, a2: any, a3: any, a4: any)
	if kind == "BedStatus" and type(a1) == "string" then
		setText(bedStatusLbl, a1, 0)
		bedStatusTimer = 3.2
	elseif kind == "BeaconSfx" and type(a1) == "string" and typeof(a2) == "Vector3" then
		McSound.playAtPosition(a2, "Beacon" .. a1)
	elseif kind == "SleepState" then
		local sleeping = a1 == true
		sleepOverlay.Visible = sleeping
		if sleeping then
			local cur = if type(a2) == "number" then a2 else 1
			local tot = if type(a3) == "number" then a3 else 1
			local pct = if type(a4) == "number" then math.floor(math.clamp(a4, 0, 1) * 100) else 0
			setText(sleepTitleLbl, string.format("Sleeping (%d/%d) - %d%%", cur, tot, pct))
			sleepOverlay.BackgroundTransparency = 0.65 - 0.35 * (pct / 100)
		end
	end
end)

RunService.Heartbeat:Connect(function(dt: number)
	if bedStatusTimer > 0 then
		bedStatusTimer -= dt
		if bedStatusTimer <= 0 then
			bedStatusTimer = 0
			setText(bedStatusLbl, "", 1)
		elseif bedStatusTimer < 0.8 then
			local alpha = 1 - (bedStatusTimer / 0.8)
			setText(bedStatusLbl, bedStatusLbl[1].Text, alpha)
		end
	end
	if sleepOverlay.Visible and not player:GetAttribute("IsSleeping") then
		sleepOverlay.Visible = false
	end
end)

---------------------------------------------------------
-- State + render loop (20 tick/s like Gui.tick)
---------------------------------------------------------
local tickCount = 0
local toolHighlightTimer = 0
local lastHealth, displayHealth, lastHealthTime, healthBlinkTime, lastHurtTick = 0, 0, 0, 0, -100

local function stat(name: string, default: number): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else default
end

local function amountFor(index2: number, value: number): number
	if index2 + 1 < value then return 2 end
	if index2 + 1 == value then return 1 end
	return 0
end

local function onSelect()
	local item = InventoryState.getSelectedItem()
	toolHighlightTimer = if item and item.count > 0 then 40 else 0
	local def = item and InventoryTypes.Items[item.itemId]
	local label = if def and item then PotionData.formatDisplayName(def.displayName, def.name, item.potionId) else ""
	setText(tooltip, label)
	selection.Position = UDim2.fromOffset(-92 + (InventoryState.getSelectedSlotIndex() - 1) * 20, -23)
end

local function renderHealth(humanoid: Humanoid?)
	local health = if humanoid then math.ceil(math.max(humanoid.Health, 0)) else 0
	local now = os.clock()
	local blink = healthBlinkTime > tickCount and ((healthBlinkTime - tickCount) // 3) % 2 == 1
	local invulnerable = tickCount - lastHurtTick < 20
	if health < lastHealth then
		lastHurtTick = tickCount
		lastHealthTime = now
		healthBlinkTime = tickCount + 20
	elseif health > lastHealth and invulnerable then
		lastHealthTime = now
		healthBlinkTime = tickCount + 10
	end
	if now - lastHealthTime > 1 then
		displayHealth = health
		lastHealthTime = now
	end
	lastHealth = health

	local maxHealth = math.max(humanoid and humanoid.MaxHealth or 20, displayHealth, health)
	local absorb = math.ceil(stat("Absorption", 0))
	local rows = math.ceil((maxHealth + absorb) / 2 / 10)
	local rowStep = math.max(10 - (rows - 2), 3)
	local heartCount = math.ceil(maxHealth / 2)
	local absorbCount = math.ceil(absorb / 2)
	local rng = Random.new(tickCount * 312871)

	for idx = 0, math.max(#hearts, heartCount + absorbCount) - 1 do
		local h = heart(idx + 1)
		local used = idx < heartCount + absorbCount
		h.root.Visible = used
		if used then
			local y = -39 - (idx // 10) * rowStep
			if health + absorb <= 4 then
				y += rng:NextInteger(0, 1)
			end
			h.root.Position = UDim2.fromOffset(-91 + (idx % 10) * 8, y)
			HudSprites.setSpriteBg(h, if blink then "heart_container_blink" else "heart_container")
			local i2 = idx * 2
			HudSprites.setSpriteFill(h, 1, if idx >= heartCount then amountFor(i2 - heartCount * 2, absorb) else 0)
			HudSprites.setSpriteFill(h, 2, if blink then amountFor(i2, displayHealth) else 0)
			HudSprites.setSpriteFill(h, 3, amountFor(i2, health))
		end
	end

	local armorValue = stat("Armor", 0)
	local armorY = -39 - (rows - 1) * rowStep - 10
	for i, a in armor do
		a.root.Visible = armorValue > 0
		a.root.Position = UDim2.fromOffset(-91 + (i - 1) * 8, armorY)
		HudSprites.setSpriteFill(a, 1, amountFor((i - 1) * 2, armorValue))
	end

	local foodLevel = stat("Food", 20)
	local jitter = stat("Saturation", 5) <= 0 and tickCount % (foodLevel * 3 + 1) == 0
	for i, f in food do
		local y = -39 + (if jitter then rng:NextInteger(-1, 1) else 0)
		f.root.Position = UDim2.fromOffset(91 - (i - 1) * 8 - 9, y)
		HudSprites.setSpriteFill(f, 1, amountFor((i - 1) * 2, foodLevel))
	end

	local air = math.min(stat("Air", MAX_AIR), MAX_AIR)
	local showAir = player:GetAttribute("EyeInWater") == true or air < MAX_AIR
	local full = math.ceil((air - 2) * 10 / MAX_AIR)
	local burst = math.ceil(air * 10 / MAX_AIR) - full
	for i = 1, 10 do
		bubbles[i].Visible = showAir and i <= full
		bursts[i].Visible = showAir and i > full and i <= full + burst
	end
end

local function render()
	local creative = AdminConfig.isCreative(player)
	local character = player.Character
	renderHealth(character and character:FindFirstChildOfClass("Humanoid"))

	xpBg.Visible = not creative
	xpClip.Visible = not creative
	for _, h in hearts do h.root.Visible = h.root.Visible and not creative end
	for _, a in armor do a.root.Visible = a.root.Visible and not creative end
	for _, f in food do f.root.Visible = not creative end
	if creative then
		for i = 1, 10 do
			bubbles[i].Visible = false
			bursts[i].Visible = false
		end
	end

	local progress = math.clamp(stat("XpProgress", 0), 0, 1)
	local xpW = math.min(math.floor(progress * 183), 182)
	if not creative and xpW > 0 then
		xpClip.Size = UDim2.fromOffset(xpW, 5)
		if McTexturePack.applyGuiSprite(xpClip, "xp_fill", xpW / 182, 1) then
			xpClip.BackgroundTransparency = 1
		else
			xpClip.BackgroundColor3 = rgb(128, 255, 32)
			xpClip.BackgroundTransparency = 0
			xpClip.Visible = true
		end
	else
		xpClip.Visible = false
	end
	local level = stat("XpLevel", 0)
	setText(xpLevel, if not creative and level > 0 then tostring(level) else "")
	setText(creativeBadge, if creative then "CREATIVE" else "")

	local alpha = math.min(toolHighlightTimer * 256 / 10, 255) / 255
	setText(tooltip, tooltip[1].Text, 1 - alpha)

	local isPlaying = player:GetAttribute("GameMode") == "Playing"
	local screenGui = cross:FindFirstAncestorOfClass("ScreenGui")
	if screenGui then
		screenGui.Enabled = isPlaying
	end

	local strength = math.clamp((os.clock() - stat("LastAttack", -100)) / stat("AttackCooldown", MovementConstants.ATTACK_COOLDOWN), 0, 1)
	attackBg.Visible = strength < 1
	attackFill.Size = UDim2.fromOffset(math.floor(strength * 17), 4)

	local eatFrac = math.clamp(stat("EatProgress", 0), 0, 1)
	local bowCharge = math.clamp(stat("BowCharge", 0), 0, 1)
	local drawingBow = player:GetAttribute("IsDrawingBow") == true
	local tridentCharge = math.clamp(stat("TridentCharge", 0), 0, 1)
	local drawingTrident = player:GetAttribute("IsDrawingTrident") == true
	local showUseBar = eatFrac > 0 or drawingBow or drawingTrident
	eatBg.Visible = isPlaying and not InventoryState.isMenuOpen() and showUseBar
	if eatFrac > 0 then
		eatFill.BackgroundColor3 = rgb(245, 185, 65)
		eatFill.Size = UDim2.fromOffset(math.floor(eatFrac * 20), 4)
	elseif drawingBow then
		eatFill.BackgroundColor3 = if bowCharge >= 1
			then rgb(120, 235, 110)
			elseif bowCharge >= 0.1 then rgb(245, 205, 80)
			else rgb(170, 170, 170)
		eatFill.Size = UDim2.fromOffset(math.max(1, math.floor(bowCharge * 20)), 4)
	elseif drawingTrident then
		eatFill.BackgroundColor3 = if tridentCharge >= 1
			then rgb(78, 224, 206)
			else rgb(245, 205, 80)
		eatFill.Size = UDim2.fromOffset(math.max(1, math.floor(tridentCharge * 20)), 4)
	else
		eatFill.Size = UDim2.fromOffset(0, 4)
	end
	root.Visible = isPlaying and (ClientSettings.get("showHud") ~= false)
	cross.Visible = isPlaying
		and not InventoryState.isMenuOpen()
		and not GuiService.MenuIsOpen
		and (player:GetAttribute("IsSleeping") ~= true)
		and (not isTouchHudActive() or ClientSettings.isSplitControlsActive())

	if hbTouchInput and hbTouchSlot and not InventoryState.isMenuOpen() and isTouchHudActive() then
		local slotIdx = hbTouchSlot
		local st = InventoryState.getSlot(slotIdx)
		local elapsed = os.clock() - hbTouchStartTime
		local dist = (hbTouchCurr - hbTouchStart).Magnitude
		if not st or st.count <= 0 then
			clearHotbarTouchVisuals()
		elseif hbPhase == "down" then
			if dist > 8 and elapsed < 0.22 then
				hbPhase = "drag"
				HudSprites.updateSlotContent(hbDragGhostView, st.itemId, st.count, st.durability, InventoryTypes.Items, st.potionId)
				hbDragGhost.Visible = true
			elseif elapsed >= 0.18 then
				hbPhase = "dwell"
			end
		end
		if hbPhase == "dwell" and st and st.count > 0 then
			if dist > 14 then
				hbPhase = "drag"
				if hotbarDwellBars[slotIdx] then
					hotbarDwellBars[slotIdx].Visible = false
				end
				HudSprites.updateSlotContent(hbDragGhostView, st.itemId, st.count, st.durability, InventoryTypes.Items, st.potionId)
				hbDragGhost.Visible = true
			else
				local frac = math.clamp((elapsed - 0.18) / 0.42, 0, 1)
				local bar = hotbarDwellBars[slotIdx]
				if bar then
					bar.Visible = true
					bar.Size = UDim2.fromOffset(18, math.max(2, math.floor(18 * frac)))
					bar.BackgroundColor3 = if frac >= 1 then rgb(95, 248, 82) else rgb(76, 224, 68)
				end
				if frac >= 1 then
					hbPhase = "done"
					clearHotbarTouchVisuals()
					local cam = workspace.CurrentCamera
					local aimDir = if cam then cam.CFrame.LookVector else nil
					InventoryState.dropSlot(slotIdx, true, aimDir)
				end
			end
		elseif hbPhase == "drag" then
			local relX = (hbTouchCurr.X - bottom.AbsolutePosition.X) / math.max(0.25, hudScale)
			local relY = (hbTouchCurr.Y - bottom.AbsolutePosition.Y) / math.max(0.25, hudScale)
			hbDragGhost.Position = UDim2.fromOffset(math.floor(relX - 8), math.floor(relY - 22))
		end
	elseif hbPhase ~= "idle" and InventoryState.isMenuOpen() then
		resetHotbarTouch()
	end
	local targetName = tostring(player:GetAttribute("_TargetPlayerName") or "")
	local showTarget = isPlaying and not InventoryState.isMenuOpen() and targetName ~= ""
	targetPromptBg.Visible = showTarget
	if showTarget then
		local display = string.format("[Klik Kanan] %s", string.sub(targetName, 1, 18))
		targetPromptLbl.Text = display
		local promptW = math.clamp(#display * 5 + 10, 84, 154)
		targetPromptBg.Size = UDim2.fromOffset(promptW, 12)
		targetPromptBg.Position = UDim2.fromOffset(-math.floor(promptW / 2), 22)
	end
	local showCoords = (ClientSettings.get("showCoordinates") ~= false) and not InventoryState.isMenuOpen()
	coordsBg.Visible = showCoords
	if showCoords then
		local charRoot = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if charRoot then
			local bx, by, bz = McConstants.studToBlock(charRoot.Position.X, charRoot.Position.Y, charRoot.Position.Z)
			setText(coordsLbl, string.format("Pos: %d, %d, %d", bx, by, bz))
		end
	end

	local wagerActive = player:GetAttribute("PvpWagerActive") == true
	local globalKeepInv = workspace:GetAttribute("KeepInventoryEnabled") ~= false
	local showRuleAlert = isPlaying and not InventoryState.isMenuOpen() and not creative and (wagerActive or not globalKeepInv)
	ruleAlertBg.Visible = showRuleAlert
	if showRuleAlert then
		ruleAlertBg.Position = UDim2.fromOffset(4, if showCoords then (hudTopY + 15) else hudTopY)
		if wagerActive then
			local opp = string.sub(tostring(player:GetAttribute("PvpWagerOpponentName") or "Player"), 1, 10)
			ruleAlertBg.Size = UDim2.fromOffset(186, 12)
			ruleAlertBg.BackgroundColor3 = rgb(118, 24, 24)
			setText(ruleAlertLbl, string.format("PVP WAGER vs %s (Drop ON)", opp))
		else
			ruleAlertBg.Size = UDim2.fromOffset(162, 12)
			ruleAlertBg.BackgroundColor3 = rgb(120, 68, 18)
			setText(ruleAlertLbl, "EVENT: Keep Inventory OFF")
		end
	end
	local topLeftBottomGuiY = hudTopY
	if showRuleAlert then
		topLeftBottomGuiY = (if showCoords then (hudTopY + 15) else hudTopY) + 12 + 3
	elseif showCoords then
		topLeftBottomGuiY = hudTopY + 13 + 3
	end
	HudNotifications.setHudAnchor(
		isPlaying and root.Visible,
		math.max(8, math.floor(4 * hudScale)),
		math.ceil(topLeftBottomGuiY * hudScale)
	)
	local showEffects = isPlaying and not InventoryState.isMenuOpen()
	effectHud.Visible = showEffects
	if showEffects then
		local nowSrv = workspace:GetServerTimeNow()
		local benIdx = 0
		local harmIdx = 0
		local used = 0
		for _, effId in HUD_EFFECT_ORDER do
			local exp = tonumber(player:GetAttribute("Effect_" .. effId))
			if exp and exp > nowSrv then
				used += 1
				local badge = effectBadges[used]
				if not badge then
					break
				end
				local remSec = math.max(0, exp - nowSrv)
				local amp = math.max(0, math.floor(tonumber(player:GetAttribute("Effect_" .. effId .. "_amp")) or 0))
				local isAmb = player:GetAttribute("Effect_" .. effId .. "_ambient") == true
				local harmful = HARMFUL_EFFECTS[effId] == true
				local col = if harmful then (harmIdx + 1) else (benIdx + 1)
				if harmful then
					harmIdx += 1
				else
					benIdx += 1
				end
				badge.root.Visible = true
				badge.root.Position = UDim2.fromOffset(-col * 26 + 2, if harmful then 26 else 0)
				badge.border.Color = if isAmb then rgb(90, 215, 225) else rgb(138, 138, 138)
				if effectIconCache[effId] == nil then
					effectIconCache[effId] = McTexturePack.getMobEffectIconContent(BeaconData.getIconKey(effId))
				end
				local c = effectIconCache[effId]
				if c then
					badge.icon.ImageContent = c
				end
				local blinkAlpha = if remSec <= 5 and not isAmb then (0.35 + 0.65 * math.abs(math.sin(remSec * 4.5))) else 1
				badge.icon.ImageTransparency = 1 - blinkAlpha
				badge.tier.Text = if amp >= 1 then (ROMAN_LEVELS[amp + 1] or tostring(amp + 1)) else ""
				local secCeil = math.ceil(remSec)
				badge.timer.Text = if secCeil >= 3600 then "**:**" else string.format("%d:%02d", math.floor(secCeil / 60), secCeil % 60)
			end
		end
		for i = used + 1, #effectBadges do
			effectBadges[i].root.Visible = false
		end
	end
	waterTint.BackgroundTransparency = if player:GetAttribute("EyeInWater") == true then 0.65 else 1
	local onFire = player:GetAttribute("OnFire") == true
	fireOverlay.Visible = onFire
	if onFire then
		local t = os.clock()
		fireOverlay.BackgroundTransparency = 0.62 + 0.08 * math.sin(t * 14)
		for _, ft in flameTongues do
			local flicker = math.sin(t * ft.speed + ft.phase)
			local h = math.clamp(ft.baseH + flicker * 0.2, 0.25, 0.96)
			ft.frame.Size = UDim2.fromScale(1 / FLAME_COLS + 0.006, h)
			ft.frame.BackgroundTransparency = 0.24 + 0.14 * (1 - flicker)
			ft.inner.Size = UDim2.fromScale(0.62, math.clamp(0.58 + 0.18 * math.cos(t * ft.speed + ft.phase), 0.35, 0.85))
		end
	end
	damageTint.BackgroundTransparency = 1 - dmgAlpha
end

local accumulator = 0
RunService.RenderStepped:Connect(function(dt)
	dmgAlpha = math.max(dmgAlpha - dt * 1.6, 0)
	accumulator += dt
	while accumulator >= 0.05 do
		accumulator -= 0.05
		tickCount += 1
		toolHighlightTimer = math.max(toolHighlightTimer - 1, 0)
	end
	render()
end)

for i = 1, InventoryTypes.HOTBAR_SIZE do
	refreshSlot(i)
end
refreshSlot(InventoryTypes.OFFHAND_SLOT)
onSelect()

InventoryState.OnSlotChanged:Connect(function(i: number)
	if i <= InventoryTypes.HOTBAR_SIZE or i == InventoryTypes.OFFHAND_SLOT then
		refreshSlot(i)
	end
	if i == InventoryState.getSelectedSlotIndex() then
		onSelect()
	end
end)
InventoryState.OnSelectedSlotChanged:Connect(onSelect)

---------------------------------------------------------
-- Slot selection: keys 1-9, F1 HUD toggle, mouse wheel sensitivity
---------------------------------------------------------
local wheelAccum = 0

UserInputService.InputBegan:Connect(function(input, processed)
	if ClientSettings.isCapturingBind()
		or GuiService.MenuIsOpen
		or UserInputService:GetFocusedTextBox()
		or player:GetAttribute("GameMode") ~= "Playing"
		or InventoryState.isMenuOpen()
	then
		return
	end
	if processed and input.UserInputType == Enum.UserInputType.MouseButton1 and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		return
	end
	if ClientSettings.matchesInput("toggleHud", input) then
		ClientSettings.set("showHud", not (ClientSettings.get("showHud") ~= false))
		return
	end
	local slot = ClientSettings.getHotbarSlotForInput(input)
	if slot then
		InventoryState.setSelectedSlot(slot)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if ClientSettings.isCapturingBind()
		or InventoryState.isMenuOpen()
		or GuiService.MenuIsOpen
		or UserInputService:GetFocusedTextBox()
		or player:GetAttribute("GameMode") ~= "Playing"
		or input.UserInputType ~= Enum.UserInputType.MouseWheel
	then
		wheelAccum = 0
		return
	end
	local sens = tonumber(ClientSettings.get("mouseWheelSensitivity")) or 1.0
	local discrete = ClientSettings.get("discreteMouseScroll") == true
	local dir = if input.Position.Z > 0 then 1 else -1
	if discrete then
		wheelAccum = 0
		InventoryState.cycleSelectedSlot(-dir)
		return
	end
	wheelAccum += dir * sens
	while wheelAccum >= 1.0 do
		wheelAccum -= 1.0
		InventoryState.cycleSelectedSlot(-1)
	end
	while wheelAccum <= -1.0 do
		wheelAccum += 1.0
		InventoryState.cycleSelectedSlot(1)
	end
end)

---------------------------------------------------------
-- Mobile Touch Action Controls (Minecraft Bedrock Joystick & Aim Crosshair HUD)
---------------------------------------------------------
local touchLayer = Instance.new("Frame")
touchLayer.Name = "MobileTouchControls"
touchLayer.Size = UDim2.fromScale(1, 1)
touchLayer.BackgroundTransparency = 1
touchLayer.Visible = false
touchLayer.ZIndex = 8
touchLayer.Parent = gui

-- Left Touch Joystick
local touchJoyContainer = Instance.new("Frame")
touchJoyContainer.Name = "TouchJoystick"
touchJoyContainer.AnchorPoint = Vector2.new(0, 1)
touchJoyContainer.Position = UDim2.new(0, 20, 1, -18)
touchJoyContainer.Size = UDim2.fromOffset(128, 128)
touchJoyContainer.BackgroundTransparency = 1
touchJoyContainer.ZIndex = 8
touchJoyContainer.Parent = touchLayer
local touchLeftScale = Instance.new("UIScale")
touchLeftScale.Parent = touchJoyContainer

local touchJoyBg = Instance.new("ImageLabel")
touchJoyBg.Name = "PadBg"
touchJoyBg.AnchorPoint = Vector2.new(0.5, 0.5)
touchJoyBg.Position = UDim2.fromScale(0.5, 0.5)
touchJoyBg.Size = UDim2.fromOffset(114, 114)
touchJoyBg.BackgroundTransparency = 1
touchJoyBg.BorderSizePixel = 0
touchJoyBg.ZIndex = 9
touchJoyBg.Parent = touchJoyContainer
local joyBgApplied = McTexturePack.applyGuiSprite(touchJoyBg, "touch_joy_bg")
if not joyBgApplied then
	touchJoyBg.BackgroundColor3 = rgb(196, 198, 202)
	touchJoyBg.BackgroundTransparency = 0.55
end

local touchJoyKnob = Instance.new("ImageLabel")
touchJoyKnob.Name = "ThumbKnob"
touchJoyKnob.AnchorPoint = Vector2.new(0.5, 0.5)
touchJoyKnob.Position = UDim2.fromScale(0.5, 0.5)
touchJoyKnob.Size = UDim2.fromOffset(52, 52)
touchJoyKnob.BackgroundTransparency = 1
touchJoyKnob.BorderSizePixel = 0
touchJoyKnob.ZIndex = 10
touchJoyKnob.Parent = touchJoyBg
local joyKnobApplied = McTexturePack.applyGuiSprite(touchJoyKnob, "touch_joy_knob")
if not joyKnobApplied then
	touchJoyKnob.BackgroundColor3 = rgb(120, 120, 120)
	touchJoyKnob.BackgroundTransparency = 0.1
end

local touchJoyHit = Instance.new("TextButton")
touchJoyHit.Name = "HitArea"
touchJoyHit.Size = UDim2.fromScale(1, 1)
touchJoyHit.BackgroundTransparency = 1
touchJoyHit.Text = ""
touchJoyHit.AutoButtonColor = false
touchJoyHit.Active = true
touchJoyHit.ZIndex = 11
touchJoyHit.Parent = touchJoyContainer

-- Left Digital D-Pad (Bedrock "D-Pad & Tap to Interact" scheme)
local touchDPadContainer = Instance.new("Frame")
touchDPadContainer.Name = "TouchDPad"
touchDPadContainer.AnchorPoint = Vector2.new(0, 1)
touchDPadContainer.Position = UDim2.new(0, 20, 1, -18)
touchDPadContainer.Size = UDim2.fromOffset(128, 128)
touchDPadContainer.BackgroundTransparency = 1
touchDPadContainer.Visible = false
touchDPadContainer.ZIndex = 8
touchDPadContainer.Parent = touchLayer
local touchDPadScale = Instance.new("UIScale")
touchDPadScale.Parent = touchDPadContainer

local function makeDPadCell(name: string, label: string, x: number, y: number): TextLabel
	local cell = Instance.new("TextLabel")
	cell.Name = name
	cell.Position = UDim2.fromOffset(x, y)
	cell.Size = UDim2.fromOffset(40, 40)
	cell.BackgroundColor3 = rgb(58, 58, 62)
	cell.BackgroundTransparency = 0.28
	cell.BorderSizePixel = 0
	cell.Font = Enum.Font.Code
	cell.Text = label
	cell.TextSize = 18
	cell.TextColor3 = rgb(245, 245, 245)
	cell.ZIndex = 9
	cell.Parent = touchDPadContainer
	local st = Instance.new("UIStroke")
	st.Color = rgb(22, 22, 24)
	st.Thickness = 1.5
	st.Parent = cell
	return cell
end

local dpadUpCell = makeDPadCell("DPadUp", "^", 44, 2)
local dpadDownCell = makeDPadCell("DPadDown", "v", 44, 86)
local dpadLeftCell = makeDPadCell("DPadLeft", "<", 2, 44)
local dpadRightCell = makeDPadCell("DPadRight", ">", 86, 44)
local dpadCenterCell = makeDPadCell("DPadCenter", "o", 44, 44)
dpadCenterCell.TextSize = 14

local dpadHit = Instance.new("TextButton")
dpadHit.Name = "DPadHitArea"
dpadHit.Size = UDim2.fromScale(1, 1)
dpadHit.BackgroundTransparency = 1
dpadHit.Text = ""
dpadHit.AutoButtonColor = false
dpadHit.Active = true
dpadHit.ZIndex = 11
dpadHit.Parent = touchDPadContainer

-- Right Staggered 5-Button Action Cluster:
-- Outer column: Jump (top), Sneak (mid), Crosshair Use (bottom)
-- Inner column: Sprint ">>" (upper gap), Sword Hit (lower gap)
local touchActionPad = Instance.new("Frame")
touchActionPad.Name = "TouchActionCluster"
touchActionPad.AnchorPoint = Vector2.new(1, 1)
touchActionPad.Position = UDim2.new(1, -12, 1, -18)
touchActionPad.Size = UDim2.fromOffset(108, 168)
touchActionPad.BackgroundTransparency = 1
touchActionPad.ZIndex = 8
touchActionPad.Parent = touchLayer
local touchPadScale = Instance.new("UIScale")
touchPadScale.Parent = touchActionPad

local function makeSpriteTouchBtn(
	name: string,
	spriteKey: string,
	fallbackGlyph: string,
	pos: UDim2,
	sizePx: number
): (TextButton, ImageLabel)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Position = pos
	btn.Size = UDim2.fromOffset(sizePx, sizePx)
	btn.BackgroundColor3 = rgb(104, 104, 104)
	btn.BackgroundTransparency = 1
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Active = true
	btn.Text = ""
	btn.ZIndex = 9
	btn.Parent = touchActionPad

	local icon = Instance.new("ImageLabel")
	icon.Name = "Sprite"
	icon.Size = UDim2.fromScale(1, 1)
	icon.BackgroundTransparency = 1
	icon.BorderSizePixel = 0
	icon.ZIndex = 10
	icon.Parent = btn

	if not McTexturePack.applyGuiSprite(icon, spriteKey) then
		btn.BackgroundTransparency = 0.3
		btn.Font = Enum.Font.Code
		btn.Text = fallbackGlyph
		btn.TextSize = 18
		btn.TextColor3 = rgb(245, 245, 245)
	end
	return btn, icon
end

local touchJumpBtn, touchJumpIcon = makeSpriteTouchBtn("JumpBtn", "touch_jump", "^", UDim2.fromOffset(64, 0), 44)
local touchSprintBtn, touchSprintIcon = makeSpriteTouchBtn("SprintBtn", "touch_sprint", ">>", UDim2.fromOffset(0, 31), 44)
local touchCrouchBtn, touchCrouchIcon = makeSpriteTouchBtn("SneakBtn", "touch_sneak", "v", UDim2.fromOffset(64, 62), 44)
local touchMineBtn, touchMineIcon = makeSpriteTouchBtn("SwordBtn", "touch_sword", "X", UDim2.fromOffset(0, 93), 44)
local touchUseBtn, touchUseIcon = makeSpriteTouchBtn("CrosshairBtn", "touch_crosshair", "+", UDim2.fromOffset(64, 124), 44)

-- Compact top-center utility strip on touch (Drop, Pick Block, & F5 Camera)
local touchUtilBar = Instance.new("Frame")
touchUtilBar.Name = "TouchUtilBar"
touchUtilBar.AnchorPoint = Vector2.new(0.5, 0)
touchUtilBar.Position = UDim2.new(0.5, 0, 0, 8)
touchUtilBar.Size = UDim2.fromOffset(132, 24)
touchUtilBar.BackgroundTransparency = 1
touchUtilBar.ZIndex = 8
touchUtilBar.Parent = touchLayer

local function makeUtilChip(textStr: string, xOffset: number): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = textStr .. "Btn"
	btn.Position = UDim2.fromOffset(xOffset, 0)
	btn.Size = UDim2.fromOffset(40, 24)
	btn.BackgroundColor3 = rgb(36, 36, 36)
	btn.BackgroundTransparency = 0.34
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = true
	btn.Active = true
	btn.Font = Enum.Font.Code
	btn.Text = textStr
	btn.TextSize = 12
	btn.TextColor3 = rgb(240, 240, 240)
	btn.ZIndex = 9
	btn.Parent = touchUtilBar
	local st = Instance.new("UIStroke")
	st.Color = rgb(16, 16, 16)
	st.Thickness = 1.5
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = btn
	return btn
end

local touchDropBtn = makeUtilChip("Drop", 0)
local touchPickBtn = makeUtilChip("Pick", 46)
local touchCamBtn = makeUtilChip("F5", 92)

local holdResetters: { () -> () } = {}
local function bindHoldAction(btn: TextButton, icon: ImageLabel, setActive: (boolean, boolean?) -> ())
	local activeInput: InputObject? = nil
	local active = false
	local function set(nextState: boolean, released: boolean?)
		if active ~= nextState then
			active = nextState
			icon.ImageColor3 = if nextState then rgb(195, 195, 195) else rgb(255, 255, 255)
			setActive(nextState, released)
		end
	end
	btn.InputBegan:Connect(function(input: InputObject)
		if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and activeInput == nil then
			activeInput = input
			set(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if activeInput ~= nil and (input == activeInput or (activeInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
			activeInput = nil
			set(false, input.UserInputState ~= Enum.UserInputState.Cancel)
		end
	end)
	table.insert(holdResetters, function()
		activeInput = nil
		set(false)
	end)
end

bindHoldAction(touchMineBtn, touchMineIcon, InventoryState.setTouchMineActive)
bindHoldAction(touchUseBtn, touchUseIcon, InventoryState.setTouchUseActive)
bindHoldAction(touchJumpBtn, touchJumpIcon, InventoryState.setTouchJumpActive)

-- Sprint & Sneak buttons respect ClientSettings toggleSprint / toggleCrouch (Hold vs Toggle)
do
	local sprintHoldInput: InputObject? = nil
	touchSprintBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if ClientSettings.get("toggleSprint") == true then
			InventoryState.setTouchSprint(not InventoryState.isTouchSprinting())
		elseif sprintHoldInput == nil then
			sprintHoldInput = input
			InventoryState.setTouchSprint(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if sprintHoldInput and (input == sprintHoldInput or (sprintHoldInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
			sprintHoldInput = nil
			if ClientSettings.get("toggleSprint") ~= true then
				InventoryState.setTouchSprint(false)
			end
		end
	end)
	table.insert(holdResetters, function()
		if sprintHoldInput ~= nil then
			sprintHoldInput = nil
			if ClientSettings.get("toggleSprint") ~= true then
				InventoryState.setTouchSprint(false)
			end
		end
	end)

	local crouchHoldInput: InputObject? = nil
	touchCrouchBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local flying = player:GetAttribute("IsFlying") == true
		if ClientSettings.get("toggleCrouch") == true and not flying then
			InventoryState.setTouchCrouch(not InventoryState.isTouchCrouching())
		elseif crouchHoldInput == nil then
			crouchHoldInput = input
			InventoryState.setTouchCrouch(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if crouchHoldInput and (input == crouchHoldInput or (crouchHoldInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
			crouchHoldInput = nil
			local flying = player:GetAttribute("IsFlying") == true
			if ClientSettings.get("toggleCrouch") ~= true or flying then
				InventoryState.setTouchCrouch(false)
			end
		end
	end)
	table.insert(holdResetters, function()
		if crouchHoldInput ~= nil then
			crouchHoldInput = nil
			local flying = player:GetAttribute("IsFlying") == true
			if ClientSettings.get("toggleCrouch") ~= true or flying then
				InventoryState.setTouchCrouch(false)
			end
		end
	end)
end

local joyInput: InputObject? = nil
local JOY_DEADZONE = 0.12
local dpadInput: InputObject? = nil

local function updateDPadHighlights(nx: number, ny: number, centerPressed: boolean)
	dpadUpCell.BackgroundColor3 = if ny < -0.2 then rgb(98, 178, 70) else rgb(58, 58, 62)
	dpadDownCell.BackgroundColor3 = if ny > 0.2 then rgb(98, 178, 70) else rgb(58, 58, 62)
	dpadLeftCell.BackgroundColor3 = if nx < -0.2 then rgb(98, 178, 70) else rgb(58, 58, 62)
	dpadRightCell.BackgroundColor3 = if nx > 0.2 then rgb(98, 178, 70) else rgb(58, 58, 62)
	dpadCenterCell.BackgroundColor3 = if centerPressed then rgb(58, 128, 178) else rgb(58, 58, 62)
end

local function resetJoystick()
	joyInput = nil
	dpadInput = nil
	touchJoyKnob.Position = UDim2.fromScale(0.5, 0.5)
	updateDPadHighlights(0, 0, false)
	InventoryState.setTouchMoveVector(Vector2.zero)
end

local function updateDPadFromPos(screenPos: Vector3, isInitialPress: boolean)
	local absPos = touchDPadContainer.AbsolutePosition
	local absSize = touchDPadContainer.AbsoluteSize
	local halfW = math.max(1, absSize.X * 0.5)
	local halfH = math.max(1, absSize.Y * 0.5)
	local dx = (screenPos.X - (absPos.X + halfW)) / halfW
	local dy = (screenPos.Y - (absPos.Y + halfH)) / halfH

	if math.abs(dx) < 0.28 and math.abs(dy) < 0.28 then
		if isInitialPress then
			InventoryState.setTouchCrouch(not InventoryState.isTouchCrouching())
		end
		updateDPadHighlights(0, 0, true)
		InventoryState.setTouchMoveVector(Vector2.zero)
		return
	end

	local nx = if dx > 0.28 then 1 elseif dx < -0.28 then -1 else 0
	local ny = if dy > 0.28 then 1 elseif dy < -0.28 then -1 else 0
	updateDPadHighlights(nx, ny, false)
	local moveVec = Vector2.new(nx, ny)
	if moveVec.Magnitude > 1 then
		moveVec = moveVec.Unit
	end
	InventoryState.setTouchMoveVector(moveVec)
end

dpadHit.InputBegan:Connect(function(input: InputObject)
	if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and dpadInput == nil then
		dpadInput = input
		updateDPadFromPos(input.Position, true)
	end
end)

local function updateJoystickFromPos(screenPos: Vector3)
	local absPos = touchJoyBg.AbsolutePosition
	local absSize = touchJoyBg.AbsoluteSize
	local halfW = math.max(1, absSize.X * 0.5)
	local halfH = math.max(1, absSize.Y * 0.5)
	local knobHalfW = touchJoyKnob.AbsoluteSize.X * 0.5
	local maxTravel = math.max(8, halfW - knobHalfW * 0.45)
	local cx = absPos.X + halfW
	local cy = absPos.Y + halfH
	local dx = screenPos.X - cx
	local dy = screenPos.Y - cy
	local dist = math.sqrt(dx * dx + dy * dy)
	local knobDx = dx
	local knobDy = dy
	if dist > maxTravel then
		local ratio = maxTravel / dist
		knobDx = dx * ratio
		knobDy = dy * ratio
	end
	local nx = 0
	local ny = 0
	local mag = math.min(1, dist / maxTravel)
	if mag >= JOY_DEADZONE then
		local scaled = (mag - JOY_DEADZONE) / (1 - JOY_DEADZONE)
		nx = (dx / math.max(1e-4, dist)) * scaled
		ny = (dy / math.max(1e-4, dist)) * scaled
	end
	local s = math.max(0.1, touchLeftScale.Scale)
	touchJoyKnob.Position = UDim2.new(0.5, math.round(knobDx / s), 0.5, math.round(knobDy / s))
	InventoryState.setTouchMoveVector(Vector2.new(nx, ny))
end

touchJoyHit.InputBegan:Connect(function(input: InputObject)
	if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and joyInput == nil then
		joyInput = input
		updateJoystickFromPos(input.Position)
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
	if joyInput ~= nil then
		if
			input == joyInput
			or (
				joyInput.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseMovement
			)
		then
			updateJoystickFromPos(input.Position)
		end
	end
	if dpadInput ~= nil then
		if
			input == dpadInput
			or (
				dpadInput.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseMovement
			)
		then
			updateDPadFromPos(input.Position, false)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if joyInput ~= nil and (input == joyInput or (joyInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
		resetJoystick()
	end
	if dpadInput ~= nil and (input == dpadInput or (dpadInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
		resetJoystick()
	end
end)

ResponsiveUI.bindActivate(touchDropBtn, function()
	InventoryState.requestDropSelected()
end)
ResponsiveUI.bindActivate(touchPickBtn, function()
	player:SetAttribute("_RequestPickBlock", os.clock())
end)
ResponsiveUI.bindActivate(touchCamBtn, function()
	ClientSettings.set("thirdPerson", not (ClientSettings.get("thirdPerson") == true))
end)

InventoryState.OnTouchSprintChanged:Connect(function(active: boolean)
	touchSprintIcon.ImageColor3 = if active then rgb(140, 255, 155) else rgb(255, 255, 255)
	if not touchSprintIcon.Visible then
		touchSprintBtn.BackgroundColor3 = if active then rgb(48, 138, 68) else rgb(104, 104, 104)
	end
end)

InventoryState.OnTouchCrouchChanged:Connect(function(active: boolean)
	touchCrouchIcon.ImageColor3 = if active then rgb(125, 215, 255) else rgb(255, 255, 255)
	if not touchCrouchIcon.Visible then
		touchCrouchBtn.BackgroundColor3 = if active then rgb(58, 128, 178) else rgb(104, 104, 104)
	end
	dpadCenterCell.TextColor3 = if active then rgb(125, 215, 255) else rgb(245, 245, 245)
end)

local function syncTouchSchemeButtons()
	local scheme = ClientSettings.getTouchControlScheme()
	local splitActive = ClientSettings.isSplitControlsActive()
	local isDpad = scheme == "dpad_tap"
	touchJoyContainer.Visible = not isDpad
	touchDPadContainer.Visible = isDpad
	touchMineBtn.Visible = splitActive
	if splitActive then
		touchUseBtn.Visible = true
	else
		local held = InventoryState.getSelectedItem()
		local def = held and InventoryTypes.Items[held.itemId]
		local off = InventoryState.getOffhandItem()
		local offDef = off and InventoryTypes.Items[off.itemId]
		local isUsableHeld = (def ~= nil and (
			def.food ~= nil
			or def.nutrition ~= nil
			or def.armorSlot ~= nil
			or held.itemId == InventoryTypes.ItemId.Bow
			or held.itemId == InventoryTypes.ItemId.Trident
			or held.itemId == InventoryTypes.ItemId.Shield
			or held.itemId == InventoryTypes.ItemId.Potion
			or held.itemId == InventoryTypes.ItemId.SplashPotion
		)) or (offDef ~= nil and (
			offDef.food ~= nil
			or offDef.nutrition ~= nil
			or off.itemId == InventoryTypes.ItemId.Shield
		))
		local hasTargetPlayer = tostring(player:GetAttribute("_TargetPlayerName") or "") ~= ""
		touchUseBtn.Visible = isUsableHeld or hasTargetPlayer
	end
end

local function resetTouchHudInput()
	resetJoystick()
	resetHotbarTouch()
	for _, reset in holdResetters do
		reset()
	end
end

local function syncTouchHudVisibility()
	local playing = player:GetAttribute("GameMode") == "Playing"
	local touchPrimary = isTouchHudActive()
	local showTouch = playing and touchPrimary and not InventoryState.isMenuOpen() and not GuiService.MenuIsOpen
	invTouchFrame.Visible = showTouch
	touchLayer.Visible = showTouch
	syncTouchSchemeButtons()
	pcall(function()
		GuiService.TouchControlsEnabled = not (playing and touchPrimary)
	end)
	if not showTouch then
		resetTouchHudInput()
	end
end

ResponsiveUI.watchViewport(function(vpX, vpY, topSafe)
	local clusterScale = math.clamp(math.min(vpX / 680, vpY / 410), 0.72, 1.08)
	local joyScale = math.clamp(math.min(vpX / 660, vpY / 390), 0.74, 1.08)
	touchPadScale.Scale = clusterScale
	touchLeftScale.Scale = joyScale
	touchDPadScale.Scale = joyScale
	local portraitTouch = isTouchHudActive() and vpX < 540
	touchActionPad.Position = if portraitTouch then UDim2.new(1, -10, 1, -162) else UDim2.new(1, -12, 1, -18)
	touchJoyContainer.Position = if portraitTouch then UDim2.new(0, 10, 1, -162) else UDim2.new(0, 18, 1, -18)
	touchDPadContainer.Position = touchJoyContainer.Position
	touchUtilBar.Position = UDim2.new(0.5, 0, 0, math.max(8, topSafe + 4))
	syncTouchHudVisibility()
end)
ResponsiveUI.OnTouchModeChanged:Connect(function()
	rescale()
	syncTouchHudVisibility()
end)
ClientSettings.OnChanged:Connect(function(key)
	if key == "touchControlScheme" or key == "splitControls" or key == "touchscreenMode" then
		resetTouchHudInput()
		syncTouchHudVisibility()
	end
end)
InventoryState.OnSelectedSlotChanged:Connect(syncTouchSchemeButtons)
InventoryState.OnSlotChanged:Connect(function(slotIdx)
	if slotIdx == InventoryState.getSelectedSlotIndex() or slotIdx == InventoryTypes.OFFHAND_SLOT then
		syncTouchSchemeButtons()
	end
end)
player:GetAttributeChangedSignal("_TargetPlayerName"):Connect(syncTouchSchemeButtons)
InventoryState.OnMenuStateChanged:Connect(syncTouchHudVisibility)
GuiService.MenuOpened:Connect(syncTouchHudVisibility)
GuiService.MenuClosed:Connect(syncTouchHudVisibility)
UserInputService.WindowFocusReleased:Connect(resetTouchHudInput)
player.CharacterRemoving:Connect(resetTouchHudInput)
player:GetAttributeChangedSignal("GameMode"):Connect(syncTouchHudVisibility)
syncTouchHudVisibility()
