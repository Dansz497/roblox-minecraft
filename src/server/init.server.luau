--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)

pcall(function()
	StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
end)

print("[Server] Minecraft Voxel Core initialized.")
