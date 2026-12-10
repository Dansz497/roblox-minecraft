--!strict
-- Handles player inventory initialization, drop physics stepping, and validated InventoryAction requests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local InventoryTypes = require(ReplicatedStorage.Shared.types.InventoryTypes)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local MobManager = require(script.Parent.Parent.mobs.MobManager)
local PlayerStats = require(script.Parent.Parent.players.PlayerStats)
local Remotes = require(script.Parent.Parent.network.Remotes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)
local TradeService = require(script.Parent.Parent.systems.TradeService)
local WorkstationService = require(script.Parent.Parent.systems.WorkstationService)
local WorldAccessService = require(script.Parent.Parent.world.WorldAccessService)
local WorldApi = require(script.Parent.Parent.world.WorldApi)

Players.PlayerAdded:Connect(function(player)
	ServerInventory.initPlayer(player)
end)

for _, player in Players:GetPlayers() do
	if not ServerInventory.getState(player) then
		ServerInventory.initPlayer(player)
	end
end

Players.PlayerRemoving:Connect(function(player)
	WorldApi.closeFurnaceViewer(player)
	ServerInventory.removePlayer(player)
end)

RunService.Heartbeat:Connect(ServerInventory.step)

local TRADING_BLOCKED_ACTIONS: { [string]: boolean } = {
	Click = true,
	MoveSlot = true,
	SplitSlot = true,
	ApplyRecipe = true,
	Craft = true,
	FurnaceClick = true,
	ChestClick = true,
	BeaconClick = true,
	BeaconConfirm = true,
	BeaconShiftFromInv = true,
	WsClick = true,
	BrewClick = true,
	WsSelect = true,
	WsShiftInv = true,
	LecternAction = true,
	Drop = true,
	DropCarried = true,
	Eat = true,
	SpawnEgg = true,
	CatalogGive = true,
	ToggleCreative = true,
}

Remotes.InventoryAction.OnServerEvent:Connect(function(player: Player, action: any, a1: any, a2: any, a3: any, a4: any)
	if type(action) ~= "string" then return end
	if TRADING_BLOCKED_ACTIONS[action] and TradeService.isTrading(player) then return end

	if action == "Click" then
		if type(a1) ~= "number" or type(a2) ~= "number" then return end
		ServerInventory.handleSlotClick(player, a1, a2, a3 == true)

	elseif action == "MoveSlot" then
		if type(a1) ~= "number" or type(a2) ~= "number" then return end
		ServerInventory.moveOrSwapSlot(player, a1, a2)

	elseif action == "SplitSlot" then
		if type(a1) ~= "number" or type(a2) ~= "number" then return end
		ServerInventory.splitSlotToCarried(player, a1, a2)

	elseif action == "ApplyRecipe" then
		if type(a1) ~= "number" or type(a2) ~= "number" then return end
		ServerInventory.applyRecipe(player, a1, a2, a3 == true)

	elseif action == "Craft" then
		if type(a1) ~= "number" then return end
		ServerInventory.craft(player, a1, a2 == true)

	elseif action == "FurnaceClick" then
		if type(a1) ~= "string" or type(a2) ~= "string" or type(a3) ~= "number" then return end
		WorldApi.handleFurnaceSlot(player, a1, a2, a3)

	elseif action == "ChestClick" then
		if type(a1) ~= "string" or type(a2) ~= "number" or type(a3) ~= "number" then return end
		WorldApi.handleChestSlot(player, a1, a2, a3, a4 == true)

	elseif action == "BeaconClick" then
		if type(a1) ~= "string" or type(a2) ~= "number" then return end
		WorldApi.handleBeaconClick(player, a1, a2, a3 == true)

	elseif action == "BeaconShiftFromInv" then
		if type(a1) ~= "string" or type(a2) ~= "number" then return end
		WorldApi.handleBeaconShiftFromInv(player, a1, a2)

	elseif action == "BeaconConfirm" then
		if type(a1) ~= "string" then return end
		WorldApi.handleBeaconConfirm(player, a1, a2, a3)

	elseif action == "WsClick" or action == "BrewClick" or action == "WsSelect" or action == "WsShiftInv" or action == "LecternAction" then
		WorkstationService.handleAction(player, action, a1, a2, a3)

	elseif action == "Select" then
		if type(a1) ~= "number" then return end
		ServerInventory.setSelectedSlot(player, a1)

	elseif action == "Drop" then
		local slot: number? = if type(a1) == "number" then math.floor(a1) else nil
		local dropSpec: boolean | number = if type(a2) == "number" then math.floor(a2) else (a2 == true)
		local aimDir: Vector3? = if typeof(a3) == "Vector3" then a3 else nil
		ServerInventory.dropFromSlot(player, slot, dropSpec, aimDir)

	elseif action == "DropCarried" then
		local singleOnly = a1 == true
		local aimDir: Vector3? = if typeof(a2) == "Vector3" then a2 else nil
		ServerInventory.dropCarriedItem(player, singleOnly, aimDir)

	elseif action == "Eat" then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end
		local useOffhand = (a1 == true)
		local held = if useOffhand then ServerInventory.getOffhandItem(player) else ServerInventory.getSelectedItem(player)
		local def = held and InventoryTypes.Items[held.itemId]
		if not def or not def.nutrition then
			if not useOffhand then
				held = ServerInventory.getOffhandItem(player)
				def = held and InventoryTypes.Items[held.itemId]
				useOffhand = true
			end
		end
		if not def or not def.nutrition then return end
		local creative = AdminConfig.isVerifiedCreative(player)
		local food = tonumber(player:GetAttribute("Food")) or 20
		if not creative and food >= 20 and not (def.absorptionBonus or def.alwaysEdible) then return end
		local isStew = def.name == "mushroom_stew"
			or def.name == "rabbit_stew"
			or def.name == "beetroot_soup"
			or def.name == "suspicious_stew"
		local consumed: boolean
		if creative then
			consumed = true
		elseif isStew then
			consumed = if useOffhand then ServerInventory.replaceOffhand(player, 3032) else ServerInventory.replaceSelected(player, 3032)
		else
			consumed = if useOffhand then ServerInventory.consumeOffhand(player, 1) else ServerInventory.consumeSelected(player, 1)
		end
		if consumed then
			PlayerStats.eatFood(player, def.nutrition, def.saturationMod or 0.3, def.absorptionBonus)
		end

	elseif action == "SpawnEgg" then
		if not WorldAccessService.checkModifyOrNotify(player) then return end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hum or not root or hum.Health <= 0 then return end
		if typeof(a1) ~= "Vector3" then return end
		local surfacePos = a1 :: Vector3
		if surfacePos.X ~= surfacePos.X or surfacePos.Y ~= surfacePos.Y or surfacePos.Z ~= surfacePos.Z then return end
		if (surfacePos - root.Position).Magnitude > 24 then return end
		local held = ServerInventory.getSelectedItem(player)
		local def = held and InventoryTypes.Items[held.itemId]
		if not def or string.sub(def.name, -10) ~= "_spawn_egg" then return end
		-- SpawnEggItem.java:63-69: clicking a spawner assigns the mob inside it instead of spawning outside.
		if typeof(a3) == "Vector3" then
			local v = a3 :: Vector3
			if math.isfinite(v.X) and math.isfinite(v.Y) and math.isfinite(v.Z) then
				local bx, by, bz = math.floor(v.X + 0.5), math.floor(v.Y + 0.5), math.floor(v.Z + 0.5)
				local blockCenter = Vector3.new(McConstants.blockToStud(bx, by, bz))
				if (blockCenter - root.Position).Magnitude <= 24 and WorldApi.getBlock(bx, by, bz) == BlockData.SPAWNER then
					if WorldApi.setSpawnerMob(bx, by, bz, MobManager.resolveKind(def.name)) and not AdminConfig.isVerifiedCreative(player) then
						ServerInventory.consumeSelected(player, 1)
					end
				end
			end
			return
		end
		local normalY = if type(a2) == "number" and a2 == a2 then a2 else 1
		local spawned = MobManager.spawnFromEgg(def.name, surfacePos, normalY, def.iconColor)
		if spawned and not AdminConfig.isVerifiedCreative(player) then
			ServerInventory.consumeSelected(player, 1)
		end

	elseif action == "CatalogGive" then
		if not AdminConfig.isVerifiedCreative(player) then return end
		if type(a1) ~= "number" then return end
		local itemId = math.floor(a1)
		local def = InventoryTypes.Items[itemId]
		if not def then return end
		local req = if type(a2) == "number" then math.floor(a2) else 1
		local count = math.clamp(req, 1, def.maxStack)
		ServerInventory.giveItem(player, itemId, count)

	elseif action == "ToggleCreative" then
		if not AdminConfig.isAdminUserId(player.UserId) then return end
		local nextCreative = if type(a1) == "boolean" then a1 else not (player:GetAttribute("CreativeMode") == true)
		player:SetAttribute("CreativeMode", nextCreative)
		if nextCreative then
			player:SetAttribute("Food", 20)
			player:SetAttribute("Saturation", 5)
			player:SetAttribute("Air", 300)
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.Health = hum.MaxHealth
			end
		end

	elseif action == "QuickCraft" then
		if TradeService.isTrading(player) then return end
		if type(a1) ~= "table" then return end
		local mode = a1.mode
		local cKind = a1.containerKind
		local cKey = a1.containerKey
		local targets = a1.targets
		if (mode ~= 0 and mode ~= 1) or type(targets) ~= "table" then return end
		if cKind == "Chest" or cKind == "Furnace" then
			if type(cKey) == "string" then
				WorldApi.quickCraftContainer(player, cKind, cKey, mode, targets)
			end
		else
			local slotNums: { number } = {}
			for _, t in targets do
				if type(t) == "table" and t.kind == "inv" and type(t.key) == "number" then
					table.insert(slotNums, t.key)
				elseif type(t) == "number" then
					table.insert(slotNums, t)
				end
			end
			ServerInventory.quickCraft(player, mode, slotNums)
		end

	elseif action == "PickupAll" then
		if TradeService.isTrading(player) then return end
		if type(a1) == "string" and (a1 == "Chest" or a1 == "Furnace") and type(a2) == "string" then
			WorldApi.pickupAllContainer(player, a1, a2)
		else
			ServerInventory.pickupAll(player)
		end

	elseif action == "QuickMoveAll" then
		if TradeService.isTrading(player) then return end
		if type(a1) ~= "table" then return end
		local itemId = a1.itemId
		local potionId = if type(a1.potionId) == "string" then a1.potionId else nil
		local section = a1.section
		local cKey = a1.containerKey
		if type(itemId) ~= "number" or type(section) ~= "string" then return end
		if (section == "chest" or section == "chest_to_inv") and type(cKey) == "string" then
			WorldApi.quickMoveMatchingChest(player, cKey, math.floor(itemId), potionId, section == "chest")
		else
			ServerInventory.quickMoveMatching(player, math.floor(itemId), potionId, section)
		end

	elseif action == "HotbarSwap" then
		if TradeService.isTrading(player) then return end
		if type(a1) ~= "number" or type(a2) ~= "table" then return end
		local hotbarSlot = math.floor(a1)
		local targetKind = a2.kind
		local targetSlot = a2.slot
		local cKind = a2.containerKind
		local cKey = a2.containerKey
		if targetKind == "chest" or targetKind == "furnace" then
			if type(cKind) == "string" and type(cKey) == "string" then
				WorldApi.swapSlotWithHotbarContainer(player, cKind, cKey, targetKind, targetSlot, hotbarSlot)
			end
		elseif targetKind == "inv" and type(targetSlot) == "number" then
			ServerInventory.swapSlotWithHotbar(player, targetSlot, hotbarSlot)
		end

	elseif action == "DropChest" then
		if TradeService.isTrading(player) then return end
		if type(a1) ~= "string" or type(a2) ~= "number" then return end
		local dropAll = if type(a3) == "table" then a3.dropAll == true else a3 == true
		local rawDir = if type(a3) == "table" then a3.aimDir else nil
		local aimDir: Vector3? = nil
		if typeof(rawDir) == "Vector3" then
			local v = rawDir :: Vector3
			if math.isfinite(v.X) and math.isfinite(v.Y) and math.isfinite(v.Z) and v.Magnitude > 0.001 then
				aimDir = v.Unit
			end
		end
		WorldApi.dropChestSlot(player, a1, a2, dropAll, aimDir)

	elseif action == "MiddleClone" then
		if TradeService.isTrading(player) then return end
		if not AdminConfig.isVerifiedCreative(player) then return end
		if type(a1) == "number" then
			ServerInventory.cloneStackToCarried(player, a1)
		end

	elseif action == "SplitContainerSlot" then
		if TradeService.isTrading(player) then return end
		if type(a1) ~= "table" then return end
		local cKind = a1.containerKind
		local cKey = a1.containerKey
		local slotKey = a1.slotKey
		local splitCount = a1.splitCount
		if (cKind == "Chest" or cKind == "Furnace") and type(cKey) == "string" and type(splitCount) == "number" then
			WorldApi.splitContainerSlotToCarried(player, cKind, cKey, slotKey, math.floor(splitCount))
		end

	elseif action == "MoveContainerSlot" then
		if TradeService.isTrading(player) then return end
		if type(a1) ~= "table" then return end
		local cKind = a1.containerKind
		local cKey = a1.containerKey
		local fromKind = a1.fromKind
		local fromKey = a1.fromKey
		local toKind = a1.toKind
		local toKey = a1.toKey
		if (cKind == "Chest" or cKind == "Furnace") and type(cKey) == "string" and type(fromKind) == "string" and type(toKind) == "string" then
			WorldApi.moveOrSwapContainerSlots(player, cKind, cKey, fromKind, fromKey, toKind, toKey)
		end

	elseif action == "CatalogGiveSlot" then
		if TradeService.isTrading(player) then return end
		if not AdminConfig.isVerifiedCreative(player) then return end
		if type(a1) == "number" and type(a2) == "number" and type(a3) == "number" then
			ServerInventory.catalogGiveToSlot(player, math.floor(a1), math.floor(a2), math.floor(a3))
		end

	elseif action == "PickBlock" then
		if TradeService.isTrading(player) then return end
		if type(a1) == "number" then
			ServerInventory.pickBlock(player, math.floor(a1), AdminConfig.isVerifiedCreative(player))
		end

	elseif action == "Close" then
		ServerInventory.clearCraftingGrid(player, true)
		WorldApi.closeFurnaceViewer(player)
		WorkstationService.closeViewer(player)

	elseif action == "CyclePotion" then
		if TradeService.isTrading(player) then return end
		ServerInventory.cycleHeldPotion(player)

	elseif action == "SwapOffhand" then
		if TradeService.isTrading(player) then return end
		ServerInventory.swapOffhand(player, if type(a1) == "number" then math.floor(a1) else nil)

	elseif action == "EquipSlot" then
		if TradeService.isTrading(player) then return end
		ServerInventory.equipFromSlot(player, if type(a1) == "number" then math.floor(a1) else nil)
	end
end)
