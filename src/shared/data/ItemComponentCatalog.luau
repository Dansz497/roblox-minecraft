--!strict
-- Minecraft 1.21.1 Item DataComponents, Potions, Enchantments, Armor Trims, Goat Horns, Banner Patterns & Suspicious Stew catalog.
local ItemComponentCatalog = {}

local rgb = Color3.fromRGB

export type DataComponentDef = {
	index: number,
	id: string,
	constName: string,
	valueType: string,
	persistent: boolean,
	networkSynced: boolean,
	cacheEncoding: boolean,
}

export type PotionEffectEntry = {
	effectId: string,
	durationTicks: number,
	amplifier: number,
}

export type PotionTypeDef = {
	id: string,
	constName: string,
	baseName: string,
	colorHex: string,
	color: Color3,
	effects: { PotionEffectEntry },
}

export type EnchantmentDef = {
	id: string,
	maxLevel: number,
	weight: number,
	anvilCost: number,
	minCostBase: number,
	minCostPerLevel: number,
	maxCostBase: number,
	maxCostPerLevel: number,
	slots: { string },
	supportedItems: string,
	primaryItems: string?,
	exclusiveSet: string?,
	isTreasure: boolean,
	isCurse: boolean,
	tradeable: boolean,
	inEnchantingTable: boolean,
}

export type TrimMaterialDef = {
	id: string,
	assetName: string,
	itemName: string,
	itemId: number,
	itemModelIndex: number,
	colorHex: string,
	color: Color3,
	overrides: { [string]: string },
}

export type TrimPatternDef = {
	id: string,
	assetId: string,
	templateItemName: string,
	templateItemId: number,
	decal: boolean,
}

export type GoatHornInstrumentDef = {
	index: number,
	id: string,
	soundEvent: string,
	useDurationTicks: number,
	rangeBlocks: number,
}

export type BannerPatternDef = {
	id: string,
	assetId: string,
	translationKey: string,
	patternItemName: string?,
	patternItemId: number?,
}

export type SuspiciousStewEffectDef = {
	flowerName: string,
	itemId: number,
	effectId: string,
	seconds: number,
	durationTicks: number,
}

-- net.minecraft.core.component.DataComponents (57 entries)
ItemComponentCatalog.DATA_COMPONENTS = {
	["custom_data"] = { index = 1, id = "custom_data", constName = "CUSTOM_DATA", valueType = "CustomData", persistent = true, networkSynced = false, cacheEncoding = false },
	["max_stack_size"] = { index = 2, id = "max_stack_size", constName = "MAX_STACK_SIZE", valueType = "Integer", persistent = true, networkSynced = true, cacheEncoding = false },
	["max_damage"] = { index = 3, id = "max_damage", constName = "MAX_DAMAGE", valueType = "Integer", persistent = true, networkSynced = true, cacheEncoding = false },
	["damage"] = { index = 4, id = "damage", constName = "DAMAGE", valueType = "Integer", persistent = true, networkSynced = true, cacheEncoding = false },
	["unbreakable"] = { index = 5, id = "unbreakable", constName = "UNBREAKABLE", valueType = "Unbreakable", persistent = true, networkSynced = true, cacheEncoding = false },
	["custom_name"] = { index = 6, id = "custom_name", constName = "CUSTOM_NAME", valueType = "Component", persistent = true, networkSynced = true, cacheEncoding = true },
	["item_name"] = { index = 7, id = "item_name", constName = "ITEM_NAME", valueType = "Component", persistent = true, networkSynced = true, cacheEncoding = true },
	["lore"] = { index = 8, id = "lore", constName = "LORE", valueType = "ItemLore", persistent = true, networkSynced = true, cacheEncoding = true },
	["rarity"] = { index = 9, id = "rarity", constName = "RARITY", valueType = "Rarity", persistent = true, networkSynced = true, cacheEncoding = false },
	["enchantments"] = { index = 10, id = "enchantments", constName = "ENCHANTMENTS", valueType = "ItemEnchantments", persistent = true, networkSynced = true, cacheEncoding = true },
	["can_place_on"] = { index = 11, id = "can_place_on", constName = "CAN_PLACE_ON", valueType = "AdventureModePredicate", persistent = true, networkSynced = true, cacheEncoding = true },
	["can_break"] = { index = 12, id = "can_break", constName = "CAN_BREAK", valueType = "AdventureModePredicate", persistent = true, networkSynced = true, cacheEncoding = true },
	["attribute_modifiers"] = { index = 13, id = "attribute_modifiers", constName = "ATTRIBUTE_MODIFIERS", valueType = "ItemAttributeModifiers", persistent = true, networkSynced = true, cacheEncoding = true },
	["custom_model_data"] = { index = 14, id = "custom_model_data", constName = "CUSTOM_MODEL_DATA", valueType = "CustomModelData", persistent = true, networkSynced = true, cacheEncoding = false },
	["hide_additional_tooltip"] = { index = 15, id = "hide_additional_tooltip", constName = "HIDE_ADDITIONAL_TOOLTIP", valueType = "Unit", persistent = true, networkSynced = true, cacheEncoding = false },
	["hide_tooltip"] = { index = 16, id = "hide_tooltip", constName = "HIDE_TOOLTIP", valueType = "Unit", persistent = true, networkSynced = true, cacheEncoding = false },
	["repair_cost"] = { index = 17, id = "repair_cost", constName = "REPAIR_COST", valueType = "Integer", persistent = true, networkSynced = true, cacheEncoding = false },
	["creative_slot_lock"] = { index = 18, id = "creative_slot_lock", constName = "CREATIVE_SLOT_LOCK", valueType = "Unit", persistent = false, networkSynced = true, cacheEncoding = false },
	["enchantment_glint_override"] = { index = 19, id = "enchantment_glint_override", constName = "ENCHANTMENT_GLINT_OVERRIDE", valueType = "Boolean", persistent = true, networkSynced = true, cacheEncoding = false },
	["intangible_projectile"] = { index = 20, id = "intangible_projectile", constName = "INTANGIBLE_PROJECTILE", valueType = "Unit", persistent = true, networkSynced = false, cacheEncoding = false },
	["food"] = { index = 21, id = "food", constName = "FOOD", valueType = "FoodProperties", persistent = true, networkSynced = true, cacheEncoding = true },
	["fire_resistant"] = { index = 22, id = "fire_resistant", constName = "FIRE_RESISTANT", valueType = "Unit", persistent = true, networkSynced = true, cacheEncoding = false },
	["tool"] = { index = 23, id = "tool", constName = "TOOL", valueType = "Tool", persistent = true, networkSynced = true, cacheEncoding = true },
	["stored_enchantments"] = { index = 24, id = "stored_enchantments", constName = "STORED_ENCHANTMENTS", valueType = "ItemEnchantments", persistent = true, networkSynced = true, cacheEncoding = true },
	["dyed_color"] = { index = 25, id = "dyed_color", constName = "DYED_COLOR", valueType = "DyedItemColor", persistent = true, networkSynced = true, cacheEncoding = false },
	["map_color"] = { index = 26, id = "map_color", constName = "MAP_COLOR", valueType = "MapItemColor", persistent = true, networkSynced = true, cacheEncoding = false },
	["map_id"] = { index = 27, id = "map_id", constName = "MAP_ID", valueType = "MapId", persistent = true, networkSynced = true, cacheEncoding = false },
	["map_decorations"] = { index = 28, id = "map_decorations", constName = "MAP_DECORATIONS", valueType = "MapDecorations", persistent = true, networkSynced = false, cacheEncoding = true },
	["map_post_processing"] = { index = 29, id = "map_post_processing", constName = "MAP_POST_PROCESSING", valueType = "MapPostProcessing", persistent = false, networkSynced = true, cacheEncoding = false },
	["charged_projectiles"] = { index = 30, id = "charged_projectiles", constName = "CHARGED_PROJECTILES", valueType = "ChargedProjectiles", persistent = true, networkSynced = true, cacheEncoding = true },
	["bundle_contents"] = { index = 31, id = "bundle_contents", constName = "BUNDLE_CONTENTS", valueType = "BundleContents", persistent = true, networkSynced = true, cacheEncoding = true },
	["potion_contents"] = { index = 32, id = "potion_contents", constName = "POTION_CONTENTS", valueType = "PotionContents", persistent = true, networkSynced = true, cacheEncoding = true },
	["suspicious_stew_effects"] = { index = 33, id = "suspicious_stew_effects", constName = "SUSPICIOUS_STEW_EFFECTS", valueType = "SuspiciousStewEffects", persistent = true, networkSynced = true, cacheEncoding = true },
	["writable_book_content"] = { index = 34, id = "writable_book_content", constName = "WRITABLE_BOOK_CONTENT", valueType = "WritableBookContent", persistent = true, networkSynced = true, cacheEncoding = true },
	["written_book_content"] = { index = 35, id = "written_book_content", constName = "WRITTEN_BOOK_CONTENT", valueType = "WrittenBookContent", persistent = true, networkSynced = true, cacheEncoding = true },
	["trim"] = { index = 36, id = "trim", constName = "TRIM", valueType = "ArmorTrim", persistent = true, networkSynced = true, cacheEncoding = true },
	["debug_stick_state"] = { index = 37, id = "debug_stick_state", constName = "DEBUG_STICK_STATE", valueType = "DebugStickState", persistent = true, networkSynced = false, cacheEncoding = true },
	["entity_data"] = { index = 38, id = "entity_data", constName = "ENTITY_DATA", valueType = "CustomData", persistent = true, networkSynced = true, cacheEncoding = false },
	["bucket_entity_data"] = { index = 39, id = "bucket_entity_data", constName = "BUCKET_ENTITY_DATA", valueType = "CustomData", persistent = true, networkSynced = true, cacheEncoding = false },
	["block_entity_data"] = { index = 40, id = "block_entity_data", constName = "BLOCK_ENTITY_DATA", valueType = "CustomData", persistent = true, networkSynced = true, cacheEncoding = false },
	["instrument"] = { index = 41, id = "instrument", constName = "INSTRUMENT", valueType = "Holder<Instrument>", persistent = true, networkSynced = true, cacheEncoding = true },
	["ominous_bottle_amplifier"] = { index = 42, id = "ominous_bottle_amplifier", constName = "OMINOUS_BOTTLE_AMPLIFIER", valueType = "Integer", persistent = true, networkSynced = true, cacheEncoding = false },
	["jukebox_playable"] = { index = 43, id = "jukebox_playable", constName = "JUKEBOX_PLAYABLE", valueType = "JukeboxPlayable", persistent = true, networkSynced = true, cacheEncoding = false },
	["recipes"] = { index = 44, id = "recipes", constName = "RECIPES", valueType = "List<ResourceLocation>", persistent = true, networkSynced = false, cacheEncoding = true },
	["lodestone_tracker"] = { index = 45, id = "lodestone_tracker", constName = "LODESTONE_TRACKER", valueType = "LodestoneTracker", persistent = true, networkSynced = true, cacheEncoding = true },
	["firework_explosion"] = { index = 46, id = "firework_explosion", constName = "FIREWORK_EXPLOSION", valueType = "FireworkExplosion", persistent = true, networkSynced = true, cacheEncoding = true },
	["fireworks"] = { index = 47, id = "fireworks", constName = "FIREWORKS", valueType = "Fireworks", persistent = true, networkSynced = true, cacheEncoding = true },
	["profile"] = { index = 48, id = "profile", constName = "PROFILE", valueType = "ResolvableProfile", persistent = true, networkSynced = true, cacheEncoding = true },
	["note_block_sound"] = { index = 49, id = "note_block_sound", constName = "NOTE_BLOCK_SOUND", valueType = "ResourceLocation", persistent = true, networkSynced = true, cacheEncoding = false },
	["banner_patterns"] = { index = 50, id = "banner_patterns", constName = "BANNER_PATTERNS", valueType = "BannerPatternLayers", persistent = true, networkSynced = true, cacheEncoding = true },
	["base_color"] = { index = 51, id = "base_color", constName = "BASE_COLOR", valueType = "DyeColor", persistent = true, networkSynced = true, cacheEncoding = false },
	["pot_decorations"] = { index = 52, id = "pot_decorations", constName = "POT_DECORATIONS", valueType = "PotDecorations", persistent = true, networkSynced = true, cacheEncoding = true },
	["container"] = { index = 53, id = "container", constName = "CONTAINER", valueType = "ItemContainerContents", persistent = true, networkSynced = true, cacheEncoding = true },
	["block_state"] = { index = 54, id = "block_state", constName = "BLOCK_STATE", valueType = "BlockItemStateProperties", persistent = true, networkSynced = true, cacheEncoding = true },
	["bees"] = { index = 55, id = "bees", constName = "BEES", valueType = "List<BeehiveBlockEntity.Occupant>", persistent = true, networkSynced = true, cacheEncoding = true },
	["lock"] = { index = 56, id = "lock", constName = "LOCK", valueType = "LockCode", persistent = true, networkSynced = false, cacheEncoding = false },
	["container_loot"] = { index = 57, id = "container_loot", constName = "CONTAINER_LOOT", valueType = "SeededContainerLoot", persistent = true, networkSynced = false, cacheEncoding = false },
} :: { [string]: DataComponentDef }

-- net.minecraft.world.item.alchemy.Potions (46 entries)
ItemComponentCatalog.POTION_TYPES = {
	["water"] = { id = "water", constName = "WATER", baseName = "water", colorHex = "#385DC6", color = rgb(56, 93, 198), effects = {  } },
	["mundane"] = { id = "mundane", constName = "MUNDANE", baseName = "mundane", colorHex = "#385DC6", color = rgb(56, 93, 198), effects = {  } },
	["thick"] = { id = "thick", constName = "THICK", baseName = "thick", colorHex = "#385DC6", color = rgb(56, 93, 198), effects = {  } },
	["awkward"] = { id = "awkward", constName = "AWKWARD", baseName = "awkward", colorHex = "#385DC6", color = rgb(56, 93, 198), effects = {  } },
	["night_vision"] = { id = "night_vision", constName = "NIGHT_VISION", baseName = "night_vision", colorHex = "#C2FF66", color = rgb(194, 255, 102), effects = { { effectId = "night_vision", durationTicks = 3600, amplifier = 0 } } },
	["long_night_vision"] = { id = "long_night_vision", constName = "LONG_NIGHT_VISION", baseName = "night_vision", colorHex = "#C2FF66", color = rgb(194, 255, 102), effects = { { effectId = "night_vision", durationTicks = 9600, amplifier = 0 } } },
	["invisibility"] = { id = "invisibility", constName = "INVISIBILITY", baseName = "invisibility", colorHex = "#F6F6F6", color = rgb(246, 246, 246), effects = { { effectId = "invisibility", durationTicks = 3600, amplifier = 0 } } },
	["long_invisibility"] = { id = "long_invisibility", constName = "LONG_INVISIBILITY", baseName = "invisibility", colorHex = "#F6F6F6", color = rgb(246, 246, 246), effects = { { effectId = "invisibility", durationTicks = 9600, amplifier = 0 } } },
	["leaping"] = { id = "leaping", constName = "LEAPING", baseName = "leaping", colorHex = "#FDFF84", color = rgb(253, 255, 132), effects = { { effectId = "jump_boost", durationTicks = 3600, amplifier = 0 } } },
	["long_leaping"] = { id = "long_leaping", constName = "LONG_LEAPING", baseName = "leaping", colorHex = "#FDFF84", color = rgb(253, 255, 132), effects = { { effectId = "jump_boost", durationTicks = 9600, amplifier = 0 } } },
	["strong_leaping"] = { id = "strong_leaping", constName = "STRONG_LEAPING", baseName = "leaping", colorHex = "#FDFF84", color = rgb(253, 255, 132), effects = { { effectId = "jump_boost", durationTicks = 1800, amplifier = 1 } } },
	["fire_resistance"] = { id = "fire_resistance", constName = "FIRE_RESISTANCE", baseName = "fire_resistance", colorHex = "#FF9900", color = rgb(255, 153, 0), effects = { { effectId = "fire_resistance", durationTicks = 3600, amplifier = 0 } } },
	["long_fire_resistance"] = { id = "long_fire_resistance", constName = "LONG_FIRE_RESISTANCE", baseName = "fire_resistance", colorHex = "#FF9900", color = rgb(255, 153, 0), effects = { { effectId = "fire_resistance", durationTicks = 9600, amplifier = 0 } } },
	["swiftness"] = { id = "swiftness", constName = "SWIFTNESS", baseName = "swiftness", colorHex = "#33EBFF", color = rgb(51, 235, 255), effects = { { effectId = "speed", durationTicks = 3600, amplifier = 0 } } },
	["long_swiftness"] = { id = "long_swiftness", constName = "LONG_SWIFTNESS", baseName = "swiftness", colorHex = "#33EBFF", color = rgb(51, 235, 255), effects = { { effectId = "speed", durationTicks = 9600, amplifier = 0 } } },
	["strong_swiftness"] = { id = "strong_swiftness", constName = "STRONG_SWIFTNESS", baseName = "swiftness", colorHex = "#33EBFF", color = rgb(51, 235, 255), effects = { { effectId = "speed", durationTicks = 1800, amplifier = 1 } } },
	["slowness"] = { id = "slowness", constName = "SLOWNESS", baseName = "slowness", colorHex = "#8BAFE0", color = rgb(139, 175, 224), effects = { { effectId = "slowness", durationTicks = 1800, amplifier = 0 } } },
	["long_slowness"] = { id = "long_slowness", constName = "LONG_SLOWNESS", baseName = "slowness", colorHex = "#8BAFE0", color = rgb(139, 175, 224), effects = { { effectId = "slowness", durationTicks = 4800, amplifier = 0 } } },
	["strong_slowness"] = { id = "strong_slowness", constName = "STRONG_SLOWNESS", baseName = "slowness", colorHex = "#8BAFE0", color = rgb(139, 175, 224), effects = { { effectId = "slowness", durationTicks = 400, amplifier = 3 } } },
	["turtle_master"] = { id = "turtle_master", constName = "TURTLE_MASTER", baseName = "turtle_master", colorHex = "#8D82E6", color = rgb(141, 130, 230), effects = { { effectId = "slowness", durationTicks = 400, amplifier = 3 }, { effectId = "resistance", durationTicks = 400, amplifier = 2 } } },
	["long_turtle_master"] = { id = "long_turtle_master", constName = "LONG_TURTLE_MASTER", baseName = "turtle_master", colorHex = "#8D82E6", color = rgb(141, 130, 230), effects = { { effectId = "slowness", durationTicks = 800, amplifier = 3 }, { effectId = "resistance", durationTicks = 800, amplifier = 2 } } },
	["strong_turtle_master"] = { id = "strong_turtle_master", constName = "STRONG_TURTLE_MASTER", baseName = "turtle_master", colorHex = "#8D85E6", color = rgb(141, 133, 230), effects = { { effectId = "slowness", durationTicks = 400, amplifier = 5 }, { effectId = "resistance", durationTicks = 400, amplifier = 3 } } },
	["water_breathing"] = { id = "water_breathing", constName = "WATER_BREATHING", baseName = "water_breathing", colorHex = "#98DAC0", color = rgb(152, 218, 192), effects = { { effectId = "water_breathing", durationTicks = 3600, amplifier = 0 } } },
	["long_water_breathing"] = { id = "long_water_breathing", constName = "LONG_WATER_BREATHING", baseName = "water_breathing", colorHex = "#98DAC0", color = rgb(152, 218, 192), effects = { { effectId = "water_breathing", durationTicks = 9600, amplifier = 0 } } },
	["healing"] = { id = "healing", constName = "HEALING", baseName = "healing", colorHex = "#F82423", color = rgb(248, 36, 35), effects = { { effectId = "instant_health", durationTicks = 1, amplifier = 0 } } },
	["strong_healing"] = { id = "strong_healing", constName = "STRONG_HEALING", baseName = "healing", colorHex = "#F82423", color = rgb(248, 36, 35), effects = { { effectId = "instant_health", durationTicks = 1, amplifier = 1 } } },
	["harming"] = { id = "harming", constName = "HARMING", baseName = "harming", colorHex = "#A9656A", color = rgb(169, 101, 106), effects = { { effectId = "instant_damage", durationTicks = 1, amplifier = 0 } } },
	["strong_harming"] = { id = "strong_harming", constName = "STRONG_HARMING", baseName = "harming", colorHex = "#A9656A", color = rgb(169, 101, 106), effects = { { effectId = "instant_damage", durationTicks = 1, amplifier = 1 } } },
	["poison"] = { id = "poison", constName = "POISON", baseName = "poison", colorHex = "#87A363", color = rgb(135, 163, 99), effects = { { effectId = "poison", durationTicks = 900, amplifier = 0 } } },
	["long_poison"] = { id = "long_poison", constName = "LONG_POISON", baseName = "poison", colorHex = "#87A363", color = rgb(135, 163, 99), effects = { { effectId = "poison", durationTicks = 1800, amplifier = 0 } } },
	["strong_poison"] = { id = "strong_poison", constName = "STRONG_POISON", baseName = "poison", colorHex = "#87A363", color = rgb(135, 163, 99), effects = { { effectId = "poison", durationTicks = 432, amplifier = 1 } } },
	["regeneration"] = { id = "regeneration", constName = "REGENERATION", baseName = "regeneration", colorHex = "#CD5CAB", color = rgb(205, 92, 171), effects = { { effectId = "regeneration", durationTicks = 900, amplifier = 0 } } },
	["long_regeneration"] = { id = "long_regeneration", constName = "LONG_REGENERATION", baseName = "regeneration", colorHex = "#CD5CAB", color = rgb(205, 92, 171), effects = { { effectId = "regeneration", durationTicks = 1800, amplifier = 0 } } },
	["strong_regeneration"] = { id = "strong_regeneration", constName = "STRONG_REGENERATION", baseName = "regeneration", colorHex = "#CD5CAB", color = rgb(205, 92, 171), effects = { { effectId = "regeneration", durationTicks = 450, amplifier = 1 } } },
	["strength"] = { id = "strength", constName = "STRENGTH", baseName = "strength", colorHex = "#FFC700", color = rgb(255, 199, 0), effects = { { effectId = "strength", durationTicks = 3600, amplifier = 0 } } },
	["long_strength"] = { id = "long_strength", constName = "LONG_STRENGTH", baseName = "strength", colorHex = "#FFC700", color = rgb(255, 199, 0), effects = { { effectId = "strength", durationTicks = 9600, amplifier = 0 } } },
	["strong_strength"] = { id = "strong_strength", constName = "STRONG_STRENGTH", baseName = "strength", colorHex = "#FFC700", color = rgb(255, 199, 0), effects = { { effectId = "strength", durationTicks = 1800, amplifier = 1 } } },
	["weakness"] = { id = "weakness", constName = "WEAKNESS", baseName = "weakness", colorHex = "#484D48", color = rgb(72, 77, 72), effects = { { effectId = "weakness", durationTicks = 1800, amplifier = 0 } } },
	["long_weakness"] = { id = "long_weakness", constName = "LONG_WEAKNESS", baseName = "weakness", colorHex = "#484D48", color = rgb(72, 77, 72), effects = { { effectId = "weakness", durationTicks = 4800, amplifier = 0 } } },
	["luck"] = { id = "luck", constName = "LUCK", baseName = "luck", colorHex = "#59C106", color = rgb(89, 193, 6), effects = { { effectId = "luck", durationTicks = 6000, amplifier = 0 } } },
	["slow_falling"] = { id = "slow_falling", constName = "SLOW_FALLING", baseName = "slow_falling", colorHex = "#F3CFB9", color = rgb(243, 207, 185), effects = { { effectId = "slow_falling", durationTicks = 1800, amplifier = 0 } } },
	["long_slow_falling"] = { id = "long_slow_falling", constName = "LONG_SLOW_FALLING", baseName = "slow_falling", colorHex = "#F3CFB9", color = rgb(243, 207, 185), effects = { { effectId = "slow_falling", durationTicks = 4800, amplifier = 0 } } },
	["wind_charged"] = { id = "wind_charged", constName = "WIND_CHARGED", baseName = "wind_charged", colorHex = "#BDC9FF", color = rgb(189, 201, 255), effects = { { effectId = "wind_charged", durationTicks = 3600, amplifier = 0 } } },
	["weaving"] = { id = "weaving", constName = "WEAVING", baseName = "weaving", colorHex = "#78695A", color = rgb(120, 105, 90), effects = { { effectId = "weaving", durationTicks = 3600, amplifier = 0 } } },
	["oozing"] = { id = "oozing", constName = "OOZING", baseName = "oozing", colorHex = "#99FFA3", color = rgb(153, 255, 163), effects = { { effectId = "oozing", durationTicks = 3600, amplifier = 0 } } },
	["infested"] = { id = "infested", constName = "INFESTED", baseName = "infested", colorHex = "#8C9B8C", color = rgb(140, 155, 140), effects = { { effectId = "infested", durationTicks = 3600, amplifier = 0 } } },
} :: { [string]: PotionTypeDef }

-- net.minecraft.world.item.enchantment.Enchantments & data/minecraft/enchantment/*.json (42 entries)
ItemComponentCatalog.ENCHANTMENT_DEFS = {
	["aqua_affinity"] = { id = "aqua_affinity", maxLevel = 1, weight = 2, anvilCost = 4, minCostBase = 1, minCostPerLevel = 0, maxCostBase = 41, maxCostPerLevel = 0, slots = { "head" }, supportedItems = "#enchantable/head_armor", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["bane_of_arthropods"] = { id = "bane_of_arthropods", maxLevel = 5, weight = 5, anvilCost = 2, minCostBase = 5, minCostPerLevel = 8, maxCostBase = 25, maxCostPerLevel = 8, slots = { "mainhand" }, supportedItems = "#enchantable/weapon", primaryItems = "#enchantable/sword", exclusiveSet = "#exclusive_set/damage", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["binding_curse"] = { id = "binding_curse", maxLevel = 1, weight = 1, anvilCost = 8, minCostBase = 25, minCostPerLevel = 0, maxCostBase = 50, maxCostPerLevel = 0, slots = { "armor" }, supportedItems = "#enchantable/equippable", primaryItems = nil, exclusiveSet = nil, isTreasure = true, isCurse = true, tradeable = true, inEnchantingTable = false },
	["blast_protection"] = { id = "blast_protection", maxLevel = 4, weight = 2, anvilCost = 4, minCostBase = 5, minCostPerLevel = 8, maxCostBase = 13, maxCostPerLevel = 8, slots = { "armor" }, supportedItems = "#enchantable/armor", primaryItems = nil, exclusiveSet = "#exclusive_set/armor", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["breach"] = { id = "breach", maxLevel = 4, weight = 2, anvilCost = 4, minCostBase = 15, minCostPerLevel = 9, maxCostBase = 65, maxCostPerLevel = 9, slots = { "mainhand" }, supportedItems = "#enchantable/mace", primaryItems = nil, exclusiveSet = "#exclusive_set/damage", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["channeling"] = { id = "channeling", maxLevel = 1, weight = 1, anvilCost = 8, minCostBase = 25, minCostPerLevel = 0, maxCostBase = 50, maxCostPerLevel = 0, slots = { "mainhand" }, supportedItems = "#enchantable/trident", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["density"] = { id = "density", maxLevel = 5, weight = 5, anvilCost = 2, minCostBase = 5, minCostPerLevel = 8, maxCostBase = 25, maxCostPerLevel = 8, slots = { "mainhand" }, supportedItems = "#enchantable/mace", primaryItems = nil, exclusiveSet = "#exclusive_set/damage", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["depth_strider"] = { id = "depth_strider", maxLevel = 3, weight = 2, anvilCost = 4, minCostBase = 10, minCostPerLevel = 10, maxCostBase = 25, maxCostPerLevel = 10, slots = { "feet" }, supportedItems = "#enchantable/foot_armor", primaryItems = nil, exclusiveSet = "#exclusive_set/boots", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["efficiency"] = { id = "efficiency", maxLevel = 5, weight = 10, anvilCost = 1, minCostBase = 1, minCostPerLevel = 10, maxCostBase = 51, maxCostPerLevel = 10, slots = { "mainhand" }, supportedItems = "#enchantable/mining", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["feather_falling"] = { id = "feather_falling", maxLevel = 4, weight = 5, anvilCost = 2, minCostBase = 5, minCostPerLevel = 6, maxCostBase = 11, maxCostPerLevel = 6, slots = { "armor" }, supportedItems = "#enchantable/foot_armor", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["fire_aspect"] = { id = "fire_aspect", maxLevel = 2, weight = 2, anvilCost = 4, minCostBase = 10, minCostPerLevel = 20, maxCostBase = 60, maxCostPerLevel = 20, slots = { "mainhand" }, supportedItems = "#enchantable/fire_aspect", primaryItems = "#enchantable/sword", exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["fire_protection"] = { id = "fire_protection", maxLevel = 4, weight = 5, anvilCost = 2, minCostBase = 10, minCostPerLevel = 8, maxCostBase = 18, maxCostPerLevel = 8, slots = { "armor" }, supportedItems = "#enchantable/armor", primaryItems = nil, exclusiveSet = "#exclusive_set/armor", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["flame"] = { id = "flame", maxLevel = 1, weight = 2, anvilCost = 4, minCostBase = 20, minCostPerLevel = 0, maxCostBase = 50, maxCostPerLevel = 0, slots = { "mainhand" }, supportedItems = "#enchantable/bow", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["fortune"] = { id = "fortune", maxLevel = 3, weight = 2, anvilCost = 4, minCostBase = 15, minCostPerLevel = 9, maxCostBase = 65, maxCostPerLevel = 9, slots = { "mainhand" }, supportedItems = "#enchantable/mining_loot", primaryItems = nil, exclusiveSet = "#exclusive_set/mining", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["frost_walker"] = { id = "frost_walker", maxLevel = 2, weight = 2, anvilCost = 4, minCostBase = 10, minCostPerLevel = 10, maxCostBase = 25, maxCostPerLevel = 10, slots = { "feet" }, supportedItems = "#enchantable/foot_armor", primaryItems = nil, exclusiveSet = "#exclusive_set/boots", isTreasure = true, isCurse = false, tradeable = true, inEnchantingTable = false },
	["impaling"] = { id = "impaling", maxLevel = 5, weight = 2, anvilCost = 4, minCostBase = 1, minCostPerLevel = 8, maxCostBase = 21, maxCostPerLevel = 8, slots = { "mainhand" }, supportedItems = "#enchantable/trident", primaryItems = nil, exclusiveSet = "#exclusive_set/damage", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["infinity"] = { id = "infinity", maxLevel = 1, weight = 1, anvilCost = 8, minCostBase = 20, minCostPerLevel = 0, maxCostBase = 50, maxCostPerLevel = 0, slots = { "mainhand" }, supportedItems = "#enchantable/bow", primaryItems = nil, exclusiveSet = "#exclusive_set/bow", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["knockback"] = { id = "knockback", maxLevel = 2, weight = 5, anvilCost = 2, minCostBase = 5, minCostPerLevel = 20, maxCostBase = 55, maxCostPerLevel = 20, slots = { "mainhand" }, supportedItems = "#enchantable/sword", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["looting"] = { id = "looting", maxLevel = 3, weight = 2, anvilCost = 4, minCostBase = 15, minCostPerLevel = 9, maxCostBase = 65, maxCostPerLevel = 9, slots = { "mainhand" }, supportedItems = "#enchantable/sword", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["loyalty"] = { id = "loyalty", maxLevel = 3, weight = 5, anvilCost = 2, minCostBase = 12, minCostPerLevel = 7, maxCostBase = 50, maxCostPerLevel = 0, slots = { "mainhand" }, supportedItems = "#enchantable/trident", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["luck_of_the_sea"] = { id = "luck_of_the_sea", maxLevel = 3, weight = 2, anvilCost = 4, minCostBase = 15, minCostPerLevel = 9, maxCostBase = 65, maxCostPerLevel = 9, slots = { "mainhand" }, supportedItems = "#enchantable/fishing", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["lure"] = { id = "lure", maxLevel = 3, weight = 2, anvilCost = 4, minCostBase = 15, minCostPerLevel = 9, maxCostBase = 65, maxCostPerLevel = 9, slots = { "mainhand" }, supportedItems = "#enchantable/fishing", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["mending"] = { id = "mending", maxLevel = 1, weight = 2, anvilCost = 4, minCostBase = 25, minCostPerLevel = 25, maxCostBase = 75, maxCostPerLevel = 25, slots = { "any" }, supportedItems = "#enchantable/durability", primaryItems = nil, exclusiveSet = nil, isTreasure = true, isCurse = false, tradeable = true, inEnchantingTable = false },
	["multishot"] = { id = "multishot", maxLevel = 1, weight = 2, anvilCost = 4, minCostBase = 20, minCostPerLevel = 0, maxCostBase = 50, maxCostPerLevel = 0, slots = { "mainhand" }, supportedItems = "#enchantable/crossbow", primaryItems = nil, exclusiveSet = "#exclusive_set/crossbow", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["piercing"] = { id = "piercing", maxLevel = 4, weight = 10, anvilCost = 1, minCostBase = 1, minCostPerLevel = 10, maxCostBase = 50, maxCostPerLevel = 0, slots = { "mainhand" }, supportedItems = "#enchantable/crossbow", primaryItems = nil, exclusiveSet = "#exclusive_set/crossbow", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["power"] = { id = "power", maxLevel = 5, weight = 10, anvilCost = 1, minCostBase = 1, minCostPerLevel = 10, maxCostBase = 16, maxCostPerLevel = 10, slots = { "mainhand" }, supportedItems = "#enchantable/bow", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["projectile_protection"] = { id = "projectile_protection", maxLevel = 4, weight = 5, anvilCost = 2, minCostBase = 3, minCostPerLevel = 6, maxCostBase = 9, maxCostPerLevel = 6, slots = { "armor" }, supportedItems = "#enchantable/armor", primaryItems = nil, exclusiveSet = "#exclusive_set/armor", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["protection"] = { id = "protection", maxLevel = 4, weight = 10, anvilCost = 1, minCostBase = 1, minCostPerLevel = 11, maxCostBase = 12, maxCostPerLevel = 11, slots = { "armor" }, supportedItems = "#enchantable/armor", primaryItems = nil, exclusiveSet = "#exclusive_set/armor", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["punch"] = { id = "punch", maxLevel = 2, weight = 2, anvilCost = 4, minCostBase = 12, minCostPerLevel = 20, maxCostBase = 37, maxCostPerLevel = 20, slots = { "mainhand" }, supportedItems = "#enchantable/bow", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["quick_charge"] = { id = "quick_charge", maxLevel = 3, weight = 5, anvilCost = 2, minCostBase = 12, minCostPerLevel = 20, maxCostBase = 50, maxCostPerLevel = 0, slots = { "mainhand", "offhand" }, supportedItems = "#enchantable/crossbow", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["respiration"] = { id = "respiration", maxLevel = 3, weight = 2, anvilCost = 4, minCostBase = 10, minCostPerLevel = 10, maxCostBase = 40, maxCostPerLevel = 10, slots = { "head" }, supportedItems = "#enchantable/head_armor", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["riptide"] = { id = "riptide", maxLevel = 3, weight = 2, anvilCost = 4, minCostBase = 17, minCostPerLevel = 7, maxCostBase = 50, maxCostPerLevel = 0, slots = { "hand" }, supportedItems = "#enchantable/trident", primaryItems = nil, exclusiveSet = "#exclusive_set/riptide", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["sharpness"] = { id = "sharpness", maxLevel = 5, weight = 10, anvilCost = 1, minCostBase = 1, minCostPerLevel = 11, maxCostBase = 21, maxCostPerLevel = 11, slots = { "mainhand" }, supportedItems = "#enchantable/sharp_weapon", primaryItems = "#enchantable/sword", exclusiveSet = "#exclusive_set/damage", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["silk_touch"] = { id = "silk_touch", maxLevel = 1, weight = 1, anvilCost = 8, minCostBase = 15, minCostPerLevel = 0, maxCostBase = 65, maxCostPerLevel = 0, slots = { "mainhand" }, supportedItems = "#enchantable/mining_loot", primaryItems = nil, exclusiveSet = "#exclusive_set/mining", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["smite"] = { id = "smite", maxLevel = 5, weight = 5, anvilCost = 2, minCostBase = 5, minCostPerLevel = 8, maxCostBase = 25, maxCostPerLevel = 8, slots = { "mainhand" }, supportedItems = "#enchantable/weapon", primaryItems = "#enchantable/sword", exclusiveSet = "#exclusive_set/damage", isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["soul_speed"] = { id = "soul_speed", maxLevel = 3, weight = 1, anvilCost = 8, minCostBase = 10, minCostPerLevel = 10, maxCostBase = 25, maxCostPerLevel = 10, slots = { "feet" }, supportedItems = "#enchantable/foot_armor", primaryItems = nil, exclusiveSet = nil, isTreasure = true, isCurse = false, tradeable = false, inEnchantingTable = false },
	["sweeping_edge"] = { id = "sweeping_edge", maxLevel = 3, weight = 2, anvilCost = 4, minCostBase = 5, minCostPerLevel = 9, maxCostBase = 20, maxCostPerLevel = 9, slots = { "mainhand" }, supportedItems = "#enchantable/sword", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["swift_sneak"] = { id = "swift_sneak", maxLevel = 3, weight = 1, anvilCost = 8, minCostBase = 25, minCostPerLevel = 25, maxCostBase = 75, maxCostPerLevel = 25, slots = { "legs" }, supportedItems = "#enchantable/leg_armor", primaryItems = nil, exclusiveSet = nil, isTreasure = true, isCurse = false, tradeable = false, inEnchantingTable = false },
	["thorns"] = { id = "thorns", maxLevel = 3, weight = 1, anvilCost = 8, minCostBase = 10, minCostPerLevel = 20, maxCostBase = 60, maxCostPerLevel = 20, slots = { "any" }, supportedItems = "#enchantable/armor", primaryItems = "#enchantable/chest_armor", exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["unbreaking"] = { id = "unbreaking", maxLevel = 3, weight = 5, anvilCost = 2, minCostBase = 5, minCostPerLevel = 8, maxCostBase = 55, maxCostPerLevel = 8, slots = { "any" }, supportedItems = "#enchantable/durability", primaryItems = nil, exclusiveSet = nil, isTreasure = false, isCurse = false, tradeable = true, inEnchantingTable = true },
	["vanishing_curse"] = { id = "vanishing_curse", maxLevel = 1, weight = 1, anvilCost = 8, minCostBase = 25, minCostPerLevel = 0, maxCostBase = 50, maxCostPerLevel = 0, slots = { "any" }, supportedItems = "#enchantable/vanishing", primaryItems = nil, exclusiveSet = nil, isTreasure = true, isCurse = true, tradeable = true, inEnchantingTable = false },
	["wind_burst"] = { id = "wind_burst", maxLevel = 3, weight = 2, anvilCost = 4, minCostBase = 15, minCostPerLevel = 9, maxCostBase = 65, maxCostPerLevel = 9, slots = { "mainhand" }, supportedItems = "#enchantable/mace", primaryItems = nil, exclusiveSet = nil, isTreasure = true, isCurse = false, tradeable = false, inEnchantingTable = false },
} :: { [string]: EnchantmentDef }

-- net.minecraft.world.item.armortrim.TrimMaterials (10 materials)
ItemComponentCatalog.TRIM_MATERIALS = {
	["amethyst"] = { id = "amethyst", assetName = "amethyst", itemName = "amethyst_shard", itemId = 3039, itemModelIndex = 1.0, colorHex = "#9A5CC6", color = rgb(154, 92, 198), overrides = {  } },
	["copper"] = { id = "copper", assetName = "copper", itemName = "copper_ingot", itemId = 3041, itemModelIndex = 0.5, colorHex = "#B4684D", color = rgb(180, 104, 77), overrides = {  } },
	["diamond"] = { id = "diamond", assetName = "diamond", itemName = "diamond", itemId = 204, itemModelIndex = 0.8, colorHex = "#6EECD2", color = rgb(110, 236, 210), overrides = { ["diamond"] = "diamond_darker" } },
	["emerald"] = { id = "emerald", assetName = "emerald", itemName = "emerald", itemId = 3036, itemModelIndex = 0.7, colorHex = "#11A036", color = rgb(17, 160, 54), overrides = {  } },
	["gold"] = { id = "gold", assetName = "gold", itemName = "gold_ingot", itemId = 3043, itemModelIndex = 0.6, colorHex = "#DEB12D", color = rgb(222, 177, 45), overrides = { ["gold"] = "gold_darker" } },
	["iron"] = { id = "iron", assetName = "iron", itemName = "iron_ingot", itemId = 203, itemModelIndex = 0.2, colorHex = "#ECECEC", color = rgb(236, 236, 236), overrides = { ["iron"] = "iron_darker" } },
	["lapis"] = { id = "lapis", assetName = "lapis", itemName = "lapis_lazuli", itemId = 3037, itemModelIndex = 0.9, colorHex = "#416E97", color = rgb(65, 110, 151), overrides = {  } },
	["netherite"] = { id = "netherite", assetName = "netherite", itemName = "netherite_ingot", itemId = 3044, itemModelIndex = 0.3, colorHex = "#625859", color = rgb(98, 88, 89), overrides = { ["netherite"] = "netherite_darker" } },
	["quartz"] = { id = "quartz", assetName = "quartz", itemName = "quartz", itemId = 3038, itemModelIndex = 0.1, colorHex = "#E3D4C4", color = rgb(227, 212, 196), overrides = {  } },
	["redstone"] = { id = "redstone", assetName = "redstone", itemName = "redstone", itemId = 1161, itemModelIndex = 0.4, colorHex = "#971607", color = rgb(151, 22, 7), overrides = {  } },
} :: { [string]: TrimMaterialDef }

-- net.minecraft.world.item.armortrim.TrimPatterns (18 templates)
ItemComponentCatalog.TRIM_PATTERNS = {
	["bolt"] = { id = "bolt", assetId = "bolt", templateItemName = "bolt_armor_trim_smithing_template", templateItemId = 3336, decal = false },
	["coast"] = { id = "coast", assetId = "coast", templateItemName = "coast_armor_trim_smithing_template", templateItemId = 3321, decal = false },
	["dune"] = { id = "dune", assetId = "dune", templateItemName = "dune_armor_trim_smithing_template", templateItemId = 3320, decal = false },
	["eye"] = { id = "eye", assetId = "eye", templateItemName = "eye_armor_trim_smithing_template", templateItemId = 3324, decal = false },
	["flow"] = { id = "flow", assetId = "flow", templateItemName = "flow_armor_trim_smithing_template", templateItemId = 3335, decal = false },
	["host"] = { id = "host", assetId = "host", templateItemName = "host_armor_trim_smithing_template", templateItemId = 3334, decal = false },
	["raiser"] = { id = "raiser", assetId = "raiser", templateItemName = "raiser_armor_trim_smithing_template", templateItemId = 3333, decal = false },
	["rib"] = { id = "rib", assetId = "rib", templateItemName = "rib_armor_trim_smithing_template", templateItemId = 3328, decal = false },
	["sentry"] = { id = "sentry", assetId = "sentry", templateItemName = "sentry_armor_trim_smithing_template", templateItemId = 3319, decal = false },
	["shaper"] = { id = "shaper", assetId = "shaper", templateItemName = "shaper_armor_trim_smithing_template", templateItemId = 3331, decal = false },
	["silence"] = { id = "silence", assetId = "silence", templateItemName = "silence_armor_trim_smithing_template", templateItemId = 3332, decal = false },
	["snout"] = { id = "snout", assetId = "snout", templateItemName = "snout_armor_trim_smithing_template", templateItemId = 3327, decal = false },
	["spire"] = { id = "spire", assetId = "spire", templateItemName = "spire_armor_trim_smithing_template", templateItemId = 3329, decal = false },
	["tide"] = { id = "tide", assetId = "tide", templateItemName = "tide_armor_trim_smithing_template", templateItemId = 3326, decal = false },
	["vex"] = { id = "vex", assetId = "vex", templateItemName = "vex_armor_trim_smithing_template", templateItemId = 3325, decal = false },
	["ward"] = { id = "ward", assetId = "ward", templateItemName = "ward_armor_trim_smithing_template", templateItemId = 3323, decal = false },
	["wayfinder"] = { id = "wayfinder", assetId = "wayfinder", templateItemName = "wayfinder_armor_trim_smithing_template", templateItemId = 3330, decal = false },
	["wild"] = { id = "wild", assetId = "wild", templateItemName = "wild_armor_trim_smithing_template", templateItemId = 3322, decal = false },
} :: { [string]: TrimPatternDef }

-- net.minecraft.world.item.Instruments (8 goat horn instruments, useDuration=140, range=256)
ItemComponentCatalog.GOAT_HORN_INSTRUMENTS = {
	["ponder_goat_horn"] = { index = 0, id = "ponder_goat_horn", soundEvent = "item.goat_horn.sound.0", useDurationTicks = 140, rangeBlocks = 256 },
	["sing_goat_horn"] = { index = 1, id = "sing_goat_horn", soundEvent = "item.goat_horn.sound.1", useDurationTicks = 140, rangeBlocks = 256 },
	["seek_goat_horn"] = { index = 2, id = "seek_goat_horn", soundEvent = "item.goat_horn.sound.2", useDurationTicks = 140, rangeBlocks = 256 },
	["feel_goat_horn"] = { index = 3, id = "feel_goat_horn", soundEvent = "item.goat_horn.sound.3", useDurationTicks = 140, rangeBlocks = 256 },
	["admire_goat_horn"] = { index = 4, id = "admire_goat_horn", soundEvent = "item.goat_horn.sound.4", useDurationTicks = 140, rangeBlocks = 256 },
	["call_goat_horn"] = { index = 5, id = "call_goat_horn", soundEvent = "item.goat_horn.sound.5", useDurationTicks = 140, rangeBlocks = 256 },
	["yearn_goat_horn"] = { index = 6, id = "yearn_goat_horn", soundEvent = "item.goat_horn.sound.6", useDurationTicks = 140, rangeBlocks = 256 },
	["dream_goat_horn"] = { index = 7, id = "dream_goat_horn", soundEvent = "item.goat_horn.sound.7", useDurationTicks = 140, rangeBlocks = 256 },
} :: { [string]: GoatHornInstrumentDef }

-- net.minecraft.world.level.block.entity.BannerPatterns (43 patterns)
ItemComponentCatalog.BANNER_PATTERNS = {
	["base"] = { id = "base", assetId = "base", translationKey = "block.minecraft.banner.base", patternItemName = nil, patternItemId = nil },
	["square_bottom_left"] = { id = "square_bottom_left", assetId = "square_bottom_left", translationKey = "block.minecraft.banner.square_bottom_left", patternItemName = nil, patternItemId = nil },
	["square_bottom_right"] = { id = "square_bottom_right", assetId = "square_bottom_right", translationKey = "block.minecraft.banner.square_bottom_right", patternItemName = nil, patternItemId = nil },
	["square_top_left"] = { id = "square_top_left", assetId = "square_top_left", translationKey = "block.minecraft.banner.square_top_left", patternItemName = nil, patternItemId = nil },
	["square_top_right"] = { id = "square_top_right", assetId = "square_top_right", translationKey = "block.minecraft.banner.square_top_right", patternItemName = nil, patternItemId = nil },
	["stripe_bottom"] = { id = "stripe_bottom", assetId = "stripe_bottom", translationKey = "block.minecraft.banner.stripe_bottom", patternItemName = nil, patternItemId = nil },
	["stripe_top"] = { id = "stripe_top", assetId = "stripe_top", translationKey = "block.minecraft.banner.stripe_top", patternItemName = nil, patternItemId = nil },
	["stripe_left"] = { id = "stripe_left", assetId = "stripe_left", translationKey = "block.minecraft.banner.stripe_left", patternItemName = nil, patternItemId = nil },
	["stripe_right"] = { id = "stripe_right", assetId = "stripe_right", translationKey = "block.minecraft.banner.stripe_right", patternItemName = nil, patternItemId = nil },
	["stripe_center"] = { id = "stripe_center", assetId = "stripe_center", translationKey = "block.minecraft.banner.stripe_center", patternItemName = nil, patternItemId = nil },
	["stripe_middle"] = { id = "stripe_middle", assetId = "stripe_middle", translationKey = "block.minecraft.banner.stripe_middle", patternItemName = nil, patternItemId = nil },
	["stripe_downright"] = { id = "stripe_downright", assetId = "stripe_downright", translationKey = "block.minecraft.banner.stripe_downright", patternItemName = nil, patternItemId = nil },
	["stripe_downleft"] = { id = "stripe_downleft", assetId = "stripe_downleft", translationKey = "block.minecraft.banner.stripe_downleft", patternItemName = nil, patternItemId = nil },
	["small_stripes"] = { id = "small_stripes", assetId = "small_stripes", translationKey = "block.minecraft.banner.small_stripes", patternItemName = nil, patternItemId = nil },
	["cross"] = { id = "cross", assetId = "cross", translationKey = "block.minecraft.banner.cross", patternItemName = nil, patternItemId = nil },
	["straight_cross"] = { id = "straight_cross", assetId = "straight_cross", translationKey = "block.minecraft.banner.straight_cross", patternItemName = nil, patternItemId = nil },
	["triangle_bottom"] = { id = "triangle_bottom", assetId = "triangle_bottom", translationKey = "block.minecraft.banner.triangle_bottom", patternItemName = nil, patternItemId = nil },
	["triangle_top"] = { id = "triangle_top", assetId = "triangle_top", translationKey = "block.minecraft.banner.triangle_top", patternItemName = nil, patternItemId = nil },
	["triangles_bottom"] = { id = "triangles_bottom", assetId = "triangles_bottom", translationKey = "block.minecraft.banner.triangles_bottom", patternItemName = nil, patternItemId = nil },
	["triangles_top"] = { id = "triangles_top", assetId = "triangles_top", translationKey = "block.minecraft.banner.triangles_top", patternItemName = nil, patternItemId = nil },
	["diagonal_left"] = { id = "diagonal_left", assetId = "diagonal_left", translationKey = "block.minecraft.banner.diagonal_left", patternItemName = nil, patternItemId = nil },
	["diagonal_up_right"] = { id = "diagonal_up_right", assetId = "diagonal_up_right", translationKey = "block.minecraft.banner.diagonal_up_right", patternItemName = nil, patternItemId = nil },
	["diagonal_up_left"] = { id = "diagonal_up_left", assetId = "diagonal_up_left", translationKey = "block.minecraft.banner.diagonal_up_left", patternItemName = nil, patternItemId = nil },
	["diagonal_right"] = { id = "diagonal_right", assetId = "diagonal_right", translationKey = "block.minecraft.banner.diagonal_right", patternItemName = nil, patternItemId = nil },
	["circle"] = { id = "circle", assetId = "circle", translationKey = "block.minecraft.banner.circle", patternItemName = nil, patternItemId = nil },
	["rhombus"] = { id = "rhombus", assetId = "rhombus", translationKey = "block.minecraft.banner.rhombus", patternItemName = nil, patternItemId = nil },
	["half_vertical"] = { id = "half_vertical", assetId = "half_vertical", translationKey = "block.minecraft.banner.half_vertical", patternItemName = nil, patternItemId = nil },
	["half_horizontal"] = { id = "half_horizontal", assetId = "half_horizontal", translationKey = "block.minecraft.banner.half_horizontal", patternItemName = nil, patternItemId = nil },
	["half_vertical_right"] = { id = "half_vertical_right", assetId = "half_vertical_right", translationKey = "block.minecraft.banner.half_vertical_right", patternItemName = nil, patternItemId = nil },
	["half_horizontal_bottom"] = { id = "half_horizontal_bottom", assetId = "half_horizontal_bottom", translationKey = "block.minecraft.banner.half_horizontal_bottom", patternItemName = nil, patternItemId = nil },
	["border"] = { id = "border", assetId = "border", translationKey = "block.minecraft.banner.border", patternItemName = nil, patternItemId = nil },
	["curly_border"] = { id = "curly_border", assetId = "curly_border", translationKey = "block.minecraft.banner.curly_border", patternItemName = nil, patternItemId = nil },
	["gradient"] = { id = "gradient", assetId = "gradient", translationKey = "block.minecraft.banner.gradient", patternItemName = nil, patternItemId = nil },
	["gradient_up"] = { id = "gradient_up", assetId = "gradient_up", translationKey = "block.minecraft.banner.gradient_up", patternItemName = nil, patternItemId = nil },
	["bricks"] = { id = "bricks", assetId = "bricks", translationKey = "block.minecraft.banner.bricks", patternItemName = nil, patternItemId = nil },
	["globe"] = { id = "globe", assetId = "globe", translationKey = "block.minecraft.banner.globe", patternItemName = "globe_banner_pattern", patternItemId = 3309 },
	["creeper"] = { id = "creeper", assetId = "creeper", translationKey = "block.minecraft.banner.creeper", patternItemName = "creeper_banner_pattern", patternItemId = 3306 },
	["skull"] = { id = "skull", assetId = "skull", translationKey = "block.minecraft.banner.skull", patternItemName = "skull_banner_pattern", patternItemId = 3307 },
	["flower"] = { id = "flower", assetId = "flower", translationKey = "block.minecraft.banner.flower", patternItemName = "flower_banner_pattern", patternItemId = 3305 },
	["mojang"] = { id = "mojang", assetId = "mojang", translationKey = "block.minecraft.banner.mojang", patternItemName = "mojang_banner_pattern", patternItemId = 3308 },
	["piglin"] = { id = "piglin", assetId = "piglin", translationKey = "block.minecraft.banner.piglin", patternItemName = "piglin_banner_pattern", patternItemId = 3310 },
	["flow"] = { id = "flow", assetId = "flow", translationKey = "block.minecraft.banner.flow", patternItemName = "flow_banner_pattern", patternItemId = 3311 },
	["guster"] = { id = "guster", assetId = "guster", translationKey = "block.minecraft.banner.guster", patternItemName = "guster_banner_pattern", patternItemId = 3312 },
} :: { [string]: BannerPatternDef }

-- net.minecraft.world.level.block.Blocks FlowerBlock/WitherRoseBlock suspicious stew effects (14 flowers)
ItemComponentCatalog.SUSPICIOUS_STEW_EFFECTS = {
	[1131] = { flowerName = "dandelion", itemId = 1131, effectId = "saturation", seconds = 0.35, durationTicks = 7 },
	[1132] = { flowerName = "torchflower", itemId = 1132, effectId = "night_vision", seconds = 5, durationTicks = 100 },
	[1133] = { flowerName = "poppy", itemId = 1133, effectId = "night_vision", seconds = 5, durationTicks = 100 },
	[1134] = { flowerName = "blue_orchid", itemId = 1134, effectId = "saturation", seconds = 0.35, durationTicks = 7 },
	[1135] = { flowerName = "allium", itemId = 1135, effectId = "fire_resistance", seconds = 4, durationTicks = 80 },
	[1136] = { flowerName = "azure_bluet", itemId = 1136, effectId = "blindness", seconds = 8, durationTicks = 160 },
	[1137] = { flowerName = "red_tulip", itemId = 1137, effectId = "weakness", seconds = 9, durationTicks = 180 },
	[1138] = { flowerName = "orange_tulip", itemId = 1138, effectId = "weakness", seconds = 9, durationTicks = 180 },
	[1139] = { flowerName = "white_tulip", itemId = 1139, effectId = "weakness", seconds = 9, durationTicks = 180 },
	[1140] = { flowerName = "pink_tulip", itemId = 1140, effectId = "weakness", seconds = 9, durationTicks = 180 },
	[1141] = { flowerName = "oxeye_daisy", itemId = 1141, effectId = "regeneration", seconds = 8, durationTicks = 160 },
	[1142] = { flowerName = "cornflower", itemId = 1142, effectId = "jump_boost", seconds = 6, durationTicks = 120 },
	[1143] = { flowerName = "wither_rose", itemId = 1143, effectId = "wither", seconds = 8, durationTicks = 160 },
	[1144] = { flowerName = "lily_of_the_valley", itemId = 1144, effectId = "poison", seconds = 12, durationTicks = 240 },
} :: { [number]: SuspiciousStewEffectDef }

-- Fast secondary lookup maps
ItemComponentCatalog.STEW_EFFECTS_BY_FLOWER = (function(): { [string]: SuspiciousStewEffectDef }
	local map: { [string]: SuspiciousStewEffectDef } = {}
	for _, def in ItemComponentCatalog.SUSPICIOUS_STEW_EFFECTS do
		map[def.flowerName] = def
	end
	return map
end)()

ItemComponentCatalog.TRIM_MATERIAL_BY_ITEM_ID = (function(): { [number]: TrimMaterialDef }
	local map: { [number]: TrimMaterialDef } = {}
	for _, def in ItemComponentCatalog.TRIM_MATERIALS do
		map[def.itemId] = def
	end
	return map
end)()

ItemComponentCatalog.TRIM_PATTERN_BY_ITEM_ID = (function(): { [number]: TrimPatternDef }
	local map: { [number]: TrimPatternDef } = {}
	for _, def in ItemComponentCatalog.TRIM_PATTERNS do
		map[def.templateItemId] = def
	end
	return map
end)()

function ItemComponentCatalog.getDataComponent(id: string): DataComponentDef?
	return ItemComponentCatalog.DATA_COMPONENTS[id]
end

function ItemComponentCatalog.getPotionType(id: string): PotionTypeDef?
	return ItemComponentCatalog.POTION_TYPES[id]
end

function ItemComponentCatalog.getEnchantment(id: string): EnchantmentDef?
	return ItemComponentCatalog.ENCHANTMENT_DEFS[id]
end

function ItemComponentCatalog.getSuspiciousStewByFlower(itemIdOrName: number | string): SuspiciousStewEffectDef?
	if type(itemIdOrName) == "number" then
		return ItemComponentCatalog.SUSPICIOUS_STEW_EFFECTS[itemIdOrName]
	end
	return ItemComponentCatalog.STEW_EFFECTS_BY_FLOWER[itemIdOrName]
end

return ItemComponentCatalog
