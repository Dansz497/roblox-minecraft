--!strict
-- Unified Minecraft 1.21.1 throwable item & projectile specifications (client + server source of truth).
local McConstants = require(script.Parent.Parent.config.McConstants)

local STUDS_PER_MC_VEL = McConstants.BLOCK_SIZE / McConstants.TICK_DURATION -- 60 studs/s = 1 b/t
local STUDS_PER_MC_ACCEL = McConstants.BLOCK_SIZE / (McConstants.TICK_DURATION * McConstants.TICK_DURATION) -- 1200 studs/s^2 = 1 b/t^2

export type ThrowableMode = "instant" | "charge" | "eye_of_ender" | "use_on_block"

export type ThrowableSpec = {
	itemName: string,
	kind: string,
	mode: ThrowableMode,
	speedMc: number,
	speedStuds: number,
	gravityMc: number,
	gravityStuds: number,
	airDrag: number,
	waterDrag: number,
	pitchOffsetDeg: number,
	cooldownSec: number,
	chargeMinSec: number?,
	directDamage: number,
	pickupArrowLike: boolean?,
	visualSize: number,
	visualColor: Color3,
}

local function makeSpec(
	itemName: string,
	kind: string,
	mode: ThrowableMode,
	speedMc: number,
	gravityMc: number,
	airDrag: number,
	waterDrag: number,
	pitchOffsetDeg: number,
	cooldownSec: number,
	directDamage: number,
	visualSize: number,
	visualColor: Color3,
	chargeMinSec: number?,
	pickupArrowLike: boolean?
): ThrowableSpec
	return {
		itemName = itemName,
		kind = kind,
		mode = mode,
		speedMc = speedMc,
		speedStuds = speedMc * STUDS_PER_MC_VEL,
		gravityMc = gravityMc,
		gravityStuds = gravityMc * STUDS_PER_MC_ACCEL,
		airDrag = airDrag,
		waterDrag = waterDrag,
		pitchOffsetDeg = pitchOffsetDeg,
		cooldownSec = cooldownSec,
		chargeMinSec = chargeMinSec,
		directDamage = directDamage,
		pickupArrowLike = pickupArrowLike,
		visualSize = visualSize,
		visualColor = visualColor,
	}
end

local rgb = Color3.fromRGB

local ThrowableConfig = {
	STUDS_PER_MC_VEL = STUDS_PER_MC_VEL,
	STUDS_PER_MC_ACCEL = STUDS_PER_MC_ACCEL,

	-- Exact Minecraft 1.21.1 projectile constants (ThrowableProjectile / ThrownTrident / AbstractWindCharge / EyeOfEnder)
	Specs = {
		snowball = makeSpec("snowball", "Snowball", "instant", 1.5, 0.03, 0.99, 0.8, 0, 0.18, 0, 0.65, rgb(240, 248, 255)),
		ender_pearl = makeSpec("ender_pearl", "EnderPearl", "instant", 1.5, 0.03, 0.99, 0.8, 0, 1.0, 0, 0.72, rgb(22, 138, 122)),
		egg = makeSpec("egg", "Egg", "instant", 1.5, 0.03, 0.99, 0.8, 0, 0.18, 0, 0.6, rgb(242, 232, 206)),
		experience_bottle = makeSpec("experience_bottle", "ExperienceBottle", "instant", 0.7, 0.07, 0.99, 0.8, -20, 0.18, 0, 0.7, rgb(120, 238, 86)),
		splash_potion = makeSpec("splash_potion", "SplashPotion", "instant", 0.5, 0.05, 0.99, 0.8, -20, 0.18, 0, 0.72, rgb(248, 36, 35)),
		lingering_potion = makeSpec("lingering_potion", "LingeringPotion", "instant", 0.5, 0.05, 0.99, 0.8, -20, 0.18, 0, 0.72, rgb(135, 163, 99)),
		wind_charge = makeSpec("wind_charge", "WindCharge", "instant", 1.5, 0.0, 1.0, 1.0, 0, 0.5, 1.0, 0.8, rgb(192, 224, 248)),
		trident = makeSpec("trident", "Trident", "charge", 2.5, 0.05, 0.99, 0.99, 0, 0.15, 8.0, 0.45, rgb(74, 214, 198), 0.5, true),
		ender_eye = makeSpec("ender_eye", "EyeOfEnder", "eye_of_ender", 0.6, 0.0, 1.0, 1.0, 0, 0.25, 0, 0.78, rgb(76, 218, 138)),
		firework_rocket = makeSpec("firework_rocket", "FireworkRocket", "use_on_block", 0.4, 0.0, 1.0, 1.0, 0, 0.25, 0, 0.55, rgb(228, 68, 62)),
		fire_charge = makeSpec("fire_charge", "FireCharge", "use_on_block", 0, 0, 1, 1, 0, 0.2, 0, 0.6, rgb(255, 138, 32)),
	} :: { [string]: ThrowableSpec },
}

ThrowableConfig.ByKind = (function(): { [string]: ThrowableSpec }
	local out: { [string]: ThrowableSpec } = {}
	for _, spec in ThrowableConfig.Specs do
		out[spec.kind] = spec
	end
	return out
end)()

function ThrowableConfig.getByItemName(name: string?): ThrowableSpec?
	if not name then
		return nil
	end
	return ThrowableConfig.Specs[name]
end

return table.freeze(ThrowableConfig)
