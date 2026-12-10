--!strict
-- Minecraft 1.21.1 chat command suite (/gamemode, /tp, /give, /clear, /time, /weather, /effect, /xp,
-- /kill, /seed, /locate, /setblock, /fill, /summon, /gamerule, /help) via TextChatService & Chatted.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local AdminConfig = require(ReplicatedStorage.Shared.config.AdminConfig)
local CommandParser = require(ReplicatedStorage.Shared.config.CommandParser)
local McConstants = require(ReplicatedStorage.Shared.config.McConstants)
local MobManager = require(script.Parent.Parent.mobs.MobManager)
local PlayerStats = require(script.Parent.Parent.players.PlayerStats)
local Remotes = require(script.Parent.Parent.network.Remotes)
local ServerInventory = require(script.Parent.Parent.inventory.ServerInventory)
local StatusEffects = require(script.Parent.Parent.systems.StatusEffects)
local WorldApi = require(script.Parent.Parent.world.WorldApi)

local lastHandledAt: { [number]: { msg: string, t: number } } = {}

local TEXT_COMMANDS = {
	{ name = "GamemodeCommand", primary = "/gamemode", secondary = "/gm" },
	{ name = "TpCommand", primary = "/tp", secondary = "/teleport" },
	{ name = "GiveCommand", primary = "/give", secondary = "" },
	{ name = "ClearCommand", primary = "/clear", secondary = "" },
	{ name = "TimeCommand", primary = "/time", secondary = "" },
	{ name = "WeatherCommand", primary = "/weather", secondary = "" },
	{ name = "EffectCommand", primary = "/effect", secondary = "" },
	{ name = "XpCommand", primary = "/xp", secondary = "/experience" },
	{ name = "KillCommand", primary = "/kill", secondary = "" },
	{ name = "SeedCommand", primary = "/seed", secondary = "" },
	{ name = "LocateCommand", primary = "/locate", secondary = "" },
	{ name = "SetblockCommand", primary = "/setblock", secondary = "" },
	{ name = "FillCommand", primary = "/fill", secondary = "" },
	{ name = "SummonCommand", primary = "/summon", secondary = "" },
	{ name = "GameruleCommand", primary = "/gamerule", secondary = "" },
	{ name = "HelpCommand", primary = "/help", secondary = "" },
}

local function sendChat(player: Player, ok: boolean, message: string)
	Remotes.PauseSync:FireClient(player, {
		type = "SystemChat",
		ok = ok,
		message = message,
	})
end

local function findTargetPlayer(executor: Player, query: string?): Player?
	if not query or query == "" or query == "@s" then
		return executor
	end
	if query == "@p" then
		return executor
	end
	local lc = string.lower(query)
	for _, p in Players:GetPlayers() do
		if string.lower(p.Name) == lc or string.lower(p.DisplayName) == lc then
			return p
		end
	end
	for _, p in Players:GetPlayers() do
		if string.sub(string.lower(p.Name), 1, #lc) == lc or string.sub(string.lower(p.DisplayName), 1, #lc) == lc then
			return p
		end
	end
	return nil
end

local function findTargets(executor: Player, query: string?): { Player }
	if query == "@a" or query == "@e" then
		return Players:GetPlayers()
	end
	local single = findTargetPlayer(executor, query)
	return if single then { single } else {}
end

local function playerOriginBlock(player: Player): (number, number, number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return McConstants.studToBlock(root.Position.X, root.Position.Y, root.Position.Z)
	end
	return 0, 64, 0
end

local function applyGameModeToPlayer(target: Player, creative: boolean)
	target:SetAttribute("CreativeMode", creative)
	if creative then
		target:SetAttribute("Food", 20)
		target:SetAttribute("Saturation", 5)
		target:SetAttribute("Air", 300)
		local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health = hum.MaxHealth
		end
	end
end

local HANDLERS: { [string]: (sender: Player, parsed: CommandParser.ParsedCommand) -> (boolean, string) } = {}

HANDLERS.gamemode = function(sender, parsed)
	if parsed.isCreative == nil then
		return false, "Usage: /gamemode <survival|creative|s|c|0|1> [player]"
	end
	local target = findTargetPlayer(sender, parsed.targetQuery)
	if not target then
		return false, string.format("Player '%s' not found", tostring(parsed.targetQuery))
	end
	applyGameModeToPlayer(target, parsed.isCreative)
	local label = if parsed.isCreative then "Creative Mode" else "Survival Mode"
	if target ~= sender then
		sendChat(target, true, "Your game mode has been updated to " .. label)
		return true, string.format("Set %s's game mode to %s", target.DisplayName, label)
	end
	return true, "Set own game mode to " .. label
end

HANDLERS.tp = function(sender, parsed)
	local target = findTargetPlayer(sender, parsed.targetQuery)
	if not target then
		return false, "Target player not found"
	end
	local char = target.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not root then
		return false, "Target has no active character"
	end
	local destPos: Vector3
	if parsed.destQuery then
		local dst = findTargetPlayer(sender, parsed.destQuery)
		local dstRoot = dst and dst.Character and dst.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not dstRoot then
			return false, "Destination player not found"
		end
		destPos = dstRoot.Position + Vector3.new(0, 1.5, 0)
	elseif parsed.x and parsed.y and parsed.z then
		local ox, oy, oz = playerOriginBlock(target)
		local tx = CommandParser.resolveCoord(parsed.x, ox)
		local ty = math.clamp(CommandParser.resolveCoord(parsed.y, oy), 1, McConstants.CHUNK_HEIGHT - 2)
		local tz = CommandParser.resolveCoord(parsed.z, oz)
		WorldApi.ensureChunk(math.floor(tx / McConstants.CHUNK_SIZE), math.floor(tz / McConstants.CHUNK_SIZE))
		destPos = Vector3.new(McConstants.blockToStud(tx, ty, tz)) + Vector3.new(0, 1.5, 0)
	else
		return false, "Usage: /tp [target] <player | x y z>"
	end
	target:SetAttribute("ClearFallPeak", true)
	char:PivotTo(CFrame.new(destPos))
	return true, string.format("Teleported %s", target.DisplayName)
end

HANDLERS.give = function(sender, parsed)
	local targets = findTargets(sender, parsed.targetQuery)
	if #targets == 0 or not parsed.itemId then
		return false, "Target player or item not found"
	end
	local count = math.max(1, math.floor(parsed.count or 1))
	for _, p in targets do
		local rem = ServerInventory.giveItem(p, parsed.itemId, count)
		local given = count - rem
		if rem > 0 and p.Character and p.Character.PrimaryPart then
			ServerInventory.spawnDrop(p.Character.PrimaryPart.Position, parsed.itemId, rem)
		end
		if given > 0 then
			ServerInventory.sync(p)
		end
	end
	return true, string.format("Gave %d [%s]", count, tostring(parsed.itemName or parsed.itemId))
end

HANDLERS.clear = function(sender, parsed)
	local targets = findTargets(sender, parsed.targetQuery)
	if #targets == 0 then
		return false, "Target player not found"
	end
	local totalRemoved = 0
	for _, p in targets do
		local state = ServerInventory.getState(p)
		if state then
			local limit = parsed.maxCount or math.huge
			local removed = 0
			for idx, st in state.slots do
				if removed >= limit then break end
				if st and st.count > 0 and (not parsed.itemId or st.itemId == parsed.itemId) then
					local take = math.min(st.count, limit - removed)
					st.count -= take
					removed += take
					if st.count <= 0 then
						state.slots[idx] = nil
					end
				end
			end
			totalRemoved += removed
			ServerInventory.sync(p)
		end
	end
	return true, string.format("Cleared %d item(s)", totalRemoved)
end

HANDLERS.time = function(_sender, parsed)
	local sub = parsed.subcommand
	if sub == "set" and parsed.ticks then
		WorldApi.setDayTime(parsed.ticks)
		return true, string.format("Set the time to %d", WorldApi.getDayTime())
	elseif sub == "add" and parsed.ticks then
		WorldApi.setDayTime(WorldApi.getDayTime() + parsed.ticks)
		return true, string.format("Added %d ticks; time is %d", parsed.ticks, WorldApi.getDayTime())
	elseif sub == "query" then
		return true, string.format("The time is %d", WorldApi.getDayTime())
	end
	return false, "Usage: /time <set|add|query> <value>"
end

HANDLERS.weather = function(_sender, parsed)
	if not parsed.weather then
		return false, "Usage: /weather <clear|rain|thunder> [duration]"
	end
	local durTicks = if parsed.durationSec then math.floor(parsed.durationSec * 20) else nil
	WorldApi.setWeather(parsed.weather :: any, durTicks)
	return true, "Changing to " .. parsed.weather .. " weather"
end

HANDLERS.effect = function(sender, parsed)
	local targets = findTargets(sender, parsed.targetQuery)
	if #targets == 0 then
		return false, "Target player not found"
	end
	if parsed.subcommand == "clear" then
		for _, p in targets do
			StatusEffects.clear(p.Character, p)
		end
		return true, "Cleared all effects"
	elseif parsed.subcommand == "give" and parsed.effectId then
		local dur = math.max(1, parsed.durationSec or 30)
		local amp = math.max(0, math.floor(parsed.amplifier or 0))
		for _, p in targets do
			if p.Character then
				StatusEffects.apply(p.Character, parsed.effectId, dur, amp, false)
			end
		end
		return true, string.format("Applied %s %d for %ds", parsed.effectId, amp + 1, dur)
	end
	return false, "Usage: /effect <give|clear> ..."
end

HANDLERS.xp = function(sender, parsed)
	local targets = findTargets(sender, parsed.targetQuery)
	if #targets == 0 then
		return false, "Target player not found"
	end
	local sub = parsed.subcommand or "add"
	local unit = parsed.xpUnit or "points"
	if sub == "query" then
		local t = targets[1]
		local val = if unit == "levels" then (tonumber(t:GetAttribute("XpLevel")) or 0) else (tonumber(t:GetAttribute("Score")) or 0)
		return true, string.format("%s has %d %s", t.DisplayName, val, unit)
	end
	local amt = math.floor(parsed.amount or 0)
	for _, p in targets do
		if sub == "set" then
			if unit == "levels" then
				p:SetAttribute("XpLevel", math.max(0, amt))
				p:SetAttribute("XpProgress", 0)
			else
				p:SetAttribute("XpLevel", 0)
				p:SetAttribute("XpProgress", 0)
				if amt > 0 then PlayerStats.giveXp(p, amt) end
			end
		else
			if unit == "levels" then
				local cur = tonumber(p:GetAttribute("XpLevel")) or 0
				p:SetAttribute("XpLevel", math.max(0, cur + amt))
			else
				PlayerStats.giveXp(p, amt)
			end
		end
	end
	return true, string.format("Updated experience (%d %s)", amt, unit)
end

HANDLERS.kill = function(sender, parsed)
	if parsed.targetQuery == "@e" then
		local killed = 0
		local mobs = workspace:FindFirstChild("Mobs")
		if mobs then
			for _, m in mobs:GetChildren() do
				local h = m:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 then
					h.Health = 0
					killed += 1
				end
			end
		end
		return true, string.format("Killed %d entities", killed)
	end
	local targets = findTargets(sender, parsed.targetQuery)
	if #targets == 0 then
		return false, "Target not found"
	end
	for _, p in targets do
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if h and h.Health > 0 then
			PlayerStats.applyDamage(p, 10000, true, nil, "generic")
		end
	end
	return true, string.format("Killed %d player(s)", #targets)
end

HANDLERS.seed = function(sender, _parsed)
	local wid = sender:GetAttribute("ActiveWorldId")
	local lw = if type(wid) == "string" and wid ~= "" then WorldApi.getLoadedWorld(wid) else nil
	local seedVal = if lw then lw.seed else 133742
	return true, string.format("Seed: [%d]", seedVal)
end

HANDLERS.locate = function(sender, parsed)
	if not parsed.locateKind or not parsed.locateName then
		return false, "Usage: /locate <structure|biome> <name>"
	end
	return WorldApi.locateStructureOrBiome(sender, parsed.locateKind, parsed.locateName)
end

HANDLERS.setblock = function(sender, parsed)
	if not (parsed.x and parsed.y and parsed.z and parsed.blockId) then
		return false, "Usage: /setblock <x> <y> <z> <block>"
	end
	local ox, oy, oz = playerOriginBlock(sender)
	local bx = CommandParser.resolveCoord(parsed.x, ox)
	local by = math.clamp(CommandParser.resolveCoord(parsed.y, oy), 1, McConstants.CHUNK_HEIGHT - 1)
	local bz = CommandParser.resolveCoord(parsed.z, oz)
	WorldApi.ensureChunk(math.floor(bx / McConstants.CHUNK_SIZE), math.floor(bz / McConstants.CHUNK_SIZE))
	WorldApi.setBlock(bx, by, bz, parsed.blockId)
	return true, string.format("Changed block at %d %d %d to %s", bx, by, bz, tostring(parsed.blockName or parsed.blockId))
end

HANDLERS.fill = function(sender, parsed)
	if not (parsed.x1 and parsed.y1 and parsed.z1 and parsed.x2 and parsed.y2 and parsed.z2 and parsed.blockId) then
		return false, "Usage: /fill <x1> <y1> <z1> <x2> <y2> <z2> <block>"
	end
	local ox, oy, oz = playerOriginBlock(sender)
	local ax = CommandParser.resolveCoord(parsed.x1, ox)
	local ay = math.clamp(CommandParser.resolveCoord(parsed.y1, oy), 1, McConstants.CHUNK_HEIGHT - 1)
	local az = CommandParser.resolveCoord(parsed.z1, oz)
	local bx = CommandParser.resolveCoord(parsed.x2, ox)
	local by = math.clamp(CommandParser.resolveCoord(parsed.y2, oy), 1, McConstants.CHUNK_HEIGHT - 1)
	local bz = CommandParser.resolveCoord(parsed.z2, oz)
	local minX, maxX = math.min(ax, bx), math.max(ax, bx)
	local minY, maxY = math.min(ay, by), math.max(ay, by)
	local minZ, maxZ = math.min(az, bz), math.max(az, bz)
	local vol = (maxX - minX + 1) * (maxY - minY + 1) * (maxZ - minZ + 1)
	if vol > 32768 then
		return false, string.format("Too many blocks in area (%d > 32768)", vol)
	end
	for z = minZ, maxZ do
		for x = minX, maxX do
			WorldApi.ensureChunk(math.floor(x / McConstants.CHUNK_SIZE), math.floor(z / McConstants.CHUNK_SIZE))
			for y = minY, maxY do
				WorldApi.setBlock(x, y, z, parsed.blockId)
			end
		end
	end
	return true, string.format("Successfully filled %d block(s)", vol)
end

HANDLERS.summon = function(sender, parsed)
	if not parsed.mobKind then
		return false, "Usage: /summon <mob> [x y z]"
	end
	local ox, oy, oz = playerOriginBlock(sender)
	local bx = if parsed.x then CommandParser.resolveCoord(parsed.x, ox) else ox
	local by = math.clamp(if parsed.y then CommandParser.resolveCoord(parsed.y, oy) else oy, 1, McConstants.CHUNK_HEIGHT - 2)
	local bz = if parsed.z then CommandParser.resolveCoord(parsed.z, oz) else oz
	local pos = Vector3.new(McConstants.blockToStud(bx, by, bz))
	local m = MobManager.spawnMob(parsed.mobKind, pos)
	if not m then
		return false, "Failed to summon mob: " .. parsed.mobKind
	end
	return true, string.format("Summoned new %s", parsed.mobKind)
end

HANDLERS.gamerule = function(_sender, parsed)
	if not parsed.rule then
		return false, "Usage: /gamerule <keepInventory|doDaylightCycle|mobGriefing|doWeatherCycle> [true|false]"
	end
	local attr = "GameRule_" .. parsed.rule
	if parsed.ruleValue == nil then
		local cur = workspace:GetAttribute(attr)
		return true, string.format("Gamerule %s is currently set to: %s", parsed.rule, tostring(if cur == nil then (parsed.rule ~= "keepInventory") else cur))
	end
	workspace:SetAttribute(attr, parsed.ruleValue)
	return true, string.format("Gamerule %s has been updated to %s", parsed.rule, tostring(parsed.ruleValue))
end

HANDLERS.help = function(_sender, parsed)
	return true, parsed.helpText or CommandParser.getHelpUsage()
end

local function handleChatMessage(sender: Player, rawMsg: string)
	local parsed = CommandParser.parse(rawMsg)
	if not parsed then
		return
	end
	local now = os.clock()
	local prev = lastHandledAt[sender.UserId]
	if prev and prev.msg == rawMsg and (now - prev.t) < 0.35 then
		return
	end
	lastHandledAt[sender.UserId] = { msg = rawMsg, t = now }

	if not parsed.ok or not parsed.cmd then
		sendChat(sender, false, parsed.errorMsg or "Invalid command syntax")
		return
	end

	if parsed.cmd ~= "help" and parsed.cmd ~= "seed" and not AdminConfig.isAdminUserId(sender.UserId) then
		sendChat(sender, false, "No permission for /" .. parsed.cmd .. " (admin only)")
		return
	end

	local fn = HANDLERS[parsed.cmd]
	if not fn then
		sendChat(sender, false, "Unknown command: /" .. parsed.cmd)
		return
	end
	local ok, reply = fn(sender, parsed)
	sendChat(sender, ok, reply)
end

for _, spec in TEXT_COMMANDS do
	local existing = TextChatService:FindFirstChild(spec.name)
	local cmd: TextChatCommand
	if existing and existing:IsA("TextChatCommand") then
		cmd = existing
	else
		cmd = Instance.new("TextChatCommand")
		cmd.Name = spec.name
		cmd.PrimaryAlias = spec.primary
		if spec.secondary ~= "" then
			cmd.SecondaryAlias = spec.secondary
		end
		cmd.Enabled = true
		cmd.AutocompleteVisible = true
		cmd.Parent = TextChatService
	end
	cmd.Triggered:Connect(function(textSource: TextSource, unfilteredText: string)
		local player = Players:GetPlayerByUserId(textSource.UserId)
		if player then
			handleChatMessage(player, unfilteredText)
		end
	end)
end

Players.PlayerAdded:Connect(function(player)
	player.Chatted:Connect(function(msg)
		handleChatMessage(player, msg)
	end)
end)

for _, player in Players:GetPlayers() do
	player.Chatted:Connect(function(msg)
		handleChatMessage(player, msg)
	end)
end

Players.PlayerRemoving:Connect(function(player)
	lastHandledAt[player.UserId] = nil
end)
