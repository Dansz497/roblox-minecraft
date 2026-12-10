--!strict
-- HudNotifications.luau
-- Unified top-left backgroundless notification feed placed below the HUD coordinate readout.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ResponsiveUI = require(script.Parent:WaitForChild("ResponsiveUI"))

local HudNotifications = {}

export type NotificationLayout = {
	x: number,
	y: number,
	width: number,
	textSize: number,
}

type NotificationItem = {
	row: Frame,
	mainLbl: TextLabel,
	shadowLbl: TextLabel,
	stroke: UIStroke,
	message: string,
	expiresAt: number,
}

local DEFAULT_DURATION = 3.2
local FADE_SECONDS = 0.45
local MAX_VISIBLE_ITEMS = 4
local COLOR_WHITE = Color3.fromRGB(255, 255, 255)
local COLOR_SHADOW = Color3.fromRGB(16, 16, 16)

local hudAnchorActive = false
local hudAnchorLeftPx = 0
local hudAnchorBottomPx = 0

local screenGui: ScreenGui? = nil
local feedHolder: Frame? = nil
local currentTextSize = 15
local layoutOrderCounter = 0
local activeItems: { NotificationItem } = {}
local heartbeatBound = false

function HudNotifications.computeLayout(
	vpX: number,
	vpY: number,
	topSafe: number,
	hudActive: boolean,
	hudLeftPx: number,
	hudBottomPx: number
): NotificationLayout
	local compact = vpX < 920 or vpY < 520 or ResponsiveUI.isTouchEnabled()
	local x = if hudActive and hudLeftPx > 0 then hudLeftPx elseif compact then 10 else 12
	local y = if hudActive and hudBottomPx > 0 then hudBottomPx else (topSafe + 8)
	local maxFitW = math.max(140, vpX - x - 12)
	local width = math.clamp(math.floor(vpX * 0.45), 140, math.min(440, maxFitW))
	local textSize = if vpX < 640 or vpY < 420 then 13 elseif vpX < 920 then 14 else 15
	return {
		x = x,
		y = y,
		width = width,
		textSize = textSize,
	}
end

local function applyFeedLayout()
	local holder = feedHolder
	if not holder then
		return
	end
	local vpX, vpY, topSafe = ResponsiveUI.getViewport()
	local layout = HudNotifications.computeLayout(
		vpX,
		vpY,
		topSafe,
		hudAnchorActive,
		hudAnchorLeftPx,
		hudAnchorBottomPx
	)
	holder.Position = UDim2.fromOffset(layout.x, layout.y)
	holder.Size = UDim2.fromOffset(layout.width, 0)
	if currentTextSize ~= layout.textSize then
		currentTextSize = layout.textSize
		for _, item in activeItems do
			item.mainLbl.TextSize = currentTextSize
			item.shadowLbl.TextSize = currentTextSize
		end
	end
end

local function bindHeartbeat()
	if heartbeatBound then
		return
	end
	heartbeatBound = true
	RunService.Heartbeat:Connect(function()
		if #activeItems == 0 then
			return
		end
		local now = os.clock()
		for i = #activeItems, 1, -1 do
			local item = activeItems[i]
			local remaining = item.expiresAt - now
			if remaining <= 0 then
				item.row:Destroy()
				table.remove(activeItems, i)
			elseif remaining < FADE_SECONDS then
				local fadeAlpha = 1 - (remaining / FADE_SECONDS)
				item.mainLbl.TextTransparency = fadeAlpha
				item.shadowLbl.TextTransparency = 0.25 + 0.75 * fadeAlpha
				item.stroke.Transparency = 0.35 + 0.65 * fadeAlpha
			else
				item.mainLbl.TextTransparency = 0
				item.shadowLbl.TextTransparency = 0.25
				item.stroke.Transparency = 0.35
			end
		end
	end)
end

local function ensureGui(): Frame?
	if feedHolder and feedHolder.Parent then
		return feedHolder
	end
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return nil
	end
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui") or localPlayer:WaitForChild("PlayerGui", 5)
	if not playerGui then
		return nil
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BloxcraftNotificationsGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 40
	gui.Parent = playerGui
	screenGui = gui

	local holder = Instance.new("Frame")
	holder.Name = "NotificationsFeed"
	holder.AnchorPoint = Vector2.new(0, 0)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Active = false
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.Size = UDim2.fromOffset(360, 0)
	holder.ZIndex = 90
	holder.Parent = gui
	feedHolder = holder

	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	listLayout.Padding = UDim.new(0, 3)
	listLayout.Parent = holder

	ResponsiveUI.watchViewport(applyFeedLayout)
	bindHeartbeat()
	applyFeedLayout()
	return holder
end

local function makeTextLayer(
	parent: Frame,
	message: string,
	color: Color3,
	pos: UDim2,
	z: number,
	transparency: number
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Position = pos
	lbl.Size = UDim2.new(1, 0, 0, 0)
	lbl.AutomaticSize = Enum.AutomaticSize.Y
	lbl.BackgroundTransparency = 1
	lbl.BorderSizePixel = 0
	lbl.Font = Enum.Font.Code
	lbl.Text = message
	lbl.TextColor3 = color
	lbl.TextTransparency = transparency
	lbl.TextSize = currentTextSize
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Top
	lbl.TextWrapped = true
	lbl.Active = false
	lbl.ZIndex = z
	lbl.Parent = parent
	return lbl
end

--[[
	Update the coordinate HUD anchor reported by HUD.client.luau so active
	notifications always stack cleanly below coordinates without overlapping.
]]
function HudNotifications.setHudAnchor(active: boolean, leftPx: number, bottomPx: number)
	if hudAnchorActive == active and hudAnchorLeftPx == leftPx and hudAnchorBottomPx == bottomPx then
		return
	end
	hudAnchorActive = active
	hudAnchorLeftPx = leftPx
	hudAnchorBottomPx = bottomPx
	applyFeedLayout()
end

--[[
	Display a backgroundless notification message in the top-left feed below coordinates.
]]
function HudNotifications.show(message: string, color: Color3?, durationSec: number?)
	if message == "" then
		return
	end
	local holder = ensureGui()
	if not holder then
		return
	end

	local dur = durationSec or DEFAULT_DURATION
	local now = os.clock()
	local textColor = color or COLOR_WHITE

	local latest = activeItems[#activeItems]
	if latest and latest.message == message then
		latest.expiresAt = now + dur
		latest.mainLbl.TextColor3 = textColor
		latest.mainLbl.TextTransparency = 0
		latest.shadowLbl.TextTransparency = 0.25
		latest.stroke.Transparency = 0.35
		return
	end

	while #activeItems >= MAX_VISIBLE_ITEMS do
		local oldest = table.remove(activeItems, 1)
		if oldest then
			oldest.row:Destroy()
		end
	end

	layoutOrderCounter += 1
	local row = Instance.new("Frame")
	row.Name = "NotificationItem"
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.Active = false
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.Size = UDim2.new(1, 0, 0, 0)
	row.LayoutOrder = layoutOrderCounter
	row.ZIndex = 90
	row.Parent = holder

	local shadowLbl = makeTextLayer(row, message, COLOR_SHADOW, UDim2.fromOffset(1, 1), 90, 0.25)
	local mainLbl = makeTextLayer(row, message, textColor, UDim2.fromOffset(0, 0), 91, 0)

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = COLOR_SHADOW
	stroke.Thickness = 1
	stroke.Transparency = 0.35
	stroke.Parent = mainLbl

	table.insert(activeItems, {
		row = row,
		mainLbl = mainLbl,
		shadowLbl = shadowLbl,
		stroke = stroke,
		message = message,
		expiresAt = now + dur,
	})
end

return HudNotifications
