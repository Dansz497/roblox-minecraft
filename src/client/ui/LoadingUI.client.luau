--!strict
--[[
	Minecraft 1.21.1 authentic loading screen renderer:
	- LoadingOverlay ("splash"): #EF323D CylorStudio logo + smoothed bar
	- LevelLoadingScreen ("chunks"): 12-color ChunkStatus mosaic + %d%%
	- ReceivingLevelScreen ("terrain"): portal/blur backdrop + "Loading terrain..."
	- GenericMessageScreen / ProgressScreen ("dots" / "progress"): 300ms dots + stage bar
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local McConstants = require(Shared:WaitForChild("config"):WaitForChild("McConstants"))
local TexPackBlocks = require(Shared:WaitForChild("data"):WaitForChild("generated"):WaitForChild("TexPackBlocks"))
local LoadingState = require(script.Parent.Parent.state.LoadingState)
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)
local ResponsiveUI = require(script.Parent.ResponsiveUI)

local FONT = Enum.Font.Arcade
local GRID_RADIUS = 7
local GRID_DIAMETER = GRID_RADIUS * 2 + 1 -- 15x15 chunk visualization mosaic
local CHUNK_COLORS = LoadingState.CHUNK_STATUS_COLORS
local NUM_CHUNK_COLORS = #CHUNK_COLORS
local SPLASH_HOLD_MIN_PROGRESS = 0.995
local BOOT_MAX_WAIT_SEC = 2.6
local TERRAIN_SETTLE_SEC = 0.35
local TERRAIN_FALLBACK_SEC = 3.0
local BACKDROP_FADE_OUT_SEC = 0.25
local DIRT_BLOCK_ID = 3

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

local blurEffect = Lighting:FindFirstChild("McLoadingBlur") :: BlurEffect?
if not blurEffect then
	local created = Instance.new("BlurEffect")
	created.Name = "McLoadingBlur"
	created.Size = 0
	created.Enabled = false
	created.Parent = Lighting
	blurEffect = created
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MinecraftLoadingUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 100
screenGui.Parent = playerGui

-- Fullscreen modal blocker (prevents clicking underlying menus during loading)
local modalBlocker = Instance.new("TextButton")
modalBlocker.Name = "ModalBlocker"
modalBlocker.Size = UDim2.fromScale(1, 1)
modalBlocker.BackgroundTransparency = 1
modalBlocker.Text = ""
modalBlocker.AutoButtonColor = false
modalBlocker.Visible = false
modalBlocker.Active = true
modalBlocker.Selectable = false
modalBlocker.Modal = false
modalBlocker.ZIndex = 1
modalBlocker.Parent = screenGui

-- Backdrop & center loading group (opaque Screen.renderMenuBackgroundTexture + fade tail)
local backdropGroup = Instance.new("CanvasGroup")
backdropGroup.Name = "BackdropGroup"
backdropGroup.Size = UDim2.fromScale(1, 1)
backdropGroup.BorderSizePixel = 0
backdropGroup.BackgroundTransparency = 1
backdropGroup.GroupTransparency = 0
backdropGroup.Visible = false
backdropGroup.ZIndex = 2
backdropGroup.Parent = screenGui

local backdropFrame = Instance.new("Frame")
backdropFrame.Name = "Backdrop"
backdropFrame.Size = UDim2.fromScale(1, 1)
backdropFrame.BorderSizePixel = 0
backdropFrame.ClipsDescendants = true
backdropFrame.BackgroundColor3 = Color3.fromRGB(24, 17, 12)
backdropFrame.BackgroundTransparency = 0
backdropFrame.ZIndex = 2
backdropFrame.Parent = backdropGroup

local dirtBackdrop = Instance.new("ImageLabel")
dirtBackdrop.Name = "DirtBackdrop"
dirtBackdrop.Size = UDim2.fromScale(1, 1)
dirtBackdrop.BorderSizePixel = 0
dirtBackdrop.BackgroundColor3 = Color3.fromRGB(24, 17, 12)
dirtBackdrop.BackgroundTransparency = 0
dirtBackdrop.ImageColor3 = Color3.fromRGB(74, 74, 74)
dirtBackdrop.ImageTransparency = 0
dirtBackdrop.ResampleMode = Enum.ResamplerMode.Pixelated
dirtBackdrop.ScaleType = Enum.ScaleType.Tile
dirtBackdrop.TileSize = UDim2.fromOffset(64, 64)
dirtBackdrop.ZIndex = 2
dirtBackdrop.Parent = backdropFrame

local dirtVignette = Instance.new("Frame")
dirtVignette.Name = "Vignette"
dirtVignette.Size = UDim2.fromScale(1, 1)
dirtVignette.BorderSizePixel = 0
dirtVignette.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
dirtVignette.BackgroundTransparency = 0
dirtVignette.ZIndex = 3
dirtVignette.Parent = backdropFrame
local dirtVignetteGrad = Instance.new("UIGradient")
dirtVignetteGrad.Rotation = 90
dirtVignetteGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.25),
	NumberSequenceKeypoint.new(0.45, 0.62),
	NumberSequenceKeypoint.new(1, 0.20),
})
dirtVignetteGrad.Parent = dirtVignette

-- Nether portal animated overlay (ReceivingLevelScreen.NETHER_PORTAL)
local portalImage = Instance.new("ImageLabel")
portalImage.Name = "NetherPortalBackdrop"
portalImage.Size = UDim2.fromScale(1, 1)
portalImage.BorderSizePixel = 0
portalImage.BackgroundColor3 = Color3.fromRGB(36, 10, 56)
portalImage.BackgroundTransparency = 0
portalImage.ImageTransparency = 0.16
portalImage.ResampleMode = Enum.ResamplerMode.Pixelated
portalImage.ScaleType = Enum.ScaleType.Tile
portalImage.TileSize = UDim2.fromOffset(96, 96)
portalImage.Visible = false
portalImage.ZIndex = 4
portalImage.Parent = backdropFrame

-- End portal parallax starfield layers (ReceivingLevelScreen.END_PORTAL)
local endPortalLayer1 = Instance.new("ImageLabel")
endPortalLayer1.Name = "EndPortalLayer1"
endPortalLayer1.Size = UDim2.new(1, 192, 1, 192)
endPortalLayer1.BorderSizePixel = 0
endPortalLayer1.BackgroundTransparency = 1
endPortalLayer1.ImageColor3 = Color3.fromRGB(115, 220, 235)
endPortalLayer1.ImageTransparency = 0.25
endPortalLayer1.ResampleMode = Enum.ResamplerMode.Pixelated
endPortalLayer1.ScaleType = Enum.ScaleType.Tile
endPortalLayer1.TileSize = UDim2.fromOffset(192, 192)
endPortalLayer1.Visible = false
endPortalLayer1.ZIndex = 4
endPortalLayer1.Parent = backdropFrame

local endPortalLayer2 = Instance.new("ImageLabel")
endPortalLayer2.Name = "EndPortalLayer2"
endPortalLayer2.Size = UDim2.new(1, 192, 1, 192)
endPortalLayer2.BorderSizePixel = 0
endPortalLayer2.BackgroundTransparency = 1
endPortalLayer2.ImageColor3 = Color3.fromRGB(170, 125, 245)
endPortalLayer2.ImageTransparency = 0.35
endPortalLayer2.ResampleMode = Enum.ResamplerMode.Pixelated
endPortalLayer2.ScaleType = Enum.ScaleType.Tile
endPortalLayer2.TileSize = UDim2.fromOffset(192, 192)
endPortalLayer2.Visible = false
endPortalLayer2.ZIndex = 4
endPortalLayer2.Parent = backdropFrame

-- Center container for chunks / terrain / dots / progress
local centerPanel = Instance.new("Frame")
centerPanel.Name = "CenterPanel"
centerPanel.AnchorPoint = Vector2.new(0.5, 0.5)
centerPanel.Position = UDim2.fromScale(0.5, 0.5)
centerPanel.Size = UDim2.fromOffset(420, 240)
centerPanel.BackgroundTransparency = 1
centerPanel.ZIndex = 5
centerPanel.Parent = backdropGroup

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "Title"
titleLabel.AnchorPoint = Vector2.new(0.5, 0)
titleLabel.Position = UDim2.fromScale(0.5, 0)
titleLabel.Size = UDim2.new(1, -24, 0, 32)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = FONT
titleLabel.Text = "Loading..."
titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
titleLabel.TextStrokeColor3 = Color3.fromRGB(16, 16, 16)
titleLabel.TextStrokeTransparency = 0
titleLabel.TextSize = 22
titleLabel.ZIndex = 6
titleLabel.Parent = centerPanel

local percentLabel = Instance.new("TextLabel")
percentLabel.Name = "Percent"
percentLabel.AnchorPoint = Vector2.new(0.5, 0)
percentLabel.Position = UDim2.new(0.5, 0, 0, 34)
percentLabel.Size = UDim2.new(1, -24, 0, 22)
percentLabel.BackgroundTransparency = 1
percentLabel.Font = FONT
percentLabel.Text = "0%"
percentLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
percentLabel.TextStrokeColor3 = Color3.fromRGB(16, 16, 16)
percentLabel.TextStrokeTransparency = 0
percentLabel.TextSize = 18
percentLabel.Visible = false
percentLabel.ZIndex = 6
percentLabel.Parent = centerPanel

-- Chunk generation mosaic (LevelLoadingScreen.renderChunks)
local chunkMapFrame = Instance.new("Frame")
chunkMapFrame.Name = "ChunkMap"
chunkMapFrame.AnchorPoint = Vector2.new(0.5, 0)
chunkMapFrame.Position = UDim2.new(0.5, 0, 0, 62)
chunkMapFrame.Size = UDim2.fromOffset(105, 105)
chunkMapFrame.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
chunkMapFrame.BackgroundTransparency = 0.25
chunkMapFrame.BorderSizePixel = 0
chunkMapFrame.Visible = false
chunkMapFrame.ZIndex = 6
chunkMapFrame.Parent = centerPanel

local chunkMapStroke = Instance.new("UIStroke")
chunkMapStroke.Color = Color3.fromRGB(0, 17, 255)
chunkMapStroke.Thickness = 1
chunkMapStroke.Parent = chunkMapFrame

type ChunkCell = {
	frame: Frame,
	distNorm: number,
	jitter: number,
	angle: number,
}
local chunkCells: { ChunkCell } = {}
for gz = -GRID_RADIUS, GRID_RADIUS do
	for gx = -GRID_RADIUS, GRID_RADIUS do
		local cell = Instance.new("Frame")
		cell.BorderSizePixel = 0
		cell.BackgroundColor3 = CHUNK_COLORS[1]
		cell.BackgroundTransparency = 1
		cell.Size = UDim2.fromScale(1 / GRID_DIAMETER, 1 / GRID_DIAMETER)
		cell.Position = UDim2.fromScale((gx + GRID_RADIUS) / GRID_DIAMETER, (gz + GRID_RADIUS) / GRID_DIAMETER)
		cell.ZIndex = 7
		cell.Parent = chunkMapFrame

		local chebyshev = math.max(math.abs(gx), math.abs(gz)) / GRID_RADIUS
		local hash = ((math.abs(gx * 73856093 + gz * 19349663) % 97) / 97) - 0.5
		table.insert(chunkCells, {
			frame = cell,
			distNorm = chebyshev,
			jitter = hash,
			angle = math.atan2(gz, gx),
		})
	end
end

-- Stage subtitle & LoadingDotsWidget ({"O o o", "o O o", "o o O", "o O o"})
local subtitleLabel = Instance.new("TextLabel")
subtitleLabel.Name = "Subtitle"
subtitleLabel.AnchorPoint = Vector2.new(0.5, 0)
subtitleLabel.Position = UDim2.new(0.5, 0, 0, 174)
subtitleLabel.Size = UDim2.new(1, -24, 0, 22)
subtitleLabel.BackgroundTransparency = 1
subtitleLabel.Font = FONT
subtitleLabel.Text = ""
subtitleLabel.TextColor3 = Color3.fromRGB(190, 190, 190)
subtitleLabel.TextStrokeColor3 = Color3.fromRGB(16, 16, 16)
subtitleLabel.TextStrokeTransparency = 0
subtitleLabel.TextSize = 15
subtitleLabel.Visible = false
subtitleLabel.ZIndex = 6
subtitleLabel.Parent = centerPanel

local dotsLabel = Instance.new("TextLabel")
dotsLabel.Name = "LoadingDots"
dotsLabel.AnchorPoint = Vector2.new(0.5, 0)
dotsLabel.Position = UDim2.new(0.5, 0, 0, 198)
dotsLabel.Size = UDim2.new(1, -24, 0, 22)
dotsLabel.BackgroundTransparency = 1
dotsLabel.Font = FONT
dotsLabel.Text = "O o o"
dotsLabel.TextColor3 = LoadingState.DOTS_GRAY_COLOR
dotsLabel.TextSize = 16
dotsLabel.ZIndex = 6
dotsLabel.Parent = centerPanel

-- Progress bar for "progress" / optional percentage display
local stageBarTrack = Instance.new("Frame")
stageBarTrack.Name = "StageBarTrack"
stageBarTrack.AnchorPoint = Vector2.new(0.5, 0)
stageBarTrack.Position = UDim2.new(0.5, 0, 0, 224)
stageBarTrack.Size = UDim2.fromOffset(240, 6)
stageBarTrack.BorderSizePixel = 0
stageBarTrack.BackgroundColor3 = Color3.fromRGB(48, 48, 48)
stageBarTrack.Visible = false
stageBarTrack.ZIndex = 6
stageBarTrack.Parent = centerPanel

local stageBarFill = Instance.new("Frame")
stageBarFill.Name = "StageBarFill"
stageBarFill.BorderSizePixel = 0
stageBarFill.Size = UDim2.fromScale(0, 1)
stageBarFill.BackgroundColor3 = Color3.fromRGB(128, 255, 128)
stageBarFill.ZIndex = 7
stageBarFill.Parent = stageBarTrack

-- CylorStudio Boot Splash (LoadingOverlay.java layout)
local splashGroup = Instance.new("CanvasGroup")
splashGroup.Name = "CylorSplash"
splashGroup.Size = UDim2.fromScale(1, 1)
splashGroup.BorderSizePixel = 0
splashGroup.BackgroundColor3 = LoadingState.SPLASH_BG_COLOR
splashGroup.BackgroundTransparency = 0
splashGroup.GroupTransparency = 0
splashGroup.Visible = false
splashGroup.ZIndex = 20
splashGroup.Parent = screenGui

local splashLogoImg = Instance.new("ImageLabel")
splashLogoImg.Name = "LogoImage"
splashLogoImg.AnchorPoint = Vector2.new(0.5, 0.5)
splashLogoImg.Position = UDim2.fromScale(0.5, 0.48)
splashLogoImg.Size = UDim2.fromOffset(320, 80)
splashLogoImg.BackgroundTransparency = 1
splashLogoImg.ResampleMode = Enum.ResamplerMode.Pixelated
splashLogoImg.ScaleType = Enum.ScaleType.Fit
splashLogoImg.ZIndex = 21
splashLogoImg.Parent = splashGroup

local splashLogoFallback = Instance.new("TextLabel")
splashLogoFallback.Name = "LogoFallback"
splashLogoFallback.AnchorPoint = Vector2.new(0.5, 0.5)
splashLogoFallback.Position = UDim2.fromScale(0.5, 0.48)
splashLogoFallback.Size = UDim2.fromOffset(320, 64)
splashLogoFallback.BackgroundTransparency = 1
splashLogoFallback.Font = Enum.Font.GothamBlack
splashLogoFallback.Text = "CylorStudio"
splashLogoFallback.TextColor3 = Color3.fromRGB(255, 255, 255)
splashLogoFallback.TextScaled = true
splashLogoFallback.Visible = false
splashLogoFallback.ZIndex = 21
splashLogoFallback.Parent = splashGroup

local splashBarOuter = Instance.new("Frame")
splashBarOuter.Name = "ProgressBorder"
splashBarOuter.AnchorPoint = Vector2.new(0.5, 0.5)
splashBarOuter.Position = UDim2.fromScale(0.5, 0.8325)
splashBarOuter.Size = UDim2.fromOffset(320, 10)
splashBarOuter.BackgroundColor3 = LoadingState.SPLASH_BG_COLOR
splashBarOuter.BorderSizePixel = 0
splashBarOuter.ZIndex = 21
splashBarOuter.Parent = splashGroup

local splashBarStroke = Instance.new("UIStroke")
splashBarStroke.Color = Color3.fromRGB(255, 255, 255)
splashBarStroke.Thickness = 1.5
splashBarStroke.Parent = splashBarOuter

local splashBarPad = Instance.new("Frame")
splashBarPad.Name = "ProgressPad"
splashBarPad.AnchorPoint = Vector2.new(0.5, 0.5)
splashBarPad.Position = UDim2.fromScale(0.5, 0.5)
splashBarPad.Size = UDim2.new(1, -4, 1, -4)
splashBarPad.BackgroundTransparency = 1
splashBarPad.BorderSizePixel = 0
splashBarPad.ZIndex = 22
splashBarPad.Parent = splashBarOuter

local splashBarFill = Instance.new("Frame")
splashBarFill.Name = "ProgressFill"
splashBarFill.Size = UDim2.fromScale(0, 1)
splashBarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
splashBarFill.BorderSizePixel = 0
splashBarFill.ZIndex = 23
splashBarFill.Parent = splashBarPad

-- Internal animation state
local displayedProgress = 0
local currentScale = 1
local splashFadeStart: number? = nil
local splashFadeActive = false
local backdropFadeStart: number? = nil
local backdropFadeActive = false
local wasBackdropVisible = false
local terrainWaitStart: number? = nil
local terrainReadyStart: number? = nil
local dirtInitialized = false
local endPortalInitialized = false
local portalSheetFrames = 32
local portalSheetCols = 8
local portalFrameSize = 16
local portalInitialized = false
local portalHasSheet = false

local function ensureSplashLogoTexture(): ()
	local content = McTexturePack.getEnvContent("cylor_studio")
	if content then
		splashLogoImg.ImageContent = content
		splashLogoImg.Visible = true
		splashLogoFallback.Visible = false
	else
		splashLogoImg.Visible = false
		splashLogoFallback.Visible = true
	end
end

local function ensureDirtBackdropTexture(): ()
	if dirtInitialized then
		return
	end
	dirtInitialized = true
	local dirtFace = TexPackBlocks.FACES[DIRT_BLOCK_ID]
	local texIdx = if dirtFace then dirtFace[1] else DIRT_BLOCK_ID
	local content = McTexturePack.getBlockTextureContent(texIdx)
	if content then
		dirtBackdrop.ImageContent = content
		dirtBackdrop.ImageTransparency = 0
	else
		dirtBackdrop.ImageTransparency = 1
	end
end

local function ensureEndPortalTextures(): ()
	if endPortalInitialized then
		return
	end
	endPortalInitialized = true
	local c1 = McTexturePack.getEnvContent("end_portal_layer1")
	if c1 then
		endPortalLayer1.ImageContent = c1
	end
	local c2 = McTexturePack.getEnvContent("end_portal_layer2")
	if c2 then
		endPortalLayer2.ImageContent = c2
	end
end

local function updateLayout(vw: number, vh: number, topSafe: number): ()
	local safeW = math.max(320, vw)
	local safeH = math.max(200, vh)
	local scale = ResponsiveUI.fitScale(safeW, safeH, topSafe, 440, 260, 0.55, 2.2, 24, 24)
	currentScale = scale
	local barW = math.clamp(math.floor(math.min(safeW * 0.75, safeH) * 0.9), 180, math.max(180, math.floor(safeW * 0.86)))
	local barH = math.max(10, math.round(10 * math.clamp(scale, 1, 1.8)))
	local logoW = math.clamp(math.floor(math.min(safeW * 0.75, safeH * 1.45) * 0.65), 200, math.max(200, math.floor(safeW * 0.82)))
	local logoH = math.max(50, math.floor(logoW / 4))

	splashLogoImg.Size = UDim2.fromOffset(logoW, logoH)
	splashLogoFallback.Size = UDim2.fromOffset(logoW, math.floor(logoH * 0.75))
	splashBarOuter.Size = UDim2.fromOffset(barW, barH)
	splashBarStroke.Thickness = math.max(1, math.round(scale * 0.85))

	local panelW = math.max(190, math.min(safeW - 24, math.round(420 * scale)))
	local maxMapPx = math.max(75, math.floor(safeH * 0.42))
	local mapPx = math.clamp(math.round(105 * scale), 75, maxMapPx)
	centerPanel.Size = UDim2.fromOffset(panelW, math.round(235 * scale))
	titleLabel.TextSize = math.clamp(math.round(22 * scale), 15, 34)
	percentLabel.TextSize = math.clamp(math.round(18 * scale), 13, 28)
	subtitleLabel.TextSize = math.clamp(math.round(14 * scale), 11, 22)
	dotsLabel.TextSize = math.clamp(math.round(16 * scale), 12, 24)
	chunkMapFrame.Size = UDim2.fromOffset(mapPx, mapPx)
	stageBarTrack.Size = UDim2.fromOffset(math.clamp(math.round(240 * scale), 150, math.max(150, panelW - 32)), math.max(5, math.round(6 * scale)))

	local y = 0
	titleLabel.Position = UDim2.fromOffset(math.floor(panelW * 0.5), y)
	titleLabel.Size = UDim2.fromOffset(panelW - 16, math.round(30 * scale))
	y += math.round(32 * scale)
	percentLabel.Position = UDim2.fromOffset(math.floor(panelW * 0.5), y)
	percentLabel.Size = UDim2.fromOffset(panelW - 16, math.round(22 * scale))
	chunkMapFrame.Position = UDim2.fromOffset(math.floor(panelW * 0.5), y + math.round(26 * scale))
end

local function updateChunkGrid(progress: number, elapsed: number): ()
	local shimmer = if progress >= 0.98 then 0 else 0.08 * (1 - progress * 0.45)
	for _, cell in ipairs(chunkCells) do
		local wave = math.sin(elapsed * 7.5 + cell.angle * 2.0 + cell.jitter * 6.0) * shimmer
		local localStage = math.clamp((progress * 1.38) - (cell.distNorm * 0.56) + (cell.jitter * 0.09) + wave, 0, 1)
		if localStage <= 0.015 then
			cell.frame.BackgroundTransparency = if cell.distNorm < 0.18 then 0 else 1
			cell.frame.BackgroundColor3 = CHUNK_COLORS[1]
		else
			local idx = math.clamp(1 + math.floor(localStage * (NUM_CHUNK_COLORS - 1) + 0.5), 1, NUM_CHUNK_COLORS)
			cell.frame.BackgroundTransparency = 0
			cell.frame.BackgroundColor3 = CHUNK_COLORS[idx]
		end
	end
end

local function hasSpawnChunksNearCharacter(): boolean
	if player:GetAttribute("GameMode") ~= "Playing" then
		return false
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not (hrp and hrp:IsA("BasePart")) then
		return false
	end
	local worldFolder = workspace:FindFirstChild("World")
	if not worldFolder then
		return false
	end
	local bx, _, bz = McConstants.studToBlock(hrp.Position.X, hrp.Position.Y, hrp.Position.Z)
	local cx = math.floor(bx / McConstants.CHUNK_SIZE)
	local cz = math.floor(bz / McConstants.CHUNK_SIZE)
	for dz = -1, 1 do
		for dx = -1, 1 do
			local chunkFolder = worldFolder:FindFirstChild(string.format("Chunk_%d,%d", cx + dx, cz + dz))
			if chunkFolder and #chunkFolder:GetChildren() > 0 then
				return true
			end
		end
	end
	return false
end

local function applyBackdropStyle(entry: LoadingState.LoadingEntry, now: number): ()
	if entry.reason == "NETHER_PORTAL" then
		dirtBackdrop.Visible = false
		dirtVignette.Visible = false
		endPortalLayer1.Visible = false
		endPortalLayer2.Visible = false
		if not portalInitialized then
			portalInitialized = true
			local sheet, frameSz, cols, frames = McTexturePack.getNetherPortalSheet()
			if sheet and frameSz > 0 and cols > 0 and frames > 0 then
				portalImage.ImageContent = sheet
				portalFrameSize = frameSz
				portalSheetCols = cols
				portalSheetFrames = frames
				portalHasSheet = true
			end
		end
		backdropFrame.BackgroundColor3 = Color3.fromRGB(36, 10, 56)
		backdropFrame.BackgroundTransparency = 0
		if portalHasSheet then
			local frameIdx = math.floor(now * 20) % portalSheetFrames
			portalImage.ImageRectSize = Vector2.new(portalFrameSize, portalFrameSize)
			portalImage.ImageRectOffset = Vector2.new(
				(frameIdx % portalSheetCols) * portalFrameSize,
				math.floor(frameIdx / portalSheetCols) * portalFrameSize
			)
			portalImage.Visible = true
		else
			portalImage.Visible = false
		end
	elseif entry.reason == "END_PORTAL" then
		dirtBackdrop.Visible = false
		dirtVignette.Visible = false
		portalImage.Visible = false
		ensureEndPortalTextures()
		backdropFrame.BackgroundColor3 = Color3.fromRGB(5, 6, 13)
		backdropFrame.BackgroundTransparency = 0
		local o1x = math.floor((now * 16) % 192)
		local o1y = math.floor((now * 24) % 192)
		local o2x = math.floor((now * 28) % 192)
		local o2y = math.floor((now * 12) % 192)
		endPortalLayer1.Position = UDim2.fromOffset(-o1x, -o1y)
		endPortalLayer2.Position = UDim2.fromOffset(-o2x, -o2y)
		endPortalLayer1.Visible = endPortalLayer1.ImageContent ~= nil
		endPortalLayer2.Visible = endPortalLayer2.ImageContent ~= nil
	else
		ensureDirtBackdropTexture()
		dirtBackdrop.Visible = true
		dirtVignette.Visible = true
		portalImage.Visible = false
		endPortalLayer1.Visible = false
		endPortalLayer2.Visible = false
		backdropFrame.BackgroundColor3 = Color3.fromRGB(24, 17, 12)
		backdropFrame.BackgroundTransparency = 0
	end
end

local function setBlurEnabled(enabled: boolean): ()
	if blurEffect then
		blurEffect.Enabled = enabled
		blurEffect.Size = if enabled then 14 else 0
	end
end

local function syncVisuals(dt: number): ()
	local now = os.clock()
	LoadingState.step(now)
	local active = LoadingState.getActive()

	-- ReceivingLevelScreen client terrain readiness gate (LevelLoadingScreen -> ReceivingLevelScreen)
	if active and active.id == "world_load" and active.mode == "terrain" then
		local tStart = terrainWaitStart or now
		terrainWaitStart = tStart
		if hasSpawnChunksNearCharacter() then
			terrainReadyStart = terrainReadyStart or now
		else
			terrainReadyStart = nil
		end
		local settled = terrainReadyStart ~= nil and (now - (terrainReadyStart :: number)) >= TERRAIN_SETTLE_SEC
		local timedOut = (now - tStart) >= TERRAIN_FALLBACK_SEC
		if settled or timedOut then
			LoadingState.finish("world_load")
			LoadingState.step(now)
			active = LoadingState.getActive()
		end
	else
		terrainWaitStart = nil
		terrainReadyStart = nil
	end

	-- Handle splash fade-out tail cleanly over already-active screen (LoadingOverlay.java)
	if splashFadeActive and splashFadeStart then
		displayedProgress = LoadingState.stepSmoothedProgress(displayedProgress, 1, dt)
		splashBarFill.Size = UDim2.fromScale(displayedProgress, 1)
		local elapsedFade = now - splashFadeStart
		local alpha = math.clamp(elapsedFade / LoadingState.SPLASH_FADE_OUT_SEC, 0, 1)
		splashGroup.GroupTransparency = alpha
		splashGroup.Visible = alpha < 1
		if alpha >= 1 then
			splashFadeActive = false
			splashFadeStart = nil
			splashGroup.Visible = false
		end
	end

	-- Smooth non-blocking curtain fade-out after opaque world loading finishes
	if backdropFadeActive and backdropFadeStart and (not active or active.mode == "splash") then
		local alpha = math.clamp((now - backdropFadeStart) / BACKDROP_FADE_OUT_SEC, 0, 1)
		backdropGroup.GroupTransparency = alpha
		backdropGroup.Visible = alpha < 1
		if alpha >= 1 then
			backdropFadeActive = false
			backdropFadeStart = nil
			backdropGroup.Visible = false
			backdropGroup.GroupTransparency = 0
		end
	end

	if not active then
		modalBlocker.Visible = false
		modalBlocker.Modal = false
		if wasBackdropVisible then
			wasBackdropVisible = false
			backdropFadeActive = true
			backdropFadeStart = now
			backdropGroup.Visible = true
			backdropGroup.GroupTransparency = 0
		elseif not backdropFadeActive then
			backdropGroup.Visible = false
			backdropGroup.GroupTransparency = 0
		end
		if not splashFadeActive then
			splashGroup.Visible = false
			displayedProgress = 0
		end
		setBlurEnabled(false)
		return
	end

	modalBlocker.Visible = active.blocking
	modalBlocker.Modal = active.blocking

	if active.mode == "splash" then
		ensureSplashLogoTexture()
		wasBackdropVisible = false
		backdropFadeActive = false
		backdropFadeStart = nil
		backdropGroup.Visible = false
		setBlurEnabled(false)
		splashFadeActive = false
		splashFadeStart = nil
		splashGroup.Visible = true
		local fadeIn = math.clamp((now - active.startedAt) / LoadingState.SPLASH_FADE_IN_SEC, 0, 1)
		splashGroup.GroupTransparency = 1 - fadeIn
		local target = active.progress or 0
		displayedProgress = LoadingState.stepSmoothedProgress(displayedProgress, target, dt)
		splashBarFill.Size = UDim2.fromScale(displayedProgress, 1)
		return
	end

	-- Non-splash loading modes (opaque dirt / portal / LevelLoadingScreen / ReceivingLevelScreen)
	if not splashFadeActive then
		splashGroup.Visible = false
	end
	wasBackdropVisible = true
	backdropFadeActive = false
	backdropFadeStart = nil
	backdropGroup.GroupTransparency = 0
	backdropGroup.Visible = true
	centerPanel.Visible = true
	setBlurEnabled(false)
	applyBackdropStyle(active, now)

	local scale = currentScale
	local panelW = centerPanel.Size.X.Offset
	local isChunks = active.mode == "chunks"
	local hasPct = active.percentage ~= nil or active.progress ~= nil
	local showPct = active.mode ~= "terrain" and hasPct
	local targetProg = if active.progress ~= nil
		then active.progress
		elseif active.percentage ~= nil then active.percentage / 100
		else 0
	displayedProgress = LoadingState.stepSmoothedProgress(displayedProgress, targetProg, dt)

	titleLabel.Text = active.title
	percentLabel.Visible = showPct
	if showPct then
		local pct = if active.percentage ~= nil then active.percentage else math.round(displayedProgress * 100)
		percentLabel.Text = string.format("%d%%", math.clamp(pct, 0, 100))
	end

	chunkMapFrame.Visible = isChunks
	if isChunks then
		updateChunkGrid(displayedProgress, math.max(0, now - active.startedAt))
	end

	local cursorY = math.round(32 * scale)
	if showPct then
		cursorY += math.round(24 * scale)
	end
	if isChunks then
		chunkMapFrame.Position = UDim2.fromOffset(math.floor(panelW * 0.5), cursorY + math.round(6 * scale))
		cursorY += chunkMapFrame.Size.Y.Offset + math.round(14 * scale)
	end

	local hasSub = active.subtitle ~= ""
	subtitleLabel.Visible = hasSub
	if hasSub then
		subtitleLabel.Text = active.subtitle
		subtitleLabel.Position = UDim2.fromOffset(math.floor(panelW * 0.5), cursorY)
		subtitleLabel.Size = UDim2.fromOffset(panelW - 16, math.round(20 * scale))
		cursorY += math.round(22 * scale)
	end

	dotsLabel.Text = ResponsiveUI.getLoadingDotsText(now - active.startedAt)
	dotsLabel.Position = UDim2.fromOffset(math.floor(panelW * 0.5), cursorY)
	dotsLabel.Size = UDim2.fromOffset(panelW - 16, math.round(22 * scale))
	cursorY += math.round(24 * scale)

	local showBar = active.mode == "progress" or (showPct and not isChunks)
	stageBarTrack.Visible = showBar
	if showBar then
		stageBarTrack.Position = UDim2.fromOffset(math.floor(panelW * 0.5), cursorY)
		stageBarFill.Size = UDim2.fromScale(displayedProgress, 1)
		cursorY += stageBarTrack.Size.Y.Offset + math.round(6 * scale)
	end
	centerPanel.Size = UDim2.fromOffset(panelW, math.max(40, cursorY))
end

ResponsiveUI.watchViewport(function(vw, vh, topSafe)
	updateLayout(vw, vh, topSafe)
end)

-- Clean TeleportGui template (keeps dark dirt loading screen seamlessly visible across Roblox sub-server teleports)
local teleportGuiTemplate = Instance.new("ScreenGui")
teleportGuiTemplate.Name = "MinecraftTeleportOverlay"
teleportGuiTemplate.ResetOnSpawn = false
teleportGuiTemplate.IgnoreGuiInset = true
teleportGuiTemplate.DisplayOrder = 105
do
	local bg = Instance.new("ImageLabel")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BorderSizePixel = 0
	bg.BackgroundColor3 = Color3.fromRGB(24, 17, 12)
	bg.ImageColor3 = Color3.fromRGB(74, 74, 74)
	bg.ResampleMode = Enum.ResamplerMode.Pixelated
	bg.ScaleType = Enum.ScaleType.Tile
	bg.TileSize = UDim2.fromOffset(64, 64)
	local dirtFace = TexPackBlocks.FACES[DIRT_BLOCK_ID]
	local dirtImg = McTexturePack.getBlockTextureContent(if dirtFace then dirtFace[1] else DIRT_BLOCK_ID)
	if dirtImg then
		bg.ImageContent = dirtImg
	end
	bg.Parent = teleportGuiTemplate

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(420, 90)
	panel.BackgroundTransparency = 1
	panel.Parent = bg

	local tpTitle = Instance.new("TextLabel")
	tpTitle.Size = UDim2.new(1, 0, 0, 32)
	tpTitle.Position = UDim2.fromOffset(0, 12)
	tpTitle.BackgroundTransparency = 1
	tpTitle.Font = FONT
	tpTitle.Text = "Menghubungkan ke Private Sub-Server..."
	tpTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	tpTitle.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	tpTitle.TextStrokeTransparency = 0
	tpTitle.TextSize = 20
	tpTitle.Parent = panel

	local tpSub = Instance.new("TextLabel")
	tpSub.Size = UDim2.new(1, 0, 0, 24)
	tpSub.Position = UDim2.fromOffset(0, 48)
	tpSub.BackgroundTransparency = 1
	tpSub.Font = FONT
	tpSub.Text = "Memuat data world & sub-server..."
	tpSub.TextColor3 = Color3.fromRGB(185, 185, 185)
	tpSub.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	tpSub.TextStrokeTransparency = 0
	tpSub.TextSize = 15
	tpSub.Parent = panel
end
teleportGuiTemplate.Parent = ReplicatedStorage
pcall(function()
	TeleportService:SetTeleportGui(teleportGuiTemplate)
end)

-- Remove any lingering cloned TeleportGui after server arrival once MinecraftLoadingUI takes over
local arrivingTeleportGui = TeleportService:GetArrivingTeleportGui()
if arrivingTeleportGui then
	arrivingTeleportGui:Destroy()
end

-- Check if arrived directly via sub-server teleport so loading screen stays continuous without flashing Menu
local okTpData, localTpData = pcall(function()
	return TeleportService:GetLocalPlayerTeleportData()
end)
local arrivedJoiningWorld = okTpData and type(localTpData) == "table" and localTpData.kind == "JoinWorld"
if arrivedJoiningWorld then
	LoadingState.begin("world_load", {
		mode = "chunks",
		title = "Terhubung ke Private Sub-Server...",
		subtitle = tostring(localTpData.worldName or "Memuat data world..."),
		percentage = 16,
		minDuration = 0.75,
		timeout = 30,
	})
end

-- Boot Splash sequence (LoadingOverlay.java)
ensureSplashLogoTexture()
LoadingState.begin("boot", {
	mode = "splash",
	title = "CylorStudio",
	progress = 0.12,
	minDuration = if arrivedJoiningWorld then 0.25 else 0.75,
	timeout = 3.5,
})

task.spawn(function()
	local t0 = os.clock()
	McTexturePack.getEnvContent("cylor_studio")
	McTexturePack.getNetherPortalSheet()
	local dirtFace = TexPackBlocks.FACES[DIRT_BLOCK_ID]
	McTexturePack.getBlockTextureContent(if dirtFace then dirtFace[1] else DIRT_BLOCK_ID)
	ensureDirtBackdropTexture()
	LoadingState.update("boot", { progress = 0.45 })
	ReplicatedStorage:WaitForChild("Remotes", 2.0)
	LoadingState.update("boot", { progress = 0.72 })

	while not arrivedJoiningWorld and not LoadingState.hasFinished("boot_snapshot") and (os.clock() - t0) < BOOT_MAX_WAIT_SEC do
		task.wait(0.05)
	end
	LoadingState.update("boot", { progress = 1.0 })

	-- Hold briefly until smoothed bar finishes filling (LoadingOverlay behavior)
	local barDeadline = os.clock() + (if arrivedJoiningWorld then 0.25 else 0.85)
	while displayedProgress < SPLASH_HOLD_MIN_PROGRESS and os.clock() < barDeadline do
		task.wait(0.03)
	end

	-- Transition into non-blocking fade-out (skipped immediately if joining world directly)
	splashFadeStart = os.clock()
	splashFadeActive = not arrivedJoiningWorld
	splashGroup.Visible = not arrivedJoiningWorld
	LoadingState.finish("boot", true)
end)

RunService.RenderStepped:Connect(syncVisuals)
