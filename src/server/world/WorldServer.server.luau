--!strict
-- Generates spawn chunks cleanly, streams chunks around players, ticks furnaces and day/night cycle.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local WorldApi = require(script.Parent.Parent.world.WorldApi)
local MobAIService = require(script.Parent.Parent.mobs.MobAIService)
local MobManager = require(script.Parent.Parent.mobs.MobManager)

MobAIService.setMerchantOpener(WorldApi.openMerchant)

local CHUNK_SIZE = McConstants.CHUNK_SIZE
local BSIZE = McConstants.BLOCK_SIZE

-- Balance voxel daylight and disable over-aggressive Studio bloom/specular glare.
local function configureLighting()
	Lighting.Brightness = 1.65
	Lighting.EnvironmentDiffuseScale = 0.35
	Lighting.EnvironmentSpecularScale = 0
	Lighting.ExposureCompensation = 0
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.15
	Lighting.Ambient = Color3.fromRGB(70, 72, 78)
	Lighting.OutdoorAmbient = Color3.fromRGB(88, 92, 102)

	for _, child in Lighting:GetChildren() do
		if child:IsA("BloomEffect") or child:IsA("SunRaysEffect") then
			child.Enabled = false
		elseif child:IsA("Atmosphere") then
			child.Density = 0.22
			child.Glare = 0
			child.Haze = 0
		end
	end
end

configureLighting()

-- Hide Roblox Baseplate at runtime so players walk directly on voxel terrain
local baseplate = workspace:FindFirstChild("Baseplate")
if baseplate and baseplate:IsA("BasePart") then
	baseplate:Destroy()
end

-- World chunks now load on demand per Skyblock world slot via WorldSystemServer
local sx, sy, sz = McConstants.blockToStud(0, 24, 0)

local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
if not spawn then
	spawn = Instance.new("SpawnLocation")
	spawn.Parent = workspace
end
spawn.Anchored = true
spawn.CanCollide = false
spawn.Transparency = 1
spawn.Duration = 0
spawn.Size = Vector3.new(3, 1, 3)
spawn.Position = Vector3.new(sx, sy, sz)

-- Clear decals on SpawnLocation so the ground looks cleanly voxelized
for _, child in spawn:GetChildren() do
	if child:IsA("Decal") then
		child:Destroy()
	end
end

-- Stream chunk ring around active players inside loaded Skyblock worlds
task.spawn(function()
	while true do
		for _, player in Players:GetPlayers() do
			local activeWorldId = player:GetAttribute("ActiveWorldId")
			local inGame = player:GetAttribute("GameMode") == "Playing"
				and type(activeWorldId) == "string"
				and activeWorldId ~= ""
				and WorldApi.getLoadedWorld(activeWorldId) ~= nil
			local root = if inGame
				then (player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?)
				else nil
			if root then
				local bx, _, bz = McConstants.studToBlock(root.Position.X, root.Position.Y, root.Position.Z)
				local pcx = math.floor(bx / CHUNK_SIZE)
				local pcz = math.floor(bz / CHUNK_SIZE)
				for dz = -1, 1 do
					for dx = -1, 1 do
						if not WorldApi.hasChunk(pcx + dx, pcz + dz) then
							WorldApi.ensureChunk(pcx + dx, pcz + dz)
							task.wait()
						end
					end
				end
			end
		end
		task.wait(0.5)
	end
end)

-- 20 TPS Furnace + Minecraft 24,000-tick Day/Night Cycle (starts morning 08:00)
local acc = 0
local lastAppliedClock = ((WorldApi.getDayTime() / 1000) + 6) % 24
Lighting.ClockTime = lastAppliedClock
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	while acc >= McConstants.TICK_DURATION do
		acc -= McConstants.TICK_DURATION
		if math.abs(Lighting.ClockTime - lastAppliedClock) > 0.05 then
			local externalTicks = math.floor((((Lighting.ClockTime - 6) % 24) * 1000) + 0.5)
			WorldApi.setDayTime(externalTicks)
		elseif workspace:GetAttribute("GameRule_doDaylightCycle") ~= false then
			WorldApi.stepDayTime()
		end
		WorldApi.tickSleep()
		lastAppliedClock = ((WorldApi.getDayTime() / 1000) + 6) % 24
		Lighting.ClockTime = lastAppliedClock
		WorldApi.tickFurnaces()
		WorldApi.tickChestLids()
		WorldApi.tickFluids()
		WorldApi.tickFire()
		WorldApi.tickFallingBlocks()
		WorldApi.tickRedstone()
		WorldApi.tickRandomBlocks()
		WorldApi.tickWeather()
		WorldApi.tickTrees()
		WorldApi.tickSpawners(MobManager.spawnFromSpawner)
		WorldApi.tickBeacons()
		WorldApi.tickWorkstationsAndWorldEntities(McConstants.TICK_DURATION)
	end
end)
