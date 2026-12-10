--!strict
-- Block registry mapped from net.minecraft.world.level.block.Blocks (1.21.1).
local GeneratedBlockCatalog = require(script.Parent.Parent.data.generated.GeneratedBlockCatalog)
local TexPackBlockShapes = require(script.Parent.Parent.data.generated.TexPackBlockShapes)

export type ToolKind = "pickaxe" | "axe" | "shovel" | "hoe" | "sword" | "shears" | "none"

export type BlockDef = {
	id: number,
	name: string,
	displayName: string,
	hardness: number, -- -1 = unbreakable
	solid: boolean,
	transparent: boolean,
	fluid: boolean?,
	gravity: boolean?,
	light: number?,
	toolType: ToolKind,
	minTier: number, -- 0 = hand ok, 1 wood, 2 stone, 3 iron, 4 diamond
	requiresTool: boolean,
	dropItemId: number?,
	dropCount: number?,
	xpMin: number?,
	xpMax: number?,
	interact: (
		"crafting" | "furnace" | "smoker" | "blast_furnace"
		| "chest" | "barrel" | "ender_chest" | "shulker_box"
		| "bed" | "beacon"
		| "anvil" | "enchanting" | "brewing" | "smithing"
		| "stonecutter" | "grindstone" | "loom" | "cartography"
		| "lectern" | "jukebox" | "composter" | "cauldron"
		| "campfire" | "respawn_anchor" | "vault" | "bell"
	)?,
	color: Color3,
	topColor: Color3?,
	material: Enum.Material,
}

local rgb = Color3.fromRGB
local M = Enum.Material

local defs: { [number]: BlockDef } = {
	[0] = {
		id = 0, name = "air", displayName = "Air", hardness = 0, solid = false, transparent = true,
		toolType = "none", minTier = 0, requiresTool = false, color = rgb(0, 0, 0), material = M.Air,
	},
	[1] = {
		id = 1, name = "stone", displayName = "Stone", hardness = 1.5, solid = true, transparent = false,
		toolType = "pickaxe", minTier = 1, requiresTool = true, dropItemId = 5,
		color = rgb(125, 125, 125), material = M.Slate,
	},
	[2] = {
		id = 2, name = "grass_block", displayName = "Grass Block", hardness = 0.6, solid = true, transparent = false,
		toolType = "shovel", minTier = 0, requiresTool = false, dropItemId = 3,
		color = rgb(134, 96, 67), topColor = rgb(93, 152, 66), material = M.Grass,
	},
	[3] = {
		id = 3, name = "dirt", displayName = "Dirt", hardness = 0.5, solid = true, transparent = false,
		toolType = "shovel", minTier = 0, requiresTool = false, dropItemId = 3,
		color = rgb(134, 96, 67), material = M.Ground,
	},
	[4] = {
		id = 4, name = "oak_planks", displayName = "Oak Planks", hardness = 2.0, solid = true, transparent = false,
		toolType = "axe", minTier = 0, requiresTool = false, dropItemId = 4,
		color = rgb(162, 130, 78), material = M.WoodPlanks,
	},
	[5] = {
		id = 5, name = "cobblestone", displayName = "Cobblestone", hardness = 2.0, solid = true, transparent = false,
		toolType = "pickaxe", minTier = 1, requiresTool = true, dropItemId = 5,
		color = rgb(110, 110, 110), material = M.Cobblestone,
	},
	[6] = {
		id = 6, name = "oak_log", displayName = "Oak Log", hardness = 2.0, solid = true, transparent = false,
		toolType = "axe", minTier = 0, requiresTool = false, dropItemId = 6,
		color = rgb(104, 83, 50), topColor = rgb(156, 127, 79), material = M.Wood,
	},
	[7] = {
		id = 7, name = "oak_leaves", displayName = "Oak Leaves", hardness = 0.2, solid = true, transparent = true,
		toolType = "hoe", minTier = 0, requiresTool = false, dropItemId = 7,
		color = rgb(62, 128, 42), material = M.LeafyGrass,
	},
	[8] = {
		id = 8, name = "sand", displayName = "Sand", hardness = 0.5, solid = true, transparent = false, gravity = true,
		toolType = "shovel", minTier = 0, requiresTool = false, dropItemId = 8,
		color = rgb(219, 207, 163), material = M.Sand,
	},
	[9] = {
		id = 9, name = "gravel", displayName = "Gravel", hardness = 0.6, solid = true, transparent = false, gravity = true,
		toolType = "shovel", minTier = 0, requiresTool = false, dropItemId = 9,
		color = rgb(136, 126, 126), material = M.Pebble,
	},
	[10] = {
		id = 10, name = "bedrock", displayName = "Bedrock", hardness = -1, solid = true, transparent = false,
		toolType = "none", minTier = 99, requiresTool = true,
		color = rgb(52, 52, 52), material = M.Basalt,
	},
	[11] = {
		id = 11, name = "coal_ore", displayName = "Coal Ore", hardness = 3.0, solid = true, transparent = false,
		toolType = "pickaxe", minTier = 1, requiresTool = true, dropItemId = 202, xpMin = 0, xpMax = 2,
		color = rgb(70, 70, 70), material = M.Slate,
	},
	[12] = {
		id = 12, name = "iron_ore", displayName = "Iron Ore", hardness = 3.0, solid = true, transparent = false,
		toolType = "pickaxe", minTier = 2, requiresTool = true, dropItemId = 205,
		color = rgb(168, 134, 112), material = M.Slate,
	},
	[13] = {
		id = 13, name = "diamond_ore", displayName = "Diamond Ore", hardness = 3.0, solid = true, transparent = false,
		toolType = "pickaxe", minTier = 3, requiresTool = true, dropItemId = 204, xpMin = 3, xpMax = 7,
		color = rgb(74, 207, 212), material = M.Slate,
	},
	[14] = {
		id = 14, name = "glass", displayName = "Glass", hardness = 0.3, solid = true, transparent = true,
		toolType = "none", minTier = 0, requiresTool = false,
		color = rgb(200, 235, 245), material = M.Glass,
	},
	[15] = {
		id = 15, name = "crafting_table", displayName = "Crafting Table", hardness = 2.5, solid = true, transparent = false,
		toolType = "axe", minTier = 0, requiresTool = false, dropItemId = 15, interact = "crafting",
		color = rgb(146, 98, 56), topColor = rgb(176, 126, 76), material = M.WoodPlanks,
	},
	[16] = {
		id = 16, name = "furnace", displayName = "Furnace", hardness = 3.5, solid = true, transparent = false,
		toolType = "pickaxe", minTier = 1, requiresTool = true, dropItemId = 16, interact = "furnace",
		color = rgb(95, 95, 95), material = M.Cobblestone,
	},
	[17] = {
		id = 17, name = "torch", displayName = "Torch", hardness = 0, solid = false, transparent = true, light = 14,
		toolType = "none", minTier = 0, requiresTool = false, dropItemId = 17,
		color = rgb(255, 200, 70), material = M.Neon,
	},
	[18] = {
		id = 18, name = "water", displayName = "Water", hardness = -1, solid = false, transparent = true, fluid = true,
		toolType = "none", minTier = 99, requiresTool = true,
		color = rgb(52, 118, 224), material = M.Glass,
	},
	[19] = {
		id = 19, name = "sandstone", displayName = "Sandstone", hardness = 0.8, solid = true, transparent = false,
		toolType = "pickaxe", minTier = 1, requiresTool = true, dropItemId = 19,
		color = rgb(216, 202, 152), material = M.Sandstone,
	},
}

local BlockData = {
	AIR = 0, STONE = 1, GRASS_BLOCK = 2, DIRT = 3, OAK_PLANKS = 4,
	COBBLESTONE = 5, OAK_LOG = 6, OAK_LEAVES = 7, SAND = 8, GRAVEL = 9,
	BEDROCK = 10, COAL_ORE = 11, IRON_ORE = 12, DIAMOND_ORE = 13,
	GLASS = 14, CRAFTING_TABLE = 15, FURNACE = 16, TORCH = 17, WATER = 18,
	SANDSTONE = 19, LAVA = 1025, TNT = 1150, OBSIDIAN = 1154, FIRE = 1156, SOUL_FIRE = 1157,
	SPAWNER = 1158, CHEST = 1160, NETHERRACK = 1235, SOUL_SAND = 1236, SOUL_SOIL = 1237,
	NETHER_PORTAL = 1243, END_PORTAL = 1315, END_PORTAL_FRAME = 1316, BEACON = 1332, MAGMA_BLOCK = 1587,
	CAMPFIRE = 1766, SOUL_CAMPFIRE = 1767,
	ById = (function()
		GeneratedBlockCatalog.populate(defs)
		if defs[1158] then
			-- SpawnerBlock.java: no item loot drop, drops 15 + rand(15) + rand(15) XP when harvested.
			defs[1158].dropItemId = nil
			defs[1158].xpMin = 15
			defs[1158].xpMax = 43
		end
		if defs[1160] then
			defs[1160].interact = "chest"
		end
		if defs[1332] then
			defs[1332].interact = "beacon"
		end
		local interactMap: { [number]: string } = {
			[1233] = "jukebox",
			[1309] = "enchanting",
			[1310] = "brewing",
			[1311] = "cauldron",
			[1312] = "cauldron",
			[1313] = "cauldron",
			[1314] = "cauldron",
			[1324] = "ender_chest",
			[1388] = "anvil",
			[1389] = "anvil",
			[1390] = "anvil",
			[1753] = "loom",
			[1754] = "barrel",
			[1755] = "smoker",
			[1756] = "blast_furnace",
			[1757] = "cartography",
			[1759] = "grindstone",
			[1760] = "lectern",
			[1761] = "smithing",
			[1762] = "stonecutter",
			[1763] = "bell",
			[1766] = "campfire",
			[1767] = "campfire",
			[1814] = "composter",
			[1823] = "respawn_anchor",
			[2038] = "vault",
		}
		for idKey, kind in interactMap do
			if defs[idKey] then
				defs[idKey].interact = kind :: any
			end
		end
		for shId = 1593, 1609 do
			if defs[shId] then
				defs[shId].interact = "shulker_box"
			end
		end
		if defs[1766] then defs[1766].light = 15 end
		if defs[1767] then defs[1767].light = 10 end
		if defs[1823] then defs[1823].light = 3 end
		for bedId = 1087, 1102 do
			local bdef = defs[bedId]
			if bdef then
				-- BedBlock.java / Blocks.java: hardness 0.2, 9/16 tall (non-culling), hand-harvestable, interactable
				bdef.hardness = 0.2
				bdef.solid = true
				bdef.transparent = true
				bdef.toolType = "none"
				bdef.minTier = 0
				bdef.requiresTool = false
				bdef.dropItemId = bedId
				bdef.dropCount = 1
				bdef.interact = "bed"
			end
		end
		-- LeavesBlock.java / Blocks.leaves(): hardness 0.2, hoe-accelerated, non-occluding
		local leafIds = { 7, 1069, 1070, 1071, 1072, 1073, 1074, 1075, 1076, 1077 }
		for _, lid in leafIds do
			local ldef = defs[lid]
			if ldef then
				ldef.hardness = 0.2
				ldef.solid = true
				ldef.transparent = true
				ldef.toolType = "hoe"
				ldef.minTier = 0
				ldef.requiresTool = false
				ldef.dropItemId = lid
			end
		end
		-- Blocks.log() / planks: hardness 2.0, axe-accelerated, hand-harvestable
		local axeWoodIds = {
			4, 6, 1008, 1009, 1010, 1011, 1012, 1013, 1014, 1015, 1016,
			1034, 1035, 1036, 1037, 1038, 1039, 1040, 1043,
			1044, 1045, 1046, 1047, 1048, 1049, 1050, 1051, 1052,
			1053, 1054, 1055, 1056, 1057, 1058, 1059, 1060,
			1061, 1062, 1063, 1064, 1065, 1066, 1067, 1068,
			1769, 1770, 1771, 1772, 1778, 1779, 1780, 1781, 1790, 1791,
		}
		for _, wid in axeWoodIds do
			local wdef = defs[wid]
			if wdef then
				wdef.hardness = 2.0
				wdef.toolType = "axe"
				wdef.minTier = 0
				wdef.requiresTool = false
			end
		end
		if defs[1041] then
			defs[1041].hardness = 0.7
			defs[1041].toolType = "axe"
			defs[1041].minTier = 0
			defs[1041].requiresTool = false
		end
		for sapId = 1017, 1024 do
			local sdef = defs[sapId]
			if sdef then
				sdef.hardness = 0
				sdef.solid = false
				sdef.transparent = true
				sdef.toolType = "none"
				sdef.minTier = 0
				sdef.requiresTool = false
			end
		end
		for shapeBid in TexPackBlockShapes.SHAPES do
			local bdef = defs[shapeBid]
			if bdef then
				-- Non-full-cube blocks never occlude neighbor faces completely.
				bdef.transparent = true
			end
		end
		return defs
	end)(),
	ByName = (function(): { [string]: BlockDef }
		local map: { [string]: BlockDef } = {}
		for _, def in defs do
			map[def.name] = def
		end
		return map
	end)(),
	Registry = {
		Air = defs[0], Stone = defs[1], GrassBlock = defs[2], Dirt = defs[3], OakPlanks = defs[4],
		Cobblestone = defs[5], OakLog = defs[6], OakLeaves = defs[7], Sand = defs[8], Gravel = defs[9],
		Bedrock = defs[10], CoalOre = defs[11], IronOre = defs[12], DiamondOre = defs[13],
		Glass = defs[14], CraftingTable = defs[15], Furnace = defs[16], Torch = defs[17], Water = defs[18],
		Sandstone = defs[19], Spawner = defs[1158], Chest = defs[1160], Beacon = defs[1332],
	},
}

function BlockData.get(id: number): BlockDef?
	return defs[id]
end

function BlockData.getByName(name: string): BlockDef?
	return BlockData.ByName[name]
end

function BlockData.isWater(id: number): boolean
	return id == BlockData.WATER
end

function BlockData.isLava(id: number): boolean
	return id == BlockData.LAVA
end

function BlockData.isFluid(id: number): boolean
	return id == BlockData.WATER or id == BlockData.LAVA
end

BlockData.BED_MIN_ID = 1087
BlockData.BED_MAX_ID = 1102
BlockData.RED_BED = 1101

function BlockData.isBed(id: number): boolean
	return id >= 1087 and id <= 1102
end

function BlockData.isShulkerBox(id: number): boolean
	return id >= 1593 and id <= 1609
end

function BlockData.isRail(id: number): boolean
	return id == 1177 or id == 1103 or id == 1104 or id == 1403
end

function BlockData.isAnvil(id: number): boolean
	return id == 1388 or id == 1389 or id == 1390
end

-- BlockLootSubProvider.java NORMAL_LEAVES_SAPLING_CHANCES (0.05) & JUNGLE_LEAVES_SAPLING_CHANGES (0.025)
BlockData.LEAF_SAPLING_DROP = {
	[7] = { saplingId = 1017, chance = 0.05, hasApple = true }, -- oak_leaves -> oak_sapling + 0.5% apple
	[1069] = { saplingId = 1018, chance = 0.05 }, -- spruce_leaves -> spruce_sapling
	[1070] = { saplingId = 1019, chance = 0.05 }, -- birch_leaves -> birch_sapling
	[1071] = { saplingId = 1020, chance = 0.025 }, -- jungle_leaves -> jungle_sapling (2.5%)
	[1072] = { saplingId = 1021, chance = 0.05 }, -- acacia_leaves -> acacia_sapling
	[1073] = { saplingId = 1022, chance = 0.05 }, -- cherry_leaves -> cherry_sapling
	[1074] = { saplingId = 1023, chance = 0.05, hasApple = true }, -- dark_oak_leaves -> dark_oak_sapling + 0.5% apple
	[1075] = { saplingId = 0, chance = 0 }, -- mangrove_leaves (propagules grow underneath, 0% leaf sapling drop)
	[1076] = { saplingId = 1992, chance = 0.05 }, -- azalea_leaves -> azalea
	[1077] = { saplingId = 1993, chance = 0.05 }, -- flowering_azalea_leaves -> flowering_azalea
} :: { [number]: { saplingId: number, chance: number, hasApple: boolean? } }

-- AxeItem.java STRIPPABLES map (Log/Wood/Stem/Hyphae/BambooBlock -> Stripped variant)
BlockData.STRIPPABLE_BLOCKS = {
	[6] = 1050, -- oak_log -> stripped_oak_log
	[1034] = 1044, -- spruce_log -> stripped_spruce_log
	[1035] = 1045, -- birch_log -> stripped_birch_log
	[1036] = 1046, -- jungle_log -> stripped_jungle_log
	[1037] = 1047, -- acacia_log -> stripped_acacia_log
	[1038] = 1048, -- cherry_log -> stripped_cherry_log
	[1039] = 1049, -- dark_oak_log -> stripped_dark_oak_log
	[1040] = 1051, -- mangrove_log -> stripped_mangrove_log
	[1043] = 1052, -- bamboo_block -> stripped_bamboo_block
	[1053] = 1061, -- oak_wood -> stripped_oak_wood
	[1054] = 1062, -- spruce_wood -> stripped_spruce_wood
	[1055] = 1063, -- birch_wood -> stripped_birch_wood
	[1056] = 1064, -- jungle_wood -> stripped_jungle_wood
	[1057] = 1065, -- acacia_wood -> stripped_acacia_wood
	[1058] = 1066, -- cherry_wood -> stripped_cherry_wood
	[1059] = 1067, -- dark_oak_wood -> stripped_dark_oak_wood
	[1060] = 1068, -- mangrove_wood -> stripped_mangrove_wood
	[1778] = 1779, -- crimson_stem -> stripped_crimson_stem
	[1780] = 1781, -- crimson_hyphae -> stripped_crimson_hyphae
	[1769] = 1770, -- warped_stem -> stripped_warped_stem
	[1771] = 1772, -- warped_hyphae -> stripped_warped_hyphae
} :: { [number]: number }

function BlockData.isLeaves(id: number): boolean
	return id == 7 or (id >= 1069 and id <= 1077)
end

-- BlockTags.LOGS: supports leaves within Manhattan distance <= 6 (LeavesBlock.updateDistance)
function BlockData.isLogOrWood(id: number): boolean
	return id == 6
		or (id >= 1034 and id <= 1041)
		or (id >= 1044 and id <= 1051)
		or (id >= 1053 and id <= 1068)
		or (id >= 1769 and id <= 1772)
		or (id >= 1778 and id <= 1781)
end

function BlockData.isSapling(id: number): boolean
	return (id >= 1017 and id <= 1024) or id == 1992 or id == 1993
end

-- BushBlock.mayPlaceOn (BlockTags.DIRT | Blocks.FARMLAND)
function BlockData.isValidSaplingSoil(id: number): boolean
	return id == 2 -- grass_block
		or id == 3 -- dirt
		or id == 1006 -- coarse_dirt
		or id == 1007 -- podzol
		or id == 1165 -- farmland
		or id == 1996 -- moss_block
		or id == 2001 -- rooted_dirt
		or id == 2002 -- mud
		or id == 1042 -- muddy_mangrove_roots
end

-- Block loot & multipart metadata mapped from MC 1.21.1 BlockLootSubProvider & blockstates
export type BlockLootRule = {
	name: string,
	dropItemId: number?,
	dropItemName: string?,
	dropMin: number,
	dropMax: number,
	fortuneMultiplier: number,
	fortuneType: string?,
	silkTouchOnly: boolean,
	silkTouchDropsSelf: boolean?,
	shearsDropsSelf: boolean?,
	dropsNothing: boolean?,
	ageMax: number?,
	bonusItemId: number?,
	bonusItemName: string?,
	bonusTries: number?,
	bonusChance: number?,
	dropChance: number?,
}

export type ConnectableDef = {
	name: string,
	connectsTo: "fence" | "wall" | "pane",
	wooden: boolean?,
}

export type MultipartStateDef = {
	name: string,
	kind: string,
	partCount: number,
	properties: { string },
}

BlockData.BLOCK_LOOT_RULES = {
	[1] = { name = "stone", dropItemId = 5, dropItemName = "cobblestone", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[2] = { name = "grass_block", dropItemId = 3, dropItemName = "dirt", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[7] = { name = "oak_leaves", dropItemId = 1017, dropItemName = "oak_sapling", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[9] = { name = "gravel", dropItemId = 3075, dropItemName = "flint", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true },
	[11] = { name = "coal_ore", dropItemId = 202, dropItemName = "coal", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[12] = { name = "iron_ore", dropItemId = 205, dropItemName = "raw_iron", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[13] = { name = "diamond_ore", dropItemId = 204, dropItemName = "diamond", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[14] = { name = "glass", dropItemId = 14, dropItemName = "glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1007] = { name = "podzol", dropItemId = 3, dropItemName = "dirt", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1024] = { name = "mangrove_propagule", dropItemId = 1024, dropItemName = "mangrove_propagule", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, ageMax = 4 },
	[1026] = { name = "suspicious_sand", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[1028] = { name = "suspicious_gravel", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[1029] = { name = "gold_ore", dropItemId = 3042, dropItemName = "raw_gold", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1030] = { name = "deepslate_gold_ore", dropItemId = 3042, dropItemName = "raw_gold", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1031] = { name = "deepslate_iron_ore", dropItemId = 205, dropItemName = "raw_iron", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1032] = { name = "deepslate_coal_ore", dropItemId = 202, dropItemName = "coal", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1033] = { name = "nether_gold_ore", dropItemId = 3139, dropItemName = "gold_nugget", dropMin = 2, dropMax = 6, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1069] = { name = "spruce_leaves", dropItemId = 1018, dropItemName = "spruce_sapling", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1070] = { name = "birch_leaves", dropItemId = 1019, dropItemName = "birch_sapling", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1071] = { name = "jungle_leaves", dropItemId = 1020, dropItemName = "jungle_sapling", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1072] = { name = "acacia_leaves", dropItemId = 1021, dropItemName = "acacia_sapling", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1073] = { name = "cherry_leaves", dropItemId = 1022, dropItemName = "cherry_sapling", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1074] = { name = "dark_oak_leaves", dropItemId = 1023, dropItemName = "dark_oak_sapling", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1075] = { name = "mangrove_leaves", dropItemId = 201, dropItemName = "stick", dropMin = 1, dropMax = 2, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1076] = { name = "azalea_leaves", dropItemId = 1992, dropItemName = "azalea", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1077] = { name = "flowering_azalea_leaves", dropItemId = 1993, dropItemName = "flowering_azalea", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1080] = { name = "lapis_ore", dropItemId = 3037, dropItemName = "lapis_lazuli", dropMin = 4, dropMax = 9, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1081] = { name = "deepslate_lapis_ore", dropItemId = 3037, dropItemName = "lapis_lazuli", dropMin = 4, dropMax = 9, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1106] = { name = "cobweb", dropItemId = 1326, dropItemName = "string", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1107] = { name = "short_grass", dropItemId = 1164, dropItemName = "wheat_seeds", dropMin = 1, dropMax = 1, fortuneMultiplier = 2, fortuneType = "uniform_bonus", silkTouchOnly = false, shearsDropsSelf = true, dropChance = 0.125 },
	[1108] = { name = "fern", dropItemId = 1164, dropItemName = "wheat_seeds", dropMin = 1, dropMax = 1, fortuneMultiplier = 2, fortuneType = "uniform_bonus", silkTouchOnly = false, shearsDropsSelf = true, dropChance = 0.125 },
	[1109] = { name = "dead_bush", dropItemId = 201, dropItemName = "stick", dropMin = 0, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false, shearsDropsSelf = true },
	[1110] = { name = "seagrass", dropItemId = 1110, dropItemName = "seagrass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, shearsDropsSelf = true },
	[1111] = { name = "tall_seagrass", dropItemId = 1110, dropItemName = "seagrass", dropMin = 2, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false, shearsDropsSelf = false },
	[1151] = { name = "bookshelf", dropItemId = 3092, dropItemName = "book", dropMin = 3, dropMax = 3, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1152] = { name = "chiseled_bookshelf", dropItemId = 1152, dropItemName = "chiseled_bookshelf", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1156] = { name = "fire", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[1157] = { name = "soul_fire", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[1158] = { name = "spawner", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[1161] = { name = "redstone_wire", dropItemId = 1161, dropItemName = "redstone", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1162] = { name = "deepslate_diamond_ore", dropItemId = 204, dropItemName = "diamond", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1164] = { name = "wheat", dropItemId = 3062, dropItemName = "wheat", dropMin = 1, dropMax = 1, fortuneMultiplier = 3, fortuneType = "binomial_with_bonus", silkTouchOnly = false, ageMax = 7, bonusItemId = 1164, bonusItemName = "wheat_seeds", bonusTries = 3, bonusChance = 0.571429 },
	[1165] = { name = "farmland", dropItemId = 3, dropItemName = "dirt", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1222] = { name = "redstone_ore", dropItemId = 1161, dropItemName = "redstone", dropMin = 4, dropMax = 5, fortuneMultiplier = 1, fortuneType = "uniform_bonus", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1223] = { name = "deepslate_redstone_ore", dropItemId = 1161, dropItemName = "redstone", dropMin = 4, dropMax = 5, fortuneMultiplier = 1, fortuneType = "uniform_bonus", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1227] = { name = "snow", dropItemId = 3081, dropItemName = "snowball", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1228] = { name = "ice", dropItemId = 1228, dropItemName = "ice", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1229] = { name = "snow_block", dropItemId = 3081, dropItemName = "snowball", dropMin = 4, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1231] = { name = "clay", dropItemId = 3090, dropItemName = "clay_ball", dropMin = 4, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1242] = { name = "glowstone", dropItemId = 3101, dropItemName = "glowstone_dust", dropMin = 2, dropMax = 4, fortuneMultiplier = 1, fortuneType = "uniform_bonus", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1246] = { name = "cake", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[1248] = { name = "white_stained_glass", dropItemId = 1248, dropItemName = "white_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1249] = { name = "orange_stained_glass", dropItemId = 1249, dropItemName = "orange_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1250] = { name = "magenta_stained_glass", dropItemId = 1250, dropItemName = "magenta_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1251] = { name = "light_blue_stained_glass", dropItemId = 1251, dropItemName = "light_blue_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1252] = { name = "yellow_stained_glass", dropItemId = 1252, dropItemName = "yellow_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1253] = { name = "lime_stained_glass", dropItemId = 1253, dropItemName = "lime_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1254] = { name = "pink_stained_glass", dropItemId = 1254, dropItemName = "pink_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1255] = { name = "gray_stained_glass", dropItemId = 1255, dropItemName = "gray_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1256] = { name = "light_gray_stained_glass", dropItemId = 1256, dropItemName = "light_gray_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1257] = { name = "cyan_stained_glass", dropItemId = 1257, dropItemName = "cyan_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1258] = { name = "purple_stained_glass", dropItemId = 1258, dropItemName = "purple_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1259] = { name = "blue_stained_glass", dropItemId = 1259, dropItemName = "blue_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1260] = { name = "brown_stained_glass", dropItemId = 1260, dropItemName = "brown_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1261] = { name = "green_stained_glass", dropItemId = 1261, dropItemName = "green_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1262] = { name = "red_stained_glass", dropItemId = 1262, dropItemName = "red_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1263] = { name = "black_stained_glass", dropItemId = 1263, dropItemName = "black_stained_glass", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1279] = { name = "infested_stone", dropItemId = 1, dropItemName = "stone", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = false },
	[1280] = { name = "infested_cobblestone", dropItemId = 5, dropItemName = "cobblestone", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = false },
	[1281] = { name = "infested_stone_bricks", dropItemId = 1273, dropItemName = "stone_bricks", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = false },
	[1282] = { name = "infested_mossy_stone_bricks", dropItemId = 1274, dropItemName = "mossy_stone_bricks", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = false },
	[1283] = { name = "infested_cracked_stone_bricks", dropItemId = 1275, dropItemName = "cracked_stone_bricks", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = false },
	[1284] = { name = "infested_chiseled_stone_bricks", dropItemId = 1276, dropItemName = "chiseled_stone_bricks", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = false },
	[1285] = { name = "brown_mushroom_block", dropItemId = 1145, dropItemName = "brown_mushroom", dropMin = 0, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1286] = { name = "red_mushroom_block", dropItemId = 1146, dropItemName = "red_mushroom", dropMin = 0, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1287] = { name = "mushroom_stem", dropItemId = 1287, dropItemName = "mushroom_stem", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1290] = { name = "glass_pane", dropItemId = 1290, dropItemName = "glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1292] = { name = "melon", dropItemId = 3132, dropItemName = "melon_slice", dropMin = 3, dropMax = 7, fortuneMultiplier = 1, fortuneType = "uniform_bonus", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1293] = { name = "attached_pumpkin_stem", dropItemId = 3364, dropItemName = "pumpkin_seeds", dropMin = 0, dropMax = 3, fortuneMultiplier = 0, silkTouchOnly = false },
	[1294] = { name = "attached_melon_stem", dropItemId = 3365, dropItemName = "melon_seeds", dropMin = 0, dropMax = 3, fortuneMultiplier = 0, silkTouchOnly = false },
	[1295] = { name = "pumpkin_stem", dropItemId = 3364, dropItemName = "pumpkin_seeds", dropMin = 0, dropMax = 3, fortuneMultiplier = 0, silkTouchOnly = false, ageMax = 7 },
	[1296] = { name = "melon_stem", dropItemId = 3365, dropItemName = "melon_seeds", dropMin = 0, dropMax = 3, fortuneMultiplier = 0, silkTouchOnly = false, ageMax = 7 },
	[1297] = { name = "vine", dropItemId = 1297, dropItemName = "vine", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, shearsDropsSelf = true },
	[1298] = { name = "glow_lichen", dropItemId = 1298, dropItemName = "glow_lichen", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, shearsDropsSelf = true },
	[1303] = { name = "mycelium", dropItemId = 3, dropItemName = "dirt", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1308] = { name = "nether_wart", dropItemId = 1308, dropItemName = "nether_wart", dropMin = 2, dropMax = 4, fortuneMultiplier = 1, fortuneType = "uniform_bonus", silkTouchOnly = false, ageMax = 3 },
	[1312] = { name = "water_cauldron", dropItemId = 1311, dropItemName = "cauldron", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1313] = { name = "lava_cauldron", dropItemId = 1311, dropItemName = "cauldron", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1314] = { name = "powder_snow_cauldron", dropItemId = 1311, dropItemName = "cauldron", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1320] = { name = "cocoa", dropItemId = 1320, dropItemName = "cocoa_beans", dropMin = 3, dropMax = 3, fortuneMultiplier = 0, silkTouchOnly = false, ageMax = 2 },
	[1322] = { name = "emerald_ore", dropItemId = 3036, dropItemName = "emerald", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1323] = { name = "deepslate_emerald_ore", dropItemId = 3036, dropItemName = "emerald", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1324] = { name = "ender_chest", dropItemId = 1154, dropItemName = "obsidian", dropMin = 8, dropMax = 8, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1326] = { name = "tripwire", dropItemId = 1326, dropItemName = "string", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1336] = { name = "potted_torchflower", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1337] = { name = "potted_oak_sapling", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1338] = { name = "potted_spruce_sapling", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1339] = { name = "potted_birch_sapling", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1340] = { name = "potted_jungle_sapling", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1341] = { name = "potted_acacia_sapling", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1342] = { name = "potted_cherry_sapling", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1343] = { name = "potted_dark_oak_sapling", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1344] = { name = "potted_mangrove_propagule", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1345] = { name = "potted_fern", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1346] = { name = "potted_dandelion", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1347] = { name = "potted_poppy", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1348] = { name = "potted_blue_orchid", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1349] = { name = "potted_allium", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1350] = { name = "potted_azure_bluet", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1351] = { name = "potted_red_tulip", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1352] = { name = "potted_orange_tulip", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1353] = { name = "potted_white_tulip", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1354] = { name = "potted_pink_tulip", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1355] = { name = "potted_oxeye_daisy", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1356] = { name = "potted_cornflower", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1357] = { name = "potted_lily_of_the_valley", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1358] = { name = "potted_wither_rose", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1359] = { name = "potted_red_mushroom", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1360] = { name = "potted_brown_mushroom", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1361] = { name = "potted_dead_bush", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1362] = { name = "potted_cactus", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1363] = { name = "carrots", dropItemId = 1363, dropItemName = "carrot", dropMin = 2, dropMax = 5, fortuneMultiplier = 3, fortuneType = "binomial_with_bonus", silkTouchOnly = false, ageMax = 7, bonusTries = 3, bonusChance = 0.571429 },
	[1364] = { name = "potatoes", dropItemId = 1364, dropItemName = "potato", dropMin = 2, dropMax = 5, fortuneMultiplier = 3, fortuneType = "binomial_with_bonus", silkTouchOnly = false, ageMax = 7, bonusItemId = 3237, bonusItemName = "poisonous_potato", bonusTries = 3, bonusChance = 0.571429 },
	[1397] = { name = "nether_quartz_ore", dropItemId = 3038, dropItemName = "quartz", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1421] = { name = "white_stained_glass_pane", dropItemId = 1421, dropItemName = "white_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1422] = { name = "orange_stained_glass_pane", dropItemId = 1422, dropItemName = "orange_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1423] = { name = "magenta_stained_glass_pane", dropItemId = 1423, dropItemName = "magenta_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1424] = { name = "light_blue_stained_glass_pane", dropItemId = 1424, dropItemName = "light_blue_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1425] = { name = "yellow_stained_glass_pane", dropItemId = 1425, dropItemName = "yellow_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1426] = { name = "lime_stained_glass_pane", dropItemId = 1426, dropItemName = "lime_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1427] = { name = "pink_stained_glass_pane", dropItemId = 1427, dropItemName = "pink_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1428] = { name = "gray_stained_glass_pane", dropItemId = 1428, dropItemName = "gray_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1429] = { name = "light_gray_stained_glass_pane", dropItemId = 1429, dropItemName = "light_gray_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1430] = { name = "cyan_stained_glass_pane", dropItemId = 1430, dropItemName = "cyan_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1431] = { name = "purple_stained_glass_pane", dropItemId = 1431, dropItemName = "purple_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1432] = { name = "blue_stained_glass_pane", dropItemId = 1432, dropItemName = "blue_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1433] = { name = "brown_stained_glass_pane", dropItemId = 1433, dropItemName = "brown_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1434] = { name = "green_stained_glass_pane", dropItemId = 1434, dropItemName = "green_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1435] = { name = "red_stained_glass_pane", dropItemId = 1435, dropItemName = "red_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1436] = { name = "black_stained_glass_pane", dropItemId = 1436, dropItemName = "black_stained_glass_pane", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1453] = { name = "prismarine_slab", dropItemId = 1453, dropItemName = "prismarine_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1454] = { name = "prismarine_brick_slab", dropItemId = 1454, dropItemName = "prismarine_brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1455] = { name = "dark_prismarine_slab", dropItemId = 1455, dropItemName = "dark_prismarine_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1456] = { name = "sea_lantern", dropItemId = 3247, dropItemName = "prismarine_crystals", dropMin = 2, dropMax = 3, fortuneMultiplier = 1, fortuneType = "uniform_bonus", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1476] = { name = "packed_ice", dropItemId = 1476, dropItemName = "packed_ice", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1481] = { name = "tall_grass", dropItemId = 1164, dropItemName = "wheat_seeds", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, shearsDropsSelf = false, dropChance = 0.125 },
	[1482] = { name = "large_fern", dropItemId = 1164, dropItemName = "wheat_seeds", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, shearsDropsSelf = false, dropChance = 0.125 },
	[1519] = { name = "oak_slab", dropItemId = 1519, dropItemName = "oak_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1520] = { name = "spruce_slab", dropItemId = 1520, dropItemName = "spruce_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1521] = { name = "birch_slab", dropItemId = 1521, dropItemName = "birch_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1522] = { name = "jungle_slab", dropItemId = 1522, dropItemName = "jungle_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1523] = { name = "acacia_slab", dropItemId = 1523, dropItemName = "acacia_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1524] = { name = "cherry_slab", dropItemId = 1524, dropItemName = "cherry_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1525] = { name = "dark_oak_slab", dropItemId = 1525, dropItemName = "dark_oak_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1526] = { name = "mangrove_slab", dropItemId = 1526, dropItemName = "mangrove_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1527] = { name = "bamboo_slab", dropItemId = 1527, dropItemName = "bamboo_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1528] = { name = "bamboo_mosaic_slab", dropItemId = 1528, dropItemName = "bamboo_mosaic_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1529] = { name = "stone_slab", dropItemId = 1529, dropItemName = "stone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1530] = { name = "smooth_stone_slab", dropItemId = 1530, dropItemName = "smooth_stone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1531] = { name = "sandstone_slab", dropItemId = 1531, dropItemName = "sandstone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1532] = { name = "cut_sandstone_slab", dropItemId = 1532, dropItemName = "cut_sandstone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1533] = { name = "petrified_oak_slab", dropItemId = 1533, dropItemName = "petrified_oak_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1534] = { name = "cobblestone_slab", dropItemId = 1534, dropItemName = "cobblestone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1535] = { name = "brick_slab", dropItemId = 1535, dropItemName = "brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1536] = { name = "stone_brick_slab", dropItemId = 1536, dropItemName = "stone_brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1537] = { name = "mud_brick_slab", dropItemId = 1537, dropItemName = "mud_brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1538] = { name = "nether_brick_slab", dropItemId = 1538, dropItemName = "nether_brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1539] = { name = "quartz_slab", dropItemId = 1539, dropItemName = "quartz_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1540] = { name = "red_sandstone_slab", dropItemId = 1540, dropItemName = "red_sandstone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1541] = { name = "cut_red_sandstone_slab", dropItemId = 1541, dropItemName = "cut_red_sandstone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1542] = { name = "purpur_slab", dropItemId = 1542, dropItemName = "purpur_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1572] = { name = "chorus_plant", dropItemId = 3264, dropItemName = "chorus_fruit", dropMin = 0, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1578] = { name = "torchflower_crop", dropItemId = 1578, dropItemName = "torchflower_seeds", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1579] = { name = "pitcher_crop", dropItemId = 1579, dropItemName = "pitcher_pod", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, ageMax = 4 },
	[1581] = { name = "beetroots", dropItemId = 3266, dropItemName = "beetroot", dropMin = 1, dropMax = 1, fortuneMultiplier = 3, fortuneType = "binomial_with_bonus", silkTouchOnly = false, ageMax = 3, bonusItemId = 1581, bonusItemName = "beetroot_seeds", bonusTries = 3, bonusChance = 0.571429 },
	[1582] = { name = "dirt_path", dropItemId = 3, dropItemName = "dirt", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1586] = { name = "frosted_ice", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[1659] = { name = "kelp_plant", dropItemId = 1658, dropItemName = "kelp", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1661] = { name = "turtle_egg", dropItemId = 1661, dropItemName = "turtle_egg", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1668] = { name = "tube_coral_block", dropItemId = 1663, dropItemName = "dead_tube_coral_block", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1669] = { name = "brain_coral_block", dropItemId = 1664, dropItemName = "dead_brain_coral_block", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1670] = { name = "bubble_coral_block", dropItemId = 1665, dropItemName = "dead_bubble_coral_block", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1671] = { name = "fire_coral_block", dropItemId = 1666, dropItemName = "dead_fire_coral_block", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1672] = { name = "horn_coral_block", dropItemId = 1667, dropItemName = "dead_horn_coral_block", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1673] = { name = "dead_tube_coral", dropItemId = 1673, dropItemName = "dead_tube_coral", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1674] = { name = "dead_brain_coral", dropItemId = 1674, dropItemName = "dead_brain_coral", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1675] = { name = "dead_bubble_coral", dropItemId = 1675, dropItemName = "dead_bubble_coral", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1676] = { name = "dead_fire_coral", dropItemId = 1676, dropItemName = "dead_fire_coral", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1677] = { name = "dead_horn_coral", dropItemId = 1677, dropItemName = "dead_horn_coral", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1678] = { name = "tube_coral", dropItemId = 1678, dropItemName = "tube_coral", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1679] = { name = "brain_coral", dropItemId = 1679, dropItemName = "brain_coral", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1680] = { name = "bubble_coral", dropItemId = 1680, dropItemName = "bubble_coral", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1681] = { name = "fire_coral", dropItemId = 1681, dropItemName = "fire_coral", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1682] = { name = "horn_coral", dropItemId = 1682, dropItemName = "horn_coral", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1683] = { name = "dead_tube_coral_fan", dropItemId = 1683, dropItemName = "dead_tube_coral_fan", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1684] = { name = "dead_brain_coral_fan", dropItemId = 1684, dropItemName = "dead_brain_coral_fan", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1685] = { name = "dead_bubble_coral_fan", dropItemId = 1685, dropItemName = "dead_bubble_coral_fan", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1686] = { name = "dead_fire_coral_fan", dropItemId = 1686, dropItemName = "dead_fire_coral_fan", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1687] = { name = "dead_horn_coral_fan", dropItemId = 1687, dropItemName = "dead_horn_coral_fan", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1688] = { name = "tube_coral_fan", dropItemId = 1688, dropItemName = "tube_coral_fan", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1689] = { name = "brain_coral_fan", dropItemId = 1689, dropItemName = "brain_coral_fan", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1690] = { name = "bubble_coral_fan", dropItemId = 1690, dropItemName = "bubble_coral_fan", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1691] = { name = "fire_coral_fan", dropItemId = 1691, dropItemName = "fire_coral_fan", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1692] = { name = "horn_coral_fan", dropItemId = 1692, dropItemName = "horn_coral_fan", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1703] = { name = "sea_pickle", dropItemId = 1703, dropItemName = "sea_pickle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1704] = { name = "blue_ice", dropItemId = 1704, dropItemName = "blue_ice", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1706] = { name = "bamboo_sapling", dropItemId = 1707, dropItemName = "bamboo", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1708] = { name = "potted_bamboo", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1726] = { name = "polished_granite_slab", dropItemId = 1726, dropItemName = "polished_granite_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1727] = { name = "smooth_red_sandstone_slab", dropItemId = 1727, dropItemName = "smooth_red_sandstone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1728] = { name = "mossy_stone_brick_slab", dropItemId = 1728, dropItemName = "mossy_stone_brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1729] = { name = "polished_diorite_slab", dropItemId = 1729, dropItemName = "polished_diorite_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1730] = { name = "mossy_cobblestone_slab", dropItemId = 1730, dropItemName = "mossy_cobblestone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1731] = { name = "end_stone_brick_slab", dropItemId = 1731, dropItemName = "end_stone_brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1732] = { name = "smooth_sandstone_slab", dropItemId = 1732, dropItemName = "smooth_sandstone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1733] = { name = "smooth_quartz_slab", dropItemId = 1733, dropItemName = "smooth_quartz_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1734] = { name = "granite_slab", dropItemId = 1734, dropItemName = "granite_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1735] = { name = "andesite_slab", dropItemId = 1735, dropItemName = "andesite_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1736] = { name = "red_nether_brick_slab", dropItemId = 1736, dropItemName = "red_nether_brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1737] = { name = "polished_andesite_slab", dropItemId = 1737, dropItemName = "polished_andesite_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1738] = { name = "diorite_slab", dropItemId = 1738, dropItemName = "diorite_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1766] = { name = "campfire", dropItemId = 3035, dropItemName = "charcoal", dropMin = 2, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1767] = { name = "soul_campfire", dropItemId = 1237, dropItemName = "soul_soil", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1768] = { name = "sweet_berry_bush", dropItemId = 1768, dropItemName = "sweet_berries", dropMin = 1, dropMax = 3, fortuneMultiplier = 1, fortuneType = "uniform_bonus", silkTouchOnly = false, ageMax = 3 },
	[1773] = { name = "warped_nylium", dropItemId = 1235, dropItemName = "netherrack", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1777] = { name = "nether_sprouts", dropItemId = 1777, dropItemName = "nether_sprouts", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, shearsDropsSelf = true },
	[1782] = { name = "crimson_nylium", dropItemId = 1235, dropItemName = "netherrack", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1785] = { name = "weeping_vines", dropItemId = 1785, dropItemName = "weeping_vines", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1786] = { name = "weeping_vines_plant", dropItemId = 1785, dropItemName = "weeping_vines", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = false, shearsDropsSelf = false },
	[1787] = { name = "twisting_vines", dropItemId = 1787, dropItemName = "twisting_vines", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true, shearsDropsSelf = true },
	[1788] = { name = "twisting_vines_plant", dropItemId = 1787, dropItemName = "twisting_vines", dropMin = 1, dropMax = 1, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = false, shearsDropsSelf = false },
	[1792] = { name = "crimson_slab", dropItemId = 1792, dropItemName = "crimson_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1793] = { name = "warped_slab", dropItemId = 1793, dropItemName = "warped_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1814] = { name = "composter", dropItemId = 1814, dropItemName = "composter", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1816] = { name = "bee_nest", dropItemId = 1816, dropItemName = "bee_nest", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1817] = { name = "beehive", dropItemId = 1817, dropItemName = "beehive", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[1824] = { name = "potted_crimson_fungus", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1825] = { name = "potted_warped_fungus", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1826] = { name = "potted_crimson_roots", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1827] = { name = "potted_warped_roots", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1832] = { name = "blackstone_slab", dropItemId = 1832, dropItemName = "blackstone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1837] = { name = "polished_blackstone_brick_slab", dropItemId = 1837, dropItemName = "polished_blackstone_brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1840] = { name = "gilded_blackstone", dropItemId = 3139, dropItemName = "gold_nugget", dropMin = 2, dropMax = 5, fortuneMultiplier = 1, fortuneType = "table_bonus", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1842] = { name = "polished_blackstone_slab", dropItemId = 1842, dropItemName = "polished_blackstone_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1849] = { name = "candle", dropItemId = 1849, dropItemName = "candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1850] = { name = "white_candle", dropItemId = 1850, dropItemName = "white_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1851] = { name = "orange_candle", dropItemId = 1851, dropItemName = "orange_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1852] = { name = "magenta_candle", dropItemId = 1852, dropItemName = "magenta_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1853] = { name = "light_blue_candle", dropItemId = 1853, dropItemName = "light_blue_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1854] = { name = "yellow_candle", dropItemId = 1854, dropItemName = "yellow_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1855] = { name = "lime_candle", dropItemId = 1855, dropItemName = "lime_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1856] = { name = "pink_candle", dropItemId = 1856, dropItemName = "pink_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1857] = { name = "gray_candle", dropItemId = 1857, dropItemName = "gray_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1858] = { name = "light_gray_candle", dropItemId = 1858, dropItemName = "light_gray_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1859] = { name = "cyan_candle", dropItemId = 1859, dropItemName = "cyan_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1860] = { name = "purple_candle", dropItemId = 1860, dropItemName = "purple_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1861] = { name = "blue_candle", dropItemId = 1861, dropItemName = "blue_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1862] = { name = "brown_candle", dropItemId = 1862, dropItemName = "brown_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1863] = { name = "green_candle", dropItemId = 1863, dropItemName = "green_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1864] = { name = "red_candle", dropItemId = 1864, dropItemName = "red_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1865] = { name = "black_candle", dropItemId = 1865, dropItemName = "black_candle", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1866] = { name = "candle_cake", dropItemId = 1849, dropItemName = "candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1867] = { name = "white_candle_cake", dropItemId = 1850, dropItemName = "white_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1868] = { name = "orange_candle_cake", dropItemId = 1851, dropItemName = "orange_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1869] = { name = "magenta_candle_cake", dropItemId = 1852, dropItemName = "magenta_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1870] = { name = "light_blue_candle_cake", dropItemId = 1853, dropItemName = "light_blue_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1871] = { name = "yellow_candle_cake", dropItemId = 1854, dropItemName = "yellow_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1872] = { name = "lime_candle_cake", dropItemId = 1855, dropItemName = "lime_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1873] = { name = "pink_candle_cake", dropItemId = 1856, dropItemName = "pink_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1874] = { name = "gray_candle_cake", dropItemId = 1857, dropItemName = "gray_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1875] = { name = "light_gray_candle_cake", dropItemId = 1858, dropItemName = "light_gray_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1876] = { name = "cyan_candle_cake", dropItemId = 1859, dropItemName = "cyan_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1877] = { name = "purple_candle_cake", dropItemId = 1860, dropItemName = "purple_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1878] = { name = "blue_candle_cake", dropItemId = 1861, dropItemName = "blue_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1879] = { name = "brown_candle_cake", dropItemId = 1862, dropItemName = "brown_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1880] = { name = "green_candle_cake", dropItemId = 1863, dropItemName = "green_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1881] = { name = "red_candle_cake", dropItemId = 1864, dropItemName = "red_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1882] = { name = "black_candle_cake", dropItemId = 1865, dropItemName = "black_candle", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1884] = { name = "budding_amethyst", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[1885] = { name = "amethyst_cluster", dropItemId = 3039, dropItemName = "amethyst_shard", dropMin = 4, dropMax = 4, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1886] = { name = "large_amethyst_bud", dropItemId = 1886, dropItemName = "large_amethyst_bud", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1887] = { name = "medium_amethyst_bud", dropItemId = 1887, dropItemName = "medium_amethyst_bud", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1888] = { name = "small_amethyst_bud", dropItemId = 1888, dropItemName = "small_amethyst_bud", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1890] = { name = "tuff_slab", dropItemId = 1890, dropItemName = "tuff_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1894] = { name = "polished_tuff_slab", dropItemId = 1894, dropItemName = "polished_tuff_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1899] = { name = "tuff_brick_slab", dropItemId = 1899, dropItemName = "tuff_brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1905] = { name = "powder_snow", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[1906] = { name = "sculk_sensor", dropItemId = 1906, dropItemName = "sculk_sensor", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1907] = { name = "calibrated_sculk_sensor", dropItemId = 1907, dropItemName = "calibrated_sculk_sensor", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1908] = { name = "sculk", dropItemId = 1908, dropItemName = "sculk", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1909] = { name = "sculk_vein", dropItemId = 1909, dropItemName = "sculk_vein", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1910] = { name = "sculk_catalyst", dropItemId = 1910, dropItemName = "sculk_catalyst", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1911] = { name = "sculk_shrieker", dropItemId = 1911, dropItemName = "sculk_shrieker", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = true },
	[1916] = { name = "copper_ore", dropItemId = 3040, dropItemName = "raw_copper", dropMin = 2, dropMax = 5, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1917] = { name = "deepslate_copper_ore", dropItemId = 3040, dropItemName = "raw_copper", dropMin = 2, dropMax = 5, fortuneMultiplier = 1, fortuneType = "ore_drops", silkTouchOnly = false, silkTouchDropsSelf = true },
	[1934] = { name = "oxidized_cut_copper_slab", dropItemId = 1934, dropItemName = "oxidized_cut_copper_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1935] = { name = "weathered_cut_copper_slab", dropItemId = 1935, dropItemName = "weathered_cut_copper_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1936] = { name = "exposed_cut_copper_slab", dropItemId = 1936, dropItemName = "exposed_cut_copper_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1937] = { name = "cut_copper_slab", dropItemId = 1937, dropItemName = "cut_copper_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1950] = { name = "waxed_oxidized_cut_copper_slab", dropItemId = 1950, dropItemName = "waxed_oxidized_cut_copper_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1951] = { name = "waxed_weathered_cut_copper_slab", dropItemId = 1951, dropItemName = "waxed_weathered_cut_copper_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1952] = { name = "waxed_exposed_cut_copper_slab", dropItemId = 1952, dropItemName = "waxed_exposed_cut_copper_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1953] = { name = "waxed_cut_copper_slab", dropItemId = 1953, dropItemName = "waxed_cut_copper_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[1989] = { name = "cave_vines", dropItemId = 1989, dropItemName = "glow_berries", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1990] = { name = "cave_vines_plant", dropItemId = 1989, dropItemName = "glow_berries", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1995] = { name = "pink_petals", dropItemId = 1995, dropItemName = "pink_petals", dropMin = 1, dropMax = 4, fortuneMultiplier = 0, silkTouchOnly = false },
	[1998] = { name = "big_dripleaf_stem", dropItemId = 1997, dropItemName = "big_dripleaf", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[1999] = { name = "small_dripleaf", dropItemId = 1999, dropItemName = "small_dripleaf", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, shearsDropsSelf = true },
	[2000] = { name = "hanging_roots", dropItemId = 2000, dropItemName = "hanging_roots", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, shearsDropsSelf = true },
	[2003] = { name = "deepslate", dropItemId = 2004, dropItemName = "cobbled_deepslate", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false, silkTouchDropsSelf = true },
	[2006] = { name = "cobbled_deepslate_slab", dropItemId = 2006, dropItemName = "cobbled_deepslate_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[2010] = { name = "polished_deepslate_slab", dropItemId = 2010, dropItemName = "polished_deepslate_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[2014] = { name = "deepslate_tile_slab", dropItemId = 2014, dropItemName = "deepslate_tile_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[2018] = { name = "deepslate_brick_slab", dropItemId = 2018, dropItemName = "deepslate_brick_slab", dropMin = 1, dropMax = 2, fortuneMultiplier = 0, silkTouchOnly = false },
	[2023] = { name = "infested_deepslate", dropItemId = 2003, dropItemName = "deepslate", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = true, silkTouchDropsSelf = false },
	[2028] = { name = "potted_azalea_bush", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[2029] = { name = "potted_flowering_azalea_bush", dropItemId = 1335, dropItemName = "flower_pot", dropMin = 1, dropMax = 1, fortuneMultiplier = 0, silkTouchOnly = false },
	[2033] = { name = "frogspawn", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[2034] = { name = "reinforced_deepslate", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[2037] = { name = "trial_spawner", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
	[2038] = { name = "vault", dropMin = 0, dropMax = 0, fortuneMultiplier = 0, silkTouchOnly = false, dropsNothing = true },
} :: { [number]: BlockLootRule }

BlockData.CONNECTABLE_FENCES = {
	[1234] = { name = "oak_fence", connectsTo = "fence", wooden = true },
	[1306] = { name = "nether_brick_fence", connectsTo = "fence", wooden = false },
	[1555] = { name = "spruce_fence", connectsTo = "fence", wooden = true },
	[1556] = { name = "birch_fence", connectsTo = "fence", wooden = true },
	[1557] = { name = "jungle_fence", connectsTo = "fence", wooden = true },
	[1558] = { name = "acacia_fence", connectsTo = "fence", wooden = true },
	[1559] = { name = "cherry_fence", connectsTo = "fence", wooden = true },
	[1560] = { name = "dark_oak_fence", connectsTo = "fence", wooden = true },
	[1561] = { name = "mangrove_fence", connectsTo = "fence", wooden = true },
	[1562] = { name = "bamboo_fence", connectsTo = "fence", wooden = true },
	[1796] = { name = "crimson_fence", connectsTo = "fence", wooden = true },
	[1797] = { name = "warped_fence", connectsTo = "fence", wooden = true },
} :: { [number]: ConnectableDef }

BlockData.CONNECTABLE_WALLS = {
	[1333] = { name = "cobblestone_wall", connectsTo = "wall" },
	[1334] = { name = "mossy_cobblestone_wall", connectsTo = "wall" },
	[1739] = { name = "brick_wall", connectsTo = "wall" },
	[1740] = { name = "prismarine_wall", connectsTo = "wall" },
	[1741] = { name = "red_sandstone_wall", connectsTo = "wall" },
	[1742] = { name = "mossy_stone_brick_wall", connectsTo = "wall" },
	[1743] = { name = "granite_wall", connectsTo = "wall" },
	[1744] = { name = "stone_brick_wall", connectsTo = "wall" },
	[1745] = { name = "mud_brick_wall", connectsTo = "wall" },
	[1746] = { name = "nether_brick_wall", connectsTo = "wall" },
	[1747] = { name = "andesite_wall", connectsTo = "wall" },
	[1748] = { name = "red_nether_brick_wall", connectsTo = "wall" },
	[1749] = { name = "sandstone_wall", connectsTo = "wall" },
	[1750] = { name = "end_stone_brick_wall", connectsTo = "wall" },
	[1751] = { name = "diorite_wall", connectsTo = "wall" },
	[1831] = { name = "blackstone_wall", connectsTo = "wall" },
	[1839] = { name = "polished_blackstone_brick_wall", connectsTo = "wall" },
	[1845] = { name = "polished_blackstone_wall", connectsTo = "wall" },
	[1892] = { name = "tuff_wall", connectsTo = "wall" },
	[1896] = { name = "polished_tuff_wall", connectsTo = "wall" },
	[1901] = { name = "tuff_brick_wall", connectsTo = "wall" },
	[2007] = { name = "cobbled_deepslate_wall", connectsTo = "wall" },
	[2011] = { name = "polished_deepslate_wall", connectsTo = "wall" },
	[2015] = { name = "deepslate_tile_wall", connectsTo = "wall" },
	[2019] = { name = "deepslate_brick_wall", connectsTo = "wall" },
} :: { [number]: ConnectableDef }

BlockData.CONNECTABLE_PANES = {
	[1288] = { name = "iron_bars", connectsTo = "pane" },
	[1290] = { name = "glass_pane", connectsTo = "pane" },
	[1421] = { name = "white_stained_glass_pane", connectsTo = "pane" },
	[1422] = { name = "orange_stained_glass_pane", connectsTo = "pane" },
	[1423] = { name = "magenta_stained_glass_pane", connectsTo = "pane" },
	[1424] = { name = "light_blue_stained_glass_pane", connectsTo = "pane" },
	[1425] = { name = "yellow_stained_glass_pane", connectsTo = "pane" },
	[1426] = { name = "lime_stained_glass_pane", connectsTo = "pane" },
	[1427] = { name = "pink_stained_glass_pane", connectsTo = "pane" },
	[1428] = { name = "gray_stained_glass_pane", connectsTo = "pane" },
	[1429] = { name = "light_gray_stained_glass_pane", connectsTo = "pane" },
	[1430] = { name = "cyan_stained_glass_pane", connectsTo = "pane" },
	[1431] = { name = "purple_stained_glass_pane", connectsTo = "pane" },
	[1432] = { name = "blue_stained_glass_pane", connectsTo = "pane" },
	[1433] = { name = "brown_stained_glass_pane", connectsTo = "pane" },
	[1434] = { name = "green_stained_glass_pane", connectsTo = "pane" },
	[1435] = { name = "red_stained_glass_pane", connectsTo = "pane" },
	[1436] = { name = "black_stained_glass_pane", connectsTo = "pane" },
} :: { [number]: ConnectableDef }

BlockData.MULTIPART_STATES = {
	[1152] = { name = "chiseled_bookshelf", kind = "bookshelf_slots", partCount = 52, properties = { "facing", "slot_0_occupied", "slot_1_occupied", "slot_2_occupied", "slot_3_occupied", "slot_4_occupied", "slot_5_occupied" } },
	[1156] = { name = "fire", kind = "fire", partCount = 6, properties = { "east", "north", "south", "up", "west" } },
	[1157] = { name = "soul_fire", kind = "fire", partCount = 5, properties = {  } },
	[1161] = { name = "redstone_wire", kind = "redstone_wire", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1234] = { name = "oak_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1285] = { name = "brown_mushroom_block", kind = "mushroom_block", partCount = 12, properties = { "down", "east", "north", "south", "up", "west" } },
	[1286] = { name = "red_mushroom_block", kind = "mushroom_block", partCount = 12, properties = { "down", "east", "north", "south", "up", "west" } },
	[1287] = { name = "mushroom_stem", kind = "mushroom_block", partCount = 12, properties = { "down", "east", "north", "south", "up", "west" } },
	[1288] = { name = "iron_bars", kind = "pane", partCount = 10, properties = { "east", "north", "south", "west" } },
	[1290] = { name = "glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1297] = { name = "vine", kind = "vine", partCount = 10, properties = { "east", "north", "south", "up", "west" } },
	[1298] = { name = "glow_lichen", kind = "multiface", partCount = 12, properties = { "down", "east", "north", "south", "up", "west" } },
	[1306] = { name = "nether_brick_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1310] = { name = "brewing_stand", kind = "brewing_stand", partCount = 7, properties = { "has_bottle_0", "has_bottle_1", "has_bottle_2" } },
	[1333] = { name = "cobblestone_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1334] = { name = "mossy_cobblestone_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1421] = { name = "white_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1422] = { name = "orange_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1423] = { name = "magenta_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1424] = { name = "light_blue_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1425] = { name = "yellow_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1426] = { name = "lime_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1427] = { name = "pink_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1428] = { name = "gray_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1429] = { name = "light_gray_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1430] = { name = "cyan_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1431] = { name = "purple_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1432] = { name = "blue_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1433] = { name = "brown_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1434] = { name = "green_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1435] = { name = "red_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1436] = { name = "black_stained_glass_pane", kind = "pane", partCount = 9, properties = { "east", "north", "south", "west" } },
	[1555] = { name = "spruce_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1556] = { name = "birch_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1557] = { name = "jungle_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1558] = { name = "acacia_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1559] = { name = "cherry_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1560] = { name = "dark_oak_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1561] = { name = "mangrove_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1562] = { name = "bamboo_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1572] = { name = "chorus_plant", kind = "chorus_plant", partCount = 12, properties = { "down", "east", "north", "south", "up", "west" } },
	[1707] = { name = "bamboo", kind = "bamboo", partCount = 4, properties = { "age", "leaves" } },
	[1739] = { name = "brick_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1740] = { name = "prismarine_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1741] = { name = "red_sandstone_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1742] = { name = "mossy_stone_brick_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1743] = { name = "granite_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1744] = { name = "stone_brick_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1745] = { name = "mud_brick_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1746] = { name = "nether_brick_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1747] = { name = "andesite_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1748] = { name = "red_nether_brick_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1749] = { name = "sandstone_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1750] = { name = "end_stone_brick_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1751] = { name = "diorite_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1796] = { name = "crimson_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1797] = { name = "warped_fence", kind = "fence", partCount = 5, properties = { "east", "north", "south", "west" } },
	[1814] = { name = "composter", kind = "composter", partCount = 9, properties = { "level" } },
	[1831] = { name = "blackstone_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1839] = { name = "polished_blackstone_brick_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1845] = { name = "polished_blackstone_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1892] = { name = "tuff_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1896] = { name = "polished_tuff_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1901] = { name = "tuff_brick_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[1909] = { name = "sculk_vein", kind = "multiface", partCount = 12, properties = { "down", "east", "north", "south", "up", "west" } },
	[1995] = { name = "pink_petals", kind = "flowerbed", partCount = 16, properties = { "facing", "flower_amount" } },
	[2007] = { name = "cobbled_deepslate_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[2011] = { name = "polished_deepslate_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[2015] = { name = "deepslate_tile_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
	[2019] = { name = "deepslate_brick_wall", kind = "wall", partCount = 9, properties = { "east", "north", "south", "up", "west" } },
} :: { [number]: MultipartStateDef }

function BlockData.getLootRule(id: number): BlockLootRule?
	return BlockData.BLOCK_LOOT_RULES[id]
end

function BlockData.isConnectableFence(id: number): boolean
	return BlockData.CONNECTABLE_FENCES[id] ~= nil
end

function BlockData.isConnectableWall(id: number): boolean
	return BlockData.CONNECTABLE_WALLS[id] ~= nil
end

function BlockData.isConnectablePane(id: number): boolean
	return BlockData.CONNECTABLE_PANES[id] ~= nil
end

function BlockData.getMultipartState(id: number): MultipartStateDef?
	return BlockData.MULTIPART_STATES[id]
end

return BlockData
