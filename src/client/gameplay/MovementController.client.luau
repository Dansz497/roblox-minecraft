--!strict
-- Handles Minecraft sprint (LeftControl or double-tap W), crouch (LeftShift), WASD Ctrl-chord fallback, camera mode (F5), and cursor lock.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local MovementConstants = require(ReplicatedStorage.Shared.config.MovementConstants)
local ClientSettings = require(script.Parent.Parent.state.ClientSettings)
local InventoryState = require(script.Parent.Parent.state.InventoryState)
local McSound = require(script.Parent.Parent.effects.McSound)
local ResponsiveUI = require(script.Parent.Parent.ui.ResponsiveUI)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera or workspace:WaitForChild("Camera") :: Camera
local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local playerMoveState = remotesFolder:WaitForChild("PlayerMoveState") :: RemoteEvent
local damageEvent = remotesFolder:WaitForChild("DamageEffect") :: RemoteEvent
local projectileAction = remotesFolder:WaitForChild("ProjectileAction") :: RemoteEvent

local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid") :: Humanoid
humanoid.AutoJumpEnabled = ClientSettings.get("autoJump") == true
local baseJumpPower = humanoid.JumpPower
local baseJumpHeight = humanoid.JumpHeight

pcall(function()
	GuiService.AutoSelectGuiEnabled = false
end)

task.spawn(function()
	local ps = player:WaitForChild("PlayerScripts", 10)
	local pmInst = if ps then ps:WaitForChild("PlayerModule", 10) else nil
	if pmInst and pmInst:IsA("ModuleScript") then
		local ok, pm = pcall(require, pmInst)
		if ok and pm and type((pm :: any).GetControls) == "function" then
			local controls = (pm :: any):GetControls()
			if controls and type(controls.Disable) == "function" then
				controls:Disable()
			end
		end
	end
end)

local isSprinting = false
local ctrlSprinting = false
local toggledSprint = false
local tapSprinting = false
local lastWTap = 0
local fwdWasDown = false
local isCrouching = false
local toggledCrouch = false
local touchJumpHeld = false
local touchSprinting = InventoryState.isTouchSprinting()
local prevJoyForward = false
local sprintOnJoystick = false
local lastAutoJumpAt = 0
local firstPerson = true
local isFlying = false
local isGliding = false
local glideVelocityVec = Vector3.zero
local glideAttachment: Attachment? = nil
local glideVelocity: LinearVelocity? = nil
local lastSentSprint: boolean? = nil
local humJumpConn: RBXScriptConnection? = nil
local lastSpaceTime = 0
local drivingManualMove = false
local flyAttachment: Attachment? = nil
local flyVelocity: LinearVelocity? = nil
local lastSafePos: Vector3? = nil
local hurtTiltStart = 0
local hurtTiltSign = 1
local hurtTiltPeak = 0
local HURT_TILT_DUR = 0.42
local prevInWater = false
local prevInLava = false
local nextSwimSfxAt = 0

damageEvent.OnClientEvent:Connect(function(rawDamage: any, hurtYaw: any, kbVec: any)
	hurtTiltStart = os.clock()
	local dmg = if type(rawDamage) == "number" then rawDamage else 2
	hurtTiltPeak = math.rad(11) * math.clamp(dmg / 4, 0.55, 1.15)
	if type(hurtYaw) == "number" and math.abs(math.sin(hurtYaw)) > 0.05 then
		hurtTiltSign = if math.sin(hurtYaw) >= 0 then 1 else -1
	else
		hurtTiltSign = 1
	end
	if typeof(kbVec) == "Vector3" then
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and not root.Anchored and not isFlying then
			if humanoid and humanoid.Health > 0 then
				humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			end
			root.AssemblyLinearVelocity = kbVec :: Vector3
		end
	end
end)

projectileAction.OnClientEvent:Connect(function(ev: any, a1: any)
	if ev == "WindImpulse" and typeof(a1) == "Vector3" then
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and not root.Anchored and not isFlying then
			if humanoid and humanoid.Health > 0 then
				humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			end
			if a1.Y > 4 and humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
				root.CFrame = root.CFrame + Vector3.new(0, 0.25, 0)
			end
			root.AssemblyLinearVelocity = a1 :: Vector3
		end
	elseif ev == "FireworkBoost" then
		if isGliding then
			local boost = camera.CFrame.LookVector * 56
			glideVelocityVec = glideVelocityVec * 0.65 + boost
			player:SetAttribute("ClearFallPeak", true)
		end
	end
end)

RunService:BindToRenderStep("McDamageTilt", Enum.RenderPriority.Camera.Value + 2, function()
	local age = os.clock() - hurtTiltStart
	if hurtTiltStart > 0 and age >= 0 and age < HURT_TILT_DUR then
		local frac = age / HURT_TILT_DUR
		local decay = (1 - frac) * (1 - frac)
		local roll = math.sin(frac * math.pi) * decay * hurtTiltPeak * hurtTiltSign
		camera.CFrame = camera.CFrame * CFrame.Angles(0, 0, roll)
	end
end)

-- Keybinds are read dynamically from ClientSettings.

-- Minecraft Player.maybeBackOffFromEdge constants: keep Humanoid center within ~0.375 studs
-- of collidable floor (safely inside Roblox's ~0.50 FloorMaterial edge threshold at all angles).
local CROUCH_FOOT_SIZE = Vector3.new(0.75, 0.2, 0.75)
local CROUCH_STEP_DROP = 1.9
local CROUCH_CAST_START = 1.85
local CROUCH_MAX_UP_STEP = 1.65

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.RespectCanCollide = true
local excludedDrops: Instance? = nil
local excludedMobs: Instance? = nil

local function refreshFloorFilter()
	local drops = workspace:FindFirstChild("Drops")
	local mobs = workspace:FindFirstChild("Mobs")
	if drops == excludedDrops and mobs == excludedMobs and #floorParams.FilterDescendantsInstances > 0 then
		return
	end
	excludedDrops = drops
	excludedMobs = mobs
	local list: { Instance } = {}
	if character then
		table.insert(list, character)
	end
	if drops then
		table.insert(list, drops)
	end
	if mobs then
		table.insert(list, mobs)
	end
	floorParams.FilterDescendantsInstances = list
end

local function getSupportFloorY(px: number, pz: number, footY: number): number?
	refreshFloorFilter()
	local origin = CFrame.new(px, footY + CROUCH_CAST_START, pz)
	local dir = Vector3.new(0, -(CROUCH_STEP_DROP + CROUCH_CAST_START), 0)
	local hit = workspace:Blockcast(origin, CROUCH_FOOT_SIZE, dir, floorParams)
	if hit and hit.Position.Y <= footY + CROUCH_MAX_UP_STEP then
		return hit.Position.Y
	end
	return nil
end

local function isSupportedAt(px: number, pz: number, footY: number): boolean
	return getSupportFloorY(px, pz, footY) ~= nil
end

local function maxSafeFraction(fx: number, fz: number, dx: number, dz: number, footY: number): number
	local lo, hi = 0.0, 1.0
	for _ = 1, 8 do
		local mid = (lo + hi) * 0.5
		if isSupportedAt(fx + dx * mid, fz + dz * mid, footY) then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end

local function clampSneakStep(fx: number, fz: number, tx: number, tz: number, footY: number): (number, number, boolean, boolean)
	if isSupportedAt(tx, tz, footY) then
		return tx, tz, false, false
	end
	local dx = tx - fx
	local dz = tz - fz
	local blockedX = false
	local blockedZ = false

	local rx = tx
	if dx ~= 0 and not isSupportedAt(fx + dx, fz, footY) then
		rx = fx + dx * maxSafeFraction(fx, fz, dx, 0, footY)
		blockedX = true
	end

	local rz = tz
	if dz ~= 0 and not isSupportedAt(fx, fz + dz, footY) then
		rz = fz + dz * maxSafeFraction(fx, fz, 0, dz, footY)
		blockedZ = true
	end

	if not isSupportedAt(rx, rz, footY) then
		local rdx = rx - fx
		local rdz = rz - fz
		local t = maxSafeFraction(fx, fz, rdx, rdz, footY)
		rx = fx + rdx * t
		rz = fz + rdz * t
		blockedX = true
		blockedZ = true
	end

	return rx, rz, blockedX, blockedZ
end

local function getSneakContext(): (BasePart?, number)
	if not character or not humanoid or humanoid.Health <= 0 or isFlying then
		return nil, 0
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not root.Parent or root.Anchored then
		return nil, 0
	end
	local footY = root.Position.Y - root.Size.Y * 0.5 - humanoid.HipHeight
	return root, footY
end

local function setGliding(enabled: boolean)
	if isGliding == enabled then return end
	local canGlide = enabled and player:GetAttribute("ElytraUsable") == true and player:GetAttribute("InWater") ~= true and not isFlying
	isGliding = canGlide
	player:SetAttribute("LocalGliding", isGliding)
	playerMoveState:FireServer("Glide", isGliding)
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if isGliding and root then
		glideVelocityVec = root.AssemblyLinearVelocity
		if not glideAttachment or glideAttachment.Parent ~= root then
			if glideVelocity then glideVelocity:Destroy() end
			if glideAttachment then glideAttachment:Destroy() end
			local att = Instance.new("Attachment")
			att.Name = "ElytraGlideAtt"
			att.Parent = root
			local lv = Instance.new("LinearVelocity")
			lv.Name = "ElytraGlideVel"
			lv.Attachment0 = att
			lv.MaxForce = 1e6
			lv.RelativeTo = Enum.ActuatorRelativeTo.World
			lv.VectorVelocity = glideVelocityVec
			lv.Parent = root
			glideAttachment = att
			glideVelocity = lv
		end
		if glideVelocity then
			glideVelocity.Enabled = true
		end
	else
		isGliding = false
		if glideVelocity then
			glideVelocity.Enabled = false
		end
	end
end

local function setFlying(enabled: boolean)
	if isFlying == enabled then return end
	isFlying = enabled
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if enabled and root and AdminConfig.isCreative(player) then
		if not flyAttachment or flyAttachment.Parent ~= root then
			if flyVelocity then flyVelocity:Destroy() end
			if flyAttachment then flyAttachment:Destroy() end
			local att = Instance.new("Attachment")
			att.Name = "CreativeFlyAtt"
			att.Parent = root
			local lv = Instance.new("LinearVelocity")
			lv.Name = "CreativeFlyVel"
			lv.Attachment0 = att
			lv.MaxForce = 1e6
			lv.RelativeTo = Enum.ActuatorRelativeTo.World
			lv.VectorVelocity = Vector3.zero
			lv.Parent = root
			flyAttachment = att
			flyVelocity = lv
		end
		if flyVelocity then
			flyVelocity.Enabled = true
		end
	else
		isFlying = false
		if flyVelocity then
			flyVelocity.Enabled = false
		end
	end
end

local function applyCameraPerspective()
	firstPerson = not (ClientSettings.get("thirdPerson") == true)
	if firstPerson then
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = 0.5
	else
		-- Raise Max before Min so Roblox does not clamp Min to old Max (0.5).
		player.CameraMaxZoomDistance = 14
		player.CameraMinZoomDistance = 8
	end
end
applyCameraPerspective()
UserInputService.MouseDeltaSensitivity = tonumber(ClientSettings.get("mouseSensitivity")) or 1.0

local lastSentCrouch: boolean? = nil
local lastSentFly: boolean? = nil

local function syncMoveStateToServer()
	if not humanoid or humanoid.Health <= 0 or player:GetAttribute("GameMode") ~= "Playing" then
		player:SetAttribute("Sprinting", false)
		player:SetAttribute("IsCrouching", false)
		player:SetAttribute("IsFlying", false)
		if lastSentSprint ~= false then
			lastSentSprint = false
			playerMoveState:FireServer("Sprint", false)
		end
		if lastSentCrouch ~= false then
			lastSentCrouch = false
			playerMoveState:FireServer("Crouch", false)
		end
		if lastSentFly ~= false then
			lastSentFly = false
			playerMoveState:FireServer("Fly", false)
		end
		return
	end
	local canSprint = AdminConfig.isCreative(player) or (tonumber(player:GetAttribute("Food")) or 20) > McConstants.SPRINT_FOOD_MIN
	local activeSprint = isSprinting and canSprint and not isCrouching and not isFlying and player:GetAttribute("IsDrawingBow") ~= true
	player:SetAttribute("Sprinting", activeSprint)
	player:SetAttribute("IsCrouching", isCrouching)
	player:SetAttribute("IsFlying", isFlying)
	if activeSprint ~= lastSentSprint then
		lastSentSprint = activeSprint
		playerMoveState:FireServer("Sprint", activeSprint)
	end
	if isCrouching ~= lastSentCrouch then
		lastSentCrouch = isCrouching
		playerMoveState:FireServer("Crouch", isCrouching)
	end
	if isFlying ~= lastSentFly then
		lastSentFly = isFlying
		playerMoveState:FireServer("Fly", isFlying)
	end
end

local fovTween: Tween? = nil

local function updateMovementState()
	if not humanoid or humanoid.Health <= 0 then
		syncMoveStateToServer()
		return
	end

	local baseFov = tonumber(ClientSettings.get("fov")) or MovementConstants.NORMAL_FOV
	local sprintBoost = if ClientSettings.get("sprintFovBoost") ~= false then 10 else 0

	local targetSpeed = MovementConstants.WALK_SPEED
	local targetFOV = baseFov
	local targetOffset = MovementConstants.NORMAL_CAMERA_OFFSET
	local canSprint = AdminConfig.isCreative(player) or (tonumber(player:GetAttribute("Food")) or 20) > McConstants.SPRINT_FOOD_MIN
	local inWater = player:GetAttribute("InWater") == true
	local inLava = player:GetAttribute("InLava") == true
	local isDrawingBow = player:GetAttribute("IsDrawingBow") == true

	if inLava then
		targetSpeed = MovementConstants.WALK_SPEED * 0.45
		if isCrouching then
			targetOffset = MovementConstants.CROUCH_CAMERA_OFFSET
		end
	elseif inWater then
		if isCrouching then
			targetSpeed = MovementConstants.CROUCH_SPEED * 0.85
			targetOffset = MovementConstants.CROUCH_CAMERA_OFFSET
		elseif isSprinting and canSprint and not isDrawingBow then
			targetSpeed = MovementConstants.WALK_SPEED * 0.92
			targetFOV = baseFov + sprintBoost * 0.5
		else
			targetSpeed = MovementConstants.WALK_SPEED * 0.72
		end
	elseif isCrouching then
		targetSpeed = MovementConstants.CROUCH_SPEED
		targetOffset = MovementConstants.CROUCH_CAMERA_OFFSET
		targetFOV = baseFov
	elseif isSprinting and canSprint and not isDrawingBow then
		targetSpeed = MovementConstants.SPRINT_SPEED
		targetFOV = baseFov + sprintBoost
	end

	if isDrawingBow then
		targetSpeed = math.min(targetSpeed, MovementConstants.WALK_SPEED * 0.52)
		local bowCharge = math.clamp(tonumber(player:GetAttribute("BowCharge")) or 0, 0, 1)
		targetFOV = baseFov * (1 - 0.15 * bowCharge * bowCharge)
	end

	local serverNow = workspace:GetServerTimeNow()
	if (tonumber(player:GetAttribute("Effect_speed")) or 0) > serverNow then
		local spdAmp = math.max(0, tonumber(player:GetAttribute("Effect_speed_amp")) or 0)
		targetSpeed *= (1 + 0.2 * (spdAmp + 1))
	end
	if (tonumber(player:GetAttribute("Effect_slowness")) or 0) > serverNow then
		local slwAmp = math.max(0, tonumber(player:GetAttribute("Effect_slowness_amp")) or 0)
		targetSpeed *= math.max(0.1, 1 - 0.15 * (slwAmp + 1))
	end
	local hasLeaping = (tonumber(player:GetAttribute("Effect_leaping")) or 0) > serverNow
	local jumpAmp = if hasLeaping then math.max(0, tonumber(player:GetAttribute("Effect_leaping_amp")) or 0) else 0
	if humanoid.UseJumpPower then
		humanoid.JumpPower = baseJumpPower * (if hasLeaping then (1.28 + 0.24 * jumpAmp) else 1.0)
	else
		humanoid.JumpHeight = baseJumpHeight * (if hasLeaping then (1.5 + 0.6 * jumpAmp) else 1.0)
	end

	humanoid.WalkSpeed = targetSpeed
	local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if fovTween then
		fovTween:Cancel()
		fovTween = nil
	end
	if isDrawingBow then
		camera.FieldOfView = targetFOV
	else
		fovTween = TweenService:Create(camera, tweenInfo, { FieldOfView = targetFOV })
		fovTween:Play()
	end
	TweenService:Create(humanoid, tweenInfo, { CameraOffset = targetOffset }):Play()
	player:SetAttribute("_IsCrouching", isCrouching)
	syncMoveStateToServer()
end

local function bindHumanoidJump(hum: Humanoid)
	if humJumpConn then
		humJumpConn:Disconnect()
		humJumpConn = nil
	end
	humJumpConn = hum.Jumping:Connect(function(active: boolean)
		if active and not isFlying and player:GetAttribute("GameMode") == "Playing" then
			playerMoveState:FireServer("Jump", true)
		end
	end)
end
bindHumanoidJump(humanoid)
player:GetAttributeChangedSignal("Food"):Connect(updateMovementState)
player:GetAttributeChangedSignal("IsDrawingBow"):Connect(updateMovementState)
player:GetAttributeChangedSignal("Effect_speed"):Connect(updateMovementState)
player:GetAttributeChangedSignal("Effect_speed_amp"):Connect(updateMovementState)
player:GetAttributeChangedSignal("Effect_slowness"):Connect(updateMovementState)
player:GetAttributeChangedSignal("Effect_slowness_amp"):Connect(updateMovementState)
player:GetAttributeChangedSignal("Effect_leaping"):Connect(updateMovementState)
player:GetAttributeChangedSignal("Effect_leaping_amp"):Connect(updateMovementState)

local function refreshSprintFlag()
	local toggleSprintOn = ClientSettings.get("toggleSprint") == true
	local joyForward = InventoryState.getTouchMoveVector().Y < -0.35
	local movingForward = ClientSettings.isActionDown("forward") or joyForward
	local sprintDesired = (if toggleSprintOn
		then (toggledSprint and movingForward)
		else ((ctrlSprinting and movingForward) or tapSprinting))
	local activeTouchSprint = (touchSprinting and joyForward) or sprintOnJoystick
	local nextSprinting = (sprintDesired or activeTouchSprint) and not isCrouching
	if nextSprinting ~= isSprinting then
		isSprinting = nextSprinting
	end
	updateMovementState()
end

local function clearManualMovement()
	fwdWasDown = false
	touchJumpHeld = false
	InventoryState.setTouchJumpActive(false)
	InventoryState.setTouchMoveVector(Vector2.zero)
	if prevJoyForward or sprintOnJoystick then
		prevJoyForward = false
		sprintOnJoystick = false
		refreshSprintFlag()
	end
	if drivingManualMove then
		drivingManualMove = false
		player:Move(Vector3.zero, true)
	end
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if ClientSettings.isCapturingBind()
		or InventoryState.isMenuOpen()
		or GuiService.MenuIsOpen
		or UserInputService:GetFocusedTextBox()
		or player:GetAttribute("GameMode") ~= "Playing"
	then
		return
	end

	local blockMouse1Ui = gameProcessed
		and input.UserInputType == Enum.UserInputType.MouseButton1
		and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter
	if blockMouse1Ui then
		return
	end

	if ClientSettings.matchesInput("forward", input) then
		if ClientSettings.get("doubleTapSprint") ~= false and not fwdWasDown then
			local now = os.clock()
			if now - lastWTap <= 0.28 then
				lastWTap = 0
				tapSprinting = true
				refreshSprintFlag()
			else
				lastWTap = now
			end
		end
		fwdWasDown = true
		return
	end

	if ClientSettings.matchesInput("sprint", input) then
		if ClientSettings.get("toggleSprint") == true then
			toggledSprint = not toggledSprint
		else
			ctrlSprinting = true
		end
		refreshSprintFlag()
		return
	elseif ClientSettings.matchesInput("sneak", input) then
		if ClientSettings.get("toggleCrouch") == true then
			toggledCrouch = not toggledCrouch
			isCrouching = toggledCrouch or InventoryState.isTouchCrouching()
		else
			isCrouching = true
		end
		if isCrouching then
			ctrlSprinting = false
			toggledSprint = false
			tapSprinting = false
		end
		refreshSprintFlag()
		return
	elseif ClientSettings.matchesInput("jump", input) then
		if AdminConfig.isCreative(player) then
			local now = os.clock()
			if now - lastSpaceTime <= 0.3 then
				lastSpaceTime = 0
				setFlying(not isFlying)
				return
			else
				lastSpaceTime = now
			end
		end
		if not isFlying and not isGliding and humanoid and humanoid.Health > 0 and humanoid.FloorMaterial == Enum.Material.Air and player:GetAttribute("InWater") ~= true and player:GetAttribute("ElytraUsable") == true and root and root.AssemblyLinearVelocity.Y < 0 then
			setGliding(true)
		end
		return
	end

	if ClientSettings.matchesInput("togglePerspective", input) then
		ClientSettings.set("thirdPerson", not (ClientSettings.get("thirdPerson") == true))
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if ClientSettings.isCapturingBind() then
		return
	end
	if ClientSettings.matchesInput("forward", input) then
		fwdWasDown = false
		if tapSprinting then
			tapSprinting = false
			refreshSprintFlag()
		end
		return
	end

	if ClientSettings.matchesInput("sprint", input) then
		if ClientSettings.get("toggleSprint") ~= true then
			ctrlSprinting = false
			refreshSprintFlag()
		end
	elseif ClientSettings.matchesInput("sneak", input) then
		if ClientSettings.get("toggleCrouch") ~= true then
			isCrouching = InventoryState.isTouchCrouching()
			refreshSprintFlag()
		end
	end
end)

player:GetAttributeChangedSignal("Food"):Connect(function()
	if (isSprinting or toggledSprint) and (tonumber(player:GetAttribute("Food")) or 20) <= 6 then
		ctrlSprinting = false
		toggledSprint = false
		tapSprinting = false
		touchSprinting = false
		InventoryState.setTouchSprint(false)
		isSprinting = false
		updateMovementState()
	end
end)

player:GetAttributeChangedSignal("CreativeMode"):Connect(function()
	if not AdminConfig.isCreative(player) then
		setFlying(false)
	end
end)

ClientSettings.OnChanged:Connect(function(key)
	if key == "thirdPerson" then
		applyCameraPerspective()
	elseif key == "fov" or key == "sprintFovBoost" then
		updateMovementState()
	elseif key == "mouseSensitivity" then
		UserInputService.MouseDeltaSensitivity = tonumber(ClientSettings.get("mouseSensitivity")) or 1.0
	elseif key == "toggleCrouch" then
		if ClientSettings.get("toggleCrouch") ~= true then
			toggledCrouch = false
			isCrouching = ClientSettings.isActionDown("sneak") or InventoryState.isTouchCrouching()
			refreshSprintFlag()
		end
	elseif key == "toggleSprint" then
		if ClientSettings.get("toggleSprint") ~= true then
			toggledSprint = false
			ctrlSprinting = ClientSettings.isActionDown("sprint")
			refreshSprintFlag()
		end
	elseif key == "doubleTapSprint" then
		if ClientSettings.get("doubleTapSprint") == false then
			tapSprinting = false
			refreshSprintFlag()
		end
	elseif key == "autoJump" then
		if humanoid then
			humanoid.AutoJumpEnabled = ClientSettings.get("autoJump") == true
		end
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local stepDt = math.min(dt, 0.05)
	if not humanoid or humanoid.Health <= 0 then
		clearManualMovement()
		if isFlying then setFlying(false) end
		if isGliding then setGliding(false) end
		return
	end

	if player:GetAttribute("IsDrawingBow") == true then
		if fovTween then
			fovTween:Cancel()
			fovTween = nil
		end
		local baseFov = tonumber(ClientSettings.get("fov")) or MovementConstants.NORMAL_FOV
		local bowCharge = math.clamp(tonumber(player:GetAttribute("BowCharge")) or 0, 0, 1)
		camera.FieldOfView = baseFov * (1 - 0.15 * bowCharge * bowCharge)
	end

	local blocked = ClientSettings.isCapturingBind() or InventoryState.isMenuOpen() or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil or player:GetAttribute("IsSleeping") == true
	if blocked then
		clearManualMovement()
		if ClientSettings.get("toggleCrouch") ~= true and isCrouching ~= InventoryState.isTouchCrouching() then
			isCrouching = InventoryState.isTouchCrouching()
			refreshSprintFlag()
		end
	else
		local toggleCrouchOn = ClientSettings.get("toggleCrouch") == true
		local nextCrouch = (if toggleCrouchOn then toggledCrouch else ClientSettings.isActionDown("sneak")) or InventoryState.isTouchCrouching()
		if nextCrouch ~= isCrouching then
			isCrouching = nextCrouch
			if isCrouching then
				ctrlSprinting = false
				toggledSprint = false
				tapSprinting = false
			end
			refreshSprintFlag()
		end

		local fwd = ClientSettings.isActionDown("forward")
		local back = ClientSettings.isActionDown("back")
		local left = ClientSettings.isActionDown("left")
		local right = ClientSettings.isActionDown("right")
		fwdWasDown = fwd

		if ClientSettings.get("toggleSprint") ~= true then
			local holdSprintNow = ClientSettings.isActionDown("sprint")
			if holdSprintNow ~= ctrlSprinting or (isSprinting ~= (holdSprintNow and fwd and not isCrouching)) then
				ctrlSprinting = holdSprintNow
				refreshSprintFlag()
			end
		else
			local joyFwdNow = InventoryState.getTouchMoveVector().Y < -0.35
			local wantToggleSprint = toggledSprint and (fwd or joyFwdNow) and not isCrouching
			if wantToggleSprint ~= isSprinting then
				refreshSprintFlag()
			end
		end

		local vx = (if right then 1 else 0) - (if left then 1 else 0)
		local vz = (if back then 1 else 0) - (if fwd then 1 else 0)
		local joyVec = InventoryState.getTouchMoveVector()
		local hasJoy = joyVec.Magnitude > 0.05
		local joyForward = hasJoy and joyVec.Y < -0.35
		local autoSprint = ClientSettings.get("sprintOnJoystick") == true
			and ClientSettings.getTouchControlScheme() ~= "dpad_tap"
			and joyVec.Y <= (if sprintOnJoystick then -0.80 else -0.95)
		if joyForward ~= prevJoyForward or autoSprint ~= sprintOnJoystick then
			prevJoyForward = joyForward
			sprintOnJoystick = autoSprint
			refreshSprintFlag()
		end
		if vx ~= 0 or vz ~= 0 then
			player:Move(Vector3.new(vx, 0, vz).Unit, true)
			drivingManualMove = true
		elseif hasJoy then
			local moveVec = if joyVec.Magnitude > 1 then joyVec.Unit else joyVec
			player:Move(Vector3.new(moveVec.X, 0, moveVec.Y), true)
			drivingManualMove = true
		elseif drivingManualMove then
			player:Move(Vector3.zero, true)
			drivingManualMove = false
		end
		local jumpDown = ClientSettings.isActionDown("jump") or touchJumpHeld
		if jumpDown and not isFlying then
			humanoid.Jump = true
		elseif ClientSettings.get("autoJump") == true and not isFlying and not isCrouching and (vx ~= 0 or vz ~= 0 or hasJoy) then
			if humanoid.FloorMaterial ~= Enum.Material.Air and (os.clock() - lastAutoJumpAt) >= 0.45 then
				local moveDir = humanoid.MoveDirection
				local flat = Vector3.new(moveDir.X, 0, moveDir.Z)
				if flat.Magnitude > 0.2 then
					local root, footY = getSneakContext()
					if root then
						refreshFloorFilter()
						local horiz = flat.Unit
						local lowHit = workspace:Raycast(Vector3.new(root.Position.X, footY + 1.65, root.Position.Z), horiz * 2.25, floorParams)
						if lowHit and math.abs(lowHit.Normal.Y) < 0.4 then
							local highHit = workspace:Raycast(Vector3.new(root.Position.X, footY + 3.7, root.Position.Z), horiz * 2.35, floorParams)
							if not highHit then
								humanoid.Jump = true
								lastAutoJumpAt = os.clock()
							end
						end
					end
				end
			end
		end
	end

	local inWater = player:GetAttribute("InWater") == true
	local inLava = player:GetAttribute("InLava") == true
	if inWater ~= prevInWater or inLava ~= prevInLava then
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and player:GetAttribute("GameMode") == "Playing" then
			local footPos = root.Position - Vector3.new(0, 1.5, 0)
			if inWater and not prevInWater then
				McSound.playSplash(root)
				McSound.spawnSplashParticles(footPos, false)
			elseif inLava and not prevInLava then
				McSound.playSplash(root)
				McSound.spawnSplashParticles(footPos, true)
			end
		end
		prevInWater = inWater
		prevInLava = inLava
		updateMovementState()
	end
	if (inWater or inLava) and not isFlying and player:GetAttribute("GameMode") == "Playing" then
		local movingInFluid = humanoid.MoveDirection.Magnitude > 0.1
			or (not blocked and (ClientSettings.isActionDown("jump") or touchJumpHeld))
		if movingInFluid then
			local now = os.clock()
			if now >= nextSwimSfxAt then
				nextSwimSfxAt = now + (if inLava then 0.65 else 0.42)
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					McSound.playSwim(root)
				end
			end
		end
	end

	if isGliding then
		if not humanoid or humanoid.Health <= 0 or humanoid.FloorMaterial ~= Enum.Material.Air or player:GetAttribute("InWater") == true or player:GetAttribute("ElytraUsable") ~= true then
			setGliding(false)
		elseif glideVelocity then
			-- Exact LivingEntity.travel FallFlying aerodynamics (MC 1.21.1 LivingEntity.java:2144-2170)
			local studsPerBlockTick = McConstants.BLOCK_SIZE * 20
			local ticks = math.clamp(stepDt * 20, 0, 2)
			local look = camera.CFrame.LookVector
			local lookH = math.sqrt(look.X * look.X + look.Z * look.Z)
			local cosP = lookH -- cos(asin(look.Y)) for unit look vector
			local cosSq = cosP * cosP
			local vel = glideVelocityVec / studsPerBlockTick
			local velH = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)

			-- Gravity + lift: vel.y += 0.08 * (-1.0 + cos^2(pitch) * 0.75) per tick
			local vy = vel.Y + 0.08 * (-1.0 + cosSq * 0.75) * ticks
			local vx = vel.X
			local vz = vel.Z

			-- Downward velocity converts to forward speed & slight lift
			if vy < 0 and lookH > 0.0001 then
				local lift = vy * -0.1 * cosSq * ticks
				vx += (look.X * lift) / lookH
				vy += lift
				vz += (look.Z * lift) / lookH
			end

			-- Looking up (xRot < 0 => look.Y > 0) converts horizontal speed into climb lift
			if look.Y > 0 and lookH > 0.0001 then
				local climb = velH * look.Y * 0.04 * ticks
				vx -= (look.X * climb) / lookH
				vy += climb * 3.2
				vz -= (look.Z * climb) / lookH
			end

			-- Align horizontal velocity toward look direction (10% per tick)
			if lookH > 0.0001 then
				local steer = math.clamp(0.1 * ticks, 0, 1)
				vx += (look.X / lookH * velH - vx) * steer
				vz += (look.Z / lookH * velH - vz) * steer
			end

			-- Air drag: 0.99 horizontal, 0.98 vertical per tick
			local dragH = math.pow(0.99, ticks)
			local dragV = math.pow(0.98, ticks)
			vx *= dragH
			vy *= dragV
			vz *= dragH

			glideVelocityVec = Vector3.new(vx * studsPerBlockTick, math.clamp(vy * studsPerBlockTick, -96, 64), vz * studsPerBlockTick)
			if glideVelocityVec.Magnitude > 110 then
				glideVelocityVec = glideVelocityVec.Unit * 110
			end
			glideVelocity.VectorVelocity = glideVelocityVec
		end
	end

	if not isFlying then return end
	if not AdminConfig.isCreative(player) then
		setFlying(false)
		return
	end
	if flyVelocity then
		local speed = if isSprinting then 38 else 24
		local dir = humanoid.MoveDirection
		local vy = 0
		if not InventoryState.isMenuOpen() and not ClientSettings.isCapturingBind() then
			if ClientSettings.isActionDown("jump") or touchJumpHeld then
				vy = 22
			elseif (if ClientSettings.get("toggleCrouch") == true then toggledCrouch else ClientSettings.isActionDown("sneak")) or isCrouching then
				vy = -22
			end
		end
		flyVelocity.VectorVelocity = Vector3.new(dir.X * speed, vy, dir.Z * speed)
	end
end)

local worldBedParams = RaycastParams.new()
local prevAirVelY = 0

RunService.PreSimulation:Connect(function(dt)
	local root, footY = getSneakContext()
	if not root then
		lastSafePos = nil
		prevAirVelY = 0
		return
	end
	local inWater = player:GetAttribute("InWater") == true
	local inLava = player:GetAttribute("InLava") == true
	if (inWater or inLava) and player:GetAttribute("GameMode") == "Playing" then
		lastSafePos = nil
		local menuBlocked = ClientSettings.isCapturingBind() or InventoryState.isMenuOpen() or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil
		local spaceHeld = not menuBlocked and (ClientSettings.isActionDown("jump") or touchJumpHeld)
		local crouchHeld = not menuBlocked and ((if ClientSettings.get("toggleCrouch") == true then toggledCrouch else ClientSettings.isActionDown("sneak")) or isCrouching)
		local vel = root.AssemblyLinearVelocity
		local onFloor = humanoid.FloorMaterial ~= Enum.Material.Air

		local vy = vel.Y
		if spaceHeld then
			local nearSurface = player:GetAttribute("EyeInWater") ~= true and humanoid.MoveDirection.Magnitude > 0.1
			vy = if inLava then 11 else (if nearSurface then 18.5 else 14)
		elseif not onFloor then
			if crouchHeld then
				vy = math.clamp(vel.Y - 12 * dt, -14, 4)
			else
				local sinkCap = if inLava then -3.0 else -4.2
				local damped = vel.Y * (1 - math.clamp(dt * (if inLava then 9 else 6), 0, 0.75))
				vy = math.max(damped, sinkCap)
			end
		end

		local flowX = tonumber(player:GetAttribute("FluidFlowX")) or 0
		local flowZ = tonumber(player:GetAttribute("FluidFlowZ")) or 0
		local vx = vel.X
		local vz = vel.Z
		if math.abs(flowX) > 0.01 or math.abs(flowZ) > 0.01 then
			local flowAccel = if inLava then 12 else 28
			local step = math.clamp(dt, 1 / 120, 0.05)
			vx += flowX * flowAccel * step
			vz += flowZ * flowAccel * step
			local flowSpeed = math.sqrt(vx * vx + vz * vz)
			local cap = MovementConstants.WALK_SPEED * (if inLava then 0.6 else 1.15)
			if flowSpeed > cap then
				local s = cap / flowSpeed
				vx *= s
				vz *= s
			end
		end

		root.AssemblyLinearVelocity = Vector3.new(vx, vy, vz)
		return
	end

	local state = humanoid:GetState()
	local vel = root.AssemblyLinearVelocity
	local floorOn = humanoid.FloorMaterial ~= Enum.Material.Air
	if floorOn then
		if prevAirVelY < -8.0 and not isCrouching then
			local worldFolder = workspace:FindFirstChild("World")
			if worldFolder then
				worldBedParams.FilterType = Enum.RaycastFilterType.Include
				worldBedParams.FilterDescendantsInstances = { worldFolder }
				local rayDist = root.Size.Y * 0.5 + humanoid.HipHeight + 1.0
				local hit = workspace:Raycast(root.Position, Vector3.new(0, -rayDist, 0), worldBedParams)
				if hit and hit.Instance and BlockData.isBed(tonumber(hit.Instance:GetAttribute("BlockId")) or 0) then
					local bounceVy = math.min(-prevAirVelY * 0.66, 70)
					prevAirVelY = 0
					lastSafePos = nil
					humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
					root.AssemblyLinearVelocity = Vector3.new(vel.X, bounceVy, vel.Z)
					return
				end
			end
		end
		prevAirVelY = 0
	else
		prevAirVelY = math.min(prevAirVelY, vel.Y)
	end
	if (tonumber(player:GetAttribute("Effect_slow_falling")) or 0) > workspace:GetServerTimeNow() and vel.Y < -6 then
		root.AssemblyLinearVelocity = Vector3.new(vel.X, -6, vel.Z)
		vel = root.AssemblyLinearVelocity
	end
	local isJumpAscent = state == Enum.HumanoidStateType.Jumping
		or humanoid.Jump
		or (state == Enum.HumanoidStateType.Freefall and vel.Y > 8.0)
	if isJumpAscent then
		lastSafePos = nil
		return
	end

	local pos = root.Position
	local curFloorY = getSupportFloorY(pos.X, pos.Z, footY)
	local curSupported = curFloorY ~= nil
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air and state ~= Enum.HumanoidStateType.Freefall
	if curFloorY and (grounded or (curFloorY >= footY - 0.5 and vel.Y >= -4.0)) then
		lastSafePos = pos
	end

	if not isCrouching or not lastSafePos or math.abs(pos.Y - lastSafePos.Y) > 2.6 then
		return
	end

	local fx = if curSupported then pos.X else lastSafePos.X
	local fz = if curSupported then pos.Z else lastSafePos.Z
	local horizon = math.clamp(dt, 1 / 120, 0.05)
	local moveDir = humanoid.MoveDirection
	local cmdX = moveDir.X * MovementConstants.CROUCH_SPEED
	local cmdZ = moveDir.Z * MovementConstants.CROUCH_SPEED
	local vx = if math.abs(vel.X) > math.abs(cmdX) then vel.X else cmdX
	local vz = if math.abs(vel.Z) > math.abs(cmdZ) then vel.Z else cmdZ

	local rx, rz, bx, bz = clampSneakStep(fx, fz, pos.X + vx * horizon, pos.Z + vz * horizon, footY)
	if bx or bz or not curSupported then
		local newVx = if bx then math.clamp((rx - pos.X) / horizon, -MovementConstants.CROUCH_SPEED, MovementConstants.CROUCH_SPEED) else vel.X
		local newVz = if bz then math.clamp((rz - pos.Z) / horizon, -MovementConstants.CROUCH_SPEED, MovementConstants.CROUCH_SPEED) else vel.Z
		if bx and math.abs(rx - pos.X) < 0.03 then
			newVx = 0
		end
		if bz and math.abs(rz - pos.Z) < 0.03 then
			newVz = 0
		end
		if not curSupported then
			root.CFrame = root.CFrame.Rotation + Vector3.new(rx, pos.Y, rz)
		end
		root.AssemblyLinearVelocity = Vector3.new(newVx, vel.Y, newVz)
	end
end)

RunService.PostSimulation:Connect(function()
	if not isCrouching then return end
	local root, footY = getSneakContext()
	if not root or not lastSafePos then return end
	local state = humanoid:GetState()
	local vel = root.AssemblyLinearVelocity
	if
		state == Enum.HumanoidStateType.Jumping
		or humanoid.Jump
		or (state == Enum.HumanoidStateType.Freefall and vel.Y > 8.0)
		or math.abs(root.Position.Y - lastSafePos.Y) > 2.6
	then
		return
	end
	local pos = root.Position
	if not isSupportedAt(pos.X, pos.Z, footY) then
		local rx, rz, bx, bz = clampSneakStep(lastSafePos.X, lastSafePos.Z, pos.X, pos.Z, footY)
		local safeY = if pos.Y < lastSafePos.Y - 0.15 then lastSafePos.Y else pos.Y
		root.CFrame = root.CFrame.Rotation + Vector3.new(rx, safeY, rz)
		root.AssemblyLinearVelocity = Vector3.new(if bx then 0 else vel.X, math.max(0, vel.Y), if bz then 0 else vel.Z)
	end
end)

local function resetInputLatches()
	ctrlSprinting = false
	toggledSprint = false
	tapSprinting = false
	touchSprinting = false
	fwdWasDown = false
	isSprinting = false
	if ClientSettings.get("toggleCrouch") ~= true then
		isCrouching = false
	end
	InventoryState.setTouchSprint(false)
	InventoryState.setTouchCrouch(false)
	clearManualMovement()
	updateMovementState()
end

UserInputService.WindowFocusReleased:Connect(resetInputLatches)
GuiService.MenuOpened:Connect(resetInputLatches)

InventoryState.OnMenuStateChanged:Connect(function(open: boolean)
	if open then
		fwdWasDown = false
		clearManualMovement()
	end
end)

InventoryState.OnTouchCrouchChanged:Connect(function(active: boolean)
	isCrouching = active == true
	if isCrouching then
		ctrlSprinting = false
		tapSprinting = false
		touchSprinting = false
		InventoryState.setTouchSprint(false)
	end
	refreshSprintFlag()
end)

InventoryState.OnTouchSprintChanged:Connect(function(active: boolean)
	touchSprinting = active == true
	if touchSprinting and isCrouching then
		isCrouching = false
		InventoryState.setTouchCrouch(false)
	end
	refreshSprintFlag()
end)

InventoryState.OnTouchJumpChanged:Connect(function(active: boolean)
	touchJumpHeld = active == true
	if touchJumpHeld then
		if
			InventoryState.isMenuOpen()
			or GuiService.MenuIsOpen
			or UserInputService:GetFocusedTextBox() ~= nil
			or player:GetAttribute("IsSleeping") == true
		then
			touchJumpHeld = false
			InventoryState.setTouchJumpActive(false)
			return
		end
		if AdminConfig.isCreative(player) then
			local now = os.clock()
			if now - lastSpaceTime <= 0.3 then
				lastSpaceTime = 0
				setFlying(not isFlying)
				return
			else
				lastSpaceTime = now
			end
		end
		if humanoid and humanoid.Health > 0 and not isFlying then
			if not isGliding and humanoid.FloorMaterial == Enum.Material.Air and player:GetAttribute("InWater") ~= true and player:GetAttribute("ElytraUsable") == true and root and root.AssemblyLinearVelocity.Y < 0 then
				setGliding(true)
			else
				humanoid.Jump = true
			end
		end
	end
end)

player.CharacterAdded:Connect(function(newChar)
	character = newChar
	humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.AutoJumpEnabled = ClientSettings.get("autoJump") == true
	baseJumpPower = humanoid.JumpPower
	baseJumpHeight = humanoid.JumpHeight
	bindHumanoidJump(humanoid)
	ctrlSprinting = false
	toggledSprint = false
	tapSprinting = false
	touchSprinting = false
	fwdWasDown = false
	isSprinting = false
	toggledCrouch = false
	isCrouching = false
	InventoryState.setTouchSprint(false)
	InventoryState.setTouchCrouch(false)
	prevInWater = false
	prevInLava = false
	hurtTiltStart = 0
	nextSwimSfxAt = 0
	lastSentSprint = nil
	clearManualMovement()
	lastSafePos = nil
	floorParams.FilterDescendantsInstances = {}
	excludedDrops = nil
	excludedMobs = nil
	setFlying(false)
	applyCameraPerspective()
	updateMovementState()
end)

if not ResponsiveUI.isTouchPrimary() then
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = false
end
