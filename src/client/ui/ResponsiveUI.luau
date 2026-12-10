--!strict
-- Responsive viewport sizing, safe-area inset helpers, auto-landscape, and cross-platform touch binding.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local ResponsiveUI = {}

-- LoadingDotsText.java:3-10 exact frame sequence and 300ms cadence.
local LOADING_DOT_FRAMES = { "O o o", "o O o", "o o O", "o O o" }
ResponsiveUI.LOADING_DOTS_INTERVAL = 0.3

local landscapeHooked = false

local function hookPlayerGuiLandscape(pg: PlayerGui)
	pcall(function()
		pg.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end)
	if landscapeHooked then
		return
	end
	landscapeHooked = true
	pg:GetPropertyChangedSignal("ScreenOrientation"):Connect(function()
		if pg.ScreenOrientation ~= Enum.ScreenOrientation.LandscapeSensor then
			pcall(function()
				pg.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
			end)
		end
	end)
end

function ResponsiveUI.enforceLandscape()
	pcall(function()
		StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end)
	local lp = Players.LocalPlayer
	if not lp then
		return
	end
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if pg then
		hookPlayerGuiLandscape(pg)
	elseif not landscapeHooked then
		task.spawn(function()
			local waited = lp:WaitForChild("PlayerGui", 10)
			if waited and waited:IsA("PlayerGui") then
				hookPlayerGuiLandscape(waited)
			end
		end)
	end
end

function ResponsiveUI.getLoadingDotsText(elapsedSec: number?): string
	local t = elapsedSec or os.clock()
	local idx = (math.floor(math.max(0, t) / ResponsiveUI.LOADING_DOTS_INTERVAL) % #LOADING_DOT_FRAMES) + 1
	return LOADING_DOT_FRAMES[idx]
end

ResponsiveUI.enforceLandscape()

local lastInputType = UserInputService:GetLastInputType()
local touchModeEvent = Instance.new("BindableEvent")
ResponsiveUI.OnTouchModeChanged = touchModeEvent.Event

local function isTouchInput(inputType: Enum.UserInputType): boolean
	return inputType == Enum.UserInputType.Touch
end

local lastTouchPrimary = UserInputService.TouchEnabled
	and (not UserInputService.MouseEnabled or isTouchInput(lastInputType))

UserInputService.LastInputTypeChanged:Connect(function(nextType: Enum.UserInputType)
	lastInputType = nextType
	local nextTouch = UserInputService.TouchEnabled
		and (not UserInputService.MouseEnabled or isTouchInput(nextType))
	if nextTouch ~= lastTouchPrimary then
		lastTouchPrimary = nextTouch
		touchModeEvent:Fire(nextTouch)
	end
end)

function ResponsiveUI.isTouchEnabled(): boolean
	return UserInputService.TouchEnabled
end

function ResponsiveUI.isTouchPrimary(): boolean
	return lastTouchPrimary
end

function ResponsiveUI.getViewport(): (number, number, number)
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	if vp.X <= 0 or vp.Y <= 0 then
		vp = Vector2.new(1280, 720)
	end

	local insetTop = GuiService:GetGuiInset().Y
	local okBar, barRect = pcall(function()
		return GuiService.TopbarInset
	end)
	if okBar and typeof(barRect) == "Rect" then
		insetTop = math.max(insetTop, barRect.Max.Y)
	end
	local topSafe = math.max(insetTop, if UserInputService.TouchEnabled then 48 else 36)
	return vp.X, vp.Y, topSafe
end

function ResponsiveUI.fitScale(
	vpX: number,
	vpY: number,
	topSafe: number,
	designW: number,
	designH: number,
	minScale: number?,
	maxScale: number?,
	padX: number?,
	padY: number?
): number
	local usableW = math.max(120, vpX - (padX or 16))
	local usableH = math.max(120, vpY - topSafe - (padY or 16))
	local raw = math.min(usableW / designW, usableH / designH)
	return math.clamp(raw, minScale or 0.35, maxScale or 1.1)
end

function ResponsiveUI.watchViewport(onChanged: (vpX: number, vpY: number, topSafe: number) -> ()): () -> ()
	local camConn: RBXScriptConnection? = nil
	local function emit()
		onChanged(ResponsiveUI.getViewport())
	end
	local function bindCamera()
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
		local cam = workspace.CurrentCamera
		if cam then
			camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(emit)
		end
		emit()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(emit)
	end)
	bindCamera()
	return emit
end

function ResponsiveUI.attachScale(
	target: GuiObject,
	computeScale: (vpX: number, vpY: number, topSafe: number) -> number
): (UIScale, () -> ())
	local scaleObj = target:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scaleObj.Parent = target
	local update = ResponsiveUI.watchViewport(function(vpX, vpY, topSafe)
		scaleObj.Scale = computeScale(vpX, vpY, topSafe)
	end)
	return scaleObj, update
end

function ResponsiveUI.attachFittedScale(
	target: GuiObject,
	designW: number,
	designH: number,
	minScale: number?,
	maxScale: number?,
	padX: number?,
	padY: number?
): (UIScale, () -> ())
	return ResponsiveUI.attachScale(target, function(vpX, vpY, topSafe)
		return ResponsiveUI.fitScale(vpX, vpY, topSafe, designW, designH, minScale, maxScale, padX, padY)
	end)
end

function ResponsiveUI.computeScrollClamp(startPos: number, dragDeltaPx: number, absCanvasSize: number, absWindowSize: number): number
	local maxScroll = math.max(0, absCanvasSize - absWindowSize)
	return math.clamp(startPos - dragDeltaPx, 0, maxScroll)
end

function ResponsiveUI.isHierarchyVisible(inst: Instance?): boolean
	local cur: Instance? = inst
	while cur do
		if cur:IsA("ScreenGui") then
			return cur.Enabled
		elseif cur:IsA("GuiObject") then
			if not cur.Visible then
				return false
			end
		end
		cur = cur.Parent
	end
	return false
end

function ResponsiveUI.wasRecentlyDragged(sf: ScrollingFrame?): boolean
	if not sf then
		return false
	end
	if sf:GetAttribute("TouchDragging") == true then
		return true
	end
	local endedAt = tonumber(sf:GetAttribute("TouchDragEndAt")) or 0
	return (os.clock() - endedAt) < 0.16
end

local function findManagedScrollAncestor(inst: Instance?): ScrollingFrame?
	local cur = inst and inst.Parent
	while cur do
		if cur:IsA("ScrollingFrame") and cur:GetAttribute("TouchScrollManaged") == true then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

function ResponsiveUI.enableTouchScroll(
	sf: ScrollingFrame,
	onScrollChange: (() -> ())?,
	canScrollFn: (() -> boolean)?
)
	if sf:GetAttribute("TouchScrollManaged") == true then
		return
	end
	sf:SetAttribute("TouchScrollManaged", true)
	sf:SetAttribute("TouchDragging", false)
	sf:SetAttribute("TouchDragEndAt", 0)

	local activeInput: InputObject? = nil
	local startPos = Vector2.zero
	local lastPos = Vector2.zero
	local lastSampleAt = 0
	local startCanvas = Vector2.zero
	local dragging = false
	local vel = Vector2.zero
	local coastConn: RBXScriptConnection? = nil

	local function stopCoast()
		vel = Vector2.zero
		if coastConn then
			coastConn:Disconnect()
			coastConn = nil
		end
	end

	local function getAxes(): (boolean, boolean)
		local dir = sf.ScrollingDirection
		local allowX = dir == Enum.ScrollingDirection.X or dir == Enum.ScrollingDirection.XY
		local allowY = dir == Enum.ScrollingDirection.Y or dir == Enum.ScrollingDirection.XY
		return allowX, allowY
	end

	local function canInteractAt(screenPos: Vector2): boolean
		if not ResponsiveUI.isHierarchyVisible(sf) then
			return false
		end
		if canScrollFn and not canScrollFn() then
			return false
		end
		local sg = sf:FindFirstAncestorOfClass("ScreenGui")
		local igInset = sg ~= nil and sg.IgnoreGuiInset == true
		return ResponsiveUI.isPointInGui(sf, screenPos, igInset, true)
	end

	local function applyDrag(curPos: Vector2)
		local delta = curPos - startPos
		local allowX, allowY = getAxes()
		local nextX = if allowX
			then ResponsiveUI.computeScrollClamp(startCanvas.X, delta.X, sf.AbsoluteCanvasSize.X, sf.AbsoluteWindowSize.X)
			else sf.CanvasPosition.X
		local nextY = if allowY
			then ResponsiveUI.computeScrollClamp(startCanvas.Y, delta.Y, sf.AbsoluteCanvasSize.Y, sf.AbsoluteWindowSize.Y)
			else sf.CanvasPosition.Y
		sf.CanvasPosition = Vector2.new(nextX, nextY)
		if onScrollChange then
			onScrollChange()
		end
	end

	local function beginDragIfReady(curPos: Vector2)
		if dragging then
			return
		end
		local delta = curPos - startPos
		local allowX, allowY = getAxes()
		local travel = 0
		if allowY and allowX then
			travel = delta.Magnitude
		elseif allowY then
			travel = math.abs(delta.Y)
		elseif allowX then
			travel = math.abs(delta.X)
		end
		if travel >= 6 then
			dragging = true
			sf:SetAttribute("TouchDragging", true)
			sf.ScrollingEnabled = false
		end
	end

	local function finishDrag(endPos: Vector2)
		local wasDragging = dragging
		activeInput = nil
		dragging = false
		sf:SetAttribute("TouchDragging", false)
		sf.ScrollingEnabled = true
		if not wasDragging then
			return
		end
		sf:SetAttribute("TouchDragEndAt", os.clock())
		applyDrag(endPos)

		local allowX, allowY = getAxes()
		local vx = if allowX then vel.X else 0
		local vy = if allowY then vel.Y else 0
		if math.abs(vx) < 25 and math.abs(vy) < 25 then
			return
		end
		stopCoast()
		vel = Vector2.new(vx, vy)
		coastConn = RunService.RenderStepped:Connect(function(dt)
			if not ResponsiveUI.isHierarchyVisible(sf) then
				stopCoast()
				return
			end
			local decay = math.exp(-7 * dt)
			vel *= decay
			if vel.Magnitude < 12 then
				stopCoast()
				return
			end
			local cur = sf.CanvasPosition
			local maxX = math.max(0, sf.AbsoluteCanvasSize.X - sf.AbsoluteWindowSize.X)
			local maxY = math.max(0, sf.AbsoluteCanvasSize.Y - sf.AbsoluteWindowSize.Y)
			local nx = if allowX then math.clamp(cur.X - vel.X * dt, 0, maxX) else cur.X
			local ny = if allowY then math.clamp(cur.Y - vel.Y * dt, 0, maxY) else cur.Y
			sf.CanvasPosition = Vector2.new(nx, ny)
			if onScrollChange then
				onScrollChange()
			end
		end)
	end

	local conns: { RBXScriptConnection } = {}
	table.insert(conns, UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if activeInput ~= nil then
			return
		end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		if not canInteractAt(pos) then
			return
		end
		stopCoast()
		activeInput = input
		startPos = pos
		lastPos = pos
		lastSampleAt = os.clock()
		startCanvas = sf.CanvasPosition
		dragging = false
	end))

	local function handleMove(input: InputObject)
		if activeInput ~= input then
			return
		end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		local now = os.clock()
		local dt = math.max(0.008, now - lastSampleAt)
		vel = (pos - lastPos) / dt
		lastPos = pos
		lastSampleAt = now
		beginDragIfReady(pos)
		if dragging then
			applyDrag(pos)
		end
	end

	table.insert(conns, UserInputService.TouchMoved:Connect(handleMove))
	table.insert(conns, UserInputService.InputChanged:Connect(handleMove))

	local function handleEnd(input: InputObject)
		if activeInput == input then
			finishDrag(Vector2.new(input.Position.X, input.Position.Y))
		end
	end

	table.insert(conns, UserInputService.TouchEnded:Connect(handleEnd))
	table.insert(conns, UserInputService.InputEnded:Connect(handleEnd))
	table.insert(conns, sf.Destroying:Connect(function()
		stopCoast()
		for _, c in conns do
			c:Disconnect()
		end
	end))
end

function ResponsiveUI.bindActivate(
	btn: GuiButton,
	onPrimary: (pos: Vector2?) -> (),
	onSecondary: (() -> ())?
)
	btn.Activated:Connect(function(inputObj: InputObject)
		local ancSf = findManagedScrollAncestor(btn)
		if ancSf and ResponsiveUI.wasRecentlyDragged(ancSf) then
			return
		end
		local pos = if inputObj then Vector2.new(inputObj.Position.X, inputObj.Position.Y) else nil
		onPrimary(pos)
	end)
	if onSecondary then
		btn.MouseButton2Click:Connect(onSecondary)
	end
end

function ResponsiveUI.isPointInGui(
	guiObj: GuiObject,
	pos: Vector2,
	_ignoreInset: boolean?,
	fromInputObject: boolean?
): boolean
	if not guiObj.Visible then
		return false
	end
	local px = pos.X
	local py = pos.Y
	-- GuiObject.AbsolutePosition and InputObject.Position are both viewport-inset-adjusted
	-- regardless of ScreenGui.IgnoreGuiInset; only UserInputService:GetMouseLocation() includes inset.
	if not fromInputObject then
		local inset = GuiService:GetGuiInset()
		px -= inset.X
		py -= inset.Y
	end
	local absPos = guiObj.AbsolutePosition
	local absSize = guiObj.AbsoluteSize
	return px >= absPos.X and px <= (absPos.X + absSize.X) and py >= absPos.Y and py <= (absPos.Y + absSize.Y)
end

export type TopbarBounds = {
	minY: number,
	maxX: number,
	width: number,
	height: number,
}

local function readTopbarBounds(): TopbarBounds?
	local okBar, barRect = pcall(function()
		return GuiService.TopbarInset
	end)
	if okBar and typeof(barRect) == "Rect" and barRect.Width > 0 and barRect.Height > 0 then
		return {
			minY = barRect.Min.Y,
			maxX = barRect.Max.X,
			width = barRect.Width,
			height = barRect.Height,
		}
	end
	return nil
end

function ResponsiveUI.getTopRightHudLayout(
	vpX: number,
	vpY: number,
	topSafe: number,
	baseWidth: number,
	pillHeight: number,
	compactOverride: boolean?,
	barBoundsOverride: TopbarBounds?
): (number, number, number)
	local compact = if compactOverride ~= nil
		then compactOverride
		else (vpX < 920 or vpY < 520 or ResponsiveUI.isTouchEnabled())
	if not compact then
		local rightPad = 16
		local sTop = math.clamp((vpX - rightPad * 2) / math.max(1, baseWidth), 0.72, 1)
		return 14, rightPad, sTop
	end

	local barBounds = barBoundsOverride or readTopbarBounds()
	local hasBarBounds = barBounds ~= nil and barBounds.width > 0 and barBounds.height >= 24
	local rightPad = 6
	if hasBarBounds and barBounds then
		local rightEdge = math.min(vpX - 4, barBounds.maxX - 4)
		rightPad = math.clamp(math.round(vpX - rightEdge), 4, 36)
	end
	local sTop = math.clamp((vpX - rightPad * 2) / math.max(1, baseWidth), 0.72, 0.88)
	local scaledW = baseWidth * sTop
	local scaledH = pillHeight * sTop
	local topY = 6
	if hasBarBounds and barBounds then
		if barBounds.width >= scaledW + 8 then
			topY = math.clamp(
				math.floor(barBounds.minY + math.max(4, (barBounds.height - scaledH) * 0.5)),
				4,
				math.max(6, math.floor(topSafe - scaledH))
			)
		else
			-- Drop below topbar inset when horizontal safe slot is narrower than the HUD pills
			rightPad = 6
			topY = topSafe + 2
		end
	end
	return topY, rightPad, sTop
end

return ResponsiveUI
