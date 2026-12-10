--!strict
-- Server-authoritative Minecraft 1.21.1 Beacon system:
-- Pyramid validation (layers 1..4), unobstructed sky & stained-glass beam mixing,
-- periodic 80-tick (4.0s) StatusEffects pulse, payment slot validation, SFX, & persistence.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BeaconData = require(ReplicatedStorage.Shared.data.BeaconData)
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)

local AchievementsService = require(script.Parent.Parent.systems.AchievementsService)
local Remotes = require(script.Parent.Parent.network.Remotes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)
local StatusEffects = require(script.Parent.Parent.systems.StatusEffects)
local WorldAccessService = require(script.Parent.WorldAccessService)

local CHUNK_SIZE = McConstants.CHUNK_SIZE
local HEIGHT = McConstants.CHUNK_HEIGHT
local BSIZE = McConstants.BLOCK_SIZE

export type WorldBridge = {
	getBlock: (bx: number, by: number, bz: number) -> number,
	isChunkLoaded: (cx: number, cz: number) -> boolean,
	getBlockPart: (bx: number, by: number, bz: number) -> Part?,
	worldIdForBlock: (bx: number, bz: number) -> string?,
	getLoadedWorld: (worldId: string) -> { worldId: string, slotIndex: number, originBX: number, originBZ: number }?,
	markWorldDirty: (worldId: string) -> (),
	slotForChunk: (cx: number) -> number,
	canReach: (player: Player, bx: number, by: number, bz: number) -> boolean,
	closeOtherContainers: ((player: Player) -> ())?,
}

export type BeaconState = {
	key: string,
	bx: number,
	by: number,
	bz: number,
	levels: number,
	primary: string?,
	secondary: string?,
	beamActive: boolean,
	beamSections: { BeaconData.BeamSection },
	viewers: { [Player]: boolean },
	payments: { [Player]: InventoryTypes.ItemStack },
}

export type SavedBeaconEntry = {
	primary: string?,
	secondary: string?,
}

local BeaconService = {}
local ctx: WorldBridge? = nil
local beacons: { [string]: BeaconState } = {}
local tickCounter = 0

local function coordKey(bx: number, by: number, bz: number): string
	return bx .. "," .. by .. "," .. bz
end

local function isBlockTransparent(blockId: number): boolean
	local def = BlockData.get(blockId)
	return def ~= nil and def.transparent == true
end

local function sendBeaconSfx(b: BeaconState, sfxKind: string, maxRangeStuds: number)
	local bridge = ctx
	local wid = if bridge then bridge.worldIdForBlock(b.bx, b.bz) else nil
	local sx, sy, sz = McConstants.blockToStud(b.bx, b.by, b.bz)
	local origin = Vector3.new(sx, sy, sz)
	for _, p in Players:GetPlayers() do
		if p.Parent and (wid == nil or p:GetAttribute("ActiveWorldId") == wid) then
			local char = p.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if root and (root.Position - origin).Magnitude <= maxRangeStuds then
				Remotes.WorldAction:FireClient(p, "BeaconSfx", sfxKind, origin)
			end
		end
	end
end

local function sendSnapshot(player: Player, b: BeaconState)
	if not player.Parent then
		return
	end
	local pay = b.payments[player]
	local payCopy: InventoryTypes.ItemStack? = if pay
		then {
			itemId = pay.itemId,
			count = pay.count,
			durability = pay.durability,
			potionId = pay.potionId,
		}
		else nil
	Remotes.OpenContainer:FireClient(player, "Beacon", b.key, {
		key = b.key,
		bx = b.bx,
		by = b.by,
		bz = b.bz,
		levels = b.levels,
		beamActive = b.beamActive,
		primary = b.primary,
		secondary = b.secondary,
		payment = payCopy,
	})
end

local function broadcastViewers(b: BeaconState)
	for p in b.viewers do
		if p.Parent then
			sendSnapshot(p, b)
		else
			b.viewers[p] = nil
		end
	end
end

local function syncBeaconPart(b: BeaconState)
	local bridge = ctx
	if not bridge then
		return
	end
	local part = bridge.getBlockPart(b.bx, b.by, b.bz)
	if not part or part:GetAttribute("BlockId") ~= BeaconData.BEACON_BLOCK_ID then
		return
	end
	local isActive = b.levels > 0 and b.beamActive and #b.beamSections > 0
	part:SetAttribute("BeaconActive", isActive)
	part:SetAttribute("BeaconLevels", b.levels)
	part:SetAttribute("BeaconPrimary", b.primary)
	part:SetAttribute("BeaconSecondary", b.secondary)
	part:SetAttribute("BeaconBeamSections", if isActive then BeaconData.encodeBeamSections(b.beamSections) else "")
end

local function returnPaymentToPlayerOrDrop(b: BeaconState, player: Player)
	local st = b.payments[player]
	if not st or st.count <= 0 then
		b.payments[player] = nil
		return
	end
	b.payments[player] = nil
	local remaining = st.count
	if player.Parent and ServerInventory.getState(player) ~= nil then
		remaining = ServerInventory.giveItem(player, st.itemId, st.count, st.durability, st.potionId)
		ServerInventory.sync(player)
	end
	if remaining > 0 then
		local sx, sy, sz = McConstants.blockToStud(b.bx, b.by + 1, b.bz)
		ServerInventory.spawnDrop(Vector3.new(sx, sy, sz), st.itemId, remaining, st.durability, {
			potionId = st.potionId,
		})
	end
end

local function recomputeBeacon(b: BeaconState, emitSfx: boolean): boolean
	local bridge = ctx
	if not bridge then
		return false
	end
	local cx = math.floor(b.bx / CHUNK_SIZE)
	local cz = math.floor(b.bz / CHUNK_SIZE)
	if not bridge.isChunkLoaded(cx, cz) then
		return false
	end
	if bridge.getBlock(b.bx, b.by, b.bz) ~= BeaconData.BEACON_BLOCK_ID then
		return false
	end

	local wasActive = b.levels > 0 and b.beamActive
	local oldLevels = b.levels
	local oldEncoded = BeaconData.encodeBeamSections(b.beamSections)

	local newLevels = BeaconData.computeLevels(bridge.getBlock, b.bx, b.by, b.bz, 0)
	local beamOk, rawSections = BeaconData.computeBeamSections(
		bridge.getBlock,
		isBlockTransparent,
		b.bx,
		b.by,
		b.bz,
		HEIGHT - 1
	)
	local newSections = if newLevels > 0 and beamOk then rawSections else {}
	local isActive = newLevels > 0 and beamOk and #newSections > 0

	b.levels = newLevels
	b.beamActive = beamOk
	b.beamSections = newSections

	if emitSfx and isActive ~= wasActive then
		sendBeaconSfx(b, if isActive then "Activate" else "Deactivate", 256)
	end

	local newEncoded = BeaconData.encodeBeamSections(newSections)
	local changed = isActive ~= wasActive or newLevels ~= oldLevels or newEncoded ~= oldEncoded
	syncBeaconPart(b)
	if changed then
		broadcastViewers(b)
	end
	return changed
end

local function applyEffects(b: BeaconState)
	if b.levels <= 0 or not b.beamActive or not b.primary then
		return
	end
	local applied = BeaconData.resolveAppliedEffects(b.levels, b.primary, b.secondary)
	if #applied == 0 then
		return
	end

	local bridge = ctx
	local wid = if bridge then bridge.worldIdForBlock(b.bx, b.bz) else nil
	local rangeBlocks = BeaconData.getRangeBlocks(b.levels)
	local rangeStuds = rangeBlocks * BSIZE
	local sx, sy, sz = McConstants.blockToStud(b.bx, b.by, b.bz)

	for _, p in Players:GetPlayers() do
		if not p.Parent then
			continue
		end
		if wid ~= nil and p:GetAttribute("ActiveWorldId") ~= wid then
			continue
		end
		local char = p.Character
		if not char or not char.Parent then
			continue
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hum or hum.Health <= 0 or not root then
			continue
		end
		local pos = root.Position
		-- Vanilla BeaconBlockEntity.applyEffects: AABB(pos).inflate(range).expandTowards(0, worldHeight, 0)
		if math.abs(pos.X - sx) <= rangeStuds
			and math.abs(pos.Z - sz) <= rangeStuds
			and pos.Y >= (sy - rangeStuds)
		then
			for _, eff in applied do
				StatusEffects.apply(char, eff.id, eff.durationSec, eff.amplifier, true)
			end
			AchievementsService.recordProgress(p, "beacon_active", 1)
			if b.levels >= BeaconData.MAX_LEVELS then
				AchievementsService.recordProgress(p, "beacon_full", 1)
			end
		end
	end
end

function BeaconService.init(bridge: WorldBridge)
	ctx = bridge
end

function BeaconService.ensureBeacon(bx: number, by: number, bz: number): BeaconState
	local key = coordKey(bx, by, bz)
	local existing = beacons[key]
	if existing then
		return existing
	end
	local b: BeaconState = {
		key = key,
		bx = bx,
		by = by,
		bz = bz,
		levels = 0,
		primary = nil,
		secondary = nil,
		beamActive = false,
		beamSections = {},
		viewers = {},
		payments = {},
	}
	beacons[key] = b
	recomputeBeacon(b, false)
	return b
end

function BeaconService.syncPart(part: Part, bx: number, by: number, bz: number)
	local b = beacons[coordKey(bx, by, bz)]
	if not b then
		return
	end
	local isActive = b.levels > 0 and b.beamActive and #b.beamSections > 0
	part:SetAttribute("BeaconActive", isActive)
	part:SetAttribute("BeaconLevels", b.levels)
	part:SetAttribute("BeaconPrimary", b.primary)
	part:SetAttribute("BeaconSecondary", b.secondary)
	part:SetAttribute("BeaconBeamSections", if isActive then BeaconData.encodeBeamSections(b.beamSections) else "")
end

function BeaconService.removeBeacon(bx: number, by: number, bz: number)
	local key = coordKey(bx, by, bz)
	local b = beacons[key]
	if not b then
		return
	end
	if b.levels > 0 and b.beamActive then
		sendBeaconSfx(b, "Deactivate", 256)
	end
	local viewerList: { Player } = {}
	for p in b.viewers do
		table.insert(viewerList, p)
	end
	for p in b.payments do
		if not b.viewers[p] then
			table.insert(viewerList, p)
		end
	end
	for _, p in viewerList do
		returnPaymentToPlayerOrDrop(b, p)
		b.viewers[p] = nil
		if p.Parent then
			Remotes.OpenContainer:FireClient(p, "None", nil, nil)
		end
	end
	beacons[key] = nil
end

function BeaconService.onBlockChanged(bx: number, by: number, bz: number, oldId: number, newId: number)
	local bridge = ctx
	if oldId == BeaconData.BEACON_BLOCK_ID and newId ~= BeaconData.BEACON_BLOCK_ID then
		BeaconService.removeBeacon(bx, by, bz)
		if bridge then
			local wid = bridge.worldIdForBlock(bx, bz)
			if wid then
				bridge.markWorldDirty(wid)
			end
		end
	elseif newId == BeaconData.BEACON_BLOCK_ID then
		local b = BeaconService.ensureBeacon(bx, by, bz)
		recomputeBeacon(b, true)
		if bridge then
			local wid = bridge.worldIdForBlock(bx, bz)
			if wid then
				bridge.markWorldDirty(wid)
			end
		end
	end

	-- Revalidate beacons whose sky column or 4-layer pyramid overlaps (bx, by, bz)
	for _, b in beacons do
		local inColumn = bx == b.bx and bz == b.bz and by >= b.by
		local dy = b.by - by
		local inPyramid = dy >= 1 and dy <= BeaconData.MAX_LEVELS
			and math.abs(bx - b.bx) <= dy
			and math.abs(bz - b.bz) <= dy
		if (inColumn or inPyramid) and not (bx == b.bx and by == b.by and bz == b.bz) then
			recomputeBeacon(b, true)
		end
	end
end

function BeaconService.openBeacon(player: Player, bx: number, by: number, bz: number)
	local bridge = ctx
	if not bridge or not player.Parent then
		return
	end
	if not WorldAccessService.checkModifyOrNotify(player) then
		return
	end
	if not bridge.canReach(player, bx, by, bz) then
		return
	end
	if bridge.getBlock(bx, by, bz) ~= BeaconData.BEACON_BLOCK_ID then
		return
	end

	BeaconService.closeViewer(player)
	if bridge.closeOtherContainers then
		bridge.closeOtherContainers(player)
	end

	local b = BeaconService.ensureBeacon(bx, by, bz)
	recomputeBeacon(b, false)
	b.viewers[player] = true
	sendSnapshot(player, b)
end

function BeaconService.closeViewer(player: Player)
	for _, b in beacons do
		local hadViewer = b.viewers[player] == true
		local hadPay = b.payments[player] ~= nil
		b.viewers[player] = nil
		if hadPay then
			returnPaymentToPlayerOrDrop(b, player)
		end
		if hadViewer and pcall(function() return player.Parent end) then
			-- Client closes UI locally when initiating close; only ensure payment returned.
		end
	end
end

function BeaconService.handlePaymentClick(player: Player, bKey: string, _button: number, shift: boolean)
	local bridge = ctx
	if not bridge or not WorldAccessService.checkModifyOrNotify(player) then
		return
	end
	local b = beacons[bKey]
	local state = ServerInventory.getState(player)
	if not (b and state) or not bridge.canReach(player, b.bx, b.by, b.bz) then
		return
	end
	b.viewers[player] = true

	local cur = b.payments[player]
	local carried = state.carried

	if shift then
		if cur then
			local rem = ServerInventory.giveItem(player, cur.itemId, cur.count, cur.durability, cur.potionId)
			if rem <= 0 then
				b.payments[player] = nil
			else
				cur.count = rem
			end
			ServerInventory.sync(player)
			sendSnapshot(player, b)
		end
		return
	end

	if cur == nil then
		if carried and carried.count > 0 and BeaconData.isValidPaymentItem(carried.itemId) then
			b.payments[player] = { itemId = carried.itemId, count = 1 }
			carried.count -= 1
			if carried.count <= 0 then
				state.carried = nil
			end
			ServerInventory.sync(player)
			sendSnapshot(player, b)
		end
		return
	end

	-- cur exists (max stack size = 1 per BeaconMenu.PaymentSlot)
	if carried == nil then
		state.carried = cur
		b.payments[player] = nil
		ServerInventory.sync(player)
		sendSnapshot(player, b)
	elseif BeaconData.isValidPaymentItem(carried.itemId) and carried.count == 1 and carried.itemId ~= cur.itemId then
		b.payments[player] = carried
		state.carried = cur
		ServerInventory.sync(player)
		sendSnapshot(player, b)
	end
end

function BeaconService.handleQuickMoveFromInventory(player: Player, bKey: string, invSlot: number)
	local bridge = ctx
	if not bridge or not WorldAccessService.checkModifyOrNotify(player) then
		return
	end
	local b = beacons[bKey]
	local state = ServerInventory.getState(player)
	if not (b and state) or not bridge.canReach(player, b.bx, b.by, b.bz) then
		return
	end
	local slotIdx = math.floor(invSlot)
	if slotIdx < 1 or slotIdx > 36 then
		return
	end
	b.viewers[player] = true
	if b.payments[player] ~= nil then
		return
	end
	local st = state.slots[slotIdx]
	if not st or st.count <= 0 or not BeaconData.isValidPaymentItem(st.itemId) then
		return
	end
	b.payments[player] = { itemId = st.itemId, count = 1 }
	st.count -= 1
	if st.count <= 0 then
		state.slots[slotIdx] = nil
	end
	ServerInventory.sync(player)
	sendSnapshot(player, b)
end

function BeaconService.handleSetPowers(player: Player, bKey: string, rawPrimary: string?, rawSecondary: string?)
	local bridge = ctx
	if not bridge or not WorldAccessService.checkModifyOrNotify(player) then
		return
	end
	local b = beacons[bKey]
	if not b or not bridge.canReach(player, b.bx, b.by, b.bz) then
		return
	end
	local pay = b.payments[player]
	if not pay or pay.count <= 0 or not BeaconData.isValidPaymentItem(pay.itemId) then
		return
	end

	recomputeBeacon(b, false)
	local normPrim = BeaconData.normalizeEffectId(rawPrimary)
	if not normPrim or not BeaconData.canSelectPrimary(b.levels, normPrim) then
		return
	end

	local normSec = BeaconData.normalizeEffectId(rawSecondary)
	local validSec: string? = nil
	if normSec and BeaconData.canSelectSecondary(b.levels, normPrim, normSec) then
		validSec = normSec
	end

	-- Consume 1 payment item
	pay.count -= 1
	if pay.count <= 0 then
		b.payments[player] = nil
	end

	b.primary = normPrim
	b.secondary = validSec

	local wid = bridge.worldIdForBlock(b.bx, b.bz)
	if wid then
		bridge.markWorldDirty(wid)
	end

	syncBeaconPart(b)
	sendBeaconSfx(b, "PowerSelect", 256)

	if b.levels > 0 and b.beamActive then
		applyEffects(b)
	end
	broadcastViewers(b)
	ServerInventory.sync(player)
end

function BeaconService.tick()
	tickCounter += 1
	local bridge = ctx
	if not bridge then
		return
	end

	-- Evict viewers who walked out of reach or switched worlds
	for _, b in beacons do
		local dropViewers: { Player }? = nil
		for p in b.viewers do
			if not p.Parent or not bridge.canReach(p, b.bx, b.by, b.bz) then
				if not dropViewers then
					dropViewers = {}
				end
				table.insert(dropViewers :: { Player }, p)
			end
		end
		if dropViewers then
			for _, p in dropViewers :: { Player } do
				returnPaymentToPlayerOrDrop(b, p)
				b.viewers[p] = nil
				if p.Parent then
					Remotes.OpenContainer:FireClient(p, "None", nil, nil)
				end
			end
		end
	end

	if tickCounter % BeaconData.PULSE_INTERVAL_TICKS ~= 0 then
		return
	end

	for _, b in beacons do
		recomputeBeacon(b, true)
		if b.levels > 0 and b.beamActive then
			sendBeaconSfx(b, "Ambient", 100)
			if b.primary then
				applyEffects(b)
			end
		end
	end
end

function BeaconService.pruneSlot(targetSlot: number, slotForChunkFn: (number) -> number)
	local dropKeys: { string } = {}
	for k, b in beacons do
		if slotForChunkFn(math.floor(b.bx / CHUNK_SIZE)) == targetSlot then
			table.insert(dropKeys, k)
		end
	end
	for _, k in dropKeys do
		local b = beacons[k]
		for p in b.viewers do
			returnPaymentToPlayerOrDrop(b, p)
			b.viewers[p] = nil
		end
		for p in b.payments do
			returnPaymentToPlayerOrDrop(b, p)
		end
		beacons[k] = nil
	end
end

function BeaconService.exportWorldBeacons(worldId: string): { [string]: SavedBeaconEntry }?
	local bridge = ctx
	if not bridge then
		return nil
	end
	local lw = bridge.getLoadedWorld(worldId)
	if not lw then
		return nil
	end
	local out: { [string]: SavedBeaconEntry } = {}
	for _, b in beacons do
		if (b.primary ~= nil or b.secondary ~= nil) and bridge.slotForChunk(math.floor(b.bx / CHUNK_SIZE)) == lw.slotIndex then
			local relKey = coordKey(b.bx - lw.originBX, b.by, b.bz - lw.originBZ)
			out[relKey] = {
				primary = b.primary,
				secondary = b.secondary,
			}
		end
	end
	return out
end

function BeaconService.loadWorldBeacons(lw: { originBX: number, originBZ: number }, savedBeacons: { [string]: SavedBeaconEntry }?)
	if type(savedBeacons) ~= "table" then
		return
	end
	for relKey, raw in savedBeacons do
		local sx, sy, sz = string.match(relKey, "^(%-?%d+),(%-?%d+),(%-?%d+)$")
		if sx and sy and sz and type(raw) == "table" then
			local rx = (tonumber(sx) :: number) + lw.originBX
			local ry = tonumber(sy) :: number
			local rz = (tonumber(sz) :: number) + lw.originBZ
			local bKey = coordKey(rx, ry, rz)
			local prim = BeaconData.normalizeEffectId(raw.primary)
			local sec = BeaconData.normalizeEffectId(raw.secondary)
			local b = BeaconService.ensureBeacon(rx, ry, rz)
			b.primary = prim
			b.secondary = sec
			recomputeBeacon(b, false)
			beacons[bKey] = b
		end
	end
end

return BeaconService
