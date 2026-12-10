--!strict
-- Authoritative Minecraft 1.21.1 Fishing system (FishingHook.java + VanillaFishingLoot.java).
-- Handles bobber casting, water float physics, Lure/Luck of the Sea & rain timers,
-- open-water detection, 1.35s bite window, loot rolling, XP orbs, and rod durability.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EnchantAnvilData = require(ReplicatedStorage.Shared.data.EnchantAnvilData)
local ItemComponentCatalog = require(ReplicatedStorage.Shared.data.ItemComponentCatalog)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)

local BSIZE = McConstants.BLOCK_SIZE -- 3 studs == 1 MC block
local GRAVITY_STUDS = 36 -- 0.03 b/t^2 * 1200 studs/s^2
local CAST_SPEED_STUDS = 36 -- 0.6 b/t * 60 studs/s
local MAX_DISTANCE_STUDS = 32 * BSIZE -- 32 MC blocks (1024 sq blocks)
local BITE_WINDOW_SEC = 1.35
local GROUND_DESPAWN_SEC = 60

export type FishingDeps = {
	isWaterBlock: (bx: number, by: number, bz: number) -> boolean,
	isRainingAt: (bx: number, by: number, bz: number) -> boolean,
	giveOrDrop: (player: Player, stack: InventoryTypes.ItemStack, worldPos: Vector3) -> (),
	spawnXpOrb: (pos: Vector3, xp: number) -> (),
	damageSlot: (player: Player, slot: number, amount: number) -> (),
	notifySound: (pos: Vector3, kind: string) -> (),
	isSolidBlock: ((bx: number, by: number, bz: number) -> boolean)?,
	isJungleBiome: ((bx: number, bz: number) -> boolean)?,
}

export type LootRollResult = {
	stack: InventoryTypes.ItemStack,
	xp: number,
	category: "fish" | "treasure" | "junk",
}

export type BobberState = {
	player: Player,
	part: Part,
	beam: Beam?,
	playerAttach: Attachment?,
	bobberAttach: Attachment?,
	pos: Vector3,
	vel: Vector3,
	state: "flying" | "bobbing",
	onGround: boolean,
	groundAge: number,
	outOfWaterTime: number,
	age: number,
	slotIndex: number?,
	lureLevel: number,
	luckLevel: number,
	timeUntilLuredTicks: number,
	timeUntilHookedTicks: number,
	biteTimer: number,
	surfaceBy: number,
	splashDone: boolean,
}

local FishingService = {}

local deps: FishingDeps? = nil
local activeBobbers: { [Player]: BobberState } = {}
local removingConn: RBXScriptConnection? = nil

local function idOf(name: string, fallback: number): number
	local def = InventoryTypes.ByName[name]
	return if def then def.id else fallback
end

local ID_COD = idOf("cod", 3102)
local ID_SALMON = idOf("salmon", 3103)
local ID_TROPICAL_FISH = idOf("tropical_fish", 3104)
local ID_PUFFERFISH = idOf("pufferfish", 3105)

local ID_NAME_TAG = idOf("name_tag", 3259)
local ID_SADDLE = idOf("saddle", 3000)
local ID_BOW = idOf("bow", 3033)
local ID_FISHING_ROD = idOf("fishing_rod", 3098)
local ID_ENCHANTED_BOOK = idOf("enchanted_book", 3244)
local ID_BOOK = idOf("book", 3092)
local ID_NAUTILUS_SHELL = idOf("nautilus_shell", 3301)

local ID_LILY_PAD = idOf("lily_pad", 1304)
local ID_LEATHER_BOOTS = idOf("leather_boots", 304)
local ID_LEATHER = idOf("leather", 206)
local ID_BONE = idOf("bone", 3127)
local ID_POTION = idOf("potion", 3140)
local ID_STRING = idOf("string", 1326)
local ID_BOWL = idOf("bowl", 3032)
local ID_STICK = idOf("stick", 201)
local ID_INK_SAC = idOf("ink_sac", 3108)
local ID_TRIPWIRE_HOOK = idOf("tripwire_hook", 1325)
local ID_ROTTEN_FLESH = idOf("rotten_flesh", 216)
local ID_BAMBOO = idOf("bamboo", 1707)

local function randFloat(rngFn: (() -> number)?): number
	return if rngFn then rngFn() else math.random()
end

local function randInt(minVal: number, maxVal: number, rngFn: (() -> number)?): number
	if maxVal <= minVal then
		return minVal
	end
	return minVal + math.floor(randFloat(rngFn) * (maxVal - minVal + 1))
end

local function readEnchantLevel(enchants: { [string]: number }?, target: string): number
	if not enchants then
		return 0
	end
	local direct = enchants[target]
	if type(direct) == "number" then
		return direct
	end
	local targetClean = string.gsub(string.lower(target), "_", "")
	for k, v in enchants do
		if type(v) == "number" then
			local kc = string.gsub(string.lower(k), "_", "")
			if kc == targetClean then
				return v
			end
		end
	end
	return 0
end

local function pickWeighted<T>(entries: { { item: T, weight: number } }, rngFn: (() -> number)?): T
	local total = 0
	for _, e in entries do
		if e.weight > 0 then
			total += e.weight
		end
	end
	local target = randFloat(rngFn) * total
	local acc = 0
	for _, e in entries do
		if e.weight > 0 then
			acc += e.weight
			if target <= acc then
				return e.item
			end
		end
	end
	return entries[#entries].item
end

-- Level-30 random treasure enchantment roll (supports treasure enchants like Mending)
local function rollEnchantsWithLevel(itemId: number, level: number, rngFn: (() -> number)?): { [string]: number }
	local isBook = (itemId == ID_ENCHANTED_BOOK or itemId == ID_BOOK)
	local tempStack: InventoryTypes.ItemStack = { itemId = itemId, count = 1 }
	local enchantability = if isBook then 1 else EnchantAnvilData.getEnchantability(tempStack)
	if enchantability <= 0 then
		enchantability = 1
	end

	local half = math.floor(enchantability / 4) + 1
	local modLevel = level + 1 + randInt(0, half - 1, rngFn) + randInt(0, half - 1, rngFn)
	local bonus = 1 + (randFloat(rngFn) + randFloat(rngFn) - 1) * 0.15
	modLevel = math.clamp(math.floor(modLevel * bonus + 0.5), 1, 1000)

	local pool: { { item: { id: string, level: number }, weight: number } } = {}
	for eid, def in ItemComponentCatalog.ENCHANTMENT_DEFS do
		local allowedPool = def.inEnchantingTable or (def.isTreasure and not def.isCurse)
		if allowedPool and (isBook or EnchantAnvilData.canEnchantItem(tempStack, eid, false)) then
			for lvl = def.maxLevel, 1, -1 do
				local minC = def.minCostBase + (lvl - 1) * def.minCostPerLevel
				local maxC = def.maxCostBase + (lvl - 1) * def.maxCostPerLevel
				if modLevel >= minC and modLevel <= maxC then
					table.insert(pool, {
						item = { id = eid, level = lvl },
						weight = def.weight,
					})
					break
				end
			end
		end
	end

	local chosen: { { id: string, level: number } } = {}
	if #pool == 0 then
		-- Guaranteed fallback enchant for level 30 treasure
		if isBook then
			return { mending = 1 }
		elseif itemId == ID_BOW then
			return { power = 3 }
		else
			return { unbreaking = 3 }
		end
	end

	local first = pickWeighted(pool, rngFn)
	table.insert(chosen, first)

	local prob = modLevel
	while true do
		if randInt(0, 49, rngFn) >= prob + 1 then
			break
		end
		local filtered: { { item: { id: string, level: number }, weight: number } } = {}
		for _, c in pool do
			local compat = true
			for _, ex in chosen do
				if c.item.id == ex.id or not EnchantAnvilData.areCompatible(c.item.id, ex.id) then
					compat = false
					break
				end
			end
			if compat then
				table.insert(filtered, c)
			end
		end
		if #filtered == 0 then
			break
		end
		table.insert(chosen, pickWeighted(filtered, rngFn))
		prob = math.floor(prob / 2)
	end

	if isBook and #chosen > 1 then
		table.remove(chosen, randInt(1, #chosen, rngFn))
	end

	local result: { [string]: number } = {}
	for _, e in chosen do
		result[e.id] = e.level
	end
	return result
end

local function makeDamagedStack(itemId: number, maxDamageFrac: number, rngFn: (() -> number)?): InventoryTypes.ItemStack
	local def = InventoryTypes.Items[itemId]
	local maxDur = if def and def.maxDurability then def.maxDurability else 64
	local fracRemaining = 1 - randFloat(rngFn) * maxDamageFrac
	local dur = math.clamp(math.floor(maxDur * fracRemaining + 0.5), 1, maxDur)
	return {
		itemId = itemId,
		count = 1,
		durability = dur,
	}
end

function FishingService.rollLoot(
	luckLevel: number?,
	openWater: boolean?,
	isJungle: boolean?,
	rngFn: (() -> number)?
): LootRollResult
	local luck = math.max(0, math.floor(luckLevel or 0))
	local inOpenWater = if openWater == nil then true else openWater

	local fishWeight = math.max(0, 85 - luck * 2)
	local treasureWeight = if inOpenWater then math.clamp(5 + luck * 2, 0, 100) else 0
	local junkWeight = math.max(0, 10 - luck * 2)

	local category = pickWeighted({
		{ item = "fish" :: "fish" | "treasure" | "junk", weight = fishWeight },
		{ item = "treasure" :: "fish" | "treasure" | "junk", weight = treasureWeight },
		{ item = "junk" :: "fish" | "treasure" | "junk", weight = junkWeight },
	}, rngFn)

	local stack: InventoryTypes.ItemStack
	if category == "fish" then
		local fishId = pickWeighted({
			{ item = ID_COD, weight = 60 },
			{ item = ID_SALMON, weight = 25 },
			{ item = ID_TROPICAL_FISH, weight = 2 },
			{ item = ID_PUFFERFISH, weight = 13 },
		}, rngFn)
		stack = { itemId = fishId, count = 1 }
	elseif category == "treasure" then
		local kind = pickWeighted({
			{ item = "name_tag", weight = 1 },
			{ item = "saddle", weight = 1 },
			{ item = "bow", weight = 1 },
			{ item = "fishing_rod", weight = 1 },
			{ item = "enchanted_book", weight = 1 },
			{ item = "nautilus_shell", weight = 1 },
		}, rngFn)
		if kind == "name_tag" then
			stack = { itemId = ID_NAME_TAG, count = 1 }
		elseif kind == "saddle" then
			stack = { itemId = ID_SADDLE, count = 1 }
		elseif kind == "nautilus_shell" then
			stack = { itemId = ID_NAUTILUS_SHELL, count = 1 }
		elseif kind == "bow" then
			stack = makeDamagedStack(ID_BOW, 0.25, rngFn)
			stack.enchants = rollEnchantsWithLevel(ID_BOW, 30, rngFn)
		elseif kind == "fishing_rod" then
			stack = makeDamagedStack(ID_FISHING_ROD, 0.25, rngFn)
			stack.enchants = rollEnchantsWithLevel(ID_FISHING_ROD, 30, rngFn)
		else
			stack = {
				itemId = ID_ENCHANTED_BOOK,
				count = 1,
				storedEnchants = rollEnchantsWithLevel(ID_ENCHANTED_BOOK, 30, rngFn),
			}
		end
	else
		local junkPool: { { item: string, weight: number } } = {
			{ item = "lily_pad", weight = 17 },
			{ item = "leather_boots", weight = 10 },
			{ item = "leather", weight = 10 },
			{ item = "bone", weight = 10 },
			{ item = "water_bottle", weight = 10 },
			{ item = "string", weight = 5 },
			{ item = "fishing_rod", weight = 2 },
			{ item = "bowl", weight = 10 },
			{ item = "stick", weight = 5 },
			{ item = "ink_sac", weight = 1 },
			{ item = "tripwire_hook", weight = 10 },
			{ item = "rotten_flesh", weight = 10 },
		}
		if isJungle then
			table.insert(junkPool, { item = "bamboo", weight = 10 })
		end
		local junkKind = pickWeighted(junkPool, rngFn)
		if junkKind == "lily_pad" then
			stack = { itemId = ID_LILY_PAD, count = 1 }
		elseif junkKind == "leather_boots" then
			stack = makeDamagedStack(ID_LEATHER_BOOTS, 0.90, rngFn)
		elseif junkKind == "leather" then
			stack = { itemId = ID_LEATHER, count = 1 }
		elseif junkKind == "bone" then
			stack = { itemId = ID_BONE, count = 1 }
		elseif junkKind == "water_bottle" then
			stack = { itemId = ID_POTION, count = 1, potionId = "water" }
		elseif junkKind == "string" then
			stack = { itemId = ID_STRING, count = 1 }
		elseif junkKind == "fishing_rod" then
			stack = makeDamagedStack(ID_FISHING_ROD, 0.90, rngFn)
		elseif junkKind == "bowl" then
			stack = { itemId = ID_BOWL, count = 1 }
		elseif junkKind == "stick" then
			stack = { itemId = ID_STICK, count = 1 }
		elseif junkKind == "ink_sac" then
			stack = { itemId = ID_INK_SAC, count = 10 }
		elseif junkKind == "tripwire_hook" then
			stack = { itemId = ID_TRIPWIRE_HOOK, count = 1 }
		elseif junkKind == "bamboo" then
			stack = { itemId = ID_BAMBOO, count = 1 }
		else
			stack = { itemId = ID_ROTTEN_FLESH, count = 1 }
		end
	end

	return {
		stack = stack,
		xp = randInt(1, 6, rngFn),
		category = category,
	}
end

local function findWaterSurfaceY(d: FishingDeps, bx: number, startBy: number, bz: number): number
	local y = startBy
	for _ = 1, 16 do
		if not d.isWaterBlock(bx, y + 1, bz) then
			break
		end
		y += 1
	end
	return y
end

-- FishingHook.calculateOpenWater: 5x4x5 open-water volume check around bobber
local function isOpenWaterAt(d: FishingDeps, bx: number, surfaceBy: number, bz: number): boolean
	for dx = -2, 2 do
		for dz = -2, 2 do
			if not d.isWaterBlock(bx + dx, surfaceBy, bz + dz) then
				return false
			end
			if not d.isWaterBlock(bx + dx, surfaceBy - 1, bz + dz) then
				return false
			end
			for dy = 1, 2 do
				if d.isWaterBlock(bx + dx, surfaceBy + dy, bz + dz) then
					return false
				end
				if d.isSolidBlock and d.isSolidBlock(bx + dx, surfaceBy + dy, bz + dz) then
					return false
				end
			end
		end
	end
	return true
end

local function isSolidAt(d: FishingDeps, bx: number, by: number, bz: number): boolean
	if d.isWaterBlock(bx, by, bz) then
		return false
	end
	if d.isSolidBlock then
		return d.isSolidBlock(bx, by, bz)
	end
	return false
end

local function getPlayerPos(player: Player): Vector3
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	return if root then root.Position else Vector3.zero
end

local function getHandAttachParent(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local rh = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")
	return if rh and rh:IsA("BasePart") then rh else nil
end

local function destroyBobberVisuals(b: BobberState)
	if b.beam then
		pcall(function() b.beam:Destroy() end)
		b.beam = nil
	end
	if b.playerAttach then
		pcall(function() b.playerAttach:Destroy() end)
		b.playerAttach = nil
	end
	if b.bobberAttach then
		pcall(function() b.bobberAttach:Destroy() end)
		b.bobberAttach = nil
	end
	if b.part then
		pcall(function() b.part:Destroy() end)
	end
end

local function createBobberVisuals(player: Player, pos: Vector3): (Part, Beam?, Attachment?, Attachment?)
	local existing = workspace:FindFirstChild("FishingBobber_" .. tostring(player.UserId))
	if existing then
		pcall(function() existing:Destroy() end)
	end

	local part = Instance.new("Part")
	part.Name = "FishingBobber_" .. tostring(player.UserId)
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(0.75, 0.75, 0.75)
	part.Color = Color3.fromRGB(220, 44, 44)
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Position = pos
	part.Parent = workspace

	local bobberAttach = Instance.new("Attachment")
	bobberAttach.Name = "BobberLineAttach"
	bobberAttach.Parent = part

	local handPart = getHandAttachParent(player)
	local playerAttach: Attachment? = nil
	local beam: Beam? = nil
	if handPart then
		local pa = Instance.new("Attachment")
		pa.Name = "FishingLineHandAttach_" .. tostring(player.UserId)
		pa.Position = Vector3.new(0, -0.35, -0.45)
		pa.Parent = handPart
		playerAttach = pa

		local bm = Instance.new("Beam")
		bm.Name = "FishingLine"
		bm.Attachment0 = pa
		bm.Attachment1 = bobberAttach
		bm.Width0 = 0.06
		bm.Width1 = 0.06
		bm.Color = ColorSequence.new(Color3.fromRGB(40, 40, 40))
		bm.LightEmission = 0
		bm.FaceCamera = true
		bm.Segments = 1
		bm.Parent = part
		beam = bm
	end

	return part, beam, playerAttach, bobberAttach
end

function FishingService.init(newDeps: FishingDeps)
	deps = newDeps
	if not removingConn then
		removingConn = Players.PlayerRemoving:Connect(function(player: Player)
			FishingService.clearPlayer(player)
		end)
	end
end

function FishingService.clearPlayer(player: Player)
	local b = activeBobbers[player]
	if b then
		activeBobbers[player] = nil
		destroyBobberVisuals(b)
	end
end

function FishingService.hasActiveBobber(player: Player): boolean
	return activeBobbers[player] ~= nil
end

function FishingService.getBobber(player: Player): BobberState?
	return activeBobbers[player]
end

function FishingService.castOrReel(
	player: Player,
	origin: Vector3,
	aimDir: Vector3,
	rodStack: InventoryTypes.ItemStack?,
	slotIndex: number?
): "cast" | "reeled" | "uninitialized"
	local d = deps
	if not d then
		return "uninitialized"
	end

	local existing = activeBobbers[player]
	if existing then
		activeBobbers[player] = nil
		local durDmg = 0
		if existing.biteTimer > 0 then
			local bx, _, bz = McConstants.studToBlock(existing.pos.X, existing.pos.Y, existing.pos.Z)
			local openWater = isOpenWaterAt(d, bx, existing.surfaceBy, bz)
			local isJungle = if d.isJungleBiome then d.isJungleBiome(bx, bz) else false
			local roll = FishingService.rollLoot(existing.luckLevel, openWater, isJungle)
			local playerPos = getPlayerPos(player)
			if playerPos == Vector3.zero then
				playerPos = origin
			end
			d.giveOrDrop(player, roll.stack, playerPos)
			d.spawnXpOrb(playerPos + Vector3.new(0, 1.5, 0), roll.xp)
			durDmg = 1
			d.notifySound(existing.pos, "catch")
		else
			if existing.onGround then
				durDmg = 2
			end
			d.notifySound(existing.pos, "reel")
		end
		if durDmg > 0 and existing.slotIndex then
			d.damageSlot(player, existing.slotIndex, durDmg)
		end
		destroyBobberVisuals(existing)
		return "reeled"
	end

	local dir = if aimDir.Magnitude > 1e-4 then aimDir.Unit else Vector3.new(0, 0, -1)
	local startPos = origin + dir * 1.2
	local initVel = dir * CAST_SPEED_STUDS + Vector3.new(0, 4.0, 0)
	local enchants = if rodStack then rodStack.enchants else nil
	local lure = math.clamp(readEnchantLevel(enchants, "lure"), 0, 3)
	local luck = math.clamp(readEnchantLevel(enchants, "luck_of_the_sea"), 0, 5)

	local part, beam, playerAttach, bobberAttach = createBobberVisuals(player, startPos)
	activeBobbers[player] = {
		player = player,
		part = part,
		beam = beam,
		playerAttach = playerAttach,
		bobberAttach = bobberAttach,
		pos = startPos,
		vel = initVel,
		state = "flying",
		onGround = false,
		groundAge = 0,
		outOfWaterTime = 0,
		age = 0,
		slotIndex = slotIndex,
		lureLevel = lure,
		luckLevel = luck,
		timeUntilLuredTicks = 0,
		timeUntilHookedTicks = 0,
		biteTimer = 0,
		surfaceBy = 0,
		splashDone = false,
	}
	d.notifySound(startPos, "cast")
	return "cast"
end

function FishingService.step(dt: number)
	local d = deps
	if not d or dt <= 0 then
		return
	end
	local stepDt = math.min(dt, 0.25)

	local list: { BobberState } = {}
	for _, b in activeBobbers do
		table.insert(list, b)
	end

	for _, b in list do
		local player = b.player
		if not player.Parent then
			FishingService.clearPlayer(player)
			continue
		end

		local playerPos = getPlayerPos(player)
		if playerPos ~= Vector3.zero and (b.pos - playerPos).Magnitude > MAX_DISTANCE_STUDS then
			FishingService.clearPlayer(player)
			continue
		end

		b.age += stepDt

		if b.state == "flying" then
			b.vel -= Vector3.new(0, GRAVITY_STUDS * stepDt, 0)
			local drag = math.pow(0.92, stepDt / McConstants.TICK_DURATION)
			b.vel *= drag

			local nextPos = b.pos + b.vel * stepDt
			local bx, by, bz = McConstants.studToBlock(nextPos.X, nextPos.Y, nextPos.Z)

			if d.isWaterBlock(bx, by, bz) then
				local surfBy = findWaterSurfaceY(d, bx, by, bz)
				local surfY = (surfBy + 1) * BSIZE - 0.15 * BSIZE
				b.state = "bobbing"
				b.onGround = false
				b.groundAge = 0
				b.outOfWaterTime = 0
				b.surfaceBy = surfBy
				b.vel = Vector3.new(b.vel.X * 0.3, b.vel.Y * 0.2, b.vel.Z * 0.3)
				b.pos = Vector3.new(nextPos.X, math.min(nextPos.Y, surfY), nextPos.Z)

				local rawWait = randInt(100, 600) - b.lureLevel * 100
				b.timeUntilLuredTicks = math.max(1, rawWait)
				b.timeUntilHookedTicks = 0
				b.biteTimer = 0
				if not b.splashDone then
					b.splashDone = true
					d.notifySound(b.pos, "splash")
				end
			elseif isSolidAt(d, bx, by, bz) or nextPos.Y < 0 then
				b.vel = Vector3.zero
				b.onGround = true
				b.groundAge += stepDt
				if b.groundAge >= GROUND_DESPAWN_SEC then
					FishingService.clearPlayer(player)
					continue
				end
			else
				b.onGround = false
				b.groundAge = 0
				b.pos = nextPos
			end
		else
			local bx, by, bz = McConstants.studToBlock(b.pos.X, b.pos.Y, b.pos.Z)
			local inWater = d.isWaterBlock(bx, by, bz)
			if not inWater and d.isWaterBlock(bx, by - 1, bz) then
				by = by - 1
				inWater = true
			end

			if inWater then
				b.outOfWaterTime = 0
				b.surfaceBy = findWaterSurfaceY(d, bx, by, bz)
			else
				b.outOfWaterTime += stepDt
				if b.outOfWaterTime >= 0.5 then
					b.state = "flying"
					continue
				end
			end

			local surfY = (b.surfaceBy + 1) * BSIZE - 0.15 * BSIZE
			local targetY = surfY + math.sin(b.age * 3.0) * 0.10
			if b.biteTimer > 0 then
				targetY = surfY - 0.95 + math.sin(b.age * 28.0) * 0.14
			end

			local dy = targetY - b.pos.Y
			local newVy = (b.vel.Y + dy * 28 * stepDt) * math.pow(0.75, stepDt / McConstants.TICK_DURATION)
			local hDrag = math.pow(0.85, stepDt / McConstants.TICK_DURATION)
			b.vel = Vector3.new(b.vel.X * hDrag, newVy, b.vel.Z * hDrag)
			b.pos = b.pos + b.vel * stepDt

			if inWater then
				local raining = d.isRainingAt(bx, b.surfaceBy + 1, bz)
				local tickStep = (stepDt / McConstants.TICK_DURATION) * (if raining then 2 else 1)

				if b.biteTimer > 0 then
					b.biteTimer -= stepDt
					if b.biteTimer <= 0 then
						b.biteTimer = 0
						local nextWait = randInt(100, 600) - b.lureLevel * 100
						b.timeUntilLuredTicks = math.max(1, nextWait)
						b.timeUntilHookedTicks = 0
					end
				elseif b.timeUntilHookedTicks > 0 then
					b.timeUntilHookedTicks -= tickStep
					if b.timeUntilHookedTicks <= 0 then
						b.timeUntilHookedTicks = 0
						b.biteTimer = BITE_WINDOW_SEC
						b.vel = Vector3.new(b.vel.X, -8.5, b.vel.Z)
						d.notifySound(b.pos, "bite")
						d.notifySound(b.pos, "splash")
					end
				elseif b.timeUntilLuredTicks > 0 then
					b.timeUntilLuredTicks -= tickStep
					if b.timeUntilLuredTicks <= 0 then
						b.timeUntilLuredTicks = 0
						b.timeUntilHookedTicks = randInt(20, 80)
					end
				end
			end
		end

		if b.part and b.part.Parent then
			b.part.CFrame = CFrame.new(b.pos)
		end
	end
end

return FishingService
