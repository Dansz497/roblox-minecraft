--!strict
-- Dynamic dimension Lighting / fog ambiance and portal transition effect for Overworld, Nether, and The End.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local worldAction = Remotes:WaitForChild("WorldAction") :: RemoteEvent

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

type DimPreset = {
	ambient: Color3,
	outdoorAmbient: Color3,
	fogColor: Color3,
	fogEnd: number,
	brightness: number,
	clockTime: number?,
}

local PRESETS: { [string]: DimPreset } = {
	overworld = {
		ambient = Color3.fromRGB(70, 72, 78),
		outdoorAmbient = Color3.fromRGB(88, 92, 102),
		fogColor = Color3.fromRGB(192, 216, 255),
		fogEnd = 1000,
		brightness = 1.65,
		clockTime = nil,
	},
	nether = {
		ambient = Color3.fromRGB(92, 42, 34),
		outdoorAmbient = Color3.fromRGB(108, 38, 28),
		fogColor = Color3.fromRGB(64, 14, 14),
		fogEnd = 175,
		brightness = 1.15,
		clockTime = 0,
	},
	the_end = {
		ambient = Color3.fromRGB(64, 52, 88),
		outdoorAmbient = Color3.fromRGB(72, 60, 96),
		fogColor = Color3.fromRGB(18, 10, 28),
		fogEnd = 220,
		brightness = 1.05,
		clockTime = 0,
	},
}

local overlayGui = Instance.new("ScreenGui")
overlayGui.Name = "PortalTransitionOverlay"
overlayGui.DisplayOrder = 55
overlayGui.ResetOnSpawn = false
overlayGui.IgnoreGuiInset = true
overlayGui.Parent = playerGui

local flashFrame = Instance.new("Frame")
flashFrame.Size = UDim2.fromScale(1, 1)
flashFrame.BackgroundColor3 = Color3.fromRGB(122, 36, 210)
flashFrame.BackgroundTransparency = 1
flashFrame.BorderSizePixel = 0
flashFrame.Visible = false
flashFrame.Parent = overlayGui

local flashText = Instance.new("TextLabel")
flashText.AnchorPoint = Vector2.new(0.5, 0.5)
flashText.Position = UDim2.fromScale(0.5, 0.48)
flashText.Size = UDim2.fromOffset(360, 44)
flashText.BackgroundTransparency = 1
flashText.Font = Enum.Font.Arcade
flashText.TextSize = 20
flashText.TextColor3 = Color3.fromRGB(245, 240, 255)
flashText.TextStrokeTransparency = 0.2
flashText.Text = ""
flashText.Parent = flashFrame

local function applyDimensionLighting(dimName: string)
	local preset = PRESETS[dimName] or PRESETS.overworld
	Lighting.Ambient = preset.ambient
	Lighting.OutdoorAmbient = preset.outdoorAmbient
	Lighting.FogColor = preset.fogColor
	Lighting.FogEnd = preset.fogEnd
	Lighting.Brightness = preset.brightness
	if preset.clockTime ~= nil then
		Lighting.ClockTime = preset.clockTime
	end
end

local function playTransition(dimName: string, kind: string?)
	applyDimensionLighting(dimName)
	local isEnd = kind == "end" or dimName == "the_end"
	flashFrame.BackgroundColor3 = if isEnd then Color3.fromRGB(14, 10, 24) else Color3.fromRGB(126, 36, 215)
	flashText.Text = if dimName == "nether"
		then "Entering The Nether..."
		elseif dimName == "the_end" then "Entering The End..."
		else "Entering Overworld..."
	flashFrame.BackgroundTransparency = 0.12
	flashText.TextTransparency = 0
	flashFrame.Visible = true
	local tw = TweenService:Create(flashFrame, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	})
	local twText = TweenService:Create(flashText, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		TextTransparency = 1,
	})
	tw:Play()
	twText:Play()
	tw.Completed:Once(function()
		flashFrame.Visible = false
	end)
end

player:GetAttributeChangedSignal("Dimension"):Connect(function()
	local d = player:GetAttribute("Dimension")
	if type(d) == "string" then
		applyDimensionLighting(d)
	end
end)

worldAction.OnClientEvent:Connect(function(action: any, a1: any, a2: any)
	if action == "DimensionChange" and type(a1) == "string" then
		playTransition(a1, if type(a2) == "string" then a2 else nil)
	end
end)

local initDim = player:GetAttribute("Dimension")
if type(initDim) == "string" then
	applyDimensionLighting(initDim)
end
