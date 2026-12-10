--!strict
-- Pure Luau corner height & flow vector math from Minecraft 1.21.1 LiquidBlockRenderer + FlowingFluid.
local FluidGeometry = {}

export type FluidSampler = (bx: number, by: number, bz: number) -> (number, number)
export type SolidSampler = (bx: number, by: number, bz: number) -> boolean

function FluidGeometry.getOwnHeight(level: number): number
	if level >= 8 then
		return 8 / 9
	end
	return math.max(1 / 9, (8 - level) / 9)
end

local function sampleHeight(
	fluidId: number,
	getFluidAt: FluidSampler,
	isSolidAt: SolidSampler,
	bx: number,
	by: number,
	bz: number
): number
	local id, lvl = getFluidAt(bx, by, bz)
	if id == fluidId then
		local aboveId = getFluidAt(bx, by + 1, bz)
		if aboveId == fluidId then
			return 1.0
		end
		return FluidGeometry.getOwnHeight(lvl)
	end
	return if not isSolidAt(bx, by, bz) then 0.0 else -1.0
end

local function calcAverageHeight(
	fluidId: number,
	getFluidAt: FluidSampler,
	isSolidAt: SolidSampler,
	centerH: number,
	hA: number,
	hB: number,
	diagX: number,
	by: number,
	diagZ: number
): number
	if hA >= 1.0 or hB >= 1.0 then
		return 1.0
	end
	local sum = 0
	local weight = 0
	local function addWeighted(h: number)
		if h >= 0.8 then
			sum += h * 10.0
			weight += 10.0
		elseif h >= 0.0 then
			sum += h
			weight += 1.0
		end
	end

	if hA > 0.0 or hB > 0.0 then
		local diagH = sampleHeight(fluidId, getFluidAt, isSolidAt, diagX, by, diagZ)
		if diagH >= 1.0 then
			return 1.0
		end
		addWeighted(diagH)
	end

	addWeighted(centerH)
	addWeighted(hA)
	addWeighted(hB)
	return if weight > 0 then (sum / weight) else centerH
end

-- Returns (hNW, hNE, hSW, hSE) in normalized [0..1] block-height units.
function FluidGeometry.computeCornerHeights(
	fluidId: number,
	getFluidAt: FluidSampler,
	isSolidAt: SolidSampler,
	bx: number,
	by: number,
	bz: number
): (number, number, number, number)
	local centerH = sampleHeight(fluidId, getFluidAt, isSolidAt, bx, by, bz)
	if centerH >= 1.0 then
		return 1.0, 1.0, 1.0, 1.0
	end
	local hN = sampleHeight(fluidId, getFluidAt, isSolidAt, bx, by, bz - 1)
	local hS = sampleHeight(fluidId, getFluidAt, isSolidAt, bx, by, bz + 1)
	local hW = sampleHeight(fluidId, getFluidAt, isSolidAt, bx - 1, by, bz)
	local hE = sampleHeight(fluidId, getFluidAt, isSolidAt, bx + 1, by, bz)

	local hNW = calcAverageHeight(fluidId, getFluidAt, isSolidAt, centerH, hN, hW, bx - 1, by, bz - 1)
	local hNE = calcAverageHeight(fluidId, getFluidAt, isSolidAt, centerH, hN, hE, bx + 1, by, bz - 1)
	local hSW = calcAverageHeight(fluidId, getFluidAt, isSolidAt, centerH, hS, hW, bx - 1, by, bz + 1)
	local hSE = calcAverageHeight(fluidId, getFluidAt, isSolidAt, centerH, hS, hE, bx + 1, by, bz + 1)
	return hNW, hNE, hSW, hSE
end

local DIRS = {
	{ 0, -1 },
	{ 0, 1 },
	{ -1, 0 },
	{ 1, 0 },
}

-- Returns normalized flow vector (fx, fy, fz) matching FlowingFluid.getFlow.
function FluidGeometry.computeFlowVector(
	fluidId: number,
	level: number,
	getFluidAt: FluidSampler,
	isSolidAt: SolidSampler,
	bx: number,
	by: number,
	bz: number
): (number, number, number)
	local ownH = FluidGeometry.getOwnHeight(level)
	local fx, fz = 0, 0

	for _, d in DIRS do
		local nx, nz = bx + d[1], bz + d[2]
		local nid, nlvl = getFluidAt(nx, by, nz)
		if nid == 0 or nid == fluidId then
			local nH = if nid == fluidId then FluidGeometry.getOwnHeight(nlvl) else 0
			local diff = 0
			if nH == 0 then
				if not isSolidAt(nx, by, nz) then
					local belowId, belowLvl = getFluidAt(nx, by - 1, nz)
					if belowId == fluidId then
						local bH = FluidGeometry.getOwnHeight(belowLvl)
						if bH > 0 then
							diff = ownH - (bH - 8 / 9)
						end
					end
				end
			elseif nH > 0 then
				diff = ownH - nH
			end
			if diff ~= 0 then
				fx += d[1] * diff
				fz += d[2] * diff
			end
		end
	end

	local fy = 0
	if level >= 8 then
		for _, d in DIRS do
			local nx, nz = bx + d[1], bz + d[2]
			if isSolidAt(nx, by, nz) or isSolidAt(nx, by + 1, nz) then
				local mag = math.sqrt(fx * fx + fz * fz)
				if mag > 1e-4 then
					fx /= mag
					fz /= mag
				end
				fy = -6.0
				break
			end
		end
	end

	local mag3 = math.sqrt(fx * fx + fy * fy + fz * fz)
	if mag3 > 1e-4 then
		return fx / mag3, fy / mag3, fz / mag3
	end
	return 0, 0, 0
end

return FluidGeometry
