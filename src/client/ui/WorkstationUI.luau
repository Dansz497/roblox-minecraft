--!strict
-- Unified client GUI for Minecraft 1.21.1 interactive workstations & Villager Merchant UI:
-- Anvil, Enchanting, Brewing, Smithing, Stonecutter, Grindstone, Loom, Cartography, Merchant, Lectern.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local ItemComponentCatalog = require(ReplicatedStorage.Shared.data.ItemComponentCatalog)
local PotionData = require(ReplicatedStorage.Shared.data.PotionData)
local RecipeData = require(ReplicatedStorage.Shared.data.RecipeData)
local HudSprites = require(script.Parent.HudSprites)
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)
local ResponsiveUI = require(script.Parent.ResponsiveUI)

local rgb = Color3.fromRGB

export type TooltipInfo = {
	itemId: number,
	count: number,
	durability: number?,
	potionId: string?,
	customTitle: string?,
	customSub: string?,
	customColor: Color3?,
}

export type WorkstationUIHooks = {
	parent: GuiObject,
	box: (parent: GuiObject, x: number, y: number, w: number, h: number, color: Color3) -> Frame,
	mcPanel: (parent: GuiObject, x: number, y: number, w: number, h: number, bgColor: Color3?) -> Frame,
	mcText: (parent: GuiObject, x: number, y: number, w: number, h: number, str: string, color: Color3, size: number?, align: Enum.TextXAlignment?) -> TextLabel,
	mcSlot: (parent: GuiObject, x: number, y: number, size: number, emptyIconKey: string?, onClick: (button: number) -> ()) -> any,
	registerSlotTarget: (target: any) -> (),
	setHoverProvider: (fn: (() -> TooltipInfo?)?) -> (),
	clearHoverProvider: (fn: (() -> TooltipInfo?)?) -> (),
	getCursorStack: () -> any,
	onAction: (action: string, ...any) -> (),
	onRequestClose: () -> (),
	sharedInvHost: Frame,
}

export type WorkstationUIHandle = {
	frame: Frame,
	setVisibleMode: (mode: string?, state: any?) -> (),
	refresh: (state: any?) -> (),
	getActiveMode: () -> string?,
	getSlotView: (slotKey: string) -> any?,
	restoreSlot: (slotKey: string) -> (),
	destroy: () -> (),
}

type SlotDef = {
	key: string,
	x: number,
	y: number,
	size: number?,
	emptyIcon: string?,
	fallbackItemName: string?,
	isOutput: boolean?,
	aliases: { string }?,
}

type RegisteredSlot = {
	def: SlotDef,
	slot: any,
	hintImg: ImageLabel?,
}

type StoneButton = {
	root: Frame,
	bgImg: ImageLabel,
	fb: Frame,
	lbl: TextLabel,
	btn: TextButton,
	setEnabled: (enabled: boolean) -> (),
}

local WorkstationUI = {}

local TITLE_COLOR = rgb(64, 64, 64)
local WHITE = rgb(255, 255, 255)
local MUTED = rgb(130, 130, 130)
local ERROR_RED = rgb(255, 85, 85)
local XP_GREEN = rgb(128, 255, 32)
local AQUA = rgb(85, 255, 255)

local RARITY_COLORS: { [string]: Color3 } = {
	uncommon = rgb(255, 255, 85),
	rare = rgb(85, 255, 255),
	epic = rgb(255, 85, 255),
}

local DYE_SWATCH_COLORS: { [string]: Color3 } = {
	white = rgb(249, 255, 254),
	orange = rgb(249, 128, 29),
	magenta = rgb(199, 78, 189),
	light_blue = rgb(58, 179, 218),
	yellow = rgb(254, 216, 61),
	lime = rgb(128, 199, 31),
	pink = rgb(243, 139, 170),
	gray = rgb(71, 79, 82),
	light_gray = rgb(157, 157, 151),
	cyan = rgb(22, 156, 156),
	purple = rgb(137, 50, 184),
	blue = rgb(60, 68, 170),
	brown = rgb(131, 84, 50),
	green = rgb(94, 124, 22),
	red = rgb(176, 46, 38),
	black = rgb(29, 29, 33),
}

local ROMAN_NUMERALS = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }
local LOWER_JOINERS: { [string]: boolean } = { ["of"] = true, ["the"] = true, ["and"] = true }

local MODE_ALIASES: { [string]: string } = {
	anvil = "Anvil",
	enchant = "Enchanting",
	enchanting = "Enchanting",
	enchantment = "Enchanting",
	enchantingtable = "Enchanting",
	brewing = "Brewing",
	brewingstand = "Brewing",
	smithing = "Smithing",
	smithingtable = "Smithing",
	stonecutter = "Stonecutter",
	grindstone = "Grindstone",
	loom = "Loom",
	cartography = "Cartography",
	cartographytable = "Cartography",
	merchant = "Merchant",
	villager = "Merchant",
	lectern = "Lectern",
}

local DEFAULT_LOOM_PATTERNS: { string } = (function()
	local list: { string } = {}
	for id, def in ItemComponentCatalog.BANNER_PATTERNS do
		if id ~= "base" and def.patternItemId == nil then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end)()

local ENCHANT_GLOW_GLYPHS: { string } = {
	"fire ignis aqua",
	"mors vitae lux",
	"ferrum stone",
	"aer terra nix",
	"umbra stella",
	"vis arcana",
}

local function normalizeMode(mode: string?): string?
	if type(mode) ~= "string" or mode == "" or mode == "None" then
		return nil
	end
	local clean = string.lower((string.gsub(mode, "[%s_%-]", "")))
	return MODE_ALIASES[clean]
end

local function toRoman(n: number): string
	local idx = math.floor(n)
	if idx >= 1 and idx <= #ROMAN_NUMERALS then
		return ROMAN_NUMERALS[idx]
	end
	return tostring(idx)
end

local function humanizeId(rawId: string): string
	local id = if string.sub(rawId, 1, 10) == "minecraft:" then string.sub(rawId, 11) else rawId
	if id == "binding_curse" or id == "curse_of_binding" then
		return "Curse of Binding"
	elseif id == "vanishing_curse" or id == "curse_of_vanishing" then
		return "Curse of Vanishing"
	end
	local words: { string } = {}
	for part in string.gmatch(id, "[^_]+") do
		local low = string.lower(part)
		if #words > 0 and LOWER_JOINERS[low] then
			table.insert(words, low)
		else
			table.insert(words, string.upper(string.sub(low, 1, 1)) .. string.sub(low, 2))
		end
	end
	return table.concat(words, " ")
end

local function formatEnchantMap(enchMap: { [string]: number }): ({ string }, boolean)
	local keys: { string } = {}
	for k in enchMap do
		table.insert(keys, k)
	end
	table.sort(keys)
	local out: { string } = {}
	local hasCurse = false
	for _, id in keys do
		local lvl = enchMap[id] or 1
		local eDef = ItemComponentCatalog.ENCHANTMENT_DEFS[id]
		local isCurse = (eDef ~= nil and eDef.isCurse) or string.find(id, "curse", 1, true) ~= nil
		if isCurse then
			hasCurse = true
		end
		local label = humanizeId(id)
		local showLevel = (eDef == nil and lvl >= 1) or (eDef ~= nil and (eDef.maxLevel > 1 or lvl > 1))
		if showLevel and lvl >= 1 then
			label ..= " " .. toRoman(lvl)
		end
		table.insert(out, label)
	end
	return out, hasCurse
end

local function buildShulkerSummary(shulkerSlots: { [string]: any }): string
	local keys: { string } = {}
	for k, v in shulkerSlots do
		if type(v) == "table" and type(v.itemId) == "number" and (v.count or 0) > 0 then
			table.insert(keys, tostring(k))
		end
	end
	if #keys == 0 then
		return "Empty Shulker Box"
	end
	table.sort(keys, function(a: string, b: string)
		local na, nb = tonumber(a), tonumber(b)
		if na and nb then
			return na < nb
		end
		return a < b
	end)
	local preview: { string } = {}
	for i = 1, math.min(3, #keys) do
		local st = shulkerSlots[keys[i]]
		local def = InventoryTypes.Items[st.itemId]
		local name = if def then def.displayName else ("Item #" .. tostring(st.itemId))
		table.insert(preview, string.format("%s x%d", name, st.count or 1))
	end
	local extra = if #keys > 3 then string.format(" (+%d more)", #keys - 3) else ""
	return "Contains: " .. table.concat(preview, ", ") .. extra
end

--- Formats rich Minecraft 1.21.1 item tooltip title, subtitle, and title color.
function WorkstationUI.buildTooltipLines(
	stack: InventoryTypes.ItemStack,
	customTitle: string?,
	customSub: string?
): (string, string?, Color3?)
	local def = InventoryTypes.Items[stack.itemId]
	local baseTitle = if def
		then PotionData.formatDisplayName(def.displayName, def.name, stack.potionId)
		else ("Item #" .. tostring(stack.itemId))
	local hasCustomName = type(stack.customName) == "string" and stack.customName ~= ""
	local title = if customTitle and customTitle ~= ""
		then customTitle
		elseif hasCustomName then (stack.customName :: string)
		else baseTitle

	local titleColor: Color3 = if def and def.rarity and RARITY_COLORS[def.rarity]
		then RARITY_COLORS[def.rarity]
		else WHITE
	local parts: { string } = {}
	if customSub and customSub ~= "" then
		table.insert(parts, customSub)
	end

	local hasAnyCurse = false
	if stack.enchants then
		local list, cursed = formatEnchantMap(stack.enchants)
		if #list > 0 then
			table.insert(parts, table.concat(list, ", "))
			if titleColor == WHITE then
				titleColor = AQUA
			end
		end
		hasAnyCurse = hasAnyCurse or cursed
	end

	if stack.storedEnchants then
		local list, cursed = formatEnchantMap(stack.storedEnchants)
		if #list > 0 then
			table.insert(parts, "Stored: " .. table.concat(list, ", "))
		end
		hasAnyCurse = hasAnyCurse or cursed
	end

	if hasAnyCurse then
		titleColor = ERROR_RED
	end

	local trimPat = stack.trimPattern
	local trimMat = stack.trimMaterial
	if trimPat or trimMat then
		local pDef = if trimPat then ItemComponentCatalog.TRIM_PATTERNS[trimPat] else nil
		local mDef = if trimMat then ItemComponentCatalog.TRIM_MATERIALS[trimMat] else nil
		local pLabel = humanizeId(if pDef then pDef.id else (trimPat or "trim"))
		local mLabel = if mDef then humanizeId(mDef.id) elseif trimMat then humanizeId(trimMat) else ""
		table.insert(parts, if mLabel ~= "" then string.format("Trim: %s (%s)", pLabel, mLabel) else ("Trim: " .. pLabel))
	end

	local bannerLayers = stack.bannerPatterns
	if bannerLayers and #bannerLayers > 0 then
		local n = #bannerLayers
		table.insert(parts, string.format("Banner: %d %s", n, if n == 1 then "layer" else "layers"))
	end

	if stack.mapId ~= nil or stack.mapScale ~= nil or stack.mapLocked ~= nil or (def and def.name == "filled_map") then
		local idText = if stack.mapId ~= nil then ("Map #" .. tostring(stack.mapId)) else "Map"
		local scaleText = if stack.mapScale ~= nil then string.format(" (Scale %d)", stack.mapScale) else ""
		local lockText = if stack.mapLocked then " [Locked]" else ""
		table.insert(parts, idText .. scaleText .. lockText)
	end

	if stack.fireworkPower ~= nil then
		table.insert(parts, string.format("Flight Duration: %d", stack.fireworkPower))
	end

	if stack.shulkerSlots then
		table.insert(parts, buildShulkerSummary(stack.shulkerSlots))
	end

	if not customSub and def then
		if def.attackDamage then
			table.insert(parts, string.format("%g Attack Damage", def.attackDamage))
		elseif def.defense then
			table.insert(parts, string.format("+%d Armor", def.defense))
		elseif def.nutrition then
			table.insert(parts, string.format("+%d Food", def.nutrition))
		elseif def.name == "potion" or def.name == "splash_potion" or def.name == "lingering_potion" then
			local pDef = PotionData.resolve(def.name, stack.potionId)
			table.insert(parts, if pDef.durationSec then string.format("%s (%ds)", pDef.name, pDef.durationSec) else pDef.name)
		elseif def.fuelTicks and #parts == 0 then
			table.insert(parts, string.format("Fuel (%gs)", def.fuelTicks / 20))
		end
		if def.maxDurability and ((stack.durability and stack.durability < def.maxDurability) or #parts == 0) then
			table.insert(parts, string.format("%d/%d", stack.durability or def.maxDurability, def.maxDurability))
		end
	end

	if hasCustomName and def and #parts == 0 then
		table.insert(parts, def.displayName)
	end

	local sub = if #parts > 0 then table.concat(parts, " | ") else nil
	return title, sub, titleColor
end

local function isShiftDown(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
end

local function getItemIdByName(name: string): number?
	local def = InventoryTypes.ByName[name]
	return if def then def.id else nil
end

local function readSlotFromState(state: any, def: SlotDef): InventoryTypes.ItemStack?
	if type(state) ~= "table" then
		return nil
	end
	local slotsMap = state.slots
	if type(slotsMap) == "table" then
		if slotsMap[def.key] ~= nil then
			return slotsMap[def.key]
		end
		if def.aliases then
			for _, alias in def.aliases do
				if slotsMap[alias] ~= nil then
					return slotsMap[alias]
				end
			end
		end
	end
	if state[def.key] ~= nil and type(state[def.key]) == "table" then
		return state[def.key]
	end
	if def.aliases then
		for _, alias in def.aliases do
			if state[alias] ~= nil and type(state[alias]) == "table" then
				return state[alias]
			end
		end
	end
	return nil
end

function WorkstationUI.create(hooks: WorkstationUIHooks): WorkstationUIHandle
	local box = hooks.box
	local mcPanel = hooks.mcPanel
	local mcText = hooks.mcText

	local rootFrame = box(hooks.parent, -88, -83, 176, 166, rgb(0, 0, 0))
	rootFrame.Name = "WorkstationWindowRoot"
	rootFrame.BackgroundTransparency = 1
	rootFrame.Visible = false
	rootFrame.Active = true
	rootFrame.ZIndex = 2

	local stdPanel = mcPanel(rootFrame, 0, 0, 176, 166)
	stdPanel.Name = "WorkstationStandardPanel"
	stdPanel.Visible = false
	stdPanel.Active = true
	stdPanel.ZIndex = 2

	local merchantPanel = mcPanel(rootFrame, 0, 0, 276, 166)
	merchantPanel.Name = "WorkstationMerchantPanel"
	merchantPanel.Visible = false
	merchantPanel.Active = true
	merchantPanel.ZIndex = 2

	local activeMode: string? = nil
	local activeState: any = nil
	local currentKey: string? = nil
	local activeHoverFn: (() -> TooltipInfo?)? = nil

	local modeHeaders: { [string]: Frame } = {}
	local modeSlots: { [string]: { [string]: RegisteredSlot } } = {}
	local modeRefreshers: { [string]: (state: any) -> () } = {}
	local modeWheelHandlers: { [string]: (deltaY: number) -> () } = {}

	local function setHover(fn: () -> TooltipInfo?)
		activeHoverFn = fn
		hooks.setHoverProvider(fn)
	end

	local function clearHover(fn: (() -> TooltipInfo?)?)
		if fn then
			if activeHoverFn == fn then
				activeHoverFn = nil
			end
			hooks.clearHoverProvider(fn)
		elseif activeHoverFn then
			hooks.clearHoverProvider(activeHoverFn)
			activeHoverFn = nil
		end
	end

	local function bindHover(btn: GuiObject, fn: () -> TooltipInfo?, onHoverChange: ((hovered: boolean) -> ())?)
		btn.MouseEnter:Connect(function()
			setHover(fn)
			if onHoverChange then
				onHoverChange(true)
			end
		end)
		btn.MouseLeave:Connect(function()
			clearHover(fn)
			if onHoverChange then
				onHoverChange(false)
			end
		end)
	end

	local function makeCloseBtn(panel: Frame, x: number)
		local cf = mcPanel(panel, x, 3, 12, 12, rgb(172, 62, 62))
		cf.ZIndex = 12
		local lbl = mcText(cf, 0, 2, 12, 9, "X", WHITE, 7, Enum.TextXAlignment.Center)
		lbl.ZIndex = 13
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromScale(1, 1)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.ZIndex = 14
		btn.Parent = cf
		ResponsiveUI.bindActivate(btn, function()
			hooks.onRequestClose()
		end)
	end
	makeCloseBtn(stdPanel, 161)
	makeCloseBtn(merchantPanel, 261)

	local function makeStoneButton(parent: GuiObject, x: number, y: number, w: number, h: number, label: string, onClick: () -> ()): StoneButton
		local holder = box(parent, x, y, w, h, rgb(0, 0, 0))
		holder.BackgroundTransparency = 1
		holder.ZIndex = 5

		local fb = mcPanel(holder, 0, 0, w, h, rgb(146, 146, 146))
		fb.ZIndex = 5

		local bgImg = Instance.new("ImageLabel")
		bgImg.BorderSizePixel = 0
		bgImg.BackgroundTransparency = 1
		bgImg.Size = UDim2.fromScale(1, 1)
		bgImg.ZIndex = 6
		bgImg.Parent = holder
		local hasWidget = McTexturePack.applyWidgetButton(bgImg, "normal")
		fb.Visible = not hasWidget

		local lbl = mcText(holder, 2, math.max(1, math.floor((h - 8) / 2)), w - 4, 9, label, WHITE, 7, Enum.TextXAlignment.Center)
		lbl.ZIndex = 7

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromScale(1, 1)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.ZIndex = 8
		btn.Parent = holder

		local isEnabled = true
		local isHovered = false

		local function syncVisual()
			local stateName: "normal" | "hover" | "disabled" = if not isEnabled then "disabled" elseif isHovered then "hover" else "normal"
			if McTexturePack.applyWidgetButton(bgImg, stateName) then
				fb.Visible = false
			else
				fb.Visible = true
				local body = fb:FindFirstChild("Body") :: Frame?
				if body then
					body.BackgroundColor3 = if not isEnabled then rgb(92, 92, 92) elseif isHovered then rgb(168, 174, 212) else rgb(146, 146, 146)
				end
			end
			lbl.TextColor3 = if isEnabled then WHITE else rgb(165, 165, 165)
		end

		btn.MouseEnter:Connect(function()
			isHovered = true
			syncVisual()
		end)
		btn.MouseLeave:Connect(function()
			isHovered = false
			syncVisual()
		end)
		ResponsiveUI.bindActivate(btn, function()
			if isEnabled then
				onClick()
			end
		end)

		return {
			root = holder,
			bgImg = bgImg,
			fb = fb,
			lbl = lbl,
			btn = btn,
			setEnabled = function(enabled: boolean)
				isEnabled = enabled
				syncVisual()
			end,
		}
	end

	local function makeArrow(parent: GuiObject, x: number, y: number): (Frame, (hasError: boolean) -> ())
		local holder = box(parent, x, y, 22, 15, rgb(0, 0, 0))
		holder.BackgroundTransparency = 1
		holder.ZIndex = 4

		local c = rgb(139, 139, 139)
		box(holder, 0, 5, 15, 5, c).ZIndex = 4
		box(holder, 14, 1, 2, 13, c).ZIndex = 4
		box(holder, 16, 3, 2, 9, c).ZIndex = 4
		box(holder, 18, 5, 2, 5, c).ZIndex = 4
		box(holder, 20, 6, 2, 3, c).ZIndex = 4

		local errOverlay = box(holder, 0, 0, 22, 15, rgb(0, 0, 0))
		errOverlay.BackgroundTransparency = 1
		errOverlay.ZIndex = 6
		errOverlay.Visible = false
		local errLbl = mcText(errOverlay, 0, 2, 22, 11, "X", ERROR_RED, 10, Enum.TextXAlignment.Center)
		errLbl.ZIndex = 7

		return holder, function(hasError: boolean)
			errOverlay.Visible = hasError
		end
	end

	local function makePlusGlyph(parent: GuiObject, x: number, y: number)
		local holder = box(parent, x, y, 13, 13, rgb(0, 0, 0))
		holder.BackgroundTransparency = 1
		holder.ZIndex = 4
		local c = rgb(139, 139, 139)
		box(holder, 5, 0, 3, 13, c).ZIndex = 4
		box(holder, 0, 5, 13, 3, c).ZIndex = 4
	end

	local function makeStackTooltip(stack: InventoryTypes.ItemStack?): TooltipInfo?
		if hooks.getCursorStack() ~= nil then
			return nil
		end
		if not stack or stack.count <= 0 then
			return nil
		end
		local title, sub, color = WorkstationUI.buildTooltipLines(stack)
		return {
			itemId = stack.itemId,
			count = stack.count,
			durability = stack.durability,
			potionId = stack.potionId,
			customTitle = title,
			customSub = sub,
			customColor = color,
		}
	end

	local function makeMiniItemView(parent: GuiObject, x: number, y: number, zBase: number): HudSprites.SlotDisplay
		local holder = box(parent, x, y, 16, 16, rgb(0, 0, 0))
		holder.BackgroundTransparency = 1
		holder.ZIndex = zBase
		return HudSprites.createSlotContent(holder, zBase)
	end

	local function createHeader(modeName: string, isMerchant: boolean?): Frame
		local host = if isMerchant then merchantPanel else stdPanel
		local h = box(host, 0, 0, if isMerchant then 276 else 176, 166, rgb(0, 0, 0))
		h.Name = modeName .. "Header"
		h.BackgroundTransparency = 1
		h.Visible = false
		h.ZIndex = 3
		modeHeaders[modeName] = h
		modeSlots[modeName] = {}
		return h
	end

	local function buildSlotGroup(parent: GuiObject, modeName: string, defs: { SlotDef })
		local map = modeSlots[modeName]
		for _, def in defs do
			local sz = def.size or 18
			local s = hooks.mcSlot(parent, def.x, def.y, sz, def.emptyIcon, function(btn: number)
				hooks.onAction("WorkstationClick", modeName, currentKey, def.key, btn, isShiftDown())
			end)
			local hintImg: ImageLabel? = nil
			if not def.emptyIcon and def.fallbackItemName then
				local hintId = getItemIdByName(def.fallbackItemName)
				if hintId then
					local img = Instance.new("ImageLabel")
					img.BorderSizePixel = 0
					img.BackgroundTransparency = 1
					local off = math.floor((sz - 16) / 2)
					img.Position = UDim2.fromOffset(off, off)
					img.Size = UDim2.fromOffset(16, 16)
					img.ZIndex = 2
					img.Parent = s.frame
					if McTexturePack.applyItemIcon(img, hintId) then
						img.ImageTransparency = 0.65
						img.ImageColor3 = rgb(165, 165, 165)
						hintImg = img
					else
						img:Destroy()
					end
				end
			end
			s.setHover(function(): TooltipInfo?
				local st = if activeMode == modeName then readSlotFromState(activeState, def) else nil
				return makeStackTooltip(st)
			end)
			hooks.registerSlotTarget({
				id = "ws_" .. modeName .. "_" .. def.key,
				kind = "ws",
				subKind = def.key,
				mode = modeName,
				frame = s.frame,
				btn = s.btn,
				highlight = s.hl,
				canDrag = def.isOutput ~= true,
				getStack = function()
					if activeMode ~= modeName then
						return nil
					end
					return readSlotFromState(activeState, def)
				end,
				onTap = function(btn: number)
					hooks.onAction("WorkstationClick", modeName, currentKey, def.key, btn, isShiftDown())
				end,
			})
			map[def.key] = { def = def, slot = s, hintImg = hintImg }
		end
	end

	local function syncModeSlots(modeName: string, state: any)
		local map = modeSlots[modeName]
		if not map then
			return
		end
		for _, entry in map do
			local st = readSlotFromState(state, entry.def)
			HudSprites.updateSlotContent(
				entry.slot.view,
				st and st.itemId,
				st and st.count,
				st and st.durability,
				InventoryTypes.Items
			)
			local isEmpty = st == nil or (st.count or 0) <= 0
			if entry.slot.emptyIcon then
				entry.slot.emptyIcon.Visible = isEmpty
			end
			if entry.hintImg then
				entry.hintImg.Visible = isEmpty
			end
		end
	end

	local function createScrollControl(
		parent: GuiObject,
		x: number,
		y: number,
		w: number,
		h: number,
		onStep: (dir: number) -> ()
	): ((rowOffset: number, maxOffset: number) -> ())
		local track = box(parent, x, y, w, h, rgb(76, 76, 76))
		track.ZIndex = 4
		local inner = box(track, 1, 1, w - 2, h - 2, rgb(52, 52, 52))
		inner.ZIndex = 5

		local thumbH = math.max(12, math.floor(h * 0.28))
		local thumb = box(inner, 0, 0, w - 2, thumbH, rgb(168, 168, 168))
		thumb.ZIndex = 6
		local thumbShade = box(thumb, 0, thumbH - 2, w - 2, 2, rgb(104, 104, 104))
		thumbShade.ZIndex = 7

		local trackBtn = Instance.new("TextButton")
		trackBtn.Size = UDim2.fromScale(1, 1)
		trackBtn.BackgroundTransparency = 1
		trackBtn.Text = ""
		trackBtn.ZIndex = 8
		trackBtn.Parent = track

		trackBtn.MouseButton1Click:Connect(function()
			local mouse = UserInputService:GetMouseLocation()
			local midY = track.AbsolutePosition.Y + track.AbsoluteSize.Y * 0.5
			onStep(if mouse.Y < midY then -1 else 1)
		end)

		return function(rowOffset: number, maxOffset: number)
			if maxOffset <= 0 then
				thumb.Position = UDim2.fromOffset(0, 0)
				thumb.BackgroundColor3 = rgb(108, 108, 108)
				thumbShade.BackgroundColor3 = rgb(78, 78, 78)
			else
				local travel = math.max(0, (h - 2) - thumbH)
				local frac = math.clamp(rowOffset / maxOffset, 0, 1)
				thumb.Position = UDim2.fromOffset(0, math.round(travel * frac))
				thumb.BackgroundColor3 = rgb(186, 186, 186)
				thumbShade.BackgroundColor3 = rgb(118, 118, 118)
			end
		end
	end

	---------------------------------------------------------
	-- 1. Anvil ("Repair & Name")
	---------------------------------------------------------
	do
		local h = createHeader("Anvil")
		-- Pixel hammer emblem at (16, 8, 20, 20)
		local hammer = box(h, 16, 8, 20, 20, rgb(0, 0, 0))
		hammer.BackgroundTransparency = 1
		hammer.ZIndex = 4
		box(hammer, 3, 2, 14, 5, rgb(88, 88, 88)).ZIndex = 4
		box(hammer, 4, 3, 12, 3, rgb(138, 138, 138)).ZIndex = 5
		box(hammer, 8, 7, 4, 11, rgb(120, 82, 44)).ZIndex = 4

		mcText(h, 60, 6, 100, 9, "Repair & Name", TITLE_COLOR, 7).ZIndex = 4
		mcText(h, 8, 72, 56, 9, "Inventory", TITLE_COLOR, 7).ZIndex = 4

		local renameBorder = box(h, 59, 20, 110, 16, rgb(32, 32, 32))
		renameBorder.ZIndex = 4
		local renameFill = box(renameBorder, 1, 1, 108, 14, rgb(88, 88, 88))
		renameFill.ZIndex = 5

		local renameBox = Instance.new("TextBox")
		renameBox.BackgroundTransparency = 1
		renameBox.Position = UDim2.fromOffset(3, 2)
		renameBox.Size = UDim2.fromOffset(102, 10)
		renameBox.Font = Enum.Font.Arcade
		renameBox.TextSize = 8
		renameBox.TextColor3 = WHITE
		renameBox.PlaceholderColor3 = rgb(180, 180, 180)
		renameBox.PlaceholderText = ""
		renameBox.ClearTextOnFocus = false
		renameBox.TextXAlignment = Enum.TextXAlignment.Left
		renameBox.Text = ""
		renameBox.TextEditable = false
		renameBox.ZIndex = 6
		renameBox.Parent = renameFill

		local suppressRename = false
		local lastAnvilSig: string? = nil

		renameBox:GetPropertyChangedSignal("Text"):Connect(function()
			if suppressRename then
				return
			end
			if #renameBox.Text > 50 then
				suppressRename = true
				renameBox.Text = string.sub(renameBox.Text, 1, 50)
				suppressRename = false
			end
			if activeMode == "Anvil" and renameBox.TextEditable then
				hooks.onAction("AnvilRename", currentKey, renameBox.Text)
			end
		end)

		renameBox.FocusLost:Connect(function()
			if activeMode == "Anvil" and renameBox.TextEditable then
				hooks.onAction("AnvilRename", currentKey, renameBox.Text)
			end
		end)

		local anvilSlotDefs: { SlotDef } = {
			{ key = "inputA", x = 27, y = 47, aliases = { "left", "slot0", "1" } },
			{ key = "inputB", x = 76, y = 47, aliases = { "right", "slot1", "2" } },
			{ key = "output", x = 134, y = 47, isOutput = true, aliases = { "result", "slot2", "3" } },
		}
		buildSlotGroup(h, "Anvil", anvilSlotDefs)
		makePlusGlyph(h, 54, 49)
		local _, setAnvilErr = makeArrow(h, 102, 48)

		local costPill = box(h, 66, 68, 104, 12, rgb(24, 24, 24))
		costPill.BackgroundTransparency = 0.35
		costPill.ZIndex = 6
		costPill.Visible = false
		local costLbl = mcText(costPill, 2, 2, 100, 9, "", XP_GREEN, 7, Enum.TextXAlignment.Right)
		costLbl.ZIndex = 7

		modeRefreshers["Anvil"] = function(state: any)
			syncModeSlots("Anvil", state)
			local inA = readSlotFromState(state, anvilSlotDefs[1])
			local inB = readSlotFromState(state, anvilSlotDefs[2])
			local out = readSlotFromState(state, anvilSlotDefs[3])

			local hasInputA = inA ~= nil and inA.count > 0
			renameBox.TextEditable = hasInputA
			renameFill.BackgroundColor3 = if hasInputA then rgb(34, 34, 34) else rgb(92, 92, 92)
			renameBox.PlaceholderText = if hasInputA then "Name..." else ""

			if not hasInputA then
				lastAnvilSig = nil
				if renameBox:IsFocused() then
					renameBox:ReleaseFocus()
				end
				suppressRename = true
				renameBox.Text = ""
				suppressRename = false
			elseif not renameBox:IsFocused() then
				local stackA = inA :: InventoryTypes.ItemStack
				local sig = string.format("%d:%s:%s", stackA.itemId, stackA.customName or "", if stackA.durability then tostring(stackA.durability) else "")
				local targetText: string? = nil
				if type(state) == "table" and type(state.renameText) == "string" then
					targetText = state.renameText
				elseif type(state) == "table" and type(state.itemName) == "string" then
					targetText = state.itemName
				elseif lastAnvilSig ~= sig then
					local def = InventoryTypes.Items[stackA.itemId]
					targetText = stackA.customName or (if def then def.displayName else "")
				end
				lastAnvilSig = sig
				if targetText ~= nil and renameBox.Text ~= targetText then
					suppressRename = true
					renameBox.Text = targetText
					suppressRename = false
				end
			end

			local cost = if type(state) == "table" then tonumber(state.cost or state.repairCost) or 0 else 0
			local tooExp = type(state) == "table" and (state.tooExpensive == true or (cost >= 40 and state.creative ~= true))
			local playerLvl = if type(state) == "table" then tonumber(state.playerLevel) else nil
			local canAfford = if type(state) == "table" and state.canAfford ~= nil
				then state.canAfford == true
				elseif playerLvl ~= nil then playerLvl >= cost
				else true
			local explicitErr = type(state) == "table" and state.hasError == true

			setAnvilErr(explicitErr or (hasInputA and inB ~= nil and out == nil))

			if cost > 0 and (tooExp or out ~= nil) then
				costPill.Visible = true
				if tooExp then
					costLbl.Text = "Too Expensive!"
					costLbl.TextColor3 = ERROR_RED
				else
					costLbl.Text = string.format("Enchantment Cost: %d", cost)
					costLbl.TextColor3 = if canAfford then XP_GREEN else ERROR_RED
				end
			else
				costPill.Visible = false
			end
		end
	end

	---------------------------------------------------------
	-- 2. Enchanting ("Enchant")
	---------------------------------------------------------
	do
		local h = createHeader("Enchanting")
		mcText(h, 8, 6, 80, 9, "Enchant", TITLE_COLOR, 7).ZIndex = 4
		mcText(h, 8, 72, 50, 9, "Inventory", TITLE_COLOR, 7).ZIndex = 4

		-- Enchanting Book icon above Item & Lapis slots
		local bookFrame = box(h, 21, 18, 26, 22, rgb(118, 24, 24))
		bookFrame.ZIndex = 4
		box(bookFrame, 1, 1, 24, 20, rgb(156, 36, 36)).ZIndex = 4
		box(bookFrame, 3, 2, 9, 17, rgb(240, 228, 198)).ZIndex = 5
		box(bookFrame, 14, 2, 9, 17, rgb(240, 228, 198)).ZIndex = 5
		box(bookFrame, 12, 2, 2, 18, rgb(120, 88, 42)).ZIndex = 5
		box(bookFrame, 4, 5, 7, 1, rgb(135, 92, 165)).ZIndex = 6
		box(bookFrame, 4, 8, 6, 1, rgb(135, 92, 165)).ZIndex = 6
		box(bookFrame, 15, 5, 7, 1, rgb(135, 92, 165)).ZIndex = 6
		box(bookFrame, 15, 8, 5, 1, rgb(135, 92, 165)).ZIndex = 6
		box(bookFrame, 0, 0, 3, 3, rgb(235, 196, 64)).ZIndex = 6
		box(bookFrame, 23, 0, 3, 3, rgb(235, 196, 64)).ZIndex = 6

		local enchDefs: { SlotDef } = {
			{ key = "item", x = 15, y = 47, aliases = { "input", "target", "1" } },
			{ key = "lapis", x = 35, y = 47, fallbackItemName = "lapis_lazuli", aliases = { "fuel", "material", "2" } },
		}
		buildSlotGroup(h, "Enchanting", enchDefs)

		type EnchRow = {
			holder: Frame,
			pill: Frame,
			pillLbl: TextLabel,
			glyphLbl: TextLabel,
			hintLbl: TextLabel,
			costLbl: TextLabel,
			enabled: boolean,
			hovered: boolean,
			offerData: any,
			updateBg: () -> (),
		}
		local rows: { EnchRow } = {}

		for i = 1, 3 do
			local ry = 14 + (i - 1) * 19
			local row = box(h, 60, ry, 108, 19, rgb(54, 44, 34))
			row.ZIndex = 4
			local inner = box(row, 1, 1, 106, 17, rgb(92, 78, 62))
			inner.ZIndex = 5

			local pill = box(inner, 2, 1, 15, 15, rgb(44, 62, 132))
			pill.ZIndex = 6
			local pillLbl = mcText(pill, 0, 3, 15, 9, tostring(i), rgb(170, 210, 255), 7, Enum.TextXAlignment.Center)
			pillLbl.ZIndex = 7

			local glyphLbl = mcText(inner, 20, 1, 66, 8, "", rgb(104, 94, 64), 6)
			glyphLbl.ZIndex = 6
			local hintLbl = mcText(inner, 20, 8, 66, 8, "", rgb(212, 198, 136), 6)
			hintLbl.ZIndex = 6
			local costLbl = mcText(inner, 84, 7, 20, 9, "", XP_GREEN, 7, Enum.TextXAlignment.Right)
			costLbl.ZIndex = 7

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromScale(1, 1)
			btn.BackgroundTransparency = 1
			btn.Text = ""
			btn.ZIndex = 8
			btn.Parent = row

			local entry: EnchRow
			entry = {
				holder = row,
				pill = pill,
				pillLbl = pillLbl,
				glyphLbl = glyphLbl,
				hintLbl = hintLbl,
				costLbl = costLbl,
				enabled = false,
				hovered = false,
				offerData = nil,
				updateBg = function()
					if not entry.offerData or (tonumber(entry.offerData.cost or entry.offerData.level) or 0) <= 0 then
						inner.BackgroundColor3 = rgb(72, 62, 50)
						pill.BackgroundColor3 = rgb(62, 62, 62)
						pillLbl.TextColor3 = rgb(120, 120, 120)
						glyphLbl.TextColor3 = rgb(95, 86, 62)
						hintLbl.TextColor3 = rgb(120, 112, 86)
						costLbl.TextColor3 = rgb(78, 126, 48)
					elseif not entry.enabled then
						inner.BackgroundColor3 = rgb(82, 70, 56)
						pill.BackgroundColor3 = rgb(48, 56, 98)
						pillLbl.TextColor3 = rgb(135, 155, 210)
						glyphLbl.TextColor3 = rgb(95, 86, 60)
						hintLbl.TextColor3 = rgb(146, 134, 96)
						costLbl.TextColor3 = rgb(72, 136, 36)
					elseif entry.hovered then
						inner.BackgroundColor3 = rgb(164, 148, 108)
						pill.BackgroundColor3 = rgb(64, 98, 210)
						pillLbl.TextColor3 = WHITE
						glyphLbl.TextColor3 = rgb(255, 255, 180)
						hintLbl.TextColor3 = WHITE
						costLbl.TextColor3 = XP_GREEN
					else
						inner.BackgroundColor3 = rgb(126, 112, 86)
						pill.BackgroundColor3 = rgb(54, 82, 180)
						pillLbl.TextColor3 = rgb(210, 230, 255)
						glyphLbl.TextColor3 = rgb(210, 198, 126)
						hintLbl.TextColor3 = rgb(245, 236, 185)
						costLbl.TextColor3 = XP_GREEN
					end
				end,
			}

			local function hoverOffer(): TooltipInfo?
				if hooks.getCursorStack() ~= nil then
					return nil
				end
				local od = entry.offerData
				if not od then
					return nil
				end
				local reqLvl = tonumber(od.cost or od.level) or 0
				if reqLvl <= 0 then
					return nil
				end
				local hintStr: string? = if type(od.hint) == "string" and od.hint ~= "" then od.hint else nil
				if not hintStr and type(od.enchantId) == "string" and od.enchantId ~= "" then
					local eName = humanizeId(od.enchantId)
					hintStr = if type(od.enchantLevel) == "number" and od.enchantLevel > 1 then (eName .. " " .. toRoman(od.enchantLevel)) else eName
				end
				local title: string = if hintStr then (hintStr .. " . . . ?") else ("Enchant Tier " .. tostring(i))
				local lapisNeed = tonumber(od.lapisCost) or i
				local sub = string.format("Requires Level %d | %d Lapis Lazuli", reqLvl, lapisNeed)
				return {
					itemId = 0,
					count = 0,
					customTitle = title,
					customSub = sub,
					customColor = if entry.enabled then XP_GREEN else ERROR_RED,
				}
			end

			bindHover(btn, hoverOffer, function(hovered: boolean)
				entry.hovered = hovered
				entry.updateBg()
			end)
			ResponsiveUI.bindActivate(btn, function()
				if entry.enabled then
					hooks.onAction("EnchantSelect", currentKey, i)
				end
			end)
			rows[i] = entry
		end

		modeRefreshers["Enchanting"] = function(state: any)
			syncModeSlots("Enchanting", state)
			local offers = if type(state) == "table" and type(state.offers) == "table" then state.offers else {}
			local lapisStack = readSlotFromState(state, enchDefs[2])
			local lapisCount = if type(state) == "table" and type(state.lapisCount) == "number"
				then state.lapisCount
				elseif lapisStack then lapisStack.count
				else 0
			local playerLvl = if type(state) == "table" then tonumber(state.playerLevel) else nil
			local seed = if type(state) == "table" then (tonumber(state.seed) or 1) else 1

			for i = 1, 3 do
				local entry = rows[i]
				local od = offers[i]
				entry.offerData = od
				local reqLvl = if od then (tonumber(od.cost or od.level) or 0) else 0
				if reqLvl > 0 then
					local clampedCost = math.clamp(math.floor(reqLvl), 1, 30)
					local lapisNeed = (od and tonumber(od.lapisCost)) or i
					local canAfford = if od and od.canAfford ~= nil
						then od.canAfford == true
						elseif od and od.enabled ~= nil then od.enabled == true
						else (lapisCount >= lapisNeed and (playerLvl == nil or playerLvl >= clampedCost))
					entry.enabled = canAfford
					entry.pillLbl.Text = tostring(i)
					entry.costLbl.Text = tostring(clampedCost)
					entry.glyphLbl.Text = (od and od.glyphText) or ENCHANT_GLOW_GLYPHS[((seed + i - 1) % #ENCHANT_GLOW_GLYPHS) + 1]
					local hint = od and od.hint
					if not hint and od and type(od.enchantId) == "string" and od.enchantId ~= "" then
						local eName = humanizeId(od.enchantId)
						hint = if od.enchantLevel and od.enchantLevel > 1 then (eName .. " " .. toRoman(od.enchantLevel)) else eName
					end
					entry.hintLbl.Text = if hint and hint ~= "" then (hint .. "?") else "???"
				else
					entry.enabled = false
					entry.pillLbl.Text = ""
					entry.costLbl.Text = ""
					entry.glyphLbl.Text = ""
					entry.hintLbl.Text = ""
				end
				entry.updateBg()
			end
		end
	end

	---------------------------------------------------------
	-- 3. Brewing ("Brewing Stand")
	---------------------------------------------------------
	do
		local h = createHeader("Brewing")
		mcText(h, 8, 6, 160, 9, "Brewing Stand", TITLE_COLOR, 7, Enum.TextXAlignment.Center).ZIndex = 4
		mcText(h, 8, 72, 46, 9, "Inventory", TITLE_COLOR, 7).ZIndex = 4

		local pipeColor = rgb(88, 88, 88)
		box(h, 35, 25, 12, 2, pipeColor).ZIndex = 3
		box(h, 45, 25, 2, 22, pipeColor).ZIndex = 3
		box(h, 45, 45, 15, 2, pipeColor).ZIndex = 3
		box(h, 87, 35, 2, 16, pipeColor).ZIndex = 3
		box(h, 64, 48, 48, 2, pipeColor).ZIndex = 3
		box(h, 64, 48, 2, 4, pipeColor).ZIndex = 3
		box(h, 87, 48, 2, 10, pipeColor).ZIndex = 3
		box(h, 110, 48, 2, 4, pipeColor).ZIndex = 3

		buildSlotGroup(h, "Brewing", {
			{ key = "fuel", x = 17, y = 17, fallbackItemName = "blaze_powder", aliases = { "blaze", "5" } },
			{ key = "ingredient", x = 79, y = 17, aliases = { "top", "4" } },
			{ key = "bottle1", x = 56, y = 51, fallbackItemName = "glass_bottle", aliases = { "b1", "1" } },
			{ key = "bottle2", x = 79, y = 58, fallbackItemName = "glass_bottle", aliases = { "b2", "2" } },
			{ key = "bottle3", x = 102, y = 51, fallbackItemName = "glass_bottle", aliases = { "b3", "3" } },
		})

		-- Fuel bar at (60, 44, 18, 4)
		local fuelBg = box(h, 60, 44, 18, 4, rgb(52, 52, 52))
		fuelBg.ZIndex = 4
		local fuelFill = box(fuelBg, 0, 0, 0, 4, rgb(255, 178, 36))
		fuelFill.ZIndex = 5

		-- Animated bubbles at (63, 14, 12, 29)
		local bubbleClip = box(h, 63, 14, 12, 29, rgb(0, 0, 0))
		bubbleClip.BackgroundTransparency = 1
		bubbleClip.ClipsDescendants = true
		bubbleClip.ZIndex = 4
		local bubbleDots: { { f: Frame, baseY: number } } = {}
		local bubbleCoords = { { 1, 24 }, { 7, 20 }, { 2, 15 }, { 8, 11 }, { 3, 6 }, { 7, 2 } }
		for _, bc in bubbleCoords do
			local dot = box(bubbleClip, bc[1], bc[2], 3, 3, rgb(240, 240, 240))
			dot.ZIndex = 5
			dot.Visible = false
			table.insert(bubbleDots, { f = dot, baseY = bc[2] })
		end

		-- Vertical brew arrow at (97, 16, 9, 28)
		local brewBg = box(h, 97, 16, 9, 28, rgb(0, 0, 0))
		brewBg.BackgroundTransparency = 1
		brewBg.ZIndex = 4
		box(brewBg, 3, 0, 3, 21, rgb(120, 120, 120)).ZIndex = 4
		box(brewBg, 0, 21, 9, 2, rgb(120, 120, 120)).ZIndex = 4
		box(brewBg, 1, 23, 7, 2, rgb(120, 120, 120)).ZIndex = 4
		box(brewBg, 3, 25, 3, 3, rgb(120, 120, 120)).ZIndex = 4

		local brewClip = box(h, 97, 16, 9, 0, rgb(0, 0, 0))
		brewClip.BackgroundTransparency = 1
		brewClip.ClipsDescendants = true
		brewClip.ZIndex = 5
		box(brewClip, 3, 0, 3, 21, rgb(245, 245, 245)).ZIndex = 5
		box(brewClip, 0, 21, 9, 2, rgb(245, 245, 245)).ZIndex = 5
		box(brewClip, 1, 23, 7, 2, rgb(245, 245, 245)).ZIndex = 5
		box(brewClip, 3, 25, 3, 3, rgb(245, 245, 245)).ZIndex = 5

		modeRefreshers["Brewing"] = function(state: any)
			syncModeSlots("Brewing", state)
			local fuelFrac = 0
			local brewFrac = 0
			if type(state) == "table" then
				if type(state.fuelProgress) == "number" then
					fuelFrac = math.clamp(state.fuelProgress, 0, 1)
				elseif type(state.fuel) == "number" or type(state.fuelTime) == "number" then
					local ft = tonumber(state.fuel or state.fuelTime) or 0
					local tot = math.max(1, tonumber(state.fuelTotal) or 20)
					fuelFrac = math.clamp(ft / tot, 0, 1)
				end
				if type(state.brewProgress) == "number" then
					brewFrac = math.clamp(state.brewProgress, 0, 1)
				elseif type(state.brewTime) == "number" then
					local bt = tonumber(state.brewTime) or 0
					local tot = math.max(1, tonumber(state.brewTotal) or 400)
					brewFrac = if bt > 0 then math.clamp(1 - bt / tot, 0, 1) else 0
				end
			end
			fuelFill.Size = UDim2.fromOffset(math.round(18 * fuelFrac), 4)
			brewClip.Size = UDim2.fromOffset(9, math.round(28 * brewFrac))
			local activeBrew = brewFrac > 0 and brewFrac < 1
			local step = math.floor(brewFrac * 18) % 6
			for idx, b in bubbleDots do
				b.f.Visible = activeBrew and (((idx + step) % 2) == 0)
			end
		end
	end

	---------------------------------------------------------
	-- 4. Smithing ("Upgrade Gear")
	---------------------------------------------------------
	do
		local h = createHeader("Smithing")
		-- Small smithing hammer icon at (17, 9)
		local smIcon = box(h, 17, 9, 20, 20, rgb(0, 0, 0))
		smIcon.BackgroundTransparency = 1
		smIcon.ZIndex = 4
		box(smIcon, 2, 4, 15, 5, rgb(84, 84, 92)).ZIndex = 4
		box(smIcon, 8, 9, 4, 9, rgb(128, 92, 52)).ZIndex = 4

		mcText(h, 44, 15, 80, 9, "Upgrade Gear", TITLE_COLOR, 7).ZIndex = 4
		mcText(h, 8, 72, 80, 9, "Inventory", TITLE_COLOR, 7).ZIndex = 4

		local smithDefs: { SlotDef } = {
			{ key = "template", x = 8, y = 48, fallbackItemName = "netherite_upgrade_smithing_template", aliases = { "slot0", "1" } },
			{ key = "base", x = 26, y = 48, aliases = { "input", "slot1", "2" } },
			{ key = "addition", x = 44, y = 48, aliases = { "material", "slot2", "3" } },
			{ key = "output", x = 98, y = 48, isOutput = true, aliases = { "result", "slot3", "4" } },
		}
		buildSlotGroup(h, "Smithing", smithDefs)
		-- Compact 9x9 '+' glyph between Addition (44..62) and arrow (75..97)
		local plusS = box(h, 64, 52, 9, 9, rgb(0, 0, 0))
		plusS.BackgroundTransparency = 1
		plusS.ZIndex = 4
		box(plusS, 3, 0, 3, 9, rgb(139, 139, 139)).ZIndex = 4
		box(plusS, 0, 3, 9, 3, rgb(139, 139, 139)).ZIndex = 4
		local _, setSmithErr = makeArrow(h, 75, 49)

		-- Item type preview badge at (126, 16, 42, 60)
		local badge = box(h, 126, 16, 42, 60, rgb(68, 68, 68))
		badge.ZIndex = 4
		local badgeInner = box(badge, 1, 1, 40, 58, rgb(110, 110, 110))
		badgeInner.ZIndex = 5
		local badgeView = makeMiniItemView(badgeInner, 12, 12, 6)
		local trimSwatch = box(badgeInner, 30, 6, 6, 6, WHITE)
		trimSwatch.ZIndex = 7
		trimSwatch.Visible = false
		local badgeLbl = mcText(badgeInner, 2, 42, 36, 12, "PREVIEW", rgb(230, 230, 230), 6, Enum.TextXAlignment.Center)
		badgeLbl.ZIndex = 7

		modeRefreshers["Smithing"] = function(state: any)
			syncModeSlots("Smithing", state)
			local tpl = readSlotFromState(state, smithDefs[1])
			local base = readSlotFromState(state, smithDefs[2])
			local add = readSlotFromState(state, smithDefs[3])
			local out = readSlotFromState(state, smithDefs[4])

			local hasInputs = tpl ~= nil or base ~= nil or add ~= nil
			local explicitErr = type(state) == "table" and state.hasError == true
			setSmithErr(explicitErr or (hasInputs and out == nil and tpl ~= nil and base ~= nil and add ~= nil))

			local previewStack = out or base
			HudSprites.updateSlotContent(
				badgeView,
				previewStack and previewStack.itemId,
				1,
				previewStack and previewStack.durability,
				InventoryTypes.Items
			)
			local trimMat = (out and out.trimMaterial) or (type(state) == "table" and state.trimMaterial) or nil
			local matDef = if type(trimMat) == "string" then ItemComponentCatalog.TRIM_MATERIALS[trimMat] else nil
			if matDef then
				trimSwatch.Visible = true
				trimSwatch.BackgroundColor3 = matDef.color
			else
				trimSwatch.Visible = false
			end

			if out then
				if out.trimPattern or matDef then
					badgeLbl.Text = "TRIM"
					badgeLbl.TextColor3 = if matDef then matDef.color else rgb(255, 224, 110)
				else
					badgeLbl.Text = "UPGRADE"
					badgeLbl.TextColor3 = AQUA
				end
			elseif base then
				local bDef = InventoryTypes.Items[base.itemId]
				badgeLbl.Text = if bDef and bDef.armorSlot then string.upper(bDef.armorSlot) elseif bDef and bDef.toolType then string.upper(bDef.toolType) else "GEAR"
				badgeLbl.TextColor3 = rgb(215, 215, 215)
			else
				badgeLbl.Text = "GEAR"
				badgeLbl.TextColor3 = rgb(175, 175, 175)
			end
		end
	end

	---------------------------------------------------------
	-- 5. Stonecutter ("Stonecutter")
	---------------------------------------------------------
	do
		local h = createHeader("Stonecutter")
		mcText(h, 8, 6, 100, 9, "Stonecutter", TITLE_COLOR, 7).ZIndex = 4
		mcText(h, 8, 72, 80, 9, "Inventory", TITLE_COLOR, 7).ZIndex = 4

		local scDefs: { SlotDef } = {
			{ key = "input", x = 20, y = 33, aliases = { "1" } },
			{ key = "output", x = 143, y = 33, isOutput = true, aliases = { "result", "2" } },
		}
		buildSlotGroup(h, "Stonecutter", scDefs)

		local gridHolder = box(h, 52, 14, 64, 54, rgb(88, 88, 88))
		gridHolder.ZIndex = 4

		type ScCell = {
			bg: Frame,
			outline: UIStroke,
			view: HudSprites.SlotDisplay,
			recipeIdx: number?,
			resultId: number?,
			count: number,
			hovered: boolean,
			selected: boolean,
		}
		local cells: { ScCell } = {}
		local scRecipes: { { id: string?, resultId: number, count: number, index: number } } = {}
		local scSelectedIdx: number? = nil
		local scRowOffset = 0
		local updateScScroll: (number, number) -> ()

		local function refreshScGrid()
			local totalRows = math.ceil(#scRecipes / 4)
			local maxOffset = math.max(0, totalRows - 3)
			scRowOffset = math.clamp(scRowOffset, 0, maxOffset)
			updateScScroll(scRowOffset, maxOffset)

			for idx, cell in cells do
				local rIdx = scRowOffset * 4 + idx
				local rec = scRecipes[rIdx]
				if rec then
					cell.recipeIdx = rec.index
					cell.resultId = rec.resultId
					cell.count = rec.count
					cell.selected = (scSelectedIdx == rec.index)
					cell.bg.Visible = true
					cell.bg.BackgroundColor3 = if cell.selected
						then rgb(104, 152, 98)
						elseif cell.hovered then rgb(166, 166, 186)
						else rgb(138, 138, 138)
					cell.outline.Enabled = cell.selected or cell.hovered
					cell.outline.Color = if cell.selected then rgb(120, 255, 110) else WHITE
					HudSprites.updateSlotContent(cell.view, rec.resultId, rec.count, nil, InventoryTypes.Items)
				else
					cell.recipeIdx = nil
					cell.resultId = nil
					cell.count = 0
					cell.selected = false
					cell.bg.Visible = false
					cell.outline.Enabled = false
					HudSprites.updateSlotContent(cell.view, nil, nil, nil, InventoryTypes.Items)
				end
			end
		end

		updateScScroll = createScrollControl(h, 119, 14, 10, 54, function(dir: number)
			scRowOffset += dir
			refreshScGrid()
		end)

		for row = 0, 2 do
			for col = 0, 3 do
				local cellBg = box(gridHolder, col * 16, row * 18, 16, 18, rgb(138, 138, 138))
				cellBg.ZIndex = 5
				local stroke = Instance.new("UIStroke")
				stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				stroke.Thickness = 1
				stroke.Color = WHITE
				stroke.Enabled = false
				stroke.Parent = cellBg

				local view = makeMiniItemView(cellBg, 0, 1, 6)
				local btn = Instance.new("TextButton")
				btn.Size = UDim2.fromScale(1, 1)
				btn.BackgroundTransparency = 1
				btn.Text = ""
				btn.ZIndex = 8
				btn.Parent = cellBg

				local cell: ScCell
				cell = {
					bg = cellBg,
					outline = stroke,
					view = view,
					recipeIdx = nil :: number?,
					resultId = nil :: number?,
					count = 0,
					hovered = false,
					selected = false,
				}
				local function hoverCell(): TooltipInfo?
					local rId = cell.resultId
					if not rId then
						return nil
					end
					return makeStackTooltip({ itemId = rId, count = cell.count })
				end
				bindHover(btn, hoverCell, function(hovered: boolean)
					cell.hovered = hovered
					refreshScGrid()
				end)
				ResponsiveUI.bindActivate(btn, function()
					if cell.recipeIdx then
						scSelectedIdx = cell.recipeIdx
						refreshScGrid()
						hooks.onAction("StonecutterSelect", currentKey, cell.recipeIdx)
					end
				end)
				table.insert(cells, cell)
			end
		end

		modeWheelHandlers["Stonecutter"] = function(deltaY: number)
			scRowOffset += if deltaY > 0 then -1 else 1
			refreshScGrid()
		end

		modeRefreshers["Stonecutter"] = function(state: any)
			syncModeSlots("Stonecutter", state)
			table.clear(scRecipes)
			local rawList = if type(state) == "table" and type(state.recipes) == "table" then state.recipes else nil
			if rawList then
				for i, r in rawList do
					if type(r) == "table" and type(r.resultId) == "number" then
						table.insert(scRecipes, {
							id = r.id,
							resultId = r.resultId,
							count = tonumber(r.count) or 1,
							index = tonumber(r.index) or i,
						})
					end
				end
			else
				local inStack = readSlotFromState(state, scDefs[1])
				if inStack then
					for i, r in RecipeData.getStonecuttingOutputs(inStack.itemId) do
						table.insert(scRecipes, { id = r.id, resultId = r.resultId, count = r.count, index = i })
					end
				end
			end
			scSelectedIdx = if type(state) == "table" and type(state.selectedIndex) == "number" then state.selectedIndex else nil
			refreshScGrid()
		end
	end

	---------------------------------------------------------
	-- 6. Grindstone ("Repair & Disenchant")
	---------------------------------------------------------
	do
		local h = createHeader("Grindstone")
		mcText(h, 8, 6, 150, 9, "Repair & Disenchant", TITLE_COLOR, 7).ZIndex = 4
		mcText(h, 8, 72, 60, 9, "Inventory", TITLE_COLOR, 7).ZIndex = 4

		local grindDefs: { SlotDef } = {
			{ key = "inputA", x = 49, y = 19, aliases = { "top", "1" } },
			{ key = "inputB", x = 49, y = 40, aliases = { "bottom", "2" } },
			{ key = "output", x = 129, y = 34, isOutput = true, aliases = { "result", "3" } },
		}
		buildSlotGroup(h, "Grindstone", grindDefs)
		local _, setGrindErr = makeArrow(h, 88, 35)

		local xpNote = mcText(h, 74, 61, 94, 9, "", rgb(40, 130, 20), 6, Enum.TextXAlignment.Right)
		xpNote.ZIndex = 5

		local function hasNonCurseEnchants(st: InventoryTypes.ItemStack?): boolean
			if not st then
				return false
			end
			for _, map in { st.enchants, st.storedEnchants } do
				if map then
					for id in map do
						local eDef = ItemComponentCatalog.ENCHANTMENT_DEFS[id]
						if not (eDef and eDef.isCurse) then
							return true
						end
					end
				end
			end
			return false
		end

		modeRefreshers["Grindstone"] = function(state: any)
			syncModeSlots("Grindstone", state)
			local inA = readSlotFromState(state, grindDefs[1])
			local inB = readSlotFromState(state, grindDefs[2])
			local out = readSlotFromState(state, grindDefs[3])

			local hasIn = inA ~= nil or inB ~= nil
			local explicitErr = type(state) == "table" and state.hasError == true
			setGrindErr(explicitErr or (hasIn and out == nil))

			local xpRefund = if type(state) == "table" then tonumber(state.xpRefund or state.xpEstimate) else nil
			if xpRefund and xpRefund > 0 then
				xpNote.Text = string.format("XP Refund: +%d XP", math.floor(xpRefund))
				xpNote.TextColor3 = rgb(36, 132, 22)
			elseif hasNonCurseEnchants(inA) or hasNonCurseEnchants(inB) then
				xpNote.Text = "Disenchant: +XP"
				xpNote.TextColor3 = rgb(36, 132, 22)
			elseif hasIn and out == nil then
				xpNote.Text = "Invalid Combination"
				xpNote.TextColor3 = rgb(175, 42, 42)
			elseif out ~= nil then
				xpNote.Text = "Repaired Item"
				xpNote.TextColor3 = TITLE_COLOR
			else
				xpNote.Text = "Curses Retained"
				xpNote.TextColor3 = MUTED
			end
		end
	end

	---------------------------------------------------------
	-- 7. Loom ("Loom")
	---------------------------------------------------------
	do
		local h = createHeader("Loom")
		mcText(h, 8, 6, 80, 9, "Loom", TITLE_COLOR, 7).ZIndex = 4
		mcText(h, 8, 72, 60, 9, "Inventory", TITLE_COLOR, 7).ZIndex = 4

		local loomDefs: { SlotDef } = {
			{ key = "banner", x = 13, y = 26, fallbackItemName = "white_banner", aliases = { "1" } },
			{ key = "dye", x = 33, y = 26, fallbackItemName = "light_gray_dye", aliases = { "2" } },
			{ key = "pattern", x = 23, y = 45, fallbackItemName = "flower_banner_pattern", aliases = { "patternItem", "3" } },
			{ key = "output", x = 143, y = 58, isOutput = true, aliases = { "result", "4" } },
		}
		buildSlotGroup(h, "Loom", loomDefs)

		local patternGrid = box(h, 60, 14, 56, 56, rgb(76, 76, 76))
		patternGrid.ZIndex = 4

		-- Preview swatch at (141, 12, 20, 40)
		local swatchCard = box(h, 141, 12, 20, 40, rgb(84, 84, 84))
		swatchCard.ZIndex = 4
		local swatchBg = box(swatchCard, 2, 2, 16, 36, rgb(120, 120, 120))
		swatchBg.ZIndex = 5
		local swatchTop = box(swatchBg, 0, 0, 16, 10, WHITE)
		swatchTop.ZIndex = 6
		swatchTop.Visible = false
		local swatchMid = box(swatchBg, 5, 0, 6, 36, WHITE)
		swatchMid.ZIndex = 6
		swatchMid.Visible = false
		local swatchBot = box(swatchBg, 0, 26, 16, 10, WHITE)
		swatchBot.ZIndex = 6
		swatchBot.Visible = false
		local swatchMaxLbl = mcText(swatchBg, 0, 13, 16, 10, "MAX", ERROR_RED, 6, Enum.TextXAlignment.Center)
		swatchMaxLbl.ZIndex = 7
		swatchMaxLbl.Visible = false

		type PatternTile = {
			bg: Frame,
			glyph: TextLabel,
			outline: UIStroke,
			patternId: string?,
			patternIndex: number,
			hovered: boolean,
			selected: boolean,
		}
		local patTiles: { PatternTile } = {}
		local loomPatterns: { string } = {}
		local loomSelected: string? = nil
		local loomRowOffset = 0
		local updateLoomScroll: (number, number) -> ()

		local function patternShortGlyph(id: string): string
			if string.find(id, "border", 1, true) then return "[]" end
			if string.find(id, "cross", 1, true) then return "+" end
			if string.find(id, "stripe_top", 1, true) then return "^" end
			if string.find(id, "stripe_bottom", 1, true) then return "_" end
			if string.find(id, "stripe_left", 1, true) then return "[" end
			if string.find(id, "stripe_right", 1, true) then return "]" end
			if string.find(id, "stripe_center", 1, true) then return "|" end
			if string.find(id, "stripe_middle", 1, true) then return "-" end
			if string.find(id, "diagonal", 1, true) then return "/" end
			if string.find(id, "circle", 1, true) then return "o" end
			if string.find(id, "rhombus", 1, true) then return "<>" end
			if string.find(id, "triangle", 1, true) then return "^" end
			if string.find(id, "bricks", 1, true) then return "#" end
			if string.find(id, "gradient", 1, true) then return ":" end
			return string.upper(string.sub(id, 1, 2))
		end

		local function refreshPatternGrid()
			local totalRows = math.ceil(#loomPatterns / 4)
			local maxOffset = math.max(0, totalRows - 4)
			loomRowOffset = math.clamp(loomRowOffset, 0, maxOffset)
			updateLoomScroll(loomRowOffset, maxOffset)

			for idx, tile in patTiles do
				local pIdx = loomRowOffset * 4 + idx
				local pId = loomPatterns[pIdx]
				if pId then
					tile.patternId = pId
					tile.patternIndex = pIdx
					tile.selected = (loomSelected == pId)
					tile.bg.Visible = true
					tile.bg.BackgroundColor3 = if tile.selected
						then rgb(108, 154, 96)
						elseif tile.hovered then rgb(164, 164, 184)
						else rgb(138, 138, 138)
					tile.outline.Enabled = tile.selected or tile.hovered
					tile.outline.Color = if tile.selected then rgb(125, 255, 115) else WHITE
					tile.glyph.Text = patternShortGlyph(pId)
				else
					tile.patternId = nil
					tile.patternIndex = 0
					tile.selected = false
					tile.bg.Visible = false
					tile.outline.Enabled = false
					tile.glyph.Text = ""
				end
			end
		end

		updateLoomScroll = createScrollControl(h, 119, 14, 10, 56, function(dir: number)
			loomRowOffset += dir
			refreshPatternGrid()
		end)

		for row = 0, 3 do
			for col = 0, 3 do
				local tileBg = box(patternGrid, col * 14, row * 14, 14, 14, rgb(138, 138, 138))
				tileBg.ZIndex = 5
				local stroke = Instance.new("UIStroke")
				stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				stroke.Thickness = 1
				stroke.Color = WHITE
				stroke.Enabled = false
				stroke.Parent = tileBg

				local glyph = mcText(tileBg, 0, 3, 14, 9, "", rgb(40, 40, 40), 7, Enum.TextXAlignment.Center)
				glyph.ZIndex = 6

				local btn = Instance.new("TextButton")
				btn.Size = UDim2.fromScale(1, 1)
				btn.BackgroundTransparency = 1
				btn.Text = ""
				btn.ZIndex = 8
				btn.Parent = tileBg

				local tile: PatternTile
				tile = { bg = tileBg, glyph = glyph, outline = stroke, patternId = nil :: string?, patternIndex = 0, hovered = false, selected = false }
				local function hoverPat(): TooltipInfo?
					local pId = tile.patternId
					if hooks.getCursorStack() ~= nil or not pId then
						return nil
					end
					return { itemId = 0, count = 0, customTitle = humanizeId(pId), customColor = WHITE }
				end
				bindHover(btn, hoverPat, function(hovered: boolean)
					tile.hovered = hovered
					refreshPatternGrid()
				end)
				ResponsiveUI.bindActivate(btn, function()
					if tile.patternId then
						loomSelected = tile.patternId
						refreshPatternGrid()
						hooks.onAction("LoomSelect", currentKey, tile.patternId, tile.patternIndex)
					end
				end)
				table.insert(patTiles, tile)
			end
		end

		modeWheelHandlers["Loom"] = function(deltaY: number)
			loomRowOffset += if deltaY > 0 then -1 else 1
			refreshPatternGrid()
		end

		local function bannerBaseColor(st: InventoryTypes.ItemStack?): Color3?
			if not st then
				return nil
			end
			local def = InventoryTypes.Items[st.itemId]
			if not def then
				return nil
			end
			for cName, col in DYE_SWATCH_COLORS do
				if def.name == cName .. "_banner" or def.name == cName .. "_dye" then
					return col
				end
			end
			return def.iconColor
		end

		modeRefreshers["Loom"] = function(state: any)
			syncModeSlots("Loom", state)
			local bannerStack = readSlotFromState(state, loomDefs[1])
			local dyeStack = readSlotFromState(state, loomDefs[2])
			local patStack = readSlotFromState(state, loomDefs[3])

			table.clear(loomPatterns)
			if type(state) == "table" and type(state.patterns) == "table" then
				for _, p in state.patterns do
					if type(p) == "string" then
						table.insert(loomPatterns, p)
					end
				end
			elseif bannerStack and dyeStack then
				local matchedSpecial = false
				if patStack then
					for pId, pDef in ItemComponentCatalog.BANNER_PATTERNS do
						if pDef.patternItemId and pDef.patternItemId == patStack.itemId then
							table.insert(loomPatterns, pId)
							matchedSpecial = true
						end
					end
				end
				if not matchedSpecial then
					for _, pId in DEFAULT_LOOM_PATTERNS do
						table.insert(loomPatterns, pId)
					end
				end
			end

			if type(state) == "table" and type(state.selectedPattern) == "string" then
				loomSelected = state.selectedPattern
			elseif type(state) == "table" and type(state.selectedPattern) == "number" then
				loomSelected = loomPatterns[state.selectedPattern]
			elseif not (bannerStack and dyeStack) then
				loomSelected = nil
			end
			refreshPatternGrid()

			local baseCol = (type(state) == "table" and typeof(state.previewColor) == "Color3" and state.previewColor)
				or bannerBaseColor(bannerStack)
			local dyeCol = bannerBaseColor(dyeStack)
			local maxReached = type(state) == "table" and state.maxPatternsReached == true
			swatchMaxLbl.Visible = maxReached
			if baseCol then
				swatchBg.BackgroundColor3 = baseCol
				local patCol = dyeCol or WHITE
				local sel = loomSelected or ""
				swatchTop.Visible = string.find(sel, "top", 1, true) ~= nil or string.find(sel, "border", 1, true) ~= nil
				swatchMid.Visible = string.find(sel, "center", 1, true) ~= nil or string.find(sel, "cross", 1, true) ~= nil or string.find(sel, "stripe", 1, true) ~= nil
				swatchBot.Visible = string.find(sel, "bottom", 1, true) ~= nil or string.find(sel, "gradient", 1, true) ~= nil
				swatchTop.BackgroundColor3 = patCol
				swatchMid.BackgroundColor3 = patCol
				swatchBot.BackgroundColor3 = patCol
			else
				swatchBg.BackgroundColor3 = rgb(108, 108, 108)
				swatchTop.Visible = false
				swatchMid.Visible = false
				swatchBot.Visible = false
			end
		end
	end

	---------------------------------------------------------
	-- 8. Cartography ("Cartography Table")
	---------------------------------------------------------
	do
		local h = createHeader("Cartography")
		mcText(h, 8, 6, 150, 9, "Cartography Table", TITLE_COLOR, 7).ZIndex = 4
		mcText(h, 8, 72, 56, 9, "Inventory", TITLE_COLOR, 7).ZIndex = 4

		local cartoDefs: { SlotDef } = {
			{ key = "map", x = 15, y = 15, fallbackItemName = "filled_map", aliases = { "inputA", "1" } },
			{ key = "addition", x = 15, y = 52, aliases = { "inputB", "2" } },
			{ key = "output", x = 145, y = 39, isOutput = true, aliases = { "result", "3" } },
		}
		buildSlotGroup(h, "Cartography", cartoDefs)
		makePlusGlyph(h, 17, 36)
		local _, setCartoErr = makeArrow(h, 38, 36)

		-- Map mode preview card at (67, 13, 66, 66)
		local previewCard = box(h, 67, 13, 66, 66, rgb(76, 66, 48))
		previewCard.ZIndex = 4

		local cloneBack = box(previewCard, 21, 3, 42, 44, rgb(186, 170, 130))
		cloneBack.ZIndex = 5
		cloneBack.Visible = false
		box(cloneBack, 5, 7, 30, 12, rgb(124, 152, 92)).ZIndex = 5

		local mapPaper = box(previewCard, 2, 2, 62, 62, rgb(214, 198, 154))
		mapPaper.ZIndex = 6
		box(mapPaper, 6, 8, 30, 14, rgb(146, 174, 108)).ZIndex = 6
		box(mapPaper, 10, 14, 18, 8, rgb(104, 146, 198)).ZIndex = 7

		local lockIcon = Instance.new("ImageLabel")
		lockIcon.BorderSizePixel = 0
		lockIcon.BackgroundTransparency = 1
		lockIcon.Position = UDim2.fromOffset(50, 46)
		lockIcon.Size = UDim2.fromOffset(10, 14)
		lockIcon.ZIndex = 9
		lockIcon.Visible = false
		lockIcon.Parent = previewCard
		McTexturePack.applyGuiSprite(lockIcon, "icon_locked")

		local modeBadge = box(previewCard, 6, 36, 54, 12, rgb(42, 34, 24))
		modeBadge.ZIndex = 8
		local modeLbl = mcText(modeBadge, 2, 2, 50, 8, "MAP", rgb(255, 225, 110), 7, Enum.TextXAlignment.Center)
		modeLbl.ZIndex = 9
		local mapDetailLbl = mcText(previewCard, 4, 51, 58, 10, "", rgb(64, 52, 36), 6, Enum.TextXAlignment.Center)
		mapDetailLbl.ZIndex = 9

		modeRefreshers["Cartography"] = function(state: any)
			syncModeSlots("Cartography", state)
			local mapStack = readSlotFromState(state, cartoDefs[1])
			local addStack = readSlotFromState(state, cartoDefs[2])
			local outStack = readSlotFromState(state, cartoDefs[3])

			local addDef = if addStack then InventoryTypes.Items[addStack.itemId] else nil
			local addName = if addDef then addDef.name else ""
			local mapLocked = (mapStack and mapStack.mapLocked == true) or (type(state) == "table" and state.locked == true)
			local scale = (mapStack and mapStack.mapScale) or (type(state) == "table" and tonumber(state.scale)) or 0
			local mapId = (mapStack and mapStack.mapId) or (type(state) == "table" and tonumber(state.mapId))

			local explicitMode = if type(state) == "table" then (state.mode or state.cartographyMode) else nil
			local modeLabel = if type(explicitMode) == "string" and explicitMode ~= "" then string.upper(explicitMode) else ""
			if modeLabel == "" then
				if addName == "glass_pane" then
					modeLabel = "LOCKED"
				elseif addName == "paper" then
					modeLabel = string.format("ZOOM x%d", math.min(4, scale + 1))
				elseif addName == "map" then
					modeLabel = "CLONE"
				elseif mapStack then
					modeLabel = "MAP"
				else
					modeLabel = "EMPTY"
				end
			elseif modeLabel == "ZOOM" then
				local nextScale = if type(state) == "table" and type(state.nextScale) == "number" then state.nextScale else math.min(4, scale + 1)
				modeLabel = string.format("ZOOM x%d", nextScale)
			end

			local isErr = (type(state) == "table" and state.hasError == true)
				or (mapStack ~= nil and addStack ~= nil and outStack == nil)
				or (mapLocked and (addName == "paper" or addName == "glass_pane"))
				or (addName == "paper" and scale >= 4)
			setCartoErr(isErr)

			local isClone = modeLabel == "CLONE"
			cloneBack.Visible = isClone
			if isClone then
				mapPaper.Position = UDim2.fromOffset(3, 18)
				mapPaper.Size = UDim2.fromOffset(42, 44)
			else
				mapPaper.Position = UDim2.fromOffset(2, 2)
				mapPaper.Size = UDim2.fromOffset(62, 62)
			end
			lockIcon.Visible = modeLabel == "LOCKED" or mapLocked == true
			modeLbl.Text = modeLabel
			modeLbl.TextColor3 = if isErr
				then ERROR_RED
				elseif modeLabel == "LOCKED" then rgb(255, 196, 85)
				elseif string.sub(modeLabel, 1, 4) == "ZOOM" then AQUA
				elseif modeLabel == "CLONE" then XP_GREEN
				else rgb(240, 224, 178)

			if mapId ~= nil then
				mapDetailLbl.Text = string.format("#%d Scale %d", mapId, scale)
			elseif mapStack then
				mapDetailLbl.Text = string.format("Scale %d", scale)
			else
				mapDetailLbl.Text = "Place Map"
			end
		end
	end

	---------------------------------------------------------
	-- 9. Merchant (276x166 Villager Trading Screen)
	---------------------------------------------------------
	do
		local h = createHeader("Merchant", true)
		mcText(h, 5, 6, 88, 9, "Trades", TITLE_COLOR, 7, Enum.TextXAlignment.Center).ZIndex = 4
		local profHeader = mcText(h, 107, 6, 152, 9, "Villager - Level 1", TITLE_COLOR, 7, Enum.TextXAlignment.Center)
		profHeader.ZIndex = 4
		mcText(h, 108, 72, 80, 9, "Inventory", TITLE_COLOR, 7).ZIndex = 4

		-- Emerald XP progress bar at (136, 16, 102, 5)
		local xpBg = box(h, 136, 16, 102, 5, rgb(44, 44, 44))
		xpBg.ZIndex = 4
		local xpBgImg = Instance.new("ImageLabel")
		xpBgImg.BorderSizePixel = 0
		xpBgImg.BackgroundTransparency = 1
		xpBgImg.Size = UDim2.fromScale(1, 1)
		xpBgImg.ZIndex = 4
		xpBgImg.Parent = xpBg
		McTexturePack.applyGuiSprite(xpBgImg, "xp_bg")

		local xpFuture = box(xpBg, 0, 0, 0, 5, rgb(134, 240, 128))
		xpFuture.ZIndex = 5
		local xpFill = box(xpBg, 0, 0, 0, 5, rgb(42, 204, 68))
		xpFill.ZIndex = 6
		local xpFillImg = Instance.new("ImageLabel")
		xpFillImg.BorderSizePixel = 0
		xpFillImg.BackgroundTransparency = 1
		xpFillImg.Size = UDim2.fromScale(1, 1)
		xpFillImg.ZIndex = 6
		xpFillImg.Parent = xpFill

		buildSlotGroup(h, "Merchant", {
			{ key = "buy1", x = 136, y = 37, aliases = { "costA", "inputA", "1" } },
			{ key = "buy2", x = 162, y = 37, aliases = { "costB", "inputB", "2" } },
			{ key = "output", x = 220, y = 38, isOutput = true, aliases = { "result", "3" } },
		})
		local _, setMerchantOutOfStock = makeArrow(h, 189, 39)

		-- Left column (5, 18, 88, 140) scrollable Villager offer rows (7 rows x 20px)
		local offersBox = box(h, 5, 18, 88, 140, rgb(84, 84, 84))
		offersBox.ZIndex = 4

		type OfferRow = {
			holder: Frame,
			body: Frame,
			costAView: HudSprites.SlotDisplay,
			costBView: HudSprites.SlotDisplay,
			resView: HudSprites.SlotDisplay,
			arrowLbl: TextLabel,
			offerIndex: number?,
			offerData: any,
			hovered: boolean,
			selected: boolean,
		}
		local offerRows: { OfferRow } = {}
		local merchantOffers: { any } = {}
		local merchantSelected: number? = nil
		local merchantOffset = 0
		local updateMerchantScroll: (number, number) -> ()

		local function refreshOffers()
			local maxOff = math.max(0, #merchantOffers - 7)
			merchantOffset = math.clamp(merchantOffset, 0, maxOff)
			updateMerchantScroll(merchantOffset, maxOff)

			for idx, row in offerRows do
				local oIdx = merchantOffset + idx
				local off = merchantOffers[oIdx]
				row.offerData = off
				if off then
					row.offerIndex = oIdx
					row.selected = (merchantSelected == oIdx)
					row.holder.Visible = true
					local outOfStock = off.outOfStock == true
						or (type(off.uses) == "number" and type(off.maxUses) == "number" and off.uses >= off.maxUses)
					row.body.BackgroundColor3 = if outOfStock
						then rgb(104, 96, 96)
						elseif row.selected then rgb(124, 168, 118)
						elseif row.hovered then rgb(168, 168, 188)
						else rgb(146, 146, 146)

					local cA: InventoryTypes.ItemStack? = off.costA
					local cB: InventoryTypes.ItemStack? = off.costB
					local res: InventoryTypes.ItemStack? = off.result
					HudSprites.updateSlotContent(row.costAView, cA and cA.itemId, cA and cA.count, cA and cA.durability, InventoryTypes.Items)
					HudSprites.updateSlotContent(row.costBView, cB and cB.itemId, cB and cB.count, cB and cB.durability, InventoryTypes.Items)
					HudSprites.updateSlotContent(row.resView, res and res.itemId, res and res.count, res and res.durability, InventoryTypes.Items)
					row.arrowLbl.Text = if outOfStock then "X" else "->"
					row.arrowLbl.TextColor3 = if outOfStock then ERROR_RED else rgb(64, 64, 64)
				else
					row.offerIndex = nil
					row.selected = false
					row.holder.Visible = false
				end
			end
		end

		updateMerchantScroll = createScrollControl(h, 94, 18, 6, 140, function(dir: number)
			merchantOffset += dir
			refreshOffers()
		end)

		for i = 1, 7 do
			local rowFrame = box(offersBox, 0, (i - 1) * 20, 88, 20, rgb(56, 56, 56))
			rowFrame.ZIndex = 5
			local body = box(rowFrame, 1, 1, 86, 18, rgb(146, 146, 146))
			body.ZIndex = 5

			local costAView = makeMiniItemView(body, 3, 1, 6)
			local costBView = makeMiniItemView(body, 28, 1, 6)
			local arrowLbl = mcText(body, 48, 5, 16, 9, "->", rgb(64, 64, 64), 7, Enum.TextXAlignment.Center)
			arrowLbl.ZIndex = 7
			local resView = makeMiniItemView(body, 66, 1, 6)

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromScale(1, 1)
			btn.BackgroundTransparency = 1
			btn.Text = ""
			btn.ZIndex = 8
			btn.Parent = rowFrame

			local entry: OfferRow
			entry = {
				holder = rowFrame,
				body = body,
				costAView = costAView,
				costBView = costBView,
				resView = resView,
				arrowLbl = arrowLbl,
				offerIndex = nil :: number?,
				offerData = nil :: any,
				hovered = false,
				selected = false,
			}

			local function selectOffer()
				if entry.offerIndex then
					merchantSelected = entry.offerIndex
					refreshOffers()
					hooks.onAction("MerchantSelect", currentKey, entry.offerIndex)
				end
			end

			local function hoverOfferRow(): TooltipInfo?
				local off = entry.offerData
				if not off then
					return nil
				end
				local bw = math.max(1, body.AbsoluteSize.X)
				local relX = (UserInputService:GetMouseLocation().X - body.AbsolutePosition.X) / bw
				local fieldKey: "costA" | "costB" | "result" = if relX < 0.28
					then "costA"
					elseif relX < 0.56 and off.costB ~= nil then "costB"
					else "result"
				local st: InventoryTypes.ItemStack? = off[fieldKey] or off.result
				if not st then
					return nil
				end
				local tip = makeStackTooltip(st)
				if tip and fieldKey == "result" then
					local outOfStock = off.outOfStock == true
						or (type(off.uses) == "number" and type(off.maxUses) == "number" and off.uses >= off.maxUses)
					if outOfStock then
						tip.customSub = if tip.customSub then (tip.customSub .. " | Out of stock") else "Out of stock"
						tip.customColor = ERROR_RED
					end
				end
				return tip
			end

			bindHover(btn, hoverOfferRow, function(hovered: boolean)
				entry.hovered = hovered
				refreshOffers()
			end)
			ResponsiveUI.bindActivate(btn, selectOffer)

			offerRows[i] = entry
		end

		modeWheelHandlers["Merchant"] = function(deltaY: number)
			merchantOffset += if deltaY > 0 then -1 else 1
			refreshOffers()
		end

		modeRefreshers["Merchant"] = function(state: any)
			syncModeSlots("Merchant", state)
			local prof: string = if type(state) == "table" and type(state.profession) == "string" and state.profession ~= ""
				then state.profession
				else "Villager"
			local lvl = if type(state) == "table" and type(state.level) == "number" then math.floor(state.level) else 1
			profHeader.Text = if lvl > 0 then string.format("%s - Level %d", prof, lvl) else prof

			local xpFrac = 0
			local futFrac = 0
			if type(state) == "table" then
				if type(state.xpProgress) == "number" then
					xpFrac = math.clamp(state.xpProgress, 0, 1)
				elseif type(state.xp) == "number" then
					local xpMin = tonumber(state.xpMin) or 0
					local xpMax = math.max(xpMin + 1, tonumber(state.xpMax) or 10)
					xpFrac = math.clamp((state.xp - xpMin) / (xpMax - xpMin), 0, 1)
					if type(state.futureXp) == "number" and state.futureXp > 0 then
						futFrac = math.clamp((state.xp + state.futureXp - xpMin) / (xpMax - xpMin), xpFrac, 1)
					end
				end
			end
			local fillW = math.round(102 * xpFrac)
			xpFill.Size = UDim2.fromOffset(fillW, 5)
			xpFuture.Size = UDim2.fromOffset(math.round(102 * futFrac), 5)
			if fillW > 0 then
				McTexturePack.applyGuiSprite(xpFillImg, "xp_fill", fillW / 102, 1)
			else
				xpFillImg.Visible = false
			end

			table.clear(merchantOffers)
			if type(state) == "table" and type(state.offers) == "table" then
				for _, off in state.offers do
					table.insert(merchantOffers, off)
				end
			end
			merchantSelected = if type(state) == "table" and type(state.selectedOffer) == "number"
				then state.selectedOffer
				else merchantSelected
			local selOff = if merchantSelected then merchantOffers[merchantSelected] else nil
			local selOutOfStock = selOff ~= nil and (
				selOff.outOfStock == true
				or (type(selOff.uses) == "number" and type(selOff.maxUses) == "number" and selOff.uses >= selOff.maxUses)
			)
			setMerchantOutOfStock(selOutOfStock)
			refreshOffers()
		end
	end

	---------------------------------------------------------
	-- 10. Lectern ("Lectern")
	---------------------------------------------------------
	do
		local h = createHeader("Lectern")
		local headerLbl = mcText(h, 8, 6, 150, 9, "Lectern", TITLE_COLOR, 7)
		headerLbl.ZIndex = 4

		local pageOuter = box(h, 14, 18, 148, 108, rgb(104, 72, 38))
		pageOuter.ZIndex = 4
		local pageInner = box(pageOuter, 2, 2, 144, 104, rgb(245, 232, 198))
		pageInner.ZIndex = 5
		local pageText = mcText(pageInner, 5, 5, 134, 94, "", rgb(36, 24, 16), 8)
		pageText.TextWrapped = true
		pageText.ZIndex = 6

		local pageReadout = mcText(h, 60, 132, 56, 10, "Page 1/1", TITLE_COLOR, 7, Enum.TextXAlignment.Center)
		pageReadout.ZIndex = 5

		local currentPage = 1
		local totalPages = 1
		local localPages: { string } = {}

		local prevBtn: StoneButton
		local nextBtn: StoneButton
		local takeBtn: StoneButton

		local function syncLecternView(hasBook: boolean)
			if not hasBook then
				pageText.Text = "No book on lectern."
				pageText.TextColor3 = rgb(135, 118, 92)
				pageReadout.Text = "Page 0/0"
				prevBtn.setEnabled(false)
				nextBtn.setEnabled(false)
				takeBtn.setEnabled(false)
				return
			end
			pageText.TextColor3 = rgb(36, 24, 16)
			totalPages = math.max(1, totalPages)
			currentPage = math.clamp(currentPage, 1, totalPages)
			pageText.Text = localPages[currentPage] or ""
			pageReadout.Text = string.format("Page %d/%d", currentPage, totalPages)
			prevBtn.setEnabled(currentPage > 1)
			nextBtn.setEnabled(currentPage < totalPages)
			takeBtn.setEnabled(true)
		end

		prevBtn = makeStoneButton(h, 14, 130, 44, 14, "< Prev", function()
			if currentPage > 1 then
				currentPage -= 1
				syncLecternView(true)
				hooks.onAction("LecternPage", currentKey, currentPage, "prev")
			end
		end)
		nextBtn = makeStoneButton(h, 118, 130, 44, 14, "Next >", function()
			if currentPage < totalPages then
				currentPage += 1
				syncLecternView(true)
				hooks.onAction("LecternPage", currentKey, currentPage, "next")
			end
		end)
		takeBtn = makeStoneButton(h, 48, 147, 80, 14, "Take Book", function()
			hooks.onAction("LecternTakeBook", currentKey)
		end)

		modeRefreshers["Lectern"] = function(state: any)
			table.clear(localPages)
			if type(state) == "table" then
				headerLbl.Text = if type(state.title) == "string" and state.title ~= "" then state.title else "Lectern"
				if type(state.pages) == "table" then
					for _, p in state.pages do
						table.insert(localPages, tostring(p))
					end
				elseif type(state.pageText) == "string" then
					table.insert(localPages, state.pageText)
				end
				totalPages = math.max(#localPages, tonumber(state.totalPages) or 0)
				currentPage = tonumber(state.page) or 1
				local hasBook = state.hasBook ~= false and (totalPages > 0 or state.canTakeBook == true)
				syncLecternView(hasBook)
			else
				headerLbl.Text = "Lectern"
				totalPages = 0
				currentPage = 0
				syncLecternView(false)
			end
		end
	end

	local wheelConn = UserInputService.InputChanged:Connect(function(input: InputObject)
		local curMode = activeMode
		if not rootFrame.Visible or not curMode then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			local fn = modeWheelHandlers[curMode]
			if fn then
				local pos = Vector2.new(input.Position.X, input.Position.Y)
				local sg = rootFrame:FindFirstAncestorOfClass("ScreenGui")
				local igInset = sg ~= nil and sg.IgnoreGuiInset == true
				if ResponsiveUI.isPointInGui(rootFrame, pos, igInset, true) then
					fn(input.Position.Z)
				end
			end
		end
	end)

	local function applyState(mode: string, state: any)
		activeState = state
		currentKey = if type(state) == "table" and type(state.key) == "string" then state.key else nil
		local refresher = modeRefreshers[mode]
		if refresher then
			refresher(state)
		end
	end

	local function setVisibleMode(mode: string?, state: any?)
		clearHover(nil)
		local norm = normalizeMode(mode)
		if not norm then
			activeMode = nil
			activeState = nil
			currentKey = nil
			rootFrame.Visible = false
			stdPanel.Visible = false
			merchantPanel.Visible = false
			for _, hdr in modeHeaders do
				hdr.Visible = false
			end
			hooks.sharedInvHost.Visible = true
			return
		end

		activeMode = norm
		local isMerchant = norm == "Merchant"
		rootFrame.Position = UDim2.fromOffset(if isMerchant then -138 else -88, -83)
		rootFrame.Size = UDim2.fromOffset(if isMerchant then 276 else 176, 166)
		rootFrame.Visible = true
		stdPanel.Visible = not isMerchant
		merchantPanel.Visible = isMerchant

		for name, hdr in modeHeaders do
			hdr.Visible = (name == norm)
		end

		if norm == "Lectern" then
			hooks.sharedInvHost.Parent = stdPanel
			hooks.sharedInvHost.Position = UDim2.fromOffset(8, 84)
			hooks.sharedInvHost.Visible = false
		elseif isMerchant then
			hooks.sharedInvHost.Parent = merchantPanel
			hooks.sharedInvHost.Position = UDim2.fromOffset(108, 84)
			hooks.sharedInvHost.Visible = true
		else
			hooks.sharedInvHost.Parent = stdPanel
			hooks.sharedInvHost.Position = UDim2.fromOffset(8, 84)
			hooks.sharedInvHost.Visible = true
		end

		applyState(norm, state)
	end

	return {
		frame = rootFrame,
		setVisibleMode = setVisibleMode,
		refresh = function(state: any?)
			if activeMode then
				applyState(activeMode, state)
			end
		end,
		getActiveMode = function(): string?
			return activeMode
		end,
		getSlotView = function(slotKey: string): any?
			local map = if activeMode then modeSlots[activeMode] else nil
			local entry = if map then map[slotKey] else nil
			return if entry then entry.slot.view else nil
		end,
		restoreSlot = function(slotKey: string)
			local map = if activeMode then modeSlots[activeMode] else nil
			local entry = if map then map[slotKey] else nil
			if not entry then
				return
			end
			local st = readSlotFromState(activeState, entry.def)
			HudSprites.updateSlotContent(
				entry.slot.view,
				st and st.itemId,
				st and st.count,
				st and st.durability,
				InventoryTypes.Items
			)
			local isEmpty = st == nil or (st.count or 0) <= 0
			if entry.slot.emptyIcon then
				entry.slot.emptyIcon.Visible = isEmpty
			end
			if entry.hintImg then
				entry.hintImg.Visible = isEmpty
			end
		end,
		destroy = function()
			clearHover(nil)
			wheelConn:Disconnect()
			rootFrame:Destroy()
		end,
	}
end

return WorkstationUI
