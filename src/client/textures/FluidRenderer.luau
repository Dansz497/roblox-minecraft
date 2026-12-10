--!strict
-- Client-side smooth sloped fluid surface & animated flow texture renderer (Minecraft LiquidBlockRenderer).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlockData = require(ReplicatedStorage.Shared.data.BlockData)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local McTexturePack = require(script.Parent.McTexturePack)

local BSIZE = McConstants.BLOCK_SIZE
local WATER_COLOR = Color3.fromRGB(48, 108, 224)
local LAVA_COLOR = Color3.fromRGB(238, 108, 26)
local WATER_TEX_IDX = 24
local LAVA_TEX_IDX = 54

local FluidRenderer = {}

type TrackedFluid = {
	part: BasePart,
	blockId: number,
	textures: { Texture },
	flowSpeed: number,
	isLava: boolean,
}

local tracked: { [BasePart]: TrackedFluid } = {}
local boundParts: { [BasePart]: boolean } = {}

local function numAttr(part: BasePart, name: string, defaultVal: number): number
	local v = part:GetAttribute(name)
	return if type(v) == "number" then v else defaultVal
end

local function makeSubPart(className: "Part" | "WedgePart", name: string, color: Color3, transparency: number, parent: Instance): BasePart
	local p = Instance.new(className) :: BasePart
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = transparency
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function attachTopTexture(part: BasePart, texContent: Content?, texTrans: number, uTiles: number, vTiles: number, dest: { Texture })
	if not texContent then
		return
	end
	local t = Instance.new("Texture")
	t.Name = "_McFluidTex"
	t.Face = Enum.NormalId.Top
	t.ColorMapContent = texContent
	t.StudsPerTileU = math.max(BSIZE / uTiles, 0.5)
	t.StudsPerTileV = math.max(BSIZE / vTiles, 0.5)
	t.Transparency = texTrans
	t.Parent = part
	table.insert(dest, t)
end

local function addTriangle(
	a: Vector3,
	b: Vector3,
	c: Vector3,
	thickness: number,
	color: Color3,
	transparency: number,
	parent: Instance
)
	local ab, ac, bc = (b - a).Magnitude, (c - a).Magnitude, (c - b).Magnitude
	if bc > ab and bc >= ac then
		a, b, c = b, c, a
	elseif ac > ab and ac > bc then
		a, b, c = a, c, b
	end
	local abv = b - a
	local abLen = abv.Magnitude
	if abLen < 1e-4 then
		return
	end
	local dirAB = abv / abLen
	local proj = (c - a):Dot(dirAB)
	local foot = a + dirAB * proj
	local height = (c - foot).Magnitude
	if height < 1e-4 then
		return
	end

	local up = (c - foot) / height
	local w1 = (a - foot).Magnitude
	local w2 = (b - foot).Magnitude
	local surfNormal = (b - a):Cross(c - a)
	if surfNormal.Magnitude > 1e-4 then
		surfNormal = surfNormal.Unit
		if surfNormal.Y < 0 then
			surfNormal = -surfNormal
		end
	else
		surfNormal = Vector3.yAxis
	end
	local inset = surfNormal * (thickness * 0.5)

	if w1 > 1e-3 then
		local look = (a - foot) / w1
		local right = look:Cross(up)
		local p1 = makeSubPart("WedgePart", "Tri1", color, transparency, parent)
		p1.Size = Vector3.new(thickness, height, w1)
		p1.CFrame = CFrame.fromMatrix((a + c) * 0.5 - inset, right, up, -look)
	end
	if w2 > 1e-3 then
		local look = (b - foot) / w2
		local right = look:Cross(up)
		local p2 = makeSubPart("WedgePart", "Tri2", color, transparency, parent)
		p2.Size = Vector3.new(thickness, height, w2)
		p2.CFrame = CFrame.fromMatrix((b + c) * 0.5 - inset, right, up, -look)
	end
end

local function rebuildFluidVisual(part: BasePart)
	local bid = part:GetAttribute("BlockId")
	if type(bid) ~= "number" or not BlockData.isFluid(bid) then
		return
	end

	local oldSlope = part:FindFirstChild("_McSlope")
	if oldSlope then
		oldSlope:Destroy()
	end

	local bx = numAttr(part, "BX", 0)
	local by = numAttr(part, "BY", 0)
	local bz = numAttr(part, "BZ", 0)
	local hNW = math.clamp(numAttr(part, "HNW", 0.889), 0.02, 1.0) * BSIZE
	local hNE = math.clamp(numAttr(part, "HNE", 0.889), 0.02, 1.0) * BSIZE
	local hSW = math.clamp(numAttr(part, "HSW", 0.889), 0.02, 1.0) * BSIZE
	local hSE = math.clamp(numAttr(part, "HSE", 0.889), 0.02, 1.0) * BSIZE
	local fx = numAttr(part, "FlowX", 0)
	local fy = numAttr(part, "FlowY", 0)
	local fz = numAttr(part, "FlowZ", 0)

	local isLava = bid == BlockData.LAVA
	local baseColor = if isLava then LAVA_COLOR else WATER_COLOR
	local bodyTrans = if isLava then 0.14 else 0.36
	local texTrans = if isLava then 0.06 else 0.25
	local texContent = McTexturePack.getBlockTextureContent(if isLava then LAVA_TEX_IDX else WATER_TEX_IDX)
	local texList: { Texture } = {}
	local flowMag = math.sqrt(fx * fx + fz * fz)
	local flowSpeed = if isLava then (0.35 + flowMag * 0.7) else (0.55 + flowMag * 2.2 + (if fy < -0.2 then 1.0 else 0))

	local minH = math.min(hNW, hNE, hSW, hSE)
	local maxH = math.max(hNW, hNE, hSW, hSE)

	if maxH - minH < 0.03 then
		-- Flat surface: keep main part + standard Minecraft textures, animate Top texture
		McTexturePack.applyBlockTextures(part, bid)
		for _, ch in part:GetChildren() do
			if ch:IsA("Texture") and (ch.Name == "_McTex_Top" or fy < -0.2) then
				table.insert(texList, ch)
			end
		end
	else
		-- Sloped surface: hide flat server box & render smooth wedge geometry
		McTexturePack.clearPartTextures(part)
		part.Transparency = 1

		local folder = Instance.new("Folder")
		folder.Name = "_McSlope"
		folder.Parent = part

		local x0 = bx * BSIZE
		local y0 = by * BSIZE
		local z0 = bz * BSIZE
		local cx = x0 + BSIZE * 0.5
		local cz = z0 + BSIZE * 0.5

		local isSlopeNS = math.abs(hNW - hNE) < 0.03 and math.abs(hSW - hSE) < 0.03
		local isSlopeEW = math.abs(hNW - hSW) < 0.03 and math.abs(hNE - hSE) < 0.03

		if isSlopeNS or isSlopeEW then
			local baseH = minH
			local dh = maxH - minH
			if baseH > 0.04 then
				local baseBox = makeSubPart("Part", "Base", baseColor, bodyTrans, folder)
				baseBox.Size = Vector3.new(BSIZE, baseH, BSIZE)
				baseBox.Position = Vector3.new(cx, y0 + baseH * 0.5, cz)
			end

			local downDir: Vector3
			if isSlopeNS then
				downDir = if hNW > hSW then Vector3.new(0, 0, 1) else Vector3.new(0, 0, -1)
			else
				downDir = if hNW > hNE then Vector3.new(1, 0, 0) else Vector3.new(-1, 0, 0)
			end

			local w = makeSubPart("WedgePart", "Slope", baseColor, bodyTrans, folder)
			w.Size = Vector3.new(BSIZE, dh, BSIZE)
			local wCenter = Vector3.new(cx, y0 + baseH + dh * 0.5, cz)
			w.CFrame = CFrame.lookAt(wCenter, wCenter + downDir)
			attachTopTexture(w, texContent, texTrans, 1, 1, texList)
		else
			-- Arbitrary 4-corner bilinear diagonal triangles (corners match adjacent cells seamlessly)
			if minH > 0.12 then
				local baseBox = makeSubPart("Part", "Base", baseColor, bodyTrans + 0.06, folder)
				baseBox.Size = Vector3.new(BSIZE - 0.02, minH - 0.08, BSIZE - 0.02)
				baseBox.Position = Vector3.new(cx, y0 + (minH - 0.08) * 0.5, cz)
			end
			local pNW = Vector3.new(x0, y0 + hNW, z0)
			local pNE = Vector3.new(x0 + BSIZE, y0 + hNE, z0)
			local pSW = Vector3.new(x0, y0 + hSW, z0 + BSIZE)
			local pSE = Vector3.new(x0 + BSIZE, y0 + hSE, z0 + BSIZE)
			local sheetThick = math.min(0.18, math.max(minH, 0.1))
			addTriangle(pNW, pNE, pSE, sheetThick, baseColor, bodyTrans, folder)
			addTriangle(pNW, pSE, pSW, sheetThick, baseColor, bodyTrans, folder)
		end
	end

	tracked[part] = {
		part = part,
		blockId = bid,
		textures = texList,
		flowSpeed = flowSpeed,
		isLava = isLava,
	}
end

function FluidRenderer.register(part: BasePart)
	if boundParts[part] then
		rebuildFluidVisual(part)
		return
	end
	boundParts[part] = true

	part.AttributeChanged:Connect(function(attrName: string)
		if attrName == "BlockId" then
			local bid = part:GetAttribute("BlockId")
			if type(bid) ~= "number" or not BlockData.isFluid(bid) then
				local old = part:FindFirstChild("_McSlope")
				if old then old:Destroy() end
				tracked[part] = nil
				return
			end
			rebuildFluidVisual(part)
		elseif attrName == "FluidLevel" or attrName == "HNW" or attrName == "HNE" or attrName == "HSW" or attrName == "HSE" or attrName == "FlowX" or attrName == "FlowZ" then
			rebuildFluidVisual(part)
		end
	end)

	part.AncestryChanged:Connect(function(_, parent)
		if not parent then
			tracked[part] = nil
			boundParts[part] = nil
		end
	end)

	rebuildFluidVisual(part)
end

-- Scroll flowing water & lava textures smoothly each frame.
function FluidRenderer.step(now: number)
	for part, entry in tracked do
		if not part.Parent then
			tracked[part] = nil
			continue
		end
		local scrollV = (now * entry.flowSpeed) % BSIZE
		local driftU = if entry.isLava then math.sin(now * 1.3) * 0.15 else (math.sin(now * 1.8) * 0.08)
		for _, tex in entry.textures do
			if tex.Parent then
				if tex.Name == "_McFluidTex" then
					tex.OffsetStudsV = scrollV
					tex.OffsetStudsU = driftU
				else
					tex.OffsetStudsU = (now * entry.flowSpeed * 0.45) % BSIZE
					tex.OffsetStudsV = (now * entry.flowSpeed * 0.65) % BSIZE
				end
			end
		end
	end
end

return FluidRenderer
