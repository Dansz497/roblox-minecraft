--!strict
-- Reusable mob builder, AI controller, and spawn-egg spawner for all Minecraft mobs.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local FlammabilityData = require(ReplicatedStorage.Shared.data.FlammabilityData)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local MobAIService = require(script.Parent.MobAIService)
local MobModels = require(ReplicatedStorage.Shared.data.MobModels)
local PlayerStats = require(script.Parent.Parent.players.PlayerStats)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)
local WorldApi = require(script.Parent.Parent.world.WorldApi)

local function catId(name: string, fallback: number): number
	local def = InventoryTypes.ByName[name]
	return if def then def.id else fallback
end

type MobShape = "pig" | "cow" | "zombie" | "creeper" | "biped" | "quadruped" | "cube" | "small"

type MobSpec = {
	kind: string,
	shape: MobShape,
	hostile: boolean,
	burnsInSun: boolean?,
	hp: number,
	speed: number,
	damage: number,
	bodySize: Vector3,
	bodyColor: Color3,
	headColor: Color3,
}

local BSIZE = McConstants.BLOCK_SIZE
local MAX_PASSIVE = 8
local MAX_HOSTILE = 6
local MAX_TOTAL_MOBS = 100
local rgb = Color3.fromRGB

local mobsFolder = workspace:FindFirstChild("Mobs") :: Folder?
if not mobsFolder then
	mobsFolder = Instance.new("Folder")
	mobsFolder.Name = "Mobs"
	mobsFolder.Parent = workspace
end

local function makeSpec(
	kind: string,
	shape: MobShape,
	hostile: boolean,
	hp: number,
	speed: number,
	damage: number,
	bodySize: Vector3,
	bodyColor: Color3,
	headColor: Color3,
	burnsInSun: boolean?
): MobSpec
	return {
		kind = kind,
		shape = shape,
		hostile = hostile,
		burnsInSun = burnsInSun,
		hp = hp,
		speed = speed,
		damage = damage,
		bodySize = bodySize,
		bodyColor = bodyColor,
		headColor = headColor,
	}
end

local CORE_SIZE_PIG = Vector3.new(2.2, 2.2, 3.2)
local CORE_SIZE_COW = Vector3.new(2.4, 2.8, 3.6)
local CORE_SIZE_BIPED = Vector3.new(2.0, 4.4, 1.2)
local CORE_SIZE_CREEPER = Vector3.new(1.8, 4.2, 1.8)
local SIZE_SMALL = Vector3.new(1.5, 1.6, 1.8)
local SIZE_TALL = Vector3.new(2.0, 6.2, 1.4)
local SIZE_CUBE = Vector3.new(2.8, 2.8, 2.8)
local SIZE_GIANT = Vector3.new(3.2, 5.8, 2.2)

local MOB_SPECS: { [string]: MobSpec } = {
	-- Core textured mobs
	pig = makeSpec("Pig", "pig", false, 10, 9, 0, CORE_SIZE_PIG, rgb(240, 165, 175), rgb(245, 175, 185)),
	cow = makeSpec("Cow", "cow", false, 10, 8, 0, CORE_SIZE_COW, rgb(88, 60, 42), rgb(96, 66, 46)),
	zombie = makeSpec("Zombie", "zombie", true, 20, 11.5, 3, CORE_SIZE_BIPED, rgb(44, 130, 130), rgb(78, 140, 74), true),
	creeper = makeSpec("Creeper", "creeper", true, 20, 12, 0, CORE_SIZE_CREEPER, rgb(62, 168, 54), rgb(74, 185, 64)),

	-- Passive & neutral mobs
	armadillo = makeSpec("Armadillo", "small", false, 12, 8, 0, SIZE_SMALL, rgb(172, 128, 108), rgb(156, 112, 94)),
	allay = makeSpec("Allay", "small", false, 20, 12, 0, SIZE_SMALL, rgb(92, 210, 245), rgb(130, 230, 255)),
	axolotl = makeSpec("Axolotl", "small", false, 14, 9, 0, SIZE_SMALL, rgb(242, 152, 204), rgb(252, 178, 220)),
	bat = makeSpec("Bat", "small", false, 6, 13, 0, Vector3.new(1.2, 1.4, 1.2), rgb(76, 62, 52), rgb(92, 76, 64)),
	bee = makeSpec("Bee", "small", false, 10, 12, 0, Vector3.new(1.5, 1.4, 1.8), rgb(238, 194, 48), rgb(64, 52, 42)),
	cat = makeSpec("Cat", "small", false, 10, 11, 0, Vector3.new(1.6, 1.8, 2.4), rgb(225, 178, 108), rgb(240, 198, 134)),
	camel = makeSpec("Camel", "quadruped", false, 32, 9, 0, Vector3.new(2.6, 4.4, 4.2), rgb(214, 172, 98), rgb(224, 186, 114)),
	chicken = makeSpec("Chicken", "small", false, 4, 9, 0, SIZE_SMALL, rgb(245, 245, 245), rgb(240, 185, 50)),
	cod = makeSpec("Cod", "small", false, 3, 8, 0, SIZE_SMALL, rgb(186, 154, 114), rgb(198, 166, 124)),
	dolphin = makeSpec("Dolphin", "quadruped", false, 10, 12, 0, Vector3.new(2.0, 1.8, 3.6), rgb(156, 184, 212), rgb(174, 200, 225)),
	donkey = makeSpec("Donkey", "quadruped", false, 22, 10, 0, Vector3.new(2.2, 3.4, 3.8), rgb(132, 112, 98), rgb(146, 124, 110)),
	fox = makeSpec("Fox", "small", false, 10, 12, 0, Vector3.new(1.7, 1.8, 2.6), rgb(224, 116, 44), rgb(238, 134, 58)),
	frog = makeSpec("Frog", "small", false, 10, 9, 0, SIZE_SMALL, rgb(214, 128, 66), rgb(232, 148, 86)),
	glow_squid = makeSpec("GlowSquid", "small", false, 10, 8, 0, Vector3.new(1.8, 2.8, 1.8), rgb(56, 196, 186), rgb(96, 232, 218)),
	goat = makeSpec("Goat", "quadruped", false, 10, 10, 0, Vector3.new(2.0, 2.8, 3.2), rgb(232, 224, 208), rgb(210, 200, 184)),
	horse = makeSpec("Horse", "quadruped", false, 24, 13, 0, Vector3.new(2.4, 3.8, 4.2), rgb(148, 92, 54), rgb(162, 104, 64)),
	iron_golem = makeSpec("IronGolem", "biped", false, 100, 9, 0, SIZE_GIANT, rgb(214, 212, 204), rgb(225, 222, 214)),
	llama = makeSpec("Llama", "quadruped", false, 22, 9, 0, Vector3.new(2.2, 3.8, 3.4), rgb(228, 208, 174), rgb(238, 218, 186)),
	mooshroom = makeSpec("Mooshroom", "quadruped", false, 10, 8, 0, CORE_SIZE_COW, rgb(172, 38, 38), rgb(230, 220, 210)),
	mule = makeSpec("Mule", "quadruped", false, 22, 10, 0, Vector3.new(2.2, 3.4, 3.8), rgb(104, 70, 48), rgb(118, 82, 58)),
	ocelot = makeSpec("Ocelot", "small", false, 10, 12, 0, Vector3.new(1.6, 1.8, 2.5), rgb(236, 194, 92), rgb(246, 208, 114)),
	panda = makeSpec("Panda", "quadruped", false, 20, 8, 0, Vector3.new(2.8, 3.0, 3.8), rgb(240, 240, 240), rgb(40, 40, 44)),
	parrot = makeSpec("Parrot", "small", false, 6, 11, 0, Vector3.new(1.2, 1.8, 1.2), rgb(214, 48, 48), rgb(52, 132, 226)),
	polar_bear = makeSpec("PolarBear", "quadruped", false, 30, 10, 0, Vector3.new(3.0, 3.4, 4.4), rgb(242, 245, 248), rgb(248, 250, 252)),
	pufferfish = makeSpec("Pufferfish", "cube", false, 3, 8, 0, Vector3.new(1.8, 1.8, 1.8), rgb(238, 204, 72), rgb(246, 216, 98)),
	rabbit = makeSpec("Rabbit", "small", false, 3, 12, 0, Vector3.new(1.3, 1.5, 1.5), rgb(174, 146, 116), rgb(188, 160, 128)),
	salmon = makeSpec("Salmon", "small", false, 3, 9, 0, SIZE_SMALL, rgb(186, 74, 68), rgb(118, 148, 128)),
	sheep = makeSpec("Sheep", "quadruped", false, 8, 8.5, 0, Vector3.new(2.3, 2.6, 3.4), rgb(238, 238, 238), rgb(225, 192, 174)),
	skeleton_horse = makeSpec("SkeletonHorse", "quadruped", false, 15, 12, 0, Vector3.new(2.2, 3.6, 4.0), rgb(212, 212, 202), rgb(224, 224, 214)),
	sniffer = makeSpec("Sniffer", "quadruped", false, 14, 7, 0, Vector3.new(3.4, 3.2, 4.8), rgb(168, 56, 52), rgb(64, 156, 112)),
	snow_golem = makeSpec("SnowGolem", "biped", false, 4, 8, 0, CORE_SIZE_BIPED, rgb(242, 248, 252), rgb(216, 126, 38)),
	squid = makeSpec("Squid", "small", false, 10, 8, 0, Vector3.new(1.8, 2.8, 1.8), rgb(44, 68, 108), rgb(58, 86, 128)),
	strider = makeSpec("Strider", "quadruped", false, 20, 8, 0, Vector3.new(2.2, 2.8, 2.4), rgb(178, 56, 56), rgb(214, 184, 174)),
	tadpole = makeSpec("Tadpole", "small", false, 6, 8, 0, Vector3.new(1.0, 1.0, 1.4), rgb(96, 82, 68), rgb(110, 96, 80)),
	trader_llama = makeSpec("TraderLlama", "quadruped", false, 22, 9, 0, Vector3.new(2.2, 3.8, 3.4), rgb(56, 98, 168), rgb(228, 208, 174)),
	tropical_fish = makeSpec("TropicalFish", "small", false, 3, 9, 0, SIZE_SMALL, rgb(242, 134, 48), rgb(248, 232, 214)),
	turtle = makeSpec("Turtle", "small", false, 30, 6, 0, Vector3.new(2.4, 1.4, 2.8), rgb(68, 146, 62), rgb(84, 168, 76)),
	villager = makeSpec("Villager", "biped", false, 20, 9, 0, CORE_SIZE_BIPED, rgb(124, 78, 48), rgb(206, 162, 132)),
	wandering_trader = makeSpec("WanderingTrader", "biped", false, 20, 9, 0, CORE_SIZE_BIPED, rgb(44, 78, 148), rgb(206, 162, 132)),
	wolf = makeSpec("Wolf", "quadruped", false, 8, 12, 0, Vector3.new(1.8, 2.0, 2.8), rgb(214, 214, 214), rgb(196, 196, 196)),
	zombie_horse = makeSpec("ZombieHorse", "quadruped", false, 15, 11, 0, Vector3.new(2.2, 3.6, 4.0), rgb(82, 134, 74), rgb(92, 148, 82)),

	-- Hostile mobs
	blaze = makeSpec("Blaze", "biped", true, 20, 11, 4, Vector3.new(2.0, 4.2, 2.0), rgb(236, 166, 36), rgb(252, 212, 68)),
	bogged = makeSpec("Bogged", "biped", true, 16, 11, 3, CORE_SIZE_BIPED, rgb(104, 134, 96), rgb(134, 164, 122), true),
	breeze = makeSpec("Breeze", "biped", true, 30, 14, 4, CORE_SIZE_BIPED, rgb(156, 148, 218), rgb(186, 180, 238)),
	cave_spider = makeSpec("CaveSpider", "small", true, 12, 13.5, 3, Vector3.new(2.0, 1.6, 2.2), rgb(28, 66, 72), rgb(180, 32, 32)),
	drowned = makeSpec("Drowned", "biped", true, 20, 11, 3, CORE_SIZE_BIPED, rgb(74, 138, 128), rgb(102, 186, 174), true),
	elder_guardian = makeSpec("ElderGuardian", "cube", true, 80, 9, 6, Vector3.new(4.2, 4.2, 4.2), rgb(188, 186, 168), rgb(146, 138, 178)),
	ender_dragon = makeSpec("EnderDragon", "quadruped", true, 200, 14, 8, Vector3.new(4.2, 4.2, 5.8), rgb(34, 34, 38), rgb(182, 66, 218)),
	enderman = makeSpec("Enderman", "biped", true, 40, 14, 5, SIZE_TALL, rgb(24, 24, 28), rgb(172, 66, 224)),
	endermite = makeSpec("Endermite", "small", true, 8, 12, 2, Vector3.new(1.2, 1.0, 1.6), rgb(56, 44, 72), rgb(166, 68, 210)),
	evoker = makeSpec("Evoker", "biped", true, 24, 11.5, 4, CORE_SIZE_BIPED, rgb(62, 64, 70), rgb(152, 160, 162)),
	ghast = makeSpec("Ghast", "cube", true, 10, 9, 4, Vector3.new(5.0, 5.0, 5.0), rgb(242, 242, 242), rgb(216, 216, 216)),
	guardian = makeSpec("Guardian", "cube", true, 30, 10, 4, Vector3.new(2.4, 2.4, 2.4), rgb(84, 152, 142), rgb(214, 122, 62)),
	hoglin = makeSpec("Hoglin", "quadruped", true, 40, 12, 5, Vector3.new(3.0, 3.2, 4.4), rgb(184, 108, 86), rgb(224, 212, 196)),
	husk = makeSpec("Husk", "biped", true, 20, 11.5, 3, CORE_SIZE_BIPED, rgb(148, 132, 98), rgb(166, 150, 112)),
	magma_cube = makeSpec("MagmaCube", "cube", true, 16, 10, 4, SIZE_CUBE, rgb(56, 24, 22), rgb(244, 138, 28)),
	phantom = makeSpec("Phantom", "small", true, 20, 14, 3, Vector3.new(2.2, 1.4, 2.6), rgb(78, 96, 146), rgb(104, 236, 118), true),
	piglin = makeSpec("Piglin", "biped", true, 16, 12, 4, CORE_SIZE_BIPED, rgb(124, 74, 52), rgb(232, 174, 156)),
	piglin_brute = makeSpec("PiglinBrute", "biped", true, 50, 12.5, 6, Vector3.new(2.2, 4.6, 1.4), rgb(44, 38, 36), rgb(228, 166, 148)),
	pillager = makeSpec("Pillager", "biped", true, 24, 11.5, 4, CORE_SIZE_BIPED, rgb(88, 68, 62), rgb(152, 160, 162)),
	ravager = makeSpec("Ravager", "quadruped", true, 100, 11, 7, Vector3.new(3.6, 4.4, 5.2), rgb(94, 92, 96), rgb(122, 120, 124)),
	shulker = makeSpec("Shulker", "cube", true, 30, 0, 3, SIZE_CUBE, rgb(152, 104, 156), rgb(234, 228, 202)),
	silverfish = makeSpec("Silverfish", "small", true, 8, 12, 2, Vector3.new(1.3, 1.1, 1.8), rgb(118, 124, 130), rgb(96, 102, 108)),
	skeleton = makeSpec("Skeleton", "biped", true, 20, 11.5, 3, CORE_SIZE_BIPED, rgb(206, 206, 202), rgb(222, 222, 218), true),
	slime = makeSpec("Slime", "cube", true, 16, 10, 3, SIZE_CUBE, rgb(112, 198, 92), rgb(84, 164, 68)),
	spider = makeSpec("Spider", "quadruped", true, 16, 13.5, 3, Vector3.new(3.2, 2.0, 3.2), rgb(52, 46, 48), rgb(196, 36, 36)),
	stray = makeSpec("Stray", "biped", true, 20, 11.5, 3, CORE_SIZE_BIPED, rgb(96, 118, 124), rgb(196, 214, 218), true),
	vex = makeSpec("Vex", "small", true, 14, 14, 4, SIZE_SMALL, rgb(134, 166, 196), rgb(154, 186, 214)),
	vindicator = makeSpec("Vindicator", "biped", true, 24, 12.5, 5, CORE_SIZE_BIPED, rgb(66, 98, 126), rgb(152, 160, 162)),
	warden = makeSpec("Warden", "biped", true, 250, 12, 10, SIZE_GIANT, rgb(32, 64, 74), rgb(56, 202, 196)),
	witch = makeSpec("Witch", "biped", true, 26, 11, 4, CORE_SIZE_BIPED, rgb(74, 46, 104), rgb(172, 152, 144)),
	wither = makeSpec("Wither", "biped", true, 300, 13, 8, Vector3.new(2.8, 5.4, 1.6), rgb(38, 38, 42), rgb(56, 56, 62)),
	wither_skeleton = makeSpec("WitherSkeleton", "biped", true, 20, 12.5, 5, Vector3.new(2.1, 5.2, 1.3), rgb(44, 42, 44), rgb(62, 60, 62)),
	zoglin = makeSpec("Zoglin", "quadruped", true, 40, 12, 5, Vector3.new(3.0, 3.2, 4.4), rgb(124, 146, 98), rgb(166, 94, 94)),
	zombie_villager = makeSpec("ZombieVillager", "biped", true, 20, 11.5, 3, CORE_SIZE_BIPED, rgb(104, 74, 52), rgb(84, 140, 74), true),
	zombified_piglin = makeSpec("ZombifiedPiglin", "biped", true, 20, 12, 4, CORE_SIZE_BIPED, rgb(224, 164, 156), rgb(108, 156, 84)),
}

local MOB_SPECS_BY_COMPACT: { [string]: MobSpec } = {}
for key, spec in pairs(MOB_SPECS) do
	MOB_SPECS_BY_COMPACT[string.gsub(key, "_", "")] = spec
	MOB_SPECS_BY_COMPACT[string.lower(spec.kind)] = spec
end

local function resolveSpec(kindOrBase: string, fallbackColor: Color3?): MobSpec
	local key = string.lower(kindOrBase)
	key = string.gsub(key, "_spawn_egg$", "")
	local direct = MOB_SPECS[key] or MOB_SPECS_BY_COMPACT[string.gsub(key, "_", "")]
	if direct then
		return direct
	end
	local col = fallbackColor or rgb(160, 160, 160)
	return makeSpec(MobModels.normalizeKind(kindOrBase), "biped", false, 16, 9, 0, CORE_SIZE_BIPED, col, col)
end

local function resolvePartColor(def: MobModels.PartBlueprint, spec: MobSpec): Color3
	if def.colorSlot == "accent" and def.accentColor then
		return def.accentColor
	elseif def.colorSlot == "head" then
		return spec.headColor
	end
	return spec.bodyColor
end

local function attachBlueprintPart(
	model: Model,
	root: BasePart,
	def: MobModels.PartBlueprint,
	pxScale: number,
	spec: MobSpec
): Part
	local p = Instance.new("Part")
	p.Name = def.name
	p.Size = def.sizePx * pxScale
	p.Color = resolvePartColor(def, spec)
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.Massless = true
	if def.transparency then
		p.Transparency = def.transparency
	end
	p:SetAttribute("BoxKey", def.boxKey)
	if def.swing then
		p:SetAttribute("SwingRole", def.swing)
	end

	local rot = if def.rotDeg
		then CFrame.Angles(math.rad(def.rotDeg.X), math.rad(def.rotDeg.Y), math.rad(def.rotDeg.Z))
		else CFrame.identity

	if def.pivotPx then
		local pivot = def.pivotPx * pxScale
		local relOffset = (def.offsetPx - def.pivotPx) * pxScale
		local c0 = CFrame.new(pivot) * rot
		local c1 = CFrame.new(-relOffset)
		p.CFrame = root.CFrame * c0 * c1:Inverse()
		p.Parent = model

		local m6d = Instance.new("Motor6D")
		m6d.Name = def.name .. "Joint"
		m6d.Part0 = root
		m6d.Part1 = p
		m6d.C0 = c0
		m6d.C1 = c1
		m6d.Parent = root
	else
		p.CFrame = root.CFrame * CFrame.new(def.offsetPx * pxScale) * rot
		p.Parent = model

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
	end

	return p
end

local wanderTimers: { [Model]: number } = {}
local wanderDirs: { [Model]: Vector3 } = {}
local flyGoals: { [Model]: Vector3 } = {}
local flyTimers: { [Model]: number } = {}
local flyAnchors: { [Model]: number } = {}
local flyPhases: { [Model]: number } = {}
local creeperFuse: { [Model]: number } = {}
local mobCooldown: { [Model]: number } = {}
local mobFireUntil: { [Model]: number } = {}
local mobLavaTickAt: { [Model]: number } = {}
local mobFireTickAt: { [Model]: number } = {}

type FlyProfile = {
	minAltBlocks: number,
	maxAltBlocks: number,
	chaseOffsetY: number,
	bobAmp: number,
}

local FLY_PROFILES: { [string]: FlyProfile } = {
	Allay = { minAltBlocks = 1.5, maxAltBlocks = 4.5, chaseOffsetY = 1.5, bobAmp = 0.6 },
	Bat = { minAltBlocks = 2.5, maxAltBlocks = 6.5, chaseOffsetY = 2.0, bobAmp = 0.9 },
	Bee = { minAltBlocks = 1.5, maxAltBlocks = 4.0, chaseOffsetY = 1.5, bobAmp = 0.5 },
	Parrot = { minAltBlocks = 2.0, maxAltBlocks = 5.5, chaseOffsetY = 1.5, bobAmp = 0.7 },
	Blaze = { minAltBlocks = 2.0, maxAltBlocks = 5.5, chaseOffsetY = 3.0, bobAmp = 0.6 },
	Vex = { minAltBlocks = 1.5, maxAltBlocks = 5.0, chaseOffsetY = 1.0, bobAmp = 0.7 },
	Phantom = { minAltBlocks = 5.0, maxAltBlocks = 11.0, chaseOffsetY = 1.2, bobAmp = 0.8 },
	Ghast = { minAltBlocks = 5.5, maxAltBlocks = 11.5, chaseOffsetY = 4.5, bobAmp = 0.8 },
	Wither = { minAltBlocks = 3.0, maxAltBlocks = 8.0, chaseOffsetY = 2.5, bobAmp = 0.6 },
	EnderDragon = { minAltBlocks = 6.0, maxAltBlocks = 13.0, chaseOffsetY = 3.0, bobAmp = 1.0 },
}

local function attachFlightController(model: Model, hum: Humanoid, root: BasePart, profile: FlyProfile)
	model:SetAttribute("IsFlying", true)
	hum.PlatformStand = true
	hum.AutoRotate = false
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

	local att = Instance.new("Attachment")
	att.Name = "FlyAttachment"
	att.Parent = root

	local antiGrav = Instance.new("VectorForce")
	antiGrav.Name = "FlyAntiGravity"
	antiGrav.Attachment0 = att
	antiGrav.RelativeTo = Enum.ActuatorRelativeTo.World
	antiGrav.ApplyAtCenterOfMass = true
	antiGrav.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity, 0)
	antiGrav.Parent = root

	local flyVel = Instance.new("LinearVelocity")
	flyVel.Name = "FlyVelocity"
	flyVel.Attachment0 = att
	flyVel.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	flyVel.RelativeTo = Enum.ActuatorRelativeTo.World
	flyVel.MaxForce = math.max(root.AssemblyMass * 500, 12000)
	flyVel.VectorVelocity = Vector3.new(0, 6, 0)
	flyVel.Parent = root

	local flyAlign = Instance.new("AlignOrientation")
	flyAlign.Name = "FlyAlign"
	flyAlign.Attachment0 = att
	flyAlign.Mode = Enum.OrientationAlignmentMode.OneAttachment
	flyAlign.RigidityEnabled = false
	flyAlign.MaxTorque = math.max(root.AssemblyMass * 600, 15000)
	flyAlign.Responsiveness = 14
	flyAlign.CFrame = CFrame.lookAt(Vector3.zero, root.CFrame.LookVector)
	flyAlign.Parent = root

	flyAnchors[model] = root.Position.Y + profile.minAltBlocks * BSIZE
	flyPhases[model] = math.random() * math.pi * 2
end

local function lootBonus(looting: number): number
	return if looting > 0 then math.random(0, looting) else 0
end

local function awardMobDeath(kind: string, spec: MobSpec, p: Vector3, model: Model?)
	local looting = if model then math.max(0, math.floor(tonumber(model:GetAttribute("LootingLevel")) or 0)) else 0
	if kind == "Pig" then
		ServerInventory.spawnDrop(p, 214, math.random(1, 3) + lootBonus(looting))
		ServerInventory.spawnXpOrb(p, math.random(1, 3))
	elseif kind == "Cow" or kind == "Mooshroom" then
		ServerInventory.spawnDrop(p, 212, math.random(1, 3) + lootBonus(looting))
		ServerInventory.spawnDrop(p, 206, math.random(0, 2) + lootBonus(looting))
		ServerInventory.spawnXpOrb(p, math.random(1, 3))
	elseif kind == "Sheep" then
		if not (model and model:GetAttribute("Sheared") == true) then
			ServerInventory.spawnDrop(p, catId("white_wool", 1114), 1)
		end
		ServerInventory.spawnXpOrb(p, math.random(1, 3))
	elseif kind == "Zombie" or kind == "Husk" or kind == "Drowned" or kind == "ZombieVillager" then
		ServerInventory.spawnDrop(p, 216, math.random(0, 2) + lootBonus(looting))
		if math.random() < 0.025 + 0.01 * looting then
			ServerInventory.spawnDrop(p, catId("iron_ingot", 3041), 1)
		end
		ServerInventory.spawnXpOrb(p, 5)
	elseif kind == "Creeper" then
		ServerInventory.spawnDrop(p, 218, math.random(0, 2) + lootBonus(looting))
		ServerInventory.spawnXpOrb(p, 5)
	elseif kind == "Skeleton" or kind == "Stray" or kind == "Bogged" then
		ServerInventory.spawnDrop(p, catId("bone", 3127), math.random(0, 2) + lootBonus(looting))
		ServerInventory.spawnDrop(p, catId("arrow", 3034), math.random(0, 2) + lootBonus(looting))
		ServerInventory.spawnXpOrb(p, 5)
	elseif kind == "Spider" or kind == "CaveSpider" then
		ServerInventory.spawnDrop(p, catId("string", 1326), math.random(0, 2) + lootBonus(looting))
		if math.random() < 0.33 + 0.1 * looting then
			ServerInventory.spawnDrop(p, catId("spider_eye", 3142), 1)
		end
		ServerInventory.spawnXpOrb(p, 5)
	elseif kind == "Enderman" then
		ServerInventory.spawnDrop(p, catId("ender_pearl", 3136), math.random(0, 1) + lootBonus(looting))
		ServerInventory.spawnXpOrb(p, 5)
	elseif kind == "Blaze" then
		ServerInventory.spawnDrop(p, catId("blaze_rod", 3137), math.random(0, 1) + lootBonus(looting))
		ServerInventory.spawnXpOrb(p, 10)
	elseif kind == "Ghast" then
		ServerInventory.spawnDrop(p, catId("ghast_tear", 3138), math.random(0, 1) + lootBonus(looting))
		ServerInventory.spawnDrop(p, 218, math.random(0, 2) + lootBonus(looting))
		ServerInventory.spawnXpOrb(p, 5)
	elseif kind == "Shulker" then
		if math.random() < 0.5 + 0.0625 * looting then
			ServerInventory.spawnDrop(p, catId("shulker_shell", 3275), 1)
		end
		ServerInventory.spawnXpOrb(p, 5)
	elseif kind == "Breeze" then
		ServerInventory.spawnDrop(p, catId("breeze_rod", 3363), math.random(1, 2) + lootBonus(looting))
		ServerInventory.spawnXpOrb(p, 10)
	elseif kind == "Evoker" then
		ServerInventory.spawnDrop(p, catId("totem_of_undying", 3274), 1)
		ServerInventory.spawnDrop(p, catId("emerald", 3036), math.random(0, 1) + lootBonus(looting))
		ServerInventory.spawnXpOrb(p, 10)
	elseif kind == "Guardian" or kind == "ElderGuardian" then
		ServerInventory.spawnDrop(p, catId("prismarine_shard", 3246), math.random(0, 2) + lootBonus(looting))
		ServerInventory.spawnXpOrb(p, 10)
	elseif kind == "Wither" or kind == "EnderDragon" then
		MobAIService.onBossDied(kind, p)
	else
		ServerInventory.spawnXpOrb(p, if spec.hostile then 5 else math.random(1, 3))
	end
end

local function buildMobFromSpec(spec: MobSpec, pos: Vector3): Model
	local bp = MobModels.getBlueprint(spec.kind, spec.shape)
	local pxScale = MobModels.PIXEL_SIZE * bp.scale

	local model = Instance.new("Model")
	model.Name = spec.kind
	model:SetAttribute("MobKind", spec.kind)
	model:SetAttribute("IsHostile", spec.hostile)
	model:SetAttribute("BurnsInSun", spec.burnsInSun == true)
	model:SetAttribute("BaseSpeed", spec.speed)
	model:SetAttribute("AttackDamage", spec.damage)
	model:SetAttribute("TexPrefix", bp.texPrefix)
	model:SetAttribute("Archetype", bp.archetype)
	model:SetAttribute("Scale", bp.scale)

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = bp.bodySizePx * pxScale
	root.Color = spec.bodyColor
	root.Position = pos
	root.CanCollide = true
	root.Material = Enum.Material.SmoothPlastic
	if bp.bodyTransparency then
		root.Transparency = bp.bodyTransparency
	end
	root:SetAttribute("BoxKey", bp.bodyBoxKey)

	local hum = Instance.new("Humanoid")
	hum.UseJumpPower = false
	hum.JumpHeight = 3.9
	hum.HipHeight = bp.hipHeightPx * pxScale
	hum.MaxHealth = spec.hp
	hum.WalkSpeed = spec.speed
	hum.Health = spec.hp
	hum.Parent = model

	root.Parent = model
	model.PrimaryPart = root

	for _, partDef in ipairs(bp.parts) do
		attachBlueprintPart(model, root, partDef, pxScale, spec)
	end

	local flyProfile = FLY_PROFILES[spec.kind]
	model.Parent = mobsFolder
	if flyProfile then
		attachFlightController(model, hum, root, flyProfile)
	end
	pcall(function()
		root:SetNetworkOwner(nil)
	end)

	hum.Died:Connect(function()
		if not model:GetAttribute("LastDeathTime") then
			model:SetAttribute("LastDeathTime", workspace:GetServerTimeNow())
		end
		awardMobDeath(spec.kind, spec, root.Position, model)
		task.delay(0.6, function()
			model:Destroy()
		end)
	end)

	model.Destroying:Connect(function()
		wanderTimers[model] = nil
		wanderDirs[model] = nil
		flyGoals[model] = nil
		flyTimers[model] = nil
		flyAnchors[model] = nil
		flyPhases[model] = nil
		creeperFuse[model] = nil
		mobCooldown[model] = nil
		mobFireUntil[model] = nil
		mobLavaTickAt[model] = nil
		mobFireTickAt[model] = nil
		MobAIService.cleanupMob(model)
	end)

	return model
end

local function nearestPlayer(pos: Vector3, maxDist: number): (Player?, BasePart?, number)
	local bestP: Player? = nil
	local bestRoot: BasePart? = nil
	local bestD = maxDist
	for _, player in Players:GetPlayers() do
		if AdminConfig.isVerifiedCreative(player) then continue end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			local d = (root.Position - pos).Magnitude
			if d < bestD then
				bestD = d
				bestP = player
				bestRoot = root
			end
		end
	end
	return bestP, bestRoot, bestD
end

local function isInSunlight(pos: Vector3): boolean
	local ct = Lighting.ClockTime
	if ct < 6.2 or ct > 17.8 then return false end
	local bx, by, bz = McConstants.studToBlock(pos.X, pos.Y + 3, pos.Z)
	for y = by, McConstants.CHUNK_HEIGHT - 1 do
		if WorldApi.getBlock(bx, y, bz) ~= 0 then
			return false
		end
	end
	return true
end

local function isSafeGroundAhead(pos: Vector3, dir: Vector3): boolean
	if dir.Magnitude < 0.05 then return true end
	local step = dir.Unit * (BSIZE * 1.1)
	local ax, curY, az = McConstants.studToBlock(pos.X + step.X, pos.Y, pos.Z + step.Z)
	-- Scan only from mob height downward so overhead tree leaves do not hide a cliff/void drop.
	for y = curY, math.max(0, curY - 4), -1 do
		local id = WorldApi.getBlock(ax, y, az)
		if id ~= 0 and id ~= 18 then
			return true
		end
	end
	return false
end

local function stepWander(m: Model, hum: Humanoid, root: BasePart, now: number, span: number, waitSec: number)
	if not wanderTimers[m] or now > wanderTimers[m] then
		wanderTimers[m] = now + waitSec
		local a = math.random() * math.pi * 2
		local candidate = root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * span
		local safe = MobAIService.computeSafeMoveTarget(m, root.Position, candidate)
		local dir = safe - root.Position
		wanderDirs[m] = if dir.Magnitude > 0.3 and isSafeGroundAhead(root.Position, dir) then dir else Vector3.zero
	end
	local dir = wanderDirs[m]
	if dir and dir.Magnitude > 0.1 then
		local safe = MobAIService.computeSafeMoveTarget(m, root.Position, root.Position + dir)
		if (safe - root.Position).Magnitude > 0.25 and isSafeGroundAhead(root.Position, dir) then
			hum:MoveTo(safe)
		else
			wanderDirs[m] = Vector3.zero
			hum:MoveTo(root.Position)
		end
	else
		hum:MoveTo(root.Position)
	end
end

local chunkStuds = McConstants.CHUNK_SIZE * BSIZE
local maxFlyY = (McConstants.CHUNK_HEIGHT - 2) * BSIZE

local function isLoadedXZ(wx: number, wz: number): boolean
	return WorldApi.hasChunk(math.floor(wx / chunkStuds), math.floor(wz / chunkStuds))
end

local function findFloorBelowY(pos: Vector3, maxDropBlocks: number): number?
	if not isLoadedXZ(pos.X, pos.Z) then
		return nil
	end
	local bx, by, bz = McConstants.studToBlock(pos.X, pos.Y, pos.Z)
	for y = math.min(by, McConstants.CHUNK_HEIGHT - 1), math.max(0, by - maxDropBlocks), -1 do
		if WorldApi.getBlock(bx, y, bz) ~= 0 then
			return (y + 1) * BSIZE
		end
	end
	return nil
end

local function findCeilingAboveY(pos: Vector3, maxUpBlocks: number): number?
	if not isLoadedXZ(pos.X, pos.Z) then
		return nil
	end
	local bx, by, bz = McConstants.studToBlock(pos.X, pos.Y, pos.Z)
	for y = math.max(0, by + 1), math.min(McConstants.CHUNK_HEIGHT - 1, by + maxUpBlocks) do
		if WorldApi.getBlock(bx, y, bz) ~= 0 then
			return y * BSIZE
		end
	end
	return nil
end

local function clampFlyAltitude(pos: Vector3, desiredY: number, clearanceY: number): number
	local floorY = findFloorBelowY(Vector3.new(pos.X, pos.Y + 4 * BSIZE, pos.Z), 28)
	local ceilY = findCeilingAboveY(pos, 10)
	local minY = if floorY then floorY + clearanceY + 1.0 else -6
	local topLimit = if ceilY then math.min(maxFlyY, ceilY - clearanceY - 1.0) else maxFlyY
	if topLimit < minY then
		return (minY + topLimit) * 0.5
	end
	return math.clamp(desiredY, minY, topLimit)
end

local function pickFlyGoal(m: Model, profile: FlyProfile, root: BasePart): Vector3
	local pos = root.Position
	local firstTakeoff = flyTimers[m] == nil
	local gx, gz = pos.X, pos.Z
	for _ = 1, 5 do
		local ang = math.random() * math.pi * 2
		local dist = if firstTakeoff then (1.5 + math.random() * 2.5) * BSIZE else (4 + math.random() * 6) * BSIZE
		local cx = pos.X + math.cos(ang) * dist
		local cz = pos.Z + math.sin(ang) * dist
		if isLoadedXZ(cx, cz) then
			gx, gz = cx, cz
			break
		end
	end

	local altBlocks = profile.minAltBlocks + math.random() * (profile.maxAltBlocks - profile.minAltBlocks)
	local clearance = math.max(root.Size.Y * 0.5, 1.0)
	local targetFloor = findFloorBelowY(Vector3.new(gx, pos.Y + 5 * BSIZE, gz), 28)
	local rawY: number
	if targetFloor then
		rawY = targetFloor + altBlocks * BSIZE
		flyAnchors[m] = rawY
	else
		local baseAnchor = flyAnchors[m] or (pos.Y + profile.minAltBlocks * BSIZE)
		flyAnchors[m] = baseAnchor
		rawY = baseAnchor + (math.random() * 2.5 - 0.5) * BSIZE
	end
	if firstTakeoff then
		rawY = math.max(rawY, pos.Y + profile.minAltBlocks * BSIZE)
	end
	local gy = clampFlyAltitude(Vector3.new(gx, math.min(pos.Y, rawY), gz), rawY, clearance)
	return Vector3.new(gx, gy, gz)
end

local function stepFlyingMob(
	m: Model,
	profile: FlyProfile,
	hum: Humanoid,
	root: BasePart,
	flyVel: LinearVelocity,
	isHostile: boolean,
	baseSpeed: number,
	dmg: number,
	now: number,
	serverNow: number,
	inFluid: boolean,
	speedScale: number
)
	hum.PlatformStand = true
	flyVel.Enabled = true
	local antiGrav = root:FindFirstChild("FlyAntiGravity") :: VectorForce?
	if antiGrav then
		antiGrav.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity, 0)
	end

	if not flyPhases[m] then
		flyPhases[m] = math.random() * math.pi * 2
	end
	if not flyAnchors[m] then
		flyAnchors[m] = root.Position.Y + profile.minAltBlocks * BSIZE
	end
	local phase = flyPhases[m]
	local bobY = math.sin(now * 3.0 + phase) * profile.bobAmp
	local bobVel = math.cos(now * 3.0 + phase) * profile.bobAmp * 1.8

	local goalPos: Vector3? = nil
	local lookTarget: Vector3? = nil
	local chaseSpeed = baseSpeed * speedScale
	local hurtTime = tonumber(m:GetAttribute("LastHurtTime")) or 0
	local panic = not isHostile and hurtTime > 0 and (serverNow - hurtTime) < 4

	if isHostile then
		local target, tRoot, dist = nearestPlayer(root.Position, 35 * BSIZE)
		if target and tRoot then
			goalPos = tRoot.Position + Vector3.new(0, profile.chaseOffsetY + bobY, 0)
			lookTarget = tRoot.Position
			flyGoals[m] = nil
			local reach = math.max(5.5, root.Size.Magnitude * 0.7)
			if dist <= reach and now - (mobCooldown[m] or 0) >= 1.0 then
				mobCooldown[m] = now
				PlayerStats.applyDamage(target, dmg, false, root.Position)
			end
		end
	elseif panic then
		chaseSpeed = math.max(baseSpeed, 14) * speedScale
	end

	if not goalPos then
		local curGoal = flyGoals[m]
		if not curGoal or now > (flyTimers[m] or 0) or (curGoal - root.Position).Magnitude < 3.0 then
			curGoal = pickFlyGoal(m, profile, root)
			flyGoals[m] = curGoal
			flyTimers[m] = now + (if panic then 1.0 else 2.5 + math.random() * 2.5)
		end
		goalPos = curGoal
	end

	local toGoal = (goalPos :: Vector3) - root.Position
	local vel: Vector3
	if toGoal.Magnitude < 1.5 then
		vel = Vector3.new(0, bobVel, 0)
	else
		vel = toGoal.Unit * chaseSpeed + Vector3.new(0, bobVel, 0)
	end

	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	if flatVel.Magnitude > 0.4 then
		local aheadPos = root.Position + flatVel.Unit * (math.max(root.Size.X, root.Size.Z) * 0.5 + 2.4)
		if isLoadedXZ(aheadPos.X, aheadPos.Z) then
			local bx, by, bz = McConstants.studToBlock(aheadPos.X, aheadPos.Y, aheadPos.Z)
			if WorldApi.getBlock(bx, by, bz) ~= 0 then
				if WorldApi.getBlock(bx, math.min(McConstants.CHUNK_HEIGHT - 1, by + 1), bz) == 0 then
					vel = Vector3.new(vel.X * 0.6, math.max(vel.Y, chaseSpeed * 0.8), vel.Z * 0.6)
				else
					flyTimers[m] = 0
				end
			end
		end
	end

	if inFluid then
		vel = Vector3.new(vel.X, math.max(vel.Y, chaseSpeed * 0.8), vel.Z)
	end

	flyVel.VectorVelocity = vel

	local flyAlign = root:FindFirstChild("FlyAlign") :: AlignOrientation?
	if flyAlign then
		local dirVec = if lookTarget then (lookTarget - root.Position) else vel
		local flatDir = Vector3.new(dirVec.X, 0, dirVec.Z)
		if flatDir.Magnitude > 0.1 then
			flyAlign.CFrame = CFrame.lookAt(Vector3.zero, flatDir.Unit)
		end
	end
end

local function countAmbientMobs(): (number, number, number)
	local total, pCount, hCount = 0, 0, 0
	for _, m in mobsFolder:GetChildren() do
		if m:IsA("Model") then
			total += 1
			if m:GetAttribute("IsHostile") == true then
				hCount += 1
			else
				pCount += 1
			end
		end
	end
	return total, pCount, hCount
end

local MobManager = {}
MobManager.interactWithMob = MobAIService.interactWithMob

local eventsFolder = ReplicatedStorage:FindFirstChild("Events")
if eventsFolder then
	local interactEv = eventsFolder:FindFirstChild("MobInteract") :: RemoteEvent?
	if not interactEv then
		local created = Instance.new("RemoteEvent")
		created.Name = "MobInteract"
		created.Parent = eventsFolder
		interactEv = created
	end
	if interactEv and interactEv:IsA("RemoteEvent") then
		interactEv.OnServerEvent:Connect(function(player: Player, mobModel: any)
			if typeof(mobModel) ~= "Instance" or not mobModel:IsA("Model") then
				return
			end
			if player:GetAttribute("GameMode") ~= "Playing" then
				return
			end
			local char = player.Character
			local pRoot = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			local pHum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local mRoot = mobModel:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not (pRoot and pHum and mRoot) or pHum.Health <= 0 then
				return
			end
			if (pRoot.Position - mRoot.Position).Magnitude > 24 then
				return
			end
			MobAIService.interactWithMob(player, mobModel)
		end)
	end
end

local function spawnOnSurface(spec: MobSpec, surfacePos: Vector3, normalY: number?): Model?
	if #mobsFolder:GetChildren() >= MAX_TOTAL_MOBS then
		return nil
	end
	local bp = MobModels.getBlueprint(spec.kind, spec.shape)
	local pxScale = MobModels.PIXEL_SIZE * bp.scale
	local halfH = (bp.bodySizePx.Y * 0.5 + bp.hipHeightPx) * pxScale
	local dirY = if normalY and normalY < -0.5 then -(halfH + 0.2) else (halfH + 0.15)
	return buildMobFromSpec(spec, Vector3.new(surfacePos.X, surfacePos.Y + dirY, surfacePos.Z))
end

function MobManager.resolveKind(kindOrBase: string): string
	return resolveSpec(kindOrBase).kind
end

function MobManager.spawnMob(kindOrBase: string, pos: Vector3, fallbackColor: Color3?): Model?
	if #mobsFolder:GetChildren() >= MAX_TOTAL_MOBS then
		return nil
	end
	local spec = resolveSpec(kindOrBase, fallbackColor)
	return buildMobFromSpec(spec, pos)
end

MobAIService.setMobCallbacks(MobManager.spawnMob)

function MobManager.spawnFromSpawner(kindOrBase: string, floorSurfacePos: Vector3): Model?
	local spec = resolveSpec(kindOrBase)
	return spawnOnSurface(spec, floorSurfacePos, 1)
end

function MobManager.spawnFromEgg(
	eggItemName: string,
	surfacePos: Vector3,
	normalY: number?,
	fallbackColor: Color3?
): Model?
	local base = string.match(eggItemName, "^(.+)_spawn_egg$")
	if not base then
		return nil
	end
	local spec = resolveSpec(base, fallbackColor)
	return spawnOnSurface(spec, surfacePos, normalY)
end

local loopStarted = false

function MobManager.startLoop()
	if loopStarted then
		return
	end
	loopStarted = true

	task.spawn(function()
		local lastSpawn = 0
		while true do
			task.wait(0.1)
			local now = os.clock()
			local serverNow = workspace:GetServerTimeNow()
			local isNight = Lighting.ClockTime < 6.0 or Lighting.ClockTime >= 18.0

			if now - lastSpawn > 5 then
				lastSpawn = now
				local total, pCount, hCount = countAmbientMobs()
				local plist = Players:GetPlayers()
				if total < MAX_TOTAL_MOBS and #plist > 0 then
					local p = plist[math.random(1, #plist)]
					local root = if p:GetAttribute("GameMode") == "Playing"
						then (p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?)
						else nil
					if root then
						local angle = math.random() * math.pi * 2
						local dist = 6 + math.random() * 10
						local bx = math.floor(root.Position.X / BSIZE + math.cos(angle) * dist)
						local bz = math.floor(root.Position.Z / BSIZE + math.sin(angle) * dist)
						local topY = WorldApi.getHighestSolidY(bx, bz)
						local topId = WorldApi.getBlock(bx, topY, bz)
						if topId ~= 0 and topId ~= 18 and topY > 18 then
							local spawnPos = Vector3.new(bx * BSIZE + 1.5, (topY + 1.8) * BSIZE, bz * BSIZE + 1.5)
							local spawnBy = topY + 1
							local wantHostile = isNight and hCount < MAX_HOSTILE and (pCount >= MAX_PASSIVE or math.random() < 0.65)
							if wantHostile then
								local hKind = MobAIService.pickNaturalSpawnMob(true, bx, spawnBy, bz)
								if hKind and MobAIService.canNaturalSpawnAt(hKind, true, bx, spawnBy, bz) then
									MobManager.spawnMob(hKind, spawnPos)
								end
							elseif pCount < MAX_PASSIVE then
								local pKind = MobAIService.pickNaturalSpawnMob(false, bx, spawnBy, bz)
								if pKind and MobAIService.canNaturalSpawnAt(pKind, false, bx, spawnBy, bz) then
									MobManager.spawnMob(pKind, spawnPos)
								end
							elseif hCount < MAX_HOSTILE then
								local hKind = MobAIService.pickNaturalSpawnMob(true, bx, spawnBy, bz)
								if hKind and MobAIService.canNaturalSpawnAt(hKind, true, bx, spawnBy, bz) then
									MobManager.spawnMob(hKind, spawnPos)
								end
							end
						end
					end
				end
			end

			MobAIService.stepGlobal(now, serverNow, 0.1)

			for _, m in mobsFolder:GetChildren() do
				if not m:IsA("Model") then continue end
				local hum = m:FindFirstChildOfClass("Humanoid")
				local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not (hum and root) or hum.Health <= 0 then continue end

				if root.Position.Y < -30 then
					m:Destroy()
					continue
				end

				local kind = tostring(m:GetAttribute("MobKind") or "Pig")
				local flyProfile = FLY_PROFILES[kind]
				local flyVel = if flyProfile then root:FindFirstChild("FlyVelocity") :: LinearVelocity? else nil
				local isHostile = m:GetAttribute("IsHostile") == true
				local burns = m:GetAttribute("BurnsInSun") == true
				local baseSpeed = tonumber(m:GetAttribute("BaseSpeed")) or 9
				local dmg = tonumber(m:GetAttribute("AttackDamage")) or 3

				local fireImmune = FlammabilityData.isFireImmuneMob(kind)
				-- Fluid + fire block contact (water extinguish + lava/fire/soul-fire burn)
				local feetPos = root.Position - Vector3.new(0, root.Size.Y * 0.4 + hum.HipHeight * 0.35, 0)
				local inWater = WorldApi.isWaterAtWorldPos(feetPos) or WorldApi.isWaterAtWorldPos(root.Position)
				local inLava = WorldApi.isLavaAtWorldPos(feetPos) or WorldApi.isLavaAtWorldPos(root.Position)
				local fbx, fby, fbz = McConstants.studToBlock(feetPos.X, feetPos.Y, feetPos.Z)
				local bbx, bby, bbz = McConstants.studToBlock(root.Position.X, root.Position.Y, root.Position.Z)
				local footId = WorldApi.getBlock(fbx, fby, fbz)
				local bodyId = WorldApi.getBlock(bbx, bby, bbz)
				local inSoulFire = not inWater and (footId == BlockData.SOUL_FIRE or bodyId == BlockData.SOUL_FIRE)
				local inFireBlock = inSoulFire or (not inWater and (footId == BlockData.FIRE or bodyId == BlockData.FIRE))
				m:SetAttribute("InWater", inWater)
				m:SetAttribute("InLava", inLava)

				local attrFireUntil = tonumber(m:GetAttribute("FireUntil")) or 0
				if attrFireUntil > 0 then
					mobFireUntil[m] = math.max(mobFireUntil[m] or 0, attrFireUntil)
					m:SetAttribute("FireUntil", nil)
				end

				local hasFireRes = fireImmune or (tonumber(m:GetAttribute("Effect_fire_resistance")) or 0) > serverNow
				if m:GetAttribute("ExtinguishFire") == true then
					mobFireUntil[m] = nil
					m:SetAttribute("ExtinguishFire", nil)
					m:SetAttribute("OnFire", false)
				end

				if fireImmune or inWater then
					mobFireUntil[m] = nil
					mobLavaTickAt[m] = nil
					m:SetAttribute("OnFire", false)
				elseif inLava then
					mobFireUntil[m] = now + 15.0
					if now - (mobLavaTickAt[m] or 0) >= 0.5 and not hasFireRes then
						mobLavaTickAt[m] = now
						local hurtTs = workspace:GetServerTimeNow()
						m:SetAttribute("LastHurtCause", "fire")
						m:SetAttribute("LastHurtTime", hurtTs)
						hum:TakeDamage(4)
						if hum.Health <= 0 then
							m:SetAttribute("LastDeathTime", hurtTs)
						end
					end
				elseif inFireBlock then
					mobFireUntil[m] = math.max(mobFireUntil[m] or 0, now + 8.0)
				elseif burns and isInSunlight(root.Position) then
					mobFireUntil[m] = math.max(mobFireUntil[m] or 0, now + 8.0)
				end

				local fireUntil = mobFireUntil[m]
				if fireUntil and fireUntil > now and not inWater and not fireImmune then
					m:SetAttribute("OnFire", true)
					if not inLava and now - (mobFireTickAt[m] or 0) >= 1.0 and not hasFireRes then
						mobFireTickAt[m] = now
						local hurtTs = workspace:GetServerTimeNow()
						m:SetAttribute("LastHurtCause", "fire")
						m:SetAttribute("LastHurtTime", hurtTs)
						hum:TakeDamage(if inSoulFire then 2 else 1)
						if hum.Health <= 0 then
							m:SetAttribute("LastDeathTime", hurtTs)
						end
					end
				else
					mobFireUntil[m] = nil
					m:SetAttribute("OnFire", false)
				end
				if hum.Health <= 0 then
					mobFireUntil[m] = nil
					mobLavaTickAt[m] = nil
					mobFireTickAt[m] = nil
					continue
				end

				local lavaPenalty = inLava and kind ~= "Strider"
				if (inWater or lavaPenalty) and not (flyProfile and flyVel) then
					local curV = root.AssemblyLinearVelocity
					local flow = WorldApi.getFluidFlowAtWorldPos(feetPos)
					if flow.Magnitude < 1e-4 then
						flow = WorldApi.getFluidFlowAtWorldPos(root.Position)
					end
					local push = if lavaPenalty then 3 else 7
					local nextY = if curV.Y < -3 then math.max(curV.Y * 0.55, -2.5) else curV.Y
					root.AssemblyLinearVelocity = Vector3.new(curV.X * 0.85 + flow.X * push * 0.25, nextY, curV.Z * 0.85 + flow.Z * push * 0.25)
					if math.random() < 0.8 then
						hum.Jump = true
					end
				end

				local kbUntil = tonumber(m:GetAttribute("KnockbackUntil")) or 0
				if now < kbUntil then
					if flyVel then
						flyVel.Enabled = false
					end
					continue
				end

				local speedScale = if lavaPenalty then 0.45 elseif inWater then 0.68 else 1.0
				if (tonumber(m:GetAttribute("Effect_speed")) or 0) > serverNow then
					speedScale *= 1.2
				end
				if (tonumber(m:GetAttribute("Effect_slowness")) or 0) > serverNow then
					local slowAmp = math.max(1, tonumber(m:GetAttribute("Effect_slowness_amp")) or 1)
					speedScale *= math.max(0.25, 1.0 - 0.15 * slowAmp)
				end

				if MobAIService.stepBossAI(m, kind, hum, root, flyVel, baseSpeed, now, serverNow) then
					continue
				end

				if flyProfile and flyVel then
					MobAIService.stepSpecialHostileAI(m, kind, hum, root, baseSpeed, dmg, now, serverNow, speedScale)
					stepFlyingMob(m, flyProfile, hum, root, flyVel, isHostile, baseSpeed, dmg, now, serverNow, inWater or lavaPenalty, speedScale)
					continue
				end

				if not isHostile then
					if MobAIService.stepTamedOrSpecialPassive(m, kind, hum, root, baseSpeed, now, serverNow, speedScale) then
						continue
					end
					local hurtTime = tonumber(m:GetAttribute("LastHurtTime")) or 0
					local panic = hurtTime > 0 and (serverNow - hurtTime) < 4
					hum.WalkSpeed = (if panic then 14 else baseSpeed) * speedScale
					stepWander(m, hum, root, now, 12, if panic then 1.0 else 3 + math.random() * 3)
				elseif kind == "Creeper" then
					hum.WalkSpeed = baseSpeed * speedScale
					local forcedIgnite = m:GetAttribute("CreeperForcedIgnite") == true
					local _, tRoot, dist = nearestPlayer(root.Position, 24 * BSIZE)
					local fuse = creeperFuse[m] or 0
					if forcedIgnite or (tRoot and (dist <= 9 or (fuse > 0 and dist <= 18))) then
						hum:MoveTo(root.Position)
						fuse += 0.1
						creeperFuse[m] = fuse
						local flash = (math.floor(fuse * 10) % 2) == 0
						root.Color = if flash then rgb(245, 245, 245) else rgb(62, 168, 54)
						if fuse >= 1.5 then
							local expPos = root.Position
							m:Destroy()
							WorldApi.explode(expPos, 3)
							continue
						end
					elseif tRoot then
						creeperFuse[m] = 0
						root.Color = rgb(62, 168, 54)
						hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, tRoot.Position))
					end
				elseif MobAIService.stepSpecialHostileAI(m, kind, hum, root, baseSpeed, dmg, now, serverNow, speedScale) then
					-- Handled by special AI (Skeleton/Stray/Bogged/Pillager/Witch/Enderman/Breeze/Shulker/Warden/Evoker/Guardian)
				else
					hum.WalkSpeed = baseSpeed * speedScale
					local target, tRoot, dist = nearestPlayer(root.Position, 35 * BSIZE)
					if target and tRoot then
						hum:MoveTo(MobAIService.computeSafeMoveTarget(m, root.Position, tRoot.Position))
						if dist <= 5.5 and now - (mobCooldown[m] or 0) >= 1.0 then
							mobCooldown[m] = now
							PlayerStats.applyDamage(target, dmg, false, root.Position)
						end
					else
						stepWander(m, hum, root, now, 10, 3 + math.random() * 3)
					end
				end

				if hum.MoveDirection.Magnitude > 0.1 then
					local kneeOffset = root.Size.Y * 0.5 + hum.HipHeight - 0.8
					local ray = workspace:Raycast(root.Position - Vector3.new(0, kneeOffset, 0), hum.MoveDirection * 2.6)
					if ray and ray.Instance and ray.Instance:IsDescendantOf(workspace.World) then
						hum.Jump = true
					end
				end
			end
		end
	end)
end

return MobManager
