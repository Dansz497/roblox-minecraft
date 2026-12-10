--!strict
-- Procedural Minecraft 1.21.1 character animations (HumanoidModel / PlayerRenderer / LivingEntityRenderer)
-- for R15 and R6 rigs, with zero-latency local prediction, multiplayer attribute sync, and an emote hook slot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local InventoryState = require(script.Parent.Parent.state.InventoryState)

local HURT_DURATION = 0.42
local SWING_DURATION = 0.28
local DEATH_DURATION = 0.65
local MAX_AIR = 300

export type AnimInputState = {
	dt: number,
	now: number,
	horzSpeed: number,
	vertSpeed: number,
	forwardVel: number,
	strafeVel: number,
	airborne: boolean,
	jumping: boolean,
	dead: boolean,
	inWater: boolean,
	eyeInWater: boolean,
	inLava: boolean,
	air: number,
	crouching: boolean,
	sprinting: boolean,
	flying: boolean,
	gliding: boolean,
	sleeping: boolean,
	drownHurt: boolean,
	lookPitch: number,
	useAction: string,
	useProgress: number,
	heldPose: string,
	offhandPose: string?,
	hurtPulse: number,
	hurtLocalYaw: number,
	swingProg: number,
	deathAge: number,
	activeEmote: string?,
	emoteElapsed: number,
}

export type AnimMemory = {
	walkDist: number,
	moveAmp: number,
	swimPhase: number,
	swimAmount: number,
	treadAmount: number,
	drownBlend: number,
	crouchBlend: number,
	sprintBlend: number,
	flyBlend: number,
	airTime: number,
	smoothedPitch: number,
	hurtStartedAt: number,
	seenServerHurt: number,
	seenLocalHurt: number,
	swingStartedAt: number,
	seenServerSwing: number,
	seenLocalSwing: number,
	wasMining: boolean,
	deadStartedAt: number,
	seenEmote: string,
	emoteStartedAt: number,
}

export type PoseSpec = {
	rootOffset: Vector3,
	rootRot: CFrame,
	torsoRot: CFrame,
	headRot: CFrame,
	rightArmRot: CFrame,
	leftArmRot: CFrame,
	rightArmOffset: Vector3,
	leftArmOffset: Vector3,
	rightElbowAngle: number,
	leftElbowAngle: number,
	rightLegRot: CFrame,
	leftLegRot: CFrame,
	legOffset: Vector3,
	rightKneeAngle: number,
	leftKneeAngle: number,
}

export type EmotePoseHandler = (elapsed: number, basePose: PoseSpec, state: AnimInputState) -> PoseSpec

type JointEntry = {
	joint: Instance,
	basis: CFrame,
	basisInv: CFrame,
}

type RigCache = {
	model: Model,
	humanoid: Humanoid?,
	isR15: boolean,
	dirty: boolean,
	joints: { [string]: JointEntry },
}

local PlayerAnimator = {}

local emoteRegistry: { [string]: EmotePoseHandler } = {}
local rigCaches: { [Model]: RigCache } = {}
local memories: { [Model]: AnimMemory } = {}
local started = false

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * math.clamp(t, 0, 1)
end

local function approach(cur: number, target: number, rate: number, dt: number): number
	return lerp(cur, target, 1 - math.exp(-rate * math.max(dt, 0)))
end

local function ypr(pitch: number, yaw: number, roll: number): CFrame
	return CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end

local function numAttr(a: Instance?, b: Instance?, name: string, fallback: number): number
	local va = if a then a:GetAttribute(name) else nil
	if type(va) == "number" then
		return va
	end
	local vb = if b then b:GetAttribute(name) else nil
	if type(vb) == "number" then
		return vb
	end
	return fallback
end

local function boolAttr(a: Instance?, b: Instance?, name: string): boolean
	local va = if a then a:GetAttribute(name) else nil
	if va ~= nil then
		return va == true
	end
	return b ~= nil and b:GetAttribute(name) == true
end

local function strAttr(a: Instance?, b: Instance?, name: string): string
	local va = if a then a:GetAttribute(name) else nil
	if type(va) == "string" then
		return va
	end
	local vb = if b then b:GetAttribute(name) else nil
	if type(vb) == "string" then
		return vb
	end
	return ""
end

function PlayerAnimator.createMemory(): AnimMemory
	return {
		walkDist = 0,
		moveAmp = 0,
		swimPhase = 0,
		swimAmount = 0,
		treadAmount = 0,
		drownBlend = 0,
		crouchBlend = 0,
		sprintBlend = 0,
		flyBlend = 0,
		airTime = 0,
		smoothedPitch = 0,
		hurtStartedAt = -100,
		seenServerHurt = 0,
		seenLocalHurt = 0,
		swingStartedAt = -100,
		seenServerSwing = 0,
		seenLocalSwing = 0,
		wasMining = false,
		deadStartedAt = -100,
		seenEmote = "",
		emoteStartedAt = 0,
	}
end

function PlayerAnimator.registerEmote(id: string, handler: EmotePoseHandler)
	emoteRegistry[id] = handler
end

function PlayerAnimator.setEmote(target: Player | Model, emoteId: string?)
	local attrVal: string? = if type(emoteId) == "string" and emoteId ~= "" then emoteId else nil
	target:SetAttribute("ActiveEmote", attrVal)
	if attrVal then
		target:SetAttribute("ActiveEmoteStart", os.clock())
	else
		target:SetAttribute("ActiveEmoteStart", nil)
	end
end

function PlayerAnimator.clearEmote(target: Player | Model)
	PlayerAnimator.setEmote(target, nil)
end

-- Pure Minecraft 1.21.1 pose solver (testable standalone without DataModel joints).
function PlayerAnimator.computePose(state: AnimInputState, mem: AnimMemory): PoseSpec
	local dt = math.clamp(state.dt, 0.001, 0.1)
	local now = state.now
	local tickCount = now * 20

	mem.smoothedPitch = approach(mem.smoothedPitch, math.clamp(state.lookPitch, -1.35, 1.35), 18, dt)
	local pitch = mem.smoothedPitch

	-- Smooth locomotion state blends
	local inFluid = state.inWater or state.inLava
	local activeCrouch = state.crouching and not inFluid and not state.flying and not state.sleeping and not state.dead
	local activeSprint = state.sprinting and state.horzSpeed > 2 and not activeCrouch and not inFluid and not state.sleeping
	local activeFly = state.flying and not state.sleeping and not state.dead

	mem.crouchBlend = approach(mem.crouchBlend, if activeCrouch then 1 else 0, 14, dt)
	mem.sprintBlend = approach(mem.sprintBlend, if activeSprint then 1 else 0, 10, dt)
	mem.flyBlend = approach(mem.flyBlend, if activeFly then 1 else 0, 10, dt)

	local drownTarget = 0
	if state.inWater and not state.dead and not state.sleeping then
		local lowAir = if state.air <= 180 then math.clamp((180 - state.air) / 140, 0, 1) else 0
		if state.eyeInWater or state.hurtPulse > 0.05 or state.drownHurt then
			drownTarget = lowAir
		end
		if state.drownHurt or (state.hurtPulse > 0.05 and state.air <= 20) then
			drownTarget = 1
		end
	end
	mem.drownBlend = approach(mem.drownBlend, drownTarget, 8, dt)

	local swimTarget = 0
	local treadTarget = 0
	if inFluid and not activeFly and not state.sleeping and not state.dead then
		if (state.eyeInWater or state.horzSpeed > 2.2) and drownTarget < 0.55 then
			swimTarget = 1
		else
			treadTarget = 1
		end
	end
	mem.swimAmount = approach(mem.swimAmount, swimTarget, 7, dt)
	mem.treadAmount = approach(mem.treadAmount, treadTarget, 8, dt)

	if inFluid then
		mem.swimPhase += dt * (if state.horzSpeed > 1.8 then (1.4 + state.horzSpeed * 0.14) else 0.9)
	end

	local grounded = not state.airborne and not inFluid and not activeFly and not state.sleeping and not state.dead
	if grounded then
		mem.airTime = 0
	elseif not state.sleeping and not inFluid and not activeFly and not state.dead then
		mem.airTime += dt
	else
		mem.airTime = 0
	end

	-- Advance stride phase proportional to horizontal ground speed (HumanoidModel.setupAnim)
	local targetAmp = if grounded and state.horzSpeed > 0.4
		then math.clamp(state.horzSpeed / 15.5, 0.12, 1.15)
		elseif not grounded and not inFluid and state.horzSpeed > 0.8 then 0.25
		else 0
	mem.moveAmp = approach(mem.moveAmp, targetAmp, 12, dt)
	if state.horzSpeed > 0.35 then
		local speedMul = if mem.crouchBlend > 0.5 then 0.72 elseif mem.sprintBlend > 0.5 then 0.96 else 0.86
		mem.walkDist += dt * state.horzSpeed * speedMul
	end

	local limbPhase = mem.walkDist * 0.6662
	local amp = mem.moveAmp

	-- 1. Base walk / idle pose (HumanoidModel.setupAnim lines 139-148)
	local rootOffset = Vector3.zero
	local rootPitch, rootYaw, rootRoll = 0, 0, 0
	local torsoPitch, torsoYaw, torsoRoll = 0, 0, 0
	local headPitch, headYaw, headRoll = pitch * 0.85, 0, 0

	local rightArmX = math.cos(limbPhase + math.pi) * 0.95 * amp
	local leftArmX = math.cos(limbPhase) * 0.95 * amp
	local rightArmY, leftArmY = 0, 0
	local rightArmZ, leftArmZ = 0.04, -0.04
	local rightElbow = 0.06 + math.max(0, rightArmX) * 0.34
	local leftElbow = 0.06 + math.max(0, leftArmX) * 0.34

	local rightLegX = math.cos(limbPhase) * 1.15 * amp
	local leftLegX = math.cos(limbPhase + math.pi) * 1.15 * amp
	local rightLegZ, leftLegZ = 0.005, -0.005
	local rightKnee = math.max(0, -math.sin(limbPhase)) * 0.55 * amp
	local leftKnee = math.max(0, math.sin(limbPhase)) * 0.55 * amp

	local rightArmOff = Vector3.zero
	local leftArmOff = Vector3.zero
	local legOffset = Vector3.zero

	-- Idle breathing (AnimationUtils.bobModelPart lines 55-63)
	rightArmZ += math.cos(tickCount * 0.09) * 0.05 + 0.05
	leftArmZ -= math.cos(tickCount * 0.09) * 0.05 + 0.05
	rightArmX += math.sin(tickCount * 0.067) * 0.05
	leftArmX -= math.sin(tickCount * 0.067) * 0.05
	torsoPitch += math.sin(tickCount * 0.067) * 0.015 * (1 - math.min(amp, 1))

	-- Sprint athletic lean + stride bounce
	if mem.sprintBlend > 0.01 then
		local sb = mem.sprintBlend
		torsoPitch -= 0.14 * sb
		headPitch += 0.12 * sb
		rootOffset += Vector3.new(0, math.abs(math.sin(limbPhase)) * 0.12 * sb, 0)
		rightElbow += 0.22 * sb
		leftElbow += 0.22 * sb
	end

	-- 2. Crouch / Jongkok (HumanoidModel.setupAnim lines 182-193)
	if mem.crouchBlend > 0.01 then
		local cb = mem.crouchBlend
		torsoPitch = lerp(torsoPitch, torsoPitch - 0.50, cb)
		headPitch += 0.34 * cb
		rootOffset += Vector3.new(0, -0.36 * cb, 0.14 * cb)
		legOffset += Vector3.new(0, 0.05 * cb, 0.22 * cb)
		rightArmX = lerp(rightArmX, rightArmX * 0.7 + 0.38, cb)
		leftArmX = lerp(leftArmX, leftArmX * 0.7 + 0.38, cb)
		rightElbow += 0.24 * cb
		leftElbow += 0.24 * cb
		rightLegX = lerp(rightLegX, 0.62 + rightLegX * 0.45, cb)
		leftLegX = lerp(leftLegX, 0.62 + leftLegX * 0.45, cb)
		rightKnee = lerp(rightKnee, 1.05 + rightKnee * 0.3, cb)
		leftKnee = lerp(leftKnee, 1.05 + leftKnee * 0.3, cb)
	end

	-- 3. Jump & Mid-Air Freefall
	if not grounded and not inFluid and not activeFly and not state.sleeping and not state.dead then
		local airBlend = math.clamp(mem.airTime / 0.12, 0, 1)
		if state.vertSpeed < -6 and mem.airTime >= 0.18 then
			local fallBlend = math.clamp((-state.vertSpeed - 6) / 26, 0, 1) * airBlend
			local flutter = math.sin(now * 16) * 0.24 * fallBlend
			rightArmX = lerp(rightArmX, 1.75 + flutter, fallBlend)
			leftArmX = lerp(leftArmX, 1.75 - flutter, fallBlend)
			rightArmZ = lerp(rightArmZ, 0.55 + 0.38 * fallBlend, fallBlend)
			leftArmZ = lerp(leftArmZ, -(0.55 + 0.38 * fallBlend), fallBlend)
			rightLegX = lerp(rightLegX, 0.35 + flutter * 1.4, fallBlend)
			leftLegX = lerp(leftLegX, -0.30 - flutter * 1.4, fallBlend)
			rightKnee = lerp(rightKnee, 0.55, fallBlend)
			leftKnee = lerp(leftKnee, 0.45, fallBlend)
			torsoPitch -= 0.12 * fallBlend
		else
			local jumpFactor = airBlend * (1 - mem.crouchBlend * 0.4)
			rightArmX = lerp(rightArmX, -0.35, jumpFactor)
			leftArmX = lerp(leftArmX, 0.48, jumpFactor)
			rightArmZ += 0.24 * jumpFactor
			leftArmZ -= 0.24 * jumpFactor
			rightLegX = lerp(rightLegX, 0.52, jumpFactor)
			leftLegX = lerp(leftLegX, -0.38, jumpFactor)
			rightKnee = lerp(rightKnee, 0.72, jumpFactor)
			leftKnee = lerp(leftKnee, 0.18, jumpFactor)
		end
	end

	-- 4. Swim, Treading Water & Drowning Struggle (HumanoidModel lines 214-254, PlayerRenderer lines 217-225)
	if mem.treadAmount > 0.01 then
		local ta = mem.treadAmount
		rootOffset += Vector3.new(0, math.sin(now * 3.4) * 0.12 * ta, 0)
		torsoPitch = lerp(torsoPitch, -0.16, ta)
		rightArmX = lerp(rightArmX, 0.65 + math.sin(now * 4.5) * 0.32, ta)
		leftArmX = lerp(leftArmX, 0.65 + math.cos(now * 4.5) * 0.32, ta)
		rightArmZ = lerp(rightArmZ, 0.52 + math.cos(now * 4.5) * 0.22, ta)
		leftArmZ = lerp(leftArmZ, -(0.52 + math.sin(now * 4.5) * 0.22), ta)
		rightElbow = lerp(rightElbow, 0.48, ta)
		leftElbow = lerp(leftElbow, 0.48, ta)
		rightLegX = lerp(rightLegX, math.sin(now * 5.2) * 0.48, ta)
		leftLegX = lerp(leftLegX, -math.sin(now * 5.2) * 0.48, ta)
	end

	if mem.swimAmount > 0.01 then
		local sa = mem.swimAmount
		local cyc = (mem.swimPhase * 7.2) % 26
		local sArmX, sArmY, sArmZ = 0, math.pi, 0
		if cyc < 14 then
			local q = cyc / 14
			sArmX = lerp(0, 0.15, q)
			sArmZ = 1.85 * q
		elseif cyc < 22 then
			local q = (cyc - 14) / 8
			sArmX = (math.pi * 0.5) * q
			sArmZ = 1.85 - 1.2 * q
		else
			local q = (cyc - 22) / 4
			sArmX = (math.pi * 0.5) * (1 - q)
			sArmZ = 0.65 * (1 - q)
		end

		rootPitch = lerp(rootPitch, -math.rad(78) + math.clamp(state.vertSpeed / 30, -0.25, 0.25), sa)
		rootOffset = rootOffset:Lerp(Vector3.new(0, 0.05, 0.25), sa)
		headPitch = lerp(headPitch, math.rad(56) + pitch * 0.4, sa)

		if state.useAction == "" then
			rightArmX = lerp(rightArmX, sArmX + 2.35, sa)
			leftArmX = lerp(leftArmX, sArmX + 2.35, sa)
			rightArmY = lerp(rightArmY, -sArmY * 0.15, sa)
			leftArmY = lerp(leftArmY, sArmY * 0.15, sa)
			rightArmZ = lerp(rightArmZ, 0.25 + sArmZ * 0.45, sa)
			leftArmZ = lerp(leftArmZ, -(0.25 + sArmZ * 0.45), sa)
			rightElbow = lerp(rightElbow, 0.25, sa)
			leftElbow = lerp(leftElbow, 0.25, sa)
		end
		rightLegX = lerp(rightLegX, 0.40 * math.cos(mem.swimPhase * 6.5), sa)
		leftLegX = lerp(leftLegX, 0.40 * math.cos(mem.swimPhase * 6.5 + math.pi), sa)
		rightKnee = lerp(rightKnee, 0.22 + 0.14 * math.sin(mem.swimPhase * 6.5), sa)
		leftKnee = lerp(leftKnee, 0.22 - 0.14 * math.sin(mem.swimPhase * 6.5), sa)
	end

	-- Drowning struggle (panicked surface reaching & gasping when underwater with low air)
	if mem.drownBlend > 0.01 then
		local db = mem.drownBlend
		rootPitch = lerp(rootPitch, 0.12 + math.sin(now * 7.5) * 0.14, db)
		rootOffset += Vector3.new(0, math.sin(now * 6.5) * 0.20 * db, 0)
		headPitch = lerp(headPitch, 0.62 + math.sin(now * 11) * 0.18, db)
		headYaw += math.sin(now * 8.5) * 0.28 * db
		headRoll += math.cos(now * 10) * 0.18 * db
		torsoRoll += math.sin(now * 8) * 0.14 * db
		if state.useAction == "" then
			rightArmX = lerp(rightArmX, 2.28 + math.sin(now * 13) * 0.68, db)
			leftArmX = lerp(leftArmX, 2.28 + math.sin(now * 13 + math.pi) * 0.68, db)
			rightArmZ = lerp(rightArmZ, 0.42 + math.cos(now * 11) * 0.28, db)
			leftArmZ = lerp(leftArmZ, -(0.42 + math.cos(now * 11) * 0.28), db)
			rightElbow = lerp(rightElbow, 0.42, db)
			leftElbow = lerp(leftElbow, 0.42, db)
		end
		rightLegX = lerp(rightLegX, math.sin(now * 15) * 0.72, db)
		leftLegX = lerp(leftLegX, math.sin(now * 15 + math.pi) * 0.72, db)
		rightKnee = lerp(rightKnee, 0.45, db)
		leftKnee = lerp(leftKnee, 0.45, db)
	end

	-- 5. Creative Flight Hover & Lean
	if mem.flyBlend > 0.01 then
		local fb = mem.flyBlend
		rootPitch = lerp(rootPitch, -math.clamp(state.forwardVel / 42, -0.15, 0.55), fb)
		torsoRoll = lerp(torsoRoll, math.clamp(-state.strafeVel / 45, -0.22, 0.22), fb)
		rootOffset += Vector3.new(0, math.sin(now * 2.8) * 0.15 * fb, 0)
		headPitch = lerp(headPitch, pitch * 0.75 + 0.12, fb)
		rightArmX = lerp(rightArmX, -0.24, fb)
		leftArmX = lerp(leftArmX, -0.24, fb)
		rightArmZ = lerp(rightArmZ, 0.34 + 0.08 * math.sin(now * 2.8), fb)
		leftArmZ = lerp(leftArmZ, -(0.34 + 0.08 * math.sin(now * 2.8)), fb)
		rightLegX = lerp(rightLegX, -0.22, fb)
		leftLegX = lerp(leftLegX, -0.08, fb)
		rightKnee = lerp(rightKnee, 0.25, fb)
		leftKnee = lerp(leftKnee, 0.15, fb)
	end

	-- 5b. Elytra Gliding (HumanoidModel fallFlying prone dive/glide pose)
	if state.gliding and not state.sleeping and not state.dead then
		local fwdTilt = -math.pi * 0.44 + math.clamp(pitch * 0.45, -0.35, 0.35)
		rootPitch = lerp(rootPitch, fwdTilt, 0.45)
		torsoRoll = lerp(torsoRoll, math.clamp(-state.strafeVel / 40, -0.35, 0.35), 0.35)
		headPitch = lerp(headPitch, math.rad(28), 0.45)
		rightArmX, leftArmX = -0.35, -0.35
		rightArmZ, leftArmZ = 0.25, -0.25
		rightLegX, leftLegX = 0.08, 0.04
	end

	-- 6. Sleeping (WorldApi already rotates HRP flat supine onto bed mattress)
	if state.sleeping then
		rootOffset = Vector3.zero
		rootPitch, rootYaw, rootRoll = 0, 0, 0
		torsoPitch = math.sin(now * 1.4) * 0.025
		torsoYaw, torsoRoll = 0, 0
		headPitch, headYaw, headRoll = 0.10, 0, 0.06
		rightArmX, leftArmX = 0.10, 0.10
		rightArmY, leftArmY = 0, 0
		rightArmZ, leftArmZ = 0.07, -0.07
		rightElbow, leftElbow = 0.18, 0.18
		rightLegX, leftLegX = 0, 0
		rightKnee, leftKnee = 0.06, 0.06
	end

	-- 7. Held Item & Use Action Overlays (HumanoidModel lines 259-346)
	if not state.sleeping and not state.dead then
		if state.useAction == "Bow" then
			rightArmY = headYaw + 0.10
			leftArmY = headYaw - 0.45
			rightArmX = (math.pi * 0.5) + pitch
			leftArmX = (math.pi * 0.5) + pitch
			rightArmZ = 0.04
			leftArmZ = -0.06
			rightElbow = 0.15
			leftElbow = 0.30 + 0.38 * math.clamp(state.useProgress, 0, 1)
			if state.useProgress >= 0.99 then
				rightArmX += math.sin(now * 45) * 0.015
			end
		elseif state.useAction == "Trident" then
			local chg = math.clamp(state.useProgress, 0, 1)
			torsoYaw -= 0.16 * (0.4 + 0.6 * chg)
			rightArmX = math.pi - 0.15 + 0.12 * chg + pitch * 0.35
			rightArmY = 0
			rightArmZ = 0.18
			rightElbow = 0.32
			leftArmX = math.max(leftArmX, 0.35)
		elseif state.useAction == "Eat" or state.useAction == "Drink" then
			local bobRate = if state.useAction == "Drink" then 14 else 26
			local bobAmp = if state.useAction == "Drink" then 0.20 else 0.15
			rightArmX = 1.38 + math.abs(math.sin(now * bobRate)) * bobAmp
			rightArmY = 0.42
			rightArmZ = -0.35
			rightElbow = 0.85
			headPitch -= 0.16
		elseif state.useAction == "Block" then
			if state.offhandPose == "Shield" and state.heldPose ~= "Shield" then
				leftArmX = leftArmX * 0.4 + 0.94 + math.clamp(pitch, -0.5, 0.5)
				leftArmY = -0.52 + math.clamp(headYaw, -0.5, 0.5)
				leftArmZ = 0.15
				leftElbow = 0.65
			else
				rightArmX = rightArmX * 0.4 + 0.94 + math.clamp(pitch, -0.5, 0.5)
				rightArmY = 0.52 + math.clamp(headYaw, -0.5, 0.5)
				rightArmZ = -0.15
				rightElbow = 0.65
			end
		elseif state.heldPose ~= "" and mem.swimAmount < 0.3 and mem.drownBlend < 0.3 then
			rightArmX = rightArmX * 0.5 + (math.pi / 10)
		end
		if state.offhandPose ~= nil and state.offhandPose ~= "" and mem.swimAmount < 0.3 and mem.drownBlend < 0.3 and state.useAction ~= "Bow" and not (state.useAction == "Block" and state.offhandPose == "Shield" and state.heldPose ~= "Shield") then
			leftArmX = leftArmX * 0.5 + (math.pi / 10)
		end

		-- 8. Attack / Mine Swing (HumanoidModel.setupAttackAnimation lines 348-375)
		if state.swingProg > 0 and state.swingProg <= 1 then
			local p = state.swingProg
			local twist = math.sin(math.sqrt(p) * (math.pi * 2)) * 0.24
			torsoYaw += twist
			rightArmOff = Vector3.new(math.cos(twist) * 0.08 - 0.08, 0, math.sin(twist) * 0.35)
			leftArmOff = Vector3.new(-math.cos(twist) * 0.08 + 0.08, 0, -math.sin(twist) * 0.35)
			local inv = 1 - p
			local inv4 = inv * inv * inv * inv
			local swingSin = math.sin((1 - inv4) * math.pi)
			local pitchBias = math.sin(p * math.pi) * (pitch + 0.45) * 0.5
			rightArmX += swingSin * 1.55 + pitchBias
			rightArmY += twist * 1.8
			rightArmZ -= math.sin(p * math.pi) * 0.38
			rightElbow = math.max(rightElbow, 0.16 + swingSin * 0.38)
			leftArmX -= swingSin * 0.25
		end
	end

	-- 9. Hurt / Terpukul Knockback Recoil (layers onto active pose + hurt flash)
	if state.hurtPulse > 0 and not state.dead then
		local h = state.hurtPulse
		local dirPitch = math.cos(state.hurtLocalYaw)
		local dirRoll = math.sin(state.hurtLocalYaw)
		rootPitch += dirPitch * 0.24 * h
		torsoPitch += dirPitch * 0.20 * h
		torsoRoll += dirRoll * 0.28 * h
		headPitch += (0.36 * dirPitch + 0.14) * h
		headRoll -= dirRoll * 0.25 * h
		rightArmX += 0.52 * h
		leftArmX += 0.52 * h
		rightArmZ += 0.46 * h
		leftArmZ -= 0.46 * h
	end

	-- 10. Death Sideways Topple (LivingEntityRenderer.setupRotations lines 184-191)
	if state.dead then
		local prog = math.clamp(state.deathAge * 1.6, 0, 1)
		local tilt = math.sqrt(prog) * (math.pi * 0.5)
		rootOffset = Vector3.new(0, -1.65 * prog, 0)
		rootRoll += tilt
		torsoPitch, torsoYaw, torsoRoll = 0, 0, 0
		headPitch, headYaw, headRoll = 0.15 * prog, 0, 0
		rightArmX, leftArmX = 0.1 * prog, -0.1 * prog
		rightArmZ, leftArmZ = 0.35 * prog, -0.35 * prog
		rightElbow, leftElbow = 0.1, 0.1
		rightLegX, leftLegX = 0, 0
		rightKnee, leftKnee = 0, 0
	end

	local pose: PoseSpec = {
		rootOffset = rootOffset,
		rootRot = ypr(rootPitch, rootYaw, rootRoll),
		torsoRot = ypr(torsoPitch, torsoYaw, torsoRoll),
		headRot = ypr(headPitch, headYaw, headRoll),
		rightArmRot = ypr(rightArmX, rightArmY, rightArmZ),
		leftArmRot = ypr(leftArmX, leftArmY, leftArmZ),
		rightArmOffset = rightArmOff,
		leftArmOffset = leftArmOff,
		rightElbowAngle = rightElbow,
		leftElbowAngle = leftElbow,
		rightLegRot = ypr(rightLegX, 0, rightLegZ),
		leftLegRot = ypr(leftLegX, 0, leftLegZ),
		legOffset = legOffset,
		rightKneeAngle = rightKnee,
		leftKneeAngle = leftKnee,
	}

	if state.activeEmote and state.activeEmote ~= "" and not state.dead and not state.sleeping then
		local handler = emoteRegistry[state.activeEmote]
		if handler then
			pose = handler(state.emoteElapsed, pose, state)
		end
	end

	return pose
end

local function disableDefaultAnimate(char: Model)
	local animScript = char:FindFirstChild("Animate")
	if animScript and animScript:IsA("LocalScript") and not animScript.Disabled then
		animScript.Disabled = true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			track:Stop(0)
		end
	end
end

local function buildRigCache(char: Model): RigCache?
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil
	end

	local isR15 = char:FindFirstChild("UpperTorso") ~= nil and char:FindFirstChild("LowerTorso") ~= nil
	local rawJoints: { Instance } = {}
	for _, desc in char:GetDescendants() do
		if desc:IsA("Motor6D") or desc:IsA("AnimationConstraint") then
			table.insert(rawJoints, desc)
		end
	end

	-- Walk kinematic tree from HumanoidRootPart so every joint gets its rest-pose character basis
	local restRelRot: { [Instance]: CFrame } = { [hrp] = CFrame.identity }
	local byName: { [string]: JointEntry } = {}
	local remaining = #rawJoints
	local guard = 0

	while remaining > 0 and guard < 16 do
		guard += 1
		local progressed = false
		for _, j in rawJoints do
			local m = j :: any
			local p0: Instance? = m.Part0
			local p1: Instance? = m.Part1
			if p0 and p1 and restRelRot[p0] and not restRelRot[p1] then
				local c0Rot = (m.C0 :: CFrame).Rotation
				local c1Rot = (m.C1 :: CFrame).Rotation
				restRelRot[p1] = restRelRot[p0] * c0Rot * c1Rot:Inverse()
				local basis = restRelRot[p0] * c0Rot
				byName[j.Name] = {
					joint = j,
					basis = basis,
					basisInv = basis:Inverse(),
				}
				progressed = true
				remaining -= 1
			end
		end
		if not progressed then
			break
		end
	end

	if not (byName.Root or byName.RootJoint) then
		return nil
	end

	disableDefaultAnimate(char)

	return {
		model = char,
		humanoid = char:FindFirstChildOfClass("Humanoid"),
		isR15 = isR15,
		dirty = false,
		joints = byName,
	}
end

local function setJointChar(entry: JointEntry?, deltaCf: CFrame)
	if not entry then
		return
	end
	local j = entry.joint :: any
	j.Transform = entry.basisInv * deltaCf * entry.basis
end

function PlayerAnimator.applyPoseToRig(rig: RigCache, pose: PoseSpec)
	local j = rig.joints
	local torsoInv = pose.torsoRot:Inverse()

	if rig.isR15 then
		setJointChar(j.Root, CFrame.new(pose.rootOffset) * pose.rootRot)
		setJointChar(j.Waist, pose.torsoRot)
		setJointChar(j.Neck, torsoInv * pose.headRot)
		setJointChar(j.RightShoulder, torsoInv * CFrame.new(pose.rightArmOffset) * pose.rightArmRot)
		setJointChar(j.LeftShoulder, torsoInv * CFrame.new(pose.leftArmOffset) * pose.leftArmRot)
		setJointChar(j.RightElbow, CFrame.Angles(pose.rightElbowAngle, 0, 0))
		setJointChar(j.LeftElbow, CFrame.Angles(pose.leftElbowAngle, 0, 0))
		setJointChar(j.RightHip, CFrame.new(pose.legOffset) * pose.rightLegRot)
		setJointChar(j.LeftHip, CFrame.new(pose.legOffset) * pose.leftLegRot)
		setJointChar(j.RightKnee, CFrame.Angles(-pose.rightKneeAngle, 0, 0))
		setJointChar(j.LeftKnee, CFrame.Angles(-pose.leftKneeAngle, 0, 0))
	else
		setJointChar(j.RootJoint, CFrame.new(pose.rootOffset) * pose.rootRot * pose.torsoRot)
		setJointChar(j.Neck, torsoInv * pose.headRot)
		setJointChar(j["Right Shoulder"], torsoInv * CFrame.new(pose.rightArmOffset) * pose.rightArmRot)
		setJointChar(j["Left Shoulder"], torsoInv * CFrame.new(pose.leftArmOffset) * pose.leftArmRot)
		setJointChar(j["Right Hip"], torsoInv * CFrame.new(pose.legOffset) * pose.rightLegRot)
		setJointChar(j["Left Hip"], torsoInv * CFrame.new(pose.legOffset) * pose.leftLegRot)
	end
end

local function resolveHeldPose(player: Player, char: Model): string
	if player == Players.LocalPlayer then
		local held = InventoryState.getSelectedItem()
		local def = held and InventoryTypes.Items[held.itemId]
		if not def then
			return ""
		elseif def.name == "bow" then
			return "Bow"
		elseif def.name == "trident" then
			return "Trident"
		elseif def.name == "shield" then
			return "Shield"
		end
		return "Item"
	end
	return strAttr(char, player, "HeldPose")
end

local function resolveOffhandPose(player: Player, char: Model): string
	if player == Players.LocalPlayer then
		local off = InventoryState.getOffhandItem()
		local def = off and InventoryTypes.Items[off.itemId]
		if not def then
			return ""
		elseif def.name == "shield" then
			return "Shield"
		end
		return "Item"
	end
	local offId = numAttr(char, player, "OffhandItemId", 0)
	if offId > 0 then
		local def = InventoryTypes.Items[offId]
		if def and def.name == "shield" then
			return "Shield"
		end
		return "Item"
	end
	return ""
end

local function computeHurtCurve(age: number): number
	if age < 0 or age >= HURT_DURATION then
		return 0
	end
	local rise = math.sin(math.clamp(age / 0.10, 0, 1) * (math.pi * 0.5))
	local decay = math.exp(-math.max(0, age - 0.10) * 8.5)
	return math.clamp(rise * decay, 0, 1)
end

local function buildInputState(player: Player, char: Model, rig: RigCache, mem: AnimMemory, dt: number, now: number, serverNow: number, localLookPitch: number): AnimInputState?
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = rig.humanoid or char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return nil
	end

	local vel = root.AssemblyLinearVelocity
	local horzSpeed = Vector2.new(vel.X, vel.Z).Magnitude
	local look = root.CFrame.LookVector
	local right = root.CFrame.RightVector
	local forwardVel = vel:Dot(look)
	local strafeVel = vel:Dot(right)

	local isLocal = player == Players.LocalPlayer
	local humState = hum:GetState()
	local airborne = hum.FloorMaterial == Enum.Material.Air
		or humState == Enum.HumanoidStateType.Jumping
		or humState == Enum.HumanoidStateType.Freefall

	-- Hurt pulse (deduped between local DamageEffect prediction & replicated server timestamp)
	local serverHurt = numAttr(char, player, "LastHurtTime", 0)
	if serverHurt > 0 and serverHurt ~= mem.seenServerHurt then
		mem.seenServerHurt = serverHurt
		local sAge = serverNow - serverHurt
		if sAge >= -0.05 and sAge < HURT_DURATION and (now - mem.hurtStartedAt) > 0.18 then
			mem.hurtStartedAt = now - math.max(0, sAge)
		end
	end
	if isLocal then
		local localHurt = numAttr(player, nil, "LocalHurtTime", 0)
		if localHurt > 0 and localHurt ~= mem.seenLocalHurt then
			mem.seenLocalHurt = localHurt
			mem.hurtStartedAt = localHurt
		end
	end
	local hurtPulse = computeHurtCurve(now - mem.hurtStartedAt)

	-- Directional hurt yaw (already computed relative to victim's look in PlayerStats)
	local hurtLocalYaw = if hurtPulse > 0 then numAttr(char, player, "HurtYaw", 0) else 0

	-- Attack / Mine swing progress (instant local prediction for LocalPlayer, replicated for remotes)
	local mining = if isLocal then boolAttr(player, nil, "LocalMining") else boolAttr(char, player, "IsMining")
	if isLocal then
		local lSwing = numAttr(player, nil, "LocalSwingTime", 0)
		if lSwing > 0 and lSwing ~= mem.seenLocalSwing then
			mem.seenLocalSwing = lSwing
			mem.swingStartedAt = lSwing
		end
	else
		local sSwing = numAttr(char, player, "LastSwingTime", 0)
		if sSwing > 0 and sSwing ~= mem.seenServerSwing then
			mem.seenServerSwing = sSwing
			local age = serverNow - sSwing
			if age >= -0.05 and age < SWING_DURATION then
				mem.swingStartedAt = now - math.max(0, age)
			end
		end
	end

	if mining then
		if not mem.wasMining or (now - mem.swingStartedAt) >= 0.24 then
			mem.swingStartedAt = now
		end
	end
	mem.wasMining = mining

	local swingAge = now - mem.swingStartedAt
	local swingProg = if swingAge >= 0 and swingAge < SWING_DURATION then math.clamp(swingAge / SWING_DURATION, 0.001, 1) else 0

	-- Item use action & charge progress
	local useAction = if isLocal then strAttr(player, char, "LocalUseAction") else ""
	if useAction == "" then
		useAction = strAttr(char, player, "UseAction")
	end
	local useProgress = 0
	if useAction == "Bow" or boolAttr(char, player, "IsDrawingBow") then
		useAction = "Bow"
		useProgress = numAttr(char, player, "BowCharge", 0)
	elseif useAction == "Trident" or boolAttr(char, player, "IsDrawingTrident") then
		useAction = "Trident"
		useProgress = numAttr(char, player, "TridentCharge", 0)
	elseif useAction == "Eat" or useAction == "Drink" then
		useProgress = numAttr(char, player, "EatProgress", 0)
	end

	local dead = hum.Health <= 0
	if dead and mem.deadStartedAt < 0 then
		mem.deadStartedAt = now
	elseif not dead then
		mem.deadStartedAt = -100
	end
	local deathAge = if dead then math.clamp((now - mem.deadStartedAt) / DEATH_DURATION, 0, 1) else 0

	-- Future emote / emoji hook
	local activeEmote = strAttr(char, player, "ActiveEmote")
	if activeEmote ~= mem.seenEmote then
		mem.seenEmote = activeEmote
		mem.emoteStartedAt = now
	end

	local hurtCause = strAttr(char, player, "LastHurtCause")
	local drownHurt = hurtCause == "drown" and (now - mem.hurtStartedAt) >= 0 and (now - mem.hurtStartedAt) < 1.25

	return {
		dt = dt,
		now = now,
		horzSpeed = horzSpeed,
		vertSpeed = vel.Y,
		forwardVel = forwardVel,
		strafeVel = strafeVel,
		airborne = airborne,
		jumping = humState == Enum.HumanoidStateType.Jumping,
		dead = dead,
		inWater = boolAttr(char, player, "InWater") or humState == Enum.HumanoidStateType.Swimming,
		eyeInWater = boolAttr(char, player, "EyeInWater"),
		inLava = boolAttr(char, player, "InLava"),
		air = numAttr(char, player, "Air", MAX_AIR),
		crouching = boolAttr(char, player, "IsCrouching"),
		sprinting = boolAttr(char, player, "Sprinting"),
		flying = boolAttr(char, player, "IsFlying"),
		gliding = boolAttr(char, player, if isLocal then "LocalGliding" else "IsGliding"),
		sleeping = boolAttr(char, player, "IsSleeping"),
		drownHurt = drownHurt,
		lookPitch = if isLocal then localLookPitch else numAttr(char, player, "LookPitch", 0),
		useAction = useAction,
		useProgress = useProgress,
		heldPose = resolveHeldPose(player, char),
		offhandPose = resolveOffhandPose(player, char),
		hurtPulse = hurtPulse,
		hurtLocalYaw = hurtLocalYaw,
		swingProg = swingProg,
		deathAge = deathAge,
		activeEmote = if activeEmote ~= "" then activeEmote else nil,
		emoteElapsed = now - mem.emoteStartedAt,
	}
end

local function trackCharacter(char: Model)
	rigCaches[char] = nil
	memories[char] = PlayerAnimator.createMemory()

	local function markDirty()
		local r = rigCaches[char]
		if r then
			r.dirty = true
		end
	end

	char.ChildAdded:Connect(function(ch)
		if ch.Name == "Animate" and ch:IsA("LocalScript") then
			ch.Disabled = true
		elseif ch:IsA("Humanoid") then
			ch.ChildAdded:Connect(function(sub)
				if sub:IsA("Animator") then
					disableDefaultAnimate(char)
					sub.AnimationPlayed:Connect(function(track)
						track:Stop(0)
					end)
				end
			end)
		end
		markDirty()
	end)
	char.DescendantAdded:Connect(function(d)
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			markDirty()
		elseif d:IsA("Animator") then
			disableDefaultAnimate(char)
			d.AnimationPlayed:Connect(function(track)
				track:Stop(0)
			end)
		end
	end)
	char.DescendantRemoving:Connect(function(d)
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			markDirty()
		end
	end)

	disableDefaultAnimate(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		animator.AnimationPlayed:Connect(function(track)
			track:Stop(0)
		end)
	end
end

local function hookPlayer(p: Player)
	p.CharacterAdded:Connect(trackCharacter)
	p.CharacterRemoving:Connect(function(char)
		rigCaches[char] = nil
		memories[char] = nil
	end)
	if p.Character then
		trackCharacter(p.Character)
	end
end

function PlayerAnimator.start()
	if started then
		return
	end
	started = true

	local localPlayer = Players.LocalPlayer
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local playerMoveState = remotes:WaitForChild("PlayerMoveState") :: RemoteEvent
	local damageEffect = remotes:WaitForChild("DamageEffect") :: RemoteEvent

	damageEffect.OnClientEvent:Connect(function(_rawDamage: any, hurtYaw: any)
		localPlayer:SetAttribute("LocalHurtTime", os.clock())
		if type(hurtYaw) == "number" then
			localPlayer:SetAttribute("HurtYaw", hurtYaw)
		end
	end)

	Players.PlayerAdded:Connect(hookPlayer)
	for _, p in Players:GetPlayers() do
		hookPlayer(p)
	end

	local lastPitchSent = 0
	local lastPitchSentAt = 0
	local lastHeldSent = ""

	-- Stepped runs right after Roblox Animator steps and before joint/physics transform resolution.
	RunService.Stepped:Connect(function(_elapsed: number, dt: number)
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		local lookY = if cam then math.clamp(cam.CFrame.LookVector.Y, -1, 1) else 0
		local localLookPitch = math.asin(lookY)
		local now = os.clock()
		local serverNow = workspace:GetServerTimeNow()

		if playerMoveState and localPlayer:GetAttribute("GameMode") == "Playing" then
			if math.abs(localLookPitch - lastPitchSent) >= 0.06 and (now - lastPitchSentAt) >= 0.10 then
				lastPitchSent = localLookPitch
				lastPitchSentAt = now
				playerMoveState:FireServer("Pitch", localLookPitch)
			end
			local heldPoseNow = resolveHeldPose(localPlayer, localPlayer.Character or localPlayer :: any)
			if heldPoseNow ~= lastHeldSent then
				lastHeldSent = heldPoseNow
				playerMoveState:FireServer("HeldPose", heldPoseNow)
			end
		end

		for _, p in Players:GetPlayers() do
			local char = p.Character
			if not char or not char.Parent then
				continue
			end
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (p ~= localPlayer and (root.Position - camPos).Magnitude > 180) then
				continue
			end

			local rig = rigCaches[char]
			if not rig or rig.dirty then
				rig = buildRigCache(char)
				rigCaches[char] = rig
			end
			if not rig then
				continue
			end

			local mem = memories[char]
			if not mem then
				mem = PlayerAnimator.createMemory()
				memories[char] = mem
			end

			local inputState = buildInputState(p, char, rig, mem, dt, now, serverNow, localLookPitch)
			if inputState then
				local pose = PlayerAnimator.computePose(inputState, mem)
				PlayerAnimator.applyPoseToRig(rig, pose)
			end
		end
	end)
end

return PlayerAnimator
