--!strict
-- Minecraft 1.21.1 Potion & MobEffect registry shared by projectiles, status effects, and UI.
local PotionData = {}

export type EffectId =
	"speed"
	| "slowness"
	| "haste"
	| "mining_fatigue"
	| "strength"
	| "weakness"
	| "resistance"
	| "regeneration"
	| "poison"
	| "fire_resistance"
	| "leaping"
	| "slow_falling"

export type PotionDef = {
	id: string,
	name: string,
	color: Color3,
	isWater: boolean?,
	heal: number?,
	harm: number?,
	effectId: EffectId?,
	durationSec: number?,
	beneficial: boolean?,
}

local rgb = Color3.fromRGB

local byId: { [string]: PotionDef } = {
	healing = {
		id = "healing",
		name = "Healing",
		color = rgb(248, 36, 35),
		heal = 4,
		beneficial = true,
	},
	harming = {
		id = "harming",
		name = "Harming",
		color = rgb(169, 101, 106),
		harm = 6,
		beneficial = false,
	},
	poison = {
		id = "poison",
		name = "Poison",
		color = rgb(135, 163, 99),
		effectId = "poison",
		durationSec = 45,
		beneficial = false,
	},
	regeneration = {
		id = "regeneration",
		name = "Regeneration",
		color = rgb(205, 92, 171),
		effectId = "regeneration",
		durationSec = 45,
		beneficial = true,
	},
	swiftness = {
		id = "swiftness",
		name = "Swiftness",
		color = rgb(51, 235, 255),
		effectId = "speed",
		durationSec = 180,
		beneficial = true,
	},
	slowness = {
		id = "slowness",
		name = "Slowness",
		color = rgb(139, 175, 224),
		effectId = "slowness",
		durationSec = 90,
		beneficial = false,
	},
	strength = {
		id = "strength",
		name = "Strength",
		color = rgb(255, 199, 0),
		effectId = "strength",
		durationSec = 180,
		beneficial = true,
	},
	weakness = {
		id = "weakness",
		name = "Weakness",
		color = rgb(72, 77, 72),
		effectId = "weakness",
		durationSec = 90,
		beneficial = false,
	},
	fire_resistance = {
		id = "fire_resistance",
		name = "Fire Resistance",
		color = rgb(255, 153, 0),
		effectId = "fire_resistance",
		durationSec = 180,
		beneficial = true,
	},
	leaping = {
		id = "leaping",
		name = "Leaping",
		color = rgb(253, 255, 132),
		effectId = "leaping",
		durationSec = 180,
		beneficial = true,
	},
	slow_falling = {
		id = "slow_falling",
		name = "Slow Falling",
		color = rgb(243, 207, 185),
		effectId = "slow_falling",
		durationSec = 90,
		beneficial = true,
	},
	water = {
		id = "water",
		name = "Water",
		color = rgb(56, 93, 198),
		isWater = true,
		beneficial = true,
	},
}

PotionData.ById = byId

PotionData.CycleOrder = {
	"healing",
	"harming",
	"poison",
	"regeneration",
	"swiftness",
	"slowness",
	"strength",
	"weakness",
	"fire_resistance",
	"leaping",
	"slow_falling",
	"water",
}

local UNDEAD_MOBS: { [string]: boolean } = {
	Zombie = true,
	ZombieVillager = true,
	ZombifiedPiglin = true,
	Zoglin = true,
	ZombieHorse = true,
	Husk = true,
	Drowned = true,
	Skeleton = true,
	Stray = true,
	Bogged = true,
	WitherSkeleton = true,
	Wither = true,
	Phantom = true,
	SkeletonHorse = true,
}

local WATER_SENSITIVE_MOBS: { [string]: boolean } = {
	Blaze = true,
	Enderman = true,
	SnowGolem = true,
	Strider = true,
}

function PotionData.defaultForItemName(itemName: string): string
	if itemName == "lingering_potion" then
		return "poison"
	elseif itemName == "splash_potion" then
		return "healing"
	end
	return "water"
end

function PotionData.resolve(itemName: string, potionId: string?): PotionDef
	if potionId and byId[potionId] then
		return byId[potionId]
	end
	return byId[PotionData.defaultForItemName(itemName)]
end

function PotionData.nextPotionId(itemName: string, currentId: string?): string
	local resolved = PotionData.resolve(itemName, currentId).id
	local order = PotionData.CycleOrder
	for i, id in order do
		if id == resolved then
			return order[(i % #order) + 1]
		end
	end
	return order[1]
end

function PotionData.formatDisplayName(baseDisplayName: string, itemName: string, potionId: string?): string
	if itemName ~= "potion" and itemName ~= "splash_potion" and itemName ~= "lingering_potion" then
		return baseDisplayName
	end
	local def = PotionData.resolve(itemName, potionId)
	if def.isWater then
		if itemName == "splash_potion" then
			return "Splash Water Bottle"
		elseif itemName == "lingering_potion" then
			return "Lingering Water Bottle"
		end
		return "Water Bottle"
	end
	return string.format("%s of %s", baseDisplayName, def.name)
end

function PotionData.isUndeadMob(mobKind: string?): boolean
	return mobKind ~= nil and UNDEAD_MOBS[mobKind] == true
end

function PotionData.isWaterSensitiveMob(mobKind: string?): boolean
	return mobKind ~= nil and WATER_SENSITIVE_MOBS[mobKind] == true
end

return table.freeze(PotionData)
