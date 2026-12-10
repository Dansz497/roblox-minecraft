--!strict
-- Unified Minecraft 1.21.1 Item registry: blocks, tools, weapons, armor, food, materials.
local BlockData = require(script.Parent.Parent.data.BlockData)
local McConstants = require(script.Parent.Parent.config.McConstants)

export type BannerPatternEntry = {
	pattern: string,
	color: string,
}

export type ItemStack = {
	itemId: number,
	count: number,
	durability: number?,
	potionId: string?,
	enchants: { [string]: number }?,
	storedEnchants: { [string]: number }?,
	customName: string?,
	repairCost: number?,
	trimMaterial: string?,
	trimPattern: string?,
	bannerPatterns: { BannerPatternEntry }?,
	mapId: number?,
	mapScale: number?,
	mapLocked: boolean?,
	fireworkPower: number?,
	shulkerSlots: { [string]: any }?,
}

export type ArmorSlotType = "helmet" | "chestplate" | "leggings" | "boots"
local GeneratedItemCatalog = require(script.Parent.Parent.data.generated.GeneratedItemCatalog)
local ItemComponentCatalog = require(script.Parent.Parent.data.ItemComponentCatalog)

export type DataComponentDef = ItemComponentCatalog.DataComponentDef
export type PotionTypeDef = ItemComponentCatalog.PotionTypeDef
export type EnchantmentDef = ItemComponentCatalog.EnchantmentDef
export type TrimMaterialDef = ItemComponentCatalog.TrimMaterialDef
export type TrimPatternDef = ItemComponentCatalog.TrimPatternDef
export type GoatHornInstrumentDef = ItemComponentCatalog.GoatHornInstrumentDef
export type BannerPatternDef = ItemComponentCatalog.BannerPatternDef
export type SuspiciousStewEffectDef = ItemComponentCatalog.SuspiciousStewEffectDef

export type ToolKind = BlockData.ToolKind | "sword" | "mace" | "trident" | "shears"

export type ItemDef = {
	id: number,
	name: string,
	displayName: string,
	maxStack: number,
	iconColor: Color3,
	glyph: string?,
	blockId: number?,
	toolType: ToolKind?,
	tier: number?,
	harvestTier: number?,
	maxDurability: number?,
	attackDamage: number?,
	attackCooldown: number?,
	nutrition: number?,
	saturationMod: number?,
	absorptionBonus: number?,
	alwaysEdible: boolean?,
	armorSlot: ArmorSlotType?,
	defense: number?,
	toughness: number?,
	fuelTicks: number?,
	rarity: string?,
	fireResistant: boolean?,
}

local rgb = Color3.fromRGB
local items: { [number]: ItemDef } = {}

for id, def in BlockData.ById do
	if id > 0 and id < 1000 and not def.fluid then
		items[id] = {
			id = id,
			name = def.name,
			displayName = def.displayName,
			maxStack = McConstants.MAX_STACK,
			iconColor = def.topColor or def.color,
			blockId = id,
			fuelTicks = if id == 4 or id == 6 or id == 15 then 300 else nil,
		}
	end
end

local function reg(def: ItemDef)
	items[def.id] = def
end

local TIER_COLORS = {
	Wood = rgb(146, 108, 60),
	Stone = rgb(138, 138, 138),
	Iron = rgb(216, 216, 216),
	Diamond = rgb(75, 225, 218),
	Leather = rgb(160, 101, 64),
}

local function addToolSet(startId: number, toolType: ToolKind, label: string, glyph: string, dmgList: { number }, cooldowns: { number })
	local tiers = {
		{ name = "wooden", title = "Wooden", color = TIER_COLORS.Wood, uses = 59 },
		{ name = "stone", title = "Stone", color = TIER_COLORS.Stone, uses = 131 },
		{ name = "iron", title = "Iron", color = TIER_COLORS.Iron, uses = 250 },
		{ name = "diamond", title = "Diamond", color = TIER_COLORS.Diamond, uses = 1561 },
	}
	for t = 1, 4 do
		local info = tiers[t]
		reg({
			id = startId + t - 1,
			name = info.name .. "_" .. toolType,
			displayName = info.title .. " " .. label,
			maxStack = 1,
			iconColor = info.color,
			glyph = glyph,
			toolType = toolType,
			tier = t,
			maxDurability = info.uses,
			attackDamage = dmgList[t],
			attackCooldown = cooldowns[t],
		})
	end
end

addToolSet(101, "sword", "Sword", "/", { 4, 5, 6, 7 }, { 0.625, 0.625, 0.625, 0.625 })
addToolSet(105, "pickaxe", "Pickaxe", "T", { 2, 3, 4, 5 }, { 0.83, 0.83, 0.83, 0.83 })
addToolSet(109, "axe", "Axe", "P", { 7, 9, 9, 9 }, { 1.25, 1.25, 1.11, 1.0 })
addToolSet(113, "shovel", "Shovel", "i", { 2.5, 3.5, 4.5, 5.5 }, { 1.0, 1.0, 1.0, 1.0 })

reg({ id = 201, name = "stick", displayName = "Stick", maxStack = 64, iconColor = rgb(138, 102, 58), glyph = "|", fuelTicks = 100 })
reg({ id = 202, name = "coal", displayName = "Coal", maxStack = 64, iconColor = rgb(40, 40, 44), glyph = "*", fuelTicks = 1600 })
reg({ id = 203, name = "iron_ingot", displayName = "Iron Ingot", maxStack = 64, iconColor = rgb(220, 220, 224), glyph = "=" })
reg({ id = 204, name = "diamond", displayName = "Diamond", maxStack = 64, iconColor = rgb(86, 236, 230), glyph = "<>" })
reg({ id = 205, name = "raw_iron", displayName = "Raw Iron", maxStack = 64, iconColor = rgb(210, 174, 146), glyph = "o" })
reg({ id = 206, name = "leather", displayName = "Leather", maxStack = 64, iconColor = rgb(172, 104, 62), glyph = "L" })
reg({ id = 218, name = "gunpowder", displayName = "Gunpowder", maxStack = 64, iconColor = rgb(95, 95, 95), glyph = "::" })

reg({ id = 210, name = "apple", displayName = "Apple", maxStack = 64, iconColor = rgb(218, 46, 46), glyph = "a", nutrition = 4, saturationMod = 0.3 })
reg({ id = 211, name = "bread", displayName = "Bread", maxStack = 64, iconColor = rgb(198, 150, 74), glyph = "b", nutrition = 5, saturationMod = 0.6 })
reg({ id = 212, name = "beef", displayName = "Raw Beef", maxStack = 64, iconColor = rgb(196, 74, 74), glyph = "m", nutrition = 3, saturationMod = 0.3 })
reg({ id = 213, name = "cooked_beef", displayName = "Steak", maxStack = 64, iconColor = rgb(138, 66, 42), glyph = "M", nutrition = 8, saturationMod = 0.8 })
reg({ id = 214, name = "porkchop", displayName = "Raw Porkchop", maxStack = 64, iconColor = rgb(232, 134, 134), glyph = "p", nutrition = 3, saturationMod = 0.3 })
reg({ id = 215, name = "cooked_porkchop", displayName = "Cooked Porkchop", maxStack = 64, iconColor = rgb(186, 118, 78), glyph = "P", nutrition = 8, saturationMod = 0.8 })
reg({ id = 216, name = "rotten_flesh", displayName = "Rotten Flesh", maxStack = 64, iconColor = rgb(134, 90, 62), glyph = "~", nutrition = 4, saturationMod = 0.1 })
reg({ id = 217, name = "golden_apple", displayName = "Golden Apple", maxStack = 64, iconColor = rgb(246, 212, 60), glyph = "A", nutrition = 4, saturationMod = 1.2, absorptionBonus = 4 })

local function addArmorSet(startId: number, mat: string, label: string, color: Color3, defsList: { number }, durList: { number }, tough: number)
	local slots: { { slot: ArmorSlotType, title: string, glyph: string } } = {
		{ slot = "helmet", title = "Helmet", glyph = "H" },
		{ slot = "chestplate", title = "Chestplate", glyph = "C" },
		{ slot = "leggings", title = "Leggings", glyph = "L" },
		{ slot = "boots", title = "Boots", glyph = "B" },
	}
	for i = 1, 4 do
		local s = slots[i]
		reg({
			id = startId + i - 1,
			name = mat .. "_" .. s.slot,
			displayName = label .. " " .. s.title,
			maxStack = 1,
			iconColor = color,
			glyph = s.glyph,
			armorSlot = s.slot,
			defense = defsList[i],
			toughness = tough,
			maxDurability = durList[i],
		})
	end
end

addArmorSet(301, "leather", "Leather", TIER_COLORS.Leather, { 1, 3, 2, 1 }, { 55, 80, 75, 65 }, 0)
addArmorSet(305, "iron", "Iron", TIER_COLORS.Iron, { 2, 6, 5, 2 }, { 165, 240, 225, 195 }, 0)
addArmorSet(309, "diamond", "Diamond", TIER_COLORS.Diamond, { 3, 8, 6, 3 }, { 363, 528, 495, 429 }, 2)

local InventoryTypes = {
	HOTBAR_SIZE = McConstants.HOTBAR_SIZE,
	MAIN_SIZE = McConstants.MAIN_SIZE,
	ARMOR_SIZE = McConstants.ARMOR_SIZE,
	STORAGE_SLOTS = McConstants.STORAGE_SLOTS,
	TOTAL_SLOTS = McConstants.TOTAL_SLOTS,
	OFFHAND_SLOT = McConstants.OFFHAND_SLOT,
	DEFAULT_MAX_STACK = McConstants.MAX_STACK,
	Items = (function()
		GeneratedItemCatalog.populate(items)
		if items[3008] and not items[3008].maxDurability then
			items[3008].maxDurability = 432
		end
		return items
	end)(),
	ByName = (function(): { [string]: ItemDef }
		local map: { [string]: ItemDef } = {}
		for _, def in items do
			map[def.name] = def
		end
		return map
	end)(),
	AllIds = (function(): { number }
		local ids: { number } = {}
		for id in items do
			table.insert(ids, id)
		end
		table.sort(ids)
		return ids
	end)(),
	ComponentCatalog = ItemComponentCatalog,
	DATA_COMPONENTS = ItemComponentCatalog.DATA_COMPONENTS,
	POTION_TYPES = ItemComponentCatalog.POTION_TYPES,
	ENCHANTMENT_DEFS = ItemComponentCatalog.ENCHANTMENT_DEFS,
	TRIM_MATERIALS = ItemComponentCatalog.TRIM_MATERIALS,
	TRIM_PATTERNS = ItemComponentCatalog.TRIM_PATTERNS,
	GOAT_HORN_INSTRUMENTS = ItemComponentCatalog.GOAT_HORN_INSTRUMENTS,
	BANNER_PATTERNS = ItemComponentCatalog.BANNER_PATTERNS,
	SUSPICIOUS_STEW_EFFECTS = ItemComponentCatalog.SUSPICIOUS_STEW_EFFECTS,
}

function InventoryTypes.getArmorSlotIndex(slotType: ArmorSlotType): number
	if slotType == "helmet" then return 37 end
	if slotType == "chestplate" then return 38 end
	if slotType == "leggings" then return 39 end
	return 40
end

function InventoryTypes.isElytra(itemId: number): boolean
	return itemId == 3008 or (items[itemId] ~= nil and items[itemId].name == "elytra")
end

function InventoryTypes.isArmorAllowedInSlot(itemId: number, slotIndex: number): boolean
	if InventoryTypes.isElytra(itemId) then
		return slotIndex == 38
	end
	local def = items[itemId]
	if not def or not def.armorSlot then return false end
	return InventoryTypes.getArmorSlotIndex(def.armorSlot) == slotIndex
end

function InventoryTypes.getEquipTargetSlot(itemId: number): number?
	if InventoryTypes.isElytra(itemId) then
		return 38
	end
	local def = items[itemId]
	if not def then return nil end
	if def.armorSlot then
		return InventoryTypes.getArmorSlotIndex(def.armorSlot)
	end
	if def.name == "shield" or def.name == "totem_of_undying" or def.name == "filled_map" then
		return McConstants.OFFHAND_SLOT
	end
	return nil
end

local function shallowCopyNumMap(m: { [string]: number }?): { [string]: number }?
	if not m then return nil end
	local copy: { [string]: number } = {}
	local anyKey = false
	for k, v in m do
		copy[k] = v
		anyKey = true
	end
	return if anyKey then copy else nil
end

function InventoryTypes.cloneStack(s: ItemStack?): ItemStack?
	if not s then return nil end
	local bp: { BannerPatternEntry }? = nil
	if s.bannerPatterns then
		bp = {}
		for _, layer in s.bannerPatterns do
			table.insert(bp :: { BannerPatternEntry }, { pattern = layer.pattern, color = layer.color })
		end
	end
	local shSlots: { [string]: any }? = nil
	if s.shulkerSlots then
		shSlots = {}
		for k, sub in s.shulkerSlots do
			if type(sub) == "table" and type(sub.itemId) == "number" then
				(shSlots :: { [string]: any })[k] = InventoryTypes.cloneStack(sub :: ItemStack)
			end
		end
	end
	return {
		itemId = s.itemId,
		count = s.count,
		durability = s.durability,
		potionId = s.potionId,
		enchants = shallowCopyNumMap(s.enchants),
		storedEnchants = shallowCopyNumMap(s.storedEnchants),
		customName = s.customName,
		repairCost = s.repairCost,
		trimMaterial = s.trimMaterial,
		trimPattern = s.trimPattern,
		bannerPatterns = bp,
		mapId = s.mapId,
		mapScale = s.mapScale,
		mapLocked = s.mapLocked,
		fireworkPower = s.fireworkPower,
		shulkerSlots = shSlots,
	}
end

function InventoryTypes.hasRichMeta(s: ItemStack?): boolean
	if not s then return false end
	if s.enchants or s.storedEnchants or s.customName or s.repairCost or s.trimMaterial or s.trimPattern then
		return true
	end
	if s.bannerPatterns or s.mapId or s.mapScale or s.mapLocked or s.fireworkPower or s.shulkerSlots then
		return true
	end
	return false
end

function InventoryTypes.canMergeStacks(a: ItemStack, b: ItemStack): boolean
	if a.itemId ~= b.itemId or a.potionId ~= b.potionId then
		return false
	end
	if InventoryTypes.hasRichMeta(a) or InventoryTypes.hasRichMeta(b) then
		if a.customName ~= b.customName or a.mapId ~= b.mapId or a.fireworkPower ~= b.fireworkPower then
			return false
		end
		if a.enchants or b.enchants or a.storedEnchants or b.storedEnchants or a.shulkerSlots or b.shulkerSlots then
			return false
		end
		if a.bannerPatterns or b.bannerPatterns or a.trimMaterial or b.trimMaterial or a.trimPattern or b.trimPattern then
			return false
		end
	end
	return true
end

return table.freeze(InventoryTypes)
