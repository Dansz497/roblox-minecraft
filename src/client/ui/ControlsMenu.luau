--!strict
-- Minecraft-authentic Controls, Mouse Settings, and Key Binds menu controller.
-- Reused by Main Menu (Options...) and Pause Menu (Settings -> Controls...).
local UserInputService = game:GetService("UserInputService")

local ClientSettings = require(script.Parent.Parent:WaitForChild("state"):WaitForChild("ClientSettings"))
local McTexturePack = require(script.Parent.Parent:WaitForChild("textures"):WaitForChild("McTexturePack"))
local ResponsiveUI = require(script.Parent:WaitForChild("ResponsiveUI"))

export type ControlsPage = "Controls" | "MouseSettings" | "KeyBinds"

export type MountOptions = {
	baseZIndex: number?,
	extraCancelTargets: { GuiObject }?,
	onClose: () -> (),
	onPageChanged: ((page: ControlsPage, title: string) -> ())?,
}

export type ControlsController = {
	open: (page: ControlsPage?) -> (),
	getPage: () -> ControlsPage,
	cancelCapture: () -> (),
	destroy: () -> (),
}

local C_BLACK = Color3.fromRGB(0, 0, 0)
local C_WHITE = Color3.fromRGB(255, 255, 255)
local C_GRAY_TEXT = Color3.fromRGB(165, 165, 165)
local C_SUB_TEXT = Color3.fromRGB(185, 185, 185)
local C_BTN = Color3.fromRGB(115, 115, 115)
local C_BTN_HOVER = Color3.fromRGB(130, 145, 178)
local C_BTN_DISABLED = Color3.fromRGB(72, 72, 72)
local C_GREEN = Color3.fromRGB(60, 133, 39)
local C_GREEN_HI = Color3.fromRGB(98, 178, 70)
local C_GREEN_LO = Color3.fromRGB(36, 86, 22)
local C_LIST_BG = Color3.fromRGB(16, 16, 16)
local C_ROW_BG = Color3.fromRGB(48, 48, 48)
local C_GOLD = Color3.fromRGB(252, 209, 22)
local C_YELLOW = Color3.fromRGB(255, 255, 85)
local C_RED = Color3.fromRGB(255, 85, 85)
local C_DARK_STROKE = Color3.fromRGB(80, 80, 80)

local FONT_PIXEL = Enum.Font.Code

local PAGE_TITLES: { [ControlsPage]: string } = {
	Controls = "Controls",
	MouseSettings = "Mouse Settings",
	KeyBinds = "Key Binds",
}

local TOUCH_MODE_ORDER: { ClientSettings.TouchscreenMode } = { "auto", "on", "off" }
local TOUCH_MODE_LABELS: { [string]: string } = {
	auto = "Auto",
	on = "ON",
	off = "OFF",
}

local TOUCH_SCHEME_ORDER: { ClientSettings.TouchControlScheme } = {
	"joystick_crosshair",
	"joystick_tap",
	"dpad_tap",
}
local TOUCH_SCHEME_LABELS: { [string]: string } = {
	joystick_crosshair = "Joy+Cross",
	joystick_tap = "Joy+Tap",
	dpad_tap = "D-Pad+Tap",
}
local TOUCH_SCHEME_SUBTITLES: { [string]: string } = {
	joystick_crosshair = "Bedrock: Joystick & Aim Crosshair (dedicated buttons)",
	joystick_tap = "Bedrock: Joystick & Tap to Interact (tap/hold world)",
	dpad_tap = "Bedrock: D-Pad & Tap to Interact (4-way D-Pad + tap)",
}

local function addStroke(parent: GuiObject, color: Color3, thickness: number)
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = parent
	return st
end

local function makeBevel(frame: Frame | TextButton, bg: Color3, hi: Color3, lo: Color3, outer: Color3?, zBase: number)
	frame.BackgroundColor3 = bg
	frame.BorderSizePixel = 0
	if outer then
		addStroke(frame, outer, 2)
	end
	local top = Instance.new("Frame")
	top.Size = UDim2.new(1, 0, 0, 2)
	top.BackgroundColor3 = hi
	top.BorderSizePixel = 0
	top.ZIndex = zBase
	top.Parent = frame

	local left = Instance.new("Frame")
	left.Size = UDim2.new(0, 2, 1, 0)
	left.BackgroundColor3 = hi
	left.BorderSizePixel = 0
	left.ZIndex = zBase
	left.Parent = frame

	local bottom = Instance.new("Frame")
	bottom.AnchorPoint = Vector2.new(0, 1)
	bottom.Position = UDim2.fromScale(0, 1)
	bottom.Size = UDim2.new(1, 0, 0, 2)
	bottom.BackgroundColor3 = lo
	bottom.BorderSizePixel = 0
	bottom.ZIndex = zBase
	bottom.Parent = frame

	local right = Instance.new("Frame")
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.fromScale(1, 0)
	right.Size = UDim2.new(0, 2, 1, 0)
	right.BackgroundColor3 = lo
	right.BorderSizePixel = 0
	right.ZIndex = zBase
	right.Parent = frame
end

local function makeLabel(
	parent: Instance,
	text: string,
	pos: UDim2,
	size: UDim2,
	color: Color3,
	textSize: number,
	align: Enum.TextXAlignment,
	z: number
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Position = pos
	lbl.Size = size
	lbl.BackgroundTransparency = 1
	lbl.Font = FONT_PIXEL
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextSize = textSize
	lbl.TextXAlignment = align
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.ZIndex = z
	lbl.Parent = parent
	return lbl
end

local function makeButton(
	parent: Instance,
	text: string,
	pos: UDim2,
	size: UDim2,
	style: "Dark" | "Green" | "Disabled",
	textSize: number,
	z: number,
	textColorOverride: Color3?
): (TextButton, TextLabel)
	local base = if style == "Green"
		then C_GREEN
		elseif style == "Disabled" then C_BTN_DISABLED
		else C_BTN
	local hover = if style == "Green"
		then C_GREEN_HI
		elseif style == "Disabled" then C_BTN_DISABLED
		else C_BTN_HOVER
	local hi = if style == "Green"
		then C_GREEN_HI
		elseif style == "Disabled" then Color3.fromRGB(95, 95, 95)
		else Color3.fromRGB(165, 165, 165)
	local lo = if style == "Green"
		then C_GREEN_LO
		elseif style == "Disabled" then Color3.fromRGB(45, 45, 45)
		else Color3.fromRGB(68, 68, 68)

	local btn = Instance.new("TextButton")
	btn.Position = pos
	btn.Size = size
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = z
	btn.Parent = parent

	local texBg: ImageLabel? = nil
	if style == "Dark" then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.ZIndex = z + 1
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
		makeBevel(btn, base, hi, lo, C_BLACK, z + 1)
	end

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = FONT_PIXEL
	lbl.Text = text
	lbl.TextSize = textSize
	lbl.TextColor3 = textColorOverride or (if style == "Disabled" then C_GRAY_TEXT else C_WHITE)
	lbl.ZIndex = z + 2
	lbl.Parent = btn

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(35, 35, 35)
	st.Thickness = 1.3
	st.Parent = lbl

	if style ~= "Disabled" then
		btn.MouseEnter:Connect(function()
			if texBg then
				McTexturePack.applyWidgetButton(texBg, "hover")
			else
				btn.BackgroundColor3 = hover
			end
			if not textColorOverride then
				lbl.TextColor3 = C_GOLD
			end
		end)
		btn.MouseLeave:Connect(function()
			if texBg then
				McTexturePack.applyWidgetButton(texBg, "normal")
			else
				btn.BackgroundColor3 = base
			end
			lbl.TextColor3 = textColorOverride or C_WHITE
		end)
	end

	return btn, lbl
end

local ControlsMenu = {}

function ControlsMenu.mount(parent: Frame, opts: MountOptions): ControlsController
	local zBase = opts.baseZIndex or 20
	local currentPage: ControlsPage = "Controls"
	local capturingAction: ClientSettings.BindActionId? = nil
	local captureArmedAt = 0
	local destroyed = false
	local interactiveCancelTargets: { GuiObject } = {}

	local root = Instance.new("Frame")
	root.Name = "ControlsMenuRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.ZIndex = zBase
	root.Parent = parent

	local hintLbl = makeLabel(
		root,
		"",
		UDim2.fromOffset(4, 0),
		UDim2.new(1, -8, 0, 18),
		C_GOLD,
		13,
		Enum.TextXAlignment.Center,
		zBase + 2
	)
	hintLbl.Visible = false

	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Position = UDim2.fromOffset(0, 0)
	scrollFrame.Size = UDim2.new(1, 0, 1, -46)
	scrollFrame.BackgroundColor3 = C_LIST_BG
	scrollFrame.BorderSizePixel = 0
	scrollFrame.ScrollBarThickness = 6
	scrollFrame.ScrollBarImageColor3 = Color3.fromRGB(160, 160, 160)
	scrollFrame.CanvasSize = UDim2.fromOffset(0, 0)
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.ZIndex = zBase + 1
	scrollFrame.Parent = root
	addStroke(scrollFrame, C_BLACK, 2)

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 5)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scrollFrame

	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 6)
	listPad.PaddingBottom = UDim.new(0, 6)
	listPad.PaddingLeft = UDim.new(0, 6)
	listPad.PaddingRight = UDim.new(0, 6)
	listPad.Parent = scrollFrame

	ResponsiveUI.enableTouchScroll(scrollFrame, nil, function()
		return not destroyed and ResponsiveUI.isHierarchyVisible(scrollFrame)
	end)

	local footer = Instance.new("Frame")
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.fromScale(0, 1)
	footer.Size = UDim2.new(1, 0, 0, 40)
	footer.BackgroundTransparency = 1
	footer.ZIndex = zBase + 1
	footer.Parent = root

	local function clearFrameChildren(container: Instance)
		for _, child in container:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function setCapturing(actionId: ClientSettings.BindActionId?)
		capturingAction = actionId
		captureArmedAt = os.clock()
		ClientSettings.setCapturingBind(actionId ~= nil)
		if actionId then
			hintLbl.Text = "Press any Key or Mouse Button (Esc / Right-Click = Clear)"
			hintLbl.Visible = true
			scrollFrame.Position = UDim2.fromOffset(0, 20)
			scrollFrame.Size = UDim2.new(1, 0, 1, -66)
		else
			hintLbl.Visible = false
			scrollFrame.Position = UDim2.fromOffset(0, 0)
			scrollFrame.Size = UDim2.new(1, 0, 1, -46)
		end
	end

	local render: () -> ()

	local function cycleTouchMode()
		local cur = tostring(ClientSettings.get("touchscreenMode") or "auto")
		local nextIdx = 1
		for i, v in TOUCH_MODE_ORDER do
			if v == cur then
				nextIdx = (i % #TOUCH_MODE_ORDER) + 1
				break
			end
		end
		ClientSettings.set("touchscreenMode", TOUCH_MODE_ORDER[nextIdx])
	end

	local function cycleTouchScheme()
		local cur = ClientSettings.getTouchControlScheme()
		local nextIdx = 1
		for i, v in TOUCH_SCHEME_ORDER do
			if v == cur then
				nextIdx = (i % #TOUCH_SCHEME_ORDER) + 1
				break
			end
		end
		ClientSettings.set("touchControlScheme", TOUCH_SCHEME_ORDER[nextIdx])
	end

	local function addToggleRow(title: string, subtitle: string, buttonText: string, activeGreen: boolean, onClick: () -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -2, 0, 46)
		row.BackgroundColor3 = C_ROW_BG
		row.BorderSizePixel = 0
		row.ZIndex = zBase + 2
		row.Parent = scrollFrame
		addStroke(row, C_DARK_STROKE, 1)

		makeLabel(row, title, UDim2.fromOffset(10, 3), UDim2.new(1, -138, 0, 20), C_WHITE, 15, Enum.TextXAlignment.Left, zBase + 3)
		makeLabel(row, subtitle, UDim2.fromOffset(10, 23), UDim2.new(1, -138, 0, 18), C_SUB_TEXT, 12, Enum.TextXAlignment.Left, zBase + 3)

		local btn = makeButton(row, buttonText, UDim2.new(1, -120, 0, 7), UDim2.fromOffset(112, 32), if activeGreen then "Green" else "Dark", 15, zBase + 3)
		btn.Activated:Connect(function()
			onClick()
			render()
		end)
	end

	local function addStepperRow(title: string, subtitle: string, valueStr: string, onMinus: () -> (), onPlus: () -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -2, 0, 46)
		row.BackgroundColor3 = C_ROW_BG
		row.BorderSizePixel = 0
		row.ZIndex = zBase + 2
		row.Parent = scrollFrame
		addStroke(row, C_DARK_STROKE, 1)

		makeLabel(row, title, UDim2.fromOffset(10, 3), UDim2.new(1, -210, 0, 20), C_WHITE, 15, Enum.TextXAlignment.Left, zBase + 3)
		makeLabel(row, subtitle, UDim2.fromOffset(10, 23), UDim2.new(1, -210, 0, 18), C_SUB_TEXT, 12, Enum.TextXAlignment.Left, zBase + 3)

		local minusBtn = makeButton(row, "-", UDim2.new(1, -196, 0, 7), UDim2.fromOffset(36, 32), "Dark", 18, zBase + 3)
		makeLabel(row, valueStr, UDim2.new(1, -158, 0, 0), UDim2.fromOffset(112, 46), C_GOLD, 14, Enum.TextXAlignment.Center, zBase + 3)
		local plusBtn = makeButton(row, "+", UDim2.new(1, -44, 0, 7), UDim2.fromOffset(36, 32), "Dark", 18, zBase + 3)

		minusBtn.Activated:Connect(function()
			onMinus()
			render()
		end)
		plusBtn.Activated:Connect(function()
			onPlus()
			render()
		end)
	end

	local function buildControlsPage()
		-- Top paired buttons matching Minecraft ControlsScreen (Mouse Settings... | Key Binds...)
		local navRow = Instance.new("Frame")
		navRow.Size = UDim2.new(1, -2, 0, 42)
		navRow.BackgroundTransparency = 1
		navRow.ZIndex = zBase + 2
		navRow.Parent = scrollFrame

		local mouseBtn = makeButton(navRow, "Mouse Settings...", UDim2.fromOffset(0, 2), UDim2.new(0.5, -4, 0, 36), "Dark", 16, zBase + 3)
		local keysBtn = makeButton(navRow, "Key Binds...", UDim2.new(0.5, 4, 0, 2), UDim2.new(0.5, -4, 0, 36), "Dark", 16, zBase + 3)

		mouseBtn.Activated:Connect(function()
			currentPage = "MouseSettings"
			render()
		end)
		keysBtn.Activated:Connect(function()
			currentPage = "KeyBinds"
			render()
		end)

		local toggleCrouch = ClientSettings.get("toggleCrouch") == true
		addToggleRow(
			"Sneak",
			"Minecraft default: Hold",
			if toggleCrouch then "Toggle" else "Hold",
			toggleCrouch,
			function()
				ClientSettings.set("toggleCrouch", not toggleCrouch)
			end
		)

		local toggleSprint = ClientSettings.get("toggleSprint") == true
		addToggleRow(
			"Sprint",
			"Minecraft default: Hold",
			if toggleSprint then "Toggle" else "Hold",
			toggleSprint,
			function()
				ClientSettings.set("toggleSprint", not toggleSprint)
			end
		)

		local autoJump = ClientSettings.get("autoJump") == true
		addToggleRow(
			"Auto-Jump",
			"Jump automatically over 1-block steps (Default: OFF)",
			if autoJump then "ON" else "OFF",
			autoJump,
			function()
				ClientSettings.set("autoJump", not autoJump)
			end
		)

		local dblTap = ClientSettings.get("doubleTapSprint") ~= false
		addToggleRow(
			"Double-Tap Forward Sprint",
			"Tap Walk Forwards twice to sprint (Default: ON)",
			if dblTap then "ON" else "OFF",
			dblTap,
			function()
				ClientSettings.set("doubleTapSprint", not dblTap)
			end
		)

		local tMode = tostring(ClientSettings.get("touchscreenMode") or "auto")
		addToggleRow(
			"Touchscreen Mode",
			"Container tap-hold-slide gestures (Default: Auto)",
			TOUCH_MODE_LABELS[tMode] or "Auto",
			tMode == "on",
			cycleTouchMode
		)

		local tScheme = ClientSettings.getTouchControlScheme()
		addToggleRow(
			"Touch Control Mode",
			TOUCH_SCHEME_SUBTITLES[tScheme] or "Bedrock Phone touch control scheme",
			TOUCH_SCHEME_LABELS[tScheme] or "Joy+Cross",
			tScheme ~= "joystick_crosshair",
			cycleTouchScheme
		)

		local splitCtrl = ClientSettings.get("splitControls") == true
		local sprintOnJoystick = ClientSettings.get("sprintOnJoystick") == true
		addToggleRow(
			"Sprint Using the Joystick",
			"Push the joystick fully forward to sprint",
			if sprintOnJoystick then "ON" else "OFF",
			sprintOnJoystick,
			function()
				ClientSettings.set("sprintOnJoystick", not sprintOnJoystick)
			end
		)

		local splitForced = tScheme == "joystick_crosshair"
		addToggleRow(
			"Split Controls",
			if splitForced then "Always active in Joystick & Aim Crosshair" else "Center crosshair aim on Tap to Interact schemes",
			if splitForced or splitCtrl then "ON" else "OFF",
			splitForced or splitCtrl,
			function()
				if not splitForced then
					ClientSettings.set("splitControls", not splitCtrl)
				end
			end
		)

		local doneBtn = makeButton(footer, "Done", UDim2.new(0.5, -100, 0, 4), UDim2.fromOffset(200, 34), "Green", 16, zBase + 3)
		doneBtn.Activated:Connect(function()
			setCapturing(nil)
			opts.onClose()
		end)
	end

	local function buildMouseSettingsPage()
		local sens = tonumber(ClientSettings.get("mouseSensitivity")) or 1.0
		addStepperRow(
			"Sensitivity",
			"Camera turn speed (Default: 100% / 1.0x)",
			string.format("%d%% (%.1fx)", math.round(sens * 100), sens),
			function()
				ClientSettings.set("mouseSensitivity", math.max(0.2, math.round((sens - 0.1) * 10) / 10))
			end,
			function()
				ClientSettings.set("mouseSensitivity", math.min(2.0, math.round((sens + 0.1) * 10) / 10))
			end
		)

		local wheelSens = tonumber(ClientSettings.get("mouseWheelSensitivity")) or 1.0
		addStepperRow(
			"Scroll Sensitivity",
			"Hotbar wheel scroll rate (Default: 1.00x)",
			string.format("%.2fx", wheelSens),
			function()
				ClientSettings.set("mouseWheelSensitivity", math.max(0.5, math.round((wheelSens - 0.25) * 100) / 100))
			end,
			function()
				ClientSettings.set("mouseWheelSensitivity", math.min(3.0, math.round((wheelSens + 0.25) * 100) / 100))
			end
		)

		local discrete = ClientSettings.get("discreteMouseScroll") == true
		addToggleRow(
			"Discrete Scrolling",
			"Always step 1 hotbar slot per wheel notch (Default: OFF)",
			if discrete then "ON" else "OFF",
			discrete,
			function()
				ClientSettings.set("discreteMouseScroll", not discrete)
			end
		)

		local tMode = tostring(ClientSettings.get("touchscreenMode") or "auto")
		addToggleRow(
			"Touchscreen Mode",
			"Container tap-hold-slide gestures (Default: Auto)",
			TOUCH_MODE_LABELS[tMode] or "Auto",
			tMode == "on",
			cycleTouchMode
		)

		local tScheme = ClientSettings.getTouchControlScheme()
		addToggleRow(
			"Touch Control Mode",
			TOUCH_SCHEME_SUBTITLES[tScheme] or "Bedrock Phone touch control scheme",
			TOUCH_SCHEME_LABELS[tScheme] or "Joy+Cross",
			tScheme ~= "joystick_crosshair",
			cycleTouchScheme
		)

		local splitCtrl = ClientSettings.get("splitControls") == true
		local splitForced = tScheme == "joystick_crosshair"
		addToggleRow(
			"Split Controls",
			if splitForced then "Always active in Joystick & Aim Crosshair" else "Center crosshair aim on Tap to Interact schemes",
			if splitForced or splitCtrl then "ON" else "OFF",
			splitForced or splitCtrl,
			function()
				if not splitForced then
					ClientSettings.set("splitControls", not splitCtrl)
				end
			end
		)

		local doneBtn = makeButton(footer, "Done", UDim2.new(0.5, -100, 0, 4), UDim2.fromOffset(200, 34), "Green", 16, zBase + 3)
		doneBtn.Activated:Connect(function()
			setCapturing(nil)
			currentPage = "Controls"
			render()
		end)
	end

	local function buildKeyBindsPage()
		table.clear(interactiveCancelTargets)

		for _, category in ClientSettings.KEYBIND_CATEGORIES do
			local catHeader = Instance.new("Frame")
			catHeader.Size = UDim2.new(1, -2, 0, 26)
			catHeader.BackgroundColor3 = Color3.fromRGB(28, 28, 28)
			catHeader.BorderSizePixel = 0
			catHeader.ZIndex = zBase + 2
			catHeader.Parent = scrollFrame
			makeLabel(catHeader, category, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C_GOLD, 15, Enum.TextXAlignment.Center, zBase + 3)

			for _, def in ClientSettings.KEYBIND_DEFS do
				if def.category ~= category then
					continue
				end
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -2, 0, 36)
				row.BackgroundColor3 = C_ROW_BG
				row.BorderSizePixel = 0
				row.ZIndex = zBase + 2
				row.Parent = scrollFrame
				addStroke(row, C_DARK_STROKE, 1)

				makeLabel(row, def.label, UDim2.fromOffset(10, 0), UDim2.new(1, -220, 1, 0), C_WHITE, 14, Enum.TextXAlignment.Left, zBase + 3)

				local isListening = (capturingAction == def.id)
				local hasConflict = ClientSettings.hasBindConflict(def.id)
				local labelText = ClientSettings.getBindLabel(def.id)
				if isListening then
					labelText = "> " .. labelText .. " <"
				end
				local bindColor = if isListening
					then C_YELLOW
					elseif hasConflict then C_RED
					else C_WHITE

				local bindBtn = makeButton(row, labelText, UDim2.new(1, -206, 0, 3), UDim2.fromOffset(124, 30), "Dark", 14, zBase + 3, bindColor)
				if hasConflict then
					local redBar = Instance.new("Frame")
					redBar.Size = UDim2.new(0, 3, 1, 0)
					redBar.BackgroundColor3 = C_RED
					redBar.BorderSizePixel = 0
					redBar.ZIndex = zBase + 6
					redBar.Parent = bindBtn
				end

				bindBtn.Activated:Connect(function()
					if capturingAction == def.id then
						setCapturing(nil)
					else
						setCapturing(def.id)
					end
					render()
				end)
				bindBtn.MouseButton2Click:Connect(function()
					if capturingAction == def.id then
						ClientSettings.setBind(def.id, { kind = "None", name = "None" })
						setCapturing(nil)
						render()
					end
				end)

				local isDefault = ClientSettings.isBindDefault(def.id)
				local resetBtn = makeButton(
					row,
					"Reset",
					UDim2.new(1, -76, 0, 3),
					UDim2.fromOffset(68, 30),
					if isDefault then "Disabled" else "Dark",
					14,
					zBase + 3
				)
				table.insert(interactiveCancelTargets, resetBtn)
				if not isDefault then
					resetBtn.Activated:Connect(function()
						if capturingAction == def.id then
							setCapturing(nil)
						end
						ClientSettings.resetBind(def.id)
						render()
					end)
				end
			end
		end

		local allDefault = ClientSettings.areAllBindsDefault()
		local resetAllBtn = makeButton(
			footer,
			"Reset Keys",
			UDim2.new(0.5, -166, 0, 4),
			UDim2.fromOffset(156, 34),
			if allDefault then "Disabled" else "Dark",
			15,
			zBase + 3
		)
		table.insert(interactiveCancelTargets, resetAllBtn)
		if not allDefault then
			resetAllBtn.Activated:Connect(function()
				setCapturing(nil)
				ClientSettings.resetAllBinds()
				render()
			end)
		end

		local doneBtn = makeButton(footer, "Done", UDim2.new(0.5, 10, 0, 4), UDim2.fromOffset(156, 34), "Green", 16, zBase + 3)
		table.insert(interactiveCancelTargets, doneBtn)
		doneBtn.Activated:Connect(function()
			setCapturing(nil)
			currentPage = "Controls"
			render()
		end)
	end

	render = function()
		if destroyed then return end
		local savedY = scrollFrame.CanvasPosition.Y
		clearFrameChildren(scrollFrame)
		clearFrameChildren(footer)

		if currentPage ~= "KeyBinds" and capturingAction ~= nil then
			setCapturing(nil)
		end

		if opts.onPageChanged then
			opts.onPageChanged(currentPage, PAGE_TITLES[currentPage])
		end

		if currentPage == "Controls" then
			buildControlsPage()
		elseif currentPage == "MouseSettings" then
			buildMouseSettingsPage()
		elseif currentPage == "KeyBinds" then
			buildKeyBindsPage()
		end

		scrollFrame.CanvasPosition = Vector2.new(0, savedY)
	end

	local function isPosOverCancelTarget(pos: Vector2): boolean
		local sg = root:FindFirstAncestorOfClass("ScreenGui")
		local igInset = sg ~= nil and sg.IgnoreGuiInset
		if opts.extraCancelTargets then
			for _, target in opts.extraCancelTargets do
				if ResponsiveUI.isHierarchyVisible(target) and ResponsiveUI.isPointInGui(target, pos, igInset, true) then
					return true
				end
			end
		end
		for _, target in interactiveCancelTargets do
			if ResponsiveUI.isHierarchyVisible(target) and ResponsiveUI.isPointInGui(target, pos, igInset, true) then
				return true
			end
		end
		return false
	end

	local inputConn = UserInputService.InputBegan:Connect(function(input: InputObject)
		if destroyed or not capturingAction then
			return
		end
		if currentPage ~= "KeyBinds" or not ResponsiveUI.isHierarchyVisible(root) then
			setCapturing(nil)
			return
		end
		-- Small grace window so the initial click opening capture doesn't double-capture
		if (os.clock() - captureArmedAt) < 0.05 then
			return
		end

		local action = capturingAction :: ClientSettings.BindActionId
		if input.UserInputType == Enum.UserInputType.Keyboard then
			if input.KeyCode == Enum.KeyCode.Escape then
				ClientSettings.setBind(action, { kind = "None", name = "None" })
				setCapturing(nil)
				render()
			elseif input.KeyCode ~= Enum.KeyCode.Unknown then
				ClientSettings.bindFromInput(action, input)
				setCapturing(nil)
				render()
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.MouseButton2
			or input.UserInputType == Enum.UserInputType.MouseButton3
		then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			if input.UserInputType == Enum.UserInputType.MouseButton1 and isPosOverCancelTarget(pos) then
				-- Cancel capture without destroying the clicked button so Activated fires on release.
				setCapturing(nil)
				task.delay(0.15, function()
					if not destroyed and not capturingAction and currentPage == "KeyBinds" then
						render()
					end
				end)
				return
			end
			ClientSettings.bindFromInput(action, input)
			setCapturing(nil)
			render()
		end
	end)

	local ctrl: ControlsController = {
		open = function(page: ControlsPage?)
			setCapturing(nil)
			currentPage = page or "Controls"
			scrollFrame.CanvasPosition = Vector2.zero
			render()
		end,
		getPage = function(): ControlsPage
			return currentPage
		end,
		cancelCapture = function()
			if capturingAction ~= nil then
				setCapturing(nil)
				render()
			end
		end,
		destroy = function()
			destroyed = true
			setCapturing(nil)
			inputConn:Disconnect()
			root:Destroy()
		end,
	}

	render()
	return ctrl
end

return ControlsMenu
