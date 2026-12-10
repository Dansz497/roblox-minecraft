--!strict
-- Client raycast targeting, wireframe SelectionBox, mining cracks & particles,
-- block placement, container interaction, food eating, and melee combat.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local BeaconData = require(ReplicatedStorage.Shared.data.BeaconData)
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local MovementConstants = require(ReplicatedStorage.Shared.config.MovementConstants)
local ThrowableConfig = require(ReplicatedStorage.Shared.data.ThrowableConfig)
local ClientSettings = require(script.Parent.Parent.state.ClientSettings)
local InventoryState = require(script.Parent.Parent.state.InventoryState)
local McSound = require(script.Parent.Parent.effects.McSound)
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)
local HudNotifications = require(script.Parent.Parent.ui.HudNotifications)
local ResponsiveUI = require(script.Parent.Parent.ui.ResponsiveUI)
local TouchGesture = require(script.Parent.TouchGesture)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local BSIZE = McConstants.BLOCK_SIZE
local ARROW_ITEM_ID = if InventoryTypes.ByName.arrow then InventoryTypes.ByName.arrow.id else 3034

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local worldAction = remotes:WaitForChild("WorldAction") :: RemoteEvent
local projectileAction = remotes:WaitForChild("ProjectileAction") :: RemoteEvent
local playerMoveState = remotes:WaitForChild("PlayerMoveState") :: RemoteEvent
local eventsFolder = ReplicatedStorage:WaitForChild("Events")
local attackRemote = eventsFolder:WaitForChild("PlayerAttack") :: RemoteEvent

local function fireMobInteract(mobModel: Model)
	local ev = eventsFolder:FindFirstChild("MobInteract")
	if ev and ev:IsA("RemoteEvent") then
		ev:FireServer(mobModel)
	end
end

-- Target wireframe outline (Minecraft hit outline)
local selectionBox = Instance.new("SelectionBox")
selectionBox.Name = "McBlockOutline"
selectionBox.LineThickness = 0.025
selectionBox.SurfaceTransparency = 1
selectionBox.Color3 = Color3.fromRGB(20, 20, 20)
selectionBox.Parent = workspace

-- Mining crack overlay part
local crackOverlay = Instance.new("Part")
crackOverlay.Name = "McCrackOverlay"
crackOverlay.Anchored = true
crackOverlay.CanCollide = false
crackOverlay.CanQuery = false
crackOverlay.Color = Color3.fromRGB(0, 0, 0)
crackOverlay.Material = Enum.Material.SmoothPlastic
crackOverlay.Size = Vector3.one * (BSIZE + 0.04)
crackOverlay.Transparency = 1
crackOverlay.Parent = workspace

local lastCrackStage = -1
local function setCrackStage(stage: number)
	if lastCrackStage == stage then
		return
	end
	lastCrackStage = stage
	McTexturePack.applyCrackStage(crackOverlay, stage)
end

local lmbDown = false
local rmbDown = false
local lastAttackTime = 0
local lastPlaceTime = 0
local mineTarget: Part? = nil
local mineProgress = 0
local lastCreativeBreak = 0
local pendingBreakPart: Part? = nil
local pendingBreakAt = 0
local eatProgress = 0
local eatingSlot = 0
local bowDrawing = false
local bowSlot = 0
local bowDrawStart = 0
local tridentDrawing = false
local tridentSlot = 0
local tridentDrawStart = 0
local lastThrowAt: { [string]: number } = {}
local lastSwingSent = 0
local lastSentMining: boolean? = nil
local lastSentUseAction: string? = nil

local function triggerSwing()
	local now = os.clock()
	player:SetAttribute("LocalSwingTime", now)
	if now - lastSwingSent >= 0.16 then
		lastSwingSent = now
		playerMoveState:FireServer("Swing", true)
	end
end

local function syncActionState(isMiningNow: boolean, useAction: string)
	player:SetAttribute("LocalMining", isMiningNow)
	player:SetAttribute("LocalUseAction", useAction)
	if isMiningNow ~= lastSentMining then
		lastSentMining = isMiningNow
		playerMoveState:FireServer("Mining", isMiningNow)
	end
	if useAction ~= lastSentUseAction then
		lastSentUseAction = useAction
		playerMoveState:FireServer("UseAction", useAction)
	end
end

local function spawnBreakBurst(pos: Vector3, color: Color3)
	for _ = 1, 8 do
		local shard = Instance.new("Part")
		shard.Size = Vector3.one * 0.45
		shard.Position = pos + Vector3.new((math.random() - 0.5) * 1.6, (math.random() - 0.5) * 1.6, (math.random() - 0.5) * 1.6)
		shard.Color = color
		shard.Material = Enum.Material.SmoothPlastic
		shard.CanCollide = false
		shard.CanQuery = false
		shard.CanTouch = false
		shard.Anchored = false
		shard.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 14, 6 + math.random() * 8, (math.random() - 0.5) * 14)
		shard.Parent = workspace
		task.delay(0.45, function()
			shard:Destroy()
		end)
	end
end

local function getEyePosition(char: Model): Vector3?
	local head = char:FindFirstChild("Head") :: BasePart?
	if head then return head.Position end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then return root.Position + Vector3.new(0, 1.5, 0) end
	return nil
end

local function buildInteractRayParams(char: Model): RaycastParams
	local filter: { Instance } = { char, crackOverlay }
	local drops = workspace:FindFirstChild("Drops")
	if drops then
		table.insert(filter, drops)
	end
	local projectiles = workspace:FindFirstChild("Projectiles")
	if projectiles then
		table.insert(filter, projectiles)
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = filter
	params.FilterType = Enum.RaycastFilterType.Exclude
	return params
end

local function raycastAlong(camOrigin: Vector3, look: Vector3, maxStuds: number): RaycastResult?
	local char = player.Character
	if not char then return nil end
	local eyePos = getEyePosition(char)
	if not eyePos then return nil end
	local params = buildInteractRayParams(char)
	local eyeForward = (eyePos - camOrigin):Dot(look)
	local startDist = if eyeForward > 1.5 then math.max(0, eyeForward - 1.5) else 0
	local origin = camOrigin + look * startDist
	local result = workspace:Raycast(origin, look * (maxStuds + (if startDist > 0 then 1.5 else 0)), params)
	if result and (result.Position - eyePos).Magnitude > maxStuds + 0.5 then
		return nil
	end
	return result
end

local function raycastCenter(maxStuds: number): RaycastResult?
	local cam = workspace.CurrentCamera or camera
	if not cam then return nil end
	return raycastAlong(cam.CFrame.Position, cam.CFrame.LookVector, maxStuds)
end

local function raycastCursor(maxStuds: number): RaycastResult?
	local cam = workspace.CurrentCamera or camera
	if not cam then return nil end
	local mouseLoc = UserInputService:GetMouseLocation()
	local unitRay = cam:ViewportPointToRay(mouseLoc.X, mouseLoc.Y)
	return raycastAlong(unitRay.Origin, unitRay.Direction, maxStuds)
end

local function raycastScreenPoint(screenPos: Vector2, maxStuds: number): RaycastResult?
	local cam = workspace.CurrentCamera or camera
	if not cam then return nil end
	local unitRay = cam:ScreenPointToRay(screenPos.X, screenPos.Y)
	return raycastAlong(unitRay.Origin, unitRay.Direction, maxStuds)
end

local function isTouchGameplayActive(): boolean
	return ClientSettings.isTouchscreenActive(ResponsiveUI.isTouchPrimary())
end

local function raycastTouchTarget(screenPos: Vector2, maxStuds: number): RaycastResult?
	if ClientSettings.isSplitControlsActive() then
		return raycastCenter(maxStuds)
	end
	return raycastScreenPoint(screenPos, maxStuds)
end

local function isBlockPart(inst: Instance?): Part?
	local worldFolder = workspace:FindFirstChild("World")
	if not inst or not worldFolder or not inst:IsDescendantOf(worldFolder) then
		return nil
	end
	if inst:IsA("Part") and string.sub(inst.Name, 1, 7) == "_McCol_" then
		inst = inst.Parent
	end
	if inst and inst:IsA("Part") and string.sub(inst.Name, 1, 9) ~= "_McShape_" then
		return inst
	end
	return nil
end

local function getBreakSpeedForBlock(blockId: number): number
	if AdminConfig.isCreative(player) then
		return if blockId == BlockData.AIR then 0 else 1
	end
	local def = BlockData.get(blockId)
	if not def or def.hardness < 0 then return 0 end
	local held = InventoryState.getSelectedItem()
	local itemDef = held and InventoryTypes.Items[held.itemId]
	local rightTool = itemDef ~= nil and itemDef.toolType == def.toolType
	local tier = (if rightTool and itemDef then itemDef.tier else 0) or 0
	local harvestTier = (if rightTool and itemDef then (itemDef.harvestTier or itemDef.tier) else 0) or 0
	local speed = if rightTool and tier > 0 then (McConstants.TOOL_SPEED[tier] or 1) else 1
	local serverNow = workspace:GetServerTimeNow()
	local hasteAmp: number? = if (tonumber(player:GetAttribute("Effect_haste")) or 0) > serverNow
		then math.max(0, tonumber(player:GetAttribute("Effect_haste_amp")) or 0)
		else nil
	local fatigueAmp: number? = if (tonumber(player:GetAttribute("Effect_mining_fatigue")) or 0) > serverNow
		then math.max(0, tonumber(player:GetAttribute("Effect_mining_fatigue_amp")) or 0)
		else nil
	local canHarvest = not def.requiresTool or (rightTool and harvestTier >= def.minTier)
	if itemDef and itemDef.toolType == "shears" then
		if BlockData.isLeaves(blockId) or blockId == 1106 then
			speed = 15
			canHarvest = true
		elseif blockId >= 1114 and blockId <= 1129 then
			speed = 5
		end
	end
	if hasteAmp or fatigueAmp then
		speed *= BeaconData.computeMiningSpeedMultiplier(hasteAmp, fatigueAmp)
	end
	local ench = if rightTool and held and held.enchants then held.enchants else nil
	local eff = if ench then (ench.efficiency or 0) else 0
	if eff > 0 then
		speed += eff * eff + 1
	end
	return McConstants.destroyProgressPerTick(def.hardness, speed, canHarvest)
end

local function triggerBlockBreak(block: Part)
	local bx = tonumber(block:GetAttribute("BX")) or 0
	local by = tonumber(block:GetAttribute("BY")) or 0
	local bz = tonumber(block:GetAttribute("BZ")) or 0
	local bid = tonumber(block:GetAttribute("BlockId")) or 0
	pendingBreakPart = block
	pendingBreakAt = os.clock()
	spawnBreakBurst(block.Position, McTexturePack.getBlockColor(bid) or block.Color)
	worldAction:FireServer("Break", bx, by, bz)
	triggerSwing()
	mineProgress = 0
	mineTarget = nil
	setCrackStage(-1)
end

local PlayersService = game:GetService("Players")
local PLAYER_INTERACT_RANGE = 15

local playerHighlight = Instance.new("Highlight")
playerHighlight.Name = "McTargetPlayerHighlight"
playerHighlight.DepthMode = Enum.HighlightDepthMode.Occluded
playerHighlight.FillTransparency = 0.85
playerHighlight.FillColor = Color3.fromRGB(255, 255, 255)
playerHighlight.OutlineColor = Color3.fromRGB(255, 255, 160)
playerHighlight.OutlineTransparency = 0.15
playerHighlight.Enabled = false
playerHighlight.Parent = workspace

local lastHoveredPlayerId = 0
local function setTargetPlayerHover(target: Player?)
	local targetId = if target then target.UserId else 0
	if targetId ~= lastHoveredPlayerId then
		lastHoveredPlayerId = targetId
		player:SetAttribute("_TargetPlayerUserId", targetId)
		player:SetAttribute("_TargetPlayerName", if target then target.DisplayName else "")
	end
	if target and target.Character then
		playerHighlight.Adornee = target.Character
		playerHighlight.Enabled = true
	else
		playerHighlight.Adornee = nil
		playerHighlight.Enabled = false
	end
end

local function getTargetPlayerFromHit(hit: RaycastResult?): Player?
	if not hit then
		return nil
	end
	local char = player.Character
	local eyePos = char and getEyePosition(char)
	local reachDist = if eyePos then (hit.Position - eyePos).Magnitude else hit.Distance
	if reachDist > PLAYER_INTERACT_RANGE then
		return nil
	end
	local model: Instance? = hit.Instance:FindFirstAncestorOfClass("Model")
	while model and model:IsA("Model") do
		if model ~= char then
			local target = PlayersService:GetPlayerFromCharacter(model)
			if target and target ~= player then
				local hum = model:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					return target
				end
			end
		end
		model = if model.Parent then model.Parent:FindFirstAncestorOfClass("Model") else nil
	end
	return nil
end

local function resolveTargetPlayer(centerHit: RaycastResult?): Player?
	local target = getTargetPlayerFromHit(centerHit)
	if not target and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		target = getTargetPlayerFromHit(raycastCursor(PLAYER_INTERACT_RANGE))
	end
	return target
end

local function tryAttackEntity(hit: RaycastResult?): boolean
	if not hit then return false end
	local char = player.Character
	local eyePos = char and getEyePosition(char)
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	if not model or model == char then return false end
	local vehFolder = workspace:FindFirstChild("Vehicles")
	if vehFolder and model:IsDescendantOf(vehFolder) then
		local reachDist = if eyePos then (hit.Position - eyePos).Magnitude else hit.Distance
		if reachDist <= MovementConstants.ATTACK_RANGE then
			worldAction:FireServer("VehicleAttack", 0, 0, 0, nil, nil, nil, { model = model })
			return true
		end
		return false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	local reachDist = if eyePos then (hit.Position - eyePos).Magnitude else hit.Distance
	if reachDist > MovementConstants.ATTACK_RANGE then return false end

	local held = InventoryState.getSelectedItem()
	local def = held and InventoryTypes.Items[held.itemId]
	local cooldown = (def and def.attackCooldown) or MovementConstants.ATTACK_COOLDOWN
	local serverNow = workspace:GetServerTimeNow()
	local hasteAmp: number? = if (tonumber(player:GetAttribute("Effect_haste")) or 0) > serverNow
		then math.max(0, tonumber(player:GetAttribute("Effect_haste_amp")) or 0)
		else nil
	local fatigueAmp: number? = if (tonumber(player:GetAttribute("Effect_mining_fatigue")) or 0) > serverNow
		then math.max(0, tonumber(player:GetAttribute("Effect_mining_fatigue_amp")) or 0)
		else nil
	if hasteAmp or fatigueAmp then
		cooldown /= BeaconData.computeAttackCooldownMultiplier(hasteAmp, fatigueAmp)
	end

	local now = os.clock()
	player:SetAttribute("AttackCooldown", cooldown)
	player:SetAttribute("LastAttack", now)
	if now - lastAttackTime < 0.15 then return true end
	lastAttackTime = now

	attackRemote:FireServer(hit.Instance, hit.Position)
	return true
end

local BUCKET_USE_ITEMS: { [string]: boolean } = {
	bucket = true,
	water_bucket = true,
	lava_bucket = true,
	cod_bucket = true,
	salmon_bucket = true,
	pufferfish_bucket = true,
	tropical_fish_bucket = true,
	axolotl_bucket = true,
	tadpole_bucket = true,
}

local function canPlantCropOn(itemName: string, targetBlockId: number): boolean
	if targetBlockId == 1165 then -- farmland
		return itemName == "carrot" or itemName == "potato"
	end
	if itemName == "sweet_berries" then
		return targetBlockId == 2 or targetBlockId == 3
	end
	return false
end

local function canEatItemDef(def: InventoryTypes.ItemDef?): boolean
	if not def or not def.nutrition then
		return false
	end
	if AdminConfig.isCreative(player) then
		return true
	end
	local food = tonumber(player:GetAttribute("Food")) or 20
	return food < 20 or def.absorptionBonus ~= nil or def.alwaysEdible == true
end

local function getLookRayOrigin(): (Vector3?, Vector3?)
	local char = player.Character
	local eyePos = char and getEyePosition(char)
	local cam = workspace.CurrentCamera or camera
	if not eyePos or not cam then
		return nil, nil
	end
	local camPos = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local eyeForward = (eyePos - camPos):Dot(look)
	local startDist = if eyeForward > 1.5 then math.max(0, eyeForward - 1.5) else 0
	return camPos + look * startDist, look
end

local function getProjectileAim(): (Vector3?, Vector3?)
	local char = player.Character
	local eyePos = char and getEyePosition(char)
	local cam = workspace.CurrentCamera or camera
	if not char or not eyePos or not cam then
		return nil, nil
	end
	local camPos = cam.CFrame.Position
	local camLook = cam.CFrame.LookVector
	local eyeForward = (eyePos - camPos):Dot(camLook)
	local startDist = math.max(0, eyeForward + 0.5)
	local aimHit = workspace:Raycast(camPos + camLook * startDist, camLook * 240, buildInteractRayParams(char))
	local targetPoint = if aimHit and (aimHit.Position - eyePos):Dot(camLook) > 0.5
		then aimHit.Position
		else (camPos + camLook * 240)
	local dir = targetPoint - eyePos
	if dir.Magnitude < 0.1 then
		return eyePos, camLook
	end
	return eyePos, dir.Unit
end

local function computeBowPower(holdSec: number): number
	local t = (holdSec / McConstants.TICK_DURATION) / 20
	return math.clamp((t * t + t * 2) / 3, 0, 1)
end

local function finishBowDraw(shoot: boolean)
	if not bowDrawing then
		return
	end
	local holdSec = os.clock() - bowDrawStart
	local startedSlot = bowSlot
	bowDrawing = false
	bowSlot = 0
	player:SetAttribute("IsDrawingBow", false)
	player:SetAttribute("BowCharge", 0)

	local held = InventoryState.getSelectedItem()
	local def = held and InventoryTypes.Items[held.itemId]
	local power = computeBowPower(holdSec)
	if shoot
		and power >= 0.1
		and not InventoryState.isMenuOpen()
		and startedSlot == InventoryState.getSelectedSlotIndex()
		and def ~= nil
		and def.name == "bow"
	then
		local origin, look = getProjectileAim()
		if origin and look then
			projectileAction:FireServer("ShootBow", holdSec, origin.X, origin.Y, origin.Z, look.X, look.Y, look.Z)
			triggerSwing()
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			McSound.playBowShoot(root, power)
			return
		end
	end
	projectileAction:FireServer("BowCancel")
end

local function finishTridentDraw(shoot: boolean)
	if not tridentDrawing then
		return
	end
	local holdSec = os.clock() - tridentDrawStart
	local startedSlot = tridentSlot
	tridentDrawing = false
	tridentSlot = 0
	player:SetAttribute("IsDrawingTrident", false)
	player:SetAttribute("TridentCharge", 0)

	local held = InventoryState.getSelectedItem()
	local def = held and InventoryTypes.Items[held.itemId]
	if shoot
		and holdSec >= 0.5
		and not InventoryState.isMenuOpen()
		and startedSlot == InventoryState.getSelectedSlotIndex()
		and def ~= nil
		and def.name == "trident"
	then
		local origin, look = getProjectileAim()
		if origin and look then
			projectileAction:FireServer("ThrowTrident", origin.X, origin.Y, origin.Z, look.X, look.Y, look.Z)
			triggerSwing()
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			McSound.playAtPosition(if root then root.Position else origin, "TridentThrow")
			return
		end
	end
	projectileAction:FireServer("TridentCancel")
end

local lastAccessDeniedToastAt = 0

local function canModifyActiveWorld(notify: boolean?): boolean
	if player:GetAttribute("GameMode") ~= "Playing" then
		return false
	end
	local role = player:GetAttribute("ActiveWorldRole")
	if role == "operator" or role == "member" then
		return true
	end
	if notify and (os.clock() - lastAccessDeniedToastAt) >= 2.2 then
		lastAccessDeniedToastAt = os.clock()
		HudNotifications.show("Pengunjung: butuh akses Anggota dari Operator!", Color3.fromRGB(245, 110, 95))
	end
	return false
end

local function useIgniter(itemName: string, cooldownSec: number, hit: RaycastResult?, block: BasePart?): boolean
	if not hit or os.clock() - (lastThrowAt[itemName] or -10) < cooldownSec then
		return false
	end
	local mobsFolder = workspace:FindFirstChild("Mobs")
	local mobModel: Model? = if not block and mobsFolder and hit.Instance:IsDescendantOf(mobsFolder)
		then hit.Instance:FindFirstAncestorOfClass("Model")
		else nil
	if mobModel and mobModel:GetAttribute("MobKind") == "Creeper" then
		if not canModifyActiveWorld(true) then return false end
		lastThrowAt[itemName] = os.clock()
		projectileAction:FireServer("IgniteMob", mobModel)
		return true
	elseif block then
		if not canModifyActiveWorld(true) then return false end
		lastThrowAt[itemName] = os.clock()
		local bx = tonumber(block:GetAttribute("BX")) or 0
		local by = tonumber(block:GetAttribute("BY")) or 0
		local bz = tonumber(block:GetAttribute("BZ")) or 0
		local n = hit.Normal
		worldAction:FireServer("UseOnBlock", bx, by, bz, bx + math.round(n.X), by + math.round(n.Y), bz + math.round(n.Z))
		return true
	end
	return false
end

local function handleRightClick(hit: RaycastResult?)
	if player:GetAttribute("IsSleeping") then return end
	local targetPlayer = resolveTargetPlayer(hit)
	if targetPlayer then
		rmbDown = false
		eatProgress = 0
		setTargetPlayerHover(nil)
		InventoryState.openPlayerMenu(targetPlayer.UserId)
		return
	end
	if hit and hit.Distance > McConstants.BLOCK_REACH_BLOCKS * BSIZE then
		hit = nil
	end
	local sneak = (player:GetAttribute("_IsCrouching") == true) or ClientSettings.isActionDown("sneak") or InventoryState.isTouchCrouching()
	if hit then
		local hitModel = hit.Instance:FindFirstAncestorOfClass("Model")
		local vehFolder = workspace:FindFirstChild("Vehicles")
		if hitModel and vehFolder and hitModel:IsDescendantOf(vehFolder) then
			worldAction:FireServer("VehicleInteract", 0, 0, 0, nil, nil, nil, { model = hitModel, shift = sneak })
			triggerSwing()
			return
		end
		local mobsFolder = workspace:FindFirstChild("Mobs")
		if hitModel and mobsFolder and hitModel:IsDescendantOf(mobsFolder) then
			fireMobInteract(hitModel)
			triggerSwing()
			return
		end
	end
	local block = isBlockPart(hit and hit.Instance)
	if block and (not sneak or not InventoryState.getSelectedItem()) then
		local bid = tonumber(block:GetAttribute("BlockId")) or 0
		local bdef = BlockData.get(bid)
		if bdef and bdef.interact then
			if bdef.interact ~= "crafting" and not canModifyActiveWorld(true) then
				return
			end
			local bx = tonumber(block:GetAttribute("BX")) or 0
			local by = tonumber(block:GetAttribute("BY")) or 0
			local bz = tonumber(block:GetAttribute("BZ")) or 0
			worldAction:FireServer("Interact", bx, by, bz)
			return
		end
	end

	local held = InventoryState.getSelectedItem()
	local def = held and InventoryTypes.Items[held.itemId]
	if def and BUCKET_USE_ITEMS[def.name] and os.clock() - lastPlaceTime >= 0.18 then
		if not canModifyActiveWorld(true) then return end
		local origin, look = getLookRayOrigin()
		if origin and look then
			lastPlaceTime = os.clock()
			worldAction:FireServer("UseBucket", origin.X, origin.Y, origin.Z, look.X, look.Y, look.Z)
			triggerSwing()
			return
		end
	end

	local throwSpec = def and ThrowableConfig.getByItemName(def.name)
	if def and throwSpec then
		rmbDown = false
		if throwSpec.mode == "instant" then
			local now = os.clock()
			if now - (lastThrowAt[def.name] or -10) >= throwSpec.cooldownSec then
				local origin, look = getProjectileAim()
				if origin and look then
					lastThrowAt[def.name] = now
					projectileAction:FireServer("ThrowInstant", def.name, origin.X, origin.Y, origin.Z, look.X, look.Y, look.Z)
					triggerSwing()
					local char = player.Character
					local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					McSound.playThrow(root)
				end
			end
			return
		elseif def.name == "trident" then
			local dur = if held then (held.durability or 250) else 250
			if AdminConfig.isCreative(player) or dur > 1 then
				tridentDrawing = true
				tridentSlot = InventoryState.getSelectedSlotIndex()
				tridentDrawStart = os.clock()
				player:SetAttribute("IsDrawingTrident", true)
				player:SetAttribute("TridentCharge", 0)
				projectileAction:FireServer("TridentStart")
			end
			return
		elseif throwSpec.mode == "eye_of_ender" then
			local now = os.clock()
			if block and tonumber(block:GetAttribute("BlockId")) == BlockData.END_PORTAL_FRAME and block:GetAttribute("HasEye") ~= true then
				if not canModifyActiveWorld(true) then return end
				lastPlaceTime = now
				local bx = tonumber(block:GetAttribute("BX")) or 0
				local by = tonumber(block:GetAttribute("BY")) or 0
				local bz = tonumber(block:GetAttribute("BZ")) or 0
				worldAction:FireServer("UseOnBlock", bx, by, bz)
				return
			end
			if now - (lastThrowAt.ender_eye or -10) >= throwSpec.cooldownSec then
				local origin = getProjectileAim()
				if origin then
					lastThrowAt.ender_eye = now
					projectileAction:FireServer("ThrowEyeOfEnder", origin.X, origin.Y, origin.Z)
					local char = player.Character
					local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					McSound.playThrow(root)
				end
			end
			return
		elseif throwSpec.mode == "use_on_block" then
			if def.name == "fire_charge" then
				useIgniter(def.name, throwSpec.cooldownSec, hit, block)
			elseif def.name == "firework_rocket" and os.clock() - (lastThrowAt[def.name] or -10) >= throwSpec.cooldownSec then
				if hit or player:GetAttribute("IsGliding") == true then
					lastThrowAt[def.name] = os.clock()
					local spawnPos: Vector3
					if hit then
						spawnPos = hit.Position + hit.Normal * 0.6
					else
						local origin, look = getProjectileAim()
						spawnPos = if origin and look then origin + look * 1.5 else Vector3.zero
					end
					projectileAction:FireServer("LaunchFirework", spawnPos.X, spawnPos.Y, spawnPos.Z)
					triggerSwing()
				end
			end
			return
		end
	elseif def and def.name == "fishing_rod" then
		rmbDown = false
		if os.clock() - (lastThrowAt.fishing_rod or -10) >= 0.25 then
			local origin, look = getProjectileAim()
			if origin and look then
				lastThrowAt.fishing_rod = os.clock()
				worldAction:FireServer("FishCast", origin.X, origin.Y, origin.Z, look.X, look.Y, look.Z)
				triggerSwing()
			end
		end
		return
	elseif def and def.name == "map" then
		rmbDown = false
		if os.clock() - (lastThrowAt.map or -10) >= 0.3 then
			lastThrowAt.map = os.clock()
			worldAction:FireServer("CreateMap", 0, 0, 0)
			triggerSwing()
		end
		return
	elseif def and def.name == "flint_and_steel" then
		rmbDown = false
		useIgniter(def.name, 0.2, hit, block)
		return
	elseif def and def.name == "bow" then
		rmbDown = false
		if AdminConfig.isCreative(player) or InventoryState.hasItem(ARROW_ITEM_ID) then
			bowDrawing = true
			bowSlot = InventoryState.getSelectedSlotIndex()
			bowDrawStart = os.clock()
			player:SetAttribute("IsDrawingBow", true)
			player:SetAttribute("BowCharge", 0)
			projectileAction:FireServer("BowStart")
		end
		return
	elseif def and (def.armorSlot ~= nil or InventoryTypes.isElytra(held.itemId)) then
		-- Equipable.swapWithEquipmentSlot (Equipable.java lines 45-68)
		rmbDown = false
		InventoryState.equipFromSlot(InventoryState.getSelectedSlotIndex())
		triggerSwing()
		return
	end

	-- Spawn egg, Bone Meal, Axe stripping, or block placement (mainhand first, then offhand fallback like Minecraft.startUseItem)
	if hit and os.clock() - lastPlaceTime >= 0.18 then
		if block and def then
			local targetBid = tonumber(block:GetAttribute("BlockId")) or 0
			if def.name == "bone_meal" and (BlockData.isSapling(targetBid) or targetBid == BlockData.GRASS_BLOCK) then
				if not canModifyActiveWorld(true) then return end
				lastPlaceTime = os.clock()
				local bx = tonumber(block:GetAttribute("BX")) or 0
				local by = tonumber(block:GetAttribute("BY")) or 0
				local bz = tonumber(block:GetAttribute("BZ")) or 0
				worldAction:FireServer("UseOnBlock", bx, by, bz)
				triggerSwing()
				return
			elseif def.toolType == "axe" and BlockData.STRIPPABLE_BLOCKS[targetBid] ~= nil then
				if not canModifyActiveWorld(true) then return end
				lastPlaceTime = os.clock()
				local bx = tonumber(block:GetAttribute("BX")) or 0
				local by = tonumber(block:GetAttribute("BY")) or 0
				local bz = tonumber(block:GetAttribute("BZ")) or 0
				worldAction:FireServer("UseOnBlock", bx, by, bz)
				triggerSwing()
				return
			end
		end
		if def and string.sub(def.name, -10) == "_spawn_egg" then
			if not canModifyActiveWorld(true) then return end
			lastPlaceTime = os.clock()
			local n = hit.Normal
			local targetPos: Vector3
			local spawnerCoords: Vector3? = nil
			if block then
				local bx = tonumber(block:GetAttribute("BX")) or 0
				local by = tonumber(block:GetAttribute("BY")) or 0
				local bz = tonumber(block:GetAttribute("BZ")) or 0
				if tonumber(block:GetAttribute("BlockId")) == BlockData.SPAWNER then
					spawnerCoords = Vector3.new(bx, by, bz)
				end
				local ny = math.round(n.Y)
				local px = bx + math.round(n.X)
				local py = by + ny
				local pz = bz + math.round(n.Z)
				targetPos = Vector3.new(
					px * BSIZE + BSIZE * 0.5,
					if ny < 0 then by * BSIZE else py * BSIZE,
					pz * BSIZE + BSIZE * 0.5
				)
			else
				targetPos = hit.Position + n * 0.25
			end
			InventoryState.useSpawnEgg(targetPos, n.Y, spawnerCoords)
			return
		end
		if def and block and (string.find(def.name, "_boat$") or string.find(def.name, "_raft$") or string.find(def.name, "minecart$")) then
			if not canModifyActiveWorld(true) then return end
			lastPlaceTime = os.clock()
			local bx = tonumber(block:GetAttribute("BX")) or 0
			local by = tonumber(block:GetAttribute("BY")) or 0
			local bz = tonumber(block:GetAttribute("BZ")) or 0
			worldAction:FireServer("PlaceVehicle", bx, by, bz)
			triggerSwing()
			return
		end
		local off = InventoryState.getOffhandItem()
		local offDef = off and InventoryTypes.Items[off.itemId]
		local placeDef = if def and def.blockId then def elseif (not (def and canEatItemDef(def)) and offDef and offDef.blockId) then offDef else nil
		local placeFromOffhand = placeDef ~= nil and placeDef == offDef and not (def and def.blockId)
		if block and placeDef and placeDef.blockId then
			local targetBid = tonumber(block:GetAttribute("BlockId")) or 0
			if placeDef.nutrition and not canPlantCropOn(placeDef.name, targetBid) then
				return
			end
			if not canModifyActiveWorld(true) then return end
			lastPlaceTime = os.clock()
			local bx = tonumber(block:GetAttribute("BX")) or 0
			local by = tonumber(block:GetAttribute("BY")) or 0
			local bz = tonumber(block:GetAttribute("BZ")) or 0
			local n = hit.Normal
			local nx = math.round(n.X)
			local ny = math.round(n.Y)
			local nz = math.round(n.Z)
			local px = bx + nx
			local py = by + ny
			local pz = bz + nz
			local cam = workspace.CurrentCamera
			local lv = if cam then cam.CFrame.LookVector else Vector3.new(0, 0, -1)
			local lookFacing: string
			if math.abs(lv.X) > math.abs(lv.Z) then
				lookFacing = if lv.X > 0 then "east" else "west"
			else
				lookFacing = if lv.Z > 0 then "south" else "north"
			end
			local wallFacing: string? = nil
			if nx > 0 then
				wallFacing = "east"
			elseif nx < 0 then
				wallFacing = "west"
			elseif nz > 0 then
				wallFacing = "south"
			elseif nz < 0 then
				wallFacing = "north"
			end
			local face = if ny > 0 then "floor" elseif ny < 0 then "ceiling" else "wall"
			local localY = hit.Position.Y / McConstants.BLOCK_SIZE - py
			local half = if ny < 0 or (ny == 0 and localY >= 0.5) then "top" else "bottom"
			local axis = if math.abs(nx) > 0 then "x" elseif math.abs(nz) > 0 then "z" else "y"
			if BlockData.isBed(placeDef.blockId) then
				worldAction:FireServer("Place", bx, by, bz, px, py, pz, if placeFromOffhand then { facing = lookFacing, useOffhand = true } else lookFacing)
			else
				worldAction:FireServer("Place", bx, by, bz, px, py, pz, {
					facing = lookFacing,
					wallFacing = wallFacing,
					half = half,
					face = face,
					axis = axis,
					useOffhand = placeFromOffhand,
				})
			end
			triggerSwing()
		end
	end
end

local function beginPrimaryAction()
	if InventoryState.isMenuOpen() then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end

	lmbDown = true
	triggerSwing()
	local hit = raycastCenter(McConstants.BLOCK_REACH_BLOCKS * BSIZE)
	if not tryAttackEntity(hit) and hit then
		player:SetAttribute("LastAttack", os.clock())
		local block = isBlockPart(hit.Instance)
		if block then
			if not canModifyActiveWorld(true) then return end
			local bid = tonumber(block:GetAttribute("BlockId")) or 0
			if AdminConfig.isCreative(player) then
				if bid ~= BlockData.AIR and os.clock() - lastCreativeBreak >= 0.22 then
					lastCreativeBreak = os.clock()
					triggerBlockBreak(block)
				end
			elseif getBreakSpeedForBlock(bid) >= 1 then
				triggerBlockBreak(block)
			end
		end
	end
end

local function endPrimaryAction()
	lmbDown = false
	mineTarget = nil
	mineProgress = 0
	lastCreativeBreak = 0
	setCrackStage(-1)
end

local function beginSecondaryAction()
	if InventoryState.isMenuOpen() then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end

	rmbDown = true
	eatingSlot = InventoryState.getSelectedSlotIndex()
	eatProgress = 0
	local hit = raycastCenter(math.max(McConstants.BLOCK_REACH_BLOCKS * BSIZE, PLAYER_INTERACT_RANGE))
	handleRightClick(hit)
end

local function endSecondaryAction(commit: boolean?)
	rmbDown = false
	eatProgress = 0
	player:SetAttribute("EatProgress", 0)
	finishBowDraw(commit ~= false)
	finishTridentDraw(commit ~= false)
end

local worldTouchInput: InputObject? = nil
local worldTouchStart = Vector2.zero
local worldTouchCurr = Vector2.zero
local worldTouchStartTime = 0
local worldTouchPhase: "idle" | "pending" | "camera_drag" | "hold_mine" | "hold_use" = "idle"

local function doPickBlock(screenPos: Vector2?)
	if InventoryState.isMenuOpen() then return end
	local maxReach = McConstants.BLOCK_REACH_BLOCKS * BSIZE
	local hit = if screenPos and isTouchGameplayActive() and not ClientSettings.isSplitControlsActive()
		then raycastScreenPoint(screenPos, maxReach)
		else raycastCenter(maxReach)
	if not hit then return end
	local block = isBlockPart(hit.Instance)
	if not block then return end
	local bid = tonumber(block:GetAttribute("BlockId")) or 0
	if bid > 0 and InventoryTypes.Items[bid] then
		InventoryState.pickBlock(bid)
	end
end

player:GetAttributeChangedSignal("_RequestPickBlock"):Connect(function()
	doPickBlock(if worldTouchInput then worldTouchCurr else nil)
end)

local function resetWorldTouch(commit: boolean?)
	local prevPhase = worldTouchPhase
	worldTouchInput = nil
	worldTouchPhase = "idle"
	if prevPhase == "hold_mine" then
		endPrimaryAction()
	elseif prevPhase == "hold_use" then
		endSecondaryAction(commit == true)
	end
end

local function handleTapToInteractTap(screenPos: Vector2)
	if InventoryState.isMenuOpen() then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end

	local maxReach = math.max(McConstants.BLOCK_REACH_BLOCKS * BSIZE, PLAYER_INTERACT_RANGE)
	local hit = raycastTouchTarget(screenPos, maxReach)
	if hit then
		local targetPlayer = getTargetPlayerFromHit(hit)
		local held = InventoryState.getSelectedItem()
		local def = held and InventoryTypes.Items[held.itemId]
		local isWeapon = def ~= nil and (def.toolType == "sword" or def.toolType == "axe" or def.name == "trident")
		if (not targetPlayer or isWeapon) and tryAttackEntity(hit) then
			triggerSwing()
			return
		end
	end
	handleRightClick(hit)
end

local function isGameplayBlocked(): boolean
	return ClientSettings.isCapturingBind()
		or InventoryState.isMenuOpen()
		or GuiService.MenuIsOpen
		or player:GetAttribute("GameMode") ~= "Playing"
end

local function isUnlockedMouse1Processed(input: InputObject, processed: boolean): boolean
	return processed
		and input.UserInputType == Enum.UserInputType.MouseButton1
		and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter
end

UserInputService.InputBegan:Connect(function(input, processed)
	if isGameplayBlocked() or UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end

	local touchTapMode = isTouchGameplayActive() and ClientSettings.isTapToInteractActive()
	if touchTapMode and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
		if processed then return end
		if worldTouchInput == nil then
			worldTouchInput = input
			worldTouchStart = Vector2.new(input.Position.X, input.Position.Y)
			worldTouchCurr = worldTouchStart
			worldTouchStartTime = os.clock()
			worldTouchPhase = "pending"
		end
		return
	end

	-- Only ignore processed MouseButton1 clicks when cursor is unlocked over HUD/UI;
	-- CameraModule and CoreGui mark MouseButton2 and several keyboard binds processed in-game.
	if isUnlockedMouse1Processed(input, processed) then
		return
	end

	if ClientSettings.matchesInput("pickBlock", input) then
		doPickBlock(nil)
		return
	elseif ClientSettings.matchesInput("attack", input) then
		beginPrimaryAction()
	elseif ClientSettings.matchesInput("use", input) then
		beginSecondaryAction()
	elseif ClientSettings.matchesInput("drop", input) then
		local ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
		local cam = workspace.CurrentCamera
		local aimDir = if cam then cam.CFrame.LookVector else nil
		InventoryState.dropSelected(ctrl, aimDir)
	elseif ClientSettings.matchesInput("swapOffhand", input) then
		InventoryState.swapOffhand()
	elseif ClientSettings.matchesInput("cyclePotion", input) then
		local held = InventoryState.getSelectedItem()
		local def = held and InventoryTypes.Items[held.itemId]
		if def and (def.name == "potion" or def.name == "splash_potion" or def.name == "lingering_potion") then
			InventoryState.cycleHeldPotion()
		end
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not worldTouchInput then return end
	if input == worldTouchInput or (worldTouchInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then
		worldTouchCurr = Vector2.new(input.Position.X, input.Position.Y)
		if worldTouchPhase == "pending" and TouchGesture.classifyPending((worldTouchCurr - worldTouchStart).Magnitude, 0, false) == "drag" then
			worldTouchPhase = "camera_drag"
		end
	end
end)

local function finishWorldTouch(input: InputObject)
	local released = input.UserInputState ~= Enum.UserInputState.Cancel and not isGameplayBlocked()
	local endPos = Vector2.new(input.Position.X, input.Position.Y)
	local tap = worldTouchPhase == "pending"
		and TouchGesture.classifyPending((endPos - worldTouchStart).Magnitude, os.clock() - worldTouchStartTime, true) == "tap"
	resetWorldTouch(released)
	if released and tap then
		handleTapToInteractTap(endPos)
	end
end

UserInputService.InputEnded:Connect(function(input)
	if worldTouchInput and (input == worldTouchInput or (worldTouchInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
		finishWorldTouch(input)
		return
	end
	if ClientSettings.matchesInput("attack", input) then
		endPrimaryAction()
	elseif ClientSettings.matchesInput("use", input) then
		endSecondaryAction()
	end
end)

InventoryState.OnTouchMineChanged:Connect(function(active: boolean)
	if active then
		beginPrimaryAction()
	else
		endPrimaryAction()
	end
end)

InventoryState.OnTouchUseChanged:Connect(function(active: boolean, released: boolean)
	if active then
		beginSecondaryAction()
	else
		endSecondaryAction(released and not isGameplayBlocked())
	end
end)

InventoryState.OnDropSelectedRequest:Connect(function()
	if InventoryState.isMenuOpen() then return end
	local cam = workspace.CurrentCamera
	local aimDir = if cam then cam.CFrame.LookVector else nil
	InventoryState.dropSelected(false, aimDir)
end)

local function clearHeldActions()
	resetWorldTouch()
	endPrimaryAction()
	endSecondaryAction(false)
end

InventoryState.OnMenuStateChanged:Connect(function(open: boolean)
	if open then
		clearHeldActions()
	end
end)
GuiService.MenuOpened:Connect(clearHeldActions)
UserInputService.WindowFocusReleased:Connect(clearHeldActions)
ResponsiveUI.OnTouchModeChanged:Connect(function()
	if not isTouchGameplayActive() then
		resetWorldTouch()
	end
end)
ClientSettings.OnChanged:Connect(function(key)
	if key == "touchControlScheme" or key == "touchscreenMode" or key == "splitControls" then
		resetWorldTouch()
	end
end)

RunService.RenderStepped:Connect(function(dt)
	if isGameplayBlocked() then
		resetWorldTouch()
		finishBowDraw(false)
		finishTridentDraw(false)
		selectionBox.Adornee = nil
		setTargetPlayerHover(nil)
		setCrackStage(-1)
		mineProgress = 0
		eatProgress = 0
		player:SetAttribute("EatProgress", 0)
		syncActionState(false, "")
		return
	end

	if worldTouchInput ~= nil and worldTouchPhase == "pending" then
		local elapsed = os.clock() - worldTouchStartTime
		local dist = (worldTouchCurr - worldTouchStart).Magnitude
		local gesture = TouchGesture.classifyPending(dist, elapsed, false)
		if gesture == "drag" then
			worldTouchPhase = "camera_drag"
		elseif gesture == "hold" then
			local touchHit = raycastTouchTarget(worldTouchCurr, McConstants.BLOCK_REACH_BLOCKS * BSIZE)
			local touchBlock = if touchHit then isBlockPart(touchHit.Instance) else nil
			local held = InventoryState.getSelectedItem()
			local def = held and InventoryTypes.Items[held.itemId]
			local off = InventoryState.getOffhandItem()
			local offDef = off and InventoryTypes.Items[off.itemId]
			local isHoldUseItem = (def ~= nil and (
				canEatItemDef(def)
				or def.name == "bow"
				or def.name == "trident"
				or def.name == "shield"
			)) or (offDef ~= nil and (
				canEatItemDef(offDef)
				or offDef.name == "shield"
			))
			if touchBlock then
				worldTouchPhase = "hold_mine"
				lmbDown = true
				triggerSwing()
				local bid = tonumber(touchBlock:GetAttribute("BlockId")) or 0
				if canModifyActiveWorld(true) then
					if AdminConfig.isCreative(player) then
						if bid ~= BlockData.AIR and os.clock() - lastCreativeBreak >= 0.22 then
							lastCreativeBreak = os.clock()
							triggerBlockBreak(touchBlock)
						end
					elseif getBreakSpeedForBlock(bid) >= 1 then
						triggerBlockBreak(touchBlock)
					end
				end
			elseif isHoldUseItem then
				worldTouchPhase = "hold_use"
				beginSecondaryAction()
			else
				worldTouchPhase = "hold_mine"
				lmbDown = true
			end
		end
	end

	local maxRayDist = math.max(McConstants.BLOCK_REACH_BLOCKS * BSIZE, PLAYER_INTERACT_RANGE)
	local hit = if worldTouchInput ~= nil and worldTouchPhase == "hold_mine" and not ClientSettings.isSplitControlsActive()
		then raycastScreenPoint(worldTouchCurr, maxRayDist)
		else raycastCenter(maxRayDist)
	local targetPlayer = resolveTargetPlayer(hit)
	setTargetPlayerHover(targetPlayer)
	local block = if (not targetPlayer) and hit and hit.Distance <= McConstants.BLOCK_REACH_BLOCKS * BSIZE
		then isBlockPart(hit.Instance)
		else nil
	selectionBox.Adornee = block

	-- Continuous left-click block breaking (MultiPlayerGameMode.continueDestroyBlock)
	if lmbDown and block and canModifyActiveWorld(false) then
		if block == pendingBreakPart and os.clock() - pendingBreakAt < 0.25 then
			setCrackStage(-1)
			return
		end
		if block ~= mineTarget then
			mineTarget = block
			mineProgress = 0
		end
		local bid = tonumber(block:GetAttribute("BlockId")) or 0
		if AdminConfig.isCreative(player) then
			setCrackStage(-1)
			local now = os.clock()
			if bid ~= BlockData.AIR and now - lastCreativeBreak >= 0.22 then
				lastCreativeBreak = now
				triggerBlockBreak(block)
			end
			return
		end
		local perTick = getBreakSpeedForBlock(bid)
		if perTick > 0 then
			mineProgress += perTick * (dt / McConstants.TICK_DURATION)
			local stage = math.clamp(math.floor(mineProgress * 10), 0, 9)
			crackOverlay.CFrame = block.CFrame
			crackOverlay.Size = block.Size + Vector3.one * 0.04
			setCrackStage(stage)

			if mineProgress >= 1 then
				triggerBlockBreak(block)
			end
		else
			setCrackStage(-1)
		end
	else
		mineTarget = nil
		mineProgress = 0
		setCrackStage(-1)
	end

	-- Hold Right Click to eat food (1.6s = 32 ticks, 0.8s for dried kelp; mainhand or offhand)
	if rmbDown and eatingSlot == InventoryState.getSelectedSlotIndex() then
		local held = InventoryState.getSelectedItem()
		local def = held and InventoryTypes.Items[held.itemId]
		local off = InventoryState.getOffhandItem()
		local offDef = off and InventoryTypes.Items[off.itemId]
		local eatFromOffhand = not canEatItemDef(def) and canEatItemDef(offDef)
		local eatDef = if canEatItemDef(def) then def elseif eatFromOffhand then offDef else nil
		if eatDef then
			local eatDuration = if eatDef.name == "dried_kelp" then 0.8 else 1.6
			eatProgress += dt
			player:SetAttribute("EatProgress", math.clamp(eatProgress / eatDuration, 0, 1))
			if eatProgress >= eatDuration then
				eatProgress = 0
				player:SetAttribute("EatProgress", 0)
				InventoryState.eatHeld(eatFromOffhand)
			end
		else
			eatProgress = 0
			player:SetAttribute("EatProgress", 0)
		end
	else
		eatProgress = 0
		player:SetAttribute("EatProgress", 0)
	end

	if bowDrawing then
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local held = InventoryState.getSelectedItem()
		local def = held and InventoryTypes.Items[held.itemId]
		local hasAmmo = AdminConfig.isCreative(player) or InventoryState.hasItem(ARROW_ITEM_ID)
		if not hum
			or hum.Health <= 0
			or bowSlot ~= InventoryState.getSelectedSlotIndex()
			or not def
			or def.name ~= "bow"
			or not hasAmmo
		then
			finishBowDraw(false)
		else
			player:SetAttribute("BowCharge", computeBowPower(os.clock() - bowDrawStart))
		end
	end
	if tridentDrawing then
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local held = InventoryState.getSelectedItem()
		local def = held and InventoryTypes.Items[held.itemId]
		if not hum
			or hum.Health <= 0
			or tridentSlot ~= InventoryState.getSelectedSlotIndex()
			or not def
			or def.name ~= "trident"
		then
			finishTridentDraw(false)
		else
			player:SetAttribute("TridentCharge", math.clamp((os.clock() - tridentDrawStart) / 0.5, 0, 1))
		end
	end

	local activeUseAction = ""
	if bowDrawing then
		activeUseAction = "Bow"
	elseif tridentDrawing then
		activeUseAction = "Trident"
	elseif eatProgress > 0 then
		activeUseAction = "Eat"
	else
		local heldNow = InventoryState.getSelectedItem()
		local defNow = heldNow and InventoryTypes.Items[heldNow.itemId]
		local offNow = InventoryState.getOffhandItem()
		local offDefNow = offNow and InventoryTypes.Items[offNow.itemId]
		if rmbDown and ((defNow and defNow.name == "shield") or (offDefNow and offDefNow.name == "shield")) then
			activeUseAction = "Block"
		end
	end
	local isActivelyMining = lmbDown and block ~= nil and canModifyActiveWorld(false)
	syncActionState(isActivelyMining, activeUseAction)
end)

projectileAction.OnClientEvent:Connect(function(ev: any, a1: any, a2: any, a3: any, a4: any)
	if ev == "Fired" and type(a1) == "number" and a1 ~= player.UserId and typeof(a3) == "Vector3" then
		if a2 == "Arrow" then
			McSound.playAtPosition(a3, "BowShoot", if type(a4) == "number" then a4 else 1)
		elseif a2 == "Trident" then
			McSound.playAtPosition(a3, "TridentThrow")
		else
			McSound.playAtPosition(a3, "Throw")
		end
	elseif ev == "Hit" and typeof(a2) == "Vector3" then
		if a1 == "Snowball" then
			McSound.spawnSnowballShatter(a2)
			McSound.playAtPosition(a2, "Hit")
		elseif a1 == "Egg" then
			McSound.spawnEggShatter(a2)
			McSound.playAtPosition(a2, "Hit")
		elseif a1 == "EnderPearl" then
			McSound.spawnEnderPearlBurst(a2)
			McSound.playAtPosition(a2, "Teleport")
		elseif a1 == "EyeBurst" then
			McSound.spawnEyeBurst(a2)
			McSound.playAtPosition(a2, "Hit")
		elseif a1 == "EyeInsert" then
			McSound.spawnEyeBurst(a2)
			McSound.playAtPosition(a2, "EyeInsert")
		elseif a1 == "ExperienceBottle" then
			McSound.spawnExperienceSplash(a2)
			McSound.playAtPosition(a2, "PotionSplash")
		elseif a1 == "Potion" then
			McSound.spawnPotionSplash(a2, if typeof(a3) == "Color3" then a3 else nil)
			McSound.playAtPosition(a2, "PotionSplash")
		elseif a1 == "WindCharge" then
			McSound.spawnWindBurst(a2)
			McSound.playAtPosition(a2, "WindBurst")
		elseif a1 == "FireCharge" then
			McSound.spawnFireIgniteBurst(a2)
			McSound.playAtPosition(a2, "FireCharge")
		elseif a1 == "FlintAndSteel" then
			McSound.spawnFireIgniteBurst(a2)
			McSound.playAtPosition(a2, "FlintAndSteel")
		elseif a1 == "TntPrime" then
			McSound.spawnFireIgniteBurst(a2)
			McSound.playAtPosition(a2, "TntPrime")
		elseif a1 == "TntExplode" then
			McSound.spawnExplosionBurst(a2)
			McSound.playAtPosition(a2, "TntExplode")
		elseif a1 == "FireworkRocket" then
			McSound.spawnFireworkBurst(a2, if typeof(a3) == "Color3" then a3 else nil, if typeof(a4) == "Color3" then a4 else nil)
			McSound.playAtPosition(a2, "Firework")
		elseif a1 == "Trident" then
			McSound.playAtPosition(a2, if a3 == true then "Hit" else "TridentHit")
		elseif a1 == "Arrow" then
			if a4 == true then
				McSound.spawnCritBurst(a2)
			end
			McSound.playAtPosition(a2, if a3 == true then "Hit" else "ArrowHit")
		elseif a1 == "BoneMeal" then
			McSound.spawnBoneMealParticles(a2)
			McSound.playAtPosition(a2, "BoneMeal")
		elseif a1 == "AxeStrip" then
			McSound.spawnAxeStripParticles(a2)
			McSound.playAtPosition(a2, "AxeStrip")
		end
	end
end)
