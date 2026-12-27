local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local GAME_OUTPUT_PATH = ".jest-roblox/game-output.json"

local MESSAGE_TYPE_COLORS: { [number]: stdio.Color } = {
	[1] = "blue",
	[2] = "yellow",
	[3] = "red",
}

type GameMessage = {
	message: string,
	messageType: number,
}

--[[
jest-roblox-cli writes groups of messages per project, or a flat list of messages for a single config.
]]
local function readGameMessages(): { GameMessage }
	if not fs.isFile(GAME_OUTPUT_PATH) then
		return {}
	end

	local messages = {}
	for _, item in serde.decode("json", fs.readFile(GAME_OUTPUT_PATH)) do
		if item.entries then
			table.move(item.entries, 1, #item.entries, #messages + 1, messages)
		else
			table.insert(messages, item)
		end
	end
	return messages
end

local function printGameMessages(messages: { GameMessage })
	if #messages == 0 then
		return
	end

	print(`\n{stdio.style("bold")}Game output{stdio.style("reset")}`)
	for _, gameMessage in messages do
		local color = MESSAGE_TYPE_COLORS[gameMessage.messageType] or "reset"
		print(`{stdio.color(color)}{gameMessage.message}{stdio.color("reset")}`)
	end
end

if fs.isFile(GAME_OUTPUT_PATH) then
	fs.removeFile(GAME_OUTPUT_PATH)
end

local result = process.exec("jest-roblox-cli", { "--gameOutput", GAME_OUTPUT_PATH, table.unpack(process.args) }, {
	env = process.env,
	stdio = "forward",
})

printGameMessages(readGameMessages())

process.exit(result.code)
