--!strict
-- Pure Luau command parser for Minecraft 1.21.1 chat commands.
-- Supports relative coordinates (~), item/block/mob/effect resolution, and structured error messages.

local GameModeUtils = require(script.Parent.GameModeUtils)
local BlockData = require(script.Parent.Parent.data.BlockData)
local MobModels = require(script.Parent.Parent.data.MobModels)
local PotionData = require(script.Parent.Parent.data.PotionData)
local InventoryTypes = require(script.Parent.Parent.types.InventoryTypes)

export type CoordValue = {
	val: number,
	relative: boolean,
}

export type ParsedCommand = {
	ok: boolean,
	cmd: string?,
	errorMsg: string?,
	-- /gamemode
	mode: ("creative" | "survival")?,
	isCreative: boolean?,
	-- shared target / player
	targetQuery: string?,
	destQuery: string?,
	-- coordinates (/tp, /setblock, /summon)
	x: CoordValue?,
	y: CoordValue?,
	z: CoordValue?,
	-- /fill bounds
	x1: CoordValue?,
	y1: CoordValue?,
	z1: CoordValue?,
	x2: CoordValue?,
	y2: CoordValue?,
	z2: CoordValue?,
	-- /give, /clear
	itemId: number?,
	itemName: string?,
	count: number?,
	maxCount: number?,
	-- /setblock, /fill
	blockId: number?,
	blockName: string?,
	-- /time
	subcommand: string?,
	ticks: number?,
	timeQuery: ("daytime" | "gametime" | "day")?,
	-- /weather
	weather: ("clear" | "rain" | "thunder")?,
	durationSec: number?,
	-- /effect
	effectId: string?,
	amplifier: number?,
	-- /xp
	amount: number?,
	xpUnit: ("levels" | "points")?,
	-- /locate
	locateKind: ("structure" | "biome")?,
	locateName: string?,
	-- /summon
	mobKind: string?,
	-- /gamerule
	rule: string?,
	ruleValue: boolean?,
	-- /help
	helpTopic: string?,
	helpText: string?,
}

local CommandParser = {}

local COMMAND_ALIASES: { [string]: string } = {
	gamemode = "gamemode",
	gm = "gamemode",
	tp = "tp",
	teleport = "tp",
	give = "give",
	clear = "clear",
	time = "time",
	weather = "weather",
	effect = "effect",
	xp = "xp",
	experience = "xp",
	kill = "kill",
	seed = "seed",
	locate = "locate",
	setblock = "setblock",
	fill = "fill",
	summon = "summon",
	gamerule = "gamerule",
	help = "help",
}

local HELP_ORDER: { string } = {
	"gamemode",
	"tp",
	"give",
	"clear",
	"time",
	"weather",
	"effect",
	"xp",
	"kill",
	"seed",
	"locate",
	"setblock",
	"fill",
	"summon",
	"gamerule",
	"help",
}

local HELP_USAGES: { [string]: string } = {
	gamemode = "/gamemode <survival|creative|s|c|0|1> [player] (alias: /gm)",
	tp = "/tp <target> [destPlayer] | /tp [target] <x> <y> <z> (alias: /teleport)",
	give = "/give <player> <itemNameOrId> [count]",
	clear = "/clear [player] [itemNameOrId] [maxCount]",
	time = "/time <set|add|query> <day|noon|night|midnight|daytime|gametime|ticks>",
	weather = "/weather <clear|rain|thunder> [durationSec]",
	effect = "/effect give <player> <effect> [sec] [amp] | /effect clear <player> [effect]",
	xp = "/xp <add|set|query> <player> <amount> [levels|points] (alias: /experience)",
	kill = "/kill [player]",
	seed = "/seed",
	locate = "/locate <structure|biome> <name>",
	setblock = "/setblock <x> <y> <z> <blockNameOrId>",
	fill = "/fill <x1> <y1> <z1> <x2> <y2> <z2> <blockNameOrId>",
	summon = "/summon <mobKind> [x] [y] [z]",
	gamerule = "/gamerule <rule> [true|false]",
	help = "/help [command]",
}

local TIME_PRESETS: { [string]: number } = {
	day = 1000,
	noon = 6000,
	night = 13000,
	midnight = 18000,
}

local TIME_QUERY_KINDS: { [string]: "daytime" | "gametime" | "day" } = {
	daytime = "daytime",
	gametime = "gametime",
	day = "day",
}

local WEATHER_STATES: { [string]: "clear" | "rain" | "thunder" } = {
	clear = "clear",
	rain = "rain",
	thunder = "thunder",
}

local GAMERULES: { [string]: string } = {
	keepinventory = "keepInventory",
	dodaylightcycle = "doDaylightCycle",
	doweathercycle = "doWeatherCycle",
	mobgriefing = "mobGriefing",
	domobspawning = "doMobSpawning",
}

local VALID_EFFECTS: { [string]: string } = {
	speed = "speed",
	swiftness = "speed",
	slowness = "slowness",
	haste = "haste",
	mining_fatigue = "mining_fatigue",
	strength = "strength",
	weakness = "weakness",
	resistance = "resistance",
	regeneration = "regeneration",
	poison = "poison",
	fire_resistance = "fire_resistance",
	leaping = "leaping",
	jump_boost = "leaping",
	jump = "leaping",
	slow_falling = "slow_falling",
	water_breathing = "water_breathing",
	night_vision = "night_vision",
	invisibility = "invisibility",
	luck = "luck",
	unluck = "unluck",
	instant_health = "instant_health",
	healing = "instant_health",
	instant_damage = "instant_damage",
	harming = "instant_damage",
	absorption = "absorption",
	health_boost = "health_boost",
	hunger = "hunger",
	nausea = "nausea",
	blindness = "blindness",
	saturation = "saturation",
	glowing = "glowing",
	levitation = "levitation",
	conduit_power = "conduit_power",
	dolphins_grace = "dolphins_grace",
	hero_of_the_village = "hero_of_the_village",
	bad_omen = "bad_omen",
	wind_charged = "wind_charged",
	weaving = "weaving",
	oozing = "oozing",
	infested = "infested",
}

-- Build case-insensitive / snake_case -> PascalCase lookup for MobModels.ByKind
local MOB_LOOKUP: { [string]: string } = {}
for kind in MobModels.ByKind do
	local lc = string.lower(kind)
	MOB_LOOKUP[lc] = kind
	-- Also index snake_case (e.g. IronGolem -> iron_golem)
	local snake = string.lower((string.gsub(kind, "(%l)(%u)", "%1_%2")))
	MOB_LOOKUP[snake] = kind
end

local function trim(s: string): string
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function stripNamespace(s: string): string
	local lc = string.lower(s)
	return (string.gsub(lc, "^minecraft:", ""))
end

local function isFiniteNumber(n: number?): boolean
	return n ~= nil and n == n and math.abs(n) ~= math.huge
end

local function parseInt(tok: string): number?
	local n = tonumber(tok)
	if not isFiniteNumber(n) then
		return nil
	end
	local num = n :: number
	if math.floor(num) ~= num then
		return nil
	end
	return num
end

local function parseCoord(tok: string): CoordValue?
	if tok == "~" then
		return { val = 0, relative = true }
	end
	if string.sub(tok, 1, 1) == "~" then
		local n = tonumber(string.sub(tok, 2))
		if not isFiniteNumber(n) then
			return nil
		end
		return { val = n :: number, relative = true }
	end
	local n = tonumber(tok)
	if not isFiniteNumber(n) then
		return nil
	end
	return { val = n :: number, relative = false }
end

local function parseTimeTicks(tok: string): number?
	local lc = string.lower(tok)
	local numStr, unit = string.match(lc, "^([+-]?%d+%.?%d*)([tsd]?)$")
	if not numStr then
		return nil
	end
	local n = tonumber(numStr)
	if not isFiniteNumber(n) or (n :: number) < 0 then
		return nil
	end
	local mult = 1
	if unit == "s" then
		mult = 20
	elseif unit == "d" then
		mult = 24000
	end
	return math.floor((n :: number) * mult)
end

local function resolveItem(tok: string): (number?, string?)
	local clean = stripNamespace(tok)
	local numId = parseInt(clean)
	if numId ~= nil then
		local def = InventoryTypes.Items[numId]
		if def then
			return def.id, def.name
		end
		return nil, nil
	end
	local byName = InventoryTypes.ByName[clean]
	if byName then
		return byName.id, byName.name
	end
	local bDef = BlockData.getByName(clean)
	if bDef and InventoryTypes.Items[bDef.id] then
		return bDef.id, bDef.name
	end
	return nil, nil
end

local function resolveBlock(tok: string): (number?, string?)
	local clean = stripNamespace(tok)
	local numId = parseInt(clean)
	if numId ~= nil then
		local def = BlockData.get(numId)
		if def then
			return def.id, def.name
		end
		return nil, nil
	end
	local byName = BlockData.getByName(clean)
	if byName then
		return byName.id, byName.name
	end
	return nil, nil
end

local function resolveEffect(tok: string): string?
	local clean = stripNamespace(tok)
	local aliased = VALID_EFFECTS[clean]
	if aliased then
		return aliased
	end
	local potDef = PotionData.ById[clean]
	if potDef and potDef.effectId then
		return potDef.effectId
	end
	return nil
end

local function resolveMob(tok: string): string?
	local clean = stripNamespace(tok)
	local noUnderscore = string.gsub(clean, "_", "")
	return MOB_LOOKUP[clean] or MOB_LOOKUP[noUnderscore]
end

local function fail(cmd: string, msg: string): ParsedCommand
	return {
		ok = false,
		cmd = cmd,
		errorMsg = msg,
	}
end

local function parseTp(args: { string }): ParsedCommand
	local n = #args
	if n == 0 or n > 4 then
		return fail("tp", "Usage: " .. HELP_USAGES.tp)
	end
	if n == 1 then
		return {
			ok = true,
			cmd = "tp",
			destQuery = args[1],
		}
	elseif n == 2 then
		return {
			ok = true,
			cmd = "tp",
			targetQuery = args[1],
			destQuery = args[2],
		}
	elseif n == 3 then
		local x = parseCoord(args[1])
		local y = parseCoord(args[2])
		local z = parseCoord(args[3])
		if not (x and y and z) then
			return fail("tp", "Invalid coordinates for /tp <x> <y> <z>")
		end
		return {
			ok = true,
			cmd = "tp",
			x = x,
			y = y,
			z = z,
		}
	else
		local x = parseCoord(args[2])
		local y = parseCoord(args[3])
		local z = parseCoord(args[4])
		if not (x and y and z) then
			return fail("tp", "Invalid coordinates for /tp <target> <x> <y> <z>")
		end
		return {
			ok = true,
			cmd = "tp",
			targetQuery = args[1],
			x = x,
			y = y,
			z = z,
		}
	end
end

local function parseGive(args: { string }): ParsedCommand
	if #args < 2 or #args > 3 then
		return fail("give", "Usage: " .. HELP_USAGES.give)
	end
	local itemId, itemName = resolveItem(args[2])
	if not itemId or not itemName then
		return fail("give", string.format("Unknown item '%s'", args[2]))
	end
	local count = 1
	if args[3] ~= nil then
		local c = parseInt(args[3])
		if not c or c < 1 or c > 6400 then
			return fail("give", string.format("Invalid item count '%s' (expected 1..6400)", args[3]))
		end
		count = c
	end
	return {
		ok = true,
		cmd = "give",
		targetQuery = args[1],
		itemId = itemId,
		itemName = itemName,
		count = count,
	}
end

local function parseClear(args: { string }): ParsedCommand
	if #args > 3 then
		return fail("clear", "Usage: " .. HELP_USAGES.clear)
	end
	local targetQuery: string? = args[1]
	local itemId: number? = nil
	local itemName: string? = nil
	local maxCount: number? = nil

	if args[2] ~= nil then
		itemId, itemName = resolveItem(args[2])
		if not itemId then
			return fail("clear", string.format("Unknown item '%s'", args[2]))
		end
	end
	if args[3] ~= nil then
		local m = parseInt(args[3])
		if not m or m < 0 then
			return fail("clear", string.format("Invalid maxCount '%s' (expected integer >= 0)", args[3]))
		end
		maxCount = m
	end

	return {
		ok = true,
		cmd = "clear",
		targetQuery = targetQuery,
		itemId = itemId,
		itemName = itemName,
		maxCount = maxCount,
	}
end

local function parseTime(args: { string }): ParsedCommand
	if #args ~= 2 then
		return fail("time", "Usage: " .. HELP_USAGES.time)
	end
	local sub = string.lower(args[1])
	local valTok = string.lower(args[2])

	if sub == "set" then
		local ticks = TIME_PRESETS[valTok] or parseTimeTicks(valTok)
		if ticks == nil then
			return fail("time", string.format("Invalid time '%s' (use day|noon|night|midnight|ticks)", args[2]))
		end
		return {
			ok = true,
			cmd = "time",
			subcommand = "set",
			ticks = ticks,
		}
	elseif sub == "add" then
		local ticks = parseTimeTicks(valTok)
		if ticks == nil then
			return fail("time", string.format("Invalid tick count '%s'", args[2]))
		end
		return {
			ok = true,
			cmd = "time",
			subcommand = "add",
			ticks = ticks,
		}
	elseif sub == "query" then
		local q = TIME_QUERY_KINDS[valTok]
		if not q then
			return fail("time", string.format("Invalid time query '%s' (use daytime|gametime|day)", args[2]))
		end
		return {
			ok = true,
			cmd = "time",
			subcommand = "query",
			timeQuery = q,
		}
	end
	return fail("time", "Usage: " .. HELP_USAGES.time)
end

local function parseWeather(args: { string }): ParsedCommand
	if #args < 1 or #args > 2 then
		return fail("weather", "Usage: " .. HELP_USAGES.weather)
	end
	local w = WEATHER_STATES[string.lower(args[1])]
	if not w then
		return fail("weather", string.format("Unknown weather '%s' (use clear|rain|thunder)", args[1]))
	end
	local dur: number? = nil
	if args[2] ~= nil then
		local n = tonumber(args[2])
		if not isFiniteNumber(n) or (n :: number) <= 0 or (n :: number) > 1000000 then
			return fail("weather", string.format("Invalid duration '%s' (expected > 0 seconds)", args[2]))
		end
		dur = math.floor(n :: number)
	end
	return {
		ok = true,
		cmd = "weather",
		weather = w,
		durationSec = dur,
	}
end

local function parseEffect(args: { string }): ParsedCommand
	if #args < 2 then
		return fail("effect", "Usage: " .. HELP_USAGES.effect)
	end
	local sub = string.lower(args[1])
	local targetQuery = args[2]
	if sub == "clear" then
		if #args > 3 then
			return fail("effect", "Usage: /effect clear <player> [effect]")
		end
		local effId: string? = nil
		if args[3] ~= nil then
			effId = resolveEffect(args[3])
			if not effId then
				return fail("effect", string.format("Unknown effect '%s'", args[3]))
			end
		end
		return {
			ok = true,
			cmd = "effect",
			subcommand = "clear",
			targetQuery = targetQuery,
			effectId = effId,
		}
	elseif sub == "give" then
		if #args < 3 or #args > 5 then
			return fail("effect", "Usage: /effect give <player> <effect> [sec] [amp]")
		end
		local effId = resolveEffect(args[3])
		if not effId then
			return fail("effect", string.format("Unknown effect '%s'", args[3]))
		end
		local durationSec = 30
		if args[4] ~= nil then
			if string.lower(args[4]) == "infinite" then
				durationSec = 999999
			else
				local d = tonumber(args[4])
				if not isFiniteNumber(d) or (d :: number) < 1 or (d :: number) > 1000000 then
					return fail("effect", string.format("Invalid effect duration '%s'", args[4]))
				end
				durationSec = math.floor(d :: number)
			end
		end
		local amp = 0
		if args[5] ~= nil then
			local a = parseInt(args[5])
			if not a or a < 0 or a > 255 then
				return fail("effect", string.format("Invalid amplifier '%s' (expected 0..255)", args[5]))
			end
			amp = a
		end
		return {
			ok = true,
			cmd = "effect",
			subcommand = "give",
			targetQuery = targetQuery,
			effectId = effId,
			durationSec = durationSec,
			amplifier = amp,
		}
	end
	return fail("effect", "Usage: " .. HELP_USAGES.effect)
end

local function parseXp(args: { string }): ParsedCommand
	if #args < 2 or #args > 4 then
		return fail("xp", "Usage: " .. HELP_USAGES.xp)
	end
	local sub = string.lower(args[1])
	local targetQuery = args[2]

	if sub == "query" then
		if #args > 3 then
			return fail("xp", "Usage: /xp query <player> [levels|points]")
		end
		local unit: string = "points"
		if args[3] ~= nil then
			local u = string.lower(args[3])
			if u == "levels" or u == "level" or u == "l" then
				unit = "levels"
			elseif u == "points" or u == "point" or u == "p" then
				unit = "points"
			else
				return fail("xp", string.format("Unknown XP unit '%s' (use levels|points)", args[3]))
			end
		end
		return {
			ok = true,
			cmd = "xp",
			subcommand = "query",
			targetQuery = targetQuery,
			xpUnit = unit :: ("levels" | "points"),
		}
	elseif sub == "add" or sub == "set" then
		if #args < 3 then
			return fail("xp", "Usage: " .. HELP_USAGES.xp)
		end
		local amtTok = string.lower(args[3])
		local unit: string = "points"
		local hasLSuffix = false
		if string.sub(amtTok, -1) == "l" then
			hasLSuffix = true
			amtTok = string.sub(amtTok, 1, -2)
			unit = "levels"
		end
		local amount = parseInt(amtTok)
		if amount == nil then
			return fail("xp", string.format("Invalid XP amount '%s'", args[3]))
		end
		if sub == "set" and amount < 0 then
			return fail("xp", "Cannot set negative XP")
		end
		if args[4] ~= nil then
			local u = string.lower(args[4])
			if u == "levels" or u == "level" or u == "l" then
				unit = "levels"
			elseif u == "points" or u == "point" or u == "p" then
				if hasLSuffix then
					return fail("xp", "Conflicting XP unit ('L' suffix with 'points')")
				end
				unit = "points"
			else
				return fail("xp", string.format("Unknown XP unit '%s' (use levels|points)", args[4]))
			end
		end
		return {
			ok = true,
			cmd = "xp",
			subcommand = sub,
			targetQuery = targetQuery,
			amount = amount,
			xpUnit = unit :: ("levels" | "points"),
		}
	end
	return fail("xp", "Usage: " .. HELP_USAGES.xp)
end

local function parseLocate(args: { string }): ParsedCommand
	if #args ~= 2 then
		return fail("locate", "Usage: " .. HELP_USAGES.locate)
	end
	local kind = string.lower(args[1])
	if kind ~= "structure" and kind ~= "biome" then
		return fail("locate", string.format("Invalid locate type '%s' (use structure|biome)", args[1]))
	end
	local name = stripNamespace(args[2])
	if name == "" or not string.match(name, "^[a-z0-9_/-]+$") then
		return fail("locate", string.format("Invalid %s name '%s'", kind, args[2]))
	end
	return {
		ok = true,
		cmd = "locate",
		locateKind = kind :: ("structure" | "biome"),
		locateName = name,
	}
end

local function parseSetblock(args: { string }): ParsedCommand
	if #args ~= 4 then
		return fail("setblock", "Usage: " .. HELP_USAGES.setblock)
	end
	local x = parseCoord(args[1])
	local y = parseCoord(args[2])
	local z = parseCoord(args[3])
	if not (x and y and z) then
		return fail("setblock", "Invalid coordinates for /setblock")
	end
	local blockId, blockName = resolveBlock(args[4])
	if blockId == nil or blockName == nil then
		return fail("setblock", string.format("Unknown block '%s'", args[4]))
	end
	return {
		ok = true,
		cmd = "setblock",
		x = x,
		y = y,
		z = z,
		blockId = blockId,
		blockName = blockName,
	}
end

local function parseFill(args: { string }): ParsedCommand
	if #args ~= 7 then
		return fail("fill", "Usage: " .. HELP_USAGES.fill)
	end
	local x1 = parseCoord(args[1])
	local y1 = parseCoord(args[2])
	local z1 = parseCoord(args[3])
	local x2 = parseCoord(args[4])
	local y2 = parseCoord(args[5])
	local z2 = parseCoord(args[6])
	if not (x1 and y1 and z1 and x2 and y2 and z2) then
		return fail("fill", "Invalid coordinates for /fill")
	end
	local blockId, blockName = resolveBlock(args[7])
	if blockId == nil or blockName == nil then
		return fail("fill", string.format("Unknown block '%s'", args[7]))
	end
	return {
		ok = true,
		cmd = "fill",
		x1 = x1,
		y1 = y1,
		z1 = z1,
		x2 = x2,
		y2 = y2,
		z2 = z2,
		blockId = blockId,
		blockName = blockName,
	}
end

local function parseSummon(args: { string }): ParsedCommand
	if #args ~= 1 and #args ~= 4 then
		return fail("summon", "Usage: " .. HELP_USAGES.summon)
	end
	local mobKind = resolveMob(args[1])
	if not mobKind then
		return fail("summon", string.format("Unknown mob '%s'", args[1]))
	end
	local x: CoordValue? = nil
	local y: CoordValue? = nil
	local z: CoordValue? = nil
	if #args == 4 then
		x = parseCoord(args[2])
		y = parseCoord(args[3])
		z = parseCoord(args[4])
		if not (x and y and z) then
			return fail("summon", "Invalid coordinates for /summon")
		end
	end
	return {
		ok = true,
		cmd = "summon",
		mobKind = mobKind,
		x = x,
		y = y,
		z = z,
	}
end

local function parseGamerule(args: { string }): ParsedCommand
	if #args < 1 or #args > 2 then
		return fail("gamerule", "Usage: " .. HELP_USAGES.gamerule)
	end
	local canonRule = GAMERULES[string.lower(args[1])]
	if not canonRule then
		return fail(
			"gamerule",
			string.format(
				"Unknown gamerule '%s' (valid: keepInventory, doDaylightCycle, doWeatherCycle, mobGriefing, doMobSpawning)",
				args[1]
			)
		)
	end
	local val: boolean? = nil
	if args[2] ~= nil then
		local v = string.lower(args[2])
		if v == "true" then
			val = true
		elseif v == "false" then
			val = false
		else
			return fail("gamerule", string.format("Invalid boolean '%s' (expected true|false)", args[2]))
		end
	end
	return {
		ok = true,
		cmd = "gamerule",
		rule = canonRule,
		ruleValue = val,
	}
end

local function parseHelp(args: { string }): ParsedCommand
	if #args > 1 then
		return fail("help", "Usage: " .. HELP_USAGES.help)
	end
	if #args == 0 then
		local lines = { "Available commands:" }
		for _, k in HELP_ORDER do
			table.insert(lines, "  " .. HELP_USAGES[k])
		end
		return {
			ok = true,
			cmd = "help",
			helpText = table.concat(lines, "\n"),
		}
	end
	local rawTopic = string.lower(args[1])
	if string.sub(rawTopic, 1, 1) == "/" then
		rawTopic = string.sub(rawTopic, 2)
	end
	rawTopic = stripNamespace(rawTopic)
	local canon = COMMAND_ALIASES[rawTopic]
	if not canon or not HELP_USAGES[canon] then
		return fail("help", string.format("Unknown command '/%s'", rawTopic))
	end
	return {
		ok = true,
		cmd = "help",
		helpTopic = canon,
		helpText = HELP_USAGES[canon],
	}
end

function CommandParser.getHelpUsage(cmdName: string?): string?
	if not cmdName then
		return nil
	end
	local clean = stripNamespace(string.lower(cmdName))
	local canon = COMMAND_ALIASES[clean]
	return if canon then HELP_USAGES[canon] else nil
end

function CommandParser.resolveCoord(coord: CoordValue, origin: number): number
	if coord.relative then
		return origin + coord.val
	end
	return coord.val
end

function CommandParser.parse(rawMsg: string): ParsedCommand?
	if type(rawMsg) ~= "string" then
		return nil
	end
	local trimmed = trim(rawMsg)
	if string.sub(trimmed, 1, 1) ~= "/" then
		return nil
	end
	local cmdTok, rest = string.match(trimmed, "^(/[a-zA-Z0-9_:]+)%s*(.*)$")
	if not cmdTok then
		return fail("", "Empty command")
	end

	local rawCmd = stripNamespace(string.sub(cmdTok, 2))
	local canon = COMMAND_ALIASES[rawCmd]
	if not canon then
		return fail(rawCmd, string.format("Unknown command '/%s'. Type /help for commands.", rawCmd))
	end

	if canon == "gamemode" then
		local gm = GameModeUtils.parseCommand("/gamemode " .. (rest or ""))
		if not gm then
			return fail("gamemode", "Usage: " .. HELP_USAGES.gamemode)
		end
		return {
			ok = gm.ok,
			cmd = "gamemode",
			mode = gm.mode,
			isCreative = gm.isCreative,
			targetQuery = gm.targetQuery,
			errorMsg = gm.errorMsg,
		}
	end

	local args: { string } = {}
	for tok in string.gmatch(rest or "", "%S+") do
		table.insert(args, tok)
	end

	if canon == "tp" then
		return parseTp(args)
	elseif canon == "give" then
		return parseGive(args)
	elseif canon == "clear" then
		return parseClear(args)
	elseif canon == "time" then
		return parseTime(args)
	elseif canon == "weather" then
		return parseWeather(args)
	elseif canon == "effect" then
		return parseEffect(args)
	elseif canon == "xp" then
		return parseXp(args)
	elseif canon == "kill" then
		if #args > 1 then
			return fail("kill", "Usage: " .. HELP_USAGES.kill)
		end
		return { ok = true, cmd = "kill", targetQuery = args[1] }
	elseif canon == "seed" then
		if #args > 0 then
			return fail("seed", "Usage: " .. HELP_USAGES.seed)
		end
		return { ok = true, cmd = "seed" }
	elseif canon == "locate" then
		return parseLocate(args)
	elseif canon == "setblock" then
		return parseSetblock(args)
	elseif canon == "fill" then
		return parseFill(args)
	elseif canon == "summon" then
		return parseSummon(args)
	elseif canon == "gamerule" then
		return parseGamerule(args)
	elseif canon == "help" then
		return parseHelp(args)
	end

	return fail(rawCmd, "Unsupported command")
end

CommandParser.parseCommand = CommandParser.parse
CommandParser.HELP_USAGES = HELP_USAGES
CommandParser.VALID_GAMERULES = {
	"keepInventory",
	"doDaylightCycle",
	"doWeatherCycle",
	"mobGriefing",
	"doMobSpawning",
}

return CommandParser
