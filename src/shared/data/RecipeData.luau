--!strict
-- Pure Luau crafting & smelting recipes from Minecraft 1.21.1 data/minecraft/recipe/*.
-- Supports 2x2 and 3x3 shaped offset matching + shapeless matching.
local GeneratedRecipeCatalog = require(script.Parent.Parent.data.generated.GeneratedRecipeCatalog)
local InventoryTypes = require(script.Parent.Parent.types.InventoryTypes)

export type RecipeOutput = { itemId: number, count: number }

export type ShapedRecipe = {
	kind: "shaped",
	w: number,
	h: number,
	pattern: { number }, -- row-major w*h item IDs (0 = empty)
	result: RecipeOutput,
}

export type ShapelessRecipe = {
	kind: "shapeless",
	ingredients: { number }, -- sorted item IDs
	result: RecipeOutput,
}

export type Recipe = ShapedRecipe | ShapelessRecipe

export type SmeltRecipe = {
	resultId: number,
	xp: number,
	cookTime: number, -- ticks (default 200)
}

local ID = {
	STONE = 1, COBBLESTONE = 5, PLANKS = 4, LOG = 6, SAND = 8,
	GLASS = 14, TABLE = 15, FURNACE = 16, TORCH = 17,
	STICK = 201, COAL = 202, IRON = 203, DIAMOND = 204, RAW_IRON = 205, LEATHER = 206,
	BEEF = 212, COOKED_BEEF = 213, PORK = 214, COOKED_PORK = 215,
	APPLE = 210, GOLD_APPLE = 217,
}

local RECIPES: { Recipe } = {
	-- Shapeless basics
	{ kind = "shapeless", ingredients = { ID.LOG }, result = { itemId = ID.PLANKS, count = 4 } },
	-- Sticks, Crafting Table, Furnace, Torch
	{ kind = "shaped", w = 1, h = 2, pattern = { ID.PLANKS, ID.PLANKS }, result = { itemId = ID.STICK, count = 4 } },
	{ kind = "shaped", w = 2, h = 2, pattern = { ID.PLANKS, ID.PLANKS, ID.PLANKS, ID.PLANKS }, result = { itemId = ID.TABLE, count = 1 } },
	{ kind = "shaped", w = 3, h = 3, pattern = {
		ID.COBBLESTONE, ID.COBBLESTONE, ID.COBBLESTONE,
		ID.COBBLESTONE, 0, ID.COBBLESTONE,
		ID.COBBLESTONE, ID.COBBLESTONE, ID.COBBLESTONE,
	}, result = { itemId = ID.FURNACE, count = 1 } },
	{ kind = "shaped", w = 1, h = 2, pattern = { ID.COAL, ID.STICK }, result = { itemId = ID.TORCH, count = 4 } },
}

local function addShaped(w: number, h: number, pattern: { number }, itemId: number, count: number)
	local recipe: ShapedRecipe = { kind = "shaped", w = w, h = h, pattern = pattern, result = { itemId = itemId, count = count } }
	table.insert(RECIPES, recipe)
end

local function addToolRecipes(matId: number, swordId: number, pickId: number, axeId: number, shovelId: number)
	local s = ID.STICK
	addShaped(1, 3, { matId, matId, s }, swordId, 1)
	addShaped(3, 3, { matId, matId, matId, 0, s, 0, 0, s, 0 }, pickId, 1)
	addShaped(2, 3, { matId, matId, matId, s, 0, s }, axeId, 1)
	addShaped(2, 3, { matId, matId, s, matId, s, 0 }, axeId, 1)
	addShaped(1, 3, { matId, s, s }, shovelId, 1)
end

local function addArmorRecipes(matId: number, helmId: number, chestId: number, legsId: number, bootsId: number)
	addShaped(3, 2, { matId, matId, matId, matId, 0, matId }, helmId, 1)
	addShaped(3, 3, { matId, 0, matId, matId, matId, matId, matId, matId, matId }, chestId, 1)
	addShaped(3, 3, { matId, matId, matId, matId, 0, matId, matId, 0, matId }, legsId, 1)
	addShaped(3, 2, { matId, 0, matId, matId, 0, matId }, bootsId, 1)
end

addToolRecipes(ID.PLANKS, 101, 105, 109, 113)
addToolRecipes(ID.COBBLESTONE, 102, 106, 110, 114)
addToolRecipes(ID.IRON, 103, 107, 111, 115)
addToolRecipes(ID.DIAMOND, 104, 108, 112, 116)

addArmorRecipes(ID.LEATHER, 301, 302, 303, 304)
addArmorRecipes(ID.IRON, 305, 306, 307, 308)
addArmorRecipes(ID.DIAMOND, 309, 310, 311, 312)

local SMELTING: { [number]: SmeltRecipe } = {
	[ID.RAW_IRON] = { resultId = ID.IRON, xp = 0.7, cookTime = 200 },
	[12] = { resultId = ID.IRON, xp = 0.7, cookTime = 200 }, -- iron_ore
	[ID.SAND] = { resultId = ID.GLASS, xp = 0.1, cookTime = 200 },
	[ID.COBBLESTONE] = { resultId = ID.STONE, xp = 0.1, cookTime = 200 },
	[ID.LOG] = { resultId = ID.COAL, xp = 0.15, cookTime = 200 },
	[ID.BEEF] = { resultId = ID.COOKED_BEEF, xp = 0.35, cookTime = 200 },
	[ID.PORK] = { resultId = ID.COOKED_PORK, xp = 0.35, cookTime = 200 },
}

local FUEL_TICKS: { [number]: number } = {
	[ID.COAL] = 1600,
	[ID.PLANKS] = 300,
	[ID.LOG] = 300,
	[ID.TABLE] = 300,
	[ID.STICK] = 100,
	[101] = 200,
	[105] = 200,
	[109] = 200,
	[113] = 200,
}

export type FurnaceLikeRecipe = {
	resultId: number,
	xp: number,
	cookTime: number,
}

export type StonecuttingRecipe = {
	id: string,
	ingredientId: number,
	resultId: number,
	count: number,
}

export type SmithingTransformRecipe = {
	id: string,
	templateId: number,
	baseId: number,
	additionId: number,
	resultId: number,
	count: number,
}

export type SmithingTrimRecipe = {
	id: string,
	patternId: string,
	templateId: number,
	baseTag: string,
	additionTag: string,
	allowedBaseIds: { number },
	allowedAdditionIds: { number },
}

export type SpecialRecipeDef = {
	id: string,
	serializer: string,
	category: string,
	kind: string,
	description: string,
}

export type BrewingContainerMix = {
	fromItemId: number,
	ingredientId: number,
	toItemId: number,
}

export type BrewingPotionMix = {
	fromPotion: string,
	ingredientId: number,
	toPotion: string,
	isStartMix: boolean,
}

export type BrewingCatalog = {
	containers: { number },
	containerMixes: { BrewingContainerMix },
	potionMixes: { BrewingPotionMix },
}

local BLASTING: { [number]: FurnaceLikeRecipe } = {}
local SMOKING: { [number]: FurnaceLikeRecipe } = {}
local CAMPFIRE_COOKING: { [number]: FurnaceLikeRecipe } = {}
local STONECUTTING: { StonecuttingRecipe } = {}
local SMITHING_TRANSFORM: { SmithingTransformRecipe } = {}
local SMITHING_TRIM: { SmithingTrimRecipe } = {}
local SPECIAL_RECIPES: { SpecialRecipeDef } = {}
local BREWING_RECIPES: BrewingCatalog = {
	containers = {},
	containerMixes = {},
	potionMixes = {},
}

local EXTRA: { [string]: any } = {
	blasting = BLASTING,
	smoking = SMOKING,
	campfireCooking = CAMPFIRE_COOKING,
	stonecutting = STONECUTTING,
	smithingTransform = SMITHING_TRANSFORM,
	smithingTrim = SMITHING_TRIM,
	specialRecipes = SPECIAL_RECIPES,
	brewingRecipes = BREWING_RECIPES,
}

GeneratedRecipeCatalog.populate(RECIPES, SMELTING, FUEL_TICKS, EXTRA)

local STONECUTTING_BY_INGREDIENT: { [number]: { StonecuttingRecipe } } = {}
for _, sc in STONECUTTING do
	local list = STONECUTTING_BY_INGREDIENT[sc.ingredientId]
	if not list then
		list = {}
		STONECUTTING_BY_INGREDIENT[sc.ingredientId] = list
	end
	table.insert(list, sc)
end

local TRIMMABLE_ARMOR_SET: { [number]: boolean } = {}
for _, id in (EXTRA.trimmableArmorIds :: { number }) or {} do
	TRIMMABLE_ARMOR_SET[id] = true
end

local TRIM_MATERIAL_SET: { [number]: boolean } = {}
for _, id in (EXTRA.trimMaterialIds :: { number }) or {} do
	TRIM_MATERIAL_SET[id] = true
end

local SMITHING_TRIM_BY_TEMPLATE: { [number]: SmithingTrimRecipe } = {}
for _, trimRec in SMITHING_TRIM do
	SMITHING_TRIM_BY_TEMPLATE[trimRec.templateId] = trimRec
end

local SPECIAL_BY_KEY: { [string]: SpecialRecipeDef } = {}
for _, specRec in SPECIAL_RECIPES do
	SPECIAL_BY_KEY[specRec.id] = specRec
	SPECIAL_BY_KEY[specRec.serializer] = specRec
	SPECIAL_BY_KEY[specRec.kind] = specRec
end

local BREW_CONTAINER_SET: { [number]: boolean } = {}
for _, cid in BREWING_RECIPES.containers do
	BREW_CONTAINER_SET[cid] = true
end

-- Minecraft 1.21.1 #minecraft:*_logs tag expansion -> Planks & #minecraft:logs_that_burn -> Charcoal (3035)
local EXTRA_LOG_TO_PLANKS: { { logs: { number }, planksId: number, count: number } } = {
	{ logs = { 1050, 1053, 1061 }, planksId = 4, count = 4 }, -- stripped_oak_log, oak_wood, stripped_oak_wood -> oak_planks
	{ logs = { 1044, 1054, 1062 }, planksId = 1008, count = 4 }, -- spruce
	{ logs = { 1045, 1055, 1063 }, planksId = 1009, count = 4 }, -- birch
	{ logs = { 1046, 1056, 1064 }, planksId = 1010, count = 4 }, -- jungle
	{ logs = { 1047, 1057, 1065 }, planksId = 1011, count = 4 }, -- acacia
	{ logs = { 1048, 1058, 1066 }, planksId = 1012, count = 4 }, -- cherry
	{ logs = { 1049, 1059, 1067 }, planksId = 1013, count = 4 }, -- dark_oak
	{ logs = { 1051, 1060, 1068 }, planksId = 1014, count = 4 }, -- mangrove
	{ logs = { 1052 }, planksId = 1015, count = 2 }, -- stripped_bamboo_block -> 2x bamboo_planks
	{ logs = { 1779, 1780, 1781 }, planksId = 1790, count = 4 }, -- crimson
	{ logs = { 1770, 1771, 1772 }, planksId = 1791, count = 4 }, -- warped
}
for _, group in EXTRA_LOG_TO_PLANKS do
	for _, logId in group.logs do
		local r: ShapelessRecipe = {
			kind = "shapeless",
			ingredients = { logId },
			result = { itemId = group.planksId, count = group.count },
		}
		table.insert(RECIPES, r)
	end
end

local LOGS_THAT_BURN = {
	6, 1034, 1035, 1036, 1037, 1038, 1039, 1040,
	1044, 1045, 1046, 1047, 1048, 1049, 1050, 1051,
	1053, 1054, 1055, 1056, 1057, 1058, 1059, 1060,
	1061, 1062, 1063, 1064, 1065, 1066, 1067, 1068,
}
for _, logId in LOGS_THAT_BURN do
	SMELTING[logId] = { resultId = 3035, xp = 0.15, cookTime = 200 } -- charcoal
	FUEL_TICKS[logId] = 300
end
for sapId = 1017, 1024 do
	FUEL_TICKS[sapId] = 100
end

local RecipeData = {
	Recipes = RECIPES,
	Smelting = SMELTING,
	FuelTicks = FUEL_TICKS,
	Blasting = BLASTING,
	BLASTING = BLASTING,
	Smoking = SMOKING,
	SMOKING = SMOKING,
	CampfireCooking = CAMPFIRE_COOKING,
	CAMPFIRE_COOKING = CAMPFIRE_COOKING,
	Stonecutting = STONECUTTING,
	STONECUTTING = STONECUTTING,
	SmithingTransform = SMITHING_TRANSFORM,
	SMITHING_TRANSFORM = SMITHING_TRANSFORM,
	SmithingTrim = SMITHING_TRIM,
	SMITHING_TRIM = SMITHING_TRIM,
	SpecialRecipes = SPECIAL_RECIPES,
	SPECIAL_RECIPES = SPECIAL_RECIPES,
	BrewingRecipes = BREWING_RECIPES,
	BREWING_RECIPES = BREWING_RECIPES,
}

-- Grid is row-major size x size (2x2 or 3x3) containing itemIds (0 = empty)
local function matchGrid(grid: { number }, size: number): RecipeOutput?
	local minX, maxX = size + 1, 0
	local minY, maxY = size + 1, 0
	local flat: { number } = {}

	for y = 1, size do
		for x = 1, size do
			local id = grid[(y - 1) * size + x] or 0
			if id > 0 then
				table.insert(flat, id)
				if x < minX then minX = x end
				if x > maxX then maxX = x end
				if y < minY then minY = y end
				if y > maxY then maxY = y end
			end
		end
	end

	if #flat == 0 then
		return nil
	end

	table.sort(flat)
	local gw = maxX - minX + 1
	local gh = maxY - minY + 1

	for _, recipe in RECIPES do
		if recipe.kind == "shapeless" then
			if #flat == #recipe.ingredients then
				local ok = true
				for i = 1, #flat do
					if flat[i] ~= recipe.ingredients[i] then
						ok = false
						break
					end
				end
				if ok then
					return recipe.result
				end
			end
		else
			if recipe.w == gw and recipe.h == gh then
				local ok = true
				for dy = 0, gh - 1 do
					for dx = 0, gw - 1 do
						local gid = grid[(minY + dy - 1) * size + (minX + dx)] or 0
						local pid = recipe.pattern[dy * recipe.w + dx + 1]
						if gid ~= pid then
							ok = false
							break
						end
					end
					if not ok then break end
				end
				if ok then
					return recipe.result
				end
			end
		end
	end

	return nil
end

local function normalizeTagId(id: number): number
	local def = InventoryTypes.Items[id]
	if not def then return id end
	local name = def.name
	if name ~= "oak_planks" and string.sub(name, -7) == "_planks" then
		return ID.PLANKS
	elseif name == "cobbled_deepslate" or name == "blackstone" then
		return ID.COBBLESTONE
	end
	return id
end

function RecipeData.normalizeTagId(id: number): number
	return normalizeTagId(id)
end

function RecipeData.matchesItemTag(invItemId: number, reqItemId: number): boolean
	if invItemId <= 0 or reqItemId <= 0 then
		return false
	end
	if invItemId == reqItemId then
		return true
	end
	return normalizeTagId(invItemId) == normalizeTagId(reqItemId)
end

function RecipeData.fitsGrid(recipe: Recipe, gridSize: number): boolean
	if recipe.kind == "shapeless" then
		return #recipe.ingredients <= (gridSize * gridSize)
	end
	return recipe.w <= gridSize and recipe.h <= gridSize
end

function RecipeData.getPlacementSlots(recipe: Recipe, gridSize: number): { [number]: number }
	local out: { [number]: number } = {}
	if not RecipeData.fitsGrid(recipe, gridSize) then
		return out
	end
	if recipe.kind == "shapeless" then
		for i, ingId in recipe.ingredients do
			if ingId > 0 then
				local zero = i - 1
				local row = math.floor(zero / gridSize)
				local col = zero % gridSize
				out[41 + row * 3 + col] = ingId
			end
		end
	else
		for dy = 0, recipe.h - 1 do
			for dx = 0, recipe.w - 1 do
				local pid = recipe.pattern[dy * recipe.w + dx + 1] or 0
				if pid > 0 then
					out[41 + dy * 3 + dx] = pid
				end
			end
		end
	end
	return out
end

function RecipeData.countIngredients(recipe: Recipe): { [number]: number }
	local need: { [number]: number } = {}
	local list = if recipe.kind == "shapeless" then recipe.ingredients else recipe.pattern
	for _, id in list do
		if id > 0 then
			local nid = normalizeTagId(id)
			need[nid] = (need[nid] or 0) + 1
		end
	end
	return need
end

function RecipeData.collectAvailableCounts(slots: { [number]: { itemId: number, count: number }? }): { [number]: number }
	local counts: { [number]: number } = {}
	local function addSlotRange(sFrom: number, sTo: number)
		for idx = sFrom, sTo do
			local st = slots[idx]
			if st and st.count > 0 then
				local nid = normalizeTagId(st.itemId)
				counts[nid] = (counts[nid] or 0) + st.count
			end
		end
	end
	addSlotRange(1, 36)
	addSlotRange(41, 49)
	return counts
end

function RecipeData.canCraftFromCounts(recipe: Recipe, availCounts: { [number]: number }, gridSize: number): boolean
	if not RecipeData.fitsGrid(recipe, gridSize) then
		return false
	end
	for nid, reqQty in RecipeData.countIngredients(recipe) do
		if (availCounts[nid] or 0) < reqQty then
			return false
		end
	end
	return true
end

function RecipeData.getCategory(recipe: Recipe): "Gear" | "Blocks" | "Misc"
	local def = InventoryTypes.Items[recipe.result.itemId]
	if not def then
		return "Misc"
	end
	if def.toolType ~= nil or def.armorSlot ~= nil or def.attackDamage ~= nil then
		return "Gear"
	end
	if def.blockId ~= nil then
		return "Blocks"
	end
	return "Misc"
end

function RecipeData.formatIngredientsSummary(recipe: Recipe): string
	local counts = RecipeData.countIngredients(recipe)
	local parts: { string } = {}
	for nid, qty in counts do
		local def = InventoryTypes.Items[nid]
		local label = if def then def.displayName else ("#" .. tostring(nid))
		if nid == ID.PLANKS then
			label = "Planks"
		elseif nid == ID.COBBLESTONE then
			label = "Cobblestone"
		end
		table.insert(parts, string.format("%dx %s", qty, label))
	end
	table.sort(parts)
	return table.concat(parts, ", ")
end

function RecipeData.match(grid: { number }, size: number): RecipeOutput?
	local exact = matchGrid(grid, size)
	if exact then
		return exact
	end

	local changed = false
	local norm = table.create(size * size, 0)
	for i = 1, size * size do
		local id = grid[i] or 0
		if id > 0 then
			local nid = normalizeTagId(id)
			if nid ~= id then
				changed = true
			end
			norm[i] = nid
		end
	end
	if not changed then
		return nil
	end
	return matchGrid(norm, size)
end

function RecipeData.matchBlasting(ingredientId: number): FurnaceLikeRecipe?
	return BLASTING[ingredientId]
end

function RecipeData.matchSmoking(ingredientId: number): FurnaceLikeRecipe?
	return SMOKING[ingredientId]
end

function RecipeData.matchCampfireCooking(ingredientId: number): FurnaceLikeRecipe?
	return CAMPFIRE_COOKING[ingredientId]
end

function RecipeData.getStonecuttingOutputs(ingredientId: number): { StonecuttingRecipe }
	return STONECUTTING_BY_INGREDIENT[ingredientId] or {}
end

function RecipeData.matchSmithingTransform(templateId: number, baseId: number, additionId: number): SmithingTransformRecipe?
	for _, rec in SMITHING_TRANSFORM do
		if rec.templateId == templateId and rec.baseId == baseId and rec.additionId == additionId then
			return rec
		end
	end
	return nil
end

function RecipeData.matchSmithingTrim(templateId: number, baseId: number, additionId: number): SmithingTrimRecipe?
	local trimRec = SMITHING_TRIM_BY_TEMPLATE[templateId]
	if not trimRec then
		return nil
	end
	if not TRIMMABLE_ARMOR_SET[baseId] or not TRIM_MATERIAL_SET[additionId] then
		return nil
	end
	return trimRec
end

local function normalizeSpecialKey(idOrSerializer: string): string
	if string.sub(idOrSerializer, 1, 10) == "minecraft:" then
		return string.sub(idOrSerializer, 11)
	end
	return idOrSerializer
end

function RecipeData.getSpecialRecipe(idOrSerializer: string): SpecialRecipeDef?
	return SPECIAL_BY_KEY[normalizeSpecialKey(idOrSerializer)]
end

function RecipeData.isSpecialRecipe(idOrSerializer: string): boolean
	return SPECIAL_BY_KEY[normalizeSpecialKey(idOrSerializer)] ~= nil
end

function RecipeData.matchBrewing(baseItemId: number, fromPotion: string?, ingredientId: number): { toItemId: number, toPotion: string? }?
	if not BREW_CONTAINER_SET[baseItemId] then
		return nil
	end
	for _, cm in BREWING_RECIPES.containerMixes do
		if cm.fromItemId == baseItemId and cm.ingredientId == ingredientId then
			return { toItemId = cm.toItemId, toPotion = fromPotion }
		end
	end
	if fromPotion then
		for _, pm in BREWING_RECIPES.potionMixes do
			if pm.fromPotion == fromPotion and pm.ingredientId == ingredientId then
				return { toItemId = baseItemId, toPotion = pm.toPotion }
			end
		end
	end
	return nil
end

return RecipeData
