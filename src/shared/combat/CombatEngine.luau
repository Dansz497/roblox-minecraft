--!strict
-- Pure Minecraft 1.21.1 combat, weapon, enchantment, potion, and protection math engine.

local CombatEngine = {}

export type EnchantmentMap = { [string]: number }

export type Vec3Like = {
	X: number,
	Y: number,
	Z: number,
}

export type PotionEffectSpec = {
	effectId: string,
	durationSec: number,
	amplifier: number,
	isInstant: boolean?,
}

export type MeleeAttackParams = {
	baseDamage: number,
	meleeEffectModifier: number?,
	chargeScale: number,
	toolType: string?,
	weaponEnchants: EnchantmentMap?,
	targetKind: string?,
	targetIsWet: boolean?,
	attackerOnGround: boolean,
	attackerSprinting: boolean,
	attackerFallBlocks: number,
	attackerVelocityY: number?,
}

export type MeleeAttackResult = {
	primaryDamage: number,
	isCritical: boolean,
	isMaceSmash: boolean,
	isSweep: boolean,
	sweepDamage: number,
	sweepingRatio: number,
	sweepRadiusStuds: number,
	disablesShield: boolean,
	knockbackLevel: number,
	fireAspectSeconds: number,
	lootingLevel: number,
	breachLevel: number,
	baneSlownessDurationSec: number,
	baneSlownessAmplifier: number,
	windBurstLevel: number,
	windBurstLaunchSpeedStuds: number,
	windBurstRadiusBlocks: number,
	resetAttackerFall: boolean,
}

CombatEngine.SHIELD_DISABLE_SECONDS = 5.0
CombatEngine.SWEEP_RADIUS_STUDS = 3.0
CombatEngine.SWEEP_MIN_CHARGE = 0.9
CombatEngine.MACE_SMASH_FALL_THRESHOLD = 1.5
CombatEngine.MACE_KNOCKBACK_RADIUS_BLOCKS = 3.5
CombatEngine.WIND_BURST_RADIUS_BLOCKS = 3.5
CombatEngine.SPECTRAL_GLOW_SECONDS = 10.0
CombatEngine.TIPPED_DURATION_SCALE = 0.125
CombatEngine.MAX_EPF = 20

CombatEngine.UNDEAD_MOBS = {
	Zombie = true,
	Husk = true,
	Drowned = true,
	ZombieVillager = true,
	ZombifiedPiglin = true,
	Skeleton = true,
	Stray = true,
	WitherSkeleton = true,
	Bogged = true,
	Wither = true,
	Phantom = true,
	SkeletonHorse = true,
	ZombieHorse = true,
	Zoglin = true,
} :: { [string]: boolean }

CombatEngine.ARTHROPOD_MOBS = {
	Spider = true,
	CaveSpider = true,
	Silverfish = true,
	Endermite = true,
	Bee = true,
} :: { [string]: boolean }

CombatEngine.AQUATIC_MOBS = {
	Guardian = true,
	ElderGuardian = true,
	Squid = true,
	GlowSquid = true,
	Dolphin = true,
	Turtle = true,
	Cod = true,
	Salmon = true,
	Pufferfish = true,
	TropicalFish = true,
	Axolotl = true,
	Tadpole = true,
} :: { [string]: boolean }

local ENCHANT_ALIASES: { [string]: string } = {
	sharpness = "sharpness",
	smite = "smite",
	baneofarthropods = "bane_of_arthropods",
	bane_of_arthropods = "bane_of_arthropods",
	knockback = "knockback",
	fireaspect = "fire_aspect",
	fire_aspect = "fire_aspect",
	looting = "looting",
	sweepingedge = "sweeping_edge",
	sweeping_edge = "sweeping_edge",
	power = "power",
	punch = "punch",
	flame = "flame",
	infinity = "infinity",
	impaling = "impaling",
	loyalty = "loyalty",
	riptide = "riptide",
	channeling = "channeling",
	multishot = "multishot",
	piercing = "piercing",
	quickcharge = "quick_charge",
	quick_charge = "quick_charge",
	density = "density",
	breach = "breach",
	windburst = "wind_burst",
	wind_burst = "wind_burst",
	protection = "protection",
	fireprotection = "fire_protection",
	fire_protection = "fire_protection",
	featherfalling = "feather_falling",
	feather_falling = "feather_falling",
	blastprotection = "blast_protection",
	blast_protection = "blast_protection",
	projectileprotection = "projectile_protection",
	projectile_protection = "projectile_protection",
	thorns = "thorns",
	unbreaking = "unbreaking",
}

local FALLBACK_POTION_EFFECTS: { [string]: { effectId: string, durationSec: number, amplifier: number, isInstant: boolean? } } = {
	healing = { effectId = "instant_health", durationSec = 0, amplifier = 0, isInstant = true },
	strong_healing = { effectId = "instant_health", durationSec = 0, amplifier = 1, isInstant = true },
	harming = { effectId = "instant_damage", durationSec = 0, amplifier = 0, isInstant = true },
	strong_harming = { effectId = "instant_damage", durationSec = 0, amplifier = 1, isInstant = true },
	poison = { effectId = "poison", durationSec = 45, amplifier = 0 },
	long_poison = { effectId = "poison", durationSec = 90, amplifier = 0 },
	strong_poison = { effectId = "poison", durationSec = 21.6, amplifier = 1 },
	regeneration = { effectId = "regeneration", durationSec = 45, amplifier = 0 },
	long_regeneration = { effectId = "regeneration", durationSec = 90, amplifier = 0 },
	strong_regeneration = { effectId = "regeneration", durationSec = 22.5, amplifier = 1 },
	swiftness = { effectId = "speed", durationSec = 180, amplifier = 0 },
	long_swiftness = { effectId = "speed", durationSec = 480, amplifier = 0 },
	strong_swiftness = { effectId = "speed", durationSec = 90, amplifier = 1 },
	slowness = { effectId = "slowness", durationSec = 90, amplifier = 0 },
	long_slowness = { effectId = "slowness", durationSec = 240, amplifier = 0 },
	strong_slowness = { effectId = "slowness", durationSec = 20, amplifier = 3 },
	strength = { effectId = "strength", durationSec = 180, amplifier = 0 },
	long_strength = { effectId = "strength", durationSec = 480, amplifier = 0 },
	strong_strength = { effectId = "strength", durationSec = 90, amplifier = 1 },
	weakness = { effectId = "weakness", durationSec = 90, amplifier = 0 },
	long_weakness = { effectId = "weakness", durationSec = 240, amplifier = 0 },
	fire_resistance = { effectId = "fire_resistance", durationSec = 180, amplifier = 0 },
	long_fire_resistance = { effectId = "fire_resistance", durationSec = 480, amplifier = 0 },
	leaping = { effectId = "leaping", durationSec = 180, amplifier = 0 },
	slow_falling = { effectId = "slow_falling", durationSec = 90, amplifier = 0 },
	long_slow_falling = { effectId = "slow_falling", durationSec = 240, amplifier = 0 },
	night_vision = { effectId = "night_vision", durationSec = 180, amplifier = 0 },
	invisibility = { effectId = "invisibility", durationSec = 180, amplifier = 0 },
	water_breathing = { effectId = "water_breathing", durationSec = 180, amplifier = 0 },
}

function CombatEngine.isUndead(mobKind: string?): boolean
	return mobKind ~= nil and CombatEngine.UNDEAD_MOBS[mobKind] == true
end

function CombatEngine.isArthropod(mobKind: string?): boolean
	return mobKind ~= nil and CombatEngine.ARTHROPOD_MOBS[mobKind] == true
end

function CombatEngine.isAquatic(mobKind: string?): boolean
	return mobKind ~= nil and CombatEngine.AQUATIC_MOBS[mobKind] == true
end

function CombatEngine.normalizeEnchantId(raw: string): string
	local lower = string.lower(raw)
	local clean = string.gsub(lower, "^minecraft:", "")
	local compact = string.gsub(clean, "[%s%-_]", "")
	return ENCHANT_ALIASES[clean] or ENCHANT_ALIASES[compact] or clean
end

function CombatEngine.parseEnchantString(raw: string?): EnchantmentMap
	local out: EnchantmentMap = {}
	if type(raw) ~= "string" or raw == "" then
		return out
	end
	for entry in string.gmatch(raw, "[^,;]+") do
		local name, lvlStr = string.match(entry, "^%s*([^:=]+)[:=](%-?%d+)%s*$")
		if name and lvlStr then
			local lvl = tonumber(lvlStr)
			if lvl and lvl > 0 then
				out[CombatEngine.normalizeEnchantId(name)] = math.floor(lvl)
			end
		end
	end
	return out
end

function CombatEngine.encodeEnchantString(enchants: EnchantmentMap?): string
	if type(enchants) ~= "table" then
		return ""
	end
	local keys: { string } = {}
	for k, v in pairs(enchants) do
		if type(v) == "number" and v > 0 then
			table.insert(keys, CombatEngine.normalizeEnchantId(tostring(k)) .. ":" .. tostring(math.floor(v)))
		end
	end
	table.sort(keys)
	return table.concat(keys, ",")
end

function CombatEngine.mergeEnchantments(maps: { EnchantmentMap? }): EnchantmentMap
	local out: EnchantmentMap = {}
	for _, m in ipairs(maps) do
		if type(m) == "table" then
			for k, v in pairs(m) do
				if type(v) == "number" and v > 0 then
					local id = CombatEngine.normalizeEnchantId(tostring(k))
					local lvl = math.floor(v)
					if (out[id] or 0) < lvl then
						out[id] = lvl
					end
				end
			end
		end
	end
	return out
end

function CombatEngine.extractEnchantments(itemOrStack: any, extra: any?): EnchantmentMap
	local out: EnchantmentMap = {}
	local function absorb(src: any)
		if type(src) == "string" then
			local parsed = CombatEngine.parseEnchantString(src)
			for k, v in pairs(parsed) do
				if (out[k] or 0) < v then
					out[k] = v
				end
			end
		elseif type(src) == "table" then
			local nested = src.enchantments or src.enchants
			if nested ~= nil and nested ~= src then
				absorb(nested)
			end
			for k, v in pairs(src) do
				if type(k) == "string" and k ~= "enchantments" and k ~= "enchants" and type(v) == "number" and v > 0 then
					local id = CombatEngine.normalizeEnchantId(k)
					local lvl = math.floor(v)
					if (out[id] or 0) < lvl then
						out[id] = lvl
					end
				end
			end
		end
	end
	absorb(itemOrStack)
	absorb(extra)
	return out
end

function CombatEngine.getEnchantLevel(enchants: EnchantmentMap?, id: string): number
	if type(enchants) ~= "table" then
		return 0
	end
	local norm = CombatEngine.normalizeEnchantId(id)
	local val = enchants[norm] or enchants[id]
	if type(val) == "number" and val > 0 then
		return math.floor(val)
	end
	return 0
end

-- Sword Sweep (Player.java 1175-1228; Enchantments.java 718-723)
function CombatEngine.getSweepingEdgeRatio(level: number): number
	if level <= 0 then
		return 0
	end
	return level / (level + 1)
end

function CombatEngine.canSwordSweep(
	toolType: string?,
	chargeScale: number,
	onGround: boolean,
	sprinting: boolean,
	isCrit: boolean?
): boolean
	local isSword = toolType == "sword" or (toolType ~= nil and string.sub(toolType, -6) == "_sword")
	return isSword
		and chargeScale > CombatEngine.SWEEP_MIN_CHARGE
		and onGround
		and not sprinting
		and isCrit ~= true
end

function CombatEngine.computeSweepDamage(scaledBaseDamage: number, sweepingEdgeLevel: number): number
	return 1.0 + CombatEngine.getSweepingEdgeRatio(sweepingEdgeLevel) * math.max(0, scaledBaseDamage)
end

-- Axe Shield Disable (Player.java 902-904, 1313-1317)
function CombatEngine.canDisableShield(toolType: string?): boolean
	return toolType == "axe" or (toolType ~= nil and string.sub(toolType, -4) == "_axe")
end

function CombatEngine.isShieldBlockingActive(isBlocking: boolean, disabledUntil: number?, nowTime: number): boolean
	if not isBlocking then
		return false
	end
	if disabledUntil ~= nil and nowTime < disabledUntil then
		return false
	end
	return true
end

-- Mace Smash + Density + Wind Burst (MaceItem.java 84-135; Enchantments.java 1076-1147)
function CombatEngine.computeMaceSmashBonus(fallDistanceBlocks: number, densityLevel: number): number
	if fallDistanceBlocks <= CombatEngine.MACE_SMASH_FALL_THRESHOLD then
		return 0
	end
	local first3 = math.min(fallDistanceBlocks, 3.0)
	local next5 = math.max(0, math.min(fallDistanceBlocks, 8.0) - 3.0)
	local extra = math.max(0, fallDistanceBlocks - 8.0)
	local baseBonus = 4.0 * first3 + 2.0 * next5 + 1.0 * extra
	local densityBonus = math.max(0, densityLevel) * 0.5 * fallDistanceBlocks
	return baseBonus + densityBonus
end

function CombatEngine.computeMaceRadialKnockbackPower(
	fallDistanceBlocks: number,
	distBlocks: number,
	knockbackResistance: number?
): number
	if distBlocks >= CombatEngine.MACE_KNOCKBACK_RADIUS_BLOCKS then
		return 0
	end
	local fallMult = if fallDistanceBlocks > 5.0 then 2.0 else 1.0
	local kbRes = math.clamp(knockbackResistance or 0, 0, 1)
	return (CombatEngine.MACE_KNOCKBACK_RADIUS_BLOCKS - distBlocks) * 0.7 * fallMult * (1.0 - kbRes)
end

function CombatEngine.computeWindBurst(windBurstLevel: number, fallDistanceBlocks: number): {
	active: boolean,
	radiusBlocks: number,
	multiplier: number,
	attackerLaunchSpeedStuds: number,
}
	if windBurstLevel <= 0 or fallDistanceBlocks <= CombatEngine.MACE_SMASH_FALL_THRESHOLD then
		return {
			active = false,
			radiusBlocks = CombatEngine.WIND_BURST_RADIUS_BLOCKS,
			multiplier = 0,
			attackerLaunchSpeedStuds = 0,
		}
	end
	local lvl = math.floor(windBurstLevel)
	local lookup = { 1.2, 1.75, 2.2 }
	local mult = lookup[lvl] or (1.5 + 0.35 * (lvl - 1))
	return {
		active = true,
		radiusBlocks = CombatEngine.WIND_BURST_RADIUS_BLOCKS,
		multiplier = mult,
		attackerLaunchSpeedStuds = 32.0 * mult,
	}
end

function CombatEngine.computeWeaponBonusDamage(enchants: EnchantmentMap?, targetKind: string?, targetIsWet: boolean?): (number, number, number)
	local sharpLvl = CombatEngine.getEnchantLevel(enchants, "sharpness")
	local smiteLvl = CombatEngine.getEnchantLevel(enchants, "smite")
	local baneLvl = CombatEngine.getEnchantLevel(enchants, "bane_of_arthropods")
	local impalingLvl = CombatEngine.getEnchantLevel(enchants, "impaling")

	local bonus = 0
	if sharpLvl > 0 then
		bonus += 0.5 * sharpLvl + 0.5
	end
	if smiteLvl > 0 and CombatEngine.isUndead(targetKind) then
		bonus += 2.5 * smiteLvl
	end
	local baneSlowSec = 0
	local baneSlowAmp = 0
	if baneLvl > 0 and CombatEngine.isArthropod(targetKind) then
		bonus += 2.5 * baneLvl
		baneSlowSec = 1.0 + 0.5 * baneLvl
		baneSlowAmp = 3 -- Slowness IV
	end
	if impalingLvl > 0 and (CombatEngine.isAquatic(targetKind) or targetIsWet == true) then
		bonus += 2.5 * impalingLvl
	end
	return bonus, baneSlowSec, baneSlowAmp
end

function CombatEngine.computeMeleeAttack(params: MeleeAttackParams): MeleeAttackResult
	local charge = math.clamp(params.chargeScale, 0, 1)
	local rawBase = math.max(0, params.baseDamage + (params.meleeEffectModifier or 0))
	local scaledBase = rawBase * (0.2 + charge * charge * 0.8)

	local enchants = params.weaponEnchants or {}
	local densityLvl = CombatEngine.getEnchantLevel(enchants, "density")
	local breachLvl = CombatEngine.getEnchantLevel(enchants, "breach")
	local windBurstLvl = CombatEngine.getEnchantLevel(enchants, "wind_burst")
	local kbLvl = CombatEngine.getEnchantLevel(enchants, "knockback")
	local fireLvl = CombatEngine.getEnchantLevel(enchants, "fire_aspect")
	local lootingLvl = CombatEngine.getEnchantLevel(enchants, "looting")
	local sweepingLvl = CombatEngine.getEnchantLevel(enchants, "sweeping_edge")

	local isMace = params.toolType == "mace"
	local fallBlocks = math.max(0, params.attackerFallBlocks)
	local isMaceSmash = isMace and fallBlocks > CombatEngine.MACE_SMASH_FALL_THRESHOLD

	local smashBonus = if isMaceSmash then CombatEngine.computeMaceSmashBonus(fallBlocks, densityLvl) else 0

	local velY = params.attackerVelocityY or 0
	local isCrit = charge > 0.9
		and not params.attackerOnGround
		and not params.attackerSprinting
		and (velY < -0.5 or fallBlocks > 0.05)

	local hitBase = if isCrit then scaledBase * 1.5 else scaledBase
	local enchBonus, baneSlowSec, baneSlowAmp = CombatEngine.computeWeaponBonusDamage(enchants, params.targetKind, params.targetIsWet)
	local primaryDamage = hitBase + (smashBonus + enchBonus) * charge

	local isSweep = CombatEngine.canSwordSweep(
		params.toolType,
		charge,
		params.attackerOnGround,
		params.attackerSprinting,
		isCrit
	)
	local sweepRatio = CombatEngine.getSweepingEdgeRatio(sweepingLvl)
	local sweepDamage = if isSweep then CombatEngine.computeSweepDamage(scaledBase, sweepingLvl) else 0
	local burst = CombatEngine.computeWindBurst(windBurstLvl, fallBlocks)

	return {
		primaryDamage = primaryDamage,
		isCritical = isCrit,
		isMaceSmash = isMaceSmash,
		isSweep = isSweep,
		sweepDamage = sweepDamage,
		sweepingRatio = sweepRatio,
		sweepRadiusStuds = CombatEngine.SWEEP_RADIUS_STUDS,
		disablesShield = CombatEngine.canDisableShield(params.toolType),
		knockbackLevel = kbLvl + (if params.attackerSprinting and charge > 0.9 then 1 else 0),
		fireAspectSeconds = fireLvl * 4.0,
		lootingLevel = lootingLvl,
		breachLevel = breachLvl,
		baneSlownessDurationSec = baneSlowSec,
		baneSlownessAmplifier = baneSlowAmp,
		windBurstLevel = windBurstLvl,
		windBurstLaunchSpeedStuds = if isMaceSmash then burst.attackerLaunchSpeedStuds else 0,
		windBurstRadiusBlocks = CombatEngine.WIND_BURST_RADIUS_BLOCKS,
		resetAttackerFall = isMaceSmash,
	}
end

-- Crossbow, Bow, Trident, & Firework helpers
function CombatEngine.getCrossbowChargeDuration(quickChargeLevel: number): number
	return math.max(0.25, 1.25 - 0.25 * math.max(0, quickChargeLevel))
end

function CombatEngine.getMultishotSpreadAnglesDeg(multishotLevel: number): { number }
	if multishotLevel > 0 then
		return { -10, 0, 10 }
	end
	return { 0 }
end

function CombatEngine.rotateDirectionYawDeg(dx: number, dy: number, dz: number, yawDeg: number): (number, number, number)
	local rad = math.rad(yawDeg)
	local c = math.cos(rad)
	local s = math.sin(rad)
	local rx = dx * c - dz * s
	local rz = dx * s + dz * c
	local len = math.sqrt(rx * rx + dy * dy + rz * rz)
	if len <= 1e-6 then
		return 0, 0, -1
	end
	return rx / len, dy / len, rz / len
end

function CombatEngine.computeArrowDamage(baseDamage: number, speedBlocksPerTick: number, powerLevel: number, isCrit: boolean, critRand: number?): number
	local dmgBase = baseDamage + (if powerLevel > 0 then 0.5 * powerLevel else 0)
	local dmg = math.ceil(math.max(0, speedBlocksPerTick * dmgBase))
	if isCrit then
		local bonus = critRand or math.floor(dmg * 0.25 + 1)
		dmg += bonus
	end
	return dmg
end

function CombatEngine.computeFireworkExplosionDamage(explosionCount: number, distBlocks: number): number
	if distBlocks > 5.0 then
		return 0
	end
	local count = math.max(1, explosionCount)
	local maxDmg = 5.0 + count * 2.0
	local falloff = math.sqrt(math.max(0, (5.0 - distBlocks) / 5.0))
	return maxDmg * falloff
end

function CombatEngine.getTridentRiptideSpeedStuds(riptideLevel: number): number
	if riptideLevel <= 0 then
		return 0
	end
	local mcStrength = 1.5 + 0.75 * (math.floor(riptideLevel) - 1)
	return mcStrength * 28.0
end

function CombatEngine.computeLoyaltyVelocityStep(
	tridentPos: Vec3Like,
	ownerEyePos: Vec3Like,
	tridentVel: Vec3Like,
	loyaltyLevel: number,
	dt: number
): (number, number, number)
	local lvl = math.max(1, math.floor(loyaltyLevel))
	local dx = ownerEyePos.X - tridentPos.X
	local dy = ownerEyePos.Y - tridentPos.Y
	local dz = ownerEyePos.Z - tridentPos.Z
	local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
	if dist <= 1e-4 then
		return tridentVel.X, tridentVel.Y, tridentVel.Z
	end
	local tickScale = math.clamp(dt / 0.05, 0.1, 3.0)
	local damping = math.pow(0.95, tickScale)
	local accelStuds = 12.0 * lvl * tickScale
	local vx = tridentVel.X * damping + (dx / dist) * accelStuds
	local vy = tridentVel.Y * damping + (dy / dist) * accelStuds
	local vz = tridentVel.Z * damping + (dz / dist) * accelStuds
	return vx, vy, vz
end

local CATALOG_EFFECT_ALIAS: { [string]: string } = {
	jump_boost = "leaping",
	instant_health = "instant_health",
	instant_damage = "instant_damage",
}

function CombatEngine.resolveTippedArrowEffects(potionId: string?, itemComponentCatalog: any?, potionData: any?): ({ PotionEffectSpec }, any?)
	local pid = if type(potionId) == "string" and potionId ~= "" then potionId else "poison"
	local specs: { PotionEffectSpec } = {}
	local color: any = nil

	if type(itemComponentCatalog) == "table" and type(itemComponentCatalog.POTION_TYPES) == "table" then
		local entry = itemComponentCatalog.POTION_TYPES[pid] or itemComponentCatalog.POTION_TYPES["minecraft:" .. pid]
		if type(entry) == "table" and type(entry.effects) == "table" then
			color = entry.color
			local effectsList = entry.effects :: { any }
			for _, eff in ipairs(effectsList) do
				if type(eff) == "table" then
					local rawId = tostring((eff :: any).effectId or "")
					local effId = CATALOG_EFFECT_ALIAS[rawId] or rawId
					local durTicks = tonumber((eff :: any).durationTicks) or 0
					local isInstant = (effId == "instant_health" or effId == "instant_damage") or durTicks <= 1
					local durSec = if isInstant then 0 else math.max(1, math.floor(durTicks * CombatEngine.TIPPED_DURATION_SCALE)) * 0.05
					table.insert(specs, {
						effectId = effId,
						durationSec = durSec,
						amplifier = tonumber((eff :: any).amplifier) or 0,
						isInstant = isInstant,
					})
				end
			end
			return specs, color
		end
	end

	if type(potionData) == "table" and type(potionData.resolve) == "function" then
		local resolveFn: any = potionData.resolve
		local pd = resolveFn("tipped_arrow", pid)
		if type(pd) == "table" then
			color = pd.color
			if type(pd.effectId) == "string" and pd.effectId ~= "" then
				table.insert(specs, {
					effectId = pd.effectId,
					durationSec = math.max(0.05, (tonumber(pd.durationSec) or 0) * CombatEngine.TIPPED_DURATION_SCALE),
					amplifier = tonumber(pd.amplifier) or 0,
					isInstant = false,
				})
				return specs, color
			elseif pd.instantHealth or pd.instantDamage then
				table.insert(specs, {
					effectId = if pd.instantHealth then "instant_health" else "instant_damage",
					durationSec = 0,
					amplifier = if (tonumber(pd.instantHealth) or tonumber(pd.instantDamage) or 4) >= 8 then 1 else 0,
					isInstant = true,
				})
				return specs, color
			end
		end
	end

	local fb = FALLBACK_POTION_EFFECTS[pid] or FALLBACK_POTION_EFFECTS.poison
	table.insert(specs, {
		effectId = fb.effectId,
		durationSec = if fb.isInstant then 0 else math.max(0.05, fb.durationSec * CombatEngine.TIPPED_DURATION_SCALE),
		amplifier = fb.amplifier,
		isInstant = fb.isInstant,
	})
	return specs, color
end

-- Armor, Breach & EPF Defensive Protection (CombatRules.java; Enchantments.java 128-319)
function CombatEngine.computeDamageAfterArmor(damage: number, defense: number, toughness: number, breachLevel: number?): number
	if damage <= 0 then
		return 0
	end
	if defense <= 0 then
		return damage
	end
	local f = 2.0 + math.max(0, toughness) / 4.0
	local effDefense = math.clamp(defense - damage / f, defense * 0.2, 20.0)
	local effectiveness = effDefense / 25.0
	local breach = math.max(0, breachLevel or 0)
	if breach > 0 then
		effectiveness = math.clamp(effectiveness - 0.15 * breach, 0, 1)
	end
	return damage * (1.0 - effectiveness)
end

function CombatEngine.classifyDamageCause(cause: string?): {
	bypassesArmor: boolean,
	bypassesEnchants: boolean,
	bypassesShield: boolean,
	isFire: boolean,
	isFall: boolean,
	isExplosion: boolean,
	isProjectile: boolean,
}
	local c = string.lower(cause or "")
	local isFire = c == "fire" or c == "lava" or c == "on_fire" or c == "flame" or c == "blaze_fireball" or c == "magma" or c == "campfire"
	local isFall = c == "fall" or c == "mace_fall"
	local isExplosion = c == "explosion" or c == "creeper" or c == "tnt" or c == "firework" or c == "ghast_fireball" or c == "wither_skull"
	local isProjectile = c == "arrow" or c == "projectile" or c == "trident" or c == "spectral_arrow" or c == "tipped_arrow" or c == "shulker_bullet" or c == "snowball" or c == "wind_charge" or c == "ghast_fireball" or c == "blaze_fireball" or c == "wither_skull"
	local isSonicBoom = c == "sonic_boom"
	local isMagic = c == "magic" or c == "poison" or c == "wither" or c == "instant_damage" or c == "evoker_fangs" or c == "dragon_breath"
	local isVoid = c == "void" or c == "out_of_world"
	local isStarve = c == "starve" or c == "drown" or c == "suffocation"

	return {
		bypassesArmor = isSonicBoom or isMagic or isFall or isVoid or isStarve or c == "fire_tick" or c == "thorns",
		bypassesEnchants = isSonicBoom or isVoid or isStarve,
		bypassesShield = isSonicBoom or isFire or isFall or isMagic or isVoid or isStarve,
		isFire = isFire or c == "fire_tick",
		isFall = isFall,
		isExplosion = isExplosion,
		isProjectile = isProjectile,
	}
end

function CombatEngine.computeEpfFromArmor(armorEnchantMaps: { EnchantmentMap }, cause: string?): number
	local flags = CombatEngine.classifyDamageCause(cause)
	if flags.bypassesEnchants then
		return 0
	end
	local epf = 0
	for _, enchants in ipairs(armorEnchantMaps) do
		epf += CombatEngine.getEnchantLevel(enchants, "protection")
		if flags.isFire then
			epf += CombatEngine.getEnchantLevel(enchants, "fire_protection") * 2
		end
		if flags.isFall then
			epf += CombatEngine.getEnchantLevel(enchants, "feather_falling") * 3
		end
		if flags.isExplosion then
			epf += CombatEngine.getEnchantLevel(enchants, "blast_protection") * 2
		end
		if flags.isProjectile then
			epf += CombatEngine.getEnchantLevel(enchants, "projectile_protection") * 2
		end
	end
	return math.min(CombatEngine.MAX_EPF, epf)
end

function CombatEngine.computeDamageAfterEpf(damage: number, epf: number): number
	if damage <= 0 then
		return 0
	end
	local capped = math.clamp(epf, 0, CombatEngine.MAX_EPF)
	return damage * (1.0 - capped / 25.0)
end

function CombatEngine.rollThornsDamage(
	armorBySlot: { [number]: EnchantmentMap },
	rngFn: (() -> number)?
): (number, { number })
	local nextRand = rngFn or math.random
	local totalDamage = 0
	local damagedSlots: { number } = {}
	for slot, enchants in pairs(armorBySlot) do
		local lvl = CombatEngine.getEnchantLevel(enchants, "thorns")
		if lvl > 0 and nextRand() < 0.15 * lvl then
			local roll = math.floor(nextRand() * 5) + 1
			totalDamage += math.clamp(roll, 1, 5)
			table.insert(damagedSlots, slot)
		end
	end
	return totalDamage, damagedSlots
end

return CombatEngine
