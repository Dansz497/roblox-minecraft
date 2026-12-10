--!strict
-- Client input controller for seated Boats and Minecarts (streams steer/throttle to VehicleService).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ClientSettings = require(script.Parent.Parent.state.ClientSettings)
local InventoryState = require(script.Parent.Parent.state.InventoryState)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local vehicleAction = remotes:WaitForChild("VehicleAction") :: RemoteEvent

local lastSentAt = 0
local lastSteer = 0
local lastThr = 0

RunService.RenderStepped:Connect(function()
	local vid = player:GetAttribute("RidingVehicleId")
	if type(vid) ~= "string" or vid == "" then
		return
	end
	if ClientSettings.isCapturingBind() or InventoryState.isMenuOpen() or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
		if lastSteer ~= 0 or lastThr ~= 0 then
			lastSteer = 0
			lastThr = 0
			lastSentAt = os.clock()
			vehicleAction:FireServer("Steer", 0, 0)
		end
		return
	end
	local steer = 0
	if ClientSettings.isActionDown("left") or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
		steer -= 1
	end
	if ClientSettings.isActionDown("right") or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
		steer += 1
	end
	local thr = 0
	if ClientSettings.isActionDown("forward") or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
		thr += 1
	end
	if ClientSettings.isActionDown("back") or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
		thr -= 1
	end
	if ClientSettings.isActionDown("sneak") or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then
		vehicleAction:FireServer("Dismount")
		return
	end
	local now = os.clock()
	if steer ~= lastSteer or thr ~= lastThr or (now - lastSentAt >= 0.1) then
		lastSteer = steer
		lastThr = thr
		lastSentAt = now
		vehicleAction:FireServer("Steer", steer, thr)
	end
end)
