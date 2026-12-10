--!strict
-- Client-local gameplay, mouse, and keybind settings aligned with Minecraft 1.21.1 defaults.
local UserInputService = game:GetService("UserInputService")

export type SettingKey =
	"fov"
	| "sprintFovBoost"
	| "thirdPerson"
	| "showCoordinates"
	| "showHud"
	| "mouseSensitivity"
	| "mouseWheelSensitivity"
	| "discreteMouseScroll"
	| "toggleCrouch"
	| "toggleSprint"
	| "doubleTapSprint"
	| "autoJump"
	| "touchscreenMode"
	| "touchControlScheme"
	| "sprintOnJoystick"
	| "splitControls"

export type TouchscreenMode = "auto" | "on" | "off"
export type TouchControlScheme = "joystick_crosshair" | "joystick_tap" | "dpad_tap"

export type BindCategory = "Movement" | "Gameplay" | "Inventory" | "Miscellaneous"

export type BindActionId =
	"forward"
	| "left"
	| "back"
	| "right"
	| "jump"
	| "sneak"
	| "sprint"
	| "attack"
	| "use"
	| "pickBlock"
	| "cyclePotion"
	| "inventory"
	| "drop"
	| "swapOffhand"
	| "hotbar1"
	| "hotbar2"
	| "hotbar3"
	| "hotbar4"
	| "hotbar5"
	| "hotbar6"
	| "hotbar7"
	| "hotbar8"
	| "hotbar9"
	| "togglePerspective"
	| "toggleHud"
	| "worldMenu"
	| "pauseMenu"

export type InputBind = {
	kind: "KeyCode" | "Mouse" | "None",
	name: string,
}

export type KeyBindDef = {
	id: BindActionId,
	label: string,
	category: BindCategory,
	defaultBind: InputBind,
}

local onChanged = Instance.new("BindableEvent")
local onBindChanged = Instance.new("BindableEvent")
local capturingBind = false

local values: { [string]: any } = {
	fov = 70,
	sprintFovBoost = true,
	thirdPerson = false,
	showCoordinates = true,
	showHud = true,
	mouseSensitivity = 1.0,
	mouseWheelSensitivity = 1.0,
	discreteMouseScroll = false,
	toggleCrouch = false,
	toggleSprint = false,
	doubleTapSprint = true,
	autoJump = false,
	touchscreenMode = "auto",
	touchControlScheme = "joystick_crosshair",
	sprintOnJoystick = true,
	splitControls = false,
}

local function keyBind(name: string): InputBind
	return { kind = "KeyCode", name = name }
end

local function mouseBind(name: string): InputBind
	return { kind = "Mouse", name = name }
end

local function cloneBind(b: InputBind): InputBind
	return { kind = b.kind, name = b.name }
end

local KEYBIND_CATEGORIES: { BindCategory } = { "Movement", "Gameplay", "Inventory", "Miscellaneous" }

local KEYBIND_DEFS: { KeyBindDef } = {
	-- Movement (Minecraft Options.java defaults)
	{ id = "forward", label = "Walk Forwards", category = "Movement", defaultBind = keyBind("W") },
	{ id = "left", label = "Strafe Left", category = "Movement", defaultBind = keyBind("A") },
	{ id = "back", label = "Walk Backwards", category = "Movement", defaultBind = keyBind("S") },
	{ id = "right", label = "Strafe Right", category = "Movement", defaultBind = keyBind("D") },
	{ id = "jump", label = "Jump", category = "Movement", defaultBind = keyBind("Space") },
	{ id = "sneak", label = "Sneak", category = "Movement", defaultBind = keyBind("LeftShift") },
	{ id = "sprint", label = "Sprint", category = "Movement", defaultBind = keyBind("LeftControl") },

	-- Gameplay
	{ id = "attack", label = "Attack / Destroy", category = "Gameplay", defaultBind = mouseBind("MouseButton1") },
	{ id = "use", label = "Use Item / Place Block", category = "Gameplay", defaultBind = mouseBind("MouseButton2") },
	{ id = "pickBlock", label = "Pick Block", category = "Gameplay", defaultBind = mouseBind("MouseButton3") },
	{ id = "cyclePotion", label = "Cycle Potion", category = "Gameplay", defaultBind = keyBind("R") },

	-- Inventory
	{ id = "inventory", label = "Open / Close Inventory", category = "Inventory", defaultBind = keyBind("E") },
	{ id = "drop", label = "Drop Selected Item", category = "Inventory", defaultBind = keyBind("Q") },
	{ id = "swapOffhand", label = "Swap Item With Offhand", category = "Inventory", defaultBind = keyBind("F") },
	{ id = "hotbar1", label = "Hotbar Slot 1", category = "Inventory", defaultBind = keyBind("One") },
	{ id = "hotbar2", label = "Hotbar Slot 2", category = "Inventory", defaultBind = keyBind("Two") },
	{ id = "hotbar3", label = "Hotbar Slot 3", category = "Inventory", defaultBind = keyBind("Three") },
	{ id = "hotbar4", label = "Hotbar Slot 4", category = "Inventory", defaultBind = keyBind("Four") },
	{ id = "hotbar5", label = "Hotbar Slot 5", category = "Inventory", defaultBind = keyBind("Five") },
	{ id = "hotbar6", label = "Hotbar Slot 6", category = "Inventory", defaultBind = keyBind("Six") },
	{ id = "hotbar7", label = "Hotbar Slot 7", category = "Inventory", defaultBind = keyBind("Seven") },
	{ id = "hotbar8", label = "Hotbar Slot 8", category = "Inventory", defaultBind = keyBind("Eight") },
	{ id = "hotbar9", label = "Hotbar Slot 9", category = "Inventory", defaultBind = keyBind("Nine") },

	-- Miscellaneous
	{ id = "togglePerspective", label = "Toggle Perspective", category = "Miscellaneous", defaultBind = keyBind("F5") },
	{ id = "toggleHud", label = "Hide HUD", category = "Miscellaneous", defaultBind = keyBind("F1") },
	{ id = "worldMenu", label = "World Directory", category = "Miscellaneous", defaultBind = keyBind("M") },
	{ id = "pauseMenu", label = "Game / Players Menu", category = "Miscellaneous", defaultBind = keyBind("P") },
}

local keyCodeByName: { [string]: Enum.KeyCode } = {}
for _, item in Enum.KeyCode:GetEnumItems() do
	keyCodeByName[item.Name] = item
end

local mouseTypeByName: { [string]: Enum.UserInputType } = {
	MouseButton1 = Enum.UserInputType.MouseButton1,
	MouseButton2 = Enum.UserInputType.MouseButton2,
	MouseButton3 = Enum.UserInputType.MouseButton3,
}

local KEY_DISPLAY_NAMES: { [string]: string } = {
	LeftShift = "LShift",
	RightShift = "RShift",
	LeftControl = "LCtrl",
	RightControl = "RCtrl",
	LeftAlt = "LAlt",
	RightAlt = "RAlt",
	Space = "Space",
	One = "1",
	Two = "2",
	Three = "3",
	Four = "4",
	Five = "5",
	Six = "6",
	Seven = "7",
	Eight = "8",
	Nine = "9",
	Zero = "0",
	MouseButton1 = "Left Button",
	MouseButton2 = "Right Button",
	MouseButton3 = "Middle Button",
	Return = "Enter",
	Backquote = "Grave",
	Minus = "-",
	Equals = "=",
	LeftBracket = "[",
	RightBracket = "]",
	BackSlash = "\\",
	Semicolon = ";",
	Quote = "'",
	Comma = ",",
	Period = ".",
	Slash = "/",
	Tab = "Tab",
	CapsLock = "Caps Lock",
}

local HOTBAR_ACTIONS: { BindActionId } = {
	"hotbar1", "hotbar2", "hotbar3", "hotbar4", "hotbar5",
	"hotbar6", "hotbar7", "hotbar8", "hotbar9",
}

local defById: { [BindActionId]: KeyBindDef } = {}
local activeBinds: { [BindActionId]: InputBind } = {}

for _, def in KEYBIND_DEFS do
	defById[def.id] = def
	activeBinds[def.id] = cloneBind(def.defaultBind)
end

local ClientSettings = {}
ClientSettings.OnChanged = onChanged.Event
ClientSettings.OnBindChanged = onBindChanged.Event
ClientSettings.KEYBIND_CATEGORIES = KEYBIND_CATEGORIES
ClientSettings.KEYBIND_DEFS = KEYBIND_DEFS
ClientSettings.HOTBAR_ACTIONS = HOTBAR_ACTIONS

function ClientSettings.get(key: SettingKey): any
	local attr = script:GetAttribute(key)
	if attr ~= nil then
		values[key] = attr
	end
	return values[key]
end

function ClientSettings.set(key: SettingKey, value: any)
	local prev = values[key]
	values[key] = value
	if script:GetAttribute(key) ~= value then
		script:SetAttribute(key, value)
	end
	if prev ~= value then
		onChanged:Fire(key, value)
	end
end

for k, v in values do
	if script:GetAttribute(k) == nil then
		script:SetAttribute(k, v)
	else
		values[k] = script:GetAttribute(k)
	end
end

script.AttributeChanged:Connect(function(attrName: string)
	if values[attrName] ~= nil then
		local nextVal = script:GetAttribute(attrName)
		if nextVal ~= nil and values[attrName] ~= nextVal then
			values[attrName] = nextVal
			onChanged:Fire(attrName, nextVal)
		end
	end
end)

function ClientSettings.isTouchscreenActive(hardwareTouchPrimary: boolean): boolean
	local mode = ClientSettings.get("touchscreenMode")
	if mode == "on" then
		return true
	elseif mode == "off" then
		return false
	end
	return hardwareTouchPrimary
end

function ClientSettings.getTouchControlScheme(): TouchControlScheme
	local s = ClientSettings.get("touchControlScheme")
	if s == "joystick_tap" or s == "dpad_tap" or s == "joystick_crosshair" then
		return s
	end
	return "joystick_crosshair"
end

function ClientSettings.isTapToInteractActive(): boolean
	return ClientSettings.getTouchControlScheme() ~= "joystick_crosshair"
end

function ClientSettings.isSplitControlsActive(): boolean
	return ClientSettings.getTouchControlScheme() == "joystick_crosshair" or ClientSettings.get("splitControls") == true
end

function ClientSettings.getBind(action: BindActionId): InputBind
	local cur = activeBinds[action]
	if cur then
		return cloneBind(cur)
	end
	return { kind = "None", name = "None" }
end

function ClientSettings.getBindEnumKeyCode(action: BindActionId): Enum.KeyCode?
	local b = activeBinds[action]
	if b and b.kind == "KeyCode" then
		return keyCodeByName[b.name]
	end
	return nil
end

function ClientSettings.getBindMouseType(action: BindActionId): Enum.UserInputType?
	local b = activeBinds[action]
	if b and b.kind == "Mouse" then
		return mouseTypeByName[b.name]
	end
	return nil
end

function ClientSettings.setBind(action: BindActionId, bind: InputBind)
	if not defById[action] then return end
	local clean: InputBind
	if bind.kind == "KeyCode" and keyCodeByName[bind.name] then
		clean = keyBind(bind.name)
	elseif bind.kind == "Mouse" and mouseTypeByName[bind.name] then
		clean = mouseBind(bind.name)
	else
		clean = { kind = "None", name = "None" }
	end
	local cur = activeBinds[action]
	if cur and cur.kind == clean.kind and cur.name == clean.name then
		return
	end
	activeBinds[action] = clean
	onBindChanged:Fire(action, clean)
end

function ClientSettings.bindFromInput(action: BindActionId, input: InputObject): boolean
	if mouseTypeByName[input.UserInputType.Name] then
		ClientSettings.setBind(action, mouseBind(input.UserInputType.Name))
		return true
	elseif input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
		ClientSettings.setBind(action, keyBind(input.KeyCode.Name))
		return true
	end
	return false
end

function ClientSettings.resetBind(action: BindActionId)
	local def = defById[action]
	if not def then return end
	ClientSettings.setBind(action, def.defaultBind)
end

function ClientSettings.resetAllBinds()
	local changed = false
	for _, def in KEYBIND_DEFS do
		local cur = activeBinds[def.id]
		if not cur or cur.kind ~= def.defaultBind.kind or cur.name ~= def.defaultBind.name then
			activeBinds[def.id] = cloneBind(def.defaultBind)
			changed = true
		end
	end
	if changed then
		onBindChanged:Fire("*", nil)
	end
end

function ClientSettings.isBindDefault(action: BindActionId): boolean
	local def = defById[action]
	local cur = activeBinds[action]
	if not def or not cur then return true end
	return cur.kind == def.defaultBind.kind and cur.name == def.defaultBind.name
end

function ClientSettings.areAllBindsDefault(): boolean
	for _, def in KEYBIND_DEFS do
		if not ClientSettings.isBindDefault(def.id) then
			return false
		end
	end
	return true
end

function ClientSettings.hasBindConflict(action: BindActionId): boolean
	local cur = activeBinds[action]
	if not cur or cur.kind == "None" then
		return false
	end
	for _, def in KEYBIND_DEFS do
		if def.id ~= action then
			local other = activeBinds[def.id]
			if other and other.kind == cur.kind and other.name == cur.name then
				return true
			end
		end
	end
	return false
end

function ClientSettings.getBindLabel(action: BindActionId): string
	local cur = activeBinds[action]
	if not cur or cur.kind == "None" then
		return "Not Bound"
	end
	return KEY_DISPLAY_NAMES[cur.name] or cur.name
end

function ClientSettings.matchesInput(action: BindActionId, input: InputObject): boolean
	local cur = activeBinds[action]
	if not cur or cur.kind == "None" then
		return false
	end
	if cur.kind == "Mouse" then
		return mouseTypeByName[cur.name] == input.UserInputType
	end
	local kc = keyCodeByName[cur.name]
	return kc ~= nil and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == kc
end

function ClientSettings.isActionDown(action: BindActionId): boolean
	local cur = activeBinds[action]
	if not cur or cur.kind == "None" then
		return false
	end
	if cur.kind == "Mouse" then
		local mt = mouseTypeByName[cur.name]
		return mt ~= nil and UserInputService:IsMouseButtonPressed(mt)
	end
	local kc = keyCodeByName[cur.name]
	return kc ~= nil and UserInputService:IsKeyDown(kc)
end

function ClientSettings.setCapturingBind(active: boolean)
	capturingBind = active
end

function ClientSettings.isCapturingBind(): boolean
	return capturingBind
end

function ClientSettings.getHotbarSlotForInput(input: InputObject): number?
	for i = 1, 9 do
		if ClientSettings.matchesInput(HOTBAR_ACTIONS[i], input) then
			return i
		end
	end
	return nil
end

return ClientSettings
