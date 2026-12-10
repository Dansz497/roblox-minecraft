--!strict
-- Pure Luau math and gameplay constants reverse-engineered from Minecraft 1.21.1.
local McConstants = {
	BLOCK_SIZE = 3, -- 3 Roblox studs == 1 Minecraft meter
	CHUNK_SIZE = 16,
	CHUNK_HEIGHT = 64, -- Y = 0..63
	SEA_LEVEL = 20,
	DAY_TICKS = 24000,
	TICK_DURATION = 0.05, -- 20 TPS

	BLOCK_REACH_BLOCKS = 4.5,
	ENTITY_REACH_BLOCKS = 3.5,
	SAFE_FALL_DISTANCE = 3.0,

	-- FoodConstants.java
	START_SATURATION = 5.0,
	EXHAUSTION_DROP = 4.0,
	EXHAUSTION_JUMP = 0.05,
	EXHAUSTION_SPRINT_JUMP = 0.2,
	EXHAUSTION_MINE = 0.005,
	EXHAUSTION_ATTACK = 0.1,
	EXHAUSTION_SPRINT = 0.1,
	EXHAUSTION_SWIM = 0.01,
	EXHAUSTION_HEAL = 6.0,
	EXHAUSTION_DAMAGE = 0.1,
	SPRINT_FOOD_MIN = 6,
	HEAL_FOOD_MIN = 18,

	HOTBAR_SIZE = 9,
	MAIN_SIZE = 27,
	ARMOR_SIZE = 4,
	STORAGE_SLOTS = 36, -- 1..9 hotbar, 10..36 main
	TOTAL_SLOTS = 40, -- 37 helmet, 38 chest, 39 legs, 40 boots
	OFFHAND_SLOT = 50, -- InventoryMenu.java SHIELD_SLOT (offhand / left hand)
	MAX_STACK = 64,

	TOOL_SPEED = {
		[1] = 2.0, -- wood (Tiers.java)
		[2] = 4.0, -- stone
		[3] = 6.0, -- iron
		[4] = 8.0, -- diamond
		[5] = 12.0, -- gold
		[6] = 9.0, -- netherite
	},
}

-- Player.java:1642 getXpNeededForNextLevel
function McConstants.xpNeededForLevel(level: number): number
	if level >= 30 then
		return 112 + (level - 30) * 9
	elseif level >= 15 then
		return 37 + (level - 15) * 5
	end
	return 7 + level * 2
end

-- CombatRules.java:14 getDamageAfterAbsorb
function McConstants.damageAfterArmor(damage: number, defense: number, toughness: number): number
	if defense <= 0 or damage <= 0 then
		return damage
	end
	local f = 2.0 + toughness / 4.0
	local effective = math.clamp(defense - damage / f, defense * 0.2, 20.0)
	return damage * (1.0 - effective / 25.0)
end

-- FoodConstants.java:30 saturationByModifier
function McConstants.saturationByModifier(nutrition: number, mod: number): number
	return nutrition * mod * 2.0
end

-- BlockBehaviour.java:330 getDestroyProgress (per 0.05s tick)
function McConstants.destroyProgressPerTick(hardness: number, toolSpeed: number, canHarvest: boolean): number
	if hardness < 0 then
		return 0
	end
	if hardness == 0 then
		return 1
	end
	local divisor = if canHarvest then 30 else 100
	return toolSpeed / hardness / divisor
end

-- Player.java:1139 attack damage scale
function McConstants.attackStrengthDamage(baseDamage: number, scale: number): number
	local s = math.clamp(scale, 0, 1)
	return baseDamage * (0.2 + s * s * 0.8)
end

function McConstants.blockToStud(bx: number, by: number, bz: number): (number, number, number)
	local s = McConstants.BLOCK_SIZE
	return bx * s + s * 0.5, by * s + s * 0.5, bz * s + s * 0.5
end

function McConstants.studToBlock(sx: number, sy: number, sz: number): (number, number, number)
	local s = McConstants.BLOCK_SIZE
	return math.floor(sx / s), math.floor(sy / s), math.floor(sz / s)
end

return table.freeze(McConstants)
