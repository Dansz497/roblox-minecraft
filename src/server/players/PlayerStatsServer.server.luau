--!strict
-- Server-authoritative player stats loop: FoodData.tick, oxygen, fall damage, death/respawn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local PlayerStats = require(script.Parent.Parent.players.PlayerStats)
local Remotes = require(script.Parent.Parent.network.Remotes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)
local WorldApi = require(script.Parent.Parent.world.WorldApi)

local MAX_AIR = 300
local BSIZE = McConstants.BLOCK_SIZE
local SPRINT_SPEED = 20

Players.CharacterAutoLoads = false

local lastPos: { [Player]: Vector3 } = {}
local lastTickAt: { [Player]: number } = {}
local foodTimer: { [Player]: number } = {}
local peakAirY: { [Player]: number } = {}
local sprintState: { [Player]: boolean } = {}
local lastJumpAt: { [Player]: number } = {}
local fireTicks: { [Player]: number } = {}
local lavaTickCount: { [Player]: number } = {}
local glideAccum: { [Player]: number } = {}
local lastGlideHSpeed: { [Player]: number } = {}
local lastWallCrashAt: { [Player]: number } = {}
local fireworkUntil: { [Player]: number } = {}

local AchievementsService = require(script.Parent.Parent.systems.AchievementsService)

local function num(player: Player, name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local KeepInventoryService = require(script.Parent.Parent.systems.KeepInventoryService)
local TradeService = require(script.Parent.Parent.systems.TradeService)

local function initAttributes(player: Player)
	player:SetAttribute("Food", 20)
	player:SetAttribute("Saturation", 5)
	player:SetAttribute("Exhaustion", 0)
	player:SetAttribute("Air", MAX_AIR)
	player:SetAttribute("Armor", 0)
	player:SetAttribute("Toughness", 0)
	player:SetAttribute("Absorption", 0)
	local forceReset = player:GetAttribute("ResetStatsOnNextSpawn") == true
	if forceReset then
		player:SetAttribute("ResetStatsOnNextSpawn", nil)
	end
	if forceReset or player:GetAttribute("XpLevel") == nil then
		player:SetAttribute("XpLevel", 0)
		player:SetAttribute("XpProgress", 0)
		player:SetAttribute("Score", 0)
	end
	player:SetAttribute("EyeInWater", false)
	player:SetAttribute("InWater", false)
	player:SetAttribute("InLava", false)
	player:SetAttribute("OnFire", false)
	player:SetAttribute("FluidFlowX", 0)
	player:SetAttribute("FluidFlowZ", 0)
	player:SetAttribute("Sprinting", false)
	player:SetAttribute("IsCrouching", false)
	player:SetAttribute("IsFlying", false)
	player:SetAttribute("IsMining", false)
	player:SetAttribute("UseAction", "")
	player:SetAttribute("HeldPose", "")
	player:SetAttribute("LookPitch", 0)
	player:SetAttribute("LastSwingTime", 0)
end

local function recordJumpExhaustion(player: Player)
	if AdminConfig.isVerifiedCreative(player) then
		return
	end
	local now = os.clock()
	if now - (lastJumpAt[player] or 0) < 0.25 then
		return
	end
	lastJumpAt[player] = now
	local amount = if sprintState[player] then McConstants.EXHAUSTION_SPRINT_JUMP else McConstants.EXHAUSTION_JUMP
	PlayerStats.addExhaustion(player, amount)
end

local function onCharacter(player: Player, character: Model)
	initAttributes(player)
	ServerInventory.sync(player)
	player:SetAttribute("SpawnShieldUntil", os.clock() + 3.0)
	foodTimer[player] = 0
	peakAirY[player] = nil
	lastPos[player] = nil
	lastTickAt[player] = nil
	sprintState[player] = false
	lastJumpAt[player] = 0
	fireTicks[player] = 0
	lavaTickCount[player] = 0

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.MaxHealth = 20
	humanoid.Health = 20
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 3.9 -- ~1.3 MC blocks (exact 1.25b + step headroom)

	humanoid.StateChanged:Connect(function(_, newState)
		if newState == Enum.HumanoidStateType.Jumping and player:GetAttribute("GameMode") == "Playing" then
			recordJumpExhaustion(player)
		end
	end)

	local regen = character:WaitForChild("Health", 2)
	if regen then
		regen:Destroy()
	end

	-- Snap safely onto player bed respawn or active Skyblock world spawn surface
	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local activeWorldId = player:GetAttribute("ActiveWorldId")
	if root and type(activeWorldId) == "string" and activeWorldId ~= "" and WorldApi.getLoadedWorld(activeWorldId) then
		local bedRespawnStud = WorldApi.getPlayerRespawnStud(player, activeWorldId)
		if bedRespawnStud then
			root.CFrame = CFrame.new(bedRespawnStud)
		else
			local spawnStud = WorldApi.getWorldSpawnStud(activeWorldId)
			local bx, _, bz = McConstants.studToBlock(spawnStud.X, spawnStud.Y, spawnStud.Z)
			WorldApi.ensureChunk(math.floor(bx / 16), math.floor(bz / 16))
			local topY = WorldApi.getHighestSolidY(bx, bz)
			local targetY = if topY > 0 then ((topY + 1) * BSIZE + 3.5) else (spawnStud.Y + 3.5)
			root.CFrame = CFrame.new(spawnStud.X, targetY, spawnStud.Z)
		end
	end

	humanoid.Died:Connect(function()
		local r = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not character:GetAttribute("LastDeathTime") then
			local nowDeath = workspace:GetServerTimeNow()
			player:SetAttribute("LastDeathTime", nowDeath)
			character:SetAttribute("LastDeathTime", nowDeath)
		end
		local keepInv = KeepInventoryService.shouldKeepOnDeath(player)
		local lastAttackerId = tonumber(player:GetAttribute("LastAttackerUserId")) or 0
		local lastAttackTime = tonumber(player:GetAttribute("LastAttackTime")) or -1000
		local killerPlayer = if lastAttackerId > 0 and (os.clock() - lastAttackTime) <= 12
			then Players:GetPlayerByUserId(lastAttackerId)
			else nil

		if keepInv then
			ServerInventory.returnCraftingToInventory(player)
		else
			local xpLevel = math.max(0, math.floor(tonumber(player:GetAttribute("XpLevel")) or 0))
			if r and xpLevel > 0 then
				ServerInventory.spawnXpOrb(r.Position, math.min(xpLevel * 7, 100))
			end
			ServerInventory.dropAllOnDeath(player, if r then r.Position else nil)
			player:SetAttribute("Score", 0)
			player:SetAttribute("ResetStatsOnNextSpawn", true)
		end
		-- Always reset XP on death as trade-off for hunger bar refilling on respawn
		player:SetAttribute("XpLevel", 0)
		player:SetAttribute("XpProgress", 0)

		KeepInventoryService.onPlayerDied(player, killerPlayer)
		TradeService.cancelForPlayer(player, "Trade dibatalkan karena pemain mati.")
	end)
end

local function hookPlayer(player: Player)
	player:SetAttribute("IsAdmin", AdminConfig.isAdminUserId(player.UserId))
	if player:GetAttribute("CreativeMode") == nil then
		player:SetAttribute("CreativeMode", false)
	end
	if not player:GetAttribute("GameMode") then
		player:SetAttribute("GameMode", "Menu")
	end
	player.CharacterAdded:Connect(function(c)
		player:SetAttribute("LastHurtTime", nil)
		player:SetAttribute("LastHurtCause", nil)
		player:SetAttribute("LastDeathTime", nil)
		onCharacter(player, c)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	elseif player:GetAttribute("GameMode") == "Playing" then
		task.defer(function()
			if player.Parent and not player.Character and player:GetAttribute("GameMode") == "Playing" then
				player:LoadCharacter()
			end
		end)
	end
end

Players.PlayerAdded:Connect(hookPlayer)
for _, player in Players:GetPlayers() do
	hookPlayer(player)
end

Remotes.RespawnRequest.OnServerEvent:Connect(function(player: Player)
	if player:GetAttribute("GameMode") ~= "Playing" then
		return
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not player.Character or not hum or hum.Health <= 0 then
		player:LoadCharacter()
	end
end)

local VALID_USE_ACTIONS: { [string]: boolean } = {
	[""] = true,
	Eat = true,
	Drink = true,
	Bow = true,
	Trident = true,
	Block = true,
}

local VALID_HELD_POSES: { [string]: boolean } = {
	[""] = true,
	Item = true,
	TwoHand = true,
	Bow = true,
	Trident = true,
}

local lastSwingSentAt: { [Player]: number } = {}
local lastPitchSentAt: { [Player]: number } = {}

local function setReplicatedMoveAttr(player: Player, name: string, value: any)
	player:SetAttribute(name, value)
	if player.Character then
		player.Character:SetAttribute(name, value)
	end
end

Remotes.PlayerMoveState.OnServerEvent:Connect(function(player: Player, kind: any, value: any)
	if player:GetAttribute("GameMode") ~= "Playing" then
		return
	end
	if kind == "Sprint" and type(value) == "boolean" then
		sprintState[player] = value
		setReplicatedMoveAttr(player, "Sprinting", value)
	elseif kind == "Crouch" and type(value) == "boolean" then
		setReplicatedMoveAttr(player, "IsCrouching", value)
	elseif kind == "Fly" and type(value) == "boolean" then
		local flying = if value and AdminConfig.isVerifiedCreative(player) then true else false
		setReplicatedMoveAttr(player, "IsFlying", flying)
	elseif kind == "Glide" and type(value) == "boolean" then
		local usable = player:GetAttribute("ElytraUsable") == true
		local gliding = value and usable
		setReplicatedMoveAttr(player, "IsGliding", gliding)
		if gliding then
			glideAccum[player] = 0
			AchievementsService.recordProgress(player, "elytra_flight", 1)
		end
	elseif kind == "Mining" and type(value) == "boolean" then
		setReplicatedMoveAttr(player, "IsMining", value)
	elseif kind == "Swing" then
		local now = os.clock()
		if now - (lastSwingSentAt[player] or 0) >= 0.14 then
			lastSwingSentAt[player] = now
			setReplicatedMoveAttr(player, "LastSwingTime", workspace:GetServerTimeNow())
		end
	elseif kind == "UseAction" and type(value) == "string" and VALID_USE_ACTIONS[value] then
		setReplicatedMoveAttr(player, "UseAction", value)
	elseif kind == "HeldPose" and type(value) == "string" and VALID_HELD_POSES[value] then
		setReplicatedMoveAttr(player, "HeldPose", value)
	elseif kind == "Pitch" and type(value) == "number" and math.isfinite(value) then
		local now = os.clock()
		if now - (lastPitchSentAt[player] or 0) >= 0.08 then
			lastPitchSentAt[player] = now
			local clamped = math.clamp(math.round(value * 100) / 100, -1.55, 1.55)
			setReplicatedMoveAttr(player, "LookPitch", clamped)
		end
	elseif kind == "Jump" and value == true then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not root or humanoid.Health <= 0 then
			return
		end
		if humanoid.FloorMaterial ~= Enum.Material.Air
			or humanoid:GetState() == Enum.HumanoidStateType.Jumping
			or root.AssemblyLinearVelocity.Y > -4 then
			recordJumpExhaustion(player)
		end
	end
end)

local function sampleFluidState(rootPos: Vector3, headPos: Vector3): (boolean, boolean, boolean, boolean, Vector3)
	local feetPos = rootPos - Vector3.new(0, 1.5, 0)
	local inWBody = WorldApi.isWaterAtWorldPos(rootPos) or WorldApi.isWaterAtWorldPos(feetPos)
	local inWHead = WorldApi.isWaterAtWorldPos(headPos)
	local inW = inWBody or inWHead
	local inL = WorldApi.isLavaAtWorldPos(rootPos)
		or WorldApi.isLavaAtWorldPos(feetPos)
		or WorldApi.isLavaAtWorldPos(headPos)
	local flow = Vector3.zero
	if inW or inL then
		flow = WorldApi.getFluidFlowAtWorldPos(rootPos)
		if flow.Magnitude < 1e-4 then
			flow = WorldApi.getFluidFlowAtWorldPos(feetPos)
		end
	end
	return inWBody, inWHead, inW, inL, flow
end

local function syncFluidAndBurnAttributes(
	player: Player,
	character: Model,
	eyeW: boolean,
	inW: boolean,
	inL: boolean,
	burning: boolean,
	flow: Vector3
)
	player:SetAttribute("EyeInWater", eyeW)
	player:SetAttribute("InWater", inW)
	player:SetAttribute("InLava", inL)
	player:SetAttribute("OnFire", burning)
	player:SetAttribute("FluidFlowX", flow.X)
	player:SetAttribute("FluidFlowZ", flow.Z)
	character:SetAttribute("InWater", inW)
	character:SetAttribute("InLava", inL)
	character:SetAttribute("OnFire", burning)
	local lht = player:GetAttribute("LastHurtTime")
	if lht ~= nil then
		character:SetAttribute("LastHurtTime", lht)
	end
end

local function tickPlayer(player: Player)
	if player:GetAttribute("GameMode") ~= "Playing" then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not (humanoid and root and head) or humanoid.Health <= 0 then return end

	local now = os.clock()
	local prevAt = lastTickAt[player]
	lastTickAt[player] = now
	local elapsed = if prevAt then math.clamp(now - prevAt, McConstants.TICK_DURATION * 0.5, 0.25) else McConstants.TICK_DURATION

	local inWaterFoot, inWaterHead, inWaterAny, inLava, fluidFlow = sampleFluidState(root.Position, head.Position)
	local feetBX, feetBY, feetBZ = McConstants.studToBlock(root.Position.X, root.Position.Y - 1.5, root.Position.Z)
	local bodyBX, bodyBY, bodyBZ = McConstants.studToBlock(root.Position.X, root.Position.Y, root.Position.Z)
	local footId = WorldApi.getBlock(feetBX, feetBY, feetBZ)
	local bodyId = WorldApi.getBlock(bodyBX, bodyBY, bodyBZ)
	local inSoulFire = not inWaterAny and (footId == BlockData.SOUL_FIRE or bodyId == BlockData.SOUL_FIRE)
	local inFireBlock = inSoulFire or (not inWaterAny and (footId == BlockData.FIRE or bodyId == BlockData.FIRE))
	local inCampfire = not inWaterAny and (
		((footId == BlockData.CAMPFIRE or footId == BlockData.SOUL_CAMPFIRE) and WorldApi.isBlockLit(feetBX, feetBY, feetBZ, footId))
		or ((bodyId == BlockData.CAMPFIRE or bodyId == BlockData.SOUL_CAMPFIRE) and WorldApi.isBlockLit(bodyBX, bodyBY, bodyBZ, bodyId))
	)
	local inSoulCampfire = not inWaterAny and (
		(footId == BlockData.SOUL_CAMPFIRE and WorldApi.isBlockLit(feetBX, feetBY, feetBZ, footId))
		or (bodyId == BlockData.SOUL_CAMPFIRE and WorldApi.isBlockLit(bodyBX, bodyBY, bodyBZ, bodyId))
	)
	if inFireBlock then
		fireTicks[player] = math.max(fireTicks[player] or 0, 160)
	end

	if AdminConfig.isVerifiedCreative(player) then
		humanoid.Health = humanoid.MaxHealth
		player:SetAttribute("Food", 20)
		player:SetAttribute("Saturation", McConstants.START_SATURATION)
		player:SetAttribute("Exhaustion", 0)
		player:SetAttribute("Air", MAX_AIR)
		syncFluidAndBurnAttributes(player, character, inWaterHead, inWaterAny, inLava, false, fluidFlow)
		fireTicks[player] = 0
		lavaTickCount[player] = 0
		peakAirY[player] = nil
		lastPos[player] = root.Position * Vector3.new(1, 0, 1)
		return
	end
	if root.Position.Y < -18 then
		PlayerStats.applyDamage(player, 4, true, nil, "generic")
		return
	end

	-- Movement exhaustion (ServerPlayer.checkMovementStatistics)
	local pos = root.Position * Vector3.new(1, 0, 1)
	local prev = lastPos[player]
	lastPos[player] = pos
	local moveExhaustion = 0
	if prev then
		local dist = (pos - prev).Magnitude
		if dist > 0.01 and dist < BSIZE * 2 then
			local horizSpeed = dist / elapsed
			local sprinting = sprintState[player] == true or horizSpeed > SPRINT_SPEED
			if inWaterAny then
				moveExhaustion += McConstants.EXHAUSTION_SWIM * dist / BSIZE
			elseif sprinting then
				moveExhaustion += McConstants.EXHAUSTION_SPRINT * dist / BSIZE
			end
		end
	end

	-- Lava contact & burn ticks (Entity.lavaHurt + Entity.baseTick)
	local serverNow = workspace:GetServerTimeNow()
	local hasFireRes = (tonumber(player:GetAttribute("Effect_fire_resistance")) or 0) > serverNow
	if player:GetAttribute("ExtinguishFire") == true then
		fireTicks[player] = 0
		player:SetAttribute("ExtinguishFire", nil)
	end
	if inWaterAny or footId == 1312 then
		fireTicks[player] = 0
		lavaTickCount[player] = 0
	elseif inLava then
		fireTicks[player] = 300
		local lc = lavaTickCount[player] or 0
		if lc % 10 == 0 and not hasFireRes then
			PlayerStats.applyDamage(player, 4, true, nil, "fire")
		end
		lavaTickCount[player] = lc + 1
	else
		lavaTickCount[player] = 0
		local ft = fireTicks[player] or 0
		if ft > 0 then
			ft -= 1
			fireTicks[player] = ft
			if ft % 20 == 0 and not hasFireRes then
				PlayerStats.applyDamage(player, if inSoulFire then 2 else 1, true, nil, "fire")
			end
		elseif inCampfire and not hasFireRes then
			local cc = (lavaTickCount[player] or 0)
			if cc % 10 == 0 then
				PlayerStats.applyDamage(player, if inSoulCampfire then 2 else 1, true, nil, "fire")
			end
			lavaTickCount[player] = cc + 1
		end
	end

	-- Elytra FallFlying durability drain (1/sec), kinetic wall crash (LivingEntity.travel FLY_INTO_WALL) & Portal travel check
	if player:GetAttribute("IsGliding") == true then
		if player:GetAttribute("ElytraUsable") ~= true or humanoid.FloorMaterial ~= Enum.Material.Air or inWaterAny then
			setReplicatedMoveAttr(player, "IsGliding", false)
			lastGlideHSpeed[player] = nil
		else
			local ga = (glideAccum[player] or 0) + elapsed
			if ga >= 1.0 then
				ga -= 1.0
				if not AdminConfig.isVerifiedCreative(player) then
					ServerInventory.damageTool(player, 38, 1)
				end
			end
			glideAccum[player] = ga
			peakAirY[player] = nil

			local vel = root.AssemblyLinearVelocity
			local curHStuds = Vector3.new(vel.X, 0, vel.Z).Magnitude
			local prevHStuds = lastGlideHSpeed[player]
			if prevHStuds and prevHStuds > curHStuds and not AdminConfig.isVerifiedCreative(player) then
				local deltaBlocksPerTick = (prevHStuds - curHStuds) / (BSIZE * 20)
				local crashDmg = deltaBlocksPerTick * 10.0 - 3.0
				if crashDmg > 0 then
					local nowWall = os.clock()
					if nowWall - (lastWallCrashAt[player] or 0) >= 0.45 then
						local lookH = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
						local dirH = if lookH.Magnitude > 0.01 then lookH.Unit else Vector3.new(0, 0, -1)
						local hitWall = false
						local worldFolder = workspace:FindFirstChild("World")
						if worldFolder then
							local rp = RaycastParams.new()
							rp.FilterType = Enum.RaycastFilterType.Include
							rp.FilterDescendantsInstances = { worldFolder }
							local hit = workspace:Raycast(root.Position, dirH * (BSIZE * 0.75), rp)
							if hit and math.abs(hit.Normal.Y) < 0.5 then
								hitWall = true
							end
						end
						if hitWall then
							lastWallCrashAt[player] = nowWall
							PlayerStats.applyDamage(player, crashDmg, false, nil, "fly_into_wall")
						end
					end
				end
			end
			lastGlideHSpeed[player] = curHStuds
		end
	else
		lastGlideHSpeed[player] = nil
	end
	WorldApi.stepPlayerPortalCheck(player, footId, bodyId, bodyBX, bodyBY, bodyBZ)

	-- Fall damage check (LivingEntity.causeFallDamage)
	if player:GetAttribute("ClearFallPeak") == true then
		peakAirY[player] = nil
		player:SetAttribute("ClearFallPeak", nil)
	end
	local capFallY = tonumber(player:GetAttribute("CapFallPeakY"))
	if capFallY then
		player:SetAttribute("CapFallPeakY", nil)
		peakAirY[player] = capFallY
	end
	local hasSlowFalling = (tonumber(player:GetAttribute("Effect_slow_falling")) or 0) > serverNow
	if inWaterFoot or inLava or hasSlowFalling or player:GetAttribute("IsGliding") == true then
		peakAirY[player] = nil
	elseif humanoid.FloorMaterial == Enum.Material.Air then
		local curPeak = peakAirY[player]
		if not curPeak or root.Position.Y > curPeak then
			peakAirY[player] = root.Position.Y
		end
	else
		local peak = peakAirY[player]
		peakAirY[player] = nil
		if peak then
			local fallBlocks = (peak - root.Position.Y) / BSIZE
			if WorldApi.isPosOnBed(root.Position) then
				fallBlocks *= 0.5
			end
			local safeFall = McConstants.SAFE_FALL_DISTANCE
			if character:GetAttribute("Effect_leaping") == true then
				local jumpAmp = math.max(0, tonumber(character:GetAttribute("Effect_leaping_amp")) or 0)
				safeFall += (jumpAmp + 1)
			end
			if fallBlocks > safeFall then
				local fallDmg = math.ceil(fallBlocks - safeFall)
				if fallDmg > 0 then
					local fallCause = if fallDmg > 4 then "fall_big" else "fall_small"
					PlayerStats.applyDamage(player, fallDmg, false, nil, fallCause)
				end
			end
		end
	end

	-- FoodData.tick (NORMAL difficulty)
	local exhaustion = num(player, "Exhaustion") + moveExhaustion
	local food = num(player, "Food")
	local sat = num(player, "Saturation")
	local timer = foodTimer[player] or 0
	if exhaustion > McConstants.EXHAUSTION_DROP then
		exhaustion -= McConstants.EXHAUSTION_DROP
		if sat > 0 then
			sat = math.max(sat - 1, 0)
		else
			food = math.max(food - 1, 0)
		end
	end

	local hurt = humanoid.Health < humanoid.MaxHealth
	if sat > 0 and hurt and food >= 20 then
		timer += 1
		if timer >= 10 then
			local amount = math.min(sat, McConstants.EXHAUSTION_HEAL)
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + amount / McConstants.EXHAUSTION_HEAL)
			exhaustion += amount
			timer = 0
		end
	elseif food >= McConstants.HEAL_FOOD_MIN and hurt then
		timer += 1
		if timer >= 80 then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + 1)
			exhaustion += McConstants.EXHAUSTION_HEAL
			timer = 0
		end
	elseif food <= 0 then
		timer += 1
		if timer >= 80 then
			if humanoid.Health > 1 then
				PlayerStats.applyDamage(player, 1, true, nil, "generic")
			end
			timer = 0
		end
	else
		timer = 0
	end

	-- Air / drowning
	local air = num(player, "Air")
	if inWaterHead then
		air -= 1
		if air <= -20 then
			air = 0
			exhaustion += McConstants.EXHAUSTION_DAMAGE
			PlayerStats.applyDamage(player, 2, false, nil, "drown")
		end
	else
		air = math.min(air + 4, MAX_AIR)
	end

	player:SetAttribute("Exhaustion", math.min(exhaustion, 40))
	player:SetAttribute("Food", food)
	player:SetAttribute("Saturation", math.min(sat, food))
	foodTimer[player] = timer
	player:SetAttribute("Air", air)
	local burning = (fireTicks[player] or 0) > 0
	syncFluidAndBurnAttributes(player, character, inWaterHead, inWaterAny, inLava, burning, fluidFlow)
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	while acc >= McConstants.TICK_DURATION do
		acc -= McConstants.TICK_DURATION
		for _, player in Players:GetPlayers() do
			tickPlayer(player)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastPos[player] = nil
	lastTickAt[player] = nil
	foodTimer[player] = nil
	peakAirY[player] = nil
	sprintState[player] = nil
	lastJumpAt[player] = nil
	fireTicks[player] = nil
	lavaTickCount[player] = nil
	glideAccum[player] = nil
	lastGlideHSpeed[player] = nil
	lastWallCrashAt[player] = nil
	fireworkUntil[player] = nil
	lastSwingSentAt[player] = nil
	lastPitchSentAt[player] = nil
end)
