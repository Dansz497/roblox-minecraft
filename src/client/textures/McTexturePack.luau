--!strict
-- Runtime decoder and cache for authentic Minecraft 1.21.1 textures (Blocks, Items, GUI, Widgets, Sky, Mobs).
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local McConstants = require(Shared.config.McConstants)
local BlockData = require(Shared.data.BlockData)
local BlockShapeUtil = require(Shared.data.BlockShapeUtil)
local ChestLid = require(Shared.data.ChestLid)
local InventoryTypes = require(Shared.types.InventoryTypes)
local TexPackBlocks = require(Shared.data.generated.TexPackBlocks)
local TexPackBlockShapes = require(Shared.data.generated.TexPackBlockShapes)
local TexPackItems = require(Shared.data.generated.TexPackItems)
local TexPackGuiAndMobs = require(Shared.data.generated.TexPackGuiAndMobs)
local TexPackExtraMeta = require(Shared.data.generated.TexPackExtraMeta)
local TexturePackData = require(Shared.data.TexturePackData)
local TexPackRecipeBook = require(script.Parent.TexPackRecipeBook)
local ChestLidRenderer = require(script.Parent.ChestLidRenderer)

export type RigParts = {
	Head: BasePart?,
	Torso: BasePart?,
	LeftArm: BasePart?,
	RightArm: BasePart?,
	LeftLeg: BasePart?,
	RightLeg: BasePart?,
}

export type EndPortalAnim = {
	part: BasePart,
	l1: ImageLabel,
	l2: ImageLabel,
	b1: ImageLabel,
	b2: ImageLabel,
}

export type NetherPortalAnim = {
	part: BasePart,
	a: ImageLabel,
	b: ImageLabel,
}

export type WindChargeRig = {
	anchor: BasePart,
	model: Model,
	core: BasePart,
	mid: BasePart,
	outer: BasePart,
	spin: number,
}

local McTexturePack = {}

local FACES_6: { { id: Enum.NormalId, key: string, uAxis: string, vAxis: string } } = {
	{ id = Enum.NormalId.Top, key = "Top", uAxis = "X", vAxis = "Z" },
	{ id = Enum.NormalId.Bottom, key = "Bottom", uAxis = "X", vAxis = "Z" },
	{ id = Enum.NormalId.Front, key = "Front", uAxis = "X", vAxis = "Y" },
	{ id = Enum.NormalId.Back, key = "Back", uAxis = "X", vAxis = "Y" },
	{ id = Enum.NormalId.Left, key = "Left", uAxis = "Z", vAxis = "Y" },
	{ id = Enum.NormalId.Right, key = "Right", uAxis = "Z", vAxis = "Y" },
}

local rawBlockBuf: buffer? = nil
local rawItemAtlasBufs: { [number]: buffer } = {}
local blockTexCache: { [number]: Content } = {}
local croppedBlockTexCache: { [string]: Content } = {}

type DropShapeRig = {
	lastCF: CFrame,
	parts: { { sub: BasePart, rel: CFrame } },
}
local dropShapeRigs: { [BasePart]: DropShapeRig } = {}
local drop2dCache: { [number]: Content } = {}
local patchTexCache: { [string]: Content } = {}
local widgetTexCache: { [string]: Content } = {}
local envTexCache: { [string]: Content } = {}
local envTiledCache: { [string]: Content } = {}
local retainedEditables: { EditableImage } = {}
local netherPortalSheet: { content: Content, frameSize: number, cols: number, frameCount: number }? = nil
local itemAtlasContents: { [number]: Content } = {}
local extraAtlasBufs: { [string]: buffer } = {}
local extraRectCache: { [string]: Content } = {}
local guiAtlasContent: Content? = nil
local recipeAtlasContent: Content? = nil
local sharedScratch64 = buffer.create(64 * 64 * 4)
local editableApiChecked = false
local editableApiAllowed = false

local function destroyEditableSafe(img: EditableImage?)
	if img then
		pcall(function()
			img:Destroy()
		end)
	end
end

local function probeEditableApi(): boolean
	if editableApiChecked then
		return editableApiAllowed
	end
	editableApiChecked = true
	local probeImg: EditableImage? = nil
	local ok, err = pcall(function()
		local img = AssetService:CreateEditableImage({ Size = Vector2.new(1, 1) })
		probeImg = img
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(1, 1), buffer.create(4))
	end)
	destroyEditableSafe(probeImg)
	editableApiAllowed = ok
	if not ok then
		warn(string.format(
			"[McTexturePack] EditableImage API blocked (%s). Enable Security -> Allow Mesh / Image APIs in Experience Settings.",
			tostring(err)
		))
	end
	return editableApiAllowed
end

function McTexturePack.isAvailable(): boolean
	return probeEditableApi()
end

local function axisVal(sz: Vector3, axis: string): number
	if axis == "X" then
		return math.max(sz.X, 0.05)
	elseif axis == "Y" then
		return math.max(sz.Y, 0.05)
	end
	return math.max(sz.Z, 0.05)
end

local function decodeZstdChunks(chunks: { string }): buffer?
	local ok, res = pcall(function()
		local raw = table.concat(chunks)
		local compressed = EncodingService:Base64Decode(buffer.fromstring(raw))
		return EncodingService:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)
	end)
	return if ok then res else nil
end

local function decodeZstdB64(b64: string): buffer?
	local ok, res = pcall(function()
		local compressed = EncodingService:Base64Decode(buffer.fromstring(b64))
		return EncodingService:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)
	end)
	return if ok then res else nil
end

local function createEditableContent(w: number, h: number, rgba: buffer): Content?
	if not probeEditableApi() then
		return nil
	end
	local createdImg: EditableImage? = nil
	local ok, result = pcall(function()
		local img = AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
		createdImg = img
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), rgba)
		return Content.fromObject(img)
	end)
	if ok then
		if createdImg then
			table.insert(retainedEditables, createdImg)
		end
		return result :: Content
	end
	destroyEditableSafe(createdImg)
	if string.find(tostring(result), "not accessible", 1, true) then
		editableApiAllowed = false
	end
	return nil
end

-- Upscale an integer-multiple nearest-neighbor RGBA region from src into crisp pixels.
local function upscaleRectToContent(
	src: buffer,
	srcStrideW: number,
	rx: number,
	ry: number,
	rw: number,
	rh: number,
	scale: number
): Content?
	local dstW = rw * scale
	local dstH = rh * scale
	local dst = if dstW == 64 and dstH == 64 then sharedScratch64 else buffer.create(dstW * dstH * 4)
	for sy = 0, rh - 1 do
		local srcRow = (ry + sy) * srcStrideW + rx
		for sx = 0, rw - 1 do
			local px = buffer.readu32(src, (srcRow + sx) * 4)
			local baseX = sx * scale
			local baseY = sy * scale
			for dy = 0, scale - 1 do
				local dstRow = (baseY + dy) * dstW + baseX
				for dx = 0, scale - 1 do
					buffer.writeu32(dst, (dstRow + dx) * 4, px)
				end
			end
		end
	end
	return createEditableContent(dstW, dstH, dst)
end

local function getRawBlockBuffer(): buffer?
	if not rawBlockBuf then
		rawBlockBuf = decodeZstdChunks(TexPackBlocks.DATA_CHUNKS)
	end
	return rawBlockBuf
end

local function getRawItemBuffer(atlasIdx: number): buffer?
	local cached = rawItemAtlasBufs[atlasIdx]
	if cached then
		return cached
	end
	local entry = TexPackItems.ATLASES[atlasIdx]
	if not entry then
		return nil
	end
	local buf = decodeZstdChunks(entry.chunks)
	if buf then
		rawItemAtlasBufs[atlasIdx] = buf
	end
	return buf
end

local function getItemAtlas(atlasIdx: number): Content?
	local cached = itemAtlasContents[atlasIdx]
	if cached then
		return cached
	end
	local entry = TexPackItems.ATLASES[atlasIdx]
	if not entry then
		return nil
	end
	local buf = getRawItemBuffer(atlasIdx)
	if buf then
		local content = createEditableContent(entry.w, entry.h, buf)
		if content then
			itemAtlasContents[atlasIdx] = content
		end
		return content
	end
	return nil
end

local function getGuiAtlas(): Content?
	if not guiAtlasContent then
		local buf = decodeZstdChunks(TexPackGuiAndMobs.GUI_CHUNKS)
		if buf then
			guiAtlasContent = createEditableContent(TexPackGuiAndMobs.GUI_W, TexPackGuiAndMobs.GUI_H, buf)
		end
	end
	return guiAtlasContent
end

local function getRecipeAtlas(): Content?
	if not recipeAtlasContent then
		local buf = decodeZstdB64(TexPackRecipeBook.B64)
		if buf then
			recipeAtlasContent = createEditableContent(TexPackRecipeBook.W, TexPackRecipeBook.H, buf)
		end
	end
	return recipeAtlasContent
end

function McTexturePack.getBlockTextureContent(texIdx: number): Content?
	if texIdx <= 0 or texIdx > TexPackBlocks.TEX_COUNT then
		return nil
	end
	local cached = blockTexCache[texIdx]
	if cached then
		return cached
	end
	local buf = getRawBlockBuffer()
	if not buf then
		return nil
	end
	local content = upscaleRectToContent(buf, 16, 0, (texIdx - 1) * 16, 16, 16, 4)
	if content then
		blockTexCache[texIdx] = content
	end
	return content
end

local function getCroppedBlockContent(
	texIdx: number,
	u0: number,
	v0: number,
	u1: number,
	v1: number,
	rotDeg: number
): Content?
	if u0 == 0 and v0 == 0 and u1 == 16 and v1 == 16 and rotDeg == 0 then
		return McTexturePack.getBlockTextureContent(texIdx)
	end
	local cacheKey = string.format("%d_%.2f_%.2f_%.2f_%.2f_%d", texIdx, u0, v0, u1, v1, rotDeg)
	local cached = croppedBlockTexCache[cacheKey]
	if cached then
		return cached
	end
	if texIdx <= 0 or texIdx > TexPackBlocks.TEX_COUNT then
		return nil
	end
	local buf = getRawBlockBuffer()
	if not buf then
		return nil
	end
	local spanU = math.max(1, math.round(math.abs(u1 - u0)))
	local spanV = math.max(1, math.round(math.abs(v1 - v0)))
	local rot = ((rotDeg % 360) + 360) % 360
	local outW = if rot == 90 or rot == 270 then math.clamp(spanV * 4, 4, 64) else math.clamp(spanU * 4, 4, 64)
	local outH = if rot == 90 or rot == 270 then math.clamp(spanU * 4, 4, 64) else math.clamp(spanV * 4, 4, 64)
	local dst = if outW == 64 and outH == 64 then sharedScratch64 else buffer.create(outW * outH * 4)
	local baseRow = (texIdx - 1) * 16
	for gy = 0, outH - 1 do
		local ny = (gy + 0.5) / outH
		local dstOff = gy * outW
		for gx = 0, outW - 1 do
			local nx = (gx + 0.5) / outW
			local sx, sy
			if rot == 90 then
				sx = ny
				sy = 1 - nx
			elseif rot == 180 then
				sx = 1 - nx
				sy = 1 - ny
			elseif rot == 270 then
				sx = 1 - ny
				sy = nx
			else
				sx = nx
				sy = ny
			end
			local uPx = math.clamp(math.floor(u0 + (u1 - u0) * sx), 0, 15)
			local vPx = math.clamp(math.floor(v0 + (v1 - v0) * sy), 0, 15)
			local px = buffer.readu32(buf, ((baseRow + vPx) * 16 + uPx) * 4)
			buffer.writeu32(dst, (dstOff + gx) * 4, px)
		end
	end
	local created = createEditableContent(outW, outH, dst)
	if created then
		croppedBlockTexCache[cacheKey] = created
	end
	return created
end

function McTexturePack.getEntityPatchContent(patchKey: string): Content?
	local cached = patchTexCache[patchKey]
	if cached then
		return cached
	end
	local info = (TexPackGuiAndMobs.ENTITY_PATCHES :: { [string]: { w: number, h: number, b64: string } })[patchKey]
	if not info then
		return nil
	end
	local buf = decodeZstdB64(info.b64)
	if not buf then
		return nil
	end
	local scale = math.max(1, math.floor(64 / math.max(info.w, info.h)))
	local content = upscaleRectToContent(buf, info.w, 0, 0, info.w, info.h, scale)
	if content then
		patchTexCache[patchKey] = content
	end
	return content
end

local function getDrop2dContent(itemId: number): Content?
	local cached = drop2dCache[itemId]
	if cached then
		return cached
	end
	local rect = TexPackItems.RECTS[itemId]
	if not rect then
		return nil
	end
	local atlasIdx = rect[1]
	local entry = TexPackItems.ATLASES[atlasIdx]
	if not entry then
		return nil
	end
	local raw = getRawItemBuffer(atlasIdx)
	if not raw then
		return nil
	end
	local scale = math.max(1, math.floor(64 / math.max(rect[4], rect[5])))
	local content = upscaleRectToContent(raw, entry.w, rect[2], rect[3], rect[4], rect[5], scale)
	if content then
		drop2dCache[itemId] = content
	end
	return content
end

function McTexturePack.getItem2dContent(itemId: number): Content?
	if not probeEditableApi() then
		return nil
	end
	return getDrop2dContent(itemId)
end

local function getEnvTextureContent(name: string): Content?
	local cached = envTexCache[name]
	if cached then
		return cached
	end
	local info = (TexPackGuiAndMobs.ENV :: { [string]: { w: number, h: number, b64: string } })[name]
	if not info then
		return nil
	end
	local buf = decodeZstdB64(info.b64)
	if not buf then
		return nil
	end
	local created = createEditableContent(info.w, info.h, buf)
	if created then
		envTexCache[name] = created
	end
	return created
end

function McTexturePack.getEnvContent(name: string): Content?
	if not probeEditableApi() then
		return nil
	end
	return getEnvTextureContent(name)
end

-- Build a 2x2 wrap-around sheet from a seamless tileable ENV texture for gapless scrolling.
local function getTiledEnvContent(name: string): (Content?, number)
	local info = (TexPackGuiAndMobs.ENV :: { [string]: { w: number, h: number, b64: string } })[name]
	if not info then
		return nil, 0
	end
	local cached = envTiledCache[name]
	if cached then
		return cached, info.w
	end
	local src = decodeZstdB64(info.b64)
	if not src then
		return nil, 0
	end
	local w, h = info.w, info.h
	local dstW = w * 2
	local rowBytes = w * 4
	local dst = buffer.create(dstW * (h * 2) * 4)
	for y = 0, h - 1 do
		local srcOff = y * rowBytes
		local dstTop = y * dstW * 4
		local dstBot = (y + h) * dstW * 4
		buffer.copy(dst, dstTop, src, srcOff, rowBytes)
		buffer.copy(dst, dstTop + rowBytes, src, srcOff, rowBytes)
		buffer.copy(dst, dstBot, src, srcOff, rowBytes)
		buffer.copy(dst, dstBot + rowBytes, src, srcOff, rowBytes)
	end
	local created = createEditableContent(dstW, h * 2, dst)
	if created then
		envTiledCache[name] = created
	end
	return created, w
end

function McTexturePack.getBeaconBeamContent(): (Content?, number)
	if not probeEditableApi() then
		return nil, 0
	end
	return getTiledEnvContent("beacon_beam")
end

local NETHER_SHEET_COLS = 8

-- Pack all nether_portal vertical frames into one spritesheet EditableImage so animation only updates ImageRectOffset.
function McTexturePack.getNetherPortalSheet(): (Content?, number, number, number)
	if netherPortalSheet then
		local s = netherPortalSheet
		return s.content, s.frameSize, s.cols, s.frameCount
	end
	if not probeEditableApi() then
		return nil, 0, 0, 0
	end
	local info = (TexPackGuiAndMobs.ENV :: { [string]: { w: number, h: number, b64: string } }).nether_portal
	if not info then
		return nil, 0, 0, 0
	end
	local raw = decodeZstdB64(info.b64)
	if not raw then
		return nil, 0, 0, 0
	end
	local frameSz = info.w
	local frameCount = math.max(1, math.floor(info.h / frameSz))
	local cols = NETHER_SHEET_COLS
	local rows = math.ceil(frameCount / cols)
	local sheetW = cols * frameSz
	local sheetH = rows * frameSz
	local sheetBuf = buffer.create(sheetW * sheetH * 4)
	local rowBytes = frameSz * 4
	for f = 0, frameCount - 1 do
		local col = f % cols
		local row = math.floor(f / cols)
		local dstX = col * frameSz
		local dstY = row * frameSz
		for py = 0, frameSz - 1 do
			local srcOff = (f * frameSz + py) * rowBytes
			local dstOff = ((dstY + py) * sheetW + dstX) * 4
			buffer.copy(sheetBuf, dstOff, raw, srcOff, rowBytes)
		end
	end
	local created = createEditableContent(sheetW, sheetH, sheetBuf)
	if not created then
		return nil, 0, 0, 0
	end
	netherPortalSheet = {
		content = created,
		frameSize = frameSz,
		cols = cols,
		frameCount = frameCount,
	}
	return created, frameSz, cols, frameCount
end

local function setFaceTexture(
	part: BasePart,
	faceDef: { id: Enum.NormalId, key: string, uAxis: string, vAxis: string },
	content: Content,
	transparency: number
)
	local texName = "_McTex_" .. faceDef.key
	local existing = part:FindFirstChild(texName)
	local tex: Texture
	if existing and existing:IsA("Texture") then
		tex = existing
	else
		tex = Instance.new("Texture")
		tex.Name = texName
		tex.Face = faceDef.id
		tex.Parent = part
	end
	local sz = part.Size
	tex.ColorMapContent = content
	tex.StudsPerTileU = axisVal(sz, faceDef.uAxis)
	tex.StudsPerTileV = axisVal(sz, faceDef.vAxis)
	tex.OffsetStudsU = 0
	tex.OffsetStudsV = 0
	tex.Transparency = transparency
end

function McTexturePack.clearPartTextures(part: BasePart)
	part:SetAttribute("_McTexApplied", nil)
	for _, ch in part:GetChildren() do
		if
			(ch:IsA("Texture") and string.sub(ch.Name, 1, 7) == "_McTex_")
			or string.sub(ch.Name, 1, 9) == "_McShape_"
			or ch.Name == "_McBedLegL"
			or ch.Name == "_McBedLegR"
		then
			ch:Destroy()
		end
	end
end

function McTexturePack.getBlockColor(blockId: number): Color3?
	local entry = TexPackBlocks.FACES[blockId]
	if entry then
		return Color3.fromRGB(entry[8], entry[9], entry[10])
	end
	return nil
end

local function clearStaleFaceTexture(part: BasePart, key: string)
	local stale = part:FindFirstChild("_McTex_" .. key)
	if stale then
		stale:Destroy()
	end
end

local function createPortalSurfaceGui(
	part: BasePart,
	name: string,
	face: Enum.NormalId,
	lightInfluence: number,
	brightness: number
): SurfaceGui
	local old = part:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = face
	gui.AlwaysOnTop = false
	gui.LightInfluence = lightInfluence
	gui.Brightness = brightness
	gui.ClipsDescendants = true
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 32
	gui.Parent = part
	return gui
end

local function makeEndPortalSurface(part: BasePart, name: string, face: Enum.NormalId, baseC: Content?, l1C: Content?, l2C: Content?, tileSz: number): (ImageLabel?, ImageLabel?)
	local gui = createPortalSurfaceGui(part, name, face, 0, 1.5)

	if baseC then
		local bg = Instance.new("ImageLabel")
		bg.Name = "Base"
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundTransparency = 1
		bg.ImageContent = baseC
		bg.ResampleMode = Enum.ResamplerMode.Pixelated
		bg.ZIndex = 1
		bg.Parent = gui
	end

	local function makeParallaxLabel(lName: string, content: Content?, zIdx: number): ImageLabel?
		if not content then
			return nil
		end
		local img = Instance.new("ImageLabel")
		img.Name = lName
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.ImageContent = content
		img.ImageRectSize = Vector2.new(tileSz, tileSz)
		img.ImageRectOffset = Vector2.zero
		img.ResampleMode = Enum.ResamplerMode.Pixelated
		img.ZIndex = zIdx
		img.Parent = gui
		return img
	end

	return makeParallaxLabel("Stars1", l1C, 2), makeParallaxLabel("Stars2", l2C, 3)
end

local function makeNetherPortalSurface(part: BasePart, name: string, face: Enum.NormalId, sheet: Content, frameSz: number): ImageLabel
	local gui = createPortalSurfaceGui(part, name, face, 0.2, 1.25)
	local img = Instance.new("ImageLabel")
	img.Name = "Portal"
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.ImageContent = sheet
	img.ImageRectSize = Vector2.new(frameSz, frameSz)
	img.ImageRectOffset = Vector2.zero
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.ScaleType = Enum.ScaleType.Stretch
	img.Parent = gui
	return img
end

local EYE_FACE_MAP: { [string]: string } = {
	Top = "end_portal_eye_top",
	Front = "end_portal_eye_side",
	Back = "end_portal_eye_side",
	Left = "end_portal_eye_side",
	Right = "end_portal_eye_side",
}

function McTexturePack.applyEndPortalEyeTextures(eyePart: BasePart): boolean
	if eyePart:GetAttribute("_McTexApplied") == "EndEye" then
		return true
	end
	if not probeEditableApi() then
		return false
	end
	local anyApplied = false
	for _, faceDef in FACES_6 do
		local pk = EYE_FACE_MAP[faceDef.key]
		local content = if pk then McTexturePack.getEntityPatchContent(pk) else nil
		if content then
			setFaceTexture(eyePart, faceDef, content, 0)
			anyApplied = true
		else
			clearStaleFaceTexture(eyePart, faceDef.key)
		end
	end
	if anyApplied then
		eyePart.Material = Enum.Material.SmoothPlastic
		eyePart.Color = Color3.new(1, 1, 1)
		eyePart.Transparency = 0
		eyePart:SetAttribute("_McTexApplied", "EndEye")
	end
	return anyApplied
end

function McTexturePack.applyEndPortalTextures(part: BasePart): EndPortalAnim?
	if not probeEditableApi() then
		return nil
	end
	local baseC = getEnvTextureContent("end_portal_base")
	local l1C, sz1 = getTiledEnvContent("end_portal_layer1")
	local l2C, _ = getTiledEnvContent("end_portal_layer2")
	if not baseC then
		return nil
	end
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB(5, 19, 25)
	part.Transparency = 0
	for _, faceDef in FACES_6 do
		if faceDef.key ~= "Top" and faceDef.key ~= "Bottom" then
			setFaceTexture(part, faceDef, baseC, 0)
		else
			clearStaleFaceTexture(part, faceDef.key)
		end
	end
	local l1, l2 = makeEndPortalSurface(part, "_McEndPortalTop", Enum.NormalId.Top, baseC, l1C, l2C, sz1)
	local b1, b2 = makeEndPortalSurface(part, "_McEndPortalBot", Enum.NormalId.Bottom, baseC, l1C, l2C, sz1)
	part:SetAttribute("_McTexApplied", BlockData.END_PORTAL)
	if l1 and l2 and b1 and b2 then
		return { part = part, l1 = l1, l2 = l2, b1 = b1, b2 = b2 }
	end
	return nil
end

function McTexturePack.applyNetherPortalTextures(part: BasePart): NetherPortalAnim?
	local sheet, frameSz = McTexturePack.getNetherPortalSheet()
	if not sheet or frameSz <= 0 then
		return nil
	end
	McTexturePack.clearPartTextures(part)
	local axis = part:GetAttribute("PortalAxis")
	local faceA, faceB = if axis == "z"
		then Enum.NormalId.Left else Enum.NormalId.Front,
		if axis == "z" then Enum.NormalId.Right else Enum.NormalId.Back
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB(132, 34, 232)
	part.Transparency = 1
	local imgA = makeNetherPortalSurface(part, "_McNetherPortalA", faceA, sheet, frameSz)
	local imgB = makeNetherPortalSurface(part, "_McNetherPortalB", faceB, sheet, frameSz)
	part:SetAttribute("_McTexApplied", BlockData.NETHER_PORTAL)
	return { part = part, a = imgA, b = imgB }
end

local function destroyShapeSubParts(part: BasePart)
	dropShapeRigs[part] = nil
	for _, ch in part:GetChildren() do
		if string.sub(ch.Name, 1, 9) == "_McShape_" then
			ch:Destroy()
		end
	end
end

local function createShapeSubPart(parent: BasePart, name: string, size: Vector3, cf: CFrame, anchored: boolean): Part
	local sub = Instance.new("Part")
	sub.Name = name
	sub.Size = size
	sub.CFrame = cf
	sub.Anchored = anchored
	sub.Massless = not anchored
	sub.Material = Enum.Material.SmoothPlastic
	sub.Color = Color3.new(1, 1, 1)
	sub.Transparency = 1
	sub.CanCollide = false
	sub.CanQuery = false
	sub.CanTouch = false
	sub.CastShadow = false
	sub.Archivable = false
	sub.Parent = parent
	if not anchored then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = parent
		weld.Part1 = sub
		weld.Parent = sub
	end
	return sub
end

local function emitTemplateBoxes(
	parent: BasePart,
	tmpl: TexPackBlockShapes.ShapeTemplate,
	texSlots: { any },
	voxelCF: CFrame,
	rotCF: CFrame,
	unit: number,
	texTrans: number,
	anchored: boolean,
	nextIdx: number,
	rigEntries: { { sub: BasePart, rel: CFrame } }?
): (number, boolean)
	local anyTextured = false
	if tmpl.k == "cross" then
		local slotVal = texSlots[1]
		local content = if type(slotVal) == "number" then McTexturePack.getBlockTextureContent(slotVal) else nil
		if content then
			local crossSz = Vector3.new(14.4 * unit, 16 * unit, 0.025)
			for _, angY in { math.pi * 0.25, -math.pi * 0.25 } do
				nextIdx += 1
				local relCF = rotCF * CFrame.Angles(0, angY, 0)
				local sub = createShapeSubPart(
					parent,
					"_McShape_" .. nextIdx,
					crossSz,
					voxelCF * relCF,
					anchored
				)
				if rigEntries then
					table.insert(rigEntries, { sub = sub, rel = relCF })
				end
				setFaceTexture(sub, FACES_6[3], content, 0)
				setFaceTexture(sub, FACES_6[4], content, 0)
				anyTextured = true
			end
		end
		return nextIdx, anyTextured
	end

	for _, b in tmpl.boxes do
		local f, t = b.f, b.t
		local sx = math.max(0.025, math.abs(t[1] - f[1]) * unit)
		local sy = math.max(0.025, math.abs(t[2] - f[2]) * unit)
		local sz = math.max(0.025, math.abs(t[3] - f[3]) * unit)
		local cx = ((f[1] + t[1]) * 0.5 - 8) * unit
		local cy = ((f[2] + t[2]) * 0.5 - 8) * unit
		local cz = ((f[3] + t[3]) * 0.5 - 8) * unit
		local boxCF = CFrame.new(cx, cy, cz)
		local r = b.r
		if r then
			local ax = r[1]
			local rad = math.rad(r[2])
			local pivCF = CFrame.new((r[3] - 8) * unit, (r[4] - 8) * unit, (r[5] - 8) * unit)
			local erCF = if ax == 1 then CFrame.Angles(rad, 0, 0) elseif ax == 2 then CFrame.Angles(0, rad, 0) else CFrame.Angles(0, 0, rad)
			boxCF = pivCF * erCF * pivCF:Inverse() * boxCF
			if r[6] == 1 then
				local sc = 1 / math.max(0.25, math.abs(math.cos(rad)))
				if ax == 1 then
					sy *= sc; sz *= sc
				elseif ax == 2 then
					sx *= sc; sz *= sc
				else
					sx *= sc; sy *= sc
				end
			end
		end

		nextIdx += 1
		local relCF = rotCF * boxCF
		local sub = createShapeSubPart(
			parent,
			"_McShape_" .. nextIdx,
			Vector3.new(sx, sy, sz),
			voxelCF * relCF,
			anchored
		)
		if rigEntries then
			table.insert(rigEntries, { sub = sub, rel = relCF })
		end
		for fidx, fSpec in b.faces do
			local faceDef = FACES_6[fidx]
			local slotVal = texSlots[fSpec[1]]
			if faceDef and slotVal then
				local content: Content? = nil
				if type(slotVal) == "string" then
					content = McTexturePack.getEntityPatchContent(slotVal)
				elseif type(slotVal) == "number" then
					content = getCroppedBlockContent(slotVal, fSpec[2], fSpec[3], fSpec[4], fSpec[5], fSpec[6])
				end
				if content then
					setFaceTexture(sub, faceDef, content, texTrans)
					anyTextured = true
				end
			end
		end
	end
	return nextIdx, anyTextured
end

local function applyShapeBlockTextures(part: BasePart, blockId: number, isDrop: boolean): boolean
	local shape = BlockShapeUtil.getShape(blockId)
	if not shape then
		return false
	end
	local bxAttr = part:GetAttribute("BX")
	local facing = if type(part:GetAttribute("BlockFacing")) == "string" then tostring(part:GetAttribute("BlockFacing")) else nil
	local half = if type(part:GetAttribute("BlockHalf")) == "string" then tostring(part:GetAttribute("BlockHalf")) else nil
	local face = if type(part:GetAttribute("BlockFace")) == "string" then tostring(part:GetAttribute("BlockFace")) else nil
	local axis = if type(part:GetAttribute("BlockAxis")) == "string" then tostring(part:GetAttribute("BlockAxis")) else nil
	local connMask = if not isDrop then (tonumber(part:GetAttribute("ConnectMask")) or 0) else 0
	local litAttr = part:GetAttribute("BlockLit")
	local lit = if litAttr == false then false else true

	local tag = string.format(
		"S_%d_%s_%s_%s_%s_%d_%s_%s",
		blockId,
		facing or "",
		half or "",
		face or "",
		axis or "",
		connMask,
		tostring(lit),
		if isDrop then "D" else "W"
	)
	if part:GetAttribute("_McTexApplied") == tag then
		return true
	end
	if not probeEditableApi() then
		return false
	end
	local _, tmpl = BlockShapeUtil.resolveTemplate(shape, face, half, lit)
	if not tmpl then
		return false
	end

	destroyShapeSubParts(part)
	for _, faceDef in FACES_6 do
		clearStaleFaceTexture(part, faceDef.key)
	end

	-- Keep drop shape sub-parts Anchored and drive their CFrames via stepDropShapes()
	-- because Server-owned Anchored drops don't propagate client WeldConstraints cleanly.
	local anchored = if isDrop then true else part.Anchored
	local rigEntries: { { sub: BasePart, rel: CFrame } }? = if isDrop then {} else nil
	local voxelStud = if bxAttr ~= nil then McConstants.BLOCK_SIZE else math.min(part.Size.X, part.Size.Y, part.Size.Z)
	local unit = voxelStud / 16
	local voxelCF: CFrame
	if bxAttr ~= nil then
		local sx, sy, sz = McConstants.blockToStud(
			tonumber(bxAttr) or 0,
			tonumber(part:GetAttribute("BY")) or 0,
			tonumber(part:GetAttribute("BZ")) or 0
		)
		voxelCF = CFrame.new(sx, sy, sz)
	else
		voxelCF = part.CFrame
	end

	local entry = TexPackBlocks.FACES[blockId]
	local texTrans = if entry and entry[7] == 3 and entry[10] > entry[8] then 0.25 else 0

	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	part.Transparency = 1

	local rotCF = BlockShapeUtil.getShapeRotation(shape.k, shape.wt ~= nil, facing, face, axis)
	local nextIdx, anyTextured = emitTemplateBoxes(part, tmpl, shape.tex, voxelCF, rotCF, unit, texTrans, anchored, 0, rigEntries)
	if shape.side and connMask > 0 then
		local sideTmpl = BlockShapeUtil.getTemplate(shape.side)
		if sideTmpl then
			for _, sb in BlockShapeUtil.SIDE_BITS do
				if bit32.btest(connMask, sb.bit) then
					local sideTextured: boolean
					nextIdx, sideTextured = emitTemplateBoxes(
						part,
						sideTmpl,
						shape.tex,
						voxelCF,
						CFrame.Angles(0, sb.yaw, 0),
						unit,
						texTrans,
						anchored,
						nextIdx,
						rigEntries
					)
					anyTextured = anyTextured or sideTextured
				end
			end
		end
	end

	if not anyTextured then
		destroyShapeSubParts(part)
		return false
	end

	if rigEntries and #rigEntries > 0 then
		dropShapeRigs[part] = {
			lastCF = voxelCF,
			parts = rigEntries,
		}
	elseif not isDrop and ChestLid.supports(blockId) then
		ChestLidRenderer.bind(part, voxelCF * rotCF, unit)
	end
	part:SetAttribute("_McTexApplied", tag)
	return true
end

function McTexturePack.applyBlockTextures(part: BasePart, blockId: number): boolean
	if blockId == BlockData.END_PORTAL then
		return McTexturePack.applyEndPortalTextures(part) ~= nil
	elseif blockId == BlockData.NETHER_PORTAL then
		return McTexturePack.applyNetherPortalTextures(part) ~= nil
	elseif BlockData.isBed(blockId) then
		return McTexturePack.applyBedTextures(part, blockId)
	elseif BlockShapeUtil.getShape(blockId) then
		return applyShapeBlockTextures(part, blockId, false)
	end
	local entry = TexPackBlocks.FACES[blockId]
	if not entry then
		return false
	end
	if part:GetAttribute("_McTexApplied") == blockId then
		return true
	end
	if not probeEditableApi() then
		return false
	end
	local contents: { Content? } = table.create(6)
	local anyApplied = false
	for i = 1, 6 do
		local c: Content? = nil
		if blockId == BlockData.END_PORTAL_FRAME and i >= 3 then
			c = McTexturePack.getEntityPatchContent("end_portal_frame_side")
		end
		if not c then
			c = McTexturePack.getBlockTextureContent(entry[i])
		end
		contents[i] = c
		if c then
			anyApplied = true
		end
	end
	if not anyApplied then
		return false
	end
	local mode = entry[7]
	local isTransparentPart = mode ~= 0
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	part.Transparency = if isTransparentPart then 1 else 0

	local texTrans = if mode == 3 and entry[10] > entry[8] then 0.25 else 0
	for i, faceDef in FACES_6 do
		local c = contents[i]
		if c then
			setFaceTexture(part, faceDef, c, texTrans)
		else
			clearStaleFaceTexture(part, faceDef.key)
		end
	end
	if blockId == BlockData.END_PORTAL_FRAME then
		local eyeCap = part:FindFirstChild("EyeOfEnderCap")
		if eyeCap and eyeCap:IsA("BasePart") then
			McTexturePack.applyEndPortalEyeTextures(eyeCap)
		end
	end
	part:SetAttribute("_McTexApplied", blockId)
	return true
end

function McTexturePack.isItem3dBlock(itemId: number): boolean
	local rect = TexPackItems.RECTS[itemId]
	local def = InventoryTypes.Items[itemId]
	local prefer2d = rect ~= nil and rect[1] == 1
	if prefer2d or not def or not def.blockId or BlockData.isBed(def.blockId) then
		return false
	end
	return BlockShapeUtil.getShape(def.blockId) ~= nil or TexPackBlocks.FACES[def.blockId] ~= nil
end

function McTexturePack.applyHeldItemTextures(part: BasePart, itemId: number): ("block3d" | "sprite2d")?
	if not probeEditableApi() then
		return nil
	end
	local rect = TexPackItems.RECTS[itemId]
	local def = InventoryTypes.Items[itemId]
	local prefer2d = rect ~= nil and rect[1] == 1
	if not prefer2d and def and def.blockId and not BlockData.isBed(def.blockId) then
		if BlockShapeUtil.getShape(def.blockId) then
			if applyShapeBlockTextures(part, def.blockId, false) then
				return "block3d"
			end
		elseif TexPackBlocks.FACES[def.blockId] then
			if McTexturePack.applyBlockTextures(part, def.blockId) then
				return "block3d"
			end
		end
	end
	local content = getDrop2dContent(itemId)
	if not content then
		return nil
	end
	destroyShapeSubParts(part)
	for _, faceDef in FACES_6 do
		clearStaleFaceTexture(part, faceDef.key)
	end
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	part.Transparency = 1
	setFaceTexture(part, FACES_6[3], content, 0) -- Front
	setFaceTexture(part, FACES_6[4], content, 0) -- Back
	return "sprite2d"
end

function McTexturePack.applyDropTextures(part: BasePart, itemId: number): boolean
	if part:GetAttribute("_McTexAppliedDrop") == itemId then
		return true
	end
	if not probeEditableApi() then
		return false
	end
	local rect = TexPackItems.RECTS[itemId]
	local def = InventoryTypes.Items[itemId]
	local prefer2d = rect ~= nil and rect[1] == 1
	if not prefer2d and def and def.blockId and not BlockData.isBed(def.blockId) then
		if BlockShapeUtil.getShape(def.blockId) then
			local ok = applyShapeBlockTextures(part, def.blockId, true)
			if ok then
				part:SetAttribute("_McTexAppliedDrop", itemId)
				return true
			end
		elseif TexPackBlocks.FACES[def.blockId] then
			local ok = McTexturePack.applyBlockTextures(part, def.blockId)
			if ok then
				part:SetAttribute("_McTexAppliedDrop", itemId)
				return true
			end
		end
	end
	local content = getDrop2dContent(itemId)
	if not content then
		return false
	end
	destroyShapeSubParts(part)
	for _, faceDef in FACES_6 do
		clearStaleFaceTexture(part, faceDef.key)
	end
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	part.Transparency = 1
	local sz = part.Size
	local card = createShapeSubPart(
		part,
		"_McShape_1",
		Vector3.new(sz.X, sz.Y, 0.04),
		part.CFrame,
		true
	)
	setFaceTexture(card, FACES_6[3], content, 0) -- Front
	setFaceTexture(card, FACES_6[4], content, 0) -- Back
	dropShapeRigs[part] = {
		lastCF = part.CFrame,
		parts = { { sub = card, rel = CFrame.identity } },
	}
	part:SetAttribute("_McTexAppliedDrop", itemId)
	return true
end

function McTexturePack.applyCrackStage(part: BasePart, stage: number)
	part.Material = Enum.Material.SmoothPlastic
	if stage < 0 or stage > 9 then
		part.Color = Color3.new(1, 1, 1)
		part.Transparency = 1
		for _, ch in part:GetChildren() do
			if ch:IsA("Texture") and string.sub(ch.Name, 1, 7) == "_McTex_" then
				ch.Transparency = 1
			end
		end
		return
	end
	local texIdx = TexPackBlocks.CRACK_INDICES[stage + 1]
	local content = if texIdx then McTexturePack.getBlockTextureContent(texIdx) else nil
	if not content then
		part.Color = Color3.new(0, 0, 0)
		part.Transparency = 1 - (stage + 1) * 0.055
		return
	end
	part.Color = Color3.new(1, 1, 1)
	part.Transparency = 1
	for _, faceDef in FACES_6 do
		setFaceTexture(part, faceDef, content, 0)
	end
end

local function applyPatchMapToPart(
	part: BasePart?,
	patchByFaceKey: { [string]: string },
	defaultPatch: string,
	partTransparency: number?,
	texTransparency: number?
): boolean
	if not part or not probeEditableApi() then
		return false
	end
	local contents: { Content? } = table.create(6)
	local anyApplied = false
	for i, faceDef in FACES_6 do
		local pKey = patchByFaceKey[faceDef.key] or defaultPatch
		local content = if pKey ~= "" then McTexturePack.getEntityPatchContent(pKey) else nil
		contents[i] = content
		if content then
			anyApplied = true
		end
	end
	if not anyApplied then
		return false
	end
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	part.Transparency = partTransparency or 0
	local texTrans = texTransparency or 0
	for i, faceDef in FACES_6 do
		local content = contents[i]
		if content then
			setFaceTexture(part, faceDef, content, texTrans)
		else
			clearStaleFaceTexture(part, faceDef.key)
		end
	end
	return true
end

local function buildBoxMap(prefix: string, boxKey: string): ({ [string]: string }, string)
	local base = prefix .. "_" .. boxKey .. "_"
	return {
		Front = base .. "front",
		Back = base .. "back",
		Left = base .. "left",
		Right = base .. "right",
		Top = base .. "top",
		Bottom = base .. "bottom",
	}, base .. "front"
end

local BED_LEG_MAP: { [string]: string } = {
	Top = "bed_leg_top",
	Bottom = "bed_leg_bottom",
	Front = "bed_leg_front",
	Back = "bed_leg_back",
	Left = "bed_leg_left",
	Right = "bed_leg_right",
}

local function syncBedLegPart(parent: BasePart, name: string, cf: CFrame, unit: number)
	local existing = parent:FindFirstChild(name)
	local leg: Part
	if existing and existing:IsA("Part") then
		leg = existing
	else
		leg = Instance.new("Part")
		leg.Name = name
		leg.Anchored = true
		leg.CanCollide = false
		leg.CanQuery = false
		leg.CanTouch = false
		leg.CastShadow = false
		leg.Archivable = false
		leg.Parent = parent
	end
	leg.Size = Vector3.new(3 * unit, 3 * unit, 3 * unit)
	leg.CFrame = cf
	applyPatchMapToPart(leg, BED_LEG_MAP, "bed_leg_front", 0, 0)
end

function McTexturePack.applyBedTextures(part: BasePart, blockId: number): boolean
	local def = BlockData.get(blockId)
	if not def then
		return false
	end
	local col = string.gsub(def.name, "_bed$", "")
	local bedPartAttr = part:GetAttribute("BedPart")
	local boxKey = if bedPartAttr == "head" then "head" else "foot"
	local bedFacing = tostring(part:GetAttribute("BedFacing") or "north")
	local tag = string.format("Bed_%d_%s_%s", blockId, boxKey, bedFacing)
	if part:GetAttribute("_McTexApplied") == tag then
		return true
	end
	if not probeEditableApi() then
		return false
	end
	local map, fallbackKey = buildBoxMap("bed_" .. col, boxKey)
	if not applyPatchMapToPart(part, map, fallbackKey, 0, 0) then
		return false
	end
	local unit = part.Size.X / 16
	local legZ = if boxKey == "head" then -6.5 * unit else 6.5 * unit
	local legY = -4.5 * unit
	syncBedLegPart(part, "_McBedLegL", part.CFrame * CFrame.new(-6.5 * unit, legY, legZ), unit)
	syncBedLegPart(part, "_McBedLegR", part.CFrame * CFrame.new(6.5 * unit, legY, legZ), unit)
	part:SetAttribute("_McTexApplied", tag)
	return true
end

local function headMap(prefix: string): { [string]: string }
	local map, _ = buildBoxMap(prefix, "head")
	return map
end

local FALLBACK_BOX_KEYS: { [string]: string } = {
	HumanoidRootPart = "body",
	Head = "head",
	Snout = "snout",
}

local CUTOUT_BOX_KEYS: { [string]: boolean } = {
	outer = true,
	fur_body = true,
	fur_head = true,
	wing = true,
	wing_l = true,
	wing_r = true,
	wing_tip_l = true,
	wing_tip_r = true,
	wing_skin = true,
	wing_tip_skin = true,
	fin = true,
	fin_l = true,
	fin_r = true,
	top_fin = true,
	top_front_fin = true,
	top_back_fin = true,
	bottom_fin = true,
	back_fin = true,
	tail_fin = true,
	gill_top = true,
	gill_l = true,
	gill_r = true,
	ear_l = true,
	ear_r = true,
	mane = true,
	feather = true,
	goatee = true,
	stinger = true,
	tendril_l = true,
	tendril_r = true,
	rib_l = true,
	rib_r = true,
	bristle_l = true,
	bristle_r = true,
	tongue = true,
	hand_l = true,
	hand_r = true,
	foot_l = true,
	foot_r = true,
	wind_bottom = true,
	wind_mid = true,
	wind_top = true,
	coat = true,
	carpet = true,
}

function McTexturePack.applyMobTextures(model: Model): boolean
	local kind = model:GetAttribute("MobKind")
	if type(kind) ~= "string" then
		return false
	end
	if model:GetAttribute("_McTexApplied") == kind then
		return true
	end
	if not probeEditableApi() then
		return false
	end
	local prefixAttr = model:GetAttribute("TexPrefix")
	local prefix = if type(prefixAttr) == "string" then prefixAttr else string.lower(kind)
	if prefix == "" then
		model:SetAttribute("_McTexApplied", kind)
		return false
	end

	local anyOk = false
	for _, ch in model:GetChildren() do
		if not ch:IsA("BasePart") then
			continue
		end
		local bkAttr = ch:GetAttribute("BoxKey")
		local boxKey = if type(bkAttr) == "string" and bkAttr ~= "" then bkAttr else FALLBACK_BOX_KEYS[ch.Name]
		if not boxKey then
			continue
		end
		local map, fallbackKey = buildBoxMap(prefix, boxKey)
		local pTrans = if ch.Transparency >= 0.99 or CUTOUT_BOX_KEYS[boxKey] then 1 else 0
		local tTrans = 0
		if prefix == "slime" and boxKey == "outer" then
			pTrans = 1
			tTrans = 0.28
		end
		if applyPatchMapToPart(ch, map, fallbackKey, pTrans, tTrans) then
			anyOk = true
		end
	end

	if anyOk then
		model:SetAttribute("_McTexApplied", kind)
	end
	return anyOk
end

function McTexturePack.applyPlayerRigTextures(rigParts: RigParts, presetId: string): boolean
	local skinKey = if presetId == "alex" then "alex" elseif presetId == "steve" then "steve" else ""
	if skinKey == "" or not probeEditableApi() then
		for _, part in { rigParts.Head, rigParts.Torso, rigParts.LeftArm, rigParts.RightArm, rigParts.LeftLeg, rigParts.RightLeg } do
			if part then
				McTexturePack.clearPartTextures(part)
			end
		end
		return false
	end
	local function applyBox(part: BasePart?, boxKey: string): boolean
		local map, def = buildBoxMap(skinKey, boxKey)
		return applyPatchMapToPart(part, map, def)
	end
	local ok = applyBox(rigParts.Head, "head")
	ok = applyBox(rigParts.Torso, "body") or ok
	ok = applyBox(rigParts.LeftArm, "arm_l") or ok
	ok = applyBox(rigParts.RightArm, "arm_r") or ok
	ok = applyBox(rigParts.LeftLeg, "leg_l") or ok
	ok = applyBox(rigParts.RightLeg, "leg_r") or ok
	return ok
end

function McTexturePack.applyItemIcon(img: ImageLabel, itemId: number?): boolean
	local rect = if itemId then TexPackItems.RECTS[itemId] else nil
	if not rect then
		img.Visible = false
		return false
	end
	local atlas = getItemAtlas(rect[1])
	if not atlas then
		img.Visible = false
		return false
	end
	img.ImageContent = atlas
	img.ImageRectOffset = Vector2.new(rect[2], rect[3])
	img.ImageRectSize = Vector2.new(rect[4], rect[5])
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.ScaleType = Enum.ScaleType.Stretch
	img.ImageColor3 = Color3.new(1, 1, 1)
	img.ImageTransparency = 0
	img.BackgroundTransparency = 1
	img.Visible = true
	return true
end

function McTexturePack.applyGuiSprite(
	img: ImageLabel,
	key: string,
	cropWFrac: number?,
	cropHFrac: number?,
	cropFromBottom: boolean?
): boolean
	local rect = TexPackGuiAndMobs.GUI_RECTS[key]
	local atlas = if rect then getGuiAtlas() else nil
	if not rect then
		rect = TexPackRecipeBook.RECTS[key]
		atlas = if rect then getRecipeAtlas() else nil
	end
	if not rect then
		return false
	end
	if not atlas then
		img.Visible = false
		return false
	end
	local wf = math.clamp(cropWFrac or 1, 0, 1)
	local hf = math.clamp(cropHFrac or 1, 0, 1)
	local rw = rect[3] * wf
	local rh = rect[4] * hf
	if rw <= 0 or rh <= 0 then
		img.Visible = false
		return true
	end
	local ry = rect[2] + (if cropFromBottom then (rect[4] - rh) else 0)
	img.ImageContent = atlas
	img.ImageRectOffset = Vector2.new(rect[1], ry)
	img.ImageRectSize = Vector2.new(rw, rh)
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.ScaleType = Enum.ScaleType.Stretch
	img.ImageColor3 = Color3.new(1, 1, 1)
	img.BackgroundTransparency = 1
	img.Visible = true
	return true
end

function McTexturePack.getGuiRectSize(key: string): (number, number)
	local rect = TexPackGuiAndMobs.GUI_RECTS[key] or TexPackRecipeBook.RECTS[key]
	if rect then
		return rect[3], rect[4]
	end
	return 0, 0
end

function McTexturePack.applyWidgetButton(img: ImageLabel, state: "normal" | "hover" | "disabled"): boolean
	local key = if state == "hover" then "button_hl" elseif state == "disabled" then "button_dis" else "button"
	local info = (TexPackGuiAndMobs.WIDGETS :: { [string]: { w: number, h: number, b64: string } })[key]
	if not info then
		return false
	end
	local content = widgetTexCache[key]
	if not content then
		local buf = decodeZstdB64(info.b64)
		if not buf then
			return false
		end
		local created = createEditableContent(info.w, info.h, buf)
		if not created then
			return false
		end
		content = created
		widgetTexCache[key] = created
	end
	img.ImageContent = content
	img.ImageRectOffset = Vector2.zero
	img.ImageRectSize = Vector2.zero
	img.ScaleType = Enum.ScaleType.Slice
	img.SliceCenter = Rect.new(3, 3, 197, 17)
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.ImageColor3 = Color3.new(1, 1, 1)
	img.ImageTransparency = 0
	img.BackgroundTransparency = 1
	img.Visible = true
	return true
end

local ARROW_BLADE_MAP: { [string]: string } = {
	Right = "arrow_blade_right",
	Left = "arrow_blade_left",
}

local ARROW_TAIL_MAP: { [string]: string } = {
	Front = "arrow_tail",
	Back = "arrow_tail",
}

local PROJ_BILLBOARD_SPECS: { [string]: { studs: number, light: number, overlayKey: string?, bottleKey: string? } } = {
	Snowball = { studs = 1.45, light = 0.75 },
	Egg = { studs = 1.45, light = 0.75 },
	EnderPearl = { studs = 1.5, light = 0.35 },
	EyeOfEnder = { studs = 1.7, light = 0 },
	ExperienceBottle = { studs = 1.5, light = 0.25 },
	FireworkRocket = { studs = 1.65, light = 0.45 },
	SplashPotion = { studs = 1.55, light = 0.65, overlayKey = "potion_overlay", bottleKey = "splash_potion_bottle" },
	LingeringPotion = { studs = 1.55, light = 0.65, overlayKey = "potion_overlay", bottleKey = "lingering_potion_bottle" },
}

local function makeBillboardImg(parent: Instance, name: string, content: Content, color: Color3, zIdx: number)
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.ImageContent = content
	img.ImageColor3 = color
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.ScaleType = Enum.ScaleType.Stretch
	img.ZIndex = zIdx
	img.Parent = parent
end

local function makeWindBox(name: string, size: Vector3, pos: Vector3, boxKey: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Archivable = false
	local map, defKey = buildBoxMap("wind_charge", boxKey)
	applyPatchMapToPart(p, map, defKey, 1, 0)
	p.Parent = parent
	return p
end

function McTexturePack.applyProjectileTextures(inst: Instance): WindChargeRig?
	if inst:IsA("BasePart") and inst:GetAttribute("PrimedTnt") == true then
		McTexturePack.applyBlockTextures(inst, BlockData.TNT)
		return nil
	end
	local kindAttr = inst:GetAttribute("ProjectileKind")
	if type(kindAttr) ~= "string" then
		return nil
	end
	local kind: string = kindAttr
	if inst:GetAttribute("_McProjTexApplied") == kind then
		return nil
	end
	if not probeEditableApi() then
		return nil
	end

	if inst:IsA("Model") and (kind == "Arrow" or kind == "Trident") then
		local anyOk = false
		for _, ch in inst:GetChildren() do
			if not ch:IsA("BasePart") then
				continue
			end
			local bk = ch:GetAttribute("BoxKey")
			if type(bk) ~= "string" then
				continue
			end
			if kind == "Arrow" then
				if bk == "blade" then
					anyOk = applyPatchMapToPart(ch, ARROW_BLADE_MAP, "", 1, 0) or anyOk
				elseif bk == "tail" then
					anyOk = applyPatchMapToPart(ch, ARROW_TAIL_MAP, "", 1, 0) or anyOk
				end
			else
				local map, defKey = buildBoxMap("trident", bk)
				anyOk = applyPatchMapToPart(ch, map, defKey, 0, 0) or anyOk
			end
		end
		if anyOk then
			inst:SetAttribute("_McProjTexApplied", kind)
		end
		return nil
	end

	if not inst:IsA("BasePart") then
		return nil
	end

	if kind == "WindCharge" then
		local oldRig = inst:FindFirstChild("_McWindChargeRig")
		if oldRig then
			oldRig:Destroy()
		end
		local px = 0.25
		local rig = Instance.new("Model")
		rig.Name = "_McWindChargeRig"
		rig.Archivable = false
		local pos = inst.Position
		local core = makeWindBox("Core", Vector3.one * (4 * px), pos, "core", rig)
		local mid = makeWindBox("Mid", Vector3.new(6, 4, 6) * px, pos, "mid", rig)
		local outer = makeWindBox("Outer", Vector3.new(8, 2, 8) * px, pos, "outer", rig)
		rig.Parent = inst
		inst.Transparency = 1
		inst:SetAttribute("_McProjTexApplied", kind)
		return { anchor = inst, model = rig, core = core, mid = mid, outer = outer, spin = 0 }
	end

	local spec = PROJ_BILLBOARD_SPECS[kind]
	if not spec then
		return nil
	end
	local oldGui = inst:FindFirstChild("_McProjSprite")
	if oldGui then
		oldGui:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "_McProjSprite"
	bb.Adornee = inst
	bb.Size = UDim2.fromScale(spec.studs, spec.studs)
	bb.LightInfluence = spec.light
	bb.MaxDistance = 160
	bb.ResetOnSpawn = false

	local attached = false
	if spec.overlayKey and spec.bottleKey then
		local ovC = McTexturePack.getEntityPatchContent(spec.overlayKey)
		local botC = McTexturePack.getEntityPatchContent(spec.bottleKey)
		if ovC and botC then
			local potAttr = inst:GetAttribute("PotionColor")
			local potCol = if typeof(potAttr) == "Color3" then potAttr else Color3.fromRGB(56, 93, 198)
			makeBillboardImg(bb, "Overlay", ovC, potCol, 1)
			makeBillboardImg(bb, "Bottle", botC, Color3.new(1, 1, 1), 2)
			attached = true
		end
	else
		local iid = inst:GetAttribute("ProjectileItemId")
		local spriteC = if type(iid) == "number" then McTexturePack.getItem2dContent(iid) else nil
		if spriteC then
			makeBillboardImg(bb, "Sprite", spriteC, Color3.new(1, 1, 1), 1)
			attached = true
		end
	end

	if attached then
		bb.Parent = inst
		inst.Transparency = 1
		inst:SetAttribute("_McProjTexApplied", kind)
	else
		bb:Destroy()
	end
	return nil
end

function McTexturePack.applySkyTextures(): boolean
	if not probeEditableApi() then
		return false
	end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		sky = Instance.new("Sky")
		sky.Name = "MinecraftSky"
		sky.Parent = Lighting
	end
	local okAll = true
	local celestialMap: { [string]: string } = {
		sun = "SunTextureContent",
		moon = "MoonTextureContent",
	}
	for name, propName in celestialMap do
		local content = getEnvTextureContent(name)
		if content then
			local ok = pcall(function()
				(sky :: any)[propName] = content
			end)
			okAll = okAll and ok
		else
			okAll = false
		end
	end
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 24
	sky.MoonAngularSize = 20
	return okAll
end

function McTexturePack.stepDropShapes(camPos: Vector3)
	for parent, rig in dropShapeRigs do
		if not parent.Parent then
			dropShapeRigs[parent] = nil
			continue
		end
		local curCF = parent.CFrame
		if curCF ~= rig.lastCF and (curCF.Position - camPos).Magnitude <= 140 then
			rig.lastCF = curCF
			for _, entry in rig.parts do
				if entry.sub.Parent then
					entry.sub.CFrame = curCF * entry.rel
				end
			end
		end
	end
end

type AtlasSlice = {
	atlas: string,
	x: number,
	y: number,
	w: number,
	h: number,
}

local function getRawExtraAtlasBuffer(atlasName: string): buffer?
	local cached = extraAtlasBufs[atlasName]
	if cached then
		return cached
	end
	local entry = TexPackExtraMeta.ATLASES[atlasName]
	if not entry then
		return nil
	end
	local buf = decodeZstdChunks(entry.chunks)
	if buf then
		extraAtlasBufs[atlasName] = buf
	end
	return buf
end

local function getExtraAtlasRectContent(cacheGroup: string, key: string, rect: AtlasSlice?, scaleOverride: number?): Content?
	if not rect or rect.w <= 0 or rect.h <= 0 or not probeEditableApi() then
		return nil
	end
	local cacheKey = string.format("%s:%s:%d", cacheGroup, key, scaleOverride or 0)
	local cached = extraRectCache[cacheKey]
	if cached then
		return cached
	end
	local entry = TexPackExtraMeta.ATLASES[rect.atlas]
	local raw = getRawExtraAtlasBuffer(rect.atlas)
	if not entry or not raw then
		return nil
	end
	local scale = scaleOverride or math.max(1, math.floor(64 / math.max(rect.w, rect.h)))
	local content = upscaleRectToContent(raw, entry.w, rect.x, rect.y, rect.w, rect.h, scale)
	if content then
		extraRectCache[cacheKey] = content
	end
	return content
end

--- Exposes generated MC 1.21.1 extra texture metadata (`particle/`, `trims/`, `painting/`, `mob_effect/`, `map/`, `models/armor/`, `entity/`, `.mcmeta`).
McTexturePack.ExtraMeta = TexPackExtraMeta
McTexturePack.TexturePackData = TexturePackData

--- Returns `.png.mcmeta` flipbook/animation metadata for a block, entity, or particle texture key.
function McTexturePack.getAnimatedTextureMeta(key: string): TexPackExtraMeta.AnimatedTextureMeta?
	return TexturePackData.getAnimatedTextureMeta(key)
end

--- Decodes and caches a HUD mob effect icon (`mob_effect/`) as an upscaled Roblox `Content`.
function McTexturePack.getMobEffectIconContent(effectId: string): Content?
	return getExtraAtlasRectContent("mob_effect", effectId, TexturePackData.getMobEffectIcon(effectId))
end

--- Decodes and caches a painting canvas texture (`painting/`) as a Roblox `Content`.
function McTexturePack.getPaintingContent(paintingId: string): Content?
	return getExtraAtlasRectContent("painting", paintingId, TexturePackData.getPaintingTexture(paintingId))
end

--- Returns painting variant metadata including block dimensions (`PAINTING_VARIANTS`).
function McTexturePack.getPaintingVariant(variantId: string): TexPackExtraMeta.PaintingVariantDef?
	return TexturePackData.getPaintingVariant(variantId)
end

--- Decodes and caches a particle sprite (`particle/`) as a Roblox `Content`.
function McTexturePack.getParticleContent(particleId: string): Content?
	return getExtraAtlasRectContent("particle", particleId, TexturePackData.getParticleDef(particleId))
end

--- Decodes and caches a map decoration or parchment background icon (`map/`) as a Roblox `Content`.
function McTexturePack.getMapDecorationIconContent(iconId: string): Content?
	return getExtraAtlasRectContent("map", iconId, TexturePackData.getMapDecorationIcon(iconId))
end

--- Returns the 8-color armor trim material palette for `materialId` (`ARMOR_TRIM_PALETTES`).
function McTexturePack.getTrimPaletteColors(materialId: string): { Color3 }?
	local pal = TexturePackData.getTrimPalette(materialId)
	return if pal then pal.colors else nil
end

--- Decodes and caches an armor trim overlay sprite (`trims/`) as a Roblox `Content`.
function McTexturePack.getTrimOverlayContent(key: string): Content?
	return getExtraAtlasRectContent("trims", key, TexturePackData.getTrimOverlay(key))
end

--- Decodes and caches a humanoid/equippable armor layer sheet (`models/armor/`) as a Roblox `Content`.
function McTexturePack.getArmorLayerContent(key: string): Content?
	return getExtraAtlasRectContent("armor", key, TexturePackData.getArmorLayerTexture(key), 1)
end

--- Returns indexed entity texture variant definitions belonging to `group` (`ENTITY_VARIANT_TEXTURES`).
function McTexturePack.getEntityVariantTextures(group: string): { TexPackExtraMeta.EntityVariantTexDef }
	return TexturePackData.getEntityVariantsByGroup(group)
end

-- Keep BlockData referenced for strict check on shared texture queries if needed.
McTexturePack.AIR_ID = BlockData.AIR

return McTexturePack
