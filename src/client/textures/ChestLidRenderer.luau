--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ChestLid = require(ReplicatedStorage.Shared.data.ChestLid)

type Rig = {
	hinge: CFrame,
	lid: BasePart,
	lidOffset: CFrame,
	latch: BasePart,
	latchOffset: CFrame,
	openness: number,
}

local rigs: { [BasePart]: Rig } = {}
local moving: { [BasePart]: boolean } = {}
local ChestLidRenderer = {}

local function pose(rig: Rig)
	local hinge = rig.hinge * CFrame.Angles(ChestLid.angle(rig.openness), 0, 0)
	rig.lid.CFrame = hinge * rig.lidOffset
	rig.latch.CFrame = hinge * rig.latchOffset
end

function ChestLidRenderer.bind(part: BasePart, voxelFacing: CFrame, unit: number)
	-- The chest shape emitter writes the base, lid, and latch in that order.
	local lid = part:FindFirstChild("_McShape_2")
	local latch = part:FindFirstChild("_McShape_3")
	if not (lid and lid:IsA("BasePart") and latch and latch:IsA("BasePart")) then return end

	local previous = rigs[part]
	local open = part:GetAttribute("ChestLidOpen") == true
	local hinge = voxelFacing * CFrame.new(0, unit, 7 * unit)
	local rig: Rig = {
		hinge = hinge,
		lid = lid,
		lidOffset = hinge:ToObjectSpace(lid.CFrame),
		latch = latch,
		latchOffset = hinge:ToObjectSpace(latch.CFrame),
		openness = if previous then previous.openness elseif open then 1 else 0,
	}
	rigs[part] = rig
	pose(rig)
	if not previous then
		part:GetAttributeChangedSignal("ChestLidOpen"):Connect(function()
			moving[part] = true
		end)
		part.Destroying:Once(function()
			rigs[part] = nil
			moving[part] = nil
		end)
	end
end

function ChestLidRenderer.step(dt: number)
	for part in moving do
		local rig = rigs[part]
		if not rig or not rig.lid.Parent or not rig.latch.Parent then
			moving[part] = nil
			continue
		end
		local open = part:GetAttribute("ChestLidOpen") == true
		rig.openness = ChestLid.step(rig.openness, open, dt)
		pose(rig)
		if rig.openness == (if open then 1 else 0) then
			moving[part] = nil
		end
	end
end

return ChestLidRenderer
