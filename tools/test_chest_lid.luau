--!strict

local ChestLid = require("../src/shared/data/ChestLid")

local function near(actual: number, expected: number)
	assert(math.abs(actual - expected) < 1e-9, string.format("Expected %f, got %f", expected, actual))
end

assert(ChestLid.supports(1160) and ChestLid.supports(1324) and ChestLid.supports(1391))
assert(not ChestLid.supports(1754))
near(ChestLid.step(0, true, 0.05), 0.1)
near(ChestLid.step(0, true, 0.5), 1)
near(ChestLid.step(1, false, 0.5), 0)
near(ChestLid.step(ChestLid.step(0, true, 0.2), false, 0.1), 0.2)
near(ChestLid.angle(0), 0)
near(ChestLid.angle(0.5), 0.875 * math.pi / 2)
near(ChestLid.angle(1), math.pi / 2)
