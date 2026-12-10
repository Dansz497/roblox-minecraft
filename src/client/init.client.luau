--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local ResponsiveUI = require(script:WaitForChild("ui"):WaitForChild("ResponsiveUI"))
local MapCanvasUI = require(script:WaitForChild("ui"):WaitForChild("MapCanvasUI"))

ResponsiveUI.enforceLandscape()
MapCanvasUI.createRenderer()

print("[Client] Minecraft Controller initialized.")
