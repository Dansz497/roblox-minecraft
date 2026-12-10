--!strict
-- Centralized server-created RemoteEvents in ReplicatedStorage.Remotes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = ReplicatedStorage:FindFirstChild("Remotes") :: Folder?
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
end

local function ensure(name: string): RemoteEvent
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	local re = Instance.new("RemoteEvent")
	re.Name = name
	re.Parent = folder
	return re
end

local Remotes = {
	WorldAction = ensure("WorldAction"),
	PlayerMoveState = ensure("PlayerMoveState"),
	InventoryAction = ensure("InventoryAction"),
	InventorySync = ensure("InventorySync"),
	OpenContainer = ensure("OpenContainer"),
	RespawnRequest = ensure("RespawnRequest"),
	DamageEffect = ensure("DamageEffect"),
	ProjectileAction = ensure("ProjectileAction"),
	WorldSystemAction = ensure("WorldSystemAction"),
	WorldSystemSync = ensure("WorldSystemSync"),
	PauseAction = ensure("PauseAction"),
	PauseSync = ensure("PauseSync"),
	TradeAction = ensure("TradeAction"),
	TradeSync = ensure("TradeSync"),
	VehicleAction = ensure("VehicleAction"),
	VehicleSync = ensure("VehicleSync"),
	MapSync = ensure("MapSync"),
}

return Remotes
