--!strict
-- Auto-generated from Minecraft 1.21.1 client.jar data/minecraft/recipe/*, AbstractFurnaceBlockEntity.java & PotionBrewing.java.
local GeneratedRecipeCatalog = {}

local function populateExtra(extra: { [string]: any })
	local blasting = extra.blasting :: { [number]: any }
	blasting[11] = { resultId = 202, xp = 0.1, cookTime = 100 }
	blasting[12] = { resultId = 203, xp = 0.7, cookTime = 100 }
	blasting[13] = { resultId = 204, xp = 1.0, cookTime = 100 }
	blasting[103] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[107] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[111] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[115] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[205] = { resultId = 203, xp = 0.7, cookTime = 100 }
	blasting[305] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[306] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[307] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[308] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[1029] = { resultId = 3043, xp = 1.0, cookTime = 100 }
	blasting[1030] = { resultId = 3043, xp = 1.0, cookTime = 100 }
	blasting[1031] = { resultId = 203, xp = 0.7, cookTime = 100 }
	blasting[1032] = { resultId = 202, xp = 0.1, cookTime = 100 }
	blasting[1033] = { resultId = 3043, xp = 1.0, cookTime = 100 }
	blasting[1080] = { resultId = 3037, xp = 0.2, cookTime = 100 }
	blasting[1081] = { resultId = 3037, xp = 0.2, cookTime = 100 }
	blasting[1162] = { resultId = 204, xp = 1.0, cookTime = 100 }
	blasting[1222] = { resultId = 1161, xp = 0.7, cookTime = 100 }
	blasting[1223] = { resultId = 1161, xp = 0.7, cookTime = 100 }
	blasting[1322] = { resultId = 3036, xp = 1.0, cookTime = 100 }
	blasting[1323] = { resultId = 3036, xp = 1.0, cookTime = 100 }
	blasting[1397] = { resultId = 3038, xp = 0.2, cookTime = 100 }
	blasting[1821] = { resultId = 3045, xp = 2.0, cookTime = 100 }
	blasting[1916] = { resultId = 3041, xp = 0.7, cookTime = 100 }
	blasting[1917] = { resultId = 3041, xp = 0.7, cookTime = 100 }
	blasting[3040] = { resultId = 3041, xp = 0.7, cookTime = 100 }
	blasting[3042] = { resultId = 3043, xp = 1.0, cookTime = 100 }
	blasting[3048] = { resultId = 3139, xp = 0.1, cookTime = 100 }
	blasting[3049] = { resultId = 3139, xp = 0.1, cookTime = 100 }
	blasting[3050] = { resultId = 3139, xp = 0.1, cookTime = 100 }
	blasting[3051] = { resultId = 3139, xp = 0.1, cookTime = 100 }
	blasting[3052] = { resultId = 3139, xp = 0.1, cookTime = 100 }
	blasting[3053] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[3063] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[3064] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[3065] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[3066] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[3067] = { resultId = 3139, xp = 0.1, cookTime = 100 }
	blasting[3068] = { resultId = 3139, xp = 0.1, cookTime = 100 }
	blasting[3069] = { resultId = 3139, xp = 0.1, cookTime = 100 }
	blasting[3070] = { resultId = 3139, xp = 0.1, cookTime = 100 }
	blasting[3254] = { resultId = 3276, xp = 0.1, cookTime = 100 }
	blasting[3255] = { resultId = 3139, xp = 0.1, cookTime = 100 }
	local smoking = extra.smoking :: { [number]: any }
	smoking[212] = { resultId = 213, xp = 0.35, cookTime = 100 }
	smoking[214] = { resultId = 215, xp = 0.35, cookTime = 100 }
	smoking[1364] = { resultId = 3236, xp = 0.35, cookTime = 100 }
	smoking[1658] = { resultId = 3133, xp = 0.1, cookTime = 100 }
	smoking[3102] = { resultId = 3106, xp = 0.35, cookTime = 100 }
	smoking[3103] = { resultId = 3107, xp = 0.35, cookTime = 100 }
	smoking[3134] = { resultId = 3135, xp = 0.35, cookTime = 100 }
	smoking[3248] = { resultId = 3249, xp = 0.35, cookTime = 100 }
	smoking[3261] = { resultId = 3262, xp = 0.35, cookTime = 100 }
	local campfire = extra.campfireCooking :: { [number]: any }
	campfire[212] = { resultId = 213, xp = 0.35, cookTime = 600 }
	campfire[214] = { resultId = 215, xp = 0.35, cookTime = 600 }
	campfire[1364] = { resultId = 3236, xp = 0.35, cookTime = 600 }
	campfire[1658] = { resultId = 3133, xp = 0.1, cookTime = 600 }
	campfire[3102] = { resultId = 3106, xp = 0.35, cookTime = 600 }
	campfire[3103] = { resultId = 3107, xp = 0.35, cookTime = 600 }
	campfire[3134] = { resultId = 3135, xp = 0.35, cookTime = 600 }
	campfire[3248] = { resultId = 3249, xp = 0.35, cookTime = 600 }
	campfire[3261] = { resultId = 3262, xp = 0.35, cookTime = 600 }
	local sc = extra.stonecutting :: { any }
	local function scBatch()
		table.insert(sc, { id = "andesite_slab_from_andesite_stonecutting", ingredientId = 1004, resultId = 1735, count = 2 })
		table.insert(sc, { id = "andesite_stairs_from_andesite_stonecutting", ingredientId = 1004, resultId = 1722, count = 1 })
		table.insert(sc, { id = "andesite_wall_from_andesite_stonecutting", ingredientId = 1004, resultId = 1747, count = 1 })
		table.insert(sc, { id = "blackstone_slab_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1832, count = 2 })
		table.insert(sc, { id = "blackstone_stairs_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1830, count = 1 })
		table.insert(sc, { id = "blackstone_wall_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1831, count = 1 })
		table.insert(sc, { id = "brick_slab_from_bricks_stonecutting", ingredientId = 1149, resultId = 1535, count = 2 })
		table.insert(sc, { id = "brick_stairs_from_bricks_stonecutting", ingredientId = 1149, resultId = 1300, count = 1 })
		table.insert(sc, { id = "brick_wall_from_bricks_stonecutting", ingredientId = 1149, resultId = 1739, count = 1 })
		table.insert(sc, { id = "chiseled_copper_from_copper_block_stonecutting", ingredientId = 1912, resultId = 1925, count = 4 })
		table.insert(sc, { id = "chiseled_copper_from_cut_copper_stonecutting", ingredientId = 1921, resultId = 1925, count = 1 })
		table.insert(sc, { id = "chiseled_deepslate_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2020, count = 1 })
		table.insert(sc, { id = "chiseled_nether_bricks_from_nether_bricks_stonecutting", ingredientId = 1305, resultId = 1846, count = 1 })
		table.insert(sc, { id = "chiseled_polished_blackstone_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1836, count = 1 })
		table.insert(sc, { id = "chiseled_polished_blackstone_from_polished_blackstone_stonecutting", ingredientId = 1833, resultId = 1836, count = 1 })
		table.insert(sc, { id = "chiseled_quartz_block_from_quartz_block_stonecutting", ingredientId = 1399, resultId = 1400, count = 1 })
		table.insert(sc, { id = "chiseled_red_sandstone_from_red_sandstone_stonecutting", ingredientId = 1515, resultId = 1516, count = 1 })
		table.insert(sc, { id = "chiseled_sandstone_from_sandstone_stonecutting", ingredientId = 19, resultId = 1084, count = 1 })
		table.insert(sc, { id = "chiseled_stone_bricks_from_stone_bricks_stonecutting", ingredientId = 1273, resultId = 1276, count = 1 })
		table.insert(sc, { id = "chiseled_stone_bricks_stone_from_stonecutting", ingredientId = 1, resultId = 1276, count = 1 })
		table.insert(sc, { id = "chiseled_tuff_bricks_from_polished_tuff_stonecutting", ingredientId = 1893, resultId = 1902, count = 1 })
		table.insert(sc, { id = "chiseled_tuff_bricks_from_tuff_bricks_stonecutting", ingredientId = 1898, resultId = 1902, count = 1 })
		table.insert(sc, { id = "chiseled_tuff_bricks_from_tuff_stonecutting", ingredientId = 1889, resultId = 1902, count = 1 })
		table.insert(sc, { id = "chiseled_tuff_from_tuff_stonecutting", ingredientId = 1889, resultId = 1897, count = 1 })
		table.insert(sc, { id = "cobbled_deepslate_slab_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2006, count = 2 })
		table.insert(sc, { id = "cobbled_deepslate_stairs_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2005, count = 1 })
		table.insert(sc, { id = "cobbled_deepslate_wall_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2007, count = 1 })
		table.insert(sc, { id = "cobblestone_slab_from_cobblestone_stonecutting", ingredientId = 5, resultId = 1534, count = 2 })
		table.insert(sc, { id = "cobblestone_stairs_from_cobblestone_stonecutting", ingredientId = 5, resultId = 1178, count = 1 })
		table.insert(sc, { id = "cobblestone_wall_from_cobblestone_stonecutting", ingredientId = 5, resultId = 1333, count = 1 })
		table.insert(sc, { id = "copper_grate_from_copper_block_stonecutting", ingredientId = 1912, resultId = 1970, count = 4 })
		table.insert(sc, { id = "cut_copper_from_copper_block_stonecutting", ingredientId = 1912, resultId = 1921, count = 4 })
		table.insert(sc, { id = "cut_copper_slab_from_copper_block_stonecutting", ingredientId = 1912, resultId = 1937, count = 8 })
		table.insert(sc, { id = "cut_copper_slab_from_cut_copper_stonecutting", ingredientId = 1921, resultId = 1937, count = 2 })
		table.insert(sc, { id = "cut_copper_stairs_from_copper_block_stonecutting", ingredientId = 1912, resultId = 1933, count = 4 })
		table.insert(sc, { id = "cut_copper_stairs_from_cut_copper_stonecutting", ingredientId = 1921, resultId = 1933, count = 1 })
		table.insert(sc, { id = "cut_red_sandstone_from_red_sandstone_stonecutting", ingredientId = 1515, resultId = 1517, count = 1 })
		table.insert(sc, { id = "cut_red_sandstone_slab_from_cut_red_sandstone_stonecutting", ingredientId = 1517, resultId = 1541, count = 2 })
		table.insert(sc, { id = "cut_red_sandstone_slab_from_red_sandstone_stonecutting", ingredientId = 1515, resultId = 1541, count = 2 })
		table.insert(sc, { id = "cut_sandstone_from_sandstone_stonecutting", ingredientId = 19, resultId = 1085, count = 1 })
		table.insert(sc, { id = "cut_sandstone_slab_from_cut_sandstone_stonecutting", ingredientId = 1085, resultId = 1532, count = 2 })
		table.insert(sc, { id = "cut_sandstone_slab_from_sandstone_stonecutting", ingredientId = 19, resultId = 1532, count = 2 })
		table.insert(sc, { id = "dark_prismarine_slab_from_dark_prismarine_stonecutting", ingredientId = 1449, resultId = 1455, count = 2 })
		table.insert(sc, { id = "dark_prismarine_stairs_from_dark_prismarine_stonecutting", ingredientId = 1449, resultId = 1452, count = 1 })
		table.insert(sc, { id = "deepslate_brick_slab_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2018, count = 2 })
		table.insert(sc, { id = "deepslate_brick_slab_from_deepslate_bricks_stonecutting", ingredientId = 2016, resultId = 2018, count = 2 })
		table.insert(sc, { id = "deepslate_brick_slab_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2018, count = 2 })
		table.insert(sc, { id = "deepslate_brick_stairs_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2017, count = 1 })
		table.insert(sc, { id = "deepslate_brick_stairs_from_deepslate_bricks_stonecutting", ingredientId = 2016, resultId = 2017, count = 1 })
		table.insert(sc, { id = "deepslate_brick_stairs_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2017, count = 1 })
		table.insert(sc, { id = "deepslate_brick_wall_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2019, count = 1 })
		table.insert(sc, { id = "deepslate_brick_wall_from_deepslate_bricks_stonecutting", ingredientId = 2016, resultId = 2019, count = 1 })
		table.insert(sc, { id = "deepslate_brick_wall_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2019, count = 1 })
		table.insert(sc, { id = "deepslate_bricks_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2016, count = 1 })
		table.insert(sc, { id = "deepslate_bricks_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2016, count = 1 })
		table.insert(sc, { id = "deepslate_tile_slab_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2014, count = 2 })
		table.insert(sc, { id = "deepslate_tile_slab_from_deepslate_bricks_stonecutting", ingredientId = 2016, resultId = 2014, count = 2 })
		table.insert(sc, { id = "deepslate_tile_slab_from_deepslate_tiles_stonecutting", ingredientId = 2012, resultId = 2014, count = 2 })
		table.insert(sc, { id = "deepslate_tile_slab_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2014, count = 2 })
		table.insert(sc, { id = "deepslate_tile_stairs_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2013, count = 1 })
		table.insert(sc, { id = "deepslate_tile_stairs_from_deepslate_bricks_stonecutting", ingredientId = 2016, resultId = 2013, count = 1 })
		table.insert(sc, { id = "deepslate_tile_stairs_from_deepslate_tiles_stonecutting", ingredientId = 2012, resultId = 2013, count = 1 })
		table.insert(sc, { id = "deepslate_tile_stairs_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2013, count = 1 })
		table.insert(sc, { id = "deepslate_tile_wall_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2015, count = 1 })
		table.insert(sc, { id = "deepslate_tile_wall_from_deepslate_bricks_stonecutting", ingredientId = 2016, resultId = 2015, count = 1 })
		table.insert(sc, { id = "deepslate_tile_wall_from_deepslate_tiles_stonecutting", ingredientId = 2012, resultId = 2015, count = 1 })
		table.insert(sc, { id = "deepslate_tile_wall_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2015, count = 1 })
		table.insert(sc, { id = "deepslate_tiles_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2012, count = 1 })
		table.insert(sc, { id = "deepslate_tiles_from_deepslate_bricks_stonecutting", ingredientId = 2016, resultId = 2012, count = 1 })
		table.insert(sc, { id = "deepslate_tiles_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2012, count = 1 })
		table.insert(sc, { id = "diorite_slab_from_diorite_stonecutting", ingredientId = 1002, resultId = 1738, count = 2 })
		table.insert(sc, { id = "diorite_stairs_from_diorite_stonecutting", ingredientId = 1002, resultId = 1725, count = 1 })
		table.insert(sc, { id = "diorite_wall_from_diorite_stonecutting", ingredientId = 1002, resultId = 1751, count = 1 })
		table.insert(sc, { id = "end_stone_brick_slab_from_end_stone_brick_stonecutting", ingredientId = 1577, resultId = 1731, count = 2 })
		table.insert(sc, { id = "end_stone_brick_slab_from_end_stone_stonecutting", ingredientId = 1317, resultId = 1731, count = 2 })
		table.insert(sc, { id = "end_stone_brick_stairs_from_end_stone_brick_stonecutting", ingredientId = 1577, resultId = 1717, count = 1 })
		table.insert(sc, { id = "end_stone_brick_stairs_from_end_stone_stonecutting", ingredientId = 1317, resultId = 1717, count = 1 })
		table.insert(sc, { id = "end_stone_brick_wall_from_end_stone_brick_stonecutting", ingredientId = 1577, resultId = 1750, count = 1 })
		table.insert(sc, { id = "end_stone_brick_wall_from_end_stone_stonecutting", ingredientId = 1317, resultId = 1750, count = 1 })
		table.insert(sc, { id = "end_stone_bricks_from_end_stone_stonecutting", ingredientId = 1317, resultId = 1577, count = 1 })
		table.insert(sc, { id = "exposed_chiseled_copper_from_exposed_copper_stonecutting", ingredientId = 1913, resultId = 1924, count = 4 })
		table.insert(sc, { id = "exposed_chiseled_copper_from_exposed_cut_copper_stonecutting", ingredientId = 1920, resultId = 1924, count = 1 })
		table.insert(sc, { id = "exposed_copper_grate_from_exposed_copper_stonecutting", ingredientId = 1913, resultId = 1971, count = 4 })
		table.insert(sc, { id = "exposed_cut_copper_from_exposed_copper_stonecutting", ingredientId = 1913, resultId = 1920, count = 4 })
		table.insert(sc, { id = "exposed_cut_copper_slab_from_exposed_copper_stonecutting", ingredientId = 1913, resultId = 1936, count = 8 })
		table.insert(sc, { id = "exposed_cut_copper_slab_from_exposed_cut_copper_stonecutting", ingredientId = 1920, resultId = 1936, count = 2 })
		table.insert(sc, { id = "exposed_cut_copper_stairs_from_exposed_copper_stonecutting", ingredientId = 1913, resultId = 1932, count = 4 })
		table.insert(sc, { id = "exposed_cut_copper_stairs_from_exposed_cut_copper_stonecutting", ingredientId = 1920, resultId = 1932, count = 1 })
		table.insert(sc, { id = "granite_slab_from_granite_stonecutting", ingredientId = 1000, resultId = 1734, count = 2 })
		table.insert(sc, { id = "granite_stairs_from_granite_stonecutting", ingredientId = 1000, resultId = 1721, count = 1 })
		table.insert(sc, { id = "granite_wall_from_granite_stonecutting", ingredientId = 1000, resultId = 1743, count = 1 })
		table.insert(sc, { id = "mossy_cobblestone_slab_from_mossy_cobblestone_stonecutting", ingredientId = 1153, resultId = 1730, count = 2 })
		table.insert(sc, { id = "mossy_cobblestone_stairs_from_mossy_cobblestone_stonecutting", ingredientId = 1153, resultId = 1716, count = 1 })
		table.insert(sc, { id = "mossy_cobblestone_wall_from_mossy_cobblestone_stonecutting", ingredientId = 1153, resultId = 1334, count = 1 })
		table.insert(sc, { id = "mossy_stone_brick_slab_from_mossy_stone_brick_stonecutting", ingredientId = 1274, resultId = 1728, count = 2 })
		table.insert(sc, { id = "mossy_stone_brick_stairs_from_mossy_stone_brick_stonecutting", ingredientId = 1274, resultId = 1714, count = 1 })
		table.insert(sc, { id = "mossy_stone_brick_wall_from_mossy_stone_brick_stonecutting", ingredientId = 1274, resultId = 1742, count = 1 })
		table.insert(sc, { id = "mud_brick_slab_from_mud_bricks_stonecutting", ingredientId = 1278, resultId = 1537, count = 2 })
		table.insert(sc, { id = "mud_brick_stairs_from_mud_bricks_stonecutting", ingredientId = 1278, resultId = 1302, count = 1 })
		table.insert(sc, { id = "mud_brick_wall_from_mud_bricks_stonecutting", ingredientId = 1278, resultId = 1745, count = 1 })
		table.insert(sc, { id = "nether_brick_slab_from_nether_bricks_stonecutting", ingredientId = 1305, resultId = 1538, count = 2 })
		table.insert(sc, { id = "nether_brick_stairs_from_nether_bricks_stonecutting", ingredientId = 1305, resultId = 1307, count = 1 })
		table.insert(sc, { id = "nether_brick_wall_from_nether_bricks_stonecutting", ingredientId = 1305, resultId = 1746, count = 1 })
		table.insert(sc, { id = "oxidized_chiseled_copper_from_oxidized_copper_stonecutting", ingredientId = 1915, resultId = 1922, count = 4 })
		table.insert(sc, { id = "oxidized_chiseled_copper_from_oxidized_cut_copper_stonecutting", ingredientId = 1918, resultId = 1922, count = 1 })
		table.insert(sc, { id = "oxidized_copper_grate_from_oxidized_copper_stonecutting", ingredientId = 1915, resultId = 1973, count = 4 })
		table.insert(sc, { id = "oxidized_cut_copper_from_oxidized_copper_stonecutting", ingredientId = 1915, resultId = 1918, count = 4 })
		table.insert(sc, { id = "oxidized_cut_copper_slab_from_oxidized_copper_stonecutting", ingredientId = 1915, resultId = 1934, count = 8 })
		table.insert(sc, { id = "oxidized_cut_copper_slab_from_oxidized_cut_copper_stonecutting", ingredientId = 1918, resultId = 1934, count = 2 })
		table.insert(sc, { id = "oxidized_cut_copper_stairs_from_oxidized_copper_stonecutting", ingredientId = 1915, resultId = 1930, count = 4 })
		table.insert(sc, { id = "oxidized_cut_copper_stairs_from_oxidized_cut_copper_stonecutting", ingredientId = 1918, resultId = 1930, count = 1 })
		table.insert(sc, { id = "polished_andesite_from_andesite_stonecutting", ingredientId = 1004, resultId = 1005, count = 1 })
		table.insert(sc, { id = "polished_andesite_slab_from_andesite_stonecutting", ingredientId = 1004, resultId = 1737, count = 2 })
		table.insert(sc, { id = "polished_andesite_slab_from_polished_andesite_stonecutting", ingredientId = 1005, resultId = 1737, count = 2 })
		table.insert(sc, { id = "polished_andesite_stairs_from_andesite_stonecutting", ingredientId = 1004, resultId = 1724, count = 1 })
		table.insert(sc, { id = "polished_andesite_stairs_from_polished_andesite_stonecutting", ingredientId = 1005, resultId = 1724, count = 1 })
		table.insert(sc, { id = "polished_basalt_from_basalt_stonecutting", ingredientId = 1238, resultId = 1239, count = 1 })
		table.insert(sc, { id = "polished_blackstone_brick_slab_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1837, count = 2 })
		table.insert(sc, { id = "polished_blackstone_brick_slab_from_polished_blackstone_bricks_stonecutting", ingredientId = 1834, resultId = 1837, count = 2 })
		table.insert(sc, { id = "polished_blackstone_brick_slab_from_polished_blackstone_stonecutting", ingredientId = 1833, resultId = 1837, count = 2 })
		table.insert(sc, { id = "polished_blackstone_brick_stairs_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1838, count = 1 })
		table.insert(sc, { id = "polished_blackstone_brick_stairs_from_polished_blackstone_bricks_stonecutting", ingredientId = 1834, resultId = 1838, count = 1 })
		table.insert(sc, { id = "polished_blackstone_brick_stairs_from_polished_blackstone_stonecutting", ingredientId = 1833, resultId = 1838, count = 1 })
		table.insert(sc, { id = "polished_blackstone_brick_wall_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1839, count = 1 })
		table.insert(sc, { id = "polished_blackstone_brick_wall_from_polished_blackstone_bricks_stonecutting", ingredientId = 1834, resultId = 1839, count = 1 })
		table.insert(sc, { id = "polished_blackstone_brick_wall_from_polished_blackstone_stonecutting", ingredientId = 1833, resultId = 1839, count = 1 })
		table.insert(sc, { id = "polished_blackstone_bricks_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1834, count = 1 })
		table.insert(sc, { id = "polished_blackstone_bricks_from_polished_blackstone_stonecutting", ingredientId = 1833, resultId = 1834, count = 1 })
		table.insert(sc, { id = "polished_blackstone_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1833, count = 1 })
		table.insert(sc, { id = "polished_blackstone_slab_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1842, count = 2 })
		table.insert(sc, { id = "polished_blackstone_slab_from_polished_blackstone_stonecutting", ingredientId = 1833, resultId = 1842, count = 2 })
		table.insert(sc, { id = "polished_blackstone_stairs_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1841, count = 1 })
		table.insert(sc, { id = "polished_blackstone_stairs_from_polished_blackstone_stonecutting", ingredientId = 1833, resultId = 1841, count = 1 })
		table.insert(sc, { id = "polished_blackstone_wall_from_blackstone_stonecutting", ingredientId = 1829, resultId = 1845, count = 1 })
		table.insert(sc, { id = "polished_blackstone_wall_from_polished_blackstone_stonecutting", ingredientId = 1833, resultId = 1845, count = 1 })
		table.insert(sc, { id = "polished_deepslate_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2008, count = 1 })
		table.insert(sc, { id = "polished_deepslate_slab_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2010, count = 2 })
		table.insert(sc, { id = "polished_deepslate_slab_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2010, count = 2 })
		table.insert(sc, { id = "polished_deepslate_stairs_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2009, count = 1 })
		table.insert(sc, { id = "polished_deepslate_stairs_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2009, count = 1 })
		table.insert(sc, { id = "polished_deepslate_wall_from_cobbled_deepslate_stonecutting", ingredientId = 2004, resultId = 2011, count = 1 })
		table.insert(sc, { id = "polished_deepslate_wall_from_polished_deepslate_stonecutting", ingredientId = 2008, resultId = 2011, count = 1 })
		table.insert(sc, { id = "polished_diorite_from_diorite_stonecutting", ingredientId = 1002, resultId = 1003, count = 1 })
		table.insert(sc, { id = "polished_diorite_slab_from_diorite_stonecutting", ingredientId = 1002, resultId = 1729, count = 2 })
		table.insert(sc, { id = "polished_diorite_slab_from_polished_diorite_stonecutting", ingredientId = 1003, resultId = 1729, count = 2 })
		table.insert(sc, { id = "polished_diorite_stairs_from_diorite_stonecutting", ingredientId = 1002, resultId = 1715, count = 1 })
		table.insert(sc, { id = "polished_diorite_stairs_from_polished_diorite_stonecutting", ingredientId = 1003, resultId = 1715, count = 1 })
		table.insert(sc, { id = "polished_granite_from_granite_stonecutting", ingredientId = 1000, resultId = 1001, count = 1 })
		table.insert(sc, { id = "polished_granite_slab_from_granite_stonecutting", ingredientId = 1000, resultId = 1726, count = 2 })
		table.insert(sc, { id = "polished_granite_slab_from_polished_granite_stonecutting", ingredientId = 1001, resultId = 1726, count = 2 })
		table.insert(sc, { id = "polished_granite_stairs_from_granite_stonecutting", ingredientId = 1000, resultId = 1712, count = 1 })
		table.insert(sc, { id = "polished_granite_stairs_from_polished_granite_stonecutting", ingredientId = 1001, resultId = 1712, count = 1 })
		table.insert(sc, { id = "polished_tuff_from_tuff_stonecutting", ingredientId = 1889, resultId = 1893, count = 1 })
		table.insert(sc, { id = "polished_tuff_slab_from_polished_tuff_stonecutting", ingredientId = 1893, resultId = 1894, count = 2 })
		table.insert(sc, { id = "polished_tuff_slab_from_tuff_stonecutting", ingredientId = 1889, resultId = 1894, count = 2 })
		table.insert(sc, { id = "polished_tuff_stairs_from_polished_tuff_stonecutting", ingredientId = 1893, resultId = 1895, count = 1 })
		table.insert(sc, { id = "polished_tuff_stairs_from_tuff_stonecutting", ingredientId = 1889, resultId = 1895, count = 1 })
		table.insert(sc, { id = "polished_tuff_wall_from_polished_tuff_stonecutting", ingredientId = 1893, resultId = 1896, count = 1 })
		table.insert(sc, { id = "polished_tuff_wall_from_tuff_stonecutting", ingredientId = 1889, resultId = 1896, count = 1 })
		table.insert(sc, { id = "prismarine_brick_slab_from_prismarine_stonecutting", ingredientId = 1448, resultId = 1454, count = 2 })
		table.insert(sc, { id = "prismarine_brick_stairs_from_prismarine_stonecutting", ingredientId = 1448, resultId = 1451, count = 1 })
		table.insert(sc, { id = "prismarine_slab_from_prismarine_stonecutting", ingredientId = 1447, resultId = 1453, count = 2 })
		table.insert(sc, { id = "prismarine_stairs_from_prismarine_stonecutting", ingredientId = 1447, resultId = 1450, count = 1 })
		table.insert(sc, { id = "prismarine_wall_from_prismarine_stonecutting", ingredientId = 1447, resultId = 1740, count = 1 })
		table.insert(sc, { id = "purpur_pillar_from_purpur_block_stonecutting", ingredientId = 1574, resultId = 1575, count = 1 })
		table.insert(sc, { id = "purpur_slab_from_purpur_block_stonecutting", ingredientId = 1574, resultId = 1542, count = 2 })
		table.insert(sc, { id = "purpur_stairs_from_purpur_block_stonecutting", ingredientId = 1574, resultId = 1576, count = 1 })
		table.insert(sc, { id = "quartz_bricks_from_quartz_block_stonecutting", ingredientId = 1399, resultId = 1848, count = 1 })
		table.insert(sc, { id = "quartz_pillar_from_quartz_block_stonecutting", ingredientId = 1399, resultId = 1401, count = 1 })
		table.insert(sc, { id = "quartz_slab_from_stonecutting", ingredientId = 1399, resultId = 1539, count = 2 })
		table.insert(sc, { id = "quartz_stairs_from_quartz_block_stonecutting", ingredientId = 1399, resultId = 1402, count = 1 })
		table.insert(sc, { id = "red_nether_brick_slab_from_red_nether_bricks_stonecutting", ingredientId = 1589, resultId = 1736, count = 2 })
		table.insert(sc, { id = "red_nether_brick_stairs_from_red_nether_bricks_stonecutting", ingredientId = 1589, resultId = 1723, count = 1 })
		table.insert(sc, { id = "red_nether_brick_wall_from_red_nether_bricks_stonecutting", ingredientId = 1589, resultId = 1748, count = 1 })
		table.insert(sc, { id = "red_sandstone_slab_from_red_sandstone_stonecutting", ingredientId = 1515, resultId = 1540, count = 2 })
		table.insert(sc, { id = "red_sandstone_stairs_from_red_sandstone_stonecutting", ingredientId = 1515, resultId = 1518, count = 1 })
		table.insert(sc, { id = "red_sandstone_wall_from_red_sandstone_stonecutting", ingredientId = 1515, resultId = 1741, count = 1 })
		table.insert(sc, { id = "sandstone_slab_from_sandstone_stonecutting", ingredientId = 19, resultId = 1531, count = 2 })
		table.insert(sc, { id = "sandstone_stairs_from_sandstone_stonecutting", ingredientId = 19, resultId = 1321, count = 1 })
		table.insert(sc, { id = "sandstone_wall_from_sandstone_stonecutting", ingredientId = 19, resultId = 1749, count = 1 })
		table.insert(sc, { id = "smooth_quartz_slab_from_smooth_quartz_stonecutting", ingredientId = 1545, resultId = 1733, count = 2 })
		table.insert(sc, { id = "smooth_quartz_stairs_from_smooth_quartz_stonecutting", ingredientId = 1545, resultId = 1720, count = 1 })
		table.insert(sc, { id = "smooth_red_sandstone_slab_from_smooth_red_sandstone_stonecutting", ingredientId = 1546, resultId = 1727, count = 2 })
		table.insert(sc, { id = "smooth_red_sandstone_stairs_from_smooth_red_sandstone_stonecutting", ingredientId = 1546, resultId = 1713, count = 1 })
		table.insert(sc, { id = "smooth_sandstone_slab_from_smooth_sandstone_stonecutting", ingredientId = 1544, resultId = 1732, count = 2 })
		table.insert(sc, { id = "smooth_sandstone_stairs_from_smooth_sandstone_stonecutting", ingredientId = 1544, resultId = 1719, count = 1 })
		table.insert(sc, { id = "smooth_stone_slab_from_smooth_stone_stonecutting", ingredientId = 1543, resultId = 1530, count = 2 })
		table.insert(sc, { id = "stone_brick_slab_from_stone_bricks_stonecutting", ingredientId = 1273, resultId = 1536, count = 2 })
		table.insert(sc, { id = "stone_brick_slab_from_stone_stonecutting", ingredientId = 1, resultId = 1536, count = 2 })
		table.insert(sc, { id = "stone_brick_stairs_from_stone_bricks_stonecutting", ingredientId = 1273, resultId = 1301, count = 1 })
		table.insert(sc, { id = "stone_brick_stairs_from_stone_stonecutting", ingredientId = 1, resultId = 1301, count = 1 })
		table.insert(sc, { id = "stone_brick_wall_from_stone_bricks_stonecutting", ingredientId = 1273, resultId = 1744, count = 1 })
		table.insert(sc, { id = "stone_brick_walls_from_stone_stonecutting", ingredientId = 1, resultId = 1744, count = 1 })
		table.insert(sc, { id = "stone_bricks_from_stone_stonecutting", ingredientId = 1, resultId = 1273, count = 1 })
		table.insert(sc, { id = "stone_slab_from_stone_stonecutting", ingredientId = 1, resultId = 1529, count = 2 })
		table.insert(sc, { id = "stone_stairs_from_stone_stonecutting", ingredientId = 1, resultId = 1718, count = 1 })
		table.insert(sc, { id = "tuff_brick_slab_from_polished_tuff_stonecutting", ingredientId = 1893, resultId = 1899, count = 2 })
		table.insert(sc, { id = "tuff_brick_slab_from_tuff_bricks_stonecutting", ingredientId = 1898, resultId = 1899, count = 2 })
		table.insert(sc, { id = "tuff_brick_slab_from_tuff_stonecutting", ingredientId = 1889, resultId = 1899, count = 2 })
		table.insert(sc, { id = "tuff_brick_stairs_from_polished_tuff_stonecutting", ingredientId = 1893, resultId = 1900, count = 1 })
		table.insert(sc, { id = "tuff_brick_stairs_from_tuff_bricks_stonecutting", ingredientId = 1898, resultId = 1900, count = 1 })
		table.insert(sc, { id = "tuff_brick_stairs_from_tuff_stonecutting", ingredientId = 1889, resultId = 1900, count = 1 })
		table.insert(sc, { id = "tuff_brick_wall_from_polished_tuff_stonecutting", ingredientId = 1893, resultId = 1901, count = 1 })
		table.insert(sc, { id = "tuff_brick_wall_from_tuff_bricks_stonecutting", ingredientId = 1898, resultId = 1901, count = 1 })
		table.insert(sc, { id = "tuff_brick_wall_from_tuff_stonecutting", ingredientId = 1889, resultId = 1901, count = 1 })
		table.insert(sc, { id = "tuff_bricks_from_polished_tuff_stonecutting", ingredientId = 1893, resultId = 1898, count = 1 })
		table.insert(sc, { id = "tuff_bricks_from_tuff_stonecutting", ingredientId = 1889, resultId = 1898, count = 1 })
		table.insert(sc, { id = "tuff_slab_from_tuff_stonecutting", ingredientId = 1889, resultId = 1890, count = 2 })
		table.insert(sc, { id = "tuff_stairs_from_tuff_stonecutting", ingredientId = 1889, resultId = 1891, count = 1 })
		table.insert(sc, { id = "tuff_wall_from_tuff_stonecutting", ingredientId = 1889, resultId = 1892, count = 1 })
		table.insert(sc, { id = "waxed_chiseled_copper_from_waxed_copper_block_stonecutting", ingredientId = 1938, resultId = 1929, count = 4 })
		table.insert(sc, { id = "waxed_chiseled_copper_from_waxed_cut_copper_stonecutting", ingredientId = 1945, resultId = 1929, count = 1 })
		table.insert(sc, { id = "waxed_copper_grate_from_waxed_copper_block_stonecutting", ingredientId = 1938, resultId = 1974, count = 4 })
		table.insert(sc, { id = "waxed_cut_copper_from_waxed_copper_block_stonecutting", ingredientId = 1938, resultId = 1945, count = 4 })
		table.insert(sc, { id = "waxed_cut_copper_slab_from_waxed_copper_block_stonecutting", ingredientId = 1938, resultId = 1953, count = 8 })
		table.insert(sc, { id = "waxed_cut_copper_slab_from_waxed_cut_copper_stonecutting", ingredientId = 1945, resultId = 1953, count = 2 })
		table.insert(sc, { id = "waxed_cut_copper_stairs_from_waxed_copper_block_stonecutting", ingredientId = 1938, resultId = 1949, count = 4 })
		table.insert(sc, { id = "waxed_cut_copper_stairs_from_waxed_cut_copper_stonecutting", ingredientId = 1945, resultId = 1949, count = 1 })
		table.insert(sc, { id = "waxed_exposed_chiseled_copper_from_waxed_exposed_copper_stonecutting", ingredientId = 1940, resultId = 1928, count = 4 })
		table.insert(sc, { id = "waxed_exposed_chiseled_copper_from_waxed_exposed_cut_copper_stonecutting", ingredientId = 1944, resultId = 1928, count = 1 })
		table.insert(sc, { id = "waxed_exposed_copper_grate_from_waxed_exposed_copper_stonecutting", ingredientId = 1940, resultId = 1975, count = 4 })
		table.insert(sc, { id = "waxed_exposed_cut_copper_from_waxed_exposed_copper_stonecutting", ingredientId = 1940, resultId = 1944, count = 4 })
		table.insert(sc, { id = "waxed_exposed_cut_copper_slab_from_waxed_exposed_copper_stonecutting", ingredientId = 1940, resultId = 1952, count = 8 })
		table.insert(sc, { id = "waxed_exposed_cut_copper_slab_from_waxed_exposed_cut_copper_stonecutting", ingredientId = 1944, resultId = 1952, count = 2 })
		table.insert(sc, { id = "waxed_exposed_cut_copper_stairs_from_waxed_exposed_copper_stonecutting", ingredientId = 1940, resultId = 1948, count = 4 })
		table.insert(sc, { id = "waxed_exposed_cut_copper_stairs_from_waxed_exposed_cut_copper_stonecutting", ingredientId = 1944, resultId = 1948, count = 1 })
		table.insert(sc, { id = "waxed_oxidized_chiseled_copper_from_waxed_oxidized_copper_stonecutting", ingredientId = 1941, resultId = 1926, count = 4 })
		table.insert(sc, { id = "waxed_oxidized_chiseled_copper_from_waxed_oxidized_cut_copper_stonecutting", ingredientId = 1942, resultId = 1926, count = 1 })
		table.insert(sc, { id = "waxed_oxidized_copper_grate_from_waxed_oxidized_copper_stonecutting", ingredientId = 1941, resultId = 1977, count = 4 })
		table.insert(sc, { id = "waxed_oxidized_cut_copper_from_waxed_oxidized_copper_stonecutting", ingredientId = 1941, resultId = 1942, count = 4 })
		table.insert(sc, { id = "waxed_oxidized_cut_copper_slab_from_waxed_oxidized_copper_stonecutting", ingredientId = 1941, resultId = 1950, count = 8 })
		table.insert(sc, { id = "waxed_oxidized_cut_copper_slab_from_waxed_oxidized_cut_copper_stonecutting", ingredientId = 1942, resultId = 1950, count = 2 })
		table.insert(sc, { id = "waxed_oxidized_cut_copper_stairs_from_waxed_oxidized_copper_stonecutting", ingredientId = 1941, resultId = 1946, count = 4 })
		table.insert(sc, { id = "waxed_oxidized_cut_copper_stairs_from_waxed_oxidized_cut_copper_stonecutting", ingredientId = 1942, resultId = 1946, count = 1 })
		table.insert(sc, { id = "waxed_weathered_chiseled_copper_from_waxed_weathered_copper_stonecutting", ingredientId = 1939, resultId = 1927, count = 4 })
		table.insert(sc, { id = "waxed_weathered_chiseled_copper_from_waxed_weathered_cut_copper_stonecutting", ingredientId = 1943, resultId = 1927, count = 1 })
		table.insert(sc, { id = "waxed_weathered_copper_grate_from_waxed_weathered_copper_stonecutting", ingredientId = 1939, resultId = 1976, count = 4 })
		table.insert(sc, { id = "waxed_weathered_cut_copper_from_waxed_weathered_copper_stonecutting", ingredientId = 1939, resultId = 1943, count = 4 })
		table.insert(sc, { id = "waxed_weathered_cut_copper_slab_from_waxed_weathered_copper_stonecutting", ingredientId = 1939, resultId = 1951, count = 8 })
		table.insert(sc, { id = "waxed_weathered_cut_copper_slab_from_waxed_weathered_cut_copper_stonecutting", ingredientId = 1943, resultId = 1951, count = 2 })
		table.insert(sc, { id = "waxed_weathered_cut_copper_stairs_from_waxed_weathered_copper_stonecutting", ingredientId = 1939, resultId = 1947, count = 4 })
		table.insert(sc, { id = "waxed_weathered_cut_copper_stairs_from_waxed_weathered_cut_copper_stonecutting", ingredientId = 1943, resultId = 1947, count = 1 })
		table.insert(sc, { id = "weathered_chiseled_copper_from_weathered_copper_stonecutting", ingredientId = 1914, resultId = 1923, count = 4 })
		table.insert(sc, { id = "weathered_chiseled_copper_from_weathered_cut_copper_stonecutting", ingredientId = 1919, resultId = 1923, count = 1 })
		table.insert(sc, { id = "weathered_copper_grate_from_weathered_copper_stonecutting", ingredientId = 1914, resultId = 1972, count = 4 })
		table.insert(sc, { id = "weathered_cut_copper_from_weathered_copper_stonecutting", ingredientId = 1914, resultId = 1919, count = 4 })
		table.insert(sc, { id = "weathered_cut_copper_slab_from_weathered_copper_stonecutting", ingredientId = 1914, resultId = 1935, count = 8 })
		table.insert(sc, { id = "weathered_cut_copper_slab_from_weathered_cut_copper_stonecutting", ingredientId = 1919, resultId = 1935, count = 2 })
		table.insert(sc, { id = "weathered_cut_copper_stairs_from_weathered_copper_stonecutting", ingredientId = 1914, resultId = 1931, count = 4 })
		table.insert(sc, { id = "weathered_cut_copper_stairs_from_weathered_cut_copper_stonecutting", ingredientId = 1919, resultId = 1931, count = 1 })
	end
	scBatch()
	local st = extra.smithingTransform :: { any }
	table.insert(st, { id = "netherite_axe_smithing", templateId = 3318, baseId = 112, additionId = 3044, resultId = 3058, count = 1 })
	table.insert(st, { id = "netherite_boots_smithing", templateId = 3318, baseId = 312, additionId = 3044, resultId = 3074, count = 1 })
	table.insert(st, { id = "netherite_chestplate_smithing", templateId = 3318, baseId = 310, additionId = 3044, resultId = 3072, count = 1 })
	table.insert(st, { id = "netherite_helmet_smithing", templateId = 3318, baseId = 309, additionId = 3044, resultId = 3071, count = 1 })
	table.insert(st, { id = "netherite_hoe_smithing", templateId = 3318, baseId = 3054, additionId = 3044, resultId = 3059, count = 1 })
	table.insert(st, { id = "netherite_leggings_smithing", templateId = 3318, baseId = 311, additionId = 3044, resultId = 3073, count = 1 })
	table.insert(st, { id = "netherite_pickaxe_smithing", templateId = 3318, baseId = 108, additionId = 3044, resultId = 3057, count = 1 })
	table.insert(st, { id = "netherite_shovel_smithing", templateId = 3318, baseId = 116, additionId = 3044, resultId = 3056, count = 1 })
	table.insert(st, { id = "netherite_sword_smithing", templateId = 3318, baseId = 104, additionId = 3044, resultId = 3055, count = 1 })
	local trimmableArmorIds: { number } = { 304, 3066, 3070, 308, 312, 3074, 303, 3065, 3069, 307, 311, 3073, 302, 3064, 3068, 306, 310, 3072, 301, 3063, 3067, 305, 309, 3071, 3027 }
	local trimMaterialIds: { number } = { 203, 3041, 3043, 3037, 3036, 204, 3044, 1161, 3038, 3039 }
	extra.trimmableArmorIds = trimmableArmorIds
	extra.trimMaterialIds = trimMaterialIds
	local strim = extra.smithingTrim :: { any }
	table.insert(strim, { id = "bolt_armor_trim_smithing_template_smithing_trim", patternId = "bolt", templateId = 3336, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "coast_armor_trim_smithing_template_smithing_trim", patternId = "coast", templateId = 3321, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "dune_armor_trim_smithing_template_smithing_trim", patternId = "dune", templateId = 3320, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "eye_armor_trim_smithing_template_smithing_trim", patternId = "eye", templateId = 3324, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "flow_armor_trim_smithing_template_smithing_trim", patternId = "flow", templateId = 3335, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "host_armor_trim_smithing_template_smithing_trim", patternId = "host", templateId = 3334, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "raiser_armor_trim_smithing_template_smithing_trim", patternId = "raiser", templateId = 3333, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "rib_armor_trim_smithing_template_smithing_trim", patternId = "rib", templateId = 3328, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "sentry_armor_trim_smithing_template_smithing_trim", patternId = "sentry", templateId = 3319, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "shaper_armor_trim_smithing_template_smithing_trim", patternId = "shaper", templateId = 3331, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "silence_armor_trim_smithing_template_smithing_trim", patternId = "silence", templateId = 3332, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "snout_armor_trim_smithing_template_smithing_trim", patternId = "snout", templateId = 3327, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "spire_armor_trim_smithing_template_smithing_trim", patternId = "spire", templateId = 3329, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "tide_armor_trim_smithing_template_smithing_trim", patternId = "tide", templateId = 3326, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "vex_armor_trim_smithing_template_smithing_trim", patternId = "vex", templateId = 3325, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "ward_armor_trim_smithing_template_smithing_trim", patternId = "ward", templateId = 3323, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "wayfinder_armor_trim_smithing_template_smithing_trim", patternId = "wayfinder", templateId = 3330, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	table.insert(strim, { id = "wild_armor_trim_smithing_template_smithing_trim", patternId = "wild", templateId = 3322, baseTag = "trimmable_armor", additionTag = "trim_materials", allowedBaseIds = trimmableArmorIds, allowedAdditionIds = trimMaterialIds })
	local spec = extra.specialRecipes :: { any }
	table.insert(spec, { id = "armor_dye", serializer = "crafting_special_armordye", category = "misc", kind = "armordye", description = "Dye leather armor or wolf armor using any dye items." })
	table.insert(spec, { id = "banner_duplicate", serializer = "crafting_special_bannerduplicate", category = "misc", kind = "bannerduplicate", description = "Copy an existing banner pattern onto a blank banner of the same base color." })
	table.insert(spec, { id = "book_cloning", serializer = "crafting_special_bookcloning", category = "misc", kind = "bookcloning", description = "Clone a written book with 1..8 book_and_quill copies." })
	table.insert(spec, { id = "decorated_pot", serializer = "crafting_decorated_pot", category = "misc", kind = "decorated_pot", description = "Craft a decorated pot from 4 sherds or bricks in diamond formation." })
	table.insert(spec, { id = "firework_rocket", serializer = "crafting_special_firework_rocket", category = "misc", kind = "firework_rocket", description = "Craft firework rockets from paper, 1..3 gunpowder, and optional firework stars." })
	table.insert(spec, { id = "firework_star", serializer = "crafting_special_firework_star", category = "misc", kind = "firework_star", description = "Craft firework star from gunpowder, dyes, and shape/effect modifiers." })
	table.insert(spec, { id = "firework_star_fade", serializer = "crafting_special_firework_star_fade", category = "misc", kind = "firework_star_fade", description = "Add fade colors to an existing firework star using dyes." })
	table.insert(spec, { id = "map_cloning", serializer = "crafting_special_mapcloning", category = "misc", kind = "mapcloning", description = "Clone a filled map with 1..8 empty maps." })
	table.insert(spec, { id = "map_extending", serializer = "crafting_special_mapextending", category = "misc", kind = "mapextending", description = "Zoom out a filled map surrounded by 8 paper." })
	table.insert(spec, { id = "repair_item", serializer = "crafting_special_repairitem", category = "misc", kind = "repairitem", description = "Combine two damaged tools/weapons/armor of the same item type (+5% durability)." })
	table.insert(spec, { id = "shield_decoration", serializer = "crafting_special_shielddecoration", category = "misc", kind = "shielddecoration", description = "Apply a banner design and base color onto a shield." })
	table.insert(spec, { id = "shulker_box_coloring", serializer = "crafting_special_shulkerboxcoloring", category = "misc", kind = "shulkerboxcoloring", description = "Dye any shulker box with any dye." })
	table.insert(spec, { id = "suspicious_stew", serializer = "crafting_special_suspiciousstew", category = "misc", kind = "suspiciousstew", description = "Craft suspicious stew from bowl, red/brown mushrooms, and any small flower." })
	table.insert(spec, { id = "tipped_arrow", serializer = "crafting_special_tippedarrow", category = "misc", kind = "tippedarrow", description = "Craft 8 tipped arrows from 8 arrows surrounding a lingering potion." })
	local brew = extra.brewingRecipes :: { [string]: any }
	brew.containers = { 3140, 3269, 3272 }
	brew.containerMixes = {
		{ fromItemId = 3140, ingredientId = 218, toItemId = 3269 },
		{ fromItemId = 3269, ingredientId = 3268, toItemId = 3272 },
	}
	brew.potionMixes = {
		{ fromPotion = "water", ingredientId = 3101, toPotion = "thick", isStartMix = false },
		{ fromPotion = "water", ingredientId = 1161, toPotion = "mundane", isStartMix = false },
		{ fromPotion = "water", ingredientId = 1308, toPotion = "awkward", isStartMix = false },
		{ fromPotion = "water", ingredientId = 3363, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 3363, toPotion = "wind_charged", isStartMix = true },
		{ fromPotion = "water", ingredientId = 1443, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 1443, toPotion = "oozing", isStartMix = true },
		{ fromPotion = "water", ingredientId = 1, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 1, toPotion = "infested", isStartMix = true },
		{ fromPotion = "water", ingredientId = 1106, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 1106, toPotion = "weaving", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 3239, toPotion = "night_vision", isStartMix = false },
		{ fromPotion = "night_vision", ingredientId = 1161, toPotion = "long_night_vision", isStartMix = false },
		{ fromPotion = "night_vision", ingredientId = 3143, toPotion = "invisibility", isStartMix = false },
		{ fromPotion = "long_night_vision", ingredientId = 3143, toPotion = "long_invisibility", isStartMix = false },
		{ fromPotion = "invisibility", ingredientId = 1161, toPotion = "long_invisibility", isStartMix = false },
		{ fromPotion = "water", ingredientId = 3145, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 3145, toPotion = "fire_resistance", isStartMix = true },
		{ fromPotion = "fire_resistance", ingredientId = 1161, toPotion = "long_fire_resistance", isStartMix = false },
		{ fromPotion = "water", ingredientId = 3251, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 3251, toPotion = "leaping", isStartMix = true },
		{ fromPotion = "leaping", ingredientId = 1161, toPotion = "long_leaping", isStartMix = false },
		{ fromPotion = "leaping", ingredientId = 3101, toPotion = "strong_leaping", isStartMix = false },
		{ fromPotion = "leaping", ingredientId = 3143, toPotion = "slowness", isStartMix = false },
		{ fromPotion = "long_leaping", ingredientId = 3143, toPotion = "long_slowness", isStartMix = false },
		{ fromPotion = "slowness", ingredientId = 1161, toPotion = "long_slowness", isStartMix = false },
		{ fromPotion = "slowness", ingredientId = 3101, toPotion = "strong_slowness", isStartMix = false },
		{ fromPotion = "awkward", ingredientId = 3027, toPotion = "turtle_master", isStartMix = false },
		{ fromPotion = "turtle_master", ingredientId = 1161, toPotion = "long_turtle_master", isStartMix = false },
		{ fromPotion = "turtle_master", ingredientId = 3101, toPotion = "strong_turtle_master", isStartMix = false },
		{ fromPotion = "swiftness", ingredientId = 3143, toPotion = "slowness", isStartMix = false },
		{ fromPotion = "long_swiftness", ingredientId = 3143, toPotion = "long_slowness", isStartMix = false },
		{ fromPotion = "water", ingredientId = 3128, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 3128, toPotion = "swiftness", isStartMix = true },
		{ fromPotion = "swiftness", ingredientId = 1161, toPotion = "long_swiftness", isStartMix = false },
		{ fromPotion = "swiftness", ingredientId = 3101, toPotion = "strong_swiftness", isStartMix = false },
		{ fromPotion = "awkward", ingredientId = 3105, toPotion = "water_breathing", isStartMix = false },
		{ fromPotion = "water_breathing", ingredientId = 1161, toPotion = "long_water_breathing", isStartMix = false },
		{ fromPotion = "water", ingredientId = 3147, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 3147, toPotion = "healing", isStartMix = true },
		{ fromPotion = "healing", ingredientId = 3101, toPotion = "strong_healing", isStartMix = false },
		{ fromPotion = "healing", ingredientId = 3143, toPotion = "harming", isStartMix = false },
		{ fromPotion = "strong_healing", ingredientId = 3143, toPotion = "strong_harming", isStartMix = false },
		{ fromPotion = "harming", ingredientId = 3101, toPotion = "strong_harming", isStartMix = false },
		{ fromPotion = "poison", ingredientId = 3143, toPotion = "harming", isStartMix = false },
		{ fromPotion = "long_poison", ingredientId = 3143, toPotion = "harming", isStartMix = false },
		{ fromPotion = "strong_poison", ingredientId = 3143, toPotion = "strong_harming", isStartMix = false },
		{ fromPotion = "water", ingredientId = 3142, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 3142, toPotion = "poison", isStartMix = true },
		{ fromPotion = "poison", ingredientId = 1161, toPotion = "long_poison", isStartMix = false },
		{ fromPotion = "poison", ingredientId = 3101, toPotion = "strong_poison", isStartMix = false },
		{ fromPotion = "water", ingredientId = 3138, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 3138, toPotion = "regeneration", isStartMix = true },
		{ fromPotion = "regeneration", ingredientId = 1161, toPotion = "long_regeneration", isStartMix = false },
		{ fromPotion = "regeneration", ingredientId = 3101, toPotion = "strong_regeneration", isStartMix = false },
		{ fromPotion = "water", ingredientId = 3144, toPotion = "mundane", isStartMix = true },
		{ fromPotion = "awkward", ingredientId = 3144, toPotion = "strength", isStartMix = true },
		{ fromPotion = "strength", ingredientId = 1161, toPotion = "long_strength", isStartMix = false },
		{ fromPotion = "strength", ingredientId = 3101, toPotion = "strong_strength", isStartMix = false },
		{ fromPotion = "water", ingredientId = 3143, toPotion = "weakness", isStartMix = false },
		{ fromPotion = "weakness", ingredientId = 1161, toPotion = "long_weakness", isStartMix = false },
		{ fromPotion = "awkward", ingredientId = 3300, toPotion = "slow_falling", isStartMix = false },
		{ fromPotion = "slow_falling", ingredientId = 1161, toPotion = "long_slow_falling", isStartMix = false },
	}
end

GeneratedRecipeCatalog.populateExtra = populateExtra

function GeneratedRecipeCatalog.populate(recipes: { any }, smelting: { [number]: any }, fuelTicks: { [number]: number }, extra: { [string]: any }?)
	local function recBatch1()
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1011, 0, 1011, 1011, 1011, 1011 }, result = { itemId = 3017, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 1011, 1011, 1011, 1011, 1011, 1011 }, result = { itemId = 1566, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1011, 201, 1011, 1011, 201, 1011 }, result = { itemId = 1558, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1011, 201, 201, 1011, 201 }, result = { itemId = 1550, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1047, 1047, 1047, 1047, 1047, 1047 }, result = { itemId = 1191, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1011, 1011 }, result = { itemId = 1217, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1011, 1011, 1011, 1011, 1011, 1011, 0, 201, 0 }, result = { itemId = 1169, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1011, 1011, 1011 }, result = { itemId = 1523, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1011, 0, 0, 1011, 1011, 0, 1011, 1011, 1011 }, result = { itemId = 1437, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1011, 1011, 1011, 1011, 1011, 1011 }, result = { itemId = 1268, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1037, 1037, 1037, 1037 }, result = { itemId = 1057, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 201, 203, 203, 1224, 203, 203, 201, 203 }, result = { itemId = 1403, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3039, 3039, 3039, 3039 }, result = { itemId = 1883, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1004, 1004, 1004 }, result = { itemId = 1735, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1004, 0, 0, 1004, 1004, 0, 1004, 1004, 1004 }, result = { itemId = 1722, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1004, 1004, 1004, 1004, 1004, 1004 }, result = { itemId = 1747, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1148, 1148, 1148, 0, 203, 0, 203, 203, 203 }, result = { itemId = 1388, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 201, 201, 201, 0, 201, 0, 201, 1530, 201 }, result = { itemId = 3253, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 3075, 201, 3061 }, result = { itemId = 3034, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 1015, 1015, 1015, 1015, 1015, 1015 }, result = { itemId = 1570, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1015, 201, 1015, 1015, 201, 1015 }, result = { itemId = 1562, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1015, 201, 201, 1015, 201 }, result = { itemId = 1554, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1052, 1052, 1052, 1052, 1052, 1052 }, result = { itemId = 1198, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1527, 1527 }, result = { itemId = 1016, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1016, 1016, 1016 }, result = { itemId = 1528, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1016, 0, 0, 1016, 1016, 0, 1016, 1016, 1016 }, result = { itemId = 1442, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1015, 1015 }, result = { itemId = 1221, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1015, 0, 1015, 1015, 1015, 1015 }, result = { itemId = 3025, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1015, 1015, 1015, 1015, 1015, 1015, 0, 201, 0 }, result = { itemId = 1174, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1015, 1015, 1015 }, result = { itemId = 1527, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1015, 0, 0, 1015, 1015, 0, 1015, 1015, 1015 }, result = { itemId = 1441, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1015, 1015, 1015, 1015, 1015, 1015 }, result = { itemId = 1272, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 1519, 4, 4, 0, 4, 4, 1519, 4 }, result = { itemId = 1754, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3240, 14, 1154, 1154, 1154 }, result = { itemId = 1332, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 4, 4, 3314, 3314, 3314, 4, 4, 4 }, result = { itemId = 1817, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1009, 0, 1009, 1009, 1009, 1009 }, result = { itemId = 3013, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 1009, 1009, 1009, 1009, 1009, 1009 }, result = { itemId = 1564, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1009, 201, 1009, 1009, 201, 1009 }, result = { itemId = 1556, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1009, 201, 201, 1009, 201 }, result = { itemId = 1548, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1045, 1045, 1045, 1045, 1045, 1045 }, result = { itemId = 1190, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1009, 1009 }, result = { itemId = 1215, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1009, 1009, 1009, 1009, 1009, 1009, 0, 201, 0 }, result = { itemId = 1168, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1009, 1009, 1009 }, result = { itemId = 1521, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1009, 0, 0, 1009, 1009, 0, 1009, 1009, 1009 }, result = { itemId = 1329, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1009, 1009, 1009, 1009, 1009, 1009 }, result = { itemId = 1266, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1035, 1035, 1035, 1035 }, result = { itemId = 1055, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1129, 1129, 1129, 1129, 1129, 1129, 0, 201, 0 }, result = { itemId = 1498, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1129, 1129, 1129, 4, 4, 4 }, result = { itemId = 1102, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1129, 1129 }, result = { itemId = 1473, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3125, 14, 14, 14, 14 }, result = { itemId = 1263, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1263, 1263, 1263, 1263, 1263, 1263 }, result = { itemId = 1436, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3125, 1290, 1290, 1290, 1290 }, result = { itemId = 1436, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3125, 1474, 1474, 1474, 1474 }, result = { itemId = 1420, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1829, 1829, 1829 }, result = { itemId = 1832, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1829, 0, 0, 1829, 1829, 0, 1829, 1829, 1829 }, result = { itemId = 1830, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1829, 1829, 1829, 1829, 1829, 1829 }, result = { itemId = 1831, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 203, 203, 203, 16, 203, 1543, 1543, 1543 }, result = { itemId = 1756, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1125, 1125, 1125, 1125, 1125, 1125, 0, 201, 0 }, result = { itemId = 1494, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1125, 1125, 1125, 4, 4, 4 }, result = { itemId = 1098, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1125, 1125 }, result = { itemId = 1469, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3121, 14, 14, 14, 14 }, result = { itemId = 1259, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1259, 1259, 1259, 1259, 1259, 1259 }, result = { itemId = 1432, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3121, 1290, 1290, 1290, 1290 }, result = { itemId = 1432, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3121, 1474, 1474, 1474, 1474 }, result = { itemId = 1416, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3336, 204, 204, 1912, 204, 204, 204, 204 }, result = { itemId = 3336, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3126, 3126, 3126, 3126, 3126, 3126, 3126, 3126, 3126 }, result = { itemId = 1590, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 4, 4, 3092, 3092, 3092, 4, 4, 4 }, result = { itemId = 1151, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 201, 1326, 201, 0, 1326, 0, 201, 1326 }, result = { itemId = 3033, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 4, 0, 4, 0, 4, 0 }, result = { itemId = 3032, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 3062, 3062, 3062 }, result = { itemId = 211, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 0, 3137, 0, 5, 5, 5 }, result = { itemId = 1310, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1149, 1149, 1149 }, result = { itemId = 1535, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1149, 0, 0, 1149, 1149, 0, 1149, 1149, 1149 }, result = { itemId = 1300, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1149, 1149, 1149, 1149, 1149, 1149 }, result = { itemId = 1739, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3089, 3089, 3089, 3089 }, result = { itemId = 1149, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1126, 1126, 1126, 1126, 1126, 1126, 0, 201, 0 }, result = { itemId = 1495, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1126, 1126, 1126, 4, 4, 4 }, result = { itemId = 1099, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1126, 1126 }, result = { itemId = 1470, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3122, 14, 14, 14, 14 }, result = { itemId = 1260, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1260, 1260, 1260, 1260, 1260, 1260 }, result = { itemId = 1433, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3122, 1290, 1290, 1290, 1290 }, result = { itemId = 1433, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3122, 1474, 1474, 1474, 1474 }, result = { itemId = 1417, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 3061, 3041, 201 }, result = { itemId = 3317, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 203, 0, 203, 0, 203, 0 }, result = { itemId = 3078, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3082, 3082, 3082, 3128, 3094, 3128, 3062, 3062, 3062 }, result = { itemId = 1246, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 0, 3039, 0, 3039, 1906, 3039 }, result = { itemId = 1907, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 201, 0, 201, 202, 201, 6, 6, 6 }, result = { itemId = 1766, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1326, 3314 }, result = { itemId = 1849, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3098, 0, 0, 1363 }, result = { itemId = 3006, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 3091, 3091, 4, 4, 4, 4 }, result = { itemId = 1757, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 0, 203, 203, 0, 203, 203, 203, 203 }, result = { itemId = 1311, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 3276, 203, 3276 }, result = { itemId = 1289, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1012, 0, 1012, 1012, 1012, 1012 }, result = { itemId = 3019, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 1012, 1012, 1012, 1012, 1012, 1012 }, result = { itemId = 1567, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1012, 201, 1012, 1012, 201, 1012 }, result = { itemId = 1559, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1012, 201, 201, 1012, 201 }, result = { itemId = 1551, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1048, 1048, 1048, 1048, 1048, 1048 }, result = { itemId = 1192, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1012, 1012 }, result = { itemId = 1218, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1012, 1012, 1012, 1012, 1012, 1012, 0, 201, 0 }, result = { itemId = 1170, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1012, 1012, 1012 }, result = { itemId = 1524, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1012, 0, 0, 1012, 1012, 0, 1012, 1012, 1012 }, result = { itemId = 1438, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1012, 1012, 1012, 1012, 1012, 1012 }, result = { itemId = 1269, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1038, 1038, 1038, 1038 }, result = { itemId = 1058, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 4, 4, 4, 0, 4, 4, 4, 4 }, result = { itemId = 1160, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 4, 4, 1519, 1519, 1519, 4, 4, 4 }, result = { itemId = 1152, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1937, 1937 }, result = { itemId = 1925, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 2006, 2006 }, result = { itemId = 2020, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1538, 1538 }, result = { itemId = 1846, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1842, 1842 }, result = { itemId = 1836, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1539, 1539 }, result = { itemId = 1400, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1540, 1540 }, result = { itemId = 1516, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1531, 1531 }, result = { itemId = 1084, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1536, 1536 }, result = { itemId = 1276, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1890, 1890 }, result = { itemId = 1897, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1899, 1899 }, result = { itemId = 1902, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3090, 3090, 3090, 3090 }, result = { itemId = 1231, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 3043, 0, 3043, 1161, 3043, 0, 3043, 0 }, result = { itemId = 3099, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 202, 202, 202, 202, 202, 202, 202, 202, 202 }, result = { itemId = 1475, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3, 9, 9, 3 }, result = { itemId = 1006, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3321, 204, 204, 5, 204, 204, 204, 204 }, result = { itemId = 3321, count = 2 } })
	end
	recBatch1()
	local function recBatch2()
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 2004, 2004, 2004 }, result = { itemId = 2006, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 2004, 0, 0, 2004, 2004, 0, 2004, 2004, 2004 }, result = { itemId = 2005, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 2004, 2004, 2004, 2004, 2004, 2004 }, result = { itemId = 2007, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 5, 5, 5 }, result = { itemId = 1534, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 5, 0, 0, 5, 5, 0, 5, 5, 5 }, result = { itemId = 1178, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 5, 5, 5, 5, 5, 5 }, result = { itemId = 1333, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1224, 0, 1224, 3038, 1224, 1, 1, 1 }, result = { itemId = 1394, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 203, 0, 203, 1161, 203, 0, 203, 0 }, result = { itemId = 3095, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1519, 0, 1519, 1519, 0, 1519, 1519, 1519, 1519 }, result = { itemId = 1814, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3301, 3301, 3301, 3301, 3302, 3301, 3301, 3301, 3301 }, result = { itemId = 1705, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 3062, 1320, 3062 }, result = { itemId = 3129, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3041, 3041, 3041, 3041, 3041, 3041, 3041, 3041, 3041 }, result = { itemId = 1912, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1912, 0, 1912, 3137, 1912, 0, 1161, 0 }, result = { itemId = 1978, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 3041, 3041, 3041, 3041, 3041, 3041 }, result = { itemId = 1954, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1912, 0, 1912, 0, 1912, 0, 1912, 0 }, result = { itemId = 1970, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 3041, 3041, 3041, 3041, 3041, 3041 }, result = { itemId = 1962, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 203, 203, 203, 15, 203, 1161, 1404, 1161 }, result = { itemId = 2036, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 4, 4, 4, 4 }, result = { itemId = 15, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 1790, 1790, 1790, 1790, 1790, 1790 }, result = { itemId = 1806, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1790, 201, 1790, 1790, 201, 1790 }, result = { itemId = 1796, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1790, 201, 201, 1790, 201 }, result = { itemId = 1800, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1779, 1779, 1779, 1779, 1779, 1779 }, result = { itemId = 1195, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1778, 1778, 1778, 1778 }, result = { itemId = 1780, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1790, 1790 }, result = { itemId = 1794, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1790, 1790, 1790, 1790, 1790, 1790, 0, 201, 0 }, result = { itemId = 1808, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1790, 1790, 1790 }, result = { itemId = 1792, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1790, 0, 0, 1790, 1790, 0, 1790, 1790, 1790 }, result = { itemId = 1802, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1790, 1790, 1790, 1790, 1790, 1790 }, result = { itemId = 1798, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 201, 203, 201, 1326, 1325, 1326, 0, 201, 0 }, result = { itemId = 3303, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1912, 1912, 1912, 1912 }, result = { itemId = 1921, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1921, 1921, 1921 }, result = { itemId = 1937, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1921, 0, 0, 1921, 1921, 0, 1921, 1921, 1921 }, result = { itemId = 1933, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1515, 1515, 1515, 1515 }, result = { itemId = 1517, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1517, 1517, 1517 }, result = { itemId = 1541, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 19, 19, 19, 19 }, result = { itemId = 1085, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1085, 1085, 1085 }, result = { itemId = 1532, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1123, 1123, 1123, 1123, 1123, 1123, 0, 201, 0 }, result = { itemId = 1492, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1123, 1123, 1123, 4, 4, 4 }, result = { itemId = 1096, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1123, 1123 }, result = { itemId = 1467, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3119, 14, 14, 14, 14 }, result = { itemId = 1257, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1257, 1257, 1257, 1257, 1257, 1257 }, result = { itemId = 1430, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3119, 1290, 1290, 1290, 1290 }, result = { itemId = 1430, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3119, 1474, 1474, 1474, 1474 }, result = { itemId = 1414, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1013, 0, 1013, 1013, 1013, 1013 }, result = { itemId = 3021, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 1013, 1013, 1013, 1013, 1013, 1013 }, result = { itemId = 1568, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1013, 201, 1013, 1013, 201, 1013 }, result = { itemId = 1560, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1013, 201, 201, 1013, 201 }, result = { itemId = 1552, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1049, 1049, 1049, 1049, 1049, 1049 }, result = { itemId = 1194, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1013, 1013 }, result = { itemId = 1219, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1013, 1013, 1013, 1013, 1013, 1013, 0, 201, 0 }, result = { itemId = 1172, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1013, 1013, 1013 }, result = { itemId = 1525, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1013, 0, 0, 1013, 1013, 0, 1013, 1013, 1013 }, result = { itemId = 1439, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1013, 1013, 1013, 1013, 1013, 1013 }, result = { itemId = 1270, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1039, 1039, 1039, 1039 }, result = { itemId = 1059, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3246, 3246, 3246, 3246, 3125, 3246, 3246, 3246, 3246 }, result = { itemId = 1449, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1449, 1449, 1449 }, result = { itemId = 1455, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1449, 0, 0, 1449, 1449, 0, 1449, 1449, 1449 }, result = { itemId = 1452, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 3038, 3038, 3038, 1519, 1519, 1519 }, result = { itemId = 1395, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 3089, 0, 3089, 0, 3089, 0, 3089, 0 }, result = { itemId = 2035, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 2016, 2016, 2016 }, result = { itemId = 2018, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 2016, 0, 0, 2016, 2016, 0, 2016, 2016, 2016 }, result = { itemId = 2017, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 2016, 2016, 2016, 2016, 2016, 2016 }, result = { itemId = 2019, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 2008, 2008, 2008, 2008 }, result = { itemId = 2016, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 2012, 2012, 2012 }, result = { itemId = 2014, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 2012, 0, 0, 2012, 2012, 0, 2012, 2012, 2012 }, result = { itemId = 2013, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 2012, 2012, 2012, 2012, 2012, 2012 }, result = { itemId = 2015, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 2016, 2016, 2016, 2016 }, result = { itemId = 2012, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 0, 203, 203, 1211, 203, 203, 1161, 203 }, result = { itemId = 1104, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 204, 204, 204, 201, 0, 201 }, result = { itemId = 112, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 204, 204, 204, 204, 204, 204, 204, 204 }, result = { itemId = 1163, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 204, 0, 204, 204, 0, 204 }, result = { itemId = 312, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 0, 204, 204, 204, 204, 204, 204, 204 }, result = { itemId = 310, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 204, 204, 204, 204, 0, 204 }, result = { itemId = 309, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 204, 204, 0, 201, 0, 201 }, result = { itemId = 3054, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 204, 204, 204, 0, 204, 204, 0, 204 }, result = { itemId = 311, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 204, 204, 0, 201, 0, 0, 201, 0 }, result = { itemId = 108, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 204, 201, 201 }, result = { itemId = 116, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 204, 204, 201 }, result = { itemId = 104, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 5, 3038, 3038, 5 }, result = { itemId = 1002, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1002, 1002, 1002 }, result = { itemId = 1738, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1002, 0, 0, 1002, 1002, 0, 1002, 1002, 1002 }, result = { itemId = 1725, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1002, 1002, 1002, 1002, 1002, 1002 }, result = { itemId = 1751, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 5, 5, 5, 5, 3033, 5, 5, 1161, 5 }, result = { itemId = 1083, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3133, 3133, 3133, 3133, 3133, 3133, 3133, 3133, 3133 }, result = { itemId = 1660, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1987, 1987, 1987, 1987 }, result = { itemId = 1988, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 5, 5, 5, 5, 0, 5, 5, 1161, 5 }, result = { itemId = 1404, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3320, 204, 204, 19, 204, 204, 204, 204 }, result = { itemId = 3320, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3036, 3036, 3036, 3036, 3036, 3036, 3036, 3036, 3036 }, result = { itemId = 1327, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 3092, 0, 204, 1154, 204, 1154, 1154, 1154 }, result = { itemId = 1309, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3146, 14, 14, 3138, 14 }, result = { itemId = 3263, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 3137, 3265 }, result = { itemId = 1571, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1577, 1577, 1577 }, result = { itemId = 1731, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1577, 0, 0, 1577, 1577, 0, 1577, 1577, 1577 }, result = { itemId = 1717, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1577, 1577, 1577, 1577, 1577, 1577 }, result = { itemId = 1750, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1317, 1317, 1317, 1317 }, result = { itemId = 1577, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1154, 1154, 1154, 1154, 3146, 1154, 1154, 1154, 1154 }, result = { itemId = 1324, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1936, 1936 }, result = { itemId = 1924, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1913, 0, 1913, 3137, 1913, 0, 1161, 0 }, result = { itemId = 1979, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1913, 0, 1913, 0, 1913, 0, 1913, 0 }, result = { itemId = 1971, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1913, 1913, 1913, 1913 }, result = { itemId = 1920, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1920, 1920, 1920 }, result = { itemId = 1936, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1920, 0, 0, 1920, 1920, 0, 1920, 1920, 1920 }, result = { itemId = 1932, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3324, 204, 204, 1317, 204, 204, 204, 204 }, result = { itemId = 3324, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 0, 201, 0, 201, 1326, 201, 0, 1326 }, result = { itemId = 3098, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 3075, 3075, 4, 4, 4, 4 }, result = { itemId = 1758, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3335, 204, 204, 3363, 204, 204, 204, 204 }, result = { itemId = 3335, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 3089, 0, 3089, 0, 3089, 0 }, result = { itemId = 1335, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 5, 5, 5, 5, 0, 5, 5, 5, 5 }, result = { itemId = 16, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 14, 0, 14, 0, 14, 0 }, result = { itemId = 3141, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 14, 14, 14, 14, 14, 14 }, result = { itemId = 1290, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3139, 3139, 3139, 3139, 3132, 3139, 3139, 3139, 3139 }, result = { itemId = 3147, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3101, 3101, 3101, 3101 }, result = { itemId = 1242, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3043, 3043, 3043, 3043, 3043, 3043, 3043, 3043, 3043 }, result = { itemId = 1147, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3139, 3139, 3139, 3139, 3139, 3139, 3139, 3139, 3139 }, result = { itemId = 3043, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3043, 3043, 3043, 3043, 210, 3043, 3043, 3043, 3043 }, result = { itemId = 217, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 3043, 3043, 3043, 201, 0, 201 }, result = { itemId = 3051, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 3043, 0, 3043, 3043, 0, 3043 }, result = { itemId = 3070, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3139, 3139, 3139, 3139, 1363, 3139, 3139, 3139, 3139 }, result = { itemId = 3239, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3043, 0, 3043, 3043, 3043, 3043, 3043, 3043, 3043 }, result = { itemId = 3068, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 3043, 3043, 3043, 3043, 0, 3043 }, result = { itemId = 3067, count = 1 } })
	end
	recBatch2()
	local function recBatch3()
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 3043, 3043, 0, 201, 0, 201 }, result = { itemId = 3052, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3043, 3043, 3043, 3043, 0, 3043, 3043, 0, 3043 }, result = { itemId = 3069, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3043, 3043, 3043, 0, 201, 0, 0, 201, 0 }, result = { itemId = 3050, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 3043, 201, 201 }, result = { itemId = 3049, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 3043, 3043, 201 }, result = { itemId = 3048, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1000, 1000, 1000 }, result = { itemId = 1734, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1000, 0, 0, 1000, 1000, 0, 1000, 1000, 1000 }, result = { itemId = 1721, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1000, 1000, 1000, 1000, 1000, 1000 }, result = { itemId = 1743, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1121, 1121, 1121, 1121, 1121, 1121, 0, 201, 0 }, result = { itemId = 1490, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1121, 1121, 1121, 4, 4, 4 }, result = { itemId = 1094, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1121, 1121 }, result = { itemId = 1465, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3117, 14, 14, 14, 14 }, result = { itemId = 1255, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1255, 1255, 1255, 1255, 1255, 1255 }, result = { itemId = 1428, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3117, 1290, 1290, 1290, 1290 }, result = { itemId = 1428, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3117, 1474, 1474, 1474, 1474 }, result = { itemId = 1412, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1127, 1127, 1127, 1127, 1127, 1127, 0, 201, 0 }, result = { itemId = 1496, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1127, 1127, 1127, 4, 4, 4 }, result = { itemId = 1100, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1127, 1127 }, result = { itemId = 1471, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3123, 14, 14, 14, 14 }, result = { itemId = 1261, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1261, 1261, 1261, 1261, 1261, 1261 }, result = { itemId = 1434, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3123, 1290, 1290, 1290, 1290 }, result = { itemId = 1434, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3123, 1474, 1474, 1474, 1474 }, result = { itemId = 1418, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1529, 201, 4, 0, 4 }, result = { itemId = 1759, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 203, 203 }, result = { itemId = 1393, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3315, 3315, 3315, 3315 }, result = { itemId = 1818, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3314, 3314, 3314, 3314 }, result = { itemId = 1819, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 0, 203, 203, 1160, 203, 0, 203, 0 }, result = { itemId = 1398, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3334, 204, 204, 1474, 204, 204, 204, 204 }, result = { itemId = 3334, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 203, 203, 203, 201, 0, 201 }, result = { itemId = 111, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 203, 203, 203, 203, 203, 203 }, result = { itemId = 1288, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 203, 203, 203, 203, 203, 203, 203, 203 }, result = { itemId = 1148, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 203, 0, 203, 203, 0, 203 }, result = { itemId = 308, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 0, 203, 203, 203, 203, 203, 203, 203 }, result = { itemId = 306, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 203, 203, 203, 203, 203, 203 }, result = { itemId = 1212, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 203, 203, 203, 203, 0, 203 }, result = { itemId = 305, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 203, 203, 0, 201, 0, 201 }, result = { itemId = 3053, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3276, 3276, 3276, 3276, 3276, 3276, 3276, 3276, 3276 }, result = { itemId = 203, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 203, 203, 203, 0, 203, 203, 0, 203 }, result = { itemId = 307, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 203, 203, 0, 201, 0, 0, 201, 0 }, result = { itemId = 107, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 203, 201, 201 }, result = { itemId = 115, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 203, 203, 201 }, result = { itemId = 103, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 203, 203, 203, 203 }, result = { itemId = 1446, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 201, 201, 201, 201, 206, 201, 201, 201, 201 }, result = { itemId = 3234, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1244, 17 }, result = { itemId = 1245, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 4, 4, 4, 204, 4, 4, 4, 4 }, result = { itemId = 1233, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1010, 0, 1010, 1010, 1010, 1010 }, result = { itemId = 3015, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 1010, 1010, 1010, 1010, 1010, 1010 }, result = { itemId = 1565, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1010, 201, 1010, 1010, 201, 1010 }, result = { itemId = 1557, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1010, 201, 201, 1010, 201 }, result = { itemId = 1549, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1046, 1046, 1046, 1046, 1046, 1046 }, result = { itemId = 1193, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1010, 1010 }, result = { itemId = 1216, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1010, 1010, 1010, 1010, 1010, 1010, 0, 201, 0 }, result = { itemId = 1171, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1010, 1010, 1010 }, result = { itemId = 1522, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1010, 0, 0, 1010, 1010, 0, 1010, 1010, 1010 }, result = { itemId = 1330, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1010, 1010, 1010, 1010, 1010, 1010 }, result = { itemId = 1267, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1036, 1036, 1036, 1036 }, result = { itemId = 1056, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 201, 0, 201, 201, 201, 201, 201, 0, 201 }, result = { itemId = 1176, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3276, 3276, 3276, 3276, 17, 3276, 3276, 3276, 3276 }, result = { itemId = 1764, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3037, 3037, 3037, 3037, 3037, 3037, 3037, 3037, 3037 }, result = { itemId = 1082, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1326, 1326, 0, 1326, 3093, 0, 0, 0, 1326 }, result = { itemId = 3258, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3252, 3252, 3252, 3252 }, result = { itemId = 206, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 206, 0, 206, 206, 0, 206 }, result = { itemId = 304, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 206, 0, 206, 206, 206, 206, 206, 206, 206 }, result = { itemId = 302, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 206, 206, 206, 206, 0, 206 }, result = { itemId = 301, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 206, 0, 206, 206, 206, 206, 206, 0, 206 }, result = { itemId = 3257, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 206, 206, 206, 206, 0, 206, 206, 0, 206 }, result = { itemId = 303, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1519, 1519, 1519, 0, 1151, 0, 0, 1519, 0 }, result = { itemId = 1760, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 201, 5 }, result = { itemId = 1210, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1117, 1117, 1117, 1117, 1117, 1117, 0, 201, 0 }, result = { itemId = 1486, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1117, 1117, 1117, 4, 4, 4 }, result = { itemId = 1090, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1117, 1117 }, result = { itemId = 1461, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3113, 14, 14, 14, 14 }, result = { itemId = 1251, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1251, 1251, 1251, 1251, 1251, 1251 }, result = { itemId = 1424, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3113, 1290, 1290, 1290, 1290 }, result = { itemId = 1424, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3113, 1474, 1474, 1474, 1474 }, result = { itemId = 1408, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1122, 1122, 1122, 1122, 1122, 1122, 0, 201, 0 }, result = { itemId = 1491, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1122, 1122, 1122, 4, 4, 4 }, result = { itemId = 1095, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1122, 1122 }, result = { itemId = 1466, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3118, 14, 14, 14, 14 }, result = { itemId = 1256, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1256, 1256, 1256, 1256, 1256, 1256 }, result = { itemId = 1429, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3118, 1290, 1290, 1290, 1290 }, result = { itemId = 1429, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3118, 1474, 1474, 1474, 1474 }, result = { itemId = 1413, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 3043, 3043 }, result = { itemId = 1392, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 3041, 3041, 3041 }, result = { itemId = 1986, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1119, 1119, 1119, 1119, 1119, 1119, 0, 201, 0 }, result = { itemId = 1488, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1119, 1119, 1119, 4, 4, 4 }, result = { itemId = 1092, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1119, 1119 }, result = { itemId = 1463, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3115, 14, 14, 14, 14 }, result = { itemId = 1253, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1253, 1253, 1253, 1253, 1253, 1253 }, result = { itemId = 1426, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3115, 1290, 1290, 1290, 1290 }, result = { itemId = 1426, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3115, 1474, 1474, 1474, 1474 }, result = { itemId = 1410, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1276, 1276, 1276, 1276, 3044, 1276, 1276, 1276, 1276 }, result = { itemId = 1828, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1326, 1326, 4, 4 }, result = { itemId = 1753, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 0, 2039, 0, 0, 3363, 0 }, result = { itemId = 3233, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1116, 1116, 1116, 1116, 1116, 1116, 0, 201, 0 }, result = { itemId = 1485, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1116, 1116, 1116, 4, 4, 4 }, result = { itemId = 1089, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1116, 1116 }, result = { itemId = 1460, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3112, 14, 14, 14, 14 }, result = { itemId = 1250, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1250, 1250, 1250, 1250, 1250, 1250 }, result = { itemId = 1423, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3112, 1290, 1290, 1290, 1290 }, result = { itemId = 1423, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3112, 1474, 1474, 1474, 1474 }, result = { itemId = 1407, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3145, 3145, 3145, 3145 }, result = { itemId = 1587, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1014, 0, 1014, 1014, 1014, 1014 }, result = { itemId = 3023, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 1014, 1014, 1014, 1014, 1014, 1014 }, result = { itemId = 1569, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1014, 201, 1014, 1014, 201, 1014 }, result = { itemId = 1561, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1014, 201, 201, 1014, 201 }, result = { itemId = 1553, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1051, 1051, 1051, 1051, 1051, 1051 }, result = { itemId = 1197, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1014, 1014 }, result = { itemId = 1220, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1014, 1014, 1014, 1014, 1014, 1014, 0, 201, 0 }, result = { itemId = 1173, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1014, 1014, 1014 }, result = { itemId = 1526, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1014, 0, 0, 1014, 1014, 0, 1014, 1014, 1014 }, result = { itemId = 1440, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1014, 1014, 1014, 1014, 1014, 1014 }, result = { itemId = 1271, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1040, 1040, 1040, 1040 }, result = { itemId = 1060, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3091, 3091, 3091, 3091, 3095, 3091, 3091, 3091, 3091 }, result = { itemId = 3238, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 203, 0, 203, 203, 203, 203 }, result = { itemId = 3001, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1996, 1996 }, result = { itemId = 1994, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1153, 1153, 1153 }, result = { itemId = 1730, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1153, 0, 0, 1153, 1153, 0, 1153, 1153, 1153 }, result = { itemId = 1716, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1153, 1153, 1153, 1153, 1153, 1153 }, result = { itemId = 1334, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1274, 1274, 1274 }, result = { itemId = 1728, count = 6 } })
	end
	recBatch3()
	local function recBatch4()
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1274, 0, 0, 1274, 1274, 0, 1274, 1274, 1274 }, result = { itemId = 1714, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1274, 1274, 1274, 1274, 1274, 1274 }, result = { itemId = 1742, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1278, 1278, 1278 }, result = { itemId = 1537, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1278, 0, 0, 1278, 1278, 0, 1278, 1278, 1278 }, result = { itemId = 1302, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1278, 1278, 1278, 1278, 1278, 1278 }, result = { itemId = 1745, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1277, 1277, 1277, 1277 }, result = { itemId = 1278, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1305, 3245, 1305, 1305, 3245, 1305 }, result = { itemId = 1306, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1305, 1305, 1305 }, result = { itemId = 1538, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1305, 0, 0, 1305, 1305, 0, 1305, 1305, 1305 }, result = { itemId = 1307, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1305, 1305, 1305, 1305, 1305, 1305 }, result = { itemId = 1746, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3245, 3245, 3245, 3245 }, result = { itemId = 1305, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3044, 3044, 3044, 3044, 3044, 3044, 3044, 3044, 3044 }, result = { itemId = 1820, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3318, 204, 204, 1235, 204, 204, 204, 204 }, result = { itemId = 3318, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 4, 4, 4, 1161, 4, 4, 4, 4 }, result = { itemId = 1086, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 4, 0, 4, 4, 4, 4 }, result = { itemId = 3009, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 4, 4, 4, 4, 4, 4 }, result = { itemId = 1175, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 4, 201, 4, 4, 201, 4 }, result = { itemId = 1234, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 4, 201, 201, 4, 201 }, result = { itemId = 1299, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1050, 1050, 1050, 1050, 1050, 1050 }, result = { itemId = 1188, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 4, 4 }, result = { itemId = 1213, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 4, 4, 4, 4, 4, 0, 201, 0 }, result = { itemId = 1166, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 4, 4, 4 }, result = { itemId = 1519, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 0, 0, 4, 4, 0, 4, 4, 4 }, result = { itemId = 1159, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 4, 4, 4, 4, 4, 4 }, result = { itemId = 1264, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 6, 6, 6, 6 }, result = { itemId = 1053, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 5, 5, 5, 1161, 1161, 3038, 5, 5, 5 }, result = { itemId = 1592, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1115, 1115, 1115, 1115, 1115, 1115, 0, 201, 0 }, result = { itemId = 1484, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1115, 1115, 1115, 4, 4, 4 }, result = { itemId = 1088, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1115, 1115 }, result = { itemId = 1459, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3111, 14, 14, 14, 14 }, result = { itemId = 1249, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1249, 1249, 1249, 1249, 1249, 1249 }, result = { itemId = 1422, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3111, 1290, 1290, 1290, 1290 }, result = { itemId = 1422, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3111, 1474, 1474, 1474, 1474 }, result = { itemId = 1406, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1934, 1934 }, result = { itemId = 1922, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1915, 0, 1915, 3137, 1915, 0, 1161, 0 }, result = { itemId = 1981, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1915, 0, 1915, 0, 1915, 0, 1915, 0 }, result = { itemId = 1973, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1915, 1915, 1915, 1915 }, result = { itemId = 1918, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1918, 1918, 1918 }, result = { itemId = 1934, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1918, 0, 0, 1918, 1918, 0, 1918, 1918, 1918 }, result = { itemId = 1930, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 201, 201, 201, 201, 1129, 201, 201, 201, 201 }, result = { itemId = 3076, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1232, 1232, 1232 }, result = { itemId = 3091, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1120, 1120, 1120, 1120, 1120, 1120, 0, 201, 0 }, result = { itemId = 1489, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1120, 1120, 1120, 4, 4, 4 }, result = { itemId = 1093, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1120, 1120 }, result = { itemId = 1464, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3116, 14, 14, 14, 14 }, result = { itemId = 1254, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1254, 1254, 1254, 1254, 1254, 1254 }, result = { itemId = 1427, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3116, 1290, 1290, 1290, 1290 }, result = { itemId = 1427, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3116, 1474, 1474, 1474, 1474 }, result = { itemId = 1411, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 4, 4, 5, 203, 5, 5, 1161, 5 }, result = { itemId = 1112, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1004, 1004, 1004, 1004 }, result = { itemId = 1005, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1005, 1005, 1005 }, result = { itemId = 1737, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1005, 0, 0, 1005, 1005, 0, 1005, 1005, 1005 }, result = { itemId = 1724, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1238, 1238, 1238, 1238 }, result = { itemId = 1239, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1829, 1829, 1829, 1829 }, result = { itemId = 1833, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1834, 1834, 1834 }, result = { itemId = 1837, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1834, 0, 0, 1834, 1834, 0, 1834, 1834, 1834 }, result = { itemId = 1838, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1834, 1834, 1834, 1834, 1834, 1834 }, result = { itemId = 1839, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1833, 1833, 1833, 1833 }, result = { itemId = 1834, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1833, 1833 }, result = { itemId = 1843, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1833, 1833, 1833 }, result = { itemId = 1842, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1833, 0, 0, 1833, 1833, 0, 1833, 1833, 1833 }, result = { itemId = 1841, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1833, 1833, 1833, 1833, 1833, 1833 }, result = { itemId = 1845, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 2004, 2004, 2004, 2004 }, result = { itemId = 2008, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 2008, 2008, 2008 }, result = { itemId = 2010, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 2008, 0, 0, 2008, 2008, 0, 2008, 2008, 2008 }, result = { itemId = 2009, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 2008, 2008, 2008, 2008, 2008, 2008 }, result = { itemId = 2011, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1002, 1002, 1002, 1002 }, result = { itemId = 1003, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1003, 1003, 1003 }, result = { itemId = 1729, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1003, 0, 0, 1003, 1003, 0, 1003, 1003, 1003 }, result = { itemId = 1715, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1000, 1000, 1000, 1000 }, result = { itemId = 1001, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1001, 1001, 1001 }, result = { itemId = 1726, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1001, 0, 0, 1001, 1001, 0, 1001, 1001, 1001 }, result = { itemId = 1712, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1889, 1889, 1889, 1889 }, result = { itemId = 1893, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1893, 1893, 1893 }, result = { itemId = 1894, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1893, 0, 0, 1893, 1893, 0, 1893, 1893, 1893 }, result = { itemId = 1895, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1893, 1893, 1893, 1893, 1893, 1893 }, result = { itemId = 1896, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3043, 0, 3043, 3043, 201, 3043, 3043, 1161, 3043 }, result = { itemId = 1103, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3246, 3246, 3246, 3246 }, result = { itemId = 1447, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1448, 1448, 1448 }, result = { itemId = 1454, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1448, 0, 0, 1448, 1448, 0, 1448, 1448, 1448 }, result = { itemId = 1451, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1447, 1447, 1447 }, result = { itemId = 1453, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1447, 0, 0, 1447, 1447, 0, 1447, 1447, 1447 }, result = { itemId = 1450, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1447, 1447, 1447, 1447, 1447, 1447 }, result = { itemId = 1740, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1124, 1124, 1124, 1124, 1124, 1124, 0, 201, 0 }, result = { itemId = 1493, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1124, 1124, 1124, 4, 4, 4 }, result = { itemId = 1097, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1124, 1124 }, result = { itemId = 1468, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3120, 14, 14, 14, 14 }, result = { itemId = 1258, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1258, 1258, 1258, 1258, 1258, 1258 }, result = { itemId = 1431, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3120, 1290, 1290, 1290, 1290 }, result = { itemId = 1431, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3120, 1474, 1474, 1474, 1474 }, result = { itemId = 1415, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3265, 3265, 3265, 3265 }, result = { itemId = 1574, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1542, 1542 }, result = { itemId = 1575, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1574, 1574, 1574 }, result = { itemId = 1542, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1574, 0, 0, 1574, 1574, 0, 1574, 1574, 1574 }, result = { itemId = 1576, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3038, 3038, 3038, 3038 }, result = { itemId = 1399, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1399, 1399, 1399, 1399 }, result = { itemId = 1848, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1399, 1399 }, result = { itemId = 1401, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1400, 1400, 1400 }, result = { itemId = 1539, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1400, 0, 0, 1400, 1400, 0, 1400, 1400, 1400 }, result = { itemId = 1402, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 203, 0, 203, 203, 201, 203, 203, 0, 203 }, result = { itemId = 1177, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3333, 204, 204, 1474, 204, 204, 204, 204 }, result = { itemId = 3333, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3040, 3040, 3040, 3040, 3040, 3040, 3040, 3040, 3040 }, result = { itemId = 2026, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3042, 3042, 3042, 3042, 3042, 3042, 3042, 3042, 3042 }, result = { itemId = 2027, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 205, 205, 205, 205, 205, 205, 205, 205, 205 }, result = { itemId = 2025, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3316, 3316, 3316, 3316, 3095, 3316, 3316, 3316, 3316 }, result = { itemId = 3096, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1128, 1128, 1128, 1128, 1128, 1128, 0, 201, 0 }, result = { itemId = 1497, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1128, 1128, 1128, 4, 4, 4 }, result = { itemId = 1101, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1128, 1128 }, result = { itemId = 1472, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1589, 1589, 1589 }, result = { itemId = 1736, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1589, 0, 0, 1589, 1589, 0, 1589, 1589, 1589 }, result = { itemId = 1723, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1589, 1589, 1589, 1589, 1589, 1589 }, result = { itemId = 1748, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3245, 1308, 1308, 3245 }, result = { itemId = 1589, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1027, 1027, 1027, 1027 }, result = { itemId = 1515, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1515, 1515, 1515 }, result = { itemId = 1540, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1515, 0, 0, 1515, 1515, 0, 1515, 1515, 1515 }, result = { itemId = 1518, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1515, 1515, 1515, 1515, 1515, 1515 }, result = { itemId = 1741, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3124, 14, 14, 14, 14 }, result = { itemId = 1262, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1262, 1262, 1262, 1262, 1262, 1262 }, result = { itemId = 1435, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3124, 1290, 1290, 1290, 1290 }, result = { itemId = 1435, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3124, 1474, 1474, 1474, 1474 }, result = { itemId = 1419, count = 8 } })
	end
	recBatch4()
	local function recBatch5()
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1161, 1161, 1161, 1161, 1161, 1161, 1161, 1161, 1161 }, result = { itemId = 1396, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1161, 0, 1161, 1242, 1161, 0, 1161, 0 }, result = { itemId = 1319, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1161, 201 }, result = { itemId = 1224, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1224, 1161, 1224, 1, 1, 1 }, result = { itemId = 1247, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1822, 1822, 1822, 1242, 1242, 1242, 1822, 1822, 1822 }, result = { itemId = 1823, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3328, 204, 204, 1235, 204, 204, 204, 204 }, result = { itemId = 3328, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 8, 8, 8, 8 }, result = { itemId = 19, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 19, 19, 19 }, result = { itemId = 1531, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 19, 0, 0, 19, 19, 0, 19, 19, 19 }, result = { itemId = 1321, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 19, 19, 19, 19, 19, 19 }, result = { itemId = 1749, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1707, 1326, 1707, 1707, 0, 1707, 1707, 0, 1707 }, result = { itemId = 1752, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3246, 3247, 3246, 3247, 3247, 3247, 3246, 3247, 3246 }, result = { itemId = 1456, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3319, 204, 204, 5, 204, 204, 204, 204 }, result = { itemId = 3319, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3331, 204, 204, 1474, 204, 204, 204, 204 }, result = { itemId = 3331, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 0, 203, 203, 0 }, result = { itemId = 3131, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 203, 4, 4, 4, 4, 0, 4, 0 }, result = { itemId = 3273, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 3275, 1160, 3275 }, result = { itemId = 1593, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3332, 204, 204, 2004, 204, 204, 204, 204 }, result = { itemId = 3332, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3093, 3093, 3093, 3093, 3093, 3093, 3093, 3093, 3093 }, result = { itemId = 1443, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 203, 203, 4, 4, 4, 4 }, result = { itemId = 1761, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 6, 0, 6, 16, 6, 0, 6, 0 }, result = { itemId = 1755, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1545, 1545, 1545 }, result = { itemId = 1733, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1545, 0, 0, 1545, 1545, 0, 1545, 1545, 1545 }, result = { itemId = 1720, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1546, 1546, 1546 }, result = { itemId = 1727, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1546, 0, 0, 1546, 1546, 0, 1546, 1546, 1546 }, result = { itemId = 1713, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1544, 1544, 1544 }, result = { itemId = 1732, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1544, 0, 0, 1544, 1544, 0, 1544, 1544, 1544 }, result = { itemId = 1719, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1543, 1543, 1543 }, result = { itemId = 1530, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3327, 204, 204, 1829, 204, 204, 204, 204 }, result = { itemId = 3327, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1229, 1229, 1229 }, result = { itemId = 1227, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3081, 3081, 3081, 3081 }, result = { itemId = 1229, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 201, 0, 201, 1236, 201, 6, 6, 6 }, result = { itemId = 1767, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3276, 3276, 3276, 3276, 1240, 3276, 3276, 3276, 3276 }, result = { itemId = 1765, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 202, 201, 1236 }, result = { itemId = 1240, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 3101, 0, 3101, 3034, 3101, 0, 3101, 0 }, result = { itemId = 3270, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3329, 204, 204, 1574, 204, 204, 204, 204 }, result = { itemId = 3329, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1008, 0, 1008, 1008, 1008, 1008 }, result = { itemId = 3011, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 1008, 1008, 1008, 1008, 1008, 1008 }, result = { itemId = 1563, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1008, 201, 1008, 1008, 201, 1008 }, result = { itemId = 1555, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1008, 201, 201, 1008, 201 }, result = { itemId = 1547, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1044, 1044, 1044, 1044, 1044, 1044 }, result = { itemId = 1189, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1008, 1008 }, result = { itemId = 1214, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1008, 1008, 1008, 1008, 1008, 1008, 0, 201, 0 }, result = { itemId = 1167, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1008, 1008, 1008 }, result = { itemId = 1520, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1008, 0, 0, 1008, 1008, 0, 1008, 1008, 1008 }, result = { itemId = 1328, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1008, 1008, 1008, 1008, 1008, 1008 }, result = { itemId = 1265, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1034, 1034, 1034, 1034 }, result = { itemId = 1054, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 3039, 0, 0, 3041, 0, 0, 3041, 0 }, result = { itemId = 3100, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 4, 4 }, result = { itemId = 201, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1707, 1707 }, result = { itemId = 201, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 3093, 1112 }, result = { itemId = 1105, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 5, 5, 5, 201, 0, 201 }, result = { itemId = 110, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1273, 1273, 1273 }, result = { itemId = 1536, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1273, 0, 0, 1273, 1273, 0, 1273, 1273, 1273 }, result = { itemId = 1301, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1273, 1273, 1273, 1273, 1273, 1273 }, result = { itemId = 1744, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1, 1, 1, 1 }, result = { itemId = 1273, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 5, 5, 0, 201, 0, 201 }, result = { itemId = 3047, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 5, 5, 5, 0, 201, 0, 0, 201, 0 }, result = { itemId = 106, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1, 1 }, result = { itemId = 1211, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 5, 201, 201 }, result = { itemId = 114, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1, 1, 1 }, result = { itemId = 1529, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1, 0, 0, 1, 1, 0, 1, 1, 1 }, result = { itemId = 1718, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 5, 5, 201 }, result = { itemId = 102, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 0, 203, 0, 1, 1, 1 }, result = { itemId = 1762, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1047, 1047, 1047, 1047 }, result = { itemId = 1065, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1045, 1045, 1045, 1045 }, result = { itemId = 1063, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1048, 1048, 1048, 1048 }, result = { itemId = 1066, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1779, 1779, 1779, 1779 }, result = { itemId = 1781, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1049, 1049, 1049, 1049 }, result = { itemId = 1067, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1046, 1046, 1046, 1046 }, result = { itemId = 1064, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1051, 1051, 1051, 1051 }, result = { itemId = 1068, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1050, 1050, 1050, 1050 }, result = { itemId = 1061, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1044, 1044, 1044, 1044 }, result = { itemId = 1062, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1770, 1770, 1770, 1770 }, result = { itemId = 1772, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1161, 0, 1161, 1457, 1161, 0, 1161, 0 }, result = { itemId = 1815, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3326, 204, 204, 1447, 204, 204, 204, 204 }, result = { itemId = 3326, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 3039, 0, 3039, 14, 3039, 0, 3039, 0 }, result = { itemId = 1904, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 218, 8, 218, 8, 218, 8, 218, 8, 218 }, result = { itemId = 1150, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 202, 201 }, result = { itemId = 17, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 203, 201, 4 }, result = { itemId = 1325, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1898, 1898, 1898 }, result = { itemId = 1899, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1898, 0, 0, 1898, 1898, 0, 1898, 1898, 1898 }, result = { itemId = 1900, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1898, 1898, 1898, 1898, 1898, 1898 }, result = { itemId = 1901, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1893, 1893, 1893, 1893 }, result = { itemId = 1898, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1889, 1889, 1889 }, result = { itemId = 1890, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1889, 0, 0, 1889, 1889, 0, 1889, 1889, 1889 }, result = { itemId = 1891, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1889, 1889, 1889, 1889, 1889, 1889 }, result = { itemId = 1892, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 3028, 3028, 3028, 3028, 0, 3028 }, result = { itemId = 3027, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3325, 204, 204, 5, 204, 204, 204, 204 }, result = { itemId = 3325, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3323, 204, 204, 2004, 204, 204, 204, 204 }, result = { itemId = 3323, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 1791, 1791, 1791, 1791, 1791, 1791 }, result = { itemId = 1807, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1791, 201, 1791, 1791, 201, 1791 }, result = { itemId = 1797, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 201, 1791, 201, 201, 1791, 201 }, result = { itemId = 1801, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 3098, 0, 0, 1774 }, result = { itemId = 3007, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1289, 0, 1289, 1770, 1770, 1770, 1770, 1770, 1770 }, result = { itemId = 1196, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1769, 1769, 1769, 1769 }, result = { itemId = 1771, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1791, 1791 }, result = { itemId = 1795, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1791, 1791, 1791, 1791, 1791, 1791, 0, 201, 0 }, result = { itemId = 1809, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1791, 1791, 1791 }, result = { itemId = 1793, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1791, 0, 0, 1791, 1791, 0, 1791, 1791, 1791 }, result = { itemId = 1803, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1791, 1791, 1791, 1791, 1791, 1791 }, result = { itemId = 1799, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1953, 1953 }, result = { itemId = 1929, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1938, 0, 1938, 3137, 1938, 0, 1161, 0 }, result = { itemId = 1982, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1938, 0, 1938, 0, 1938, 0, 1938, 0 }, result = { itemId = 1974, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1938, 1938, 1938, 1938 }, result = { itemId = 1945, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1945, 1945, 1945 }, result = { itemId = 1953, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1945, 0, 0, 1945, 1945, 0, 1945, 1945, 1945 }, result = { itemId = 1949, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1952, 1952 }, result = { itemId = 1928, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1940, 0, 1940, 3137, 1940, 0, 1161, 0 }, result = { itemId = 1983, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1940, 0, 1940, 0, 1940, 0, 1940, 0 }, result = { itemId = 1975, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1940, 1940, 1940, 1940 }, result = { itemId = 1944, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1944, 1944, 1944 }, result = { itemId = 1952, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1944, 0, 0, 1944, 1944, 0, 1944, 1944, 1944 }, result = { itemId = 1948, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1950, 1950 }, result = { itemId = 1926, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1941, 0, 1941, 3137, 1941, 0, 1161, 0 }, result = { itemId = 1985, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1941, 0, 1941, 0, 1941, 0, 1941, 0 }, result = { itemId = 1977, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1941, 1941, 1941, 1941 }, result = { itemId = 1942, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1942, 1942, 1942 }, result = { itemId = 1950, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1942, 0, 0, 1942, 1942, 0, 1942, 1942, 1942 }, result = { itemId = 1946, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1951, 1951 }, result = { itemId = 1927, count = 1 } })
	end
	recBatch5()
	local function recBatch6()
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1939, 0, 1939, 3137, 1939, 0, 1161, 0 }, result = { itemId = 1984, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1939, 0, 1939, 0, 1939, 0, 1939, 0 }, result = { itemId = 1976, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1939, 1939, 1939, 1939 }, result = { itemId = 1943, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1943, 1943, 1943 }, result = { itemId = 1951, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1943, 0, 0, 1943, 1943, 0, 1943, 1943, 1943 }, result = { itemId = 1947, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3330, 204, 204, 1474, 204, 204, 204, 204 }, result = { itemId = 3330, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 2, pattern = { 1935, 1935 }, result = { itemId = 1923, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1914, 0, 1914, 3137, 1914, 0, 1161, 0 }, result = { itemId = 1980, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 0, 1914, 0, 1914, 0, 1914, 0, 1914, 0 }, result = { itemId = 1972, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1914, 1914, 1914, 1914 }, result = { itemId = 1919, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 1, pattern = { 1919, 1919, 1919 }, result = { itemId = 1935, count = 6 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1919, 0, 0, 1919, 1919, 0, 1919, 1919, 1919 }, result = { itemId = 1931, count = 4 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1114, 1114, 1114, 1114, 1114, 1114, 0, 201, 0 }, result = { itemId = 1483, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1114, 1114, 1114, 4, 4, 4 }, result = { itemId = 1087, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1114, 1114 }, result = { itemId = 1458, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3110, 14, 14, 14, 14 }, result = { itemId = 1248, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1248, 1248, 1248, 1248, 1248, 1248 }, result = { itemId = 1421, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3110, 1290, 1290, 1290, 1290 }, result = { itemId = 1421, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3110, 1474, 1474, 1474, 1474 }, result = { itemId = 1405, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 2, pattern = { 1326, 1326, 1326, 1326 }, result = { itemId = 1114, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 204, 3322, 204, 204, 1153, 204, 204, 204, 204 }, result = { itemId = 3322, count = 2 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 3029, 0, 0, 3029, 3029, 3029, 3029, 0, 3029 }, result = { itemId = 3030, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 4, 4, 4, 201, 0, 201 }, result = { itemId = 109, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 3, pattern = { 4, 4, 0, 201, 0, 201 }, result = { itemId = 3046, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 4, 4, 4, 0, 201, 0, 0, 201, 0 }, result = { itemId = 105, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 4, 201, 201 }, result = { itemId = 113, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 1, h = 3, pattern = { 4, 4, 201 }, result = { itemId = 101, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1118, 1118, 1118, 1118, 1118, 1118, 0, 201, 0 }, result = { itemId = 1487, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1118, 1118, 1118, 4, 4, 4 }, result = { itemId = 1091, count = 1 } })
		table.insert(recipes, { kind = "shaped", w = 2, h = 1, pattern = { 1118, 1118 }, result = { itemId = 1462, count = 3 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 14, 14, 14, 14, 3114, 14, 14, 14, 14 }, result = { itemId = 1252, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 2, pattern = { 1252, 1252, 1252, 1252, 1252, 1252 }, result = { itemId = 1425, count = 16 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1290, 1290, 1290, 1290, 3114, 1290, 1290, 1290, 1290 }, result = { itemId = 1425, count = 8 } })
		table.insert(recipes, { kind = "shaped", w = 3, h = 3, pattern = { 1474, 1474, 1474, 1474, 3114, 1474, 1474, 1474, 1474 }, result = { itemId = 1409, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1011 }, result = { itemId = 1369, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 3017 }, result = { itemId = 3018, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1037 }, result = { itemId = 1011, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 5, 1002 }, result = { itemId = 1004, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1707, 1707, 1707, 1707, 1707, 1707, 1707, 1707, 1707 }, result = { itemId = 1043, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1015 }, result = { itemId = 1373, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 3025 }, result = { itemId = 3026, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1043 }, result = { itemId = 1015, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3032, 3266, 3266, 3266, 3266, 3266, 3266 }, result = { itemId = 3267, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1009 }, result = { itemId = 1367, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 3013 }, result = { itemId = 3014, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1035 }, result = { itemId = 1009, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3125 }, result = { itemId = 1865, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3125 }, result = { itemId = 1657, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3108 }, result = { itemId = 3125, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1143 }, result = { itemId = 3125, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3137 }, result = { itemId = 3144, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3121 }, result = { itemId = 1861, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3121 }, result = { itemId = 1653, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3037 }, result = { itemId = 3121, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1142 }, result = { itemId = 3121, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1476, 1476, 1476, 1476, 1476, 1476, 1476, 1476, 1476 }, result = { itemId = 1704, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3127 }, result = { itemId = 3126, count = 3 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1590 }, result = { itemId = 3126, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 206, 3091, 3091, 3091 }, result = { itemId = 3092, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3122 }, result = { itemId = 1862, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3122 }, result = { itemId = 1654, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1320 }, result = { itemId = 3122, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1012 }, result = { itemId = 1370, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 3019 }, result = { itemId = 3020, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1038 }, result = { itemId = 1012, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 3001 }, result = { itemId = 3002, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1475 }, result = { itemId = 202, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1912 }, result = { itemId = 3041, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1938 }, result = { itemId = 3041, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1382, 3091 }, result = { itemId = 3306, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1790 }, result = { itemId = 1804, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1778 }, result = { itemId = 1790, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3119 }, result = { itemId = 1859, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3119 }, result = { itemId = 1651, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3121, 3123 }, result = { itemId = 3119, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1580 }, result = { itemId = 3119, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1013 }, result = { itemId = 1371, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 3021 }, result = { itemId = 3022, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1039 }, result = { itemId = 1013, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1163 }, result = { itemId = 204, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1660 }, result = { itemId = 3133, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1098, 3125 }, result = { itemId = 1102, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1469, 3125 }, result = { itemId = 1473, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1125, 3125 }, result = { itemId = 1129, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3121 }, result = { itemId = 1098, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3121 }, result = { itemId = 1469, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3121 }, result = { itemId = 1125, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3122 }, result = { itemId = 1099, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3122 }, result = { itemId = 1470, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3122 }, result = { itemId = 1126, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3119 }, result = { itemId = 1096, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3119 }, result = { itemId = 1467, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3119 }, result = { itemId = 1123, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3117 }, result = { itemId = 1094, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3117 }, result = { itemId = 1465, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3117 }, result = { itemId = 1121, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3123 }, result = { itemId = 1100, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3123 }, result = { itemId = 1471, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3123 }, result = { itemId = 1127, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3113 }, result = { itemId = 1090, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3113 }, result = { itemId = 1461, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3113 }, result = { itemId = 1117, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3118 }, result = { itemId = 1095, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3118 }, result = { itemId = 1466, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3118 }, result = { itemId = 1122, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3115 }, result = { itemId = 1092, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3115 }, result = { itemId = 1463, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3115 }, result = { itemId = 1119, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3112 }, result = { itemId = 1089, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3112 }, result = { itemId = 1460, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3112 }, result = { itemId = 1116, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3111 }, result = { itemId = 1088, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3111 }, result = { itemId = 1459, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3111 }, result = { itemId = 1115, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3116 }, result = { itemId = 1093, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3116 }, result = { itemId = 1464, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3116 }, result = { itemId = 1120, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3120 }, result = { itemId = 1097, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3120 }, result = { itemId = 1468, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3120 }, result = { itemId = 1124, count = 1 } })
	end
	recBatch6()
	local function recBatch7()
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3124 }, result = { itemId = 1101, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3124 }, result = { itemId = 1472, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3124 }, result = { itemId = 1128, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3110 }, result = { itemId = 1087, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3110 }, result = { itemId = 1458, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3110 }, result = { itemId = 1114, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1102, 3114 }, result = { itemId = 1091, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1473, 3114 }, result = { itemId = 1462, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1129, 3114 }, result = { itemId = 1118, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1327 }, result = { itemId = 3036, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3136, 3144 }, result = { itemId = 3146, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1145, 3128, 3142 }, result = { itemId = 3143, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 202, 218, 3144 }, result = { itemId = 3229, count = 3 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 218, 3091 }, result = { itemId = 3242, count = 3 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 203, 3075 }, result = { itemId = 3031, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1141, 3091 }, result = { itemId = 3305, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 16, 3001 }, result = { itemId = 3003, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3109, 3234 }, result = { itemId = 3235, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1147 }, result = { itemId = 3043, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3043 }, result = { itemId = 3139, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1002, 3038 }, result = { itemId = 1000, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3117 }, result = { itemId = 1857, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3117 }, result = { itemId = 1649, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3110, 3125 }, result = { itemId = 3117, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3123 }, result = { itemId = 1863, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3123 }, result = { itemId = 1655, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3062, 3062, 3062, 3062, 3062, 3062, 3062, 3062, 3062 }, result = { itemId = 1457, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1818, 3141, 3141, 3141, 3141 }, result = { itemId = 3315, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1398, 3001 }, result = { itemId = 3005, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1148 }, result = { itemId = 203, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 203 }, result = { itemId = 3276, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1010 }, result = { itemId = 1368, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 3015 }, result = { itemId = 3016, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1036 }, result = { itemId = 1010, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1082 }, result = { itemId = 3037, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3113 }, result = { itemId = 1853, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3113 }, result = { itemId = 1645, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1134 }, result = { itemId = 3113, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3110, 3121 }, result = { itemId = 3113, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3118 }, result = { itemId = 1858, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3118 }, result = { itemId = 1650, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1136 }, result = { itemId = 3118, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3110, 3110, 3125 }, result = { itemId = 3118, count = 3 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3110, 3117 }, result = { itemId = 3118, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1141 }, result = { itemId = 3118, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1139 }, result = { itemId = 3118, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3115 }, result = { itemId = 1855, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3115 }, result = { itemId = 1647, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3110, 3123 }, result = { itemId = 3115, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3112 }, result = { itemId = 1852, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3112 }, result = { itemId = 1644, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1135 }, result = { itemId = 3112, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3116, 3121, 3124 }, result = { itemId = 3112, count = 3 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3110, 3121, 3124, 3124 }, result = { itemId = 3112, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1478 }, result = { itemId = 3112, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3116, 3120 }, result = { itemId = 3112, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3093, 3144 }, result = { itemId = 3145, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1014 }, result = { itemId = 1372, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 3023 }, result = { itemId = 3024, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1040 }, result = { itemId = 1014, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3132, 3132, 3132, 3132, 3132, 3132, 3132, 3132, 3132 }, result = { itemId = 1292, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3077, 3091 }, result = { itemId = 3308, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 5, 1996 }, result = { itemId = 1153, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 5, 1297 }, result = { itemId = 1153, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1273, 1996 }, result = { itemId = 1274, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1273, 1297 }, result = { itemId = 1274, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1041, 2002 }, result = { itemId = 1042, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1145, 1146, 3032 }, result = { itemId = 3060, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3298, 3298, 3298, 3298, 3298, 3298, 3298, 3298, 3298 }, result = { itemId = 3295, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1308, 1308, 1308, 1308, 1308, 1308, 1308, 1308, 1308 }, result = { itemId = 1588, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3043, 3043, 3043, 3043, 3045, 3045, 3045, 3045 }, result = { itemId = 3044, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1820 }, result = { itemId = 3044, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 4 }, result = { itemId = 1365, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 3009 }, result = { itemId = 3010, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 6 }, result = { itemId = 4, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3111 }, result = { itemId = 1851, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3111 }, result = { itemId = 1643, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1138 }, result = { itemId = 3111, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3114, 3124 }, result = { itemId = 3111, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1132 }, result = { itemId = 3111, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1228, 1228, 1228, 1228, 1228, 1228, 1228, 1228, 1228 }, result = { itemId = 1476, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 2002, 3062 }, result = { itemId = 1277, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3116 }, result = { itemId = 1856, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3116 }, result = { itemId = 1648, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1480 }, result = { itemId = 3116, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1995 }, result = { itemId = 3116, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1140 }, result = { itemId = 3116, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3110, 3124 }, result = { itemId = 3116, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1833 }, result = { itemId = 1844, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3246, 3246, 3246, 3246, 3246, 3246, 3246, 3246, 3246 }, result = { itemId = 1448, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1291, 3094, 3128 }, result = { itemId = 3241, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3120 }, result = { itemId = 1860, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3120 }, result = { itemId = 1652, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3121, 3124 }, result = { itemId = 3120, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1145, 1363, 3032, 3236, 3249 }, result = { itemId = 3250, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1146, 1363, 3032, 3236, 3249 }, result = { itemId = 3250, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 2026 }, result = { itemId = 3040, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 2027 }, result = { itemId = 3042, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 2025 }, result = { itemId = 205, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3124 }, result = { itemId = 1864, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3124 }, result = { itemId = 1656, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3266 }, result = { itemId = 3124, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1133 }, result = { itemId = 3124, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1479 }, result = { itemId = 3124, count = 2 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1137 }, result = { itemId = 3124, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1396 }, result = { itemId = 1161, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1376, 3091 }, result = { itemId = 3307, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1443 }, result = { itemId = 3093, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1008 }, result = { itemId = 1366, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 3011 }, result = { itemId = 3012, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1034 }, result = { itemId = 1008, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1 }, result = { itemId = 1226, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3315 }, result = { itemId = 3128, count = 3 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1232 }, result = { itemId = 3128, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1150, 3001 }, result = { itemId = 3004, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1160, 1325 }, result = { itemId = 1391, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1791 }, result = { itemId = 1805, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1769 }, result = { itemId = 1791, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1925, 3314 }, result = { itemId = 1929, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1912, 3314 }, result = { itemId = 1938, count = 1 } })
	end
	recBatch7()
	local function recBatch8()
		table.insert(recipes, { kind = "shapeless", ingredients = { 1978, 3314 }, result = { itemId = 1982, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1954, 3314 }, result = { itemId = 1958, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1970, 3314 }, result = { itemId = 1974, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1962, 3314 }, result = { itemId = 1966, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1921, 3314 }, result = { itemId = 1945, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1937, 3314 }, result = { itemId = 1953, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1933, 3314 }, result = { itemId = 1949, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1924, 3314 }, result = { itemId = 1928, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1979, 3314 }, result = { itemId = 1983, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1955, 3314 }, result = { itemId = 1959, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1913, 3314 }, result = { itemId = 1940, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1971, 3314 }, result = { itemId = 1975, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1963, 3314 }, result = { itemId = 1967, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1920, 3314 }, result = { itemId = 1944, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1936, 3314 }, result = { itemId = 1952, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1932, 3314 }, result = { itemId = 1948, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1922, 3314 }, result = { itemId = 1926, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1981, 3314 }, result = { itemId = 1985, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1956, 3314 }, result = { itemId = 1960, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1915, 3314 }, result = { itemId = 1941, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1973, 3314 }, result = { itemId = 1977, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1964, 3314 }, result = { itemId = 1968, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1918, 3314 }, result = { itemId = 1942, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1934, 3314 }, result = { itemId = 1950, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1930, 3314 }, result = { itemId = 1946, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1923, 3314 }, result = { itemId = 1927, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1980, 3314 }, result = { itemId = 1984, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1957, 3314 }, result = { itemId = 1961, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1914, 3314 }, result = { itemId = 1939, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1972, 3314 }, result = { itemId = 1976, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1965, 3314 }, result = { itemId = 1969, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1919, 3314 }, result = { itemId = 1943, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1935, 3314 }, result = { itemId = 1951, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1931, 3314 }, result = { itemId = 1947, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1457 }, result = { itemId = 3062, count = 9 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3110 }, result = { itemId = 1850, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3110 }, result = { itemId = 1642, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3126 }, result = { itemId = 3110, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1144 }, result = { itemId = 3110, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3363 }, result = { itemId = 3230, count = 4 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 3061, 3092, 3108 }, result = { itemId = 3231, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1849, 3114 }, result = { itemId = 1854, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 8, 8, 8, 8, 9, 9, 9, 9, 3114 }, result = { itemId = 1646, count = 8 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1131 }, result = { itemId = 3114, count = 1 } })
		table.insert(recipes, { kind = "shapeless", ingredients = { 1477 }, result = { itemId = 3114, count = 2 } })
		if not smelting[1364] then smelting[1364] = { resultId = 3236, xp = 0.35, cookTime = 200 } end
		if not smelting[1420] then smelting[1420] = { resultId = 1625, xp = 0.1, cookTime = 200 } end
		if not smelting[1416] then smelting[1416] = { resultId = 1621, xp = 0.1, cookTime = 200 } end
		if not smelting[3090] then smelting[3090] = { resultId = 3089, xp = 0.3, cookTime = 200 } end
		if not smelting[1417] then smelting[1417] = { resultId = 1622, xp = 0.1, cookTime = 200 } end
		if not smelting[6] then smelting[6] = { resultId = 3035, xp = 0.15, cookTime = 200 } end
		if not smelting[11] then smelting[11] = { resultId = 202, xp = 0.1, cookTime = 200 } end
		if not smelting[1032] then smelting[1032] = { resultId = 202, xp = 0.1, cookTime = 200 } end
		if not smelting[212] then smelting[212] = { resultId = 213, xp = 0.35, cookTime = 200 } end
		if not smelting[3134] then smelting[3134] = { resultId = 3135, xp = 0.35, cookTime = 200 } end
		if not smelting[3102] then smelting[3102] = { resultId = 3106, xp = 0.35, cookTime = 200 } end
		if not smelting[3261] then smelting[3261] = { resultId = 3262, xp = 0.35, cookTime = 200 } end
		if not smelting[214] then smelting[214] = { resultId = 215, xp = 0.35, cookTime = 200 } end
		if not smelting[3248] then smelting[3248] = { resultId = 3249, xp = 0.35, cookTime = 200 } end
		if not smelting[3103] then smelting[3103] = { resultId = 3107, xp = 0.35, cookTime = 200 } end
		if not smelting[1916] then smelting[1916] = { resultId = 3041, xp = 0.7, cookTime = 200 } end
		if not smelting[1917] then smelting[1917] = { resultId = 3041, xp = 0.7, cookTime = 200 } end
		if not smelting[3040] then smelting[3040] = { resultId = 3041, xp = 0.7, cookTime = 200 } end
		if not smelting[2016] then smelting[2016] = { resultId = 2021, xp = 0.1, cookTime = 200 } end
		if not smelting[2012] then smelting[2012] = { resultId = 2022, xp = 0.1, cookTime = 200 } end
		if not smelting[1305] then smelting[1305] = { resultId = 1847, xp = 0.1, cookTime = 200 } end
		if not smelting[1834] then smelting[1834] = { resultId = 1835, xp = 0.1, cookTime = 200 } end
		if not smelting[1273] then smelting[1273] = { resultId = 1275, xp = 0.1, cookTime = 200 } end
		if not smelting[1414] then smelting[1414] = { resultId = 1619, xp = 0.1, cookTime = 200 } end
		if not smelting[2004] then smelting[2004] = { resultId = 2003, xp = 0.1, cookTime = 200 } end
		if not smelting[1162] then smelting[1162] = { resultId = 204, xp = 1.0, cookTime = 200 } end
		if not smelting[13] then smelting[13] = { resultId = 204, xp = 1.0, cookTime = 200 } end
		if not smelting[1658] then smelting[1658] = { resultId = 3133, xp = 0.1, cookTime = 200 } end
		if not smelting[1323] then smelting[1323] = { resultId = 3036, xp = 1.0, cookTime = 200 } end
		if not smelting[1322] then smelting[1322] = { resultId = 3036, xp = 1.0, cookTime = 200 } end
		if not smelting[1027] then smelting[1027] = { resultId = 14, xp = 0.1, cookTime = 200 } end
		if not smelting[1030] then smelting[1030] = { resultId = 3043, xp = 1.0, cookTime = 200 } end
		if not smelting[1029] then smelting[1029] = { resultId = 3043, xp = 1.0, cookTime = 200 } end
		if not smelting[1033] then smelting[1033] = { resultId = 3043, xp = 1.0, cookTime = 200 } end
		if not smelting[3042] then smelting[3042] = { resultId = 3043, xp = 1.0, cookTime = 200 } end
		if not smelting[3050] then smelting[3050] = { resultId = 3139, xp = 0.1, cookTime = 200 } end
		if not smelting[1412] then smelting[1412] = { resultId = 1617, xp = 0.1, cookTime = 200 } end
		if not smelting[1230] then smelting[1230] = { resultId = 3123, xp = 1.0, cookTime = 200 } end
		if not smelting[1418] then smelting[1418] = { resultId = 1623, xp = 0.1, cookTime = 200 } end
		if not smelting[1031] then smelting[1031] = { resultId = 203, xp = 0.7, cookTime = 200 } end
		if not smelting[12] then smelting[12] = { resultId = 203, xp = 0.7, cookTime = 200 } end
		if not smelting[205] then smelting[205] = { resultId = 203, xp = 0.7, cookTime = 200 } end
		if not smelting[107] then smelting[107] = { resultId = 3276, xp = 0.1, cookTime = 200 } end
		if not smelting[1081] then smelting[1081] = { resultId = 3037, xp = 0.2, cookTime = 200 } end
		if not smelting[1080] then smelting[1080] = { resultId = 3037, xp = 0.2, cookTime = 200 } end
		if not smelting[1408] then smelting[1408] = { resultId = 1613, xp = 0.1, cookTime = 200 } end
		if not smelting[1413] then smelting[1413] = { resultId = 1618, xp = 0.1, cookTime = 200 } end
		if not smelting[1703] then smelting[1703] = { resultId = 3115, xp = 0.1, cookTime = 200 } end
		if not smelting[1410] then smelting[1410] = { resultId = 1615, xp = 0.1, cookTime = 200 } end
		if not smelting[1407] then smelting[1407] = { resultId = 1612, xp = 0.1, cookTime = 200 } end
		if not smelting[1235] then smelting[1235] = { resultId = 3245, xp = 0.1, cookTime = 200 } end
		if not smelting[1821] then smelting[1821] = { resultId = 3045, xp = 2.0, cookTime = 200 } end
		if not smelting[1406] then smelting[1406] = { resultId = 1611, xp = 0.1, cookTime = 200 } end
		if not smelting[1411] then smelting[1411] = { resultId = 1616, xp = 0.1, cookTime = 200 } end
		if not smelting[3264] then smelting[3264] = { resultId = 3265, xp = 0.1, cookTime = 200 } end
		if not smelting[1415] then smelting[1415] = { resultId = 1620, xp = 0.1, cookTime = 200 } end
		if not smelting[1397] then smelting[1397] = { resultId = 3038, xp = 0.2, cookTime = 200 } end
		if not smelting[1419] then smelting[1419] = { resultId = 1624, xp = 0.1, cookTime = 200 } end
		if not smelting[1223] then smelting[1223] = { resultId = 1161, xp = 0.7, cookTime = 200 } end
		if not smelting[1222] then smelting[1222] = { resultId = 1161, xp = 0.7, cookTime = 200 } end
		if not smelting[1238] then smelting[1238] = { resultId = 2024, xp = 0.1, cookTime = 200 } end
		if not smelting[1399] then smelting[1399] = { resultId = 1545, xp = 0.1, cookTime = 200 } end
		if not smelting[1515] then smelting[1515] = { resultId = 1546, xp = 0.1, cookTime = 200 } end
		if not smelting[19] then smelting[19] = { resultId = 1544, xp = 0.1, cookTime = 200 } end
		if not smelting[1] then smelting[1] = { resultId = 1543, xp = 0.1, cookTime = 200 } end
		if not smelting[1079] then smelting[1079] = { resultId = 1078, xp = 0.15, cookTime = 200 } end
		if not smelting[5] then smelting[5] = { resultId = 1, xp = 0.1, cookTime = 200 } end
		if not smelting[1231] then smelting[1231] = { resultId = 1474, xp = 0.35, cookTime = 200 } end
		if not smelting[1405] then smelting[1405] = { resultId = 1610, xp = 0.1, cookTime = 200 } end
		if not smelting[1409] then smelting[1409] = { resultId = 1614, xp = 0.1, cookTime = 200 } end
		if not fuelTicks[3017] then fuelTicks[3017] = 1200 end
		if not fuelTicks[1369] then fuelTicks[1369] = 100 end
		if not fuelTicks[3018] then fuelTicks[3018] = 1200 end
		if not fuelTicks[1566] then fuelTicks[1566] = 200 end
		if not fuelTicks[1558] then fuelTicks[1558] = 300 end
	end
	recBatch8()
	local function recBatch9()
		if not fuelTicks[1550] then fuelTicks[1550] = 300 end
		if not fuelTicks[1191] then fuelTicks[1191] = 800 end
		if not fuelTicks[1037] then fuelTicks[1037] = 300 end
		if not fuelTicks[1011] then fuelTicks[1011] = 300 end
		if not fuelTicks[1217] then fuelTicks[1217] = 300 end
		if not fuelTicks[1021] then fuelTicks[1021] = 100 end
		if not fuelTicks[1169] then fuelTicks[1169] = 200 end
		if not fuelTicks[1523] then fuelTicks[1523] = 150 end
		if not fuelTicks[1437] then fuelTicks[1437] = 300 end
		if not fuelTicks[1268] then fuelTicks[1268] = 300 end
		if not fuelTicks[1057] then fuelTicks[1057] = 300 end
		if not fuelTicks[1992] then fuelTicks[1992] = 100 end
		if not fuelTicks[1707] then fuelTicks[1707] = 50 end
		if not fuelTicks[1043] then fuelTicks[1043] = 300 end
		if not fuelTicks[1373] then fuelTicks[1373] = 100 end
		if not fuelTicks[3026] then fuelTicks[3026] = 1200 end
		if not fuelTicks[1570] then fuelTicks[1570] = 200 end
		if not fuelTicks[1562] then fuelTicks[1562] = 300 end
		if not fuelTicks[1554] then fuelTicks[1554] = 300 end
		if not fuelTicks[1198] then fuelTicks[1198] = 800 end
		if not fuelTicks[1016] then fuelTicks[1016] = 300 end
		if not fuelTicks[1528] then fuelTicks[1528] = 150 end
		if not fuelTicks[1442] then fuelTicks[1442] = 300 end
		if not fuelTicks[1015] then fuelTicks[1015] = 300 end
		if not fuelTicks[1221] then fuelTicks[1221] = 300 end
		if not fuelTicks[3025] then fuelTicks[3025] = 1200 end
		if not fuelTicks[1174] then fuelTicks[1174] = 200 end
		if not fuelTicks[1527] then fuelTicks[1527] = 150 end
		if not fuelTicks[1441] then fuelTicks[1441] = 300 end
		if not fuelTicks[1272] then fuelTicks[1272] = 300 end
		if not fuelTicks[1754] then fuelTicks[1754] = 300 end
		if not fuelTicks[3013] then fuelTicks[3013] = 1200 end
		if not fuelTicks[1367] then fuelTicks[1367] = 100 end
		if not fuelTicks[3014] then fuelTicks[3014] = 1200 end
		if not fuelTicks[1564] then fuelTicks[1564] = 200 end
		if not fuelTicks[1556] then fuelTicks[1556] = 300 end
		if not fuelTicks[1548] then fuelTicks[1548] = 300 end
		if not fuelTicks[1190] then fuelTicks[1190] = 800 end
		if not fuelTicks[1035] then fuelTicks[1035] = 300 end
		if not fuelTicks[1009] then fuelTicks[1009] = 300 end
		if not fuelTicks[1215] then fuelTicks[1215] = 300 end
		if not fuelTicks[1019] then fuelTicks[1019] = 100 end
		if not fuelTicks[1168] then fuelTicks[1168] = 200 end
		if not fuelTicks[1521] then fuelTicks[1521] = 150 end
		if not fuelTicks[1329] then fuelTicks[1329] = 300 end
		if not fuelTicks[1266] then fuelTicks[1266] = 300 end
		if not fuelTicks[1055] then fuelTicks[1055] = 300 end
		if not fuelTicks[1498] then fuelTicks[1498] = 300 end
		if not fuelTicks[1473] then fuelTicks[1473] = 67 end
		if not fuelTicks[1129] then fuelTicks[1129] = 100 end
		if not fuelTicks[3137] then fuelTicks[3137] = 2400 end
		if not fuelTicks[1494] then fuelTicks[1494] = 300 end
		if not fuelTicks[1469] then fuelTicks[1469] = 67 end
		if not fuelTicks[1125] then fuelTicks[1125] = 100 end
		if not fuelTicks[1151] then fuelTicks[1151] = 300 end
		if not fuelTicks[3033] then fuelTicks[3033] = 300 end
		if not fuelTicks[3032] then fuelTicks[3032] = 100 end
		if not fuelTicks[1495] then fuelTicks[1495] = 300 end
		if not fuelTicks[1470] then fuelTicks[1470] = 67 end
		if not fuelTicks[1126] then fuelTicks[1126] = 100 end
		if not fuelTicks[1757] then fuelTicks[1757] = 300 end
		if not fuelTicks[3035] then fuelTicks[3035] = 1600 end
		if not fuelTicks[3019] then fuelTicks[3019] = 1200 end
		if not fuelTicks[1370] then fuelTicks[1370] = 100 end
		if not fuelTicks[3020] then fuelTicks[3020] = 1200 end
		if not fuelTicks[1567] then fuelTicks[1567] = 200 end
		if not fuelTicks[1559] then fuelTicks[1559] = 300 end
		if not fuelTicks[1551] then fuelTicks[1551] = 300 end
		if not fuelTicks[1192] then fuelTicks[1192] = 800 end
		if not fuelTicks[1038] then fuelTicks[1038] = 300 end
		if not fuelTicks[1012] then fuelTicks[1012] = 300 end
		if not fuelTicks[1218] then fuelTicks[1218] = 300 end
		if not fuelTicks[1022] then fuelTicks[1022] = 100 end
		if not fuelTicks[1170] then fuelTicks[1170] = 200 end
		if not fuelTicks[1524] then fuelTicks[1524] = 150 end
		if not fuelTicks[1438] then fuelTicks[1438] = 300 end
		if not fuelTicks[1269] then fuelTicks[1269] = 300 end
		if not fuelTicks[1058] then fuelTicks[1058] = 300 end
		if not fuelTicks[1160] then fuelTicks[1160] = 300 end
		if not fuelTicks[1152] then fuelTicks[1152] = 300 end
		if not fuelTicks[202] then fuelTicks[202] = 1600 end
		if not fuelTicks[1475] then fuelTicks[1475] = 16000 end
		if not fuelTicks[1814] then fuelTicks[1814] = 300 end
		if not fuelTicks[15] then fuelTicks[15] = 300 end
		if not fuelTicks[3303] then fuelTicks[3303] = 300 end
		if not fuelTicks[1492] then fuelTicks[1492] = 300 end
		if not fuelTicks[1467] then fuelTicks[1467] = 67 end
		if not fuelTicks[1123] then fuelTicks[1123] = 100 end
		if not fuelTicks[3021] then fuelTicks[3021] = 1200 end
		if not fuelTicks[1371] then fuelTicks[1371] = 100 end
		if not fuelTicks[3022] then fuelTicks[3022] = 1200 end
		if not fuelTicks[1568] then fuelTicks[1568] = 200 end
		if not fuelTicks[1560] then fuelTicks[1560] = 300 end
		if not fuelTicks[1552] then fuelTicks[1552] = 300 end
		if not fuelTicks[1194] then fuelTicks[1194] = 800 end
		if not fuelTicks[1039] then fuelTicks[1039] = 300 end
		if not fuelTicks[1013] then fuelTicks[1013] = 300 end
		if not fuelTicks[1219] then fuelTicks[1219] = 300 end
		if not fuelTicks[1023] then fuelTicks[1023] = 100 end
		if not fuelTicks[1172] then fuelTicks[1172] = 200 end
		if not fuelTicks[1525] then fuelTicks[1525] = 150 end
		if not fuelTicks[1439] then fuelTicks[1439] = 300 end
		if not fuelTicks[1270] then fuelTicks[1270] = 300 end
		if not fuelTicks[1059] then fuelTicks[1059] = 300 end
		if not fuelTicks[1395] then fuelTicks[1395] = 300 end
		if not fuelTicks[1109] then fuelTicks[1109] = 100 end
		if not fuelTicks[1660] then fuelTicks[1660] = 4001 end
		if not fuelTicks[3098] then fuelTicks[3098] = 300 end
		if not fuelTicks[1758] then fuelTicks[1758] = 300 end
		if not fuelTicks[1993] then fuelTicks[1993] = 100 end
		if not fuelTicks[1490] then fuelTicks[1490] = 300 end
		if not fuelTicks[1465] then fuelTicks[1465] = 67 end
		if not fuelTicks[1121] then fuelTicks[1121] = 100 end
		if not fuelTicks[1496] then fuelTicks[1496] = 300 end
		if not fuelTicks[1471] then fuelTicks[1471] = 67 end
		if not fuelTicks[1127] then fuelTicks[1127] = 100 end
		if not fuelTicks[1233] then fuelTicks[1233] = 300 end
		if not fuelTicks[3015] then fuelTicks[3015] = 1200 end
		if not fuelTicks[1368] then fuelTicks[1368] = 100 end
		if not fuelTicks[3016] then fuelTicks[3016] = 1200 end
	end
	recBatch9()
	local function recBatch10()
		if not fuelTicks[1565] then fuelTicks[1565] = 200 end
		if not fuelTicks[1557] then fuelTicks[1557] = 300 end
		if not fuelTicks[1549] then fuelTicks[1549] = 300 end
		if not fuelTicks[1193] then fuelTicks[1193] = 800 end
		if not fuelTicks[1036] then fuelTicks[1036] = 300 end
		if not fuelTicks[1010] then fuelTicks[1010] = 300 end
		if not fuelTicks[1216] then fuelTicks[1216] = 300 end
		if not fuelTicks[1020] then fuelTicks[1020] = 100 end
		if not fuelTicks[1171] then fuelTicks[1171] = 200 end
		if not fuelTicks[1522] then fuelTicks[1522] = 150 end
		if not fuelTicks[1330] then fuelTicks[1330] = 300 end
		if not fuelTicks[1267] then fuelTicks[1267] = 300 end
		if not fuelTicks[1056] then fuelTicks[1056] = 300 end
		if not fuelTicks[1176] then fuelTicks[1176] = 300 end
		if not fuelTicks[3080] then fuelTicks[3080] = 20000 end
		if not fuelTicks[1760] then fuelTicks[1760] = 300 end
		if not fuelTicks[1486] then fuelTicks[1486] = 300 end
		if not fuelTicks[1461] then fuelTicks[1461] = 67 end
		if not fuelTicks[1117] then fuelTicks[1117] = 100 end
		if not fuelTicks[1491] then fuelTicks[1491] = 300 end
		if not fuelTicks[1466] then fuelTicks[1466] = 67 end
		if not fuelTicks[1122] then fuelTicks[1122] = 100 end
		if not fuelTicks[1488] then fuelTicks[1488] = 300 end
		if not fuelTicks[1463] then fuelTicks[1463] = 67 end
		if not fuelTicks[1119] then fuelTicks[1119] = 100 end
		if not fuelTicks[1753] then fuelTicks[1753] = 300 end
		if not fuelTicks[1485] then fuelTicks[1485] = 300 end
		if not fuelTicks[1460] then fuelTicks[1460] = 67 end
		if not fuelTicks[1116] then fuelTicks[1116] = 100 end
		if not fuelTicks[3023] then fuelTicks[3023] = 1200 end
		if not fuelTicks[1372] then fuelTicks[1372] = 100 end
		if not fuelTicks[3024] then fuelTicks[3024] = 1200 end
		if not fuelTicks[1569] then fuelTicks[1569] = 200 end
		if not fuelTicks[1561] then fuelTicks[1561] = 300 end
		if not fuelTicks[1553] then fuelTicks[1553] = 300 end
		if not fuelTicks[1197] then fuelTicks[1197] = 800 end
		if not fuelTicks[1040] then fuelTicks[1040] = 300 end
		if not fuelTicks[1014] then fuelTicks[1014] = 300 end
		if not fuelTicks[1220] then fuelTicks[1220] = 300 end
		if not fuelTicks[1024] then fuelTicks[1024] = 100 end
		if not fuelTicks[1041] then fuelTicks[1041] = 300 end
		if not fuelTicks[1173] then fuelTicks[1173] = 200 end
		if not fuelTicks[1526] then fuelTicks[1526] = 150 end
		if not fuelTicks[1440] then fuelTicks[1440] = 300 end
		if not fuelTicks[1271] then fuelTicks[1271] = 300 end
		if not fuelTicks[1060] then fuelTicks[1060] = 300 end
		if not fuelTicks[1086] then fuelTicks[1086] = 300 end
		if not fuelTicks[3009] then fuelTicks[3009] = 1200 end
		if not fuelTicks[1365] then fuelTicks[1365] = 100 end
		if not fuelTicks[3010] then fuelTicks[3010] = 1200 end
		if not fuelTicks[1175] then fuelTicks[1175] = 200 end
		if not fuelTicks[1234] then fuelTicks[1234] = 300 end
		if not fuelTicks[1299] then fuelTicks[1299] = 300 end
		if not fuelTicks[1188] then fuelTicks[1188] = 800 end
		if not fuelTicks[6] then fuelTicks[6] = 300 end
		if not fuelTicks[4] then fuelTicks[4] = 300 end
		if not fuelTicks[1213] then fuelTicks[1213] = 300 end
		if not fuelTicks[1017] then fuelTicks[1017] = 100 end
		if not fuelTicks[1166] then fuelTicks[1166] = 200 end
		if not fuelTicks[1519] then fuelTicks[1519] = 150 end
		if not fuelTicks[1159] then fuelTicks[1159] = 300 end
		if not fuelTicks[1264] then fuelTicks[1264] = 300 end
		if not fuelTicks[1053] then fuelTicks[1053] = 300 end
		if not fuelTicks[1484] then fuelTicks[1484] = 300 end
		if not fuelTicks[1459] then fuelTicks[1459] = 67 end
		if not fuelTicks[1115] then fuelTicks[1115] = 100 end
		if not fuelTicks[1489] then fuelTicks[1489] = 300 end
		if not fuelTicks[1464] then fuelTicks[1464] = 67 end
		if not fuelTicks[1120] then fuelTicks[1120] = 100 end
		if not fuelTicks[1493] then fuelTicks[1493] = 300 end
		if not fuelTicks[1468] then fuelTicks[1468] = 67 end
		if not fuelTicks[1124] then fuelTicks[1124] = 100 end
		if not fuelTicks[1497] then fuelTicks[1497] = 300 end
		if not fuelTicks[1472] then fuelTicks[1472] = 67 end
		if not fuelTicks[1128] then fuelTicks[1128] = 100 end
		if not fuelTicks[1752] then fuelTicks[1752] = 50 end
		if not fuelTicks[1761] then fuelTicks[1761] = 300 end
		if not fuelTicks[3011] then fuelTicks[3011] = 1200 end
		if not fuelTicks[1366] then fuelTicks[1366] = 100 end
		if not fuelTicks[3012] then fuelTicks[3012] = 1200 end
		if not fuelTicks[1563] then fuelTicks[1563] = 200 end
		if not fuelTicks[1555] then fuelTicks[1555] = 300 end
		if not fuelTicks[1547] then fuelTicks[1547] = 300 end
		if not fuelTicks[1189] then fuelTicks[1189] = 800 end
		if not fuelTicks[1034] then fuelTicks[1034] = 300 end
		if not fuelTicks[1008] then fuelTicks[1008] = 300 end
		if not fuelTicks[1214] then fuelTicks[1214] = 300 end
		if not fuelTicks[1018] then fuelTicks[1018] = 100 end
		if not fuelTicks[1167] then fuelTicks[1167] = 200 end
		if not fuelTicks[1520] then fuelTicks[1520] = 150 end
		if not fuelTicks[1328] then fuelTicks[1328] = 300 end
		if not fuelTicks[1265] then fuelTicks[1265] = 300 end
		if not fuelTicks[1054] then fuelTicks[1054] = 300 end
		if not fuelTicks[201] then fuelTicks[201] = 100 end
		if not fuelTicks[1047] then fuelTicks[1047] = 300 end
		if not fuelTicks[1065] then fuelTicks[1065] = 300 end
		if not fuelTicks[1052] then fuelTicks[1052] = 300 end
		if not fuelTicks[1045] then fuelTicks[1045] = 300 end
		if not fuelTicks[1063] then fuelTicks[1063] = 300 end
		if not fuelTicks[1048] then fuelTicks[1048] = 300 end
		if not fuelTicks[1066] then fuelTicks[1066] = 300 end
		if not fuelTicks[1049] then fuelTicks[1049] = 300 end
		if not fuelTicks[1067] then fuelTicks[1067] = 300 end
		if not fuelTicks[1046] then fuelTicks[1046] = 300 end
		if not fuelTicks[1064] then fuelTicks[1064] = 300 end
		if not fuelTicks[1051] then fuelTicks[1051] = 300 end
		if not fuelTicks[1068] then fuelTicks[1068] = 300 end
		if not fuelTicks[1050] then fuelTicks[1050] = 300 end
		if not fuelTicks[1061] then fuelTicks[1061] = 300 end
		if not fuelTicks[1044] then fuelTicks[1044] = 300 end
		if not fuelTicks[1062] then fuelTicks[1062] = 300 end
		if not fuelTicks[1391] then fuelTicks[1391] = 300 end
		if not fuelTicks[1483] then fuelTicks[1483] = 300 end
		if not fuelTicks[1458] then fuelTicks[1458] = 67 end
		if not fuelTicks[1114] then fuelTicks[1114] = 100 end
		if not fuelTicks[109] then fuelTicks[109] = 200 end
		if not fuelTicks[3046] then fuelTicks[3046] = 200 end
		if not fuelTicks[105] then fuelTicks[105] = 200 end
		if not fuelTicks[113] then fuelTicks[113] = 200 end
		if not fuelTicks[101] then fuelTicks[101] = 200 end
	end
	recBatch10()
	local function recBatch11()
		if not fuelTicks[1487] then fuelTicks[1487] = 300 end
		if not fuelTicks[1462] then fuelTicks[1462] = 67 end
		if not fuelTicks[1118] then fuelTicks[1118] = 100 end
	end
	recBatch11()
	if extra then
		populateExtra(extra)
	end
end

return GeneratedRecipeCatalog