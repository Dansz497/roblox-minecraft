--!strict
-- Shared helper for resolving Minecraft non-full-cube block variants, rotations, and colliders.
local McConstants = require(script.Parent.Parent.config.McConstants)
local TexPackBlockShapes = require(script.Parent.generated.TexPackBlockShapes)

local BlockShapeUtil = {}

local BSIZE = McConstants.BLOCK_SIZE
local VOXEL_TO_STUD = BSIZE / 16
local HALF_B = BSIZE * 0.5

local YAW_BY_FACING: { [string]: number } = {
	north = 0,
	east = -math.pi * 0.5,
	south = math.pi,
	west = math.pi * 0.5,
}
BlockShapeUtil.YAW_BY_FACING = YAW_BY_FACING

local SIDE_BITS: { { bit: number, yaw: number } } = {
	{ bit = 1, yaw = 0 }, -- north (-Z)
	{ bit = 2, yaw = -math.pi * 0.5 }, -- east (+X)
	{ bit = 4, yaw = math.pi }, -- south (+Z)
	{ bit = 8, yaw = math.pi * 0.5 }, -- west (-X)
}
BlockShapeUtil.SIDE_BITS = SIDE_BITS

function BlockShapeUtil.getShape(blockId: number): TexPackBlockShapes.BlockShapeDef?
	return TexPackBlockShapes.SHAPES[blockId]
end

function BlockShapeUtil.getTemplate(tmplId: number): TexPackBlockShapes.ShapeTemplate?
	return TexPackBlockShapes.TEMPLATES[tmplId]
end

function BlockShapeUtil.resolveTemplate(
	shape: TexPackBlockShapes.BlockShapeDef,
	face: string?,
	half: string?,
	lit: boolean?
): (number, TexPackBlockShapes.ShapeTemplate?)
	local tid = shape.t
	if shape.wt and face == "wall" then
		tid = shape.wt
	elseif shape.ul and lit == false then
		tid = shape.ul
	elseif shape.tt and half == "top" then
		tid = shape.tt
	end
	return tid, TexPackBlockShapes.TEMPLATES[tid]
end

function BlockShapeUtil.getShapeRotation(
	kind: string,
	hasWallTorch: boolean,
	facing: string?,
	face: string?,
	axis: string?
): CFrame
	local f = facing or "north"
	local yaw = YAW_BY_FACING[f] or 0
	if hasWallTorch then
		if face == "wall" then
			return CFrame.Angles(0, yaw, 0)
		end
		return CFrame.identity
	end
	if kind == "horiz" or kind == "half_horiz" then
		return CFrame.Angles(0, yaw, 0)
	elseif kind == "axis" then
		if axis == "x" then
			return CFrame.Angles(0, 0, math.pi * 0.5)
		elseif axis == "z" then
			return CFrame.Angles(-math.pi * 0.5, 0, 0)
		end
		return CFrame.identity
	elseif kind == "face" then
		if face == "ceiling" then
			return CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, math.pi)
		elseif face == "wall" then
			return CFrame.Angles(0, yaw, 0) * CFrame.Angles(-math.pi * 0.5, 0, 0)
		end
		return CFrame.Angles(0, yaw, 0)
	elseif kind == "6dir" then
		if f == "down" then
			return CFrame.Angles(math.pi, 0, 0)
		elseif f == "up" or f == "" then
			return CFrame.identity
		end
		return CFrame.Angles(0, yaw, 0) * CFrame.Angles(-math.pi * 0.5, 0, 0)
	end
	return CFrame.identity
end

local function expandBoundsWithBox(
	bounds: { number },
	cf: CFrame,
	minX: number,
	minY: number,
	minZ: number,
	maxX: number,
	maxY: number,
	maxZ: number
): (number, number, number, number, number, number)
	local b = bounds
	local x0 = (b[1] - 8) * VOXEL_TO_STUD
	local y0 = (b[2] - 8) * VOXEL_TO_STUD
	local z0 = (b[3] - 8) * VOXEL_TO_STUD
	local x1 = (b[4] - 8) * VOXEL_TO_STUD
	local y1 = (b[5] - 8) * VOXEL_TO_STUD
	local z1 = (b[6] - 8) * VOXEL_TO_STUD

	for _, vx in { x0, x1 } do
		for _, vy in { y0, y1 } do
			for _, vz in { z0, z1 } do
				local p = cf:PointToWorldSpace(Vector3.new(vx, vy, vz))
				if p.X < minX then minX = p.X end
				if p.Y < minY then minY = p.Y end
				if p.Z < minZ then minZ = p.Z end
				if p.X > maxX then maxX = p.X end
				if p.Y > maxY then maxY = p.Y end
				if p.Z > maxZ then maxZ = p.Z end
			end
		end
	end
	return minX, minY, minZ, maxX, maxY, maxZ
end

local function clampThinAxis(lo: number, hi: number, minSpan: number): (number, number)
	local span = hi - lo
	if span >= minSpan then
		return lo, hi
	end
	local grow = minSpan - span
	if lo <= -HALF_B + 0.08 then
		return lo, lo + minSpan
	elseif hi >= HALF_B - 0.08 then
		return hi - minSpan, hi
	end
	return lo - grow * 0.5, hi + grow * 0.5
end

export type WorldCollisionBox = {
	size: Vector3,
	cframe: CFrame,
}

local function colliderFromBounds(bounds: { number }, cf: CFrame): WorldCollisionBox
	local minX, minY, minZ, maxX, maxY, maxZ =
		expandBoundsWithBox(bounds, cf, math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge)
	minX, maxX = clampThinAxis(minX, maxX, 0.22)
	minY, maxY = clampThinAxis(minY, maxY, 0.22)
	minZ, maxZ = clampThinAxis(minZ, maxZ, 0.22)
	return {
		size = Vector3.new(maxX - minX, maxY - minY, maxZ - minZ),
		cframe = CFrame.new((minX + maxX) * 0.5, (minY + maxY) * 0.5, (minZ + maxZ) * 0.5),
	}
end

function BlockShapeUtil.computeWorldCollider(
	blockId: number,
	facing: string?,
	half: string?,
	face: string?,
	axis: string?,
	lit: boolean?,
	connectMask: number?
): (Vector3, Vector3)
	local shape = TexPackBlockShapes.SHAPES[blockId]
	if not shape then
		return Vector3.new(BSIZE, BSIZE, BSIZE), Vector3.zero
	end
	local _, tmpl = BlockShapeUtil.resolveTemplate(shape, face, half, lit)
	if not tmpl then
		return Vector3.new(BSIZE, BSIZE, BSIZE), Vector3.zero
	end

	local rotCF = BlockShapeUtil.getShapeRotation(shape.k, shape.wt ~= nil, facing, face, axis)
	local minX, minY, minZ, maxX, maxY, maxZ =
		expandBoundsWithBox(tmpl.b, rotCF, math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge)

	local mask = connectMask or 0
	if shape.side and mask > 0 then
		local sideTmpl = TexPackBlockShapes.TEMPLATES[shape.side]
		if sideTmpl then
			for _, sb in SIDE_BITS do
				if bit32.btest(mask, sb.bit) then
					minX, minY, minZ, maxX, maxY, maxZ = expandBoundsWithBox(
						sideTmpl.b,
						CFrame.Angles(0, sb.yaw, 0),
						minX, minY, minZ, maxX, maxY, maxZ
					)
				end
			end
		end
	end

	minX, maxX = clampThinAxis(minX, maxX, 0.22)
	minY, maxY = clampThinAxis(minY, maxY, 0.22)
	minZ, maxZ = clampThinAxis(minZ, maxZ, 0.22)

	local size = Vector3.new(maxX - minX, maxY - minY, maxZ - minZ)
	local offset = Vector3.new((minX + maxX) * 0.5, (minY + maxY) * 0.5, (minZ + maxZ) * 0.5)
	return size, offset
end

function BlockShapeUtil.computeWorldCollisionBoxes(
	blockId: number,
	facing: string?,
	half: string?,
	face: string?,
	axis: string?,
	lit: boolean?,
	connectMask: number?
): { WorldCollisionBox }
	local shape = TexPackBlockShapes.SHAPES[blockId]
	if shape then
		local _, tmpl = BlockShapeUtil.resolveTemplate(shape, face, half, lit)
		if tmpl then
			local rotCF = BlockShapeUtil.getShapeRotation(shape.k, shape.wt ~= nil, facing, face, axis)
			local mask = connectMask or 0
			if shape.side and mask > 0 then
				local out: { WorldCollisionBox } = { colliderFromBounds(tmpl.b, rotCF) }
				local sideTmpl = TexPackBlockShapes.TEMPLATES[shape.side]
				if sideTmpl then
					for _, sb in SIDE_BITS do
						if bit32.btest(mask, sb.bit) then
							table.insert(out, colliderFromBounds(sideTmpl.b, CFrame.Angles(0, sb.yaw, 0)))
						end
					end
				end
				return out
			elseif shape.k == "half_horiz" and #tmpl.boxes >= 2 then
				local out: { WorldCollisionBox } = {}
				for _, box in tmpl.boxes do
					local f, t = box.f, box.t
					if not box.r and t[1] - f[1] >= 0.4 and t[2] - f[2] >= 0.4 and t[3] - f[3] >= 0.4 then
						table.insert(out, colliderFromBounds({ f[1], f[2], f[3], t[1], t[2], t[3] }, rotCF))
					end
				end
				if #out > 0 then
					return out
				end
			end
		end
	end

	local size, offset = BlockShapeUtil.computeWorldCollider(blockId, facing, half, face, axis, lit, connectMask)
	return { { size = size, cframe = CFrame.new(offset) } }
end

return BlockShapeUtil
