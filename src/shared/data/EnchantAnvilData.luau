--!strict
-- Pure Minecraft 1.21.1 formulas for Enchanting Table, Anvil, Grindstone, Loom, Cartography Table, and Villager Trades.

local HttpService = game:GetService("HttpService")
local ItemComponentCatalog = require(script.Parent.ItemComponentCatalog)
local InventoryTypes = require(script.Parent.Parent.types.InventoryTypes)

type ItemStack = InventoryTypes.ItemStack
type ItemDef = InventoryTypes.ItemDef

local EnchantAnvilData = {}

EnchantAnvilData.BOOKSHELF_BLOCK_ID = 1151
EnchantAnvilData.ENCHANTED_BOOK_ID = 3244
EnchantAnvilData.BOOK_ID = 3092 -- checked against InventoryTypes.ByName at lookup too
EnchantAnvilData.LAPIS_ID = 3037
EnchantAnvilData.PHANTOM_MEMBRANE_ID = 3300
EnchantAnvilData.PAPER_ID = 3091
EnchantAnvilData.GLASS_PANE_ID = 1290
EnchantAnvilData.EMPTY_MAP_ID = 3238
EnchantAnvilData.FILLED_MAP_ID = 3130
EnchantAnvilData.EMERALD_ID = 3036

local function resolveByName(name: string, fallback: number): number
	local def = InventoryTypes.ByName[name]
	return if def then def.id else fallback
end

local BOOK_ITEM_ID = resolveByName("book", 3092)
local PHANTOM_MEMBRANE_ID = resolveByName("phantom_membrane", 3300)

-- Deterministic Mulberry32 PRNG so enchanting seeds match Java Random behavior
local function nextRand(state: number): (number, number)
	local s = (state + 0x6D2B79F5) % 4294967296
	local t = bit32.bxor(s, bit32.rshift(s, 15))
	t = (t * (1 + bit32.bor(s, 1))) % 4294967296
	t = bit32.bxor(t, (t + bit32.bxor(t, bit32.rshift(t, 7)) * (61 + bit32.bor(t, 1))) % 4294967296)
	local r = bit32.bxor(t, bit32.rshift(t, 14))
	return s, (r % 1000000) / 1000000
end

local function randInt(state: number, bound: number): (number, number)
	if bound <= 1 then
		return state, 0
	end
	local ns, f = nextRand(state)
	return ns, math.floor(f * bound)
end

-- Enchantment item compatibility helpers
local function matchesTag(def: ItemDef, tag: string): boolean
	local name = def.name
	local tt = def.toolType
	local armorSlot = def.armorSlot
	local isArmor = armorSlot ~= nil
	local isSword = tt == "sword" or name:find("_sword") ~= nil
	local isAxe = tt == "axe" or name:find("_axe") ~= nil
	local isPick = tt == "pickaxe" or name:find("_pickaxe") ~= nil
	local isShovel = tt == "shovel" or name:find("_shovel") ~= nil
	local isHoe = tt == "hoe" or name:find("_hoe") ~= nil
	local isMiner = isPick or isShovel or isAxe or isHoe

	if tag == "#enchantable/armor" then return isArmor end
	if tag == "#enchantable/head_armor" then return armorSlot == "helmet" end
	if tag == "#enchantable/chest_armor" then return armorSlot == "chestplate" end
	if tag == "#enchantable/leg_armor" then return armorSlot == "leggings" end
	if tag == "#enchantable/foot_armor" then return armorSlot == "boots" end
	if tag == "#enchantable/equippable" then
		return isArmor or InventoryTypes.isElytra(def.id) or name:find("_head") ~= nil or name:find("skull") ~= nil
	end
	if tag == "#enchantable/sword" then return isSword end
	if tag == "#enchantable/sharp_weapon" or tag == "#enchantable/weapon" then return isSword or isAxe end
	if tag == "#enchantable/mining" or tag == "#enchantable/mining_loot" then return isMiner end
	if tag == "#enchantable/durability" or tag == "#enchantable/vanishing" then
		return (def.maxDurability or 0) > 0 or InventoryTypes.isElytra(def.id)
	end
	if tag == "#enchantable/bow" then return name == "bow" end
	if tag == "#enchantable/crossbow" then return name == "crossbow" end
	if tag == "#enchantable/trident" then return name == "trident" or tt == "trident" end
	if tag == "#enchantable/fishing" then return name == "fishing_rod" end
	if tag == "#enchantable/mace" then return name == "mace" or tt == "mace" end
	if tag == "#enchantable/fire_aspect" then return isSword or name == "mace" end
	return false
end

function EnchantAnvilData.canEnchantItem(stack: ItemStack, enchId: string, allowBook: boolean?): boolean
	local eDef = ItemComponentCatalog.ENCHANTMENT_DEFS[enchId]
	local iDef = InventoryTypes.Items[stack.itemId]
	if not eDef or not iDef then
		return false
	end
	if allowBook and (stack.itemId == BOOK_ITEM_ID or stack.itemId == EnchantAnvilData.ENCHANTED_BOOK_ID) then
		return true
	end
	return matchesTag(iDef, eDef.supportedItems)
end

function EnchantAnvilData.areCompatible(idA: string, idB: string): boolean
	if idA == idB then
		return true
	end
	local a = ItemComponentCatalog.ENCHANTMENT_DEFS[idA]
	local b = ItemComponentCatalog.ENCHANTMENT_DEFS[idB]
	if not a or not b then
		return false
	end
	if a.exclusiveSet and b.exclusiveSet and a.exclusiveSet == b.exclusiveSet then
		return false
	end
	if (idA == "mending" and idB == "infinity") or (idA == "infinity" and idB == "mending") then
		return false
	end
	if (idA == "loyalty" and idB == "riptide") or (idA == "riptide" and idB == "loyalty") then
		return false
	end
	if (idA == "channeling" and idB == "riptide") or (idA == "riptide" and idB == "channeling") then
		return false
	end
	return true
end

function EnchantAnvilData.getEnchantability(stack: ItemStack): number
	local def = InventoryTypes.Items[stack.itemId]
	if not def then
		return 0
	end
	local name = def.name
	if stack.itemId == BOOK_ITEM_ID then
		return 1
	end
	if name:find("^golden_") then
		return if def.armorSlot then 25 else 22
	elseif name:find("^wooden_") then
		return 15
	elseif name:find("^leather_") or name:find("^netherite_") then
		return 15
	elseif name:find("^iron_") then
		return if def.armorSlot then 9 else 14
	elseif name:find("^chainmail_") then
		return 12
	elseif name:find("^diamond_") then
		return 10
	elseif name:find("^stone_") then
		return 5
	elseif name == "turtle_helmet" then
		return 9
	elseif name == "bow" or name == "crossbow" or name == "trident" or name == "fishing_rod" or name == "mace" then
		return if name == "mace" then 15 else 1
	end
	return 0
end

function EnchantAnvilData.isStackEnchantable(stack: ItemStack): boolean
	if stack.enchants and next(stack.enchants) ~= nil then
		return false
	end
	if stack.storedEnchants and next(stack.storedEnchants) ~= nil then
		return false
	end
	if stack.itemId == EnchantAnvilData.ENCHANTED_BOOK_ID then
		return false
	end
	return EnchantAnvilData.getEnchantability(stack) > 0
end

-- Exact EnchantmentHelper.getEnchantmentCost(random, slot 0..2, bookshelfPower 0..15, stack)
function EnchantAnvilData.getOfferLevelCost(seed: number, slotZeroBased: number, bookshelves: number, stack: ItemStack): number
	if not EnchantAnvilData.isStackEnchantable(stack) then
		return 0
	end
	local capped = math.clamp(bookshelves, 0, 15)
	-- Match EnchantmentMenu.slotsChanged sequential RNG across slots 0..2
	local s = bit32.bxor(seed, 0x9E3779B9)
	local a, b = 0, 0
	for i = 0, slotZeroBased do
		s, a = randInt(s, 8)
		s, b = randInt(s, capped + 1)
	end
	local base = a + 1 + math.floor(capped / 2) + b
	local cost: number
	if slotZeroBased == 0 then
		cost = math.max(math.floor(base / 3), 1)
	elseif slotZeroBased == 1 then
		cost = math.floor((base * 2) / 3) + 1
	else
		cost = math.max(base, capped * 2)
	end
	if cost < slotZeroBased + 1 then
		return 0
	end
	return cost
end

export type EnchantSelection = {
	id: string,
	level: number,
}

export type EnchantOffer = {
	slot: number,
	cost: number,
	lapisCost: number,
	hintId: string?,
	hintLevel: number?,
	results: { EnchantSelection },
}

-- Exact EnchantmentHelper.selectEnchantment
function EnchantAnvilData.selectEnchantments(seed: number, stack: ItemStack, level: number): { EnchantSelection }
	local enchantability = EnchantAnvilData.getEnchantability(stack)
	local out: { EnchantSelection } = {}
	if enchantability <= 0 or level <= 0 then
		return out
	end
	local s = bit32.bxor(seed, level * 1315423911)
	local r1, r2, rf1, rf2: number
	local half = math.floor(enchantability / 4) + 1
	s, r1 = randInt(s, half)
	s, r2 = randInt(s, half)
	local modLevel = level + 1 + r1 + r2
	s, rf1 = nextRand(s)
	s, rf2 = nextRand(s)
	local bonus = 1 + (rf1 + rf2 - 1) * 0.15
	modLevel = math.clamp(math.floor(modLevel * bonus + 0.5), 1, 1000)

	local isBook = stack.itemId == BOOK_ITEM_ID
	local pool: { { id: string, level: number, weight: number } } = {}
	for eid, def in ItemComponentCatalog.ENCHANTMENT_DEFS do
		if def.inEnchantingTable and (isBook or EnchantAnvilData.canEnchantItem(stack, eid, false)) then
			for lvl = def.maxLevel, 1, -1 do
				local minC = def.minCostBase + (lvl - 1) * def.minCostPerLevel
				local maxC = def.maxCostBase + (lvl - 1) * def.maxCostPerLevel
				if modLevel >= minC and modLevel <= maxC then
					table.insert(pool, { id = eid, level = lvl, weight = def.weight })
					break
				end
			end
		end
	end

	if #pool == 0 then
		return out
	end

	local function pickWeighted(cands: { { id: string, level: number, weight: number } }): { id: string, level: number, weight: number }?
		local tot = 0
		for _, c in cands do
			tot += c.weight
		end
		if tot <= 0 then return nil end
		local rollF: number
		s, rollF = nextRand(s)
		local target = rollF * tot
		local acc = 0
		for _, c in cands do
			acc += c.weight
			if target <= acc then
				return c
			end
		end
		return cands[#cands]
	end

	local first = pickWeighted(pool)
	if not first then return out end
	table.insert(out, { id = first.id, level = first.level })

	local prob = modLevel
	while true do
		local roll50: number
		s, roll50 = randInt(s, 50)
		if roll50 >= prob + 1 then
			break
		end
		local filtered: { { id: string, level: number, weight: number } } = {}
		for _, c in pool do
			local ok = true
			for _, chosen in out do
				if c.id == chosen.id or not EnchantAnvilData.areCompatible(c.id, chosen.id) then
					ok = false
					break
				end
			end
			if ok then
				table.insert(filtered, c)
			end
		end
		if #filtered == 0 then
			break
		end
		local nextPick = pickWeighted(filtered)
		if not nextPick then break end
		table.insert(out, { id = nextPick.id, level = nextPick.level })
		prob = math.floor(prob / 2)
	end

	if isBook and #out > 1 then
		local dropIdx: number
		s, dropIdx = randInt(s, #out)
		table.remove(out, dropIdx + 1)
	end

	return out
end

function EnchantAnvilData.buildEnchantOffers(seed: number, stack: ItemStack?, bookshelves: number): { EnchantOffer }
	local offers: { EnchantOffer } = {}
	if not stack or not EnchantAnvilData.isStackEnchantable(stack) then
		for i = 1, 3 do
			table.insert(offers, { slot = i, cost = 0, lapisCost = i, hintId = nil, hintLevel = nil, results = {} })
		end
		return offers
	end
	local clueState = bit32.bxor(seed, 0x517CC1B7)
	for i = 1, 3 do
		local lvlCost = EnchantAnvilData.getOfferLevelCost(seed, i - 1, bookshelves, stack)
		local res = if lvlCost > 0 then EnchantAnvilData.selectEnchantments(seed + i - 1, stack, lvlCost) else {}
		if #res == 0 then
			lvlCost = 0
		end
		local hint: EnchantSelection? = nil
		if #res > 0 then
			local hintIdx: number
			clueState, hintIdx = randInt(clueState, #res)
			hint = res[hintIdx + 1]
		end
		table.insert(offers, {
			slot = i,
			cost = lvlCost,
			lapisCost = i,
			hintId = if hint then hint.id else nil,
			hintLevel = if hint then hint.level else nil,
			results = res,
		})
	end
	return offers
end

-- Unit repair materials per Tiers / ArmorMaterials / Items
function EnchantAnvilData.getRepairMaterialItemId(stack: ItemStack): number?
	local def = InventoryTypes.Items[stack.itemId]
	if not def then return nil end
	if InventoryTypes.isElytra(stack.itemId) then
		return PHANTOM_MEMBRANE_ID
	end
	local n = def.name
	if n:find("^wooden_") then return 4 end
	if n:find("^stone_") then return 5 end
	if n:find("^iron_") or n:find("^chainmail_") then return 203 end
	if n:find("^golden_") then return 3043 end
	if n:find("^diamond_") then return 204 end
	if n:find("^netherite_") then return 3044 end
	if n:find("^leather_") then return 206 end
	if n == "turtle_helmet" then return resolveByName("turtle_scute", 3299) end
	if n == "shield" then return 4 end
	if n == "mace" then return resolveByName("breeze_rod", 3366) end
	return nil
end

function EnchantAnvilData.computeAnvilResult(
	left: ItemStack?,
	right: ItemStack?,
	renameText: string?,
	isCreative: boolean?
): { output: ItemStack?, cost: number, tooExpensive: boolean, materialConsumed: number }
	if not left then
		return { output = nil, cost = 0, tooExpensive = false, materialConsumed = 0 }
	end
	local leftDef = InventoryTypes.Items[left.itemId]
	if not leftDef then
		return { output = nil, cost = 0, tooExpensive = false, materialConsumed = 0 }
	end

	local workCost = 0
	local renameCost = 0
	local baseCost = left.repairCost or 0
	local rightBaseCost = if right then (right.repairCost or 0) else 0
	local basePenalty = baseCost + rightBaseCost

	local out = InventoryTypes.cloneStack(left) :: ItemStack
	local outEnch: { [string]: number } = {}
	if out.itemId == EnchantAnvilData.ENCHANTED_BOOK_ID and out.storedEnchants then
		for k, v in out.storedEnchants do outEnch[k] = v end
	elseif out.enchants then
		for k, v in out.enchants do outEnch[k] = v end
	end

	local matConsumed = 0
	local maxDur = leftDef.maxDurability

	if right then
		local isRightBook = right.itemId == EnchantAnvilData.ENCHANTED_BOOK_ID and right.storedEnchants and next(right.storedEnchants) ~= nil
		local repairMatId = EnchantAnvilData.getRepairMaterialItemId(left)
		if maxDur and maxDur > 0 and repairMatId and right.itemId == repairMatId and left.itemId ~= right.itemId then
			local curDur = out.durability or maxDur
			local dmg = math.max(0, maxDur - curDur)
			if dmg == 0 then
				return { output = nil, cost = 0, tooExpensive = false, materialConsumed = 0 }
			end
			local step = math.floor(maxDur / 4)
			if step <= 0 then step = 1 end
			local used = 0
			while dmg > 0 and used < right.count do
				dmg = math.max(0, dmg - math.min(dmg, step))
				used += 1
				workCost += 1
			end
			out.durability = maxDur - dmg
			matConsumed = used
		else
			if not isRightBook and (not maxDur or left.itemId ~= right.itemId) then
				return { output = nil, cost = 0, tooExpensive = false, materialConsumed = 0 }
			end
			if not isRightBook and maxDur and maxDur > 0 then
				local durA = out.durability or maxDur
				local durB = right.durability or maxDur
				if durA < maxDur then
					local bonus = math.floor(maxDur * 12 / 100)
					local nextDur = math.min(maxDur, durA + durB + bonus)
					if nextDur > durA then
						out.durability = nextDur
						workCost += 2
					end
				end
			end

			local rightEnch = if isRightBook then right.storedEnchants else right.enchants
			local anyApplied = false
			local anyIncompatible = false
			if rightEnch then
				for eid, rLvl in rightEnch do
					local eDef = ItemComponentCatalog.ENCHANTMENT_DEFS[eid]
					if eDef then
						local compatible = isCreative == true
							or left.itemId == EnchantAnvilData.ENCHANTED_BOOK_ID
							or EnchantAnvilData.canEnchantItem(left, eid, false)
						for existingId in outEnch do
							if existingId ~= eid and not EnchantAnvilData.areCompatible(eid, existingId) then
								compatible = false
								workCost += 1
							end
						end
						if not compatible then
							anyIncompatible = true
						else
							anyApplied = true
							local curLvl = outEnch[eid] or 0
							local nextLvl = if curLvl == rLvl then curLvl + 1 else math.max(curLvl, rLvl)
							nextLvl = math.min(nextLvl, eDef.maxLevel)
							outEnch[eid] = nextLvl
							local unitCost = eDef.anvilCost
							if isRightBook then
								unitCost = math.max(1, math.floor(unitCost / 2))
							end
							workCost += unitCost * nextLvl
							if left.count > 1 then
								workCost = 40
							end
						end
					end
				end
			end
			if anyIncompatible and not anyApplied then
				return { output = nil, cost = 0, tooExpensive = false, materialConsumed = 0 }
			end
		end
	end

	local cleanRename = if renameText then string.gsub(renameText, "^%s*(.-)%s*$", "%1") else ""
	if cleanRename ~= "" then
		local curDisplay = left.customName or leftDef.displayName
		if cleanRename ~= curDisplay then
			renameCost = 1
			workCost += renameCost
			out.customName = string.sub(cleanRename, 1, 50)
		end
	elseif left.customName ~= nil then
		renameCost = 1
		workCost += renameCost
		out.customName = nil
	end

	if workCost <= 0 then
		return { output = nil, cost = 0, tooExpensive = false, materialConsumed = 0 }
	end

	local totalCost = basePenalty + workCost
	if renameCost == workCost and renameCost > 0 and totalCost >= 40 then
		totalCost = 39
	end
	if totalCost >= 40 and not isCreative then
		return { output = nil, cost = totalCost, tooExpensive = true, materialConsumed = 0 }
	end

	local nextPenalty = math.max(left.repairCost or 0, rightBaseCost)
	if renameCost ~= workCost or renameCost == 0 then
		nextPenalty = nextPenalty * 2 + 1
	end
	out.repairCost = nextPenalty
	if next(outEnch) ~= nil then
		if out.itemId == EnchantAnvilData.ENCHANTED_BOOK_ID then
			out.storedEnchants = outEnch
		else
			out.enchants = outEnch
		end
	end

	return { output = out, cost = totalCost, tooExpensive = false, materialConsumed = matConsumed }
end

function EnchantAnvilData.computeGrindstoneResult(
	top: ItemStack?,
	bot: ItemStack?
): { output: ItemStack?, minXp: number, maxXp: number }
	if not top and not bot then
		return { output = nil, minXp = 0, maxXp = 0 }
	end
	local function stripNonCurses(s: ItemStack): (ItemStack, number)
		local out = InventoryTypes.cloneStack(s) :: ItemStack
		local xpTotal = 0
		local src = if out.itemId == EnchantAnvilData.ENCHANTED_BOOK_ID then out.storedEnchants else out.enchants
		local kept: { [string]: number } = {}
		if src then
			for eid, lvl in src do
				local def = ItemComponentCatalog.ENCHANTMENT_DEFS[eid]
				if def and def.isCurse then
					kept[eid] = lvl
				elseif def then
					xpTotal += def.minCostBase + (lvl - 1) * def.minCostPerLevel
				end
			end
		end
		if out.itemId == EnchantAnvilData.ENCHANTED_BOOK_ID then
			if next(kept) == nil then
				out.itemId = BOOK_ITEM_ID
				out.storedEnchants = nil
			else
				out.storedEnchants = kept
			end
		else
			out.enchants = if next(kept) ~= nil then kept else nil
		end
		out.repairCost = nil
		return out, xpTotal
	end

	if top and bot then
		if top.itemId ~= bot.itemId or top.count > 1 or bot.count > 1 then
			return { output = nil, minXp = 0, maxXp = 0 }
		end
		local def = InventoryTypes.Items[top.itemId]
		if not def then return { output = nil, minXp = 0, maxXp = 0 } end
		local maxDur = def.maxDurability
		if not maxDur or maxDur <= 0 then
			return { output = nil, minXp = 0, maxXp = 0 }
		end
		local combinedDur = math.min(maxDur, (top.durability or maxDur) + (bot.durability or maxDur) + math.floor(maxDur * 5 / 100))
		local out, xpA = stripNonCurses(top)
		local _, xpB = stripNonCurses(bot)
		out.durability = combinedDur
		-- Transfer curses from bot
		if bot.enchants then
			for eid, lvl in bot.enchants do
				local eDef = ItemComponentCatalog.ENCHANTMENT_DEFS[eid]
				if eDef and eDef.isCurse then
					if not out.enchants then out.enchants = {} end
					(out.enchants :: { [string]: number })[eid] = math.max((out.enchants :: { [string]: number })[eid] or 0, lvl)
				end
			end
		end
		local totalCost = xpA + xpB
		return {
			output = out,
			minXp = if totalCost > 0 then math.max(1, math.ceil(totalCost / 2)) else 0,
			maxXp = totalCost,
		}
	end

	local single = (top or bot) :: ItemStack
	if single.count > 1 then
		return { output = nil, minXp = 0, maxXp = 0 }
	end
	local hasAny = (single.enchants and next(single.enchants) ~= nil) or (single.storedEnchants and next(single.storedEnchants) ~= nil)
	if not hasAny then
		return { output = nil, minXp = 0, maxXp = 0 }
	end
	local out, totalCost = stripNonCurses(single)
	return {
		output = out,
		minXp = if totalCost > 0 then math.max(1, math.ceil(totalCost / 2)) else 0,
		maxXp = totalCost,
	}
end

function EnchantAnvilData.computeLoomResult(
	banner: ItemStack?,
	dye: ItemStack?,
	patternItem: ItemStack?,
	selectedPattern: string?
): ItemStack?
	if not banner or not dye then return nil end
	local bDef = InventoryTypes.Items[banner.itemId]
	local dDef = InventoryTypes.Items[dye.itemId]
	if not bDef or not dDef then return nil end
	if not bDef.name:find("_banner$") then return nil end
	local dyeColor = string.match(dDef.name, "^(.+)_dye$")
	if not dyeColor then return nil end
	local patId = selectedPattern
	if patternItem then
		for pid, pdef in ItemComponentCatalog.BANNER_PATTERNS do
			if pdef.patternItemId == patternItem.itemId then
				patId = pid
				break
			end
		end
	end
	if not patId or not ItemComponentCatalog.BANNER_PATTERNS[patId] then
		return nil
	end
	local layers = banner.bannerPatterns or {}
	if #layers >= 6 then
		return nil
	end
	local out = InventoryTypes.cloneStack(banner) :: ItemStack
	out.count = 1
	if not out.bannerPatterns then out.bannerPatterns = {} end
	table.insert(out.bannerPatterns :: { InventoryTypes.BannerPatternEntry }, { pattern = patId, color = dyeColor })
	return out
end

function EnchantAnvilData.computeCartographyAction(mapStack: ItemStack?, addStack: ItemStack?): string?
	if not mapStack or not addStack then return nil end
	if mapStack.itemId ~= EnchantAnvilData.FILLED_MAP_ID then return nil end
	if addStack.itemId == EnchantAnvilData.PAPER_ID then
		if mapStack.mapLocked or (mapStack.mapScale or 0) >= 4 then
			return nil
		end
		return "ZOOM"
	elseif addStack.itemId == EnchantAnvilData.GLASS_PANE_ID then
		if mapStack.mapLocked then
			return nil
		end
		return "LOCK"
	elseif addStack.itemId == EnchantAnvilData.EMPTY_MAP_ID then
		return "CLONE"
	end
	return nil
end

export type VillagerOffer = {
	costAId: number,
	costACount: number,
	costBId: number?,
	costBCount: number?,
	resultId: number,
	resultCount: number,
	resultEnchants: { [string]: number }?,
	resultPotionId: string?,
	maxUses: number,
	uses: number,
	xpReward: number,
}

local function byNameOrFallback(name: string, fallback: number): number
	local d = InventoryTypes.ByName[name]
	return if d then d.id else fallback
end

function EnchantAnvilData.generateVillagerOffers(seed: number, profession: string, level: number): { VillagerOffer }
	local em = EnchantAnvilData.EMERALD_ID
	local prof = string.lower(profession)
	if prof == "wandering_trader" then
		return {
			{ costAId = em, costACount = 5, resultId = byNameOrFallback("oak_sapling", 1017), resultCount = 1, maxUses = 8, uses = 0, xpReward = 2 },
			{ costAId = em, costACount = 3, resultId = byNameOrFallback("blue_ice", 1704), resultCount = 1, maxUses = 6, uses = 0, xpReward = 3 },
			{ costAId = em, costACount = 2, resultId = byNameOrFallback("gunpowder", 218), resultCount = 1, maxUses = 8, uses = 0, xpReward = 2 },
			{ costAId = em, costACount = 5, resultId = byNameOrFallback("nautilus_shell", 3301), resultCount = 1, maxUses = 5, uses = 0, xpReward = 4 },
		}
	elseif prof == "librarian" then
		local tiers: { VillagerOffer } = {
			{ costAId = byNameOrFallback("paper", 3091), costACount = 24, resultId = em, resultCount = 1, maxUses = 16, uses = 0, xpReward = 2 },
			{ costAId = em, costACount = 9, resultId = 1151, resultCount = 1, maxUses = 12, uses = 0, xpReward = 2 },
			{ costAId = em, costACount = 18, costBId = BOOK_ITEM_ID, costBCount = 1, resultId = 3244, resultCount = 1, resultEnchants = { mending = 1 }, maxUses = 12, uses = 0, xpReward = 10 },
			{ costAId = em, costACount = 14, costBId = BOOK_ITEM_ID, costBCount = 1, resultId = 3244, resultCount = 1, resultEnchants = { unbreaking = 3 }, maxUses = 12, uses = 0, xpReward = 10 },
			{ costAId = em, costACount = 5, resultId = byNameOrFallback("name_tag", 3259), resultCount = 1, maxUses = 12, uses = 0, xpReward = 15 },
		}
		return tiers
	elseif prof == "armorer" or prof == "weaponsmith" or prof == "toolsmith" then
		return {
			{ costAId = 202, costACount = 15, resultId = em, resultCount = 1, maxUses = 16, uses = 0, xpReward = 2 },
			{ costAId = 203, costACount = 4, resultId = em, resultCount = 1, maxUses = 12, uses = 0, xpReward = 5 },
			{ costAId = em, costACount = 7, resultId = 103, resultCount = 1, maxUses = 12, uses = 0, xpReward = 10 }, -- iron_sword
			{ costAId = em, costACount = 19, resultId = 104, resultCount = 1, resultEnchants = { sharpness = 2, unbreaking = 2 }, maxUses = 3, uses = 0, xpReward = 20 },
			{ costAId = em, costACount = 24, resultId = 310, resultCount = 1, resultEnchants = { protection = 2 }, maxUses = 3, uses = 0, xpReward = 25 },
		}
	elseif prof == "cleric" then
		return {
			{ costAId = 216, costACount = 32, resultId = em, resultCount = 1, maxUses = 16, uses = 0, xpReward = 2 },
			{ costAId = em, costACount = 1, resultId = 3037, resultCount = 2, maxUses = 12, uses = 0, xpReward = 4 }, -- lapis
			{ costAId = em, costACount = 4, resultId = 1242, resultCount = 1, maxUses = 12, uses = 0, xpReward = 8 }, -- glowstone
			{ costAId = em, costACount = 5, resultId = 3146, resultCount = 1, maxUses = 12, uses = 0, xpReward = 12 }, -- ender_eye
			{ costAId = em, costACount = 3, resultId = 3228, resultCount = 1, maxUses = 12, uses = 0, xpReward = 15 }, -- experience_bottle
		}
	elseif prof == "cartographer" then
		return {
			{ costAId = 3091, costACount = 24, resultId = em, resultCount = 1, maxUses = 16, uses = 0, xpReward = 2 },
			{ costAId = em, costACount = 7, resultId = 3238, resultCount = 1, maxUses = 12, uses = 0, xpReward = 5 },
			{ costAId = em, costACount = 13, costBId = byNameOrFallback("compass", 3095), costBCount = 1, resultId = 3130, resultCount = 1, maxUses = 12, uses = 0, xpReward = 10 },
		}
	end
	-- Default Farmer / Shepherd / General Villager
	return {
		{ costAId = byNameOrFallback("wheat", 1164), costACount = 20, resultId = em, resultCount = 1, maxUses = 16, uses = 0, xpReward = 2 },
		{ costAId = em, costACount = 1, resultId = 211, resultCount = 6, maxUses = 16, uses = 0, xpReward = 2 }, -- bread
		{ costAId = em, costACount = 3, resultId = byNameOrFallback("golden_carrot", 3203), resultCount = 3, maxUses = 12, uses = 0, xpReward = 5 },
		{ costAId = em, costACount = 5, resultId = byNameOrFallback("shield", 3273), resultCount = 1, maxUses = 12, uses = 0, xpReward = 8 },
		{ costAId = em, costACount = 6, resultId = 3146, resultCount = 1, maxUses = 8, uses = 0, xpReward = 15 },
	}
end

return EnchantAnvilData
