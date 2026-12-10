--!strict

local classify = require("../src/client/gameplay/TouchGesture").classifyPending

assert(classify(1, 0.1, false) == "pending")
assert(classify(1, 0.1, true) == "tap")
assert(classify(1, 0.20, false) == "hold")
assert(classify(1, 0.20, true) == "cancel")
assert(classify(11, 0.05, false) == "drag")
assert(classify(11, 0.22, false) == "drag")
assert(classify(11, 0.22, true) == "drag")
