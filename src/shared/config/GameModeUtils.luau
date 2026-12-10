--!strict
-- Pure parser and alias map for Minecraft-style /gamemode chat commands (GameModeCommand.java).

export type ParsedGameMode = {
	ok: boolean,
	mode: "creative" | "survival"?,
	isCreative: boolean?,
	targetQuery: string?,
	errorMsg: string?,
}

local MODE_ALIASES: { [string]: { mode: "creative" | "survival", creative: boolean } } = {
	creative = { mode = "creative", creative = true },
	c = { mode = "creative", creative = true },
	["1"] = { mode = "creative", creative = true },
	survival = { mode = "survival", creative = false },
	s = { mode = "survival", creative = false },
	["0"] = { mode = "survival", creative = false },
}

local GameModeUtils = {}

function GameModeUtils.parseCommand(rawMsg: string): ParsedGameMode?
	if type(rawMsg) ~= "string" then
		return nil
	end
	local trimmed = string.gsub(rawMsg, "^%s*(.-)%s*$", "%1")
	local cmd, rest = string.match(trimmed, "^(/[a-zA-Z0-9_:]+)%s*(.*)$")
	if not cmd then
		return nil
	end
	local lcCmd = string.lower(cmd)
	if lcCmd ~= "/gamemode" and lcCmd ~= "/gm" then
		return nil
	end

	local args: { string } = {}
	for tok in string.gmatch(rest, "%S+") do
		table.insert(args, tok)
	end
	if #args == 0 then
		return {
			ok = false,
			errorMsg = "Usage: /gamemode <survival|creative|s|c|0|1> [player]",
		}
	end

	local resolved = MODE_ALIASES[string.lower(args[1])]
	if not resolved then
		return {
			ok = false,
			errorMsg = string.format("Unknown game mode '%s' (use creative/survival/c/s/1/0)", args[1]),
		}
	end

	return {
		ok = true,
		mode = resolved.mode,
		isCreative = resolved.creative,
		targetQuery = args[2],
	}
end

return GameModeUtils
