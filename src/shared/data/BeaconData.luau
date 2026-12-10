--!strict
-- Pure-Luau Minecraft 1.21.1 Beacon specification & helpers.
-- Ported from BeaconBlockEntity.java, BeaconMenu.java, BeaconScreen.java, DyeColor.java.

local BeaconData = {}

export type EffectInfo = {
	id: string,
	iconKey: string,
	displayName: string,
	minLevels: number,
	slot: number,
	secondaryOnly: boolean?,
}

export type BeamSection = {
	r: number,
	g: number,
	b: number,
	height: number,
}

BeaconData.BEACON_BLOCK_ID = 1332
BeaconData.AIR_BLOCK_ID = 0
BeaconData.BEDROCK_BLOCK_ID = 10
BeaconData.GLASS_BLOCK_ID = 14
BeaconData.TINTED_GLASS_BLOCK_ID = 1904

BeaconData.MAX_LEVELS = 4
BeaconData.PULSE_INTERVAL_TICKS = 80 -- 4.0 seconds at 20 TPS (BeaconBlockEntity.tick % 80L)
BeaconData.MIN_WORLD_Y = 0
BeaconData.DEFAULT_SCAN_MAX_Y = 319

BeaconData.BASE_BLOCK_IDS = {
	[1148] = true, -- iron_block
	[1147] = true, -- gold_block
	[1163] = true, -- diamond_block
	[1327] = true, -- emerald_block
	[1820] = true, -- netherite_block
}

BeaconData.PAYMENT_DISPLAY_ORDER = {
	3044, -- netherite_ingot
	3036, -- emerald
	204, -- diamond
	3043, -- gold_ingot
	203, -- iron_ingot
}

BeaconData.PAYMENT_ITEM_NAMES = {
	[3044] = "netherite_ingot",
	[3036] = "emerald",
	[204] = "diamond",
	[3043] = "gold_ingot",
	[203] = "iron_ingot",
}

-- BeaconBlockEntity.BEACON_EFFECTS
BeaconData.TIERS = {
	[1] = { "speed", "haste" },
	[2] = { "resistance", "leaping" },
	[3] = { "strength" },
	[4] = { "regeneration" },
}

BeaconData.EFFECTS = {
	{ id = "speed", iconKey = "speed", displayName = "Speed", minLevels = 1, slot = 1 },
	{ id = "haste", iconKey = "haste", displayName = "Haste", minLevels = 1, slot = 2 },
	{ id = "resistance", iconKey = "resistance", displayName = "Resistance", minLevels = 2, slot = 3 },
	{ id = "leaping", iconKey = "jump_boost", displayName = "Jump Boost", minLevels = 2, slot = 4 },
	{ id = "strength", iconKey = "strength", displayName = "Strength", minLevels = 3, slot = 5 },
	{ id = "regeneration", iconKey = "regeneration", displayName = "Regeneration", minLevels = 4, slot = 6, secondaryOnly = true },
} :: { EffectInfo }

BeaconData.EFFECT_BY_ID = {} :: { [string]: EffectInfo }
for _, info in BeaconData.EFFECTS do
	BeaconData.EFFECT_BY_ID[info.id] = info
end

-- Exact DyeColor.java textureDiffuseColor RGB palette for 16 stained glass & pane IDs
local DYE_COLORS: { { number } } = {
	{ 249, 255, 254 }, -- white
	{ 249, 128, 29 }, -- orange
	{ 199, 78, 189 }, -- magenta
	{ 58, 179, 218 }, -- light_blue
	{ 254, 216, 61 }, -- yellow
	{ 128, 199, 31 }, -- lime
	{ 243, 139, 170 }, -- pink
	{ 71, 79, 82 }, -- gray
	{ 157, 157, 151 }, -- light_gray
	{ 22, 156, 156 }, -- cyan
	{ 137, 50, 184 }, -- purple
	{ 60, 68, 170 }, -- blue
	{ 131, 84, 50 }, -- brown
	{ 94, 124, 22 }, -- green
	{ 176, 46, 38 }, -- red
	{ 29, 29, 33 }, -- black
}

BeaconData.STAINED_GLASS_RGB = {} :: { [number]: { number } }
for idx = 0, 15 do
	local rgb = DYE_COLORS[idx + 1]
	BeaconData.STAINED_GLASS_RGB[1248 + idx] = rgb -- *_stained_glass
	BeaconData.STAINED_GLASS_RGB[1421 + idx] = rgb -- *_stained_glass_pane
end

BeaconData.WHITE_RGB = { 255, 255, 255 }

function BeaconData.normalizeEffectId(effectId: string?): string?
	if not effectId or effectId == "" then
		return nil
	end
	if effectId == "jump_boost" then
		effectId = "leaping"
	end
	if BeaconData.EFFECT_BY_ID[effectId] then
		return effectId
	end
	return nil
end

function BeaconData.getIconKey(effectId: string?): string?
	local norm = BeaconData.normalizeEffectId(effectId)
	if not norm then
		return nil
	end
	return BeaconData.EFFECT_BY_ID[norm].iconKey
end

function BeaconData.isValidBaseBlock(blockId: number): boolean
	return BeaconData.BASE_BLOCK_IDS[blockId] == true
end

function BeaconData.isValidPaymentItem(itemId: number): boolean
	return BeaconData.PAYMENT_ITEM_NAMES[itemId] ~= nil
end

function BeaconData.getStainedGlassRGB(blockId: number): (number?, number?, number?)
	if blockId == BeaconData.BEACON_BLOCK_ID then
		return 255, 255, 255
	end
	local rgb = BeaconData.STAINED_GLASS_RGB[blockId]
	if rgb then
		return rgb[1], rgb[2], rgb[3]
	end
	return nil, nil, nil
end

function BeaconData.isBeamTransparent(blockId: number, blockDefTransparent: boolean?): boolean
	if blockId == BeaconData.TINTED_GLASS_BLOCK_ID then
		return false
	end
	if blockId == BeaconData.AIR_BLOCK_ID or blockId == BeaconData.BEDROCK_BLOCK_ID or blockId == BeaconData.BEACON_BLOCK_ID then
		return true
	end
	if BeaconData.STAINED_GLASS_RGB[blockId] ~= nil then
		return true
	end
	return blockDefTransparent == true
end

-- BeaconBlockEntity.updateBase (1..4 layers below beacon)
function BeaconData.computeLevels(
	getBlock: (number, number, number) -> number,
	bx: number,
	by: number,
	bz: number,
	minY: number?
): number
	local floorY = minY or BeaconData.MIN_WORLD_Y
	local levels = 0
	for offset = 1, BeaconData.MAX_LEVELS do
		local yy = by - offset
		if yy < floorY then
			break
		end
		local validLayer = true
		for xx = bx - offset, bx + offset do
			for zz = bz - offset, bz + offset do
				if not BeaconData.isValidBaseBlock(getBlock(xx, yy, zz)) then
					validLayer = false
					break
				end
			end
			if not validLayer then
				break
			end
		end
		if validLayer then
			levels = offset
		else
			break
		end
	end
	return levels
end

-- Exact BeaconBlockEntity.tick sky check + BeaconBeamSection color mixing
function BeaconData.computeBeamSections(
	getBlock: (number, number, number) -> number,
	isTransparentFn: ((number) -> boolean)?,
	bx: number,
	by: number,
	bz: number,
	maxY: number?
): (boolean, { BeamSection })
	local scanMax = maxY or BeaconData.DEFAULT_SCAN_MAX_Y
	local sections: { BeamSection } = {}
	local current: BeamSection? = nil
	local startY = by
	if getBlock(bx, by, bz) ~= BeaconData.BEACON_BLOCK_ID then
		return false, sections
	end
	for yy = startY, scanMax do
		local bid = getBlock(bx, yy, bz)
		local r, g, b = BeaconData.getStainedGlassRGB(bid)
		if r and g and b then
			if #sections <= 1 then
				current = { r = r, g = g, b = b, height = 1 }
				table.insert(sections, current)
			elseif current then
				if r == current.r and g == current.g and b == current.b then
					current.height += 1
				else
					current = {
						r = math.floor((current.r + r) / 2),
						g = math.floor((current.g + g) / 2),
						b = math.floor((current.b + b) / 2),
						height = 1,
					}
					table.insert(sections, current)
				end
			end
		else
			local passes = if isTransparentFn
				then BeaconData.isBeamTransparent(bid, isTransparentFn(bid))
				else BeaconData.isBeamTransparent(bid, nil)
			if not current or not passes then
				return false, {}
			end
			current.height += 1
		end
	end
	return #sections > 0, sections
end

function BeaconData.getRangeBlocks(levels: number): number
	if levels <= 0 then
		return 0
	end
	return levels * 10 + 10
end

function BeaconData.getEffectDurationSec(levels: number): number
	if levels <= 0 then
		return 0
	end
	return 9 + levels * 2
end

function BeaconData.canSelectPrimary(levels: number, effectId: string?): boolean
	local norm = BeaconData.normalizeEffectId(effectId)
	if not norm then
		return false
	end
	local info = BeaconData.EFFECT_BY_ID[norm]
	if not info or info.secondaryOnly then
		return false
	end
	return levels >= info.minLevels
end

function BeaconData.canSelectSecondary(levels: number, primaryId: string?, secondaryId: string?): boolean
	if levels < 4 then
		return false
	end
	local normSec = BeaconData.normalizeEffectId(secondaryId)
	if not normSec then
		return false
	end
	if normSec == "regeneration" then
		return true
	end
	local normPrim = BeaconData.normalizeEffectId(primaryId)
	return normPrim ~= nil and normSec == normPrim
end

function BeaconData.resolveAppliedEffects(
	levels: number,
	primaryId: string?,
	secondaryId: string?
): { { id: string, amplifier: number, durationSec: number } }
	local out = {}
	if levels <= 0 then
		return out
	end
	local normPrim = BeaconData.normalizeEffectId(primaryId)
	if not normPrim or not BeaconData.canSelectPrimary(levels, normPrim) then
		return out
	end
	local duration = BeaconData.getEffectDurationSec(levels)
	local normSec = BeaconData.normalizeEffectId(secondaryId)
	local primaryAmp = 0
	if levels >= 4 and normPrim == normSec then
		primaryAmp = 1
	end
	table.insert(out, { id = normPrim, amplifier = primaryAmp, durationSec = duration })
	if levels >= 4 and normSec == "regeneration" then
		table.insert(out, { id = "regeneration", amplifier = 0, durationSec = duration })
	end
	return out
end

-- Exact Player.java:743-751 (Haste +20%/level, Mining Fatigue 0.3^(amp+1))
function BeaconData.computeMiningSpeedMultiplier(hasteAmp: number?, fatigueAmp: number?): number
	local mult = 1.0
	if hasteAmp ~= nil and hasteAmp >= 0 then
		mult *= (1.0 + (hasteAmp + 1) * 0.2)
	end
	if fatigueAmp ~= nil and fatigueAmp >= 0 then
		local idx = math.floor(fatigueAmp)
		if idx == 0 then
			mult *= 0.3
		elseif idx == 1 then
			mult *= 0.09
		elseif idx == 2 then
			mult *= 0.0027
		else
			mult *= 0.00081
		end
	end
	return mult
end

-- Attack speed multiplier (Haste +10%/level per MobEffects.java)
function BeaconData.computeAttackCooldownMultiplier(hasteAmp: number?, fatigueAmp: number?): number
	local mult = 1.0
	if hasteAmp ~= nil and hasteAmp >= 0 then
		mult += (hasteAmp + 1) * 0.1
	end
	if fatigueAmp ~= nil and fatigueAmp >= 0 then
		mult = math.max(0.1, mult - (fatigueAmp + 1) * 0.1)
	end
	return mult
end

-- Compact wire encoding for Roblox StringAttribute ("r,g,b,h;r,g,b,h")
function BeaconData.encodeBeamSections(sections: { BeamSection }): string
	if #sections == 0 then
		return ""
	end
	local parts = table.create(#sections)
	for i, sec in sections do
		parts[i] = string.format("%d,%d,%d,%d", sec.r, sec.g, sec.b, sec.height)
	end
	return table.concat(parts, ";")
end

function BeaconData.decodeBeamSections(encoded: string?): { BeamSection }
	local out: { BeamSection } = {}
	if not encoded or encoded == "" then
		return out
	end
	for chunk in string.gmatch(encoded, "[^;]+") do
		local rs, gs, bs, hs = string.match(chunk, "^(%d+),(%d+),(%d+),(%d+)$")
		if rs and gs and bs and hs then
			table.insert(out, {
				r = tonumber(rs) :: number,
				g = tonumber(gs) :: number,
				b = tonumber(bs) :: number,
				height = tonumber(hs) :: number,
			})
		end
	end
	return out
end

return BeaconData
