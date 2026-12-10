--!strict

local ChestLid = {}

function ChestLid.supports(blockId: number): boolean
	return blockId == 1160 or blockId == 1324 or blockId == 1391
end

function ChestLid.step(openness: number, open: boolean, dt: number): number
	-- Java advances 0.1 per tick at 20 ticks per second.
	return math.clamp(openness + (if open then 2 else -2) * dt, 0, 1)
end

function ChestLid.angle(openness: number): number
	return (1 - (1 - openness) ^ 3) * (math.pi / 2)
end

return ChestLid
