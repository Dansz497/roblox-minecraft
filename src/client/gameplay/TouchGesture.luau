--!strict

local TouchGesture = {}

local DRAG_DISTANCE = 10
local HOLD_TIME = 0.20

function TouchGesture.classifyPending(distance: number, elapsed: number, released: boolean): "drag" | "hold" | "tap" | "pending" | "cancel"
	if distance > DRAG_DISTANCE then
		return "drag"
	end
	if released then
		return if elapsed < HOLD_TIME then "tap" else "cancel"
	end
	return if elapsed >= HOLD_TIME then "hold" else "pending"
end

return TouchGesture
