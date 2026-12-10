--!strict
--[[
	Client loading state coordinator modeled after Minecraft 1.21.1 loading screens:
	- LoadingOverlay ("splash"): CylorStudio crimson backdrop + smoothed progress bar
	- LevelLoadingScreen ("chunks"): 12-color chunk status grid + percentage
	- ReceivingLevelScreen ("terrain"): portal/menu backdrop + "Loading terrain..."
	- GenericMessageScreen / LoadingDotsWidget ("dots"): title + 300ms animated dots
	- ProgressScreen ("progress"): stage header + subtitle + completion bar
]]

local InventoryState = require(script.Parent.InventoryState)

export type LoadingMode = "splash" | "chunks" | "terrain" | "dots" | "progress"
export type TransitionReason = "NORMAL" | "NETHER_PORTAL" | "END_PORTAL"

export type LoadingOptions = {
	mode: LoadingMode,
	title: string?,
	subtitle: string?,
	progress: number?,
	percentage: number?,
	reason: TransitionReason?,
	priority: number?,
	minDuration: number?,
	timeout: number?,
	blocking: boolean?,
}

export type LoadingEntry = {
	id: string,
	mode: LoadingMode,
	title: string,
	subtitle: string,
	progress: number?,
	percentage: number?,
	reason: TransitionReason,
	priority: number,
	startedAt: number,
	minDuration: number,
	timeout: number,
	blocking: boolean,
	finishingAt: number?,
}

local DEFAULT_PRIORITY: { [LoadingMode]: number } = {
	splash = 100,
	chunks = 80,
	terrain = 70,
	progress = 60,
	dots = 50,
}

local DEFAULT_TITLES: { [LoadingMode]: string } = {
	splash = "CylorStudio",
	chunks = "Loading world",
	terrain = "Loading terrain...",
	progress = "Working...",
	dots = "Loading...",
}

-- Minecraft 1.21.1 ChunkStatus colors from LevelLoadingScreen.java
local CHUNK_STATUS_COLORS: { Color3 } = {
	Color3.fromRGB(84, 84, 84), -- EMPTY (5526612)
	Color3.fromRGB(153, 153, 153), -- STRUCTURE_STARTS (10066329)
	Color3.fromRGB(95, 97, 145), -- STRUCTURE_REFERENCES (6250897)
	Color3.fromRGB(128, 178, 82), -- BIOMES (8434258)
	Color3.fromRGB(209, 209, 209), -- NOISE (13750737)
	Color3.fromRGB(114, 104, 9), -- SURFACE (7497737)
	Color3.fromRGB(48, 53, 114), -- CARVERS (3159410)
	Color3.fromRGB(33, 198, 0), -- FEATURES (2213376)
	Color3.fromRGB(204, 204, 204), -- INITIALIZE_LIGHT (13421772)
	Color3.fromRGB(255, 224, 160), -- LIGHT (16769184)
	Color3.fromRGB(242, 96, 96), -- SPAWN (15884384)
	Color3.fromRGB(255, 255, 255), -- FULL (16777215)
}

local LoadingState = {}
LoadingState.CHUNK_STATUS_COLORS = CHUNK_STATUS_COLORS
LoadingState.SPLASH_BG_COLOR = Color3.fromRGB(239, 50, 61)
LoadingState.DOTS_GRAY_COLOR = Color3.fromRGB(128, 128, 128)
LoadingState.SPLASH_FADE_IN_SEC = 0.5
LoadingState.SPLASH_FADE_OUT_SEC = 1.0

local activeOps: { [string]: LoadingEntry } = {}
local finishedOnce: { [string]: boolean } = {}
local listeners: { [number]: () -> () } = {}
local nextListenerId = 1

local function clamp01(value: number): number
	if value < 0 then
		return 0
	end
	if value > 1 then
		return 1
	end
	return value
end

local function isAnyBlocking(): boolean
	for _, entry in pairs(activeOps) do
		if entry.blocking then
			return true
		end
	end
	return false
end

local function notify(): ()
	InventoryState.setLoadingOpen(isAnyBlocking())
	for _, cb in pairs(listeners) do
		cb()
	end
end

--[[
	Subscribe to loading state transitions. Returns an unsubscribe function.
]]
function LoadingState.onChanged(callback: () -> ()): () -> ()
	local id = nextListenerId
	nextListenerId += 1
	listeners[id] = callback
	return function()
		listeners[id] = nil
	end
end

--[[
	Begin or replace a keyed loading operation.
]]
function LoadingState.begin(id: string, opts: LoadingOptions): LoadingEntry
	local now = os.clock()
	local mode = opts.mode
	local progress = if opts.progress ~= nil then clamp01(opts.progress) else nil
	local percentage = if opts.percentage ~= nil
		then math.clamp(math.round(opts.percentage), 0, 100)
		elseif progress ~= nil then math.clamp(math.round(progress * 100), 0, 100)
		else nil

	local entry: LoadingEntry = {
		id = id,
		mode = mode,
		title = opts.title or DEFAULT_TITLES[mode],
		subtitle = opts.subtitle or "",
		progress = progress,
		percentage = percentage,
		reason = opts.reason or "NORMAL",
		priority = opts.priority or DEFAULT_PRIORITY[mode],
		startedAt = now,
		minDuration = opts.minDuration or 0,
		timeout = opts.timeout or 12,
		blocking = if opts.blocking ~= nil then opts.blocking else true,
		finishingAt = nil,
	}
	activeOps[id] = entry
	notify()
	return entry
end

--[[
	Update fields of an active loading operation without resetting startedAt.
]]
function LoadingState.update(id: string, patch: {
	mode: LoadingMode?,
	title: string?,
	subtitle: string?,
	progress: number?,
	percentage: number?,
	reason: TransitionReason?,
}): ()
	local entry = activeOps[id]
	if not entry then
		return
	end
	if patch.mode then
		entry.mode = patch.mode
		entry.priority = DEFAULT_PRIORITY[patch.mode]
	end
	if patch.title ~= nil then
		entry.title = patch.title
	end
	if patch.subtitle ~= nil then
		entry.subtitle = patch.subtitle
	end
	if patch.progress ~= nil then
		entry.progress = clamp01(patch.progress)
		if patch.percentage == nil then
			entry.percentage = math.clamp(math.round(entry.progress * 100), 0, 100)
		end
	end
	if patch.percentage ~= nil then
		entry.percentage = math.clamp(math.round(patch.percentage), 0, 100)
		if patch.progress == nil then
			entry.progress = clamp01((entry.percentage :: number) / 100)
		end
	end
	if patch.reason then
		entry.reason = patch.reason
	end
	entry.finishingAt = nil
	notify()
end

--[[
	Finish a keyed operation, respecting minDuration unless immediate is true.
]]
function LoadingState.finish(id: string, immediate: boolean?): ()
	finishedOnce[id] = true
	local entry = activeOps[id]
	if not entry then
		return
	end
	local now = os.clock()
	local minEnd = entry.startedAt + entry.minDuration
	if immediate or now >= minEnd then
		activeOps[id] = nil
	else
		entry.finishingAt = minEnd
	end
	notify()
end

--[[
	Return true once finish(id) has been called at least once for id.
]]
function LoadingState.hasFinished(id: string): boolean
	return finishedOnce[id] == true
end

--[[
	Return true if operation id is currently active.
]]
function LoadingState.isActive(id: string): boolean
	return activeOps[id] ~= nil
end

--[[
	Expire timed-out or completed minDuration operations; returns true if anything changed.
]]
function LoadingState.step(nowOverride: number?): boolean
	local now = nowOverride or os.clock()
	local changed = false
	for id, entry in pairs(activeOps) do
		local expired = now >= (entry.startedAt + entry.timeout)
		local deferredDone = entry.finishingAt ~= nil and now >= (entry.finishingAt :: number)
		if expired or deferredDone then
			activeOps[id] = nil
			changed = true
		end
	end
	if changed then
		notify()
	end
	return changed
end

--[[
	Return the highest-priority currently active loading entry, or nil.
]]
function LoadingState.getActive(): LoadingEntry?
	local best: LoadingEntry? = nil
	for _, entry in pairs(activeOps) do
		if not best then
			best = entry
		elseif entry.priority > best.priority then
			best = entry
		elseif entry.priority == best.priority and entry.startedAt > best.startedAt then
			best = entry
		end
	end
	return best
end

--[[
	Smooth bar progress using LoadingOverlay.java EMA coefficient (0.95 / 0.05).
]]
function LoadingState.stepSmoothedProgress(current: number, target: number, dt: number): number
	local clampedTarget = clamp01(target)
	local clampedCurrent = clamp01(current)
	local scaledRate = 1 - math.pow(0.95, math.max(dt, 0) * 60)
	return clamp01(clampedCurrent * (1 - scaledRate) + clampedTarget * scaledRate)
end

return LoadingState
