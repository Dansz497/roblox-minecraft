--!strict
-- Minecraft 1.21.1 pixel-accurate mob blueprints (`1 px = BLOCK_SIZE / 16 = 0.1875 studs`).

local McConstants = require(script.Parent.Parent.config.McConstants)

local PX = McConstants.BLOCK_SIZE / 16 -- 0.1875 studs per MC pixel

export type SwingRole = "head" | "legA" | "legB" | "armA" | "armB" | "wingL" | "wingR" | "tail" | "spiderA" | "spiderB"

export type PartBlueprint = {
	name: string,
	boxKey: string,
	sizePx: Vector3,
	offsetPx: Vector3,
	pivotPx: Vector3?,
	rotDeg: Vector3?,
	swing: SwingRole?,
	colorSlot: "body" | "head" | "accent"?,
	accentColor: Color3?,
	transparency: number?,
}

export type MobBlueprint = {
	archetype: string,
	texPrefix: string,
	bodySizePx: Vector3,
	hipHeightPx: number,
	scale: number,
	bodyBoxKey: string,
	bodyTransparency: number?,
	parts: { PartBlueprint },
}

local MobModels = {}
MobModels.PIXEL_SIZE = PX

local function v3(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function partDef(
	name: string,
	boxKey: string,
	sizePx: Vector3,
	offsetPx: Vector3,
	pivotPx: Vector3?,
	rotDeg: Vector3?,
	swing: SwingRole?,
	colorSlot: ("body" | "head" | "accent")?,
	accentColor: Color3?,
	transparency: number?
): PartBlueprint
	return {
		name = name,
		boxKey = boxKey,
		sizePx = sizePx,
		offsetPx = offsetPx,
		pivotPx = pivotPx,
		rotDeg = rotDeg,
		swing = swing,
		colorSlot = colorSlot,
		accentColor = accentColor,
		transparency = transparency,
	}
end

local function makeQuadrupedParts(cfg: {
	headSize: Vector3,
	headOffset: Vector3,
	headPivot: Vector3,
	legSize: Vector3,
	backLegSize: Vector3?,
	legX: number,
	backLegX: number?,
	legFrontZ: number,
	legBackZ: number,
	legTopY: number,
	backLegTopY: number?,
	legBoxKeys: { fl: string?, fr: string?, bl: string?, br: string? }?,
	extras: { PartBlueprint }?,
}): { PartBlueprint }
	local fSize = cfg.legSize
	local bSize = cfg.backLegSize or fSize
	local bx = cfg.backLegX or cfg.legX
	local fTopY = cfg.legTopY
	local bTopY = cfg.backLegTopY or fTopY
	local keys = cfg.legBoxKeys or {}
	local flKey = keys.fl or "leg"
	local frKey = keys.fr or "leg"
	local blKey = keys.bl or "leg"
	local brKey = keys.br or "leg"
	local fcy = fTopY - fSize.Y * 0.5
	local bcy = bTopY - bSize.Y * 0.5
	local list: { PartBlueprint } = {
		partDef("Head", "head", cfg.headSize, cfg.headOffset, cfg.headPivot, nil, "head", "head"),
		partDef("LegFL", flKey, fSize, v3(cfg.legX, fcy, cfg.legFrontZ), v3(cfg.legX, fTopY, cfg.legFrontZ), nil, "legA", "body"),
		partDef("LegFR", frKey, fSize, v3(-cfg.legX, fcy, cfg.legFrontZ), v3(-cfg.legX, fTopY, cfg.legFrontZ), nil, "legB", "body"),
		partDef("LegBL", blKey, bSize, v3(bx, bcy, cfg.legBackZ), v3(bx, bTopY, cfg.legBackZ), nil, "legB", "body"),
		partDef("LegBR", brKey, bSize, v3(-bx, bcy, cfg.legBackZ), v3(-bx, bTopY, cfg.legBackZ), nil, "legA", "body"),
	}
	if cfg.extras then
		for _, ex in ipairs(cfg.extras) do
			table.insert(list, ex)
		end
	end
	return list
end

local function makeHumanoidParts(cfg: {
	armW: number,
	armD: number,
	armH: number?,
	legW: number,
	legD: number,
	legH: number?,
	headSize: Vector3?,
	armsOutstretched: boolean?,
	distinctLimbs: boolean?,
	extras: { PartBlueprint }?,
}): { PartBlueprint }
	local ah = cfg.armH or 12
	local lh = cfg.legH or 12
	local hs = cfg.headSize or v3(8, 8, 8)
	local ax = 4 + cfg.armW * 0.5
	local lx = if cfg.legW <= 2 then 2 else 1.9
	local armRot = if cfg.armsOutstretched then v3(90, 0, 0) else nil
	local armSwingA: SwingRole = if cfg.armsOutstretched then "armA" else "legB"
	local armSwingB: SwingRole = if cfg.armsOutstretched then "armB" else "legA"
	local armLKey = if cfg.distinctLimbs then "arm_l" else "arm"
	local armRKey = if cfg.distinctLimbs then "arm_r" else "arm"
	local legLKey = if cfg.distinctLimbs then "leg_l" else "leg"
	local legRKey = if cfg.distinctLimbs then "leg_r" else "leg"
	local armCenterY = 6 - ah * 0.5
	local legCenterY = -6 - lh * 0.5

	local list: { PartBlueprint } = {
		partDef("Head", "head", hs, v3(0, 6 + hs.Y * 0.5, 0), v3(0, 6, 0), nil, "head", "head"),
		partDef("ArmL", armLKey, v3(cfg.armW, ah, cfg.armD), v3(ax, armCenterY, 0), v3(ax, 4, 0), armRot, armSwingA, "body"),
		partDef("ArmR", armRKey, v3(cfg.armW, ah, cfg.armD), v3(-ax, armCenterY, 0), v3(-ax, 4, 0), armRot, armSwingB, "body"),
		partDef("LegL", legLKey, v3(cfg.legW, lh, cfg.legD), v3(lx, legCenterY, 0), v3(lx, -6, 0), nil, "legA", "body"),
		partDef("LegR", legRKey, v3(cfg.legW, lh, cfg.legD), v3(-lx, legCenterY, 0), v3(-lx, -6, 0), nil, "legB", "body"),
	}
	if cfg.extras then
		for _, ex in ipairs(cfg.extras) do
			table.insert(list, ex)
		end
	end
	return list
end

local function makeSpiderParts(texPrefix: string, scale: number): MobBlueprint
	local list: { PartBlueprint } = {
		partDef("Head", "head", v3(8, 8, 8), v3(0, 0, -7), v3(0, 0, -3), nil, "head", "head"),
		partDef("Abdomen", "abdomen", v3(10, 8, 12), v3(0, 0, 9), nil, nil, nil, "body"),
	}
	local yaws = { -45, -18, 18, 45 }
	local zPos = { -2, -1, 0, 1 }
	for i = 1, 4 do
		local yw = yaws[i]
		local zp = zPos[i]
		local sRoleL: SwingRole = if (i % 2 == 1) then "spiderA" else "spiderB"
		local sRoleR: SwingRole = if (i % 2 == 1) then "spiderB" else "spiderA"
		table.insert(list, partDef(
			"LegL" .. i,
			"leg",
			v3(16, 2, 2),
			v3(11, 0, zp),
			v3(3.5, 0, zp),
			v3(0, yw, -35),
			sRoleL,
			"body"
		))
		table.insert(list, partDef(
			"LegR" .. i,
			"leg",
			v3(16, 2, 2),
			v3(-11, 0, zp),
			v3(-3.5, 0, zp),
			v3(0, -yw, 35),
			sRoleR,
			"body"
		))
	end
	return {
		archetype = "spider",
		texPrefix = texPrefix,
		bodySizePx = v3(6, 6, 6),
		hipHeightPx = 5.5,
		scale = scale,
		bodyBoxKey = "body",
		parts = list,
	}
end

local function makeVillagerParts(texPrefix: string): MobBlueprint
	return {
		archetype = "villager",
		texPrefix = texPrefix,
		bodySizePx = v3(8, 12, 6),
		hipHeightPx = 12,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(8, 10, 8), v3(0, 11, 0), v3(0, 6, 0), nil, "head", "head"),
			partDef("Nose", "nose", v3(2, 4, 2), v3(0, 8, -5), v3(0, 6, 0), nil, "head", "head"),
			partDef("ArmL", "arm", v3(4, 8, 4), v3(6, 1, -1), v3(6, 3, -1), v3(43, 0, 0), nil, "body"),
			partDef("ArmR", "arm", v3(4, 8, 4), v3(-6, 1, -1), v3(-6, 3, -1), v3(43, 0, 0), nil, "body"),
			partDef("ArmChest", "chestarm", v3(8, 4, 4), v3(0, -1.5, -3.5), v3(0, 3, -1), v3(43, 0, 0), nil, "body"),
			partDef("LegL", "leg", v3(4, 12, 4), v3(2, -12, 0), v3(2, -6, 0), nil, "legA", "body"),
			partDef("LegR", "leg", v3(4, 12, 4), v3(-2, -12, 0), v3(-2, -6, 0), nil, "legB", "body"),
		},
	}
end

local ARCHETYPES: { [string]: MobBlueprint } = {
	pig = {
		archetype = "pig",
		texPrefix = "pig",
		bodySizePx = v3(10, 8, 16),
		hipHeightPx = 6,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(8, 8, 8),
			headOffset = v3(0, 2, -10),
			headPivot = v3(0, 2, -6),
			legSize = v3(4, 6, 4),
			legX = 3,
			legFrontZ = -5,
			legBackZ = 7,
			legTopY = -4,
			extras = {
				partDef("Snout", "snout", v3(4, 3, 1), v3(0, 0.5, -14.5), v3(0, 2, -6), nil, "head", "accent", Color3.fromRGB(235, 138, 138)),
			},
		}),
	},

	cow = {
		archetype = "cow",
		texPrefix = "cow",
		bodySizePx = v3(12, 10, 18),
		hipHeightPx = 12,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(8, 8, 6),
			headOffset = v3(0, 3, -12),
			headPivot = v3(0, 3, -9),
			legSize = v3(4, 12, 4),
			legX = 4,
			legFrontZ = -7,
			legBackZ = 6,
			legTopY = -5,
			extras = {
				partDef("HornL", "horn", v3(1, 3, 1), v3(4.5, 6.5, -12.5), v3(0, 3, -9), nil, "head", "accent", Color3.fromRGB(165, 155, 145)),
				partDef("HornR", "horn", v3(1, 3, 1), v3(-4.5, 6.5, -12.5), v3(0, 3, -9), nil, "head", "accent", Color3.fromRGB(165, 155, 145)),
				partDef("Udder", "udder", v3(4, 1, 6), v3(0, -5.5, 4), nil, nil, nil, "accent", Color3.fromRGB(240, 175, 175)),
			},
		}),
	},

	sheep = {
		archetype = "sheep",
		texPrefix = "sheep",
		bodySizePx = v3(8, 6, 16),
		hipHeightPx = 12,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(6, 6, 8),
			headOffset = v3(0, 3, -11),
			headPivot = v3(0, 3, -8),
			legSize = v3(4, 12, 4),
			legX = 3,
			legFrontZ = -5,
			legBackZ = 7,
			legTopY = -3,
			extras = {
				partDef("WoolBody", "fur_body", v3(11.5, 9.5, 19.5), v3(0, 0, 0), nil, nil, nil, "accent", Color3.fromRGB(238, 238, 238)),
				partDef("WoolHead", "fur_head", v3(7.2, 7.2, 7.2), v3(0, 3, -9.5), v3(0, 3, -8), nil, "head", "accent", Color3.fromRGB(238, 238, 238)),
			},
		}),
	},

	chicken = {
		archetype = "chicken",
		texPrefix = "chicken",
		bodySizePx = v3(6, 6, 8),
		hipHeightPx = 5,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(4, 6, 3), v3(0, 4, -4.5), v3(0, 1, -4), nil, "head", "body"),
			partDef("Beak", "beak", v3(4, 2, 2), v3(0, 4, -7), v3(0, 1, -4), nil, "head", "accent", Color3.fromRGB(240, 185, 50)),
			partDef("Wattle", "wattle", v3(2, 2, 2), v3(0, 2, -6), v3(0, 1, -4), nil, "head", "accent", Color3.fromRGB(220, 35, 35)),
			partDef("WingL", "wing", v3(1, 4, 6), v3(3.5, 1, 0), v3(3.5, 3, 0), nil, "wingL", "body"),
			partDef("WingR", "wing", v3(1, 4, 6), v3(-3.5, 1, 0), v3(-3.5, 3, 0), nil, "wingR", "body"),
			partDef("LegL", "leg", v3(3, 5, 3), v3(1.5, -5.5, 0), v3(1.5, -3, 0), nil, "legA", "accent", Color3.fromRGB(235, 180, 40)),
			partDef("LegR", "leg", v3(3, 5, 3), v3(-1.5, -5.5, 0), v3(-1.5, -3, 0), nil, "legB", "accent", Color3.fromRGB(235, 180, 40)),
		},
	},

	wolf = {
		archetype = "wolf",
		texPrefix = "wolf",
		bodySizePx = v3(6, 6, 12),
		hipHeightPx = 8,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(6, 6, 4),
			headOffset = v3(0, 0.5, -8),
			headPivot = v3(0, 0.5, -6),
			legSize = v3(2, 8, 2),
			legX = 1.5,
			legFrontZ = -4,
			legBackZ = 6,
			legTopY = -3,
			extras = {
				partDef("Chest", "chest", v3(8, 7, 6), v3(0, 0, -3.5), nil, nil, nil, "body"),
				partDef("Snout", "snout", v3(3, 3, 4), v3(0, -1, -12), v3(0, 0.5, -6), nil, "head", "head"),
				partDef("EarL", "ear", v3(2, 2, 1), v3(2, 4.5, -7.5), v3(0, 0.5, -6), nil, "head", "head"),
				partDef("EarR", "ear", v3(2, 2, 1), v3(-2, 4.5, -7.5), v3(0, 0.5, -6), nil, "head", "head"),
				partDef("Tail", "tail", v3(2, 8, 2), v3(0, -1, 9), v3(0, 2, 6.5), v3(36, 0, 0), "tail", "body"),
			},
		}),
	},

	creeper = {
		archetype = "creeper",
		texPrefix = "creeper",
		bodySizePx = v3(8, 12, 4),
		hipHeightPx = 6,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(8, 8, 8), v3(0, 10, 0), v3(0, 6, 0), nil, "head", "head"),
			partDef("LegFL", "leg", v3(4, 6, 4), v3(2, -9, -4), v3(2, -6, -4), nil, "legA", "body"),
			partDef("LegFR", "leg", v3(4, 6, 4), v3(-2, -9, -4), v3(-2, -6, -4), nil, "legB", "body"),
			partDef("LegBL", "leg", v3(4, 6, 4), v3(2, -9, 4), v3(2, -6, 4), nil, "legB", "body"),
			partDef("LegBR", "leg", v3(4, 6, 4), v3(-2, -9, 4), v3(-2, -6, 4), nil, "legA", "body"),
		},
	},

	zombie = {
		archetype = "zombie",
		texPrefix = "zombie",
		bodySizePx = v3(8, 12, 4),
		hipHeightPx = 12,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeHumanoidParts({ armW = 4, armD = 4, legW = 4, legD = 4, armsOutstretched = true }),
	},

	biped_arms = {
		archetype = "biped_arms",
		texPrefix = "steve",
		bodySizePx = v3(8, 12, 4),
		hipHeightPx = 12,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeHumanoidParts({ armW = 4, armD = 4, legW = 4, legD = 4, armsOutstretched = false, distinctLimbs = true }),
	},

	skeleton = {
		archetype = "skeleton",
		texPrefix = "skeleton",
		bodySizePx = v3(8, 12, 4),
		hipHeightPx = 12,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeHumanoidParts({ armW = 2, armD = 2, legW = 2, legD = 2, armsOutstretched = true }),
	},

	enderman = {
		archetype = "enderman",
		texPrefix = "enderman",
		bodySizePx = v3(8, 12, 4),
		hipHeightPx = 28,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(8, 8, 8), v3(0, 10, 0), v3(0, 6, 0), nil, "head", "head"),
			partDef("ArmL", "limb", v3(2, 30, 2), v3(5, -11, 0), v3(5, 4, 0), nil, "armA", "body"),
			partDef("ArmR", "limb", v3(2, 30, 2), v3(-5, -11, 0), v3(-5, 4, 0), nil, "armB", "body"),
			partDef("LegL", "limb", v3(2, 30, 2), v3(2, -19, 0), v3(2, -4, 0), nil, "legA", "body"),
			partDef("LegR", "limb", v3(2, 30, 2), v3(-2, -19, 0), v3(-2, -4, 0), nil, "legB", "body"),
		},
	},

	spider = makeSpiderParts("spider", 1),
	cave_spider = makeSpiderParts("cave_spider", 0.7),
	villager = makeVillagerParts("villager"),

	iron_golem = {
		archetype = "iron_golem",
		texPrefix = "iron_golem",
		bodySizePx = v3(18, 12, 11),
		hipHeightPx = 20,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(8, 10, 8), v3(0, 11, -2), v3(0, 6, 0), nil, "head", "head"),
			partDef("Nose", "nose", v3(2, 4, 2), v3(0, 8, -7), v3(0, 6, 0), nil, "head", "head"),
			partDef("Waist", "waist", v3(9, 5, 6), v3(0, -8.5, 0), nil, nil, nil, "body"),
			partDef("ArmL", "arm_l", v3(4, 30, 6), v3(11, -9, 0), v3(11, 6, 0), nil, "armA", "body"),
			partDef("ArmR", "arm_r", v3(4, 30, 6), v3(-11, -9, 0), v3(-11, 6, 0), nil, "armB", "body"),
			partDef("LegL", "leg_l", v3(6, 16, 5), v3(4.5, -18, 0), v3(4.5, -10, 0), nil, "legA", "body"),
			partDef("LegR", "leg_r", v3(6, 16, 5), v3(-4.5, -18, 0), v3(-4.5, -10, 0), nil, "legB", "body"),
		},
	},

	slime = {
		archetype = "slime",
		texPrefix = "slime",
		bodySizePx = v3(8, 8, 8),
		hipHeightPx = 0,
		scale = 1.8,
		bodyBoxKey = "outer",
		bodyTransparency = 1,
		parts = {
			partDef("Core", "core", v3(6, 6, 6), v3(0, 0, 0), nil, nil, nil, "head"),
		},
	},

	allay = {
		archetype = "allay",
		texPrefix = "allay",
		bodySizePx = v3(3, 4, 2),
		hipHeightPx = 4,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(5, 5, 5), v3(0, 4.5, 0), v3(0, 2, 0), nil, "head", "head"),
			partDef("Skirt", "skirt", v3(2.6, 4.6, 1.6), v3(0, -1, 0), nil, nil, nil, "body"),
			partDef("ArmL", "arm_l", v3(1, 4, 2), v3(2, 0, 0), v3(2, 2, 0), nil, "armA", "body"),
			partDef("ArmR", "arm_r", v3(1, 4, 2), v3(-2, 0, 0), v3(-2, 2, 0), nil, "armB", "body"),
			partDef("WingL", "wing_l", v3(0.3, 5, 8), v3(0.6, 1, 5), v3(0.5, 1.5, 1), nil, "wingL", "accent", nil, 1),
			partDef("WingR", "wing_r", v3(0.3, 5, 8), v3(-0.6, 1, 5), v3(-0.5, 1.5, 1), nil, "wingR", "accent", nil, 1),
		},
	},

	vex = {
		archetype = "allay",
		texPrefix = "vex",
		bodySizePx = v3(3, 4, 2),
		hipHeightPx = 4,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(5, 5, 5), v3(0, 4.5, 0), v3(0, 2, 0), nil, "head", "head"),
			partDef("Skirt", "skirt", v3(2.6, 4.6, 1.6), v3(0, -1, 0), nil, nil, nil, "body"),
			partDef("ArmL", "arm_l", v3(2, 4, 2), v3(2.2, 0, 0), v3(2.2, 2, 0), nil, "armA", "body"),
			partDef("ArmR", "arm_r", v3(2, 4, 2), v3(-2.2, 0, 0), v3(-2.2, 2, 0), nil, "armB", "body"),
			partDef("WingL", "wing_l", v3(0.3, 5, 8), v3(0.6, 1, 5), v3(0.5, 1.5, 1), nil, "wingL", "accent", nil, 1),
			partDef("WingR", "wing_r", v3(0.3, 5, 8), v3(-0.6, 1, 5), v3(-0.5, 1.5, 1), nil, "wingR", "accent", nil, 1),
		},
	},

	illager = {
		archetype = "villager",
		texPrefix = "pillager",
		bodySizePx = v3(8, 12, 6),
		hipHeightPx = 12,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeHumanoidParts({
			armW = 4,
			armD = 4,
			legW = 4,
			legD = 4,
			headSize = v3(8, 10, 8),
			distinctLimbs = true,
			extras = {
				partDef("Nose", "nose", v3(2, 4, 2), v3(0, 8, -5), v3(0, 6, 0), nil, "head", "head"),
				partDef("Coat", "coat", v3(8.5, 20, 6.5), v3(0, -4, 0), nil, nil, nil, "body", nil, 1),
			},
		}),
	},

	zombie_villager = {
		archetype = "villager",
		texPrefix = "zombie_villager",
		bodySizePx = v3(8, 12, 6),
		hipHeightPx = 12,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeHumanoidParts({
			armW = 4,
			armD = 4,
			legW = 4,
			legD = 4,
			headSize = v3(8, 10, 8),
			armsOutstretched = true,
			distinctLimbs = true,
			extras = {
				partDef("Nose", "nose", v3(2, 4, 2), v3(0, 8, -5), v3(0, 6, 0), nil, "head", "head"),
				partDef("Coat", "coat", v3(8.4, 20, 6.4), v3(0, -4, 0), nil, nil, nil, "body", nil, 1),
			},
		}),
	},

	piglin = {
		archetype = "biped_arms",
		texPrefix = "piglin",
		bodySizePx = v3(8, 12, 4),
		hipHeightPx = 12,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeHumanoidParts({
			armW = 4,
			armD = 4,
			legW = 4,
			legD = 4,
			headSize = v3(10, 8, 8),
			distinctLimbs = true,
			extras = {
				partDef("Snout", "snout", v3(4, 4, 1), v3(0, 8, -4.5), v3(0, 6, 0), nil, "head", "head"),
				partDef("EarL", "ear_l", v3(1, 5, 4), v3(5.5, 10.5, 0), v3(0, 6, 0), v3(0, 0, -25), "head", "head", nil, 1),
				partDef("EarR", "ear_r", v3(1, 5, 4), v3(-5.5, 10.5, 0), v3(0, 6, 0), v3(0, 0, 25), "head", "head", nil, 1),
			},
		}),
	},

	warden = {
		archetype = "iron_golem",
		texPrefix = "warden",
		bodySizePx = v3(18, 21, 11),
		hipHeightPx = 13,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(16, 16, 10), v3(0, 18.5, -1), v3(0, 10.5, 0), nil, "head", "head"),
			partDef("TendrilL", "tendril_l", v3(16, 16, 0.3), v3(16, 22, -1), v3(0, 10.5, 0), nil, "head", "accent", nil, 1),
			partDef("TendrilR", "tendril_r", v3(16, 16, 0.3), v3(-16, 22, -1), v3(0, 10.5, 0), nil, "head", "accent", nil, 1),
			partDef("RibL", "rib_l", v3(9, 21, 0.3), v3(4.5, 0, -5.8), nil, nil, nil, "body", nil, 1),
			partDef("RibR", "rib_r", v3(9, 21, 0.3), v3(-4.5, 0, -5.8), nil, nil, nil, "body", nil, 1),
			partDef("ArmL", "arm_l", v3(8, 28, 8), v3(13, -3.5, 0), v3(13, 10.5, 0), nil, "armA", "body"),
			partDef("ArmR", "arm_r", v3(8, 28, 8), v3(-13, -3.5, 0), v3(-13, 10.5, 0), nil, "armB", "body"),
			partDef("LegL", "leg_l", v3(6, 13, 6), v3(5.9, -17, 0), v3(5.9, -10.5, 0), nil, "legA", "body"),
			partDef("LegR", "leg_r", v3(6, 13, 6), v3(-5.9, -17, 0), v3(-5.9, -10.5, 0), nil, "legB", "body"),
		},
	},

	snow_golem = {
		archetype = "biped_arms",
		texPrefix = "snow_golem",
		bodySizePx = v3(10, 10, 10),
		hipHeightPx = 12,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("LowerBody", "lower_body", v3(12, 12, 12), v3(0, -11, 0), nil, nil, nil, "body"),
			partDef("Head", "head", v3(8, 8, 8), v3(0, 9, 0), v3(0, 5, 0), nil, "head", "head"),
			partDef("Pumpkin", "pumpkin", v3(10, 10, 10), v3(0, 10, 0), v3(0, 5, 0), nil, "head", "accent"),
			partDef("ArmL", "arm", v3(12, 2, 2), v3(9, 1, 0), v3(5, 3, 0), v3(0, 0, -45), "armA", "accent"),
			partDef("ArmR", "arm", v3(12, 2, 2), v3(-9, 1, 0), v3(-5, 3, 0), v3(0, 0, 45), "armB", "accent"),
		},
	},

	horse = {
		archetype = "cow",
		texPrefix = "horse",
		bodySizePx = v3(10, 10, 22),
		hipHeightPx = 11,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(6, 5, 7),
			headOffset = v3(0, 14, -14),
			headPivot = v3(0, 6, -11),
			legSize = v3(4, 11, 4),
			legX = 3,
			legFrontZ = -8,
			legBackZ = 7,
			legTopY = -5,
			legBoxKeys = { fl = "leg_l", fr = "leg_r", bl = "leg_l", br = "leg_r" },
			extras = {
				partDef("Neck", "neck", v3(4, 12, 7), v3(0, 8, -12), v3(0, 6, -11), v3(-25, 0, 0), "head", "body"),
				partDef("Mane", "mane", v3(2, 16, 2), v3(0, 8, -9), v3(0, 6, -11), v3(-25, 0, 0), "head", "accent", nil, 1),
				partDef("Snout", "snout", v3(4, 5, 5), v3(0, 14, -19.5), v3(0, 6, -11), nil, "head", "head"),
				partDef("EarL", "ear", v3(2, 3, 1), v3(1.5, 17.5, -11.5), v3(0, 6, -11), nil, "head", "head", nil, 1),
				partDef("EarR", "ear", v3(2, 3, 1), v3(-1.5, 17.5, -11.5), v3(0, 6, -11), nil, "head", "head", nil, 1),
				partDef("Tail", "tail", v3(3, 14, 4), v3(0, 0, 12.5), v3(0, 3, 11), v3(28, 0, 0), "tail", "accent", nil, 1),
			},
		}),
	},

	donkey = {
		archetype = "cow",
		texPrefix = "donkey",
		bodySizePx = v3(10, 10, 22),
		hipHeightPx = 11,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(6, 5, 7),
			headOffset = v3(0, 14, -14),
			headPivot = v3(0, 6, -11),
			legSize = v3(4, 11, 4),
			legX = 3,
			legFrontZ = -8,
			legBackZ = 7,
			legTopY = -5,
			legBoxKeys = { fl = "leg_l", fr = "leg_r", bl = "leg_l", br = "leg_r" },
			extras = {
				partDef("Neck", "neck", v3(4, 12, 7), v3(0, 8, -12), v3(0, 6, -11), v3(-25, 0, 0), "head", "body"),
				partDef("Snout", "snout", v3(4, 5, 5), v3(0, 14, -19.5), v3(0, 6, -11), nil, "head", "head"),
				partDef("EarL", "ear", v3(2, 7, 1), v3(1.8, 19, -11.5), v3(0, 6, -11), v3(0, 0, -15), "head", "head", nil, 1),
				partDef("EarR", "ear", v3(2, 7, 1), v3(-1.8, 19, -11.5), v3(0, 6, -11), v3(0, 0, 15), "head", "head", nil, 1),
				partDef("ChestL", "chest", v3(8, 8, 3), v3(6.5, 1, 3), nil, v3(0, 90, 0), nil, "accent"),
				partDef("ChestR", "chest", v3(8, 8, 3), v3(-6.5, 1, 3), nil, v3(0, -90, 0), nil, "accent"),
				partDef("Tail", "tail", v3(3, 14, 4), v3(0, 0, 12.5), v3(0, 3, 11), v3(28, 0, 0), "tail", "accent", nil, 1),
			},
		}),
	},

	llama = {
		archetype = "cow",
		texPrefix = "llama",
		bodySizePx = v3(12, 10, 18),
		hipHeightPx = 14,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(8, 18, 6),
			headOffset = v3(0, 10, -10),
			headPivot = v3(0, 3, -8),
			legSize = v3(4, 14, 4),
			legX = 3.5,
			legFrontZ = -6,
			legBackZ = 6,
			legTopY = -5,
			extras = {
				partDef("Snout", "snout", v3(4, 4, 9), v3(0, 15, -14.5), v3(0, 3, -8), nil, "head", "head"),
				partDef("EarL", "ear", v3(3, 3, 2), v3(2.5, 20.5, -9), v3(0, 3, -8), nil, "head", "head"),
				partDef("EarR", "ear", v3(3, 3, 2), v3(-2.5, 20.5, -9), v3(0, 3, -8), nil, "head", "head"),
				partDef("ChestL", "chest_l", v3(8, 8, 3), v3(7.5, 0, 2), nil, v3(0, 90, 0), nil, "accent"),
				partDef("ChestR", "chest_r", v3(8, 8, 3), v3(-7.5, 0, 2), nil, v3(0, -90, 0), nil, "accent"),
			},
		}),
		-- Remap llama neck to neck boxKey instead of head
	},

	cat = {
		archetype = "wolf",
		texPrefix = "cat",
		bodySizePx = v3(4, 6, 16),
		hipHeightPx = 6,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(5, 4, 5),
			headOffset = v3(0, 1.5, -10.5),
			headPivot = v3(0, 1.5, -8),
			legSize = v3(2, 10, 2),
			backLegSize = v3(2, 6, 2),
			legX = 1.2,
			legFrontZ = -5,
			legBackZ = 5,
			legTopY = 0,
			backLegTopY = -3,
			legBoxKeys = { fl = "leg_front", fr = "leg_front", bl = "leg_back", br = "leg_back" },
			extras = {
				partDef("Snout", "snout", v3(3, 2, 2), v3(0, 0.5, -13.5), v3(0, 1.5, -8), nil, "head", "head"),
				partDef("EarL", "ear_l", v3(1, 1, 2), v3(1.5, 4, -9.5), v3(0, 1.5, -8), nil, "head", "head"),
				partDef("EarR", "ear_r", v3(1, 1, 2), v3(-1.5, 4, -9.5), v3(0, 1.5, -8), nil, "head", "head"),
				partDef("Tail", "tail", v3(1, 8, 1), v3(0, 0.5, 11), v3(0, 2, 8), v3(50, 0, 0), "tail", "body"),
			},
		}),
	},

	fox = {
		archetype = "wolf",
		texPrefix = "fox",
		bodySizePx = v3(6, 6, 11),
		hipHeightPx = 6,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(8, 6, 6),
			headOffset = v3(0, 0.5, -8.5),
			headPivot = v3(0, 0.5, -5.5),
			legSize = v3(2, 6, 2),
			legX = 2,
			legFrontZ = -3.5,
			legBackZ = 4,
			legTopY = -3,
			legBoxKeys = { fl = "leg_l", fr = "leg_r", bl = "leg_l", br = "leg_r" },
			extras = {
				partDef("Snout", "snout", v3(4, 2, 3), v3(0, -1, -13), v3(0, 0.5, -5.5), nil, "head", "head"),
				partDef("EarL", "ear_l", v3(2, 2, 1), v3(3, 4.5, -7.5), v3(0, 0.5, -5.5), nil, "head", "head"),
				partDef("EarR", "ear_r", v3(2, 2, 1), v3(-3, 4.5, -7.5), v3(0, 0.5, -5.5), nil, "head", "head"),
				partDef("Tail", "tail", v3(4, 5, 9), v3(0, -1, 10), v3(0, 0, 5.5), nil, "tail", "accent"),
			},
		}),
	},

	goat = {
		archetype = "cow",
		texPrefix = "goat",
		bodySizePx = v3(9, 11, 16),
		hipHeightPx = 10,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(5, 7, 10),
			headOffset = v3(0, 6, -12),
			headPivot = v3(0, 4, -8),
			legSize = v3(3, 10, 3),
			backLegSize = v3(3, 6, 3),
			legX = 2.5,
			legFrontZ = -5.5,
			legBackZ = 5.5,
			legTopY = -5,
			backLegTopY = -9,
			legBoxKeys = { fl = "leg_fl", fr = "leg_fr", bl = "leg_bl", br = "leg_br" },
			extras = {
				partDef("HornL", "horn", v3(2, 7, 2), v3(1.5, 11.5, -10.5), v3(0, 4, -8), nil, "head", "accent"),
				partDef("HornR", "horn", v3(2, 7, 2), v3(-1.5, 11.5, -10.5), v3(0, 4, -8), nil, "head", "accent"),
				partDef("EarL", "ear", v3(3, 2, 1), v3(3.5, 8.5, -9.5), v3(0, 4, -8), nil, "head", "head"),
				partDef("EarR", "ear", v3(3, 2, 1), v3(-3.5, 8.5, -9.5), v3(0, 4, -8), nil, "head", "head"),
				partDef("Goatee", "goatee", v3(0.3, 7, 5), v3(0, 0, -13), v3(0, 4, -8), nil, "head", "accent", nil, 1),
			},
		}),
	},

	panda = {
		archetype = "cow",
		texPrefix = "panda",
		bodySizePx = v3(19, 13, 26),
		hipHeightPx = 9,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(13, 10, 9),
			headOffset = v3(0, 0, -17.5),
			headPivot = v3(0, 0, -13),
			legSize = v3(6, 9, 6),
			legX = 5.5,
			legFrontZ = -9,
			legBackZ = 9,
			legTopY = -6.5,
			extras = {
				partDef("Snout", "snout", v3(7, 5, 2), v3(0, -1.5, -23), v3(0, 0, -13), nil, "head", "head"),
				partDef("EarL", "ear", v3(5, 4, 1), v3(6, 6, -15), v3(0, 0, -13), nil, "head", "accent"),
				partDef("EarR", "ear", v3(5, 4, 1), v3(-6, 6, -15), v3(0, 0, -13), nil, "head", "accent"),
			},
		}),
	},

	polar_bear = {
		archetype = "cow",
		texPrefix = "polar_bear",
		bodySizePx = v3(14, 11, 14),
		hipHeightPx = 10,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(7, 7, 7),
			headOffset = v3(0, 2, -20.5),
			headPivot = v3(0, 2, -17),
			legSize = v3(4, 10, 6),
			backLegSize = v3(4, 10, 8),
			legX = 4.5,
			legFrontZ = -10,
			legBackZ = 4,
			legTopY = -5,
			legBoxKeys = { fl = "leg_front", fr = "leg_front", bl = "leg_back", br = "leg_back" },
			extras = {
				partDef("Chest", "chest", v3(12, 10, 12), v3(0, 0, -11), nil, nil, nil, "body"),
				partDef("Snout", "snout", v3(5, 3, 3), v3(0, 0, -25), v3(0, 2, -17), nil, "head", "head"),
				partDef("EarL", "ear", v3(2, 2, 1), v3(3.5, 5.5, -18.5), v3(0, 2, -17), nil, "head", "head"),
				partDef("EarR", "ear", v3(2, 2, 1), v3(-3.5, 5.5, -18.5), v3(0, 2, -17), nil, "head", "head"),
			},
		}),
	},

	hoglin = {
		archetype = "cow",
		texPrefix = "hoglin",
		bodySizePx = v3(16, 14, 26),
		hipHeightPx = 14,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(14, 6, 19),
			headOffset = v3(0, 0, -20),
			headPivot = v3(0, 2, -12),
			legSize = v3(6, 14, 6),
			backLegSize = v3(5, 11, 5),
			legX = 4,
			backLegX = 5,
			legFrontZ = -8.5,
			legBackZ = 10,
			legTopY = -7,
			backLegTopY = -10,
			legBoxKeys = { fl = "leg_fl", fr = "leg_fr", bl = "leg_bl", br = "leg_br" },
			extras = {
				partDef("Mane", "mane", v3(0.3, 10, 19), v3(0, 12, -2), nil, nil, nil, "accent", nil, 1),
				partDef("EarL", "ear_l", v3(6, 1, 4), v3(9, 4.5, -15), v3(0, 2, -12), v3(0, 0, 35), "head", "head"),
				partDef("EarR", "ear_r", v3(6, 1, 4), v3(-9, 4.5, -15), v3(0, 2, -12), v3(0, 0, -35), "head", "head"),
				partDef("HornL", "horn_l", v3(2, 11, 2), v3(7, 4, -22), v3(0, 2, -12), nil, "head", "accent"),
				partDef("HornR", "horn_r", v3(2, 11, 2), v3(-7, 4, -22), v3(0, 2, -12), nil, "head", "accent"),
			},
		}),
	},

	camel = {
		archetype = "cow",
		texPrefix = "camel",
		bodySizePx = v3(15, 12, 27),
		hipHeightPx = 21,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(5, 5, 6),
			headOffset = v3(0, 18, -26),
			headPivot = v3(0, 3, -13),
			legSize = v3(5, 21, 5),
			legX = 4.9,
			legFrontZ = -10.5,
			legBackZ = 9.5,
			legTopY = -6,
			legBoxKeys = { fl = "leg_fl", fr = "leg_fr", bl = "leg_bl", br = "leg_br" },
			extras = {
				partDef("Hump", "hump", v3(9, 5, 11), v3(0, 8.5, -1), nil, nil, nil, "body"),
				partDef("NeckLow", "neck_low", v3(7, 8, 19), v3(0, 3, -17), v3(0, 3, -13), nil, "head", "body"),
				partDef("Neck", "neck", v3(7, 14, 7), v3(0, 14, -20), v3(0, 3, -13), nil, "head", "body"),
				partDef("EarL", "ear_l", v3(3, 1, 2), v3(3.5, 20.5, -21), v3(0, 3, -13), nil, "head", "head"),
				partDef("EarR", "ear_r", v3(3, 1, 2), v3(-3.5, 20.5, -21), v3(0, 3, -13), nil, "head", "head"),
				partDef("Tail", "tail_flat", v3(3, 14, 0.3), v3(0, -1, 14), v3(0, 6, 13.5), nil, "tail", "accent", nil, 1),
			},
		}),
	},

	ravager = {
		archetype = "cow",
		texPrefix = "ravager",
		bodySizePx = v3(14, 20, 16),
		hipHeightPx = 37,
		scale = 0.7,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(16, 20, 16),
			headOffset = v3(0, 4, -22),
			headPivot = v3(0, 4, -14),
			legSize = v3(8, 37, 8),
			legX = 8,
			legFrontZ = -5,
			legBackZ = 14,
			legTopY = -10,
			legBoxKeys = { fl = "leg_front", fr = "leg_front", bl = "leg_back", br = "leg_back" },
			extras = {
				partDef("Neck", "neck", v3(10, 10, 18), v3(0, 4, -10), v3(0, 4, -14), nil, "head", "body"),
				partDef("Jaw", "jaw", v3(16, 3, 16), v3(0, -6.5, -22), v3(0, 4, -14), nil, "head", "head"),
				partDef("HornL", "horn_l", v3(2, 14, 4), v3(9, 12, -20), v3(0, 4, -14), v3(-60, 0, 0), "head", "accent"),
				partDef("HornR", "horn_r", v3(2, 14, 4), v3(-9, 12, -20), v3(0, 4, -14), v3(-60, 0, 0), "head", "accent"),
			},
		}),
	},

	sniffer = {
		archetype = "cow",
		texPrefix = "sniffer",
		bodySizePx = v3(25, 29, 40),
		hipHeightPx = 9,
		scale = 0.85,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(13, 18, 11),
			headOffset = v3(0, -4, -25),
			headPivot = v3(0, -4, -20),
			legSize = v3(7, 10, 8),
			legX = 7.5,
			legFrontZ = -15,
			legBackZ = 15,
			legTopY = -14,
			legBoxKeys = { fl = "leg_fl", fr = "leg_fr", bl = "leg_bl", br = "leg_br" },
			extras = {
				partDef("LegML", "leg_ml", v3(7, 10, 8), v3(7.5, -19, 0), v3(7.5, -14, 0), nil, "legB", "body"),
				partDef("LegMR", "leg_mr", v3(7, 10, 8), v3(-7.5, -19, 0), v3(-7.5, -14, 0), nil, "legA", "body"),
				partDef("Snout", "snout", v3(13, 12, 9), v3(0, -5, -34), v3(0, -4, -20), nil, "head", "head"),
				partDef("EarL", "ear_l", v3(1, 19, 7), v3(7, -6, -24), v3(0, -4, -20), nil, "head", "head"),
				partDef("EarR", "ear_r", v3(1, 19, 7), v3(-7, -6, -24), v3(0, -4, -20), nil, "head", "head"),
			},
		}),
	},

	armadillo = {
		archetype = "pig",
		texPrefix = "armadillo",
		bodySizePx = v3(8, 8, 12),
		hipHeightPx = 3,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(3, 5, 2),
			headOffset = v3(0, -1, -7.5),
			headPivot = v3(0, 0, -6),
			legSize = v3(2, 3, 2),
			legX = 2,
			legFrontZ = -4,
			legBackZ = 4,
			legTopY = -4,
			legBoxKeys = { fl = "leg_fl", fr = "leg_fr", bl = "leg_bl", br = "leg_br" },
			extras = {
				partDef("Shell", "shell", v3(8.5, 8.5, 12.5), v3(0, 0.2, 0), nil, nil, nil, "body", nil, 1),
				partDef("EarL", "ear_l", v3(2, 5, 0.3), v3(2, 2.5, -7), v3(0, 0, -6), nil, "head", "head", nil, 1),
				partDef("EarR", "ear_r", v3(2, 5, 0.3), v3(-2, 2.5, -7), v3(0, 0, -6), nil, "head", "head", nil, 1),
				partDef("Tail", "tail", v3(1, 6, 1), v3(0, -3, 7), v3(0, -1, 6), v3(30, 0, 0), "tail", "accent"),
			},
		}),
	},

	rabbit = {
		archetype = "chicken",
		texPrefix = "rabbit",
		bodySizePx = v3(6, 5, 10),
		hipHeightPx = 5,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(5, 4, 5),
			headOffset = v3(0, 3, -7),
			headPivot = v3(0, 2, -5),
			legSize = v3(2, 7, 2),
			backLegSize = v3(2, 4, 5),
			legX = 3,
			legFrontZ = -3.5,
			legBackZ = 3,
			legTopY = -1.5,
			backLegTopY = -3,
			legBoxKeys = { fl = "leg_fl", fr = "leg_fr", bl = "leg_bl", br = "leg_br" },
			extras = {
				partDef("EarL", "ear_l", v3(2, 5, 1), v3(1.5, 7, -6), v3(0, 2, -5), nil, "head", "head"),
				partDef("EarR", "ear_r", v3(2, 5, 1), v3(-1.5, 7, -6), v3(0, 2, -5), nil, "head", "head"),
				partDef("FootL", "foot_l", v3(2, 1, 7), v3(3, -6.5, 2), nil, nil, "legB", "body"),
				partDef("FootR", "foot_r", v3(2, 1, 7), v3(-3, -6.5, 2), nil, nil, "legA", "body"),
				partDef("Tail", "tail", v3(3, 3, 2), v3(0, 1, 6), nil, nil, "tail", "accent"),
			},
		}),
	},

	axolotl = {
		archetype = "pig",
		texPrefix = "axolotl",
		bodySizePx = v3(8, 4, 10),
		hipHeightPx = 3,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(8, 5, 5), v3(0, 0.5, -7.5), v3(0, 0, -5), nil, "head", "head"),
			partDef("GillTop", "gill_top", v3(8, 3, 0.3), v3(0, 4.5, -6), v3(0, 0, -5), nil, "head", "accent", nil, 1),
			partDef("GillL", "gill_l", v3(3, 7, 0.3), v3(5.5, 0.5, -6), v3(0, 0, -5), nil, "head", "accent", nil, 1),
			partDef("GillR", "gill_r", v3(3, 7, 0.3), v3(-5.5, 0.5, -6), v3(0, 0, -5), nil, "head", "accent", nil, 1),
			partDef("LegFL", "leg_flat", v3(3, 5, 0.3), v3(4, -2.5, -3), nil, nil, "legA", "body", nil, 1),
			partDef("LegFR", "leg_flat", v3(3, 5, 0.3), v3(-4, -2.5, -3), nil, nil, "legB", "body", nil, 1),
			partDef("LegBL", "leg_flat", v3(3, 5, 0.3), v3(4, -2.5, 3), nil, nil, "legB", "body", nil, 1),
			partDef("LegBR", "leg_flat", v3(3, 5, 0.3), v3(-4, -2.5, 3), nil, nil, "legA", "body", nil, 1),
			partDef("Tail", "tail_fin", v3(0.3, 5, 12), v3(0, 0.5, 11), v3(0, 0, 5), nil, "tail", "accent", nil, 1),
		},
	},

	frog = {
		archetype = "chicken",
		texPrefix = "frog",
		bodySizePx = v3(7, 3, 9),
		hipHeightPx = 3,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(7, 3, 9), v3(0, 2, -1), v3(0, 1, 0), nil, "head", "head"),
			partDef("EyeL", "eye_l", v3(3, 2, 3), v3(2, 4, -4), v3(0, 1, 0), nil, "head", "accent"),
			partDef("EyeR", "eye_r", v3(3, 2, 3), v3(-2, 4, -4), v3(0, 1, 0), nil, "head", "accent"),
			partDef("ArmL", "arm_l", v3(2, 3, 3), v3(4.5, -1, -3), nil, nil, "legA", "body"),
			partDef("ArmR", "arm_r", v3(2, 3, 3), v3(-4.5, -1, -3), nil, nil, "legB", "body"),
			partDef("LegL", "leg_l", v3(3, 3, 4), v3(4, -1.5, 2.5), nil, nil, "legB", "body"),
			partDef("LegR", "leg_r", v3(3, 3, 4), v3(-4, -1.5, 2.5), nil, nil, "legA", "body"),
			partDef("FootL", "foot_l", v3(8, 0.3, 8), v3(4, -3, 2.5), nil, nil, nil, "accent", nil, 1),
			partDef("FootR", "foot_r", v3(8, 0.3, 8), v3(-4, -3, 2.5), nil, nil, nil, "accent", nil, 1),
		},
	},

	turtle = {
		archetype = "pig",
		texPrefix = "turtle",
		bodySizePx = v3(19, 6, 20),
		hipHeightPx = 2,
		scale = 1,
		bodyBoxKey = "body",
		parts = makeQuadrupedParts({
			headSize = v3(6, 5, 6),
			headOffset = v3(0, -1, -13),
			headPivot = v3(0, -1, -10),
			legSize = v3(13, 1, 5),
			backLegSize = v3(4, 1, 10),
			legX = 11.5,
			backLegX = 3.5,
			legFrontZ = -5,
			legBackZ = 14,
			legTopY = -3,
			legBoxKeys = { fl = "leg_fl", fr = "leg_fr", bl = "leg_bl", br = "leg_br" },
			extras = {
				partDef("Belly", "belly", v3(11, 3, 18), v3(0, -2.5, 0), nil, nil, nil, "body"),
			},
		}),
	},

	bat = {
		archetype = "chicken",
		texPrefix = "bat",
		bodySizePx = v3(3, 5, 2),
		hipHeightPx = 6,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(4, 3, 2), v3(0, 4, 0), v3(0, 2.5, 0), nil, "head", "head"),
			partDef("EarL", "ear_l", v3(3, 5, 0.3), v3(2, 6, 0), v3(0, 2.5, 0), nil, "head", "head", nil, 1),
			partDef("EarR", "ear_r", v3(3, 5, 0.3), v3(-2, 6, 0), v3(0, 2.5, 0), nil, "head", "head", nil, 1),
			partDef("WingL", "wing_l", v3(2, 7, 0.3), v3(2.5, 1, 0), v3(1.5, 1, 0), nil, "wingL", "body", nil, 1),
			partDef("WingR", "wing_r", v3(2, 7, 0.3), v3(-2.5, 1, 0), v3(-1.5, 1, 0), nil, "wingR", "body", nil, 1),
			partDef("WingTipL", "wing_tip_l", v3(6, 8, 0.3), v3(6.5, 1, 0), v3(1.5, 1, 0), nil, "wingL", "body", nil, 1),
			partDef("WingTipR", "wing_tip_r", v3(6, 8, 0.3), v3(-6.5, 1, 0), v3(-1.5, 1, 0), nil, "wingR", "body", nil, 1),
			partDef("Feet", "feet", v3(3, 2, 0.3), v3(0, -3.5, 0), nil, nil, nil, "accent", nil, 1),
		},
	},

	bee = {
		archetype = "chicken",
		texPrefix = "bee",
		bodySizePx = v3(7, 7, 10),
		hipHeightPx = 6,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("WingL", "wing_l", v3(9, 0.3, 6), v3(5.5, 4, 0), v3(1.5, 3.8, -1), nil, "wingL", "accent", nil, 1),
			partDef("WingR", "wing_r", v3(9, 0.3, 6), v3(-5.5, 4, 0), v3(-1.5, 3.8, -1), nil, "wingR", "accent", nil, 1),
			partDef("Stinger", "stinger", v3(0.3, 1, 2), v3(0, 0, 6), nil, nil, nil, "accent", nil, 1),
			partDef("LegsF", "leg_flat", v3(7, 2, 0.3), v3(0, -4.5, -2), nil, nil, nil, "body", nil, 1),
			partDef("LegsB", "leg_flat", v3(7, 2, 0.3), v3(0, -4.5, 2), nil, nil, nil, "body", nil, 1),
		},
	},

	parrot = {
		archetype = "chicken",
		texPrefix = "parrot",
		bodySizePx = v3(3, 6, 3),
		hipHeightPx = 2,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(2, 3, 2), v3(0, 4.5, 0), v3(0, 3, 0), nil, "head", "head"),
			partDef("Crest", "crest", v3(2, 1, 4), v3(0, 6.2, -1), v3(0, 3, 0), nil, "head", "head"),
			partDef("Beak", "beak", v3(1, 2, 1), v3(0, 4, -1.5), v3(0, 3, 0), nil, "head", "accent"),
			partDef("Feather", "feather", v3(0.3, 5, 4), v3(0, 7.5, 0), v3(0, 3, 0), nil, "head", "accent", nil, 1),
			partDef("WingL", "wing", v3(1, 5, 3), v3(2, 0.5, 0), v3(2, 3, 0), nil, "wingL", "body"),
			partDef("WingR", "wing", v3(1, 5, 3), v3(-2, 0.5, 0), v3(-2, 3, 0), nil, "wingR", "body"),
			partDef("Tail", "tail", v3(3, 4, 1), v3(0, -2, 2), nil, v3(20, 0, 0), "tail", "accent"),
			partDef("LegL", "leg", v3(1, 2, 1), v3(1, -4, 0), v3(1, -3, 0), nil, "legA", "accent"),
			partDef("LegR", "leg", v3(1, 2, 1), v3(-1, -4, 0), v3(-1, -3, 0), nil, "legB", "accent"),
		},
	},

	phantom = {
		archetype = "chicken",
		texPrefix = "phantom",
		bodySizePx = v3(5, 3, 9),
		hipHeightPx = 10,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(7, 3, 5), v3(0, -1, -7), v3(0, 0, -4), nil, "head", "head"),
			partDef("WingL", "wing_l", v3(6, 2, 9), v3(5.5, 0, 0), v3(2.5, 0, 0), nil, "wingL", "body"),
			partDef("WingTipL", "wing_tip_l", v3(13, 1, 9), v3(15, 0, 0), v3(2.5, 0, 0), nil, "wingL", "body"),
			partDef("WingR", "wing_r", v3(6, 2, 9), v3(-5.5, 0, 0), v3(-2.5, 0, 0), nil, "wingR", "body"),
			partDef("WingTipR", "wing_tip_r", v3(13, 1, 9), v3(-15, 0, 0), v3(-2.5, 0, 0), nil, "wingR", "body"),
			partDef("Tail", "tail", v3(3, 2, 6), v3(0, 0, 7.5), v3(0, 0, 4.5), nil, "tail", "body"),
			partDef("TailTip", "tail_tip", v3(1, 1, 6), v3(0, -0.5, 13.5), v3(0, 0, 4.5), nil, "tail", "accent"),
		},
	},

	blaze = {
		archetype = "biped_arms",
		texPrefix = "blaze",
		bodySizePx = v3(8, 8, 8),
		hipHeightPx = 14,
		scale = 1,
		bodyBoxKey = "head",
		parts = (function(): { PartBlueprint }
			local list: { PartBlueprint } = {}
			for i = 0, 7 do
				local ang = (i / 8) * math.pi * 2
				local rad = if i < 4 then 7 else 5
				local y = if i < 4 then -4 else -11
				table.insert(list, partDef("Rod" .. i, "rod", v3(2, 8, 2), v3(math.cos(ang) * rad, y, math.sin(ang) * rad), nil, nil, nil, "accent"))
			end
			return list
		end)(),
	},

	breeze = {
		archetype = "biped_arms",
		texPrefix = "breeze",
		bodySizePx = v3(8, 8, 8),
		hipHeightPx = 16,
		scale = 1,
		bodyBoxKey = "head",
		parts = {
			partDef("Brows", "brows", v3(10, 3, 4), v3(0, 0.5, -2.5), nil, nil, nil, "head", nil, 1),
			partDef("Rod1", "rod", v3(2, 8, 2), v3(0, -7, -4), nil, v3(22, 0, 0), "legA", "accent"),
			partDef("Rod2", "rod", v3(2, 8, 2), v3(3.5, -7, 2.5), nil, v3(-15, 0, -15), "legB", "accent"),
			partDef("Rod3", "rod", v3(2, 8, 2), v3(-3.5, -7, 2.5), nil, v3(-15, 0, 15), "armA", "accent"),
			partDef("WindTop", "wind_top", v3(18, 8, 18), v3(0, -2, 0), nil, nil, nil, "body", nil, 1),
			partDef("WindMid", "wind_mid", v3(12, 6, 12), v3(0, -9, 0), nil, nil, nil, "body", nil, 1),
			partDef("WindBot", "wind_bottom", v3(5, 7, 5), v3(0, -15, 0), nil, nil, nil, "body", nil, 1),
		},
	},

	ghast = {
		archetype = "slime",
		texPrefix = "ghast",
		bodySizePx = v3(16, 16, 16),
		hipHeightPx = 12,
		scale = 2,
		bodyBoxKey = "body",
		parts = (function(): { PartBlueprint }
			local list: { PartBlueprint } = {}
			local offsets = { { -5, -5 }, { 0, -5 }, { 5, -5 }, { -4, 0 }, { 2, 0 }, { -5, 5 }, { 0, 5 }, { 5, 5 }, { 3, -2 } }
			for i, pos in ipairs(offsets) do
				table.insert(list, partDef("Tentacle" .. i, "tentacle", v3(2, 9, 2), v3(pos[1], -12, pos[2]), v3(pos[1], -8, pos[2]), nil, if i % 2 == 0 then "legA" else "legB", "body"))
			end
			return list
		end)(),
	},

	wither = {
		archetype = "biped_arms",
		texPrefix = "wither",
		bodySizePx = v3(3, 10, 3),
		hipHeightPx = 14,
		scale = 1.2,
		bodyBoxKey = "body",
		parts = {
			partDef("Shoulders", "shoulders", v3(20, 3, 3), v3(0, 4, 0), nil, nil, nil, "body"),
			partDef("Head", "head", v3(8, 8, 8), v3(0, 10, 0), v3(0, 6, 0), nil, "head", "head"),
			partDef("HeadL", "head_side", v3(6, 6, 6), v3(9, 7.5, 0), v3(9, 5, 0), nil, "head", "head"),
			partDef("HeadR", "head_side", v3(6, 6, 6), v3(-9, 7.5, 0), v3(-9, 5, 0), nil, "head", "head"),
			partDef("Rib1", "rib", v3(11, 2, 2), v3(0, 1.5, 0), nil, nil, nil, "body"),
			partDef("Rib2", "rib", v3(11, 2, 2), v3(0, -1, 0), nil, nil, nil, "body"),
			partDef("Rib3", "rib", v3(11, 2, 2), v3(0, -3.5, 0), nil, nil, nil, "body"),
			partDef("Tail", "tail", v3(3, 6, 3), v3(0, -7, 2), v3(0, -5, 0), v3(35, 0, 0), "tail", "body"),
		},
	},

	ender_dragon = {
		archetype = "chicken",
		texPrefix = "ender_dragon",
		bodySizePx = v3(24, 24, 64),
		hipHeightPx = 28,
		scale = 0.4,
		bodyBoxKey = "body",
		parts = {
			partDef("Neck1", "neck", v3(10, 10, 10), v3(0, 2, -37), v3(0, 0, -32), nil, "head", "body"),
			partDef("Neck2", "neck", v3(10, 10, 10), v3(0, 4, -47), v3(0, 0, -32), nil, "head", "body"),
			partDef("Head", "head", v3(16, 16, 16), v3(0, 6, -60), v3(0, 0, -32), nil, "head", "head"),
			partDef("Snout", "snout", v3(12, 5, 16), v3(0, 3.5, -76), v3(0, 0, -32), nil, "head", "head"),
			partDef("Jaw", "jaw", v3(12, 4, 16), v3(0, -1, -75), v3(0, 0, -32), v3(15, 0, 0), "head", "head"),
			partDef("HornL", "horn", v3(2, 4, 6), v3(4, 15, -58), v3(0, 0, -32), nil, "head", "accent"),
			partDef("HornR", "horn", v3(2, 4, 6), v3(-4, 15, -58), v3(0, 0, -32), nil, "head", "accent"),
			partDef("Scale1", "scale", v3(2, 6, 12), v3(0, 15, -18), nil, nil, nil, "accent"),
			partDef("Scale2", "scale", v3(2, 6, 12), v3(0, 15, 2), nil, nil, nil, "accent"),
			partDef("Scale3", "scale", v3(2, 6, 12), v3(0, 15, 22), nil, nil, nil, "accent"),
			partDef("WingBoneL", "wing_bone", v3(56, 8, 8), v3(40, 8, -10), v3(12, 8, -10), nil, "wingL", "body"),
			partDef("WingSkinL", "wing_skin", v3(56, 0.3, 56), v3(40, 8, 18), v3(12, 8, -10), nil, "wingL", "accent", nil, 1),
			partDef("WingTipBoneL", "wing_tip_bone", v3(56, 4, 4), v3(96, 8, -10), v3(12, 8, -10), nil, "wingL", "body"),
			partDef("WingTipSkinL", "wing_tip_skin", v3(56, 0.3, 56), v3(96, 8, 18), v3(12, 8, -10), nil, "wingL", "accent", nil, 1),
			partDef("WingBoneR", "wing_bone", v3(56, 8, 8), v3(-40, 8, -10), v3(-12, 8, -10), nil, "wingR", "body"),
			partDef("WingSkinR", "wing_skin", v3(56, 0.3, 56), v3(-40, 8, 18), v3(-12, 8, -10), nil, "wingR", "accent", nil, 1),
			partDef("WingTipBoneR", "wing_tip_bone", v3(56, 4, 4), v3(-96, 8, -10), v3(-12, 8, -10), nil, "wingR", "body"),
			partDef("WingTipSkinR", "wing_tip_skin", v3(56, 0.3, 56), v3(-96, 8, 18), v3(-12, 8, -10), nil, "wingR", "accent", nil, 1),
			partDef("LegFL", "leg_front", v3(8, 24, 8), v3(12, -16, -12), v3(12, -4, -12), v3(25, 0, 0), "legA", "body"),
			partDef("LegFR", "leg_front", v3(8, 24, 8), v3(-12, -16, -12), v3(-12, -4, -12), v3(25, 0, 0), "legB", "body"),
			partDef("LegBL", "leg_back", v3(16, 32, 16), v3(16, -18, 24), v3(16, -4, 24), v3(25, 0, 0), "legB", "body"),
			partDef("LegBR", "leg_back", v3(16, 32, 16), v3(-16, -18, 24), v3(-16, -4, 24), v3(25, 0, 0), "legA", "body"),
			partDef("Tail1", "neck", v3(10, 10, 10), v3(0, 0, 38), v3(0, 0, 32), nil, "tail", "body"),
			partDef("Tail2", "neck", v3(10, 10, 10), v3(0, 0, 49), v3(0, 0, 32), nil, "tail", "body"),
		},
	},

	guardian = {
		archetype = "slime",
		texPrefix = "guardian",
		bodySizePx = v3(12, 12, 16),
		hipHeightPx = 8,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Eye", "eye", v3(2, 2, 1), v3(0, 0, -8.3), nil, nil, nil, "accent"),
			partDef("SpikeT", "spike", v3(2, 9, 2), v3(0, 8, -3), nil, v3(-45, 0, 0), nil, "accent"),
			partDef("SpikeB", "spike", v3(2, 9, 2), v3(0, -8, -3), nil, v3(45, 0, 0), nil, "accent"),
			partDef("SpikeL", "spike", v3(2, 9, 2), v3(8, 0, -3), nil, v3(0, 0, -45), nil, "accent"),
			partDef("SpikeR", "spike", v3(2, 9, 2), v3(-8, 0, -3), nil, v3(0, 0, 45), nil, "accent"),
			partDef("Tail", "tail", v3(4, 4, 8), v3(0, 0, 12), v3(0, 0, 8), nil, "tail", "body"),
			partDef("TailFin", "tail_fin", v3(1, 9, 9), v3(0, 0, 18), v3(0, 0, 8), nil, "tail", "accent", nil, 1),
		},
	},

	squid = {
		archetype = "slime",
		texPrefix = "squid",
		bodySizePx = v3(12, 16, 12),
		hipHeightPx = 14,
		scale = 1,
		bodyBoxKey = "body",
		parts = (function(): { PartBlueprint }
			local list: { PartBlueprint } = {}
			for i = 0, 7 do
				local ang = (i / 8) * math.pi * 2
				table.insert(list, partDef("Tentacle" .. i, "tentacle", v3(2, 18, 2), v3(math.cos(ang) * 4.5, -16, math.sin(ang) * 4.5), v3(math.cos(ang) * 4.5, -8, math.sin(ang) * 4.5), nil, if i % 2 == 0 then "legA" else "legB", "body"))
			end
			return list
		end)(),
	},

	shulker = {
		archetype = "slime",
		texPrefix = "shulker",
		bodySizePx = v3(16, 8, 16),
		hipHeightPx = 0,
		scale = 1,
		bodyBoxKey = "base",
		parts = {
			partDef("Lid", "lid", v3(16, 12, 16), v3(0, 4, 0), nil, nil, nil, "body"),
			partDef("Head", "head", v3(6, 6, 6), v3(0, 4, 0), nil, nil, "head", "head"),
		},
	},

	strider = {
		archetype = "biped_arms",
		texPrefix = "strider",
		bodySizePx = v3(16, 14, 16),
		hipHeightPx = 16,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("LegL", "leg_l", v3(4, 16, 4), v3(4, -15, 0), v3(4, -7, 0), nil, "legA", "body"),
			partDef("LegR", "leg_r", v3(4, 16, 4), v3(-4, -15, 0), v3(-4, -7, 0), nil, "legB", "body"),
			partDef("BristleL", "bristle_l", v3(12, 0.3, 16), v3(12, 5, 0), nil, v3(0, 0, -50), nil, "accent", nil, 1),
			partDef("BristleR", "bristle_r", v3(12, 0.3, 16), v3(-12, 5, 0), nil, v3(0, 0, 50), nil, "accent", nil, 1),
		},
	},

	endermite = {
		archetype = "pig",
		texPrefix = "endermite",
		bodySizePx = v3(6, 4, 5),
		hipHeightPx = 1,
		scale = 1,
		bodyBoxKey = "seg1",
		parts = {
			partDef("Seg0", "seg0", v3(4, 3, 2), v3(0, -0.5, -3.5), v3(0, 0, -2.5), nil, "head", "head"),
			partDef("Seg2", "seg2", v3(3, 3, 1), v3(0, -0.5, 3), nil, nil, "tail", "body"),
			partDef("Seg3", "seg3", v3(1, 2, 1), v3(0, -1, 4), nil, nil, "tail", "accent"),
		},
	},

	silverfish = {
		archetype = "pig",
		texPrefix = "silverfish",
		bodySizePx = v3(6, 4, 3),
		hipHeightPx = 1,
		scale = 1,
		bodyBoxKey = "seg2",
		parts = {
			partDef("Seg0", "seg0", v3(3, 2, 2), v3(0, -1, -4.5), nil, nil, "head", "head"),
			partDef("Seg1", "seg1", v3(4, 3, 2), v3(0, -0.5, -2.5), nil, nil, "head", "body"),
			partDef("Seg3", "seg3", v3(3, 3, 3), v3(0, -0.5, 3), nil, nil, "tail", "body"),
			partDef("Seg4", "seg4", v3(2, 2, 3), v3(0, -1, 6), nil, nil, "tail", "body"),
			partDef("Seg5", "seg5", v3(2, 1, 2), v3(0, -1.5, 8.5), nil, nil, "tail", "accent"),
			partDef("Seg6", "seg6", v3(1, 1, 2), v3(0, -1.5, 10.5), nil, nil, "tail", "accent"),
			partDef("Frill", "frill", v3(10, 8, 3), v3(0, 1, 0), nil, nil, nil, "accent", nil, 1),
		},
	},

	cod = {
		archetype = "chicken",
		texPrefix = "cod",
		bodySizePx = v3(2, 4, 7),
		hipHeightPx = 2,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(2, 4, 3), v3(0, 0, -5), v3(0, 0, -3.5), nil, "head", "head"),
			partDef("Nose", "nose", v3(2, 3, 1), v3(0, 0.5, -7), v3(0, 0, -3.5), nil, "head", "head"),
			partDef("TopFin", "top_fin", v3(0.3, 1, 6), v3(0, 2.5, 0), nil, nil, nil, "accent", nil, 1),
			partDef("TailFin", "tail_fin", v3(0.3, 4, 4), v3(0, 0, 5.5), v3(0, 0, 3.5), nil, "tail", "accent", nil, 1),
			partDef("FinL", "fin_l", v3(2, 0.3, 2), v3(2, -1, -1), nil, v3(0, 0, 35), "wingL", "accent", nil, 1),
			partDef("FinR", "fin_r", v3(2, 0.3, 2), v3(-2, -1, -1), nil, v3(0, 0, -35), "wingR", "accent", nil, 1),
		},
	},

	salmon = {
		archetype = "chicken",
		texPrefix = "salmon",
		bodySizePx = v3(3, 5, 8),
		hipHeightPx = 3,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(2, 4, 3), v3(0, 0, -5.5), v3(0, 0, -4), nil, "head", "head"),
			partDef("BodyBack", "body_back", v3(3, 5, 8), v3(0, 0, 8), v3(0, 0, 4), nil, "tail", "body"),
			partDef("TopFin", "top_fin", v3(0.3, 2, 4), v3(0, 3.5, 3), nil, nil, nil, "accent", nil, 1),
			partDef("TailFin", "tail_fin", v3(0.3, 5, 6), v3(0, 0, 15), v3(0, 0, 4), nil, "tail", "accent", nil, 1),
			partDef("FinL", "fin_l", v3(2, 0.3, 2), v3(2.5, -1.5, -2), nil, v3(0, 0, 35), "wingL", "accent", nil, 1),
			partDef("FinR", "fin_r", v3(2, 0.3, 2), v3(-2.5, -1.5, -2), nil, v3(0, 0, -35), "wingR", "accent", nil, 1),
		},
	},

	tropical_fish = {
		archetype = "chicken",
		texPrefix = "tropical_fish",
		bodySizePx = v3(2, 3, 6),
		hipHeightPx = 2,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("TopFin", "top_fin", v3(0.3, 3, 6), v3(0, 3, 0), nil, nil, nil, "accent", nil, 1),
			partDef("TailFin", "tail_fin", v3(0.3, 3, 6), v3(0, 0, 6), v3(0, 0, 3), nil, "tail", "accent", nil, 1),
			partDef("FinL", "fin_l", v3(2, 2, 0.3), v3(2, -0.5, 0), v3(1, -0.5, 0), v3(0, 35, 0), "wingL", "accent", nil, 1),
			partDef("FinR", "fin_r", v3(2, 2, 0.3), v3(-2, -0.5, 0), v3(-1, -0.5, 0), v3(0, -35, 0), "wingR", "accent", nil, 1),
		},
	},

	pufferfish = {
		archetype = "slime",
		texPrefix = "pufferfish",
		bodySizePx = v3(8, 8, 8),
		hipHeightPx = 3,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("FinL", "fin_l", v3(2, 1, 2), v3(5, 1, -2), v3(4, 1, -2), nil, "wingL", "accent"),
			partDef("FinR", "fin_r", v3(2, 1, 2), v3(-5, 1, -2), v3(-4, 1, -2), nil, "wingR", "accent"),
			partDef("SpikesTop", "spikes", v3(8, 1, 1), v3(0, 4.5, 0), nil, nil, nil, "accent", nil, 1),
		},
	},

	tadpole = {
		archetype = "chicken",
		texPrefix = "tadpole",
		bodySizePx = v3(3, 2, 3),
		hipHeightPx = 2,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("TailFin", "tail_fin", v3(0.3, 2, 7), v3(0, 0, 5), v3(0, 0, 1.5), nil, "tail", "accent", nil, 1),
		},
	},

	dolphin = {
		archetype = "cow",
		texPrefix = "dolphin",
		bodySizePx = v3(8, 7, 13),
		hipHeightPx = 4,
		scale = 1,
		bodyBoxKey = "body",
		parts = {
			partDef("Head", "head", v3(8, 7, 6), v3(0, 0, -9.5), v3(0, 0, -6.5), nil, "head", "head"),
			partDef("Snout", "nose", v3(2, 2, 4), v3(0, -1.5, -14.5), v3(0, 0, -6.5), nil, "head", "head"),
			partDef("TopFin", "top_fin", v3(1, 4, 5), v3(0, 5, 2), nil, v3(-25, 0, 0), nil, "accent"),
			partDef("FinL", "fin_l", v3(1, 4, 7), v3(5, -2, -2), nil, v3(45, 0, -70), "wingL", "body"),
			partDef("FinR", "fin_r", v3(1, 4, 7), v3(-5, -2, -2), nil, v3(45, 0, 70), "wingR", "body"),
			partDef("Tail", "tail", v3(4, 5, 11), v3(0, 0, 12), v3(0, 0, 6.5), nil, "tail", "body"),
			partDef("TailFin", "tail_fin", v3(10, 1, 6), v3(0, 0, 19), v3(0, 0, 6.5), nil, "tail", "accent"),
		},
	},
}

-- Llama neck uses `neck` boxKey (distinct from `head`).
ARCHETYPES.llama.parts[1] = partDef("Neck", "neck", v3(8, 18, 6), v3(0, 10, -10), v3(0, 3, -8), nil, "head", "head")

local KIND_MAP: { [string]: { base: string, texPrefix: string?, scale: number? } } = {
	Allay = { base = "allay", texPrefix = "allay" },
	Armadillo = { base = "armadillo", texPrefix = "armadillo" },
	Axolotl = { base = "axolotl", texPrefix = "axolotl" },
	Bat = { base = "bat", texPrefix = "bat" },
	Bee = { base = "bee", texPrefix = "bee" },
	Blaze = { base = "blaze", texPrefix = "blaze" },
	Bogged = { base = "skeleton", texPrefix = "bogged" },
	Breeze = { base = "breeze", texPrefix = "breeze" },
	Camel = { base = "camel", texPrefix = "camel" },
	Cat = { base = "cat", texPrefix = "cat" },
	CaveSpider = { base = "cave_spider", texPrefix = "cave_spider" },
	Chicken = { base = "chicken", texPrefix = "chicken" },
	Cod = { base = "cod", texPrefix = "cod" },
	Cow = { base = "cow", texPrefix = "cow" },
	Creeper = { base = "creeper", texPrefix = "creeper" },
	Dolphin = { base = "dolphin", texPrefix = "dolphin" },
	Donkey = { base = "donkey", texPrefix = "donkey" },
	Drowned = { base = "zombie", texPrefix = "drowned" },
	ElderGuardian = { base = "guardian", texPrefix = "elder_guardian", scale = 2.0 },
	EnderDragon = { base = "ender_dragon", texPrefix = "ender_dragon", scale = 0.4 },
	Enderman = { base = "enderman", texPrefix = "enderman" },
	Endermite = { base = "endermite", texPrefix = "endermite" },
	Evoker = { base = "illager", texPrefix = "evoker" },
	Fox = { base = "fox", texPrefix = "fox" },
	Frog = { base = "frog", texPrefix = "frog" },
	Ghast = { base = "ghast", texPrefix = "ghast", scale = 2.0 },
	GlowSquid = { base = "squid", texPrefix = "glow_squid" },
	Goat = { base = "goat", texPrefix = "goat" },
	Guardian = { base = "guardian", texPrefix = "guardian" },
	Hoglin = { base = "hoglin", texPrefix = "hoglin" },
	Horse = { base = "horse", texPrefix = "horse" },
	Husk = { base = "zombie", texPrefix = "husk" },
	IronGolem = { base = "iron_golem", texPrefix = "iron_golem" },
	Llama = { base = "llama", texPrefix = "llama" },
	MagmaCube = { base = "slime", texPrefix = "magma_cube", scale = 1.8 },
	Mooshroom = { base = "cow", texPrefix = "mooshroom" },
	Mule = { base = "donkey", texPrefix = "mule" },
	Ocelot = { base = "cat", texPrefix = "ocelot" },
	Panda = { base = "panda", texPrefix = "panda" },
	Parrot = { base = "parrot", texPrefix = "parrot" },
	Phantom = { base = "phantom", texPrefix = "phantom" },
	Pig = { base = "pig", texPrefix = "pig" },
	Piglin = { base = "piglin", texPrefix = "piglin" },
	PiglinBrute = { base = "piglin", texPrefix = "piglin_brute", scale = 1.08 },
	Pillager = { base = "illager", texPrefix = "pillager" },
	PolarBear = { base = "polar_bear", texPrefix = "polar_bear" },
	Pufferfish = { base = "pufferfish", texPrefix = "pufferfish" },
	Rabbit = { base = "rabbit", texPrefix = "rabbit" },
	Ravager = { base = "ravager", texPrefix = "ravager", scale = 0.7 },
	Salmon = { base = "salmon", texPrefix = "salmon" },
	Sheep = { base = "sheep", texPrefix = "sheep" },
	Shulker = { base = "shulker", texPrefix = "shulker" },
	Silverfish = { base = "silverfish", texPrefix = "silverfish" },
	Skeleton = { base = "skeleton", texPrefix = "skeleton" },
	SkeletonHorse = { base = "horse", texPrefix = "skeleton_horse" },
	Slime = { base = "slime", texPrefix = "slime", scale = 1.8 },
	Sniffer = { base = "sniffer", texPrefix = "sniffer", scale = 0.85 },
	SnowGolem = { base = "snow_golem", texPrefix = "snow_golem" },
	Spider = { base = "spider", texPrefix = "spider" },
	Squid = { base = "squid", texPrefix = "squid" },
	Stray = { base = "skeleton", texPrefix = "stray" },
	Strider = { base = "strider", texPrefix = "strider" },
	Tadpole = { base = "tadpole", texPrefix = "tadpole" },
	TraderLlama = { base = "llama", texPrefix = "trader_llama" },
	TropicalFish = { base = "tropical_fish", texPrefix = "tropical_fish" },
	Turtle = { base = "turtle", texPrefix = "turtle" },
	Vex = { base = "vex", texPrefix = "vex" },
	Villager = { base = "villager", texPrefix = "villager" },
	Vindicator = { base = "illager", texPrefix = "vindicator" },
	WanderingTrader = { base = "villager", texPrefix = "wandering_trader" },
	Warden = { base = "warden", texPrefix = "warden", scale = 1.05 },
	Witch = { base = "villager", texPrefix = "witch" },
	Wither = { base = "wither", texPrefix = "wither", scale = 1.2 },
	WitherSkeleton = { base = "skeleton", texPrefix = "wither_skeleton", scale = 1.2 },
	Wolf = { base = "wolf", texPrefix = "wolf" },
	Zoglin = { base = "hoglin", texPrefix = "zoglin" },
	Zombie = { base = "zombie", texPrefix = "zombie" },
	ZombieHorse = { base = "horse", texPrefix = "zombie_horse" },
	ZombieVillager = { base = "zombie_villager", texPrefix = "zombie_villager" },
	ZombifiedPiglin = { base = "piglin", texPrefix = "zombified_piglin" },
}

local FALLBACK_SHAPE: { [string]: string } = {
	pig = "pig",
	cow = "cow",
	zombie = "zombie",
	creeper = "creeper",
	quadruped = "sheep",
	biped = "biped_arms",
	cube = "slime",
	small = "chicken",
}

function MobModels.normalizeKind(kindOrBase: string): string
	local clean = string.gsub(kindOrBase, "_spawn_egg$", "")
	local parts: { string } = {}
	for word in string.gmatch(clean, "[^_]+") do
		table.insert(parts, string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2))
	end
	return table.concat(parts, "")
end

function MobModels.getBlueprint(kind: string, shape: string): MobBlueprint
	local mapping = KIND_MAP[kind] or KIND_MAP[MobModels.normalizeKind(kind)]
	local baseKey = if mapping then mapping.base else (FALLBACK_SHAPE[shape] or "biped_arms")
	local base = ARCHETYPES[baseKey] or ARCHETYPES.biped_arms
	if not mapping then
		return {
			archetype = base.archetype,
			texPrefix = "",
			bodySizePx = base.bodySizePx,
			hipHeightPx = base.hipHeightPx,
			scale = base.scale,
			bodyBoxKey = base.bodyBoxKey,
			bodyTransparency = base.bodyTransparency,
			parts = base.parts,
		}
	end
	return {
		archetype = base.archetype,
		texPrefix = mapping.texPrefix or base.texPrefix,
		bodySizePx = base.bodySizePx,
		hipHeightPx = base.hipHeightPx,
		scale = mapping.scale or base.scale,
		bodyBoxKey = base.bodyBoxKey,
		bodyTransparency = base.bodyTransparency,
		parts = base.parts,
	}
end

MobModels.ByKind = KIND_MAP

return MobModels
