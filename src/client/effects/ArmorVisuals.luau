--!strict
-- Renders Minecraft armor tailored to any Roblox avatar's limb shapes (R15 MeshParts / R6)
-- and clones/poses live Roblox characters for ViewportFrame inventory previews.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)

local ArmorVisuals = {}

export type EquippedArmor = {
	helmet: number?,
	chestplate: number?,
	leggings: number?,
	boots: number?,
	mainhand: number?,
	offhand: number?,
}

type TierStyle = {
	base: Color3,
	trim: Color3,
	material: Enum.Material,
	reflectance: number,
}

local rgb = Color3.fromRGB
local TIER_STYLES: { [string]: TierStyle } = {
	leather = { base = rgb(160, 101, 64), trim = rgb(104, 64, 38), material = Enum.Material.Fabric, reflectance = 0 },
	chainmail = { base = rgb(156, 164, 174), trim = rgb(94, 102, 112), material = Enum.Material.DiamondPlate, reflectance = 0.05 },
	iron = { base = rgb(216, 220, 226), trim = rgb(148, 154, 164), material = Enum.Material.Metal, reflectance = 0.14 },
	golden = { base = rgb(246, 210, 62), trim = rgb(196, 138, 22), material = Enum.Material.Metal, reflectance = 0.22 },
	diamond = { base = rgb(78, 224, 228), trim = rgb(36, 158, 168), material = Enum.Material.SmoothPlastic, reflectance = 0.08 },
	netherite = { base = rgb(76, 68, 72), trim = rgb(48, 42, 46), material = Enum.Material.Metal, reflectance = 0.1 },
	turtle = { base = rgb(64, 172, 82), trim = rgb(38, 118, 48), material = Enum.Material.SmoothPlastic, reflectance = 0.04 },
}

local function resolveStyle(itemId: number?): TierStyle?
	if not itemId or itemId <= 0 then
		return nil
	end
	local def = InventoryTypes.Items[itemId]
	if not def or not def.armorSlot then
		return nil
	end
	local mat = string.match(def.name, "^([a-z]+)_")
	if mat and TIER_STYLES[mat] then
		return TIER_STYLES[mat]
	end
	return {
		base = def.iconColor,
		trim = def.iconColor:Lerp(rgb(20, 20, 20), 0.35),
		material = Enum.Material.SmoothPlastic,
		reflectance = 0.05,
	}
end

local function configureArmorPart(
	part: BasePart,
	hostLimb: BasePart,
	styleColor: Color3,
	material: Enum.Material,
	reflectance: number,
	localOffset: Vector3,
	localRot: CFrame?
)
	part.Color = styleColor
	part.Material = material
	part.Reflectance = reflectance
	part.Transparency = 0
	part.LocalTransparencyModifier = hostLimb.LocalTransparencyModifier
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Massless = true
	part.Anchored = false
	part.CFrame = hostLimb.CFrame * CFrame.new(localOffset) * (localRot or CFrame.identity)

	local wc = Instance.new("WeldConstraint")
	wc.Part0 = hostLimb
	wc.Part1 = part
	wc.Parent = part

	-- Mirror first-person / camera LocalTransparencyModifier changes automatically.
	hostLimb:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
		if part.Parent then
			part.LocalTransparencyModifier = hostLimb.LocalTransparencyModifier
		end
	end)
end

-- Clone a MeshPart/Part limb cleanly so armor follows the exact contours of any Roblox bundle/skin.
local function attachSkinShell(
	folder: Folder,
	limb: BasePart?,
	suffix: string,
	scaleMul: Vector3,
	addPad: Vector3,
	localOffset: Vector3,
	color: Color3,
	material: Enum.Material,
	reflectance: number
)
	if not limb then
		return
	end
	local shell: BasePart
	if limb:IsA("MeshPart") then
		local ok, cloned = pcall(function()
			return limb:Clone()
		end)
		if ok and cloned and cloned:IsA("MeshPart") then
			for _, child in cloned:GetChildren() do
				child:Destroy()
			end
			cloned.TextureID = ""
			cloned.Size = limb.Size * scaleMul + addPad
			shell = cloned
		else
			local p = Instance.new("Part")
			p.Size = limb.Size * scaleMul + addPad
			shell = p
		end
	else
		local p = Instance.new("Part")
		p.Size = limb.Size * scaleMul + addPad
		local srcMesh = limb:FindFirstChildOfClass("SpecialMesh")
		if srcMesh then
			local m = srcMesh:Clone()
			m.TextureId = ""
			m.Scale = srcMesh.Scale * scaleMul
			m.Parent = p
		end
		shell = p
	end

	shell.Name = "_Armor_" .. suffix
	configureArmorPart(shell, limb, color, material, reflectance, localOffset)
	shell.Parent = folder
end

local function attachBoxPiece(
	folder: Folder,
	hostLimb: BasePart,
	suffix: string,
	size: Vector3,
	localOffset: Vector3,
	color: Color3,
	material: Enum.Material,
	reflectance: number,
	localRot: CFrame?
): Part
	local p = Instance.new("Part")
	p.Name = "_Armor_" .. suffix
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	configureArmorPart(p, hostLimb, color, material, reflectance, localOffset, localRot)
	p.Parent = folder
	return p
end

-- Build open-face helmet scaled proportionally to any skin's Head dimensions so eyes stay visible.
local function buildHelmet(folder: Folder, character: Model, style: TierStyle, isTurtle: boolean)
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local s = head.Size
	local w, h, d = s.X, s.Y, s.Z

	-- Crown cap sculpted using Head's own silhouette when Head is a MeshPart/SpecialMesh
	attachSkinShell(
		folder,
		head,
		"HelmetCrown",
		Vector3.new(1.10, 0.34, 1.10),
		Vector3.new(0.06, 0.04, 0.06),
		Vector3.new(0, h * 0.36, 0),
		style.base,
		style.material,
		style.reflectance
	)
	-- Front brow trim (leaves eyes/mouth clear on -Z front)
	attachBoxPiece(
		folder,
		head,
		"HelmetBrow",
		Vector3.new(w * 1.04 + 0.08, math.max(0.12, h * 0.13), 0.12),
		Vector3.new(0, h * 0.29, -(d * 0.46 + 0.04)),
		style.trim,
		style.material,
		style.reflectance
	)
	if isTurtle then
		attachBoxPiece(
			folder,
			head,
			"TurtleCrest",
			Vector3.new(w * 0.55, math.max(0.10, h * 0.11), d * 0.92),
			Vector3.new(0, h * 0.53, d * 0.02),
			style.trim,
			style.material,
			style.reflectance
		)
	else
		attachBoxPiece(
			folder,
			head,
			"HelmetNoseGuard",
			Vector3.new(math.max(0.10, w * 0.12), math.max(0.12, h * 0.15), 0.09),
			Vector3.new(0, h * 0.17, -(d * 0.48 + 0.04)),
			style.trim,
			style.material,
			style.reflectance
		)
	end
	-- Left, right & back temple/neck guards hugging Head size
	local sideW = 0.10
	attachBoxPiece(
		folder,
		head,
		"HelmetSideL",
		Vector3.new(sideW, h * 0.72, d * 0.66),
		Vector3.new(-(w * 0.49 + 0.03), h * 0.05, d * 0.15),
		style.base,
		style.material,
		style.reflectance
	)
	attachBoxPiece(
		folder,
		head,
		"HelmetSideR",
		Vector3.new(sideW, h * 0.72, d * 0.66),
		Vector3.new(w * 0.49 + 0.03, h * 0.05, d * 0.15),
		style.base,
		style.material,
		style.reflectance
	)
	attachBoxPiece(
		folder,
		head,
		"HelmetBack",
		Vector3.new(w * 1.02 + 0.08, h * 0.76, 0.11),
		Vector3.new(0, h * 0.04, d * 0.48 + 0.04),
		style.base,
		style.material,
		style.reflectance
	)
end

local function part(character: Model, name: string): BasePart?
	local inst = character:FindFirstChild(name)
	return if inst and inst:IsA("BasePart") then inst else nil
end

local function buildChestplate(folder: Folder, character: Model, style: TierStyle, isR15: boolean)
	if isR15 then
		local ut = part(character, "UpperTorso")
		attachSkinShell(folder, ut, "ChestTorso", Vector3.new(1.09, 1.04, 1.12), Vector3.new(0.03, 0.02, 0.03), Vector3.zero, style.base, style.material, style.reflectance)
		if ut then
			-- Trim band along lower chest / belt line
			attachSkinShell(
				folder,
				ut,
				"ChestTrim",
				Vector3.new(1.11, 0.16, 1.14),
				Vector3.new(0.03, 0.02, 0.03),
				Vector3.new(0, -ut.Size.Y * 0.39, 0),
				style.trim,
				style.material,
				style.reflectance
			)
		end
		attachSkinShell(folder, part(character, "LeftUpperArm"), "ChestArmL", Vector3.new(1.11, 1.03, 1.11), Vector3.new(0.02, 0.02, 0.02), Vector3.zero, style.base, style.material, style.reflectance)
		attachSkinShell(folder, part(character, "RightUpperArm"), "ChestArmR", Vector3.new(1.11, 1.03, 1.11), Vector3.new(0.02, 0.02, 0.02), Vector3.zero, style.base, style.material, style.reflectance)
	else
		local torso = part(character, "Torso")
		if torso then
			attachBoxPiece(folder, torso, "ChestTorso", Vector3.new(torso.Size.X + 0.12, torso.Size.Y * 0.78, torso.Size.Z + 0.12), Vector3.new(0, torso.Size.Y * 0.11, 0), style.base, style.material, style.reflectance)
		end
		for _, armName in { "Left Arm", "Right Arm" } do
			local arm = part(character, armName)
			if arm then
				attachBoxPiece(folder, arm, armName .. "_Chest", Vector3.new(arm.Size.X + 0.10, arm.Size.Y * 0.56, arm.Size.Z + 0.10), Vector3.new(0, arm.Size.Y * 0.22, 0), style.base, style.material, style.reflectance)
			end
		end
	end
end

local function buildElytraWings(folder: Folder, character: Model, isR15: boolean, gliding: boolean)
	local anchor = part(character, if isR15 then "UpperTorso" else "Torso")
	if not anchor then return end
	local col = Color3.fromRGB(110, 112, 128)
	local spreadAngle = if gliding then math.rad(38) else math.rad(10)
	local span = if gliding then 1.05 else 0.72
	for _, side in { -1, 1 } do
		attachBoxPiece(
			folder,
			anchor,
			if side < 0 then "ElytraWingL" else "ElytraWingR",
			Vector3.new(0.85 * span, 2.35, 0.14),
			Vector3.new(side * (0.45 + spreadAngle * 0.65), -0.45, 0.56),
			col,
			Enum.Material.SmoothPlastic,
			0.05
		)
	end
end

local function buildLeggings(folder: Folder, character: Model, style: TierStyle, isR15: boolean)
	if isR15 then
		local lt = part(character, "LowerTorso")
		attachSkinShell(folder, lt, "LegsWaist", Vector3.new(1.07, 1.05, 1.09), Vector3.new(0.02, 0.02, 0.02), Vector3.zero, style.trim, style.material, style.reflectance)
		attachSkinShell(folder, part(character, "LeftUpperLeg"), "LegUL", Vector3.new(1.07, 1.02, 1.07), Vector3.new(0.02, 0.01, 0.02), Vector3.zero, style.base, style.material, style.reflectance)
		attachSkinShell(folder, part(character, "RightUpperLeg"), "LegUR", Vector3.new(1.07, 1.02, 1.07), Vector3.new(0.02, 0.01, 0.02), Vector3.zero, style.base, style.material, style.reflectance)
		attachSkinShell(folder, part(character, "LeftLowerLeg"), "LegLL", Vector3.new(1.05, 1.01, 1.05), Vector3.new(0.01, 0.01, 0.01), Vector3.zero, style.base, style.material, style.reflectance)
		attachSkinShell(folder, part(character, "RightLowerLeg"), "LegLR", Vector3.new(1.05, 1.01, 1.05), Vector3.new(0.01, 0.01, 0.01), Vector3.zero, style.base, style.material, style.reflectance)
	else
		local torso = part(character, "Torso")
		if torso then
			attachBoxPiece(folder, torso, "LegsWaist", Vector3.new(torso.Size.X + 0.10, torso.Size.Y * 0.28, torso.Size.Z + 0.10), Vector3.new(0, -torso.Size.Y * 0.36, 0), style.trim, style.material, style.reflectance)
		end
		for _, legName in { "Left Leg", "Right Leg" } do
			local leg = part(character, legName)
			if leg then
				attachBoxPiece(folder, leg, legName .. "_Legs", Vector3.new(leg.Size.X + 0.08, leg.Size.Y * 0.68, leg.Size.Z + 0.08), Vector3.new(0, leg.Size.Y * 0.16, 0), style.base, style.material, style.reflectance)
			end
		end
	end
end

local function buildBoots(folder: Folder, character: Model, style: TierStyle, isR15: boolean)
	if isR15 then
		for _, pair in { { "LeftFoot", "LeftLowerLeg", "BootL" }, { "RightFoot", "RightLowerLeg", "BootR" } } do
			local foot = part(character, pair[1])
			local lowerLeg = part(character, pair[2])
			attachSkinShell(folder, foot, pair[3] .. "Foot", Vector3.new(1.13, 1.12, 1.11), Vector3.new(0.03, 0.02, 0.03), Vector3.zero, style.base, style.material, style.reflectance)
			if lowerLeg then
				attachSkinShell(
					folder,
					lowerLeg,
					pair[3] .. "Shin",
					Vector3.new(1.13, 0.56, 1.13),
					Vector3.new(0.03, 0.02, 0.03),
					Vector3.new(0, -lowerLeg.Size.Y * 0.22, 0),
					style.base,
					style.material,
					style.reflectance
				)
				attachSkinShell(
					folder,
					lowerLeg,
					pair[3] .. "Cuff",
					Vector3.new(1.15, 0.15, 1.15),
					Vector3.new(0.03, 0.01, 0.03),
					Vector3.new(0, 0, 0),
					style.trim,
					style.material,
					style.reflectance
				)
			end
		end
	else
		for _, legName in { "Left Leg", "Right Leg" } do
			local leg = part(character, legName)
			if leg then
				attachBoxPiece(folder, leg, legName .. "_Boot", Vector3.new(leg.Size.X + 0.14, leg.Size.Y * 0.36, leg.Size.Z + 0.14), Vector3.new(0, -leg.Size.Y * 0.32, 0), style.base, style.material, style.reflectance)
			end
		end
	end
end

local HELD_LIGHT_SPECS: { [string]: { color: Color3, range: number, brightness: number } } = {
	torch = { color = rgb(255, 196, 112), range = 28, brightness = 1.65 },
	soul_torch = { color = rgb(102, 232, 255), range = 22, brightness = 1.35 },
	redstone_torch = { color = rgb(255, 68, 52), range = 16, brightness = 1.0 },
	lantern = { color = rgb(255, 204, 124), range = 30, brightness = 1.75 },
	soul_lantern = { color = rgb(102, 232, 255), range = 22, brightness = 1.35 },
	glowstone = { color = rgb(255, 218, 132), range = 30, brightness = 1.7 },
	shroomlight = { color = rgb(255, 184, 108), range = 30, brightness = 1.7 },
	sea_lantern = { color = rgb(196, 245, 240), range = 30, brightness = 1.7 },
	jack_o_lantern = { color = rgb(255, 190, 96), range = 28, brightness = 1.6 },
	lava_bucket = { color = rgb(255, 132, 38), range = 26, brightness = 1.5 },
}

local HANDHELD_ITEM_NAMES: { [string]: boolean } = {
	bow = true,
	crossbow = true,
	trident = true,
	fishing_rod = true,
	mace = true,
	stick = true,
	blaze_rod = true,
	breeze_rod = true,
	torch = true,
	soul_torch = true,
	redstone_torch = true,
	carrot_on_a_stick = true,
	warped_fungus_on_a_stick = true,
	brush = true,
	spyglass = true,
	debug_stick = true,
	shears = true,
	flint_and_steel = true,
}

local function syncShapeSubPartTransparency(heldPart: BasePart, hostLimb: BasePart)
	local subs: { BasePart } = {}
	for _, ch in heldPart:GetChildren() do
		if ch:IsA("BasePart") then
			ch.LocalTransparencyModifier = hostLimb.LocalTransparencyModifier
			table.insert(subs, ch)
		end
	end
	if #subs == 0 then
		return
	end
	hostLimb:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
		local mod = hostLimb.LocalTransparencyModifier
		for _, sub in subs do
			if sub.Parent then
				sub.LocalTransparencyModifier = mod
			end
		end
	end)
end

local function buildHeldItem(folder: Folder, character: Model, itemId: number?, isOffhand: boolean, isR15: boolean)
	if not itemId or itemId <= 0 then
		return
	end
	local def = InventoryTypes.Items[itemId]
	if not def then
		return
	end

	local handPart: BasePart? = if isR15
		then (part(character, if isOffhand then "LeftHand" else "RightHand") or part(character, if isOffhand then "LeftLowerArm" else "RightLowerArm"))
		else part(character, if isOffhand then "Left Arm" else "Right Arm")
	if not handPart then
		return
	end

	local tag = if isOffhand then "Offhand" else "Mainhand"
	local sideSign = if isOffhand then -1 else 1
	local gripY = if isR15 then -handPart.Size.Y * 0.35 else -handPart.Size.Y * 0.45
	local inViewport = character:FindFirstAncestorOfClass("ViewportFrame") ~= nil

	if def.name == "shield" then
		-- 3D Minecraft Shield (wooden board + iron rim)
		local boardOffset = Vector3.new(sideSign * (handPart.Size.X * 0.52 + 0.08), gripY + 0.15, -0.28)
		local boardRot = CFrame.Angles(0, sideSign * math.rad(12), 0)
		local board = attachBoxPiece(
			folder,
			handPart,
			tag .. "_ShieldBoard",
			Vector3.new(0.12, 1.76, 0.98),
			boardOffset,
			rgb(138, 96, 52),
			Enum.Material.WoodPlanks,
			0,
			boardRot
		)
		local trim = attachBoxPiece(
			folder,
			handPart,
			tag .. "_ShieldTrim",
			Vector3.new(0.14, 1.82, 1.04),
			boardOffset + Vector3.new(-sideSign * 0.01, 0, 0),
			rgb(168, 174, 182),
			Enum.Material.Metal,
			0.12,
			boardRot
		)
		local boss = attachBoxPiece(
			folder,
			handPart,
			tag .. "_ShieldBoss",
			Vector3.new(0.16, 0.28, 0.28),
			boardOffset + Vector3.new(sideSign * 0.02, 0.10, 0),
			rgb(204, 210, 218),
			Enum.Material.Metal,
			0.18,
			boardRot
		)
		if McTexturePack.isAvailable() then
			local plankDef = BlockData.ByName["oak_planks"]
			if plankDef then
				McTexturePack.applyBlockTextures(board, plankDef.id)
			end
			local ironDef = BlockData.ByName["iron_block"]
			if ironDef then
				McTexturePack.applyBlockTextures(trim, ironDef.id)
				McTexturePack.applyBlockTextures(boss, ironDef.id)
			end
		end
		return
	end

	local lightSpec = HELD_LIGHT_SPECS[def.name]

	if McTexturePack.isAvailable() then
		local is3dBlock = McTexturePack.isItem3dBlock(itemId)
		local isHandheld = not is3dBlock and (def.toolType ~= nil or HANDHELD_ITEM_NAMES[def.name] == true)
		local itemSize: Vector3
		local itemOffset: Vector3
		local itemRot: CFrame
		if is3dBlock then
			itemSize = Vector3.new(0.54, 0.54, 0.54)
			itemOffset = Vector3.new(0, gripY, -0.38)
			itemRot = CFrame.Angles(math.rad(-18), math.rad(25), 0)
		elseif isHandheld then
			itemSize = Vector3.new(1.05, 1.05, 0.05)
			itemOffset = Vector3.new(0, gripY + 0.14, -0.52)
			itemRot = CFrame.Angles(0, sideSign * math.rad(90), math.rad(-12))
		else
			itemSize = Vector3.new(0.66, 0.66, 0.05)
			itemOffset = Vector3.new(0, gripY + 0.04, -0.40)
			itemRot = CFrame.Angles(math.rad(-15), sideSign * math.rad(25), 0)
		end

		local heldPart = attachBoxPiece(
			folder,
			handPart,
			tag .. "_HeldItem",
			itemSize,
			itemOffset,
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic,
			0,
			itemRot
		)
		local appliedMode = McTexturePack.applyHeldItemTextures(heldPart, itemId)
		if appliedMode then
			syncShapeSubPartTransparency(heldPart, handPart)
			if lightSpec and not inViewport then
				local pl = Instance.new("PointLight")
				pl.Color = lightSpec.color
				pl.Range = lightSpec.range
				pl.Brightness = lightSpec.brightness
				pl.Shadows = false
				pl.Parent = heldPart
			end
			return
		end
		heldPart:Destroy()
	end

	if def.name == "totem_of_undying" then
		-- 3D Golden Totem of Undying with wings and emerald eyes
		local baseOff = Vector3.new(0, gripY, -0.35)
		local rot = CFrame.Angles(math.rad(-20), 0, 0)
		attachBoxPiece(folder, handPart, tag .. "_TotemBody", Vector3.new(0.32, 0.68, 0.24), baseOff, rgb(242, 202, 58), Enum.Material.Metal, 0.22, rot)
		attachBoxPiece(folder, handPart, tag .. "_TotemWings", Vector3.new(0.72, 0.22, 0.14), baseOff + Vector3.new(0, 0.04, 0), rgb(224, 178, 42), Enum.Material.Metal, 0.18, rot)
		attachBoxPiece(folder, handPart, tag .. "_TotemEyes", Vector3.new(0.24, 0.10, 0.26), baseOff + Vector3.new(0, 0.18, 0), rgb(46, 214, 92), Enum.Material.Neon, 0, rot)
		return
	end

	if def.name == "torch" or def.name == "soul_torch" or def.name == "redstone_torch" then
		local stickOff = Vector3.new(0, gripY + 0.05, -0.38)
		local rot = CFrame.Angles(math.rad(-32), 0, 0)
		attachBoxPiece(folder, handPart, tag .. "_TorchStick", Vector3.new(0.16, 0.78, 0.16), stickOff, rgb(126, 92, 52), Enum.Material.Wood, 0, rot)
		local tipColor = if lightSpec then lightSpec.color else rgb(255, 200, 96)
		local tip = attachBoxPiece(
			folder,
			handPart,
			tag .. "_TorchFlame",
			Vector3.new(0.20, 0.22, 0.20),
			stickOff + Vector3.new(0, 0.34, -0.22),
			tipColor,
			Enum.Material.Neon,
			0,
			rot
		)
		if lightSpec and not inViewport then
			local pl = Instance.new("PointLight")
			pl.Color = lightSpec.color
			pl.Range = lightSpec.range
			pl.Brightness = lightSpec.brightness
			pl.Shadows = false
			pl.Parent = tip
		end
		return
	end

	if def.toolType ~= nil or def.name == "trident" or def.name == "bow" then
		local rot = CFrame.Angles(math.rad(-42), 0, 0)
		local handleOff = Vector3.new(0, gripY, -0.45)
		attachBoxPiece(folder, handPart, tag .. "_ToolHandle", Vector3.new(0.14, 0.82, 0.14), handleOff, rgb(122, 88, 48), Enum.Material.Wood, 0, rot)
		attachBoxPiece(
			folder,
			handPart,
			tag .. "_ToolHead",
			if def.toolType == "sword" then Vector3.new(0.12, 0.96, 0.26) else Vector3.new(0.22, 0.32, 0.62),
			handleOff + Vector3.new(0, 0.42, -0.34),
			def.iconColor,
			Enum.Material.Metal,
			0.12,
			rot
		)
		return
	end

	local itemSize = if def.blockId then Vector3.new(0.52, 0.52, 0.52) else Vector3.new(0.16, 0.46, 0.46)
	local heldPart = attachBoxPiece(
		folder,
		handPart,
		tag .. "_HeldItem",
		itemSize,
		Vector3.new(0, gripY, -0.38),
		def.iconColor,
		if lightSpec then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		0.02,
		CFrame.Angles(math.rad(-18), math.rad(25), 0)
	)
	if lightSpec and not inViewport then
		local pl = Instance.new("PointLight")
		pl.Color = lightSpec.color
		pl.Range = lightSpec.range
		pl.Brightness = lightSpec.brightness
		pl.Shadows = false
		pl.Parent = heldPart
	end
end

function ArmorVisuals.applyArmor(character: Model, equipped: EquippedArmor)
	local old = character:FindFirstChild("_McArmor")
	if old then
		old:Destroy()
	end
	if not (equipped.helmet or equipped.chestplate or equipped.leggings or equipped.boots or equipped.mainhand or equipped.offhand) then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "_McArmor"
	folder.Parent = character

	local isR15 = character:FindFirstChild("UpperTorso") ~= nil

	local helmStyle = resolveStyle(equipped.helmet)
	if helmStyle then
		local hDef = if equipped.helmet then InventoryTypes.Items[equipped.helmet] else nil
		buildHelmet(folder, character, helmStyle, hDef ~= nil and hDef.name == "turtle_helmet")
	end

	if equipped.chestplate and InventoryTypes.isElytra(equipped.chestplate) then
		buildElytraWings(folder, character, isR15, character:GetAttribute("IsGliding") == true)
	else
		local chestStyle = resolveStyle(equipped.chestplate)
		if chestStyle then
			buildChestplate(folder, character, chestStyle, isR15)
		end
	end

	local legsStyle = resolveStyle(equipped.leggings)
	if legsStyle then
		buildLeggings(folder, character, legsStyle, isR15)
	end

	local bootsStyle = resolveStyle(equipped.boots)
	if bootsStyle then
		buildBoots(folder, character, bootsStyle, isR15)
	end

	buildHeldItem(folder, character, equipped.mainhand, false, isR15)
	buildHeldItem(folder, character, equipped.offhand, true, isR15)
end

function ArmorVisuals.cloneCharacterForPreview(sourceChar: Model): Model?
	local wasArch = sourceChar.Archivable
	sourceChar.Archivable = true
	local ok, clone = pcall(function()
		return sourceChar:Clone()
	end)
	sourceChar.Archivable = wasArch
	if not ok or not clone or not clone:IsA("Model") then
		return nil
	end

	for _, name in { "_McArmor", "_McHurtTint" } do
		local found = clone:FindFirstChild(name)
		if found then
			found:Destroy()
		end
	end

	for _, desc in clone:GetDescendants() do
		if
			desc:IsA("Script")
			or desc:IsA("LocalScript")
			or desc:IsA("Sound")
			or desc:IsA("Animator")
			or desc:IsA("Highlight")
			or desc:IsA("Fire")
			or desc:IsA("ParticleEmitter")
			or desc:IsA("PointLight")
			or desc:IsA("BillboardGui")
			or desc:IsA("ForceField")
		then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			desc.LocalTransparencyModifier = 0
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.CastShadow = false
		elseif desc:IsA("Decal") then
			desc.LocalTransparencyModifier = 0
		elseif desc:IsA("Motor6D") or desc:IsA("AnimationConstraint") then
			(desc :: any).Transform = CFrame.identity
		end
	end

	local hum = clone:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	local hrp = clone:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		hrp.Transparency = 1
		hrp.Anchored = true
		clone.PrimaryPart = hrp
	end

	return clone
end

local function readPlayerEquipped(player: Player): EquippedArmor
	local function getNum(attr: string): number?
		local v = player:GetAttribute(attr)
		return if type(v) == "number" and v > 0 then v else nil
	end
	return {
		helmet = getNum("ArmorSlot37"),
		chestplate = getNum("ArmorSlot38"),
		leggings = getNum("ArmorSlot39"),
		boots = getNum("ArmorSlot40"),
		mainhand = getNum("MainHandItemId"),
		offhand = getNum("OffhandItemId"),
	}
end

local hookedWorldPlayers: { [Player]: boolean } = {}
local worldSyncStarted = false

function ArmorVisuals.syncWorldPlayer(player: Player)
	local char = player.Character
	if char and char.Parent then
		ArmorVisuals.applyArmor(char, readPlayerEquipped(player))
	end
end

function ArmorVisuals.initWorldSync()
	if worldSyncStarted then
		return
	end
	worldSyncStarted = true

	local function hookPlayer(p: Player)
		if hookedWorldPlayers[p] then
			return
		end
		hookedWorldPlayers[p] = true
		for _, attr in { "ArmorSlot37", "ArmorSlot38", "ArmorSlot39", "ArmorSlot40", "MainHandItemId", "OffhandItemId" } do
			p:GetAttributeChangedSignal(attr):Connect(function()
				ArmorVisuals.syncWorldPlayer(p)
			end)
		end
		p.CharacterAdded:Connect(function()
			task.wait(0.25)
			ArmorVisuals.syncWorldPlayer(p)
		end)
		p.CharacterAppearanceLoaded:Connect(function()
			task.defer(ArmorVisuals.syncWorldPlayer, p)
		end)
		if p.Character then
			task.defer(ArmorVisuals.syncWorldPlayer, p)
		end
	end

	for _, p in Players:GetPlayers() do
		hookPlayer(p)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	Players.PlayerRemoving:Connect(function(p)
		hookedWorldPlayers[p] = nil
	end)
end

return ArmorVisuals
