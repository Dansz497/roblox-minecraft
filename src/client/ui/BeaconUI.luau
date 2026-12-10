--!strict
-- Authentic 230x219 Minecraft 1.21.1 BeaconScreen UI module integrated with InventoryUI.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BeaconData = require(ReplicatedStorage.Shared.data.BeaconData)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local HudSprites = require(script.Parent.HudSprites)
local McSound = require(script.Parent.Parent.effects.McSound)
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)
local ResponsiveUI = require(script.Parent.ResponsiveUI)
local InventoryState = require(script.Parent.Parent.state.InventoryState)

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

export type BeaconUIHooks = {
	parent: GuiObject,
	box: (parent: GuiObject, x: number, y: number, w: number, h: number, color: Color3) -> Frame,
	mcPanel: (parent: GuiObject, x: number, y: number, w: number, h: number, bgColor: Color3?) -> Frame,
	mcText: (parent: GuiObject, x: number, y: number, w: number, h: number, str: string, color: Color3, size: number?, align: Enum.TextXAlignment?) -> TextLabel,
	mcSlot: (parent: GuiObject, x: number, y: number, size: number, emptyIconKey: string?, onClick: (button: number) -> ()) -> any,
	registerSlotTarget: (target: any) -> (),
	setHoverProvider: (fn: (() -> TooltipInfo?)?) -> (),
	clearHoverProvider: (fn: (() -> TooltipInfo?)?) -> (),
	onPaymentActivate: (button: number) -> (),
	onRequestClose: () -> (),
}

export type BeaconUIHandle = {
	frame: Frame,
	paySlot: any,
	setVisible: (visible: boolean) -> (),
	refresh: (snap: InventoryState.BeaconSnapshot?) -> (),
	restorePaySlot: () -> (),
	destroy: () -> (),
}

local PAYMENT_SHOWCASE_X: { number } = { 20, 41, 63, 86, 108 }

type ButtonEntry = {
	holder: Frame,
	bgImg: ImageLabel,
	iconImg: ImageLabel,
	fbFrame: Frame,
	btn: TextButton,
	hovered: boolean,
	active: boolean,
	selected: boolean,
	update: () -> (),
}

local BeaconUI = {}

function BeaconUI.create(hooks: BeaconUIHooks): BeaconUIHandle
	local panel = hooks.mcPanel(hooks.parent, -115, -109, 230, 219)
	panel.Name = "BeaconWindow"
	panel.Visible = false
	panel.Active = true
	panel.ZIndex = 2

	-- Dark slate/stone container inset panels behind Primary and Secondary Power sections
	hooks.box(panel, 7, 17, 100, 81, rgb(84, 84, 84)).ZIndex = 2
	hooks.box(panel, 8, 18, 98, 79, rgb(138, 138, 138)).ZIndex = 2
	hooks.box(panel, 113, 17, 110, 81, rgb(84, 84, 84)).ZIndex = 2
	hooks.box(panel, 114, 18, 108, 79, rgb(138, 138, 138)).ZIndex = 2

	-- Separator above payment bar + player inventory
	hooks.box(panel, 7, 102, 216, 1, rgb(85, 85, 85)).ZIndex = 2

	-- Minecraft Java BeaconScreen coordinates: Primary Power (x=62, y=10), Secondary Power (x=169, y=10)
	local primLbl = hooks.mcText(panel, 7, 6, 100, 9, "Primary Power", rgb(64, 64, 64), 7, Enum.TextXAlignment.Center)
	primLbl.ZIndex = 4
	local secLbl = hooks.mcText(panel, 114, 6, 110, 9, "Secondary Power", rgb(64, 64, 64), 7, Enum.TextXAlignment.Center)
	secLbl.ZIndex = 4

	local statusLbl = hooks.mcText(panel, 114, 86, 108, 9, "Tier 0/4", rgb(64, 64, 64), 6, Enum.TextXAlignment.Center)
	statusLbl.ZIndex = 4

	local invLbl = hooks.mcText(panel, 36, 127, 80, 9, "Inventory", rgb(64, 64, 64), 7, Enum.TextXAlignment.Left)
	invLbl.ZIndex = 4

	-- Close 'X' top-right corner
	local closeFrame = hooks.mcPanel(panel, 215, 3, 12, 12, rgb(172, 62, 62))
	closeFrame.ZIndex = 12
	local closeLbl = hooks.mcText(closeFrame, 0, 2, 12, 9, "X", rgb(255, 255, 255), 7, Enum.TextXAlignment.Center)
	closeLbl.ZIndex = 13
	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromScale(1, 1)
	closeBtn.BackgroundTransparency = 1
	closeBtn.Text = ""
	closeBtn.ZIndex = 14
	closeBtn.Parent = closeFrame
	ResponsiveUI.bindActivate(closeBtn, function()
		hooks.onRequestClose()
	end)

	-- Payment item showcase strip (Netherite Ingot, Emerald, Diamond, Gold Ingot, Iron Ingot)
	for i, itemId in BeaconData.PAYMENT_DISPLAY_ORDER do
		local x = PAYMENT_SHOWCASE_X[i] or (20 + (i - 1) * 22)
		local h = hooks.box(panel, x, 109, 16, 16, rgb(0, 0, 0))
		h.BackgroundTransparency = 1
		h.ZIndex = 4
		local view = HudSprites.createSlotContent(h, 4)
		HudSprites.updateSlotContent(view, itemId, 1, nil, InventoryTypes.Items)
		local slash = hooks.mcText(panel, x + 16, 113, 6, 9, if i < #BeaconData.PAYMENT_DISPLAY_ORDER then "" else "", rgb(85, 85, 85), 6)
		slash.ZIndex = 3
	end

	local selectedPrimary: string? = nil
	local selectedSecondary: string? = nil
	local currentLevels = 0
	local currentKey: string? = nil
	local hasPayment = false
	local cachedPayment: InventoryTypes.ItemStack? = nil

	local buttons: { ButtonEntry } = {}
	local effectIcons: { [string]: Content? } = {}

	local function getEffectIcon(effectId: string): Content?
		if effectIcons[effectId] == nil then
			effectIcons[effectId] = McTexturePack.getMobEffectIconContent(BeaconData.getIconKey(effectId))
		end
		return effectIcons[effectId]
	end

	local function refreshAllButtons()
		for _, entry in buttons do
			entry.update()
			local spriteKey = if not entry.active
				then "beacon_btn_dis"
				elseif entry.selected then "beacon_btn_sel"
				elseif entry.hovered then "beacon_btn_hl"
				else "beacon_btn"
			if McTexturePack.applyGuiSprite(entry.bgImg, spriteKey) then
				entry.fbFrame.Visible = false
			else
				entry.fbFrame.Visible = true
				entry.fbFrame.BackgroundColor3 = if not entry.active
					then rgb(102, 102, 102)
					elseif entry.selected then rgb(76, 166, 154)
					elseif entry.hovered then rgb(134, 178, 172)
					else rgb(146, 146, 146)
			end
			entry.iconImg.ImageTransparency = if entry.active then 0 else 0.55
		end
	end

	local function makeBeaconButton(
		x: number,
		y: number,
		getTooltip: () -> TooltipInfo?,
		onPress: () -> (),
		onUpdate: (entry: ButtonEntry) -> ()
	): ButtonEntry
		local holder = hooks.box(panel, x, y, 22, 22, rgb(0, 0, 0))
		holder.BackgroundTransparency = 1
		holder.ZIndex = 5

		local fb = hooks.box(holder, 0, 0, 22, 22, rgb(146, 146, 146))
		fb.ZIndex = 4
		local bgImg = Instance.new("ImageLabel")
		bgImg.BackgroundTransparency = 1
		bgImg.BorderSizePixel = 0
		bgImg.Size = UDim2.fromScale(1, 1)
		bgImg.ZIndex = 5
		bgImg.Parent = holder

		local iconImg = Instance.new("ImageLabel")
		iconImg.BackgroundTransparency = 1
		iconImg.BorderSizePixel = 0
		iconImg.Position = UDim2.fromOffset(2, 2)
		iconImg.Size = UDim2.fromOffset(18, 18)
		iconImg.ResampleMode = Enum.ResamplerMode.Pixelated
		iconImg.ZIndex = 6
		iconImg.Parent = holder

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromScale(1, 1)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.ZIndex = 8
		btn.Parent = holder

		local entry: ButtonEntry
		local hoverFn = function(): TooltipInfo?
			return getTooltip()
		end
		entry = {
			holder = holder,
			bgImg = bgImg,
			iconImg = iconImg,
			fbFrame = fb,
			btn = btn,
			hovered = false,
			active = false,
			selected = false,
			update = function()
				onUpdate(entry)
			end,
		}
		btn.MouseEnter:Connect(function()
			entry.hovered = true
			hooks.setHoverProvider(hoverFn)
			refreshAllButtons()
		end)
		btn.MouseLeave:Connect(function()
			entry.hovered = false
			hooks.clearHoverProvider(hoverFn)
			refreshAllButtons()
		end)
		ResponsiveUI.bindActivate(btn, function()
			if not entry.active then
				return
			end
			onPress()
		end)
		table.insert(buttons, entry)
		return entry
	end

	-- Primary power buttons matching BeaconBlockEntity.BEACON_EFFECTS tiers 0..2
	for tierIdx = 0, 2 do
		local list = BeaconData.TIERS[tierIdx + 1]
		local totalW = #list * 22 + (#list - 1) * 2
		for col, effId in list do
			local bx = 76 + col * 24 - math.floor(totalW / 2) - 24
			local by = 22 + tierIdx * 25
			local info = BeaconData.EFFECT_BY_ID[effId]
			local label = if info then info.displayName else effId
			local e: ButtonEntry
			e = makeBeaconButton(bx, by, function()
				return {
					itemId = 0,
					count = 0,
					customTitle = label,
					customSub = if currentLevels >= (tierIdx + 1) then nil else string.format("Requires Tier %d Pyramid", tierIdx + 1),
					customColor = if currentLevels >= (tierIdx + 1) then rgb(255, 255, 255) else rgb(255, 110, 110),
				}
			end, function()
				if selectedPrimary == effId then
					return
				end
				if selectedSecondary == selectedPrimary then
					selectedSecondary = nil
				end
				selectedPrimary = effId
				McSound.playPowerSelect()
				refreshAllButtons()
			end, function(selfEntry)
				selfEntry.active = currentLevels >= (tierIdx + 1)
				selfEntry.selected = (selectedPrimary == effId)
				local ic = getEffectIcon(effId)
				if ic then
					selfEntry.iconImg.ImageContent = ic
					selfEntry.iconImg.Visible = true
				end
			end)
			e.iconImg.Visible = true
		end
	end

	-- Secondary power button 1: Regeneration
	makeBeaconButton(144, 47, function()
		return {
			itemId = 0,
			count = 0,
			customTitle = "Regeneration",
			customSub = if currentLevels >= 4 then nil else "Requires Tier 4 Pyramid",
			customColor = if currentLevels >= 4 then rgb(255, 255, 255) else rgb(255, 110, 110),
		}
	end, function()
		if selectedSecondary == "regeneration" then
			return
		end
		selectedSecondary = "regeneration"
		McSound.playPowerSelect()
		refreshAllButtons()
	end, function(selfEntry)
		selfEntry.active = currentLevels >= 4
		selfEntry.selected = (selectedSecondary == "regeneration")
		local ic = getEffectIcon("regeneration")
		if ic then
			selfEntry.iconImg.ImageContent = ic
			selfEntry.iconImg.Visible = true
		end
	end)

	-- Secondary power button 2: Upgrade Primary to Level II
	makeBeaconButton(168, 47, function()
		if not selectedPrimary then
			return nil
		end
		local info = BeaconData.EFFECT_BY_ID[selectedPrimary]
		local label = (if info then info.displayName else selectedPrimary) .. " II"
		return {
			itemId = 0,
			count = 0,
			customTitle = label,
			customSub = if currentLevels >= 4 then nil else "Requires Tier 4 Pyramid",
			customColor = if currentLevels >= 4 then rgb(255, 255, 255) else rgb(255, 110, 110),
		}
	end, function()
		if not selectedPrimary or selectedSecondary == selectedPrimary then
			return
		end
		selectedSecondary = selectedPrimary
		McSound.playPowerSelect()
		refreshAllButtons()
	end, function(selfEntry)
		if selectedPrimary then
			selfEntry.holder.Visible = true
			selfEntry.active = currentLevels >= 4
			selfEntry.selected = (selectedSecondary == selectedPrimary)
			local ic = getEffectIcon(selectedPrimary)
			if ic then
				selfEntry.iconImg.ImageContent = ic
				selfEntry.iconImg.Visible = true
			end
		else
			selfEntry.holder.Visible = false
			selfEntry.active = false
			selfEntry.selected = false
		end
	end)

	-- Confirm button (164, 107)
	makeBeaconButton(164, 107, function()
		return {
			itemId = 0,
			count = 0,
			customTitle = "Done",
			customSub = if not hasPayment then "Insert Iron/Gold/Emerald/Diamond/Netherite" elseif not selectedPrimary then "Select a Primary Power" else nil,
			customColor = if hasPayment and selectedPrimary then rgb(125, 255, 145) else rgb(255, 255, 255),
		}
	end, function()
		if currentKey and hasPayment and selectedPrimary then
			InventoryState.confirmBeaconPowers(currentKey, selectedPrimary, selectedSecondary)
			McSound.playPowerSelect()
			hooks.onRequestClose()
		end
	end, function(selfEntry)
		selfEntry.active = hasPayment and selectedPrimary ~= nil and currentLevels > 0
		selfEntry.selected = false
		if not McTexturePack.applyGuiSprite(selfEntry.iconImg, "beacon_confirm") then
			selfEntry.iconImg.Visible = false
		end
	end)

	-- Cancel button (190, 107)
	makeBeaconButton(190, 107, function()
		return {
			itemId = 0,
			count = 0,
			customTitle = "Cancel",
		}
	end, function()
		hooks.onRequestClose()
	end, function(selfEntry)
		selfEntry.active = true
		selfEntry.selected = false
		if not McTexturePack.applyGuiSprite(selfEntry.iconImg, "beacon_cancel") then
			selfEntry.iconImg.Visible = false
		end
	end)

	-- Payment slot (135, 109) aligned with BeaconMenu slot (136, 110)
	local paySlot = hooks.mcSlot(panel, 135, 109, 18, nil, hooks.onPaymentActivate)
	paySlot.setHover(function(): TooltipInfo?
		return if cachedPayment
			then {
				itemId = cachedPayment.itemId,
				count = cachedPayment.count,
				durability = cachedPayment.durability,
				potionId = cachedPayment.potionId,
			}
			else nil
	end)
	hooks.registerSlotTarget({
		id = "beacon_pay",
		kind = "beacon",
		index = 1,
		frame = paySlot.frame,
		btn = paySlot.btn,
		highlight = paySlot.hl,
		canDrag = false,
		getStack = function()
			return cachedPayment
		end,
		onTap = hooks.onPaymentActivate,
	})

	local function refresh(snap: InventoryState.BeaconSnapshot?)
		if not snap then
			return
		end
		local sameBeacon = (currentKey == snap.key)
		currentKey = snap.key
		currentLevels = snap.levels or 0
		if not sameBeacon or not panel.Visible then
			selectedPrimary = snap.primary
			selectedSecondary = snap.secondary
		else
			-- Keep local draft selections while player interacts, unless cleared by lost pyramid levels
			if selectedPrimary and not BeaconData.canSelectPrimary(currentLevels, selectedPrimary) then
				selectedPrimary = nil
			end
			if selectedSecondary and currentLevels < 4 then
				selectedSecondary = nil
			end
		end
		cachedPayment = snap.payment
		hasPayment = snap.payment ~= nil and snap.payment.count > 0
		HudSprites.updateSlotContent(
			paySlot.view,
			snap.payment and snap.payment.itemId,
			snap.payment and snap.payment.count,
			snap.payment and snap.payment.durability,
			InventoryTypes.Items
		)
		local radius = BeaconData.getRangeBlocks(currentLevels)
		statusLbl.Text = if currentLevels > 0
			then string.format("Tier %d/4 (%dm)", currentLevels, radius)
			elseif snap.beamActive then "Tier 0/4"
			else "Beam Blocked"
		refreshAllButtons()
	end

	return {
		frame = panel,
		paySlot = paySlot,
		setVisible = function(vis: boolean)
			if not vis then
				currentKey = nil
				for _, entry in buttons do
					entry.hovered = false
				end
			end
			panel.Visible = vis
		end,
		refresh = refresh,
		restorePaySlot = function()
			HudSprites.updateSlotContent(
				paySlot.view,
				cachedPayment and cachedPayment.itemId,
				cachedPayment and cachedPayment.count,
				cachedPayment and cachedPayment.durability,
				InventoryTypes.Items
			)
		end,
		destroy = function()
			panel:Destroy()
		end,
	}
end

return BeaconUI
