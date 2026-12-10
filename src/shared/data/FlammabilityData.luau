--!strict
-- Minecraft 1.21.1 fire flammability, infiniburn, soul-fire base, candle/campfire, and mob immunity tables.
-- Exact values mirrored from FireBlock.bootStrap(), SoulFireBlock, infiniburn_overworld, and Entity.fireImmune().
local BlockData = require(script.Parent.BlockData)

local FlammabilityData = {}

local igniteOddsById: { [number]: number } = {}
local burnOddsById: { [number]: number } = {}
local soulFireBases: { [number]: boolean } = {}
local infiniburnBlocks: { [number]: boolean } = {}
local campfireBlocks: { [number]: boolean } = {}
local candleBlocks: { [number]: boolean } = {}

local OVERWORLD_WOODS: { [string]: boolean } = {
	oak = true,
	spruce = true,
	birch = true,
	jungle = true,
	acacia = true,
	cherry = true,
	dark_oak = true,
	mangrove = true,
	bamboo = true,
}

local EXACT_ODDS: { [string]: { ignite: number, burn: number } } = {
	bamboo_mosaic = { ignite = 5, burn = 20 },
	bamboo_mosaic_slab = { ignite = 5, burn = 20 },
	bamboo_mosaic_stairs = { ignite = 5, burn = 20 },
	mangrove_roots = { ignite = 5, burn = 20 },
	bamboo_block = { ignite = 5, burn = 5 },
	stripped_bamboo_block = { ignite = 5, burn = 5 },
	azalea_leaves = { ignite = 30, burn = 60 },
	flowering_azalea_leaves = { ignite = 30, burn = 60 },
	bookshelf = { ignite = 30, burn = 20 },
	tnt = { ignite = 15, burn = 100 },
	short_grass = { ignite = 60, burn = 100 },
	fern = { ignite = 60, burn = 100 },
	dead_bush = { ignite = 60, burn = 100 },
	sunflower = { ignite = 60, burn = 100 },
	lilac = { ignite = 60, burn = 100 },
	rose_bush = { ignite = 60, burn = 100 },
	peony = { ignite = 60, burn = 100 },
	tall_grass = { ignite = 60, burn = 100 },
	large_fern = { ignite = 60, burn = 100 },
	dandelion = { ignite = 60, burn = 100 },
	poppy = { ignite = 60, burn = 100 },
	blue_orchid = { ignite = 60, burn = 100 },
	allium = { ignite = 60, burn = 100 },
	azure_bluet = { ignite = 60, burn = 100 },
	red_tulip = { ignite = 60, burn = 100 },
	orange_tulip = { ignite = 60, burn = 100 },
	white_tulip = { ignite = 60, burn = 100 },
	pink_tulip = { ignite = 60, burn = 100 },
	oxeye_daisy = { ignite = 60, burn = 100 },
	cornflower = { ignite = 60, burn = 100 },
	lily_of_the_valley = { ignite = 60, burn = 100 },
	torchflower = { ignite = 60, burn = 100 },
	pitcher_plant = { ignite = 60, burn = 100 },
	wither_rose = { ignite = 60, burn = 100 },
	pink_petals = { ignite = 60, burn = 100 },
	vine = { ignite = 15, burn = 100 },
	coal_block = { ignite = 5, burn = 5 },
	hay_block = { ignite = 60, burn = 20 },
	target = { ignite = 15, burn = 20 },
	dried_kelp_block = { ignite = 30, burn = 60 },
	bamboo = { ignite = 60, burn = 60 },
	scaffolding = { ignite = 60, burn = 60 },
	lectern = { ignite = 30, burn = 20 },
	composter = { ignite = 5, burn = 20 },
	sweet_berry_bush = { ignite = 60, burn = 100 },
	beehive = { ignite = 5, burn = 20 },
	bee_nest = { ignite = 30, burn = 20 },
	cave_vines = { ignite = 15, burn = 60 },
	cave_vines_plant = { ignite = 15, burn = 60 },
	spore_blossom = { ignite = 60, burn = 100 },
	azalea = { ignite = 30, burn = 60 },
	flowering_azalea = { ignite = 30, burn = 60 },
	big_dripleaf = { ignite = 60, burn = 100 },
	big_dripleaf_stem = { ignite = 60, burn = 100 },
	small_dripleaf = { ignite = 60, burn = 100 },
	hanging_roots = { ignite = 30, burn = 60 },
	glow_lichen = { ignite = 15, burn = 100 },
}

local WOOD_SUFFIX_ODDS: { { suffix: string, ignite: number, burn: number } } = {
	{ suffix = "_planks", ignite = 5, burn = 20 },
	{ suffix = "_slab", ignite = 5, burn = 20 },
	{ suffix = "_stairs", ignite = 5, burn = 20 },
	{ suffix = "_fence", ignite = 5, burn = 20 },
	{ suffix = "_fence_gate", ignite = 5, burn = 20 },
	{ suffix = "_log", ignite = 5, burn = 5 },
	{ suffix = "_wood", ignite = 5, burn = 5 },
	{ suffix = "_leaves", ignite = 30, burn = 60 },
}

local FIRE_IMMUNE_MOBS: { [string]: boolean } = {
	Blaze = true,
	MagmaCube = true,
	Ghast = true,
	ZombifiedPiglin = true,
	Strider = true,
	WitherSkeleton = true,
	Wither = true,
	EnderDragon = true,
	Warden = true,
	Zoglin = true,
}

local function matchWoodOdds(name: string): (number?, number?)
	local bare = string.gsub(name, "^stripped_", "")
	for _, entry in WOOD_SUFFIX_ODDS do
		local idx = string.find(bare, entry.suffix .. "$")
		if idx then
			local prefix = string.sub(bare, 1, idx - 1)
			if OVERWORLD_WOODS[prefix] then
				if (entry.suffix == "_log" or entry.suffix == "_wood") or bare == name then
					return entry.ignite, entry.burn
				end
			end
		end
	end
	return nil, nil
end

local function buildCatalogTables()
	for id, def in BlockData.ById do
		local name = def.name
		local exact = EXACT_ODDS[name]
		if exact then
			igniteOddsById[id] = exact.ignite
			burnOddsById[id] = exact.burn
		elseif string.sub(name, -5) == "_wool" then
			igniteOddsById[id] = 30
			burnOddsById[id] = 60
		elseif string.sub(name, -7) == "_carpet" and name ~= "moss_carpet" then
			igniteOddsById[id] = 60
			burnOddsById[id] = 20
		else
			local ig, bn = matchWoodOdds(name)
			if ig and bn then
				igniteOddsById[id] = ig
				burnOddsById[id] = bn
			end
		end

		if name == "soul_sand" or name == "soul_soil" then
			soulFireBases[id] = true
		elseif name == "netherrack" or name == "magma_block" then
			infiniburnBlocks[id] = true
		elseif name == "campfire" or name == "soul_campfire" then
			campfireBlocks[id] = true
		elseif name == "candle" or string.sub(name, -7) == "_candle" or name == "candle_cake" or string.sub(name, -12) == "_candle_cake" then
			candleBlocks[id] = true
		end
	end
end

buildCatalogTables()

function FlammabilityData.getIgniteOdds(blockId: number): number
	return igniteOddsById[blockId] or 0
end

function FlammabilityData.getBurnOdds(blockId: number): number
	return burnOddsById[blockId] or 0
end

function FlammabilityData.canBurn(blockId: number): boolean
	return (igniteOddsById[blockId] or 0) > 0
end

function FlammabilityData.isFire(blockId: number): boolean
	return blockId == BlockData.FIRE or blockId == BlockData.SOUL_FIRE
end

function FlammabilityData.isSoulFireBase(blockId: number): boolean
	return soulFireBases[blockId] == true
end

function FlammabilityData.isInfiniburn(blockId: number): boolean
	return infiniburnBlocks[blockId] == true
end

function FlammabilityData.isCampfire(blockId: number): boolean
	return campfireBlocks[blockId] == true
end

function FlammabilityData.isCandle(blockId: number): boolean
	return candleBlocks[blockId] == true
end

function FlammabilityData.isFireImmuneMob(mobKind: string): boolean
	return FIRE_IMMUNE_MOBS[mobKind] == true
end

return FlammabilityData
