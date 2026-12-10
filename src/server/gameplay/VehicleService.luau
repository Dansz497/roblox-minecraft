--!strict
-- Server-authoritative Boats, Chest Boats, Minecarts, Chest/TNT/Hopper Minecarts & Rail physics.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local Remotes = require(script.Parent.Parent.network.Remotes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)

type ItemStack = InventoryTypes.ItemStack

export type VehicleDeps = {
	getBlock: (bx: number, by: number, bz: number) -> number,
	setBlock: (bx: number, by: number, bz: number, id: number) -> (),
	getSignalAt: (bx: number, by: number, bz: number) -> number,
	spawnDrop: (pos: Vector3, itemId: number, count: number, dur: number?, opts: any?) -> (),
	explode: (pos: Vector3, radiusBlocks: number) -> (),
	openChestContainer: ((player: Player, containerKey: string, slots: { [number]: ItemStack }, title: string) -> ())?,
}

export type VehicleKind = "boat" | "chest_boat" | "minecart" | "chest_minecart" | "tnt_minecart" | "hopper_minecart"

type VehicleEntry = {
	id: string,
	kind: VehicleKind,
	itemId: number,
	model: Model,
	hull: BasePart,
	seat: Seat,
	pos: Vector3,
	vel: Vector3,
	yaw: number,
	rider: Player?,
	steer: number,
	throttle: number,
	hp: number,
	fuseTicks: number?,
	slots: { [number]: ItemStack }?,
}

local VehicleService = {}

local BSIZE = McConstants.BLOCK_SIZE
local deps: VehicleDeps? = nil
local vehicles: { [string]: VehicleEntry } = {}
local activeDetectorRails: { [string]: boolean } = {}
local nextVehicleId = 1

local vehiclesFolder = workspace:FindFirstChild("Vehicles") :: Folder?
if not vehiclesFolder then
	vehiclesFolder = Instance.new("Folder")
	vehiclesFolder.Name = "Vehicles"
	vehiclesFolder.Parent = workspace
end

local function isIceBlock(id: number): boolean
	return id == 1228 or id == 1476 or id == 1704
end

local function isSolidGround(id: number): boolean
	if id == 0 or id == BlockData.WATER or id == BlockData.LAVA then
		return false
	end
	local def = BlockData.get(id)
	return def ~= nil and def.solid
end

local function createVehicleModel(entryKind: string, itemId: number, pos: Vector3, yaw: number): (Model, BasePart, Seat)
	local model = Instance.new("Model")
	local isBoat = entryKind == "boat" or entryKind == "chest_boat"
	model.Name = string.format("McVehicle_%s_%d", entryKind, nextVehicleId)

	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Anchored = true
	hull.CanCollide = true
	hull.Material = if isBoat then Enum.Material.WoodPlanks else Enum.Material.Metal
	hull.Color = if isBoat
		then Color3.fromRGB(168, 128, 76)
		elseif entryKind == "tnt_minecart" then Color3.fromRGB(165, 58, 52)
		else Color3.fromRGB(115, 118, 126)
	hull.Size = if isBoat then Vector3.new(BSIZE * 1.35, BSIZE * 0.55, BSIZE * 1.9) else Vector3.new(BSIZE * 0.95, BSIZE * 0.72, BSIZE * 1.15)
	hull.CFrame = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	hull.Parent = model

	local seat = Instance.new("Seat")
	seat.Name = "RiderSeat"
	seat.Anchored = true
	seat.CanCollide = false
	seat.Transparency = 1
	seat.Size = Vector3.new(1.5, 0.5, 1.5)
	seat.CFrame = CFrame.new(pos + Vector3.new(0, BSIZE * 0.35, 0)) * CFrame.Angles(0, yaw, 0)
	seat.Parent = model

	if entryKind == "chest_boat" or entryKind == "chest_minecart" or entryKind == "tnt_minecart" or entryKind == "hopper_minecart" then
		local cargo = Instance.new("Part")
		cargo.Name = "CargoBox"
		cargo.Anchored = true
		cargo.CanCollide = false
		cargo.Size = Vector3.new(BSIZE * 0.65, BSIZE * 0.65, BSIZE * 0.65)
		cargo.Material = if entryKind == "tnt_minecart" then Enum.Material.Neon else Enum.Material.Wood
		cargo.Color = if entryKind == "tnt_minecart"
			then Color3.fromRGB(200, 48, 42)
			elseif entryKind == "hopper_minecart" then Color3.fromRGB(70, 74, 78)
			else Color3.fromRGB(154, 108, 48)
		cargo.CFrame = hull.CFrame * CFrame.new(0, BSIZE * 0.45, -BSIZE * 0.25)
		cargo.Parent = model
	end

	model.PrimaryPart = hull
	model:SetAttribute("VehicleKind", entryKind)
	model:SetAttribute("ItemId", itemId)
	model.Parent = vehiclesFolder
	return model, hull, seat
end

local function destroyVehicle(entry: VehicleEntry, dropItem: boolean)
	if entry.rider and entry.rider.Character then
		local hum = entry.rider.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.Sit = false end
		entry.rider:SetAttribute("RidingVehicleId", "")
	end
	if dropItem and deps then
		deps.spawnDrop(entry.pos + Vector3.new(0, 1, 0), entry.itemId, 1, nil, nil)
		if entry.slots then
			for _, st in entry.slots do
				if st and st.count > 0 then
					deps.spawnDrop(entry.pos + Vector3.new(0, 1, 0), st.itemId, st.count, st.durability, {
						potionId = st.potionId,
						metaStack = st,
					})
				end
			end
		end
	end
	vehicles[entry.id] = nil
	if entry.model.Parent then
		entry.model:Destroy()
	end
end

function VehicleService.init(d: VehicleDeps)
	deps = d
end

function VehicleService.isDetectorRailPowered(bx: number, by: number, bz: number): boolean
	return activeDetectorRails[string.format("%d,%d,%d", bx, by, bz)] == true
end

function VehicleService.tryPlaceFromItem(player: Player, itemId: number, bx: number, by: number, bz: number): boolean
	if not deps then return false end
	local def = InventoryTypes.Items[itemId]
	if not def then return false end
	local name = def.name

	local kind: VehicleKind? = nil
	if name:find("_chest_boat$") then
		kind = "chest_boat"
	elseif name:find("_boat$") or name:find("_raft$") then
		kind = "boat"
	elseif name == "minecart" then
		kind = "minecart"
	elseif name == "chest_minecart" then
		kind = "chest_minecart"
	elseif name == "tnt_minecart" then
		kind = "tnt_minecart"
	elseif name == "hopper_minecart" then
		kind = "hopper_minecart"
	end
	if not kind then return false end

	local targetBid = deps.getBlock(bx, by, bz)
	local isCart = kind:find("minecart") ~= nil
	local spawnY = by + 1
	if isCart then
		if BlockData.isRail(targetBid) then
			spawnY = by
		elseif not BlockData.isRail(deps.getBlock(bx, by + 1, bz)) then
			return false
		end
	else
		if targetBid == BlockData.WATER then
			spawnY = by
		end
	end

	local sx, sy, sz = McConstants.blockToStud(bx, spawnY, bz)
	local pos = Vector3.new(sx, sy + (if isCart then 0 else BSIZE * 0.25), sz)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local yaw = if root then math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z) else 0

	local vid = "veh_" .. tostring(nextVehicleId)
	nextVehicleId += 1
	local model, hull, seat = createVehicleModel(kind, itemId, pos, yaw)
	model:SetAttribute("VehicleId", vid)

	local hasChest = kind == "chest_boat" or kind == "chest_minecart" or kind == "hopper_minecart"
	local entry: VehicleEntry = {
		id = vid,
		kind = kind,
		itemId = itemId,
		model = model,
		hull = hull,
		seat = seat,
		pos = pos,
		vel = Vector3.zero,
		yaw = yaw,
		rider = nil,
		steer = 0,
		throttle = 0,
		hp = 6,
		slots = if hasChest then {} else nil,
	}
	vehicles[vid] = entry
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if seat.Occupant == nil and entry.rider then
			entry.rider:SetAttribute("RidingVehicleId", "")
			entry.rider = nil
			entry.steer = 0
			entry.throttle = 0
		end
	end)
	return true
end

function VehicleService.interactVehicle(player: Player, model: Model, shift: boolean): boolean
	local vid = tostring(model:GetAttribute("VehicleId") or "")
	local entry = vehicles[vid]
	if not entry then return false end
	if shift and entry.slots and deps and deps.openChestContainer then
		deps.openChestContainer(player, "veh_" .. vid, entry.slots, if entry.kind == "chest_boat" then "Boat with Chest" else "Minecart with Chest")
		return true
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	if entry.rider == player then
		hum.Sit = false
		player:SetAttribute("RidingVehicleId", "")
		entry.rider = nil
		return true
	elseif not entry.rider then
		entry.rider = player
		player:SetAttribute("RidingVehicleId", vid)
		entry.seat:Sit(hum)
		return true
	end
	return false
end

function VehicleService.attackVehicle(player: Player, model: Model, creative: boolean): boolean
	local vid = tostring(model:GetAttribute("VehicleId") or "")
	local entry = vehicles[vid]
	if not entry then return false end
	entry.hp -= if creative then 99 else 3
	if entry.hp <= 0 then
		destroyVehicle(entry, not creative)
	end
	return true
end

local RAIL_OFFSETS = {
	{ 1, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 }, { 0, 0, -1 },
}

local function findNextRailDir(bx: number, by: number, bz: number, prefX: number, prefZ: number): (number, number, number)
	if not deps then return prefX, 0, prefZ end
	local bestScore = -999
	local outX, outY, outZ = 0, 0, 0
	for _, off in RAIL_OFFSETS do
		local nx, nz = bx + off[1], bz + off[3]
		for _, dy in { 1, 0, -1 } do
			if BlockData.isRail(deps.getBlock(nx, by + dy, nz)) then
				local dot = off[1] * prefX + off[3] * prefZ
				if dot > bestScore then
					bestScore = dot
					outX, outY, outZ = off[1], dy, off[3]
				end
				break
			end
		end
	end
	return outX, outY, outZ
end

function VehicleService.step(dt: number)
	if not deps then return end
	local stepDt = math.min(dt, 0.05)
	table.clear(activeDetectorRails)

	for _, entry in table.clone(vehicles) do
		if not entry.model.Parent then
			vehicles[entry.id] = nil
			continue
		end

		if entry.kind == "boat" or entry.kind == "chest_boat" then
			local steer = entry.steer
			local thr = entry.throttle
			entry.yaw += -steer * 2.1 * stepDt
			local fwd = Vector3.new(-math.sin(entry.yaw), 0, -math.cos(entry.yaw))

			local bx, by, bz = McConstants.studToBlock(entry.pos.X, entry.pos.Y - 0.5, entry.pos.Z)
			local curId = deps.getBlock(bx, by, bz)
			local belowId = deps.getBlock(bx, by - 1, bz)
			local inWater = curId == BlockData.WATER or deps.getBlock(bx, by + 1, bz) == BlockData.WATER
			local onIce = isIceBlock(belowId) or isIceBlock(curId)

			local accel = if inWater then 28 elseif onIce then 65 else 11
			local drag = if inWater then 0.94 elseif onIce then 0.988 else 0.78
			entry.vel = Vector3.new(entry.vel.X * drag, entry.vel.Y, entry.vel.Z * drag)
			if math.abs(thr) > 0.05 then
				entry.vel += fwd * (thr * accel * stepDt)
			end
			local maxSpeed = if onIce then 72 else 24
			local flatSpeed = Vector3.new(entry.vel.X, 0, entry.vel.Z).Magnitude
			if flatSpeed > maxSpeed then
				local ratio = maxSpeed / flatSpeed
				entry.vel = Vector3.new(entry.vel.X * ratio, entry.vel.Y, entry.vel.Z * ratio)
			end

			if inWater then
				local targetY = (by + 0.55) * BSIZE
				entry.vel = Vector3.new(entry.vel.X, (targetY - entry.pos.Y) * 8, entry.vel.Z)
			elseif not isSolidGround(belowId) then
				entry.vel = Vector3.new(entry.vel.X, math.max(entry.vel.Y - 40 * stepDt, -48), entry.vel.Z)
			else
				local floorY = by * BSIZE + BSIZE * 0.25
				if entry.pos.Y < floorY then
					entry.pos = Vector3.new(entry.pos.X, floorY, entry.pos.Z)
				end
				entry.vel = Vector3.new(entry.vel.X, math.max(0, entry.vel.Y), entry.vel.Z)
			end

			local nextPos = entry.pos + entry.vel * stepDt
			local nbx, nby, nbz = McConstants.studToBlock(nextPos.X, nextPos.Y, nextPos.Z)
			if isSolidGround(deps.getBlock(nbx, nby, nbz)) then
				entry.vel = Vector3.new(0, entry.vel.Y, 0)
			else
				entry.pos = nextPos
			end
		else
			-- Minecart physics on rails
			local bx, by, bz = McConstants.studToBlock(entry.pos.X, entry.pos.Y, entry.pos.Z)
			local railId = deps.getBlock(bx, by, bz)
			if not BlockData.isRail(railId) then
				if BlockData.isRail(deps.getBlock(bx, by - 1, bz)) then
					by -= 1
					railId = deps.getBlock(bx, by, bz)
				end
			end

			if BlockData.isRail(railId) then
				local fwd = Vector3.new(-math.sin(entry.yaw), 0, -math.cos(entry.yaw))
				local rx, ry, rz = findNextRailDir(bx, by, bz, fwd.X, fwd.Z)
				if rx ~= 0 or rz ~= 0 then
					entry.yaw = math.atan2(-rx, -rz)
					fwd = Vector3.new(rx, ry * 0.5, rz).Unit
				end

				local flatVel = Vector3.new(entry.vel.X, 0, entry.vel.Z)
				local curSpeed = flatVel:Dot(Vector3.new(fwd.X, 0, fwd.Z))
				if math.abs(entry.throttle) > 0.1 and entry.rider then
					curSpeed += entry.throttle * 14 * stepDt
				end

				if railId == 1103 then -- powered_rail
					if deps.getSignalAt(bx, by, bz) > 0 then
						local pushSign = if math.abs(curSpeed) > 0.1 then math.sign(curSpeed) else 1
						curSpeed = pushSign * math.max(math.abs(curSpeed), 22)
					else
						curSpeed *= 0.65
					end
				elseif railId == 1104 then -- detector_rail
					activeDetectorRails[string.format("%d,%d,%d", bx, by, bz)] = true
				elseif railId == 1403 and deps.getSignalAt(bx, by, bz) > 0 then -- activator_rail
					if entry.rider and entry.rider.Character then
						local hum = entry.rider.Character:FindFirstChildOfClass("Humanoid")
						if hum then hum.Sit = false end
						entry.rider:SetAttribute("RidingVehicleId", "")
						entry.rider = nil
					end
					if entry.kind == "tnt_minecart" and not entry.fuseTicks then
						entry.fuseTicks = 80
					end
				end

				curSpeed = math.clamp(curSpeed * 0.985, -24, 24)
				local snapY = by * BSIZE
				entry.vel = Vector3.new(fwd.X * curSpeed, 0, fwd.Z * curSpeed)
				entry.pos = Vector3.new(entry.pos.X + entry.vel.X * stepDt, snapY, entry.pos.Z + entry.vel.Z * stepDt)
			else
				if not isSolidGround(deps.getBlock(bx, by - 1, bz)) then
					entry.vel = Vector3.new(entry.vel.X * 0.95, math.max(entry.vel.Y - 40 * stepDt, -48), entry.vel.Z * 0.95)
				else
					entry.vel = Vector3.new(entry.vel.X * 0.85, 0, entry.vel.Z * 0.85)
				end
				entry.pos += entry.vel * stepDt
			end

			if entry.fuseTicks then
				entry.fuseTicks -= 1
				if entry.fuseTicks <= 0 then
					local boomPos = entry.pos
					destroyVehicle(entry, false)
					deps.explode(boomPos, 4)
					continue
				end
			end

			if entry.kind == "hopper_minecart" and entry.slots then
				local dropsFolder = workspace:FindFirstChild("Drops")
				if dropsFolder then
					for _, d in dropsFolder:GetChildren() do
						if d:IsA("BasePart") and d:GetAttribute("DropKind") == "Item" and (d.Position - entry.pos).Magnitude <= 4.0 then
							local id = tonumber(d:GetAttribute("ItemId")) or 0
							local cnt = tonumber(d:GetAttribute("Count")) or 0
							if id > 0 and cnt > 0 then
								for sIdx = 1, 5 do
									local slotSt = entry.slots[sIdx]
									if not slotSt then
										entry.slots[sIdx] = { itemId = id, count = cnt }
										d:Destroy()
										break
									elseif slotSt.itemId == id and slotSt.count < 64 then
										local add = math.min(64 - slotSt.count, cnt)
										slotSt.count += add
										cnt -= add
										if cnt <= 0 then
											d:Destroy()
											break
										else
											d:SetAttribute("Count", cnt)
										end
									end
								end
							end
						end
					end
				end
			end
		end

		local cf = CFrame.new(entry.pos) * CFrame.Angles(0, entry.yaw, 0)
		entry.hull.CFrame = cf
		entry.seat.CFrame = cf * CFrame.new(0, BSIZE * 0.35, 0)
		local cargo = entry.model:FindFirstChild("CargoBox") :: BasePart?
		if cargo then
			cargo.CFrame = cf * CFrame.new(0, BSIZE * 0.45, -BSIZE * 0.25)
		end
	end
end

Remotes.VehicleAction.OnServerEvent:Connect(function(player: Player, action: any, a1: any, a2: any)
	if action == "Steer" then
		local vid = tostring(player:GetAttribute("RidingVehicleId") or "")
		local entry = vehicles[vid]
		if entry and entry.rider == player then
			entry.steer = math.clamp(tonumber(a1) or 0, -1, 1)
			entry.throttle = math.clamp(tonumber(a2) or 0, -1, 1)
		end
	elseif action == "Dismount" then
		local vid = tostring(player:GetAttribute("RidingVehicleId") or "")
		local entry = vehicles[vid]
		if entry and entry.rider == player then
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then hum.Sit = false end
			player:SetAttribute("RidingVehicleId", "")
			entry.rider = nil
			entry.steer = 0
			entry.throttle = 0
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local vid = tostring(player:GetAttribute("RidingVehicleId") or "")
	local entry = vehicles[vid]
	if entry and entry.rider == player then
		entry.rider = nil
		entry.steer = 0
		entry.throttle = 0
	end
end)

return VehicleService
