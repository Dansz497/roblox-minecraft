--!strict
-- Minecraft Pocket/Bedrock-style touch gestures for container slots:
-- 1) Quick tap: pick/place stack (or craft output)
-- 2) Immediate drag (>8px before 0.22s): move/swap/merge between slots, or release outside GUI to drop
-- 3) Hold (>=0.22s): fill green bar & hold/slide horizontally to split exact quantity (1..N) into cursor (`carried`)
-- 4) Drag held/carried item outside GUI (or tap outside GUI): drop to world
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local HudSprites = require(script.Parent.HudSprites)
local ResponsiveUI = require(script.Parent.ResponsiveUI)

export type SlotTarget = {
	id: string,
	kind: "slot" | "chest" | "furnace" | "output" | "beacon" | "ws",
	index: number?,
	furnaceKey: string?,
	subKind: string?,
	mode: string?,
	frame: Frame,
	btn: TextButton,
	highlight: Frame,
	canDrag: boolean,
	getStack: () -> InventoryTypes.ItemStack?,
	onTap: (button: number) -> (),
}

export type GestureCallbacks = {
	getUiScale: () -> number,
	isActive: () -> boolean,
	hasCarried: () -> boolean,
	getCarried: () -> InventoryTypes.ItemStack?,
	isOutsidePanels: (screenPos: Vector2, fromInput: boolean) -> boolean,
	moveOrSwapSlot: (fromIndex: number, toIndex: number) -> (),
	moveOrSwapTargets: ((src: SlotTarget, dst: SlotTarget) -> ())?,
	splitSlotToCarried: (fromIndex: number, splitCount: number) -> (),
	splitContainerSlotToCarried: ((src: SlotTarget, splitCount: number) -> ())?,
	dropSlotCount: (slotIndex: number, countOrAll: boolean | number) -> (),
	dropTargetOutside: ((src: SlotTarget) -> ())?,
	dropCarriedOutside: (singleOnly: boolean) -> (),
	onDoubleTapConsolidate: ((target: SlotTarget) -> ())?,
	isEligibleForEvenSplit: ((target: SlotTarget) -> boolean)?,
	onPreviewEvenSplit: ((targets: { SlotTarget }) -> ())?,
	onClearEvenSplitPreview: (() -> ())?,
	commitEvenSplit: ((targets: { SlotTarget }) -> ())?,
}

local HOLD_START_SEC = 0.22
local HOLD_SPAN_SEC = 0.80
local HOLD_COMPLETE_SEC = HOLD_START_SEC + HOLD_SPAN_SEC
local DRAG_THRESHOLD_PX = 8
local SLIDE_THRESHOLD_PX = 8
local SLIDE_SPAN_PX = 88
local SLIDE_CANCEL_DY_PX = 64

local rgb = Color3.fromRGB
local box = HudSprites.box

local SlotGestureController = {}
SlotGestureController.HOLD_START_SEC = HOLD_START_SEC
SlotGestureController.HOLD_SPAN_SEC = HOLD_SPAN_SEC
SlotGestureController.HOLD_COMPLETE_SEC = HOLD_COMPLETE_SEC
SlotGestureController.DRAG_THRESHOLD_PX = DRAG_THRESHOLD_PX
SlotGestureController.SLIDE_THRESHOLD_PX = SLIDE_THRESHOLD_PX
SlotGestureController.SLIDE_SPAN_PX = SLIDE_SPAN_PX
SlotGestureController.SLIDE_CANCEL_DY_PX = SLIDE_CANCEL_DY_PX

function SlotGestureController.computeHoldProgress(elapsedSec: number): number
	if elapsedSec < HOLD_START_SEC then
		return 0
	end
	return math.clamp((elapsedSec - HOLD_START_SEC) / HOLD_SPAN_SEC, 0, 1)
end

function SlotGestureController.computeHoldSplitCount(progress: number, maxCount: number): number
	if maxCount <= 0 then
		return 0
	end
	local clamped = math.clamp(progress, 0, 1)
	return math.clamp(math.max(1, math.floor(clamped * maxCount + 0.5)), 1, maxCount)
end

function SlotGestureController.computeSlideSplitCount(dx: number, dy: number, maxCount: number): number?
	if maxCount <= 0 then
		return 0
	end
	if math.abs(dy) > SLIDE_CANCEL_DY_PX then
		return nil
	end
	local travel = math.max(0, math.abs(dx) - SLIDE_THRESHOLD_PX)
	local frac = math.clamp(travel / SLIDE_SPAN_PX, 0, 1)
	return math.clamp(1 + math.floor(frac * (maxCount - 1) + 0.5), 1, maxCount)
end

function SlotGestureController.create(root: Frame, cb: GestureCallbacks)
	local registered: { SlotTarget } = {}
	local slotBars: { [string]: Frame } = {}

	local dragHolder = box(root, 0, 0, 16, 16, rgb(0, 0, 0))
	dragHolder.BackgroundTransparency = 1
	dragHolder.ZIndex = 74
	dragHolder.Visible = false
	local dragView = HudSprites.createSlotContent(dragHolder, 74)

	-- Floating Split Quantity Pill
	local splitPill = box(root, 0, 0, 68, 18, rgb(18, 18, 18))
	splitPill.ZIndex = 76
	splitPill.Visible = false
	local pillStroke = Instance.new("UIStroke")
	pillStroke.Color = rgb(85, 220, 75)
	pillStroke.Thickness = 1
	pillStroke.Parent = splitPill

	local pillLbl = Instance.new("TextLabel")
	pillLbl.BackgroundTransparency = 1
	pillLbl.Position = UDim2.fromOffset(2, 1)
	pillLbl.Size = UDim2.fromOffset(64, 10)
	pillLbl.Font = Enum.Font.Arcade
	pillLbl.TextSize = 8
	pillLbl.TextColor3 = rgb(145, 255, 130)
	pillLbl.TextXAlignment = Enum.TextXAlignment.Center
	pillLbl.ZIndex = 77
	pillLbl.Parent = splitPill

	local trackBg = box(splitPill, 3, 12, 62, 3, rgb(42, 42, 42))
	trackBg.ZIndex = 77
	local trackFill = box(trackBg, 0, 0, 62, 3, rgb(76, 224, 68))
	trackFill.ZIndex = 78

	local phase: "idle" | "tap_only" | "craft_hold" | "carried_down" | "carried_hold_one" | "drag_carried" | "arming" | "drag" | "split_hold" | "split_slide" = "idle"
	local activeInput: InputObject? = nil
	local sourceSlot: SlotTarget? = nil
	local startPos = Vector2.zero
	local currentPos = Vector2.zero
	local startTime = 0
	local lastRepeatAt = 0
	local repeatPlacedCount = 0
	local sourceStack: InventoryTypes.ItemStack? = nil
	local hoveredTarget: SlotTarget? = nil
	local chosenSplitCount: number? = nil
	local lastGestureAt = 0
	local lastTapSlotId: string? = nil
	local lastTapAt = 0
	local visitedTargets: { SlotTarget } = {}
	local visitedSet: { [string]: boolean } = {}

	local function clearHighlights()
		if hoveredTarget then
			hoveredTarget.highlight.Visible = false
			hoveredTarget = nil
		end
		for _, bar in slotBars do
			bar.Visible = false
		end
		dragHolder.Visible = false
		splitPill.Visible = false
		if cb.onClearEvenSplitPreview then
			cb.onClearEvenSplitPreview()
		end
	end

	local function resetGesture()
		phase = "idle"
		activeInput = nil
		sourceSlot = nil
		sourceStack = nil
		chosenSplitCount = nil
		repeatPlacedCount = 0
		table.clear(visitedTargets)
		table.clear(visitedSet)
		clearHighlights()
	end

	local function toRootGuiPos(screenPos: Vector2): Vector2
		local inset = GuiService:GetGuiInset()
		local s = math.max(0.25, cb.getUiScale())
		return Vector2.new((screenPos.X + inset.X) / s, (screenPos.Y + inset.Y) / s)
	end

	local function findSlotAt(screenPos: Vector2): SlotTarget?
		for i = #registered, 1, -1 do
			local target = registered[i]
			if target.frame.Visible and target.frame.Parent and ResponsiveUI.isPointInGui(target.frame, screenPos, true, true) then
				if ResponsiveUI.isHierarchyVisible(target.frame) then
					return target
				end
			end
		end
		return nil
	end

	local function updatePillVisual(src: SlotTarget, countVal: number?, maxCount: number, frac: number)
		local s = math.max(0.25, cb.getUiScale())
		local absP = src.frame.AbsolutePosition
		local absS = src.frame.AbsoluteSize
		local rootW = math.floor(root.AbsoluteSize.X / s)
		local cx = (absP.X + absS.X * 0.5) / s
		local topY = absP.Y / s
		local px = math.clamp(math.floor(cx - 34), 4, math.max(4, rootW - 72))
		local py = math.max(4, math.floor(topY - 22))
		splitPill.Position = UDim2.fromOffset(px, py)
		splitPill.Visible = true
		if countVal == nil then
			pillStroke.Color = rgb(225, 72, 72)
			pillLbl.TextColor3 = rgb(255, 130, 130)
			pillLbl.Text = "Cancel"
			trackFill.BackgroundColor3 = rgb(220, 68, 68)
			trackFill.Size = UDim2.fromOffset(0, 3)
		else
			pillStroke.Color = rgb(85, 220, 75)
			pillLbl.TextColor3 = rgb(145, 255, 130)
			pillLbl.Text = if maxCount > 1 then string.format("Split: %d/%d", countVal, maxCount) else "Take: 1"
			trackFill.BackgroundColor3 = rgb(76, 224, 68)
			trackFill.Size = UDim2.fromOffset(math.max(2, math.floor(62 * math.clamp(frac, 0, 1))), 3)
		end
	end

	local function updateHoverHighlight(allowSameSlot: boolean)
		local hit = findSlotAt(currentPos)
		if hit ~= hoveredTarget then
			if hoveredTarget then
				hoveredTarget.highlight.Visible = false
			end
			hoveredTarget = hit
			if hit and (allowSameSlot or hit ~= sourceSlot) and hit.kind ~= "output" then
				hit.highlight.Visible = true
			end
		end
	end

	local function updateActiveFrame()
		if phase == "idle" or not cb.isActive() then
			if phase ~= "idle" then
				resetGesture()
			end
			return
		end
		local src = sourceSlot
		if not src then
			return
		end

		local elapsed = os.clock() - startTime
		local delta = currentPos - startPos
		local dist = delta.Magnitude

		if phase == "craft_hold" then
			if dist > DRAG_THRESHOLD_PX then
				phase = "tap_only"
				splitPill.Visible = false
			elseif elapsed >= 0.28 and (os.clock() - lastRepeatAt) >= 0.12 then
				lastRepeatAt = os.clock()
				repeatPlacedCount += 1
				src.onTap(0)
			end
			return
		elseif phase == "carried_down" then
			if dist > DRAG_THRESHOLD_PX then
				local c = cb.getCarried()
				if c then
					phase = "drag_carried"
					HudSprites.updateSlotContent(dragView, c.itemId, c.count, c.durability, InventoryTypes.Items, c.potionId)
					dragHolder.Visible = true
					table.clear(visitedTargets)
					table.clear(visitedSet)
					if cb.isEligibleForEvenSplit and cb.isEligibleForEvenSplit(src) then
						visitedSet[src.id] = true
						table.insert(visitedTargets, src)
					end
				else
					phase = "tap_only"
				end
			elseif elapsed >= HOLD_START_SEC and src.kind ~= "output" then
				local c = cb.getCarried()
				if c and c.count > 0 then
					phase = "carried_hold_one"
					lastRepeatAt = os.clock()
					repeatPlacedCount = 1
					src.onTap(1)
					updatePillVisual(src, 1, c.count, 1 / math.max(1, c.count))
					pillLbl.Text = "Place: 1"
				end
			end
			return
		elseif phase == "carried_hold_one" then
			if dist > DRAG_THRESHOLD_PX then
				splitPill.Visible = false
				local c = cb.getCarried()
				if c and c.count > 0 then
					phase = "drag_carried"
					HudSprites.updateSlotContent(dragView, c.itemId, c.count, c.durability, InventoryTypes.Items, c.potionId)
					dragHolder.Visible = true
				else
					phase = "tap_only"
				end
				return
			end
			local c = cb.getCarried()
			if not c or c.count <= 0 then
				splitPill.Visible = false
				return
			end
			if (os.clock() - lastRepeatAt) >= 0.16 then
				lastRepeatAt = os.clock()
				repeatPlacedCount += 1
				src.onTap(1)
				local afterC = cb.getCarried()
				local rem = if afterC then afterC.count else math.max(0, c.count - 1)
				updatePillVisual(src, repeatPlacedCount, repeatPlacedCount + rem, 1)
				pillLbl.Text = string.format("Placed: %d", repeatPlacedCount)
			end
			return
		elseif phase == "drag_carried" then
			local guiPos = toRootGuiPos(currentPos)
			dragHolder.Position = UDim2.fromOffset(math.floor(guiPos.X - 8), math.floor(guiPos.Y - 24))
			updateHoverHighlight(true)
			local hit = findSlotAt(currentPos)
			if hit and not visitedSet[hit.id] and cb.isEligibleForEvenSplit and cb.isEligibleForEvenSplit(hit) then
				local c = cb.getCarried()
				local maxTargets = if c then c.count else 0
				if #visitedTargets < maxTargets then
					visitedSet[hit.id] = true
					table.insert(visitedTargets, hit)
					if #visitedTargets >= 2 and cb.onPreviewEvenSplit then
						cb.onPreviewEvenSplit(visitedTargets)
					end
				end
			end
			return
		end

		local stack = sourceStack
		if not stack then
			return
		end

		if phase == "arming" then
			if dist > DRAG_THRESHOLD_PX and elapsed < HOLD_START_SEC then
				phase = "drag"
				HudSprites.updateSlotContent(dragView, stack.itemId, stack.count, stack.durability, InventoryTypes.Items, stack.potionId)
				dragHolder.Visible = true
			elseif elapsed >= HOLD_START_SEC then
				if math.abs(delta.X) >= SLIDE_THRESHOLD_PX then
					phase = "split_slide"
				else
					phase = "split_hold"
				end
			end
		elseif phase == "split_hold" then
			if math.abs(delta.X) >= SLIDE_THRESHOLD_PX then
				phase = "split_slide"
			end
		end

		if phase == "split_hold" then
			if math.abs(delta.Y) > SLIDE_CANCEL_DY_PX then
				chosenSplitCount = nil
				local bar = slotBars[src.id]
				if bar then bar.Visible = false end
				updatePillVisual(src, nil, stack.count, 0)
			else
				local p = SlotGestureController.computeHoldProgress(elapsed)
				local qty = SlotGestureController.computeHoldSplitCount(p, stack.count)
				chosenSplitCount = qty
				local frac = qty / math.max(1, stack.count)
				local bar = slotBars[src.id]
				if bar then
					bar.Visible = true
					bar.Size = UDim2.new(1, -2, 0, math.max(2, math.floor((src.frame.Size.Y.Offset - 2) * frac)))
					bar.BackgroundColor3 = if frac >= 1 then rgb(95, 248, 82) else rgb(64, 198, 56)
				end
				updatePillVisual(src, qty, stack.count, frac)
			end
		elseif phase == "split_slide" then
			local qty = SlotGestureController.computeSlideSplitCount(delta.X, delta.Y, stack.count)
			chosenSplitCount = qty
			local frac = if qty and stack.count > 0 then (qty / stack.count) else 0
			local bar = slotBars[src.id]
			if bar then
				if qty and qty > 0 then
					bar.Visible = true
					bar.Size = UDim2.new(1, -2, 0, math.max(2, math.floor((src.frame.Size.Y.Offset - 2) * frac)))
					bar.BackgroundColor3 = if frac >= 1 then rgb(95, 248, 82) else rgb(64, 198, 56)
				else
					bar.Visible = false
				end
			end
			updatePillVisual(src, qty, stack.count, frac)
		elseif phase == "drag" then
			local guiPos = toRootGuiPos(currentPos)
			dragHolder.Position = UDim2.fromOffset(math.floor(guiPos.X - 8), math.floor(guiPos.Y - 24))
			updateHoverHighlight(false)
		end
	end

	local function finishGesture(endPos: Vector2)
		currentPos = endPos
		updateActiveFrame()

		local src = sourceSlot
		local curPhase = phase
		local qty = chosenSplitCount
		local stack = sourceStack
		local placedByHold = repeatPlacedCount
		local evenSplitList = table.clone(visitedTargets)
		resetGesture()
		if not src then
			return
		end

		if curPhase == "craft_hold" then
			if placedByHold == 0 and (endPos - startPos).Magnitude <= DRAG_THRESHOLD_PX + 3 then
				src.onTap(0)
			end
			lastGestureAt = os.clock()
			return
		elseif curPhase == "carried_hold_one" then
			lastGestureAt = os.clock()
			return
		elseif curPhase == "tap_only" or curPhase == "arming" or curPhase == "carried_down" then
			if (endPos - startPos).Magnitude <= DRAG_THRESHOLD_PX + 3 then
				local now = os.clock()
				if src.kind ~= "output" and lastTapSlotId == src.id and (now - lastTapAt) <= 0.35 and cb.onDoubleTapConsolidate then
					lastTapSlotId = nil
					lastTapAt = 0
					if not cb.hasCarried() then
						src.onTap(0)
					end
					cb.onDoubleTapConsolidate(src)
				else
					lastTapSlotId = src.id
					lastTapAt = now
					src.onTap(0)
				end
			end
			lastGestureAt = os.clock()
			return
		end

		lastGestureAt = os.clock()

		if curPhase == "drag" then
			local target = findSlotAt(endPos)
			if target and target ~= src and target.kind ~= "output" then
				if cb.moveOrSwapTargets then
					cb.moveOrSwapTargets(src, target)
				elseif src.kind == "slot" and target.kind == "slot" and src.index and target.index then
					cb.moveOrSwapSlot(src.index, target.index)
				elseif src.kind == "furnace" and src.furnaceKey == "output" then
					src.onTap(0)
				else
					src.onTap(0)
					task.delay(0.05, function()
						target.onTap(0)
					end)
				end
			elseif cb.isOutsidePanels(endPos, true) then
				if cb.dropTargetOutside then
					cb.dropTargetOutside(src)
				elseif src.kind == "slot" and src.index then
					cb.dropSlotCount(src.index, true)
				end
			end
		elseif curPhase == "drag_carried" then
			if #evenSplitList >= 2 and cb.commitEvenSplit then
				cb.commitEvenSplit(evenSplitList)
			else
				local target = findSlotAt(endPos)
				if target and target.kind ~= "output" then
					target.onTap(0)
				elseif cb.isOutsidePanels(endPos, true) then
					cb.dropCarriedOutside(false)
				end
			end
		elseif curPhase == "split_hold" or curPhase == "split_slide" then
			if qty and qty > 0 then
				if src.kind == "slot" and src.index then
					cb.splitSlotToCarried(src.index, qty)
				elseif (src.kind == "chest" or (src.kind == "furnace" and src.furnaceKey ~= "output")) and cb.splitContainerSlotToCarried then
					cb.splitContainerSlotToCarried(src, qty)
				elseif src.kind == "chest" or (src.kind == "furnace" and src.furnaceKey ~= "output") then
					if stack and qty < stack.count then
						src.onTap(1)
					else
						src.onTap(0)
					end
				end
			end
		end
	end

	UserInputService.InputChanged:Connect(function(input)
		if not activeInput then return end
		if input == activeInput then
			currentPos = Vector2.new(input.Position.X, input.Position.Y)
		elseif activeInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement then
			currentPos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)

	UserInputService.TouchMoved:Connect(function(input)
		if activeInput and input == activeInput then
			currentPos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if activeInput and (input == activeInput or (activeInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
			finishGesture(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)

	UserInputService.TouchEnded:Connect(function(input)
		if activeInput and input == activeInput then
			finishGesture(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)

	RunService.RenderStepped:Connect(updateActiveFrame)

	local api = {}

	function api.registerSlot(target: SlotTarget)
		table.insert(registered, target)
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.new(0, 1, 1, -1)
		bar.Size = UDim2.new(1, -2, 0, 0)
		bar.BackgroundColor3 = rgb(64, 198, 56)
		bar.BackgroundTransparency = 0.4
		bar.ZIndex = 9
		bar.Visible = false
		bar.Parent = target.frame
		slotBars[target.id] = bar

		target.btn.InputBegan:Connect(function(input)
			if not cb.isActive() then return end
			local isTouch = input.UserInputType == Enum.UserInputType.Touch
			local isLeftMouse = input.UserInputType == Enum.UserInputType.MouseButton1
			if not isTouch and not isLeftMouse then return end
			if activeInput ~= nil then return end

			activeInput = input
			sourceSlot = target
			startPos = Vector2.new(input.Position.X, input.Position.Y)
			currentPos = startPos
			startTime = os.clock()
			lastRepeatAt = startTime
			repeatPlacedCount = 0
			chosenSplitCount = nil

			if target.kind == "output" then
				sourceStack = nil
				phase = "craft_hold"
				return
			end

			if cb.hasCarried() then
				sourceStack = nil
				phase = "carried_down"
				return
			end

			if not target.canDrag then
				sourceStack = nil
				phase = "tap_only"
				return
			end

			local st = target.getStack()
			if not st or st.count <= 0 then
				sourceStack = nil
				phase = "tap_only"
			else
				sourceStack = { itemId = st.itemId, count = st.count, durability = st.durability, potionId = st.potionId }
				phase = "arming"
			end
		end)
	end

	function api.findSlotAt(screenPos: Vector2): SlotTarget?
		return findSlotAt(screenPos)
	end

	function api.reset()
		resetGesture()
	end

	function api.isDragging(): boolean
		return phase == "drag" or phase == "drag_carried" or phase == "split_hold" or phase == "split_slide" or phase == "carried_hold_one"
	end

	function api.wasHandledRecently(): boolean
		return (os.clock() - lastGestureAt) < 0.16
	end

	return api
end

return SlotGestureController
