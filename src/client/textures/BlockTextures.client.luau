--!strict
-- Applies authentic Minecraft 1.21.1 textures and animates mobs, players, and flowing fluids.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BeaconData = require(ReplicatedStorage.Shared.data.BeaconData)
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local BlockShapeUtil = require(ReplicatedStorage.Shared.data.BlockShapeUtil)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local MobModels = require(ReplicatedStorage.Shared.data.MobModels)
local ChestLidRenderer = require(script.Parent.ChestLidRenderer)
local FluidRenderer = require(script.Parent.Parent.textures.FluidRenderer)
local McSound = require(script.Parent.Parent.effects.McSound)
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)

local localPlayer = Players.LocalPlayer
local BSIZE = McConstants.BLOCK_SIZE
local SPAWNER_VIEW_RANGE = 16 * BSIZE
local PORTAL_ANIM_RANGE = 96 * BSIZE

type MiniPartEntry = {
	part: BasePart,
	rel: CFrame,
}

type SpawnerVisual = {
	model: Model,
	parts: { MiniPartEntry },
	flame: ParticleEmitter,
	smoke: ParticleEmitter,
	spin: number,
}

local mobPhases: { [Model]: number } = {}
local mobAmps: { [Model]: number } = {}
local spawnerVisuals: { [BasePart]: SpawnerVisual } = {}
local hookedSpawners: { [BasePart]: boolean } = {}
local netherPortalAnims: { [BasePart]: McTexturePack.NetherPortalAnim } = {}
local endPortalAnims: { [BasePart]: McTexturePack.EndPortalAnim } = {}
local windChargeRigs: { [BasePart]: McTexturePack.WindChargeRig } = {}
type BeaconBeamSegment = {
	inner: BasePart,
	outer: BasePart,
	texs: { Texture },
	yCenterOffset: number,
}
type BeaconBeamRig = {
	anchor: BasePart,
	folder: Folder,
	segments: { BeaconBeamSegment },
}
local beaconRigs: { [BasePart]: BeaconBeamRig } = {}
local hookedBeacons: { [BasePart]: boolean } = {}
local lastPortalFrameIdx = -1
local BEACON_BEAM_FACES: { Enum.NormalId } = {
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
}
local BEACON_VIEW_RANGE = 192 * BSIZE

local function clearSpawnerVisual(part: BasePart)
	local vis = spawnerVisuals[part]
	if vis then
		vis.model:Destroy()
		vis.flame:Destroy()
		vis.smoke:Destroy()
		spawnerVisuals[part] = nil
	end
end

local function makeSpawnerMiniPart(name: string, size: Vector3, cf: CFrame, boxKey: string, trans: number, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = Color3.fromRGB(165, 175, 165)
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = trans
	p.CFrame = cf
	p:SetAttribute("BoxKey", boxKey)
	p.Parent = parent
	return p
end

local function makeSpawnerEmitter(parent: Instance, color: ColorSequence, sizeSeq: NumberSequence, rate: number, lightEmission: number, transSeq: NumberSequence): ParticleEmitter
	local em = Instance.new("ParticleEmitter")
	em.Color = color
	em.Size = sizeSeq
	em.Rate = rate
	em.Lifetime = NumberRange.new(0.4, 0.75)
	em.Speed = NumberRange.new(0.35, 0.85)
	em.SpreadAngle = Vector2.new(35, 35)
	em.LightEmission = lightEmission
	em.Transparency = transSeq
	em.Enabled = false
	em.Parent = parent
	return em
end

local function syncSpawnerVisual(part: BasePart)
	clearSpawnerVisual(part)
	local mobKind = part:GetAttribute("SpawnerMob")
	if type(mobKind) ~= "string" or mobKind == "" or not part.Parent then
		return
	end

	local bp = MobModels.getBlueprint(mobKind, "biped")
	local rawScale = MobModels.PIXEL_SIZE * bp.scale
	local spanBlocks = (math.max(bp.bodySizePx.X, bp.bodySizePx.Y + bp.hipHeightPx + 8, bp.bodySizePx.Z) * rawScale) / BSIZE
	-- SpawnerRenderer.java:36-41: 0.53125F / max(1.0, maxDim)
	local pxScale = rawScale * (0.53125 / math.max(1.0, spanBlocks))

	local model = Instance.new("Model")
	model.Name = "_SpawnerMini"
	model:SetAttribute("MobKind", mobKind)
	model:SetAttribute("TexPrefix", bp.texPrefix)

	local origin = CFrame.new(part.Position)
	local entries: { MiniPartEntry } = {}
	local root = makeSpawnerMiniPart("HumanoidRootPart", bp.bodySizePx * pxScale, origin, bp.bodyBoxKey, bp.bodyTransparency or 0, model)
	table.insert(entries, { part = root, rel = CFrame.identity })

	for _, pDef in bp.parts do
		local rot = if pDef.rotDeg
			then CFrame.Angles(math.rad(pDef.rotDeg.X), math.rad(pDef.rotDeg.Y), math.rad(pDef.rotDeg.Z))
			else CFrame.identity
		local rel = CFrame.new(pDef.offsetPx * pxScale) * rot
		local sub = makeSpawnerMiniPart(pDef.name, pDef.sizePx * pxScale, origin * rel, pDef.boxKey, pDef.transparency or 0, model)
		table.insert(entries, { part = sub, rel = rel })
	end

	model.PrimaryPart = root
	model.Parent = part
	McTexturePack.applyMobTextures(model)

	local flame = makeSpawnerEmitter(
		part,
		ColorSequence.new(Color3.fromRGB(255, 185, 50), Color3.fromRGB(255, 80, 20)),
		NumberSequence.new(0.26, 0.04),
		6,
		0.8,
		NumberSequence.new(0.1, 1)
	)
	local smoke = makeSpawnerEmitter(
		part,
		ColorSequence.new(Color3.fromRGB(60, 60, 60)),
		NumberSequence.new(0.2, 0.34),
		4,
		0,
		NumberSequence.new(0.45, 1)
	)

	spawnerVisuals[part] = {
		model = model,
		parts = entries,
		flame = flame,
		smoke = smoke,
		spin = 0,
	}
end

local function hookSpawnerPart(part: BasePart)
	if not hookedSpawners[part] then
		hookedSpawners[part] = true
		part:GetAttributeChangedSignal("SpawnerMob"):Connect(function()
			syncSpawnerVisual(part)
		end)
		part.AncestryChanged:Connect(function(_, parent)
			if not parent then
				hookedSpawners[part] = nil
				clearSpawnerVisual(part)
			end
		end)
	end
	syncSpawnerVisual(part)
end

local function clearBeaconVisual(part: BasePart)
	local rig = beaconRigs[part]
	if rig then
		rig.folder:Destroy()
		beaconRigs[part] = nil
	end
end

local function makeBeamBox(parent: Instance, name: string, size: Vector3, cframe: CFrame, col: Color3, trans: number): BasePart
	local seg = Instance.new("Part")
	seg.Name = name
	seg.Anchored = true
	seg.CanCollide = false
	seg.CanQuery = false
	seg.CanTouch = false
	seg.CastShadow = false
	seg.Archivable = false
	seg.Material = Enum.Material.Neon
	seg.Color = col
	seg.Transparency = trans
	seg.Size = size
	seg.CFrame = cframe
	seg.Parent = parent
	return seg
end

local function syncBeaconVisual(part: BasePart)
	clearBeaconVisual(part)
	if part:GetAttribute("BeaconActive") ~= true then
		return
	end
	local encoded = part:GetAttribute("BeaconBeamSections")
	if type(encoded) ~= "string" or encoded == "" then
		return
	end
	local sections = BeaconData.decodeBeamSections(encoded)
	if #sections == 0 then
		return
	end
	local beamContent = McTexturePack.getBeaconBeamContent()
	local folder = Instance.new("Folder")
	folder.Name = "_McBeaconBeam"
	folder.Archivable = false
	folder.Parent = part

	local segments: { BeaconBeamSegment } = {}
	local yCursor = 0
	for i, sec in sections do
		local segBottomBlocks = if i == 1 then 0 else (yCursor - 0.5)
		local segTopBlocks = if i == #sections then math.max(segBottomBlocks + 1, 256) else (yCursor + sec.height - 0.5)
		local segHBlocks = math.max(0.25, segTopBlocks - segBottomBlocks)
		local yCenterOffset = ((segBottomBlocks + segTopBlocks) * 0.5) * BSIZE
		local hStuds = segHBlocks * BSIZE
		local col = Color3.fromRGB(sec.r, sec.g, sec.b)
		local centerCf = CFrame.new(part.Position + Vector3.new(0, yCenterOffset, 0))

		local inner = makeBeamBox(folder, "_McBeaconSegIn_" .. i, Vector3.new(0.4 * BSIZE, hStuds, 0.4 * BSIZE), centerCf, col, if beamContent then 0.22 else 0.1)
		local outer = makeBeamBox(folder, "_McBeaconSegOut_" .. i, Vector3.new(0.5 * BSIZE, hStuds, 0.5 * BSIZE), centerCf, col, 0.85)
		local texs: { Texture } = {}
		if beamContent then
			for _, face in BEACON_BEAM_FACES do
				local tex = Instance.new("Texture")
				tex.Name = "_McBeaconTex"
				tex.Face = face
				tex.ColorMapContent = beamContent
				tex.StudsPerTileU = 0.4 * BSIZE
				tex.StudsPerTileV = BSIZE
				tex.Color3 = col
				tex.Transparency = 0.15
				tex.Parent = inner
				table.insert(texs, tex)
			end
		end
		table.insert(segments, {
			inner = inner,
			outer = outer,
			texs = texs,
			yCenterOffset = yCenterOffset,
		})
		yCursor += sec.height
	end
	beaconRigs[part] = {
		anchor = part,
		folder = folder,
		segments = segments,
	}
end

local function hookBeaconPart(part: BasePart)
	if not hookedBeacons[part] then
		hookedBeacons[part] = true
		part:GetAttributeChangedSignal("BeaconActive"):Connect(function()
			syncBeaconVisual(part)
		end)
		part:GetAttributeChangedSignal("BeaconBeamSections"):Connect(function()
			syncBeaconVisual(part)
		end)
		part.AncestryChanged:Connect(function(_, parent)
			if not parent then
				hookedBeacons[part] = nil
				clearBeaconVisual(part)
			end
		end)
	end
	syncBeaconVisual(part)
end

local function tryTextureBlockPart(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	if string.sub(inst.Name, 1, 9) == "_McShape_" or string.sub(inst.Name, 1, 7) == "_McCol_" or string.sub(inst.Name, 1, 12) == "_McBeaconSeg" then
		return
	end
	local eyeAttr: any = inst:GetAttribute("EndPortalEye")
	if eyeAttr == true then
		McTexturePack.applyEndPortalEyeTextures(inst)
		return
	end
	local bid = inst:GetAttribute("BlockId")
	if type(bid) ~= "number" or bid <= 0 then
		return
	end
	if BlockData.isFluid(bid) then
		FluidRenderer.register(inst)
	elseif bid == BlockData.NETHER_PORTAL then
		local anim = McTexturePack.applyNetherPortalTextures(inst)
		if anim then
			netherPortalAnims[inst] = anim
			lastPortalFrameIdx = -1
			inst.AncestryChanged:Connect(function(_, parent)
				if not parent then
					netherPortalAnims[inst] = nil
				end
			end)
		end
	elseif bid == BlockData.END_PORTAL then
		local anim = McTexturePack.applyEndPortalTextures(inst)
		if anim then
			endPortalAnims[inst] = anim
			inst.AncestryChanged:Connect(function(_, parent)
				if not parent then
					endPortalAnims[inst] = nil
				end
			end)
		end
	elseif BlockData.isBed(bid) then
		McTexturePack.applyBedTextures(inst, bid)
		if inst:GetAttribute("_McBedHooked") ~= true then
			inst:SetAttribute("_McBedHooked", true)
			inst:GetAttributeChangedSignal("BedPart"):Connect(function()
				local curBid = tonumber(inst:GetAttribute("BlockId")) or 0
				if BlockData.isBed(curBid) then
					McTexturePack.applyBedTextures(inst, curBid)
				end
			end)
			inst:GetAttributeChangedSignal("BedFacing"):Connect(function()
				local curBid = tonumber(inst:GetAttribute("BlockId")) or 0
				if BlockData.isBed(curBid) then
					McTexturePack.applyBedTextures(inst, curBid)
				end
			end)
		end
	else
		McTexturePack.applyBlockTextures(inst, bid)
		if bid == BlockData.SPAWNER then
			hookSpawnerPart(inst)
		elseif bid == BlockData.BEACON then
			hookBeaconPart(inst)
		elseif BlockShapeUtil.getShape(bid) and inst:GetAttribute("_McShapeHooked") ~= true then
			inst:SetAttribute("_McShapeHooked", true)
			local function refreshShape()
				local curBid = inst:GetAttribute("BlockId")
				if type(curBid) == "number" and curBid > 0 then
					McTexturePack.applyBlockTextures(inst, curBid)
				end
			end
			for _, attrName in { "BlockFacing", "BlockHalf", "BlockFace", "BlockAxis", "ConnectMask", "BlockLit" } do
				inst:GetAttributeChangedSignal(attrName):Connect(refreshShape)
			end
		end
	end
end

local function tryTextureProjectile(inst: Instance)
	local kind = inst:GetAttribute("ProjectileKind")
	local isTntAttr: any = inst:GetAttribute("PrimedTnt")
	local isTnt = inst:IsA("BasePart") and isTntAttr == true
	if type(kind) ~= "string" and not isTnt then
		return
	end
	local function applyNow()
		local rig = McTexturePack.applyProjectileTextures(inst)
		if rig then
			windChargeRigs[rig.anchor] = rig
			rig.anchor.AncestryChanged:Connect(function(_, parent)
				if not parent then
					windChargeRigs[rig.anchor] = nil
				end
			end)
		end
	end
	applyNow()
	if inst:IsA("Model") then
		inst.ChildAdded:Connect(function(ch)
			if ch:IsA("BasePart") then
				inst:SetAttribute("_McProjTexApplied", nil)
				applyNow()
			end
		end)
	end
end

local function tryTextureDropPart(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	if string.sub(inst.Name, 1, 9) == "_McShape_" then
		return
	end
	local function applyNow()
		if not inst.Parent then
			return
		end
		local iid = inst:GetAttribute("ItemId")
		if type(iid) == "number" and iid > 0 then
			if not McTexturePack.applyDropTextures(inst, iid) then
				task.defer(function()
					if inst.Parent then
						local retryId = inst:GetAttribute("ItemId")
						if type(retryId) == "number" and retryId > 0 then
							McTexturePack.applyDropTextures(inst, retryId)
						end
					end
				end)
			end
		end
	end
	applyNow()
	if inst:GetAttribute("_McDropHooked") ~= true then
		inst:SetAttribute("_McDropHooked", true)
		inst:GetAttributeChangedSignal("ItemId"):Connect(applyNow)
	end
end

local function tryTextureMob(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local function applyIfReady()
		local kind = inst:GetAttribute("MobKind")
		if type(kind) == "string" then
			McTexturePack.applyMobTextures(inst)
		end
	end
	applyIfReady()
	inst.ChildAdded:Connect(function(ch)
		if ch:IsA("BasePart") then
			inst:SetAttribute("_McTexApplied", nil)
			applyIfReady()
		end
	end)
	inst.AncestryChanged:Connect(function(_, parent)
		if not parent then
			mobPhases[inst] = nil
			mobAmps[inst] = nil
		end
	end)
end

local folderHandlers: { [string]: (inst: Instance) -> () } = {
	World = tryTextureBlockPart,
	MenuBackdrop = tryTextureBlockPart,
	Drops = tryTextureDropPart,
	Mobs = tryTextureMob,
	Projectiles = tryTextureProjectile,
}

local hookedFolders: { [Instance]: boolean } = {}

local function attachFolder(folder: Instance, handler: (inst: Instance) -> ())
	if hookedFolders[folder] then
		return
	end
	hookedFolders[folder] = true
	for _, desc in folder:GetDescendants() do
		handler(desc)
	end
	folder.DescendantAdded:Connect(handler)
end

for name, handler in folderHandlers do
	local existing = workspace:FindFirstChild(name)
	if existing then
		attachFolder(existing, handler)
	end
end

workspace.ChildAdded:Connect(function(ch)
	local handler = folderHandlers[ch.Name]
	if handler then
		attachFolder(ch, handler)
	end
end)

-- Run sky application asynchronously so slow client init never blocks script thread.
task.defer(function()
	McTexturePack.applySkyTextures()
end)

-- Procedural Minecraft limb walk/swim animation, fluid scroll, and entity fire/hurt effects.
RunService.RenderStepped:Connect(function(dt: number)
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()

	FluidRenderer.step(now)
	McTexturePack.stepDropShapes(camPos)
	ChestLidRenderer.step(dt)

	local _, frameSz, cols, frameCount = McTexturePack.getNetherPortalSheet()
	if frameSz > 0 and cols > 0 and frameCount > 0 then
		local fIdx = math.floor(now * 20) % frameCount
		if fIdx ~= lastPortalFrameIdx then
			lastPortalFrameIdx = fIdx
			local rectOff = Vector2.new((fIdx % cols) * frameSz, math.floor(fIdx / cols) * frameSz)
			for part, anim in netherPortalAnims do
				if not part.Parent then
					netherPortalAnims[part] = nil
				elseif (part.Position - camPos).Magnitude <= PORTAL_ANIM_RANGE then
					anim.a.ImageRectOffset = rectOff
					anim.b.ImageRectOffset = rectOff
				end
			end
		end
	end

	local u1 = (now * 14) % 128
	local v1 = (now * 22) % 128
	local u2 = (128 - (now * 19) % 128) % 128
	local v2 = (now * 31) % 128
	for part, anim in endPortalAnims do
		if not part.Parent then
			endPortalAnims[part] = nil
		elseif (part.Position - camPos).Magnitude <= PORTAL_ANIM_RANGE then
			local o1 = Vector2.new(u1, v1)
			local o2 = Vector2.new(u2, v2)
			anim.l1.ImageRectOffset = o1
			anim.l2.ImageRectOffset = o2
			anim.b1.ImageRectOffset = o1
			anim.b2.ImageRectOffset = o2
		end
	end

	-- WindChargeModel.setupAnim: counter-rotating core (-320 deg/s) & wind swirl (+320 deg/s)
	local wcBaseYaw = math.rad(-45)
	for anchor, rig in windChargeRigs do
		if not anchor.Parent then
			windChargeRigs[anchor] = nil
		else
			rig.spin += dt * math.rad(320)
			local pos = anchor.Position
			rig.core.CFrame = CFrame.new(pos) * CFrame.Angles(0, -rig.spin, 0)
			local windCf = CFrame.new(pos) * CFrame.Angles(0, wcBaseYaw + rig.spin, 0)
			rig.mid.CFrame = windCf
			rig.outer.CFrame = windCf
		end
	end

	local spawnerTilt = CFrame.Angles(math.rad(-30), 0, 0)
	for spPart, vis in spawnerVisuals do
		if not spPart.Parent then
			clearSpawnerVisual(spPart)
			continue
		end
		local active = (spPart.Position - camPos).Magnitude <= SPAWNER_VIEW_RANGE
		vis.flame.Enabled = active
		vis.smoke.Enabled = active
		if active then
			vis.spin = (vis.spin + dt * 2.8) % (math.pi * 2)
			local baseCf = CFrame.new(spPart.Position - Vector3.new(0, BSIZE * 0.08, 0))
				* CFrame.Angles(0, vis.spin, 0)
				* spawnerTilt
			for _, entry in vis.parts do
				if entry.part.Parent then
					entry.part.CFrame = baseCf * entry.rel
				end
			end
		end
	end

	local beaconTicks = os.clock() * 20
	local spinRad = math.rad(beaconTicks * 2.25 - 45)
	local scrollV = -((beaconTicks * 0.2) % 1) * BSIZE
	local spinCf = CFrame.Angles(0, spinRad, 0)
	for anchor, rig in beaconRigs do
		if not anchor.Parent then
			clearBeaconVisual(anchor)
			continue
		end
		local active = (anchor.Position - camPos).Magnitude <= BEACON_VIEW_RANGE
		for _, seg in rig.segments do
			seg.inner.Transparency = if active then 0.22 else 1
			seg.outer.Transparency = if active then 0.85 else 1
			if active then
				seg.inner.CFrame = CFrame.new(anchor.Position + Vector3.new(0, seg.yCenterOffset, 0)) * spinCf
				for _, tex in seg.texs do
					tex.Transparency = 0.15
					tex.OffsetStudsV = scrollV
				end
			else
				for _, tex in seg.texs do
					tex.Transparency = 1
				end
			end
		end
	end

	local mobsFolder = workspace:FindFirstChild("Mobs")
	if mobsFolder then
		for _, mob in mobsFolder:GetChildren() do
			if not mob:IsA("Model") then
				continue
			end
			local root = mob:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (root.Position - camPos).Magnitude > 120 then
				continue
			end

			local onFire = mob:GetAttribute("OnFire") == true
			local hurtAttr = mob:GetAttribute("LastHurtTime")
			local lastHurt = if type(hurtAttr) == "number" then hurtAttr else 0
			McSound.syncEntityVisualState(mob, onFire, lastHurt, serverNow, true)

			local isFlying = mob:GetAttribute("IsFlying") == true
			local inFluid = mob:GetAttribute("InWater") == true or mob:GetAttribute("InLava") == true
			local vel = root.AssemblyLinearVelocity
			local horzSpeed = Vector2.new(vel.X, vel.Z).Magnitude
			local animSpeed = if isFlying then math.max(vel.Magnitude, 4.5) else horzSpeed
			local moving = animSpeed > 0.5 or inFluid
			local targetAmp = if inFluid
				then math.clamp(math.max(horzSpeed, 4.5) / 8, 0.55, 1.05)
				elseif isFlying then math.clamp(animSpeed / 10, 0.65, 1.05)
				elseif horzSpeed > 0.5 then math.clamp(horzSpeed / 9, 0.25, 1)
				else 0
			local prevAmp = mobAmps[mob] or 0
			local amp = prevAmp + (targetAmp - prevAmp) * math.min(1, dt * 10)
			mobAmps[mob] = amp

			local phase = mobPhases[mob] or 0
			if moving then
				local swimRate = if inFluid then math.max(horzSpeed, 4.5) * 1.4 else animSpeed * 0.9
				phase += dt * swimRate
				mobPhases[mob] = phase
			end
			local legSwing = math.sin(phase) * (if inFluid then 0.85 else 0.65) * amp
			local armOutZ = if inFluid then 0.35 + math.sin(phase * 0.5) * 0.15 else 0
			local wingRate = if isFlying then 13 else 8

			for _, j in root:GetChildren() do
				if not j:IsA("Motor6D") or not j.Part1 then
					continue
				end
				local role = j.Part1:GetAttribute("SwingRole")
				if role == "legA" then
					j.Transform = CFrame.Angles(legSwing, 0, 0)
				elseif role == "legB" then
					j.Transform = CFrame.Angles(-legSwing, 0, 0)
				elseif role == "armA" then
					j.Transform = CFrame.Angles(legSwing * (if inFluid then 0.95 else 0.45) + math.sin(now * 2.2) * 0.05, 0, armOutZ)
				elseif role == "armB" then
					j.Transform = CFrame.Angles(-legSwing * (if inFluid then 0.95 else 0.45) - math.sin(now * 2.2) * 0.05, 0, -armOutZ)
				elseif role == "spiderA" then
					j.Transform = CFrame.Angles(0, math.sin(phase * (if inFluid then 1.8 else 1.4)) * 0.35 * amp, 0)
				elseif role == "spiderB" then
					j.Transform = CFrame.Angles(0, -math.sin(phase * (if inFluid then 1.8 else 1.4)) * 0.35 * amp, 0)
				elseif role == "wingL" then
					j.Transform = CFrame.Angles(0, 0, -(0.08 + math.abs(math.sin(now * wingRate)) * (0.45 * amp + 0.04)))
				elseif role == "wingR" then
					j.Transform = CFrame.Angles(0, 0, 0.08 + math.abs(math.sin(now * wingRate)) * (0.45 * amp + 0.04))
				elseif role == "tail" then
					j.Transform = CFrame.Angles(0, math.sin(now * (if inFluid then 9 else 4)) * 0.22, 0)
				end
			end
		end
	end

	for _, p in Players:GetPlayers() do
		local char = p.Character
		if not char then
			continue
		end
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (root.Position - camPos).Magnitude > 160 then
			continue
		end

		local onFire = char:GetAttribute("OnFire") == true or p:GetAttribute("OnFire") == true
		local hurtAttr = char:GetAttribute("LastHurtTime") or p:GetAttribute("LastHurtTime")
		local lastHurt = if type(hurtAttr) == "number" then hurtAttr else 0
		McSound.syncEntityVisualState(char, onFire, lastHurt, serverNow, p ~= localPlayer)
	end
end)
