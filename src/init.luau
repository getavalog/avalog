local RunService = game:GetService("RunService")

local config = require("@src/config")
local constants = require("@src/constants")
local HumanoidDescriber = require("@src/utils/HumanoidDescriber")

type ClientLoader = typeof(require("@src/loader/client"))
type ServerLoader = typeof(require("@src/loader/server"))

export type SearchParameters = constants.SearchParameters
export type AvatarData = HumanoidDescriber.Data

local client: ClientLoader? = if RunService:IsClient() then require("@src/loader/client") else nil
local server: ServerLoader? = if RunService:IsServer() then require("@src/loader/server") else nil

const function errorMessageForMethod(method: string, domain: "client" | "server")
	return `{method} can only be called on the {domain}`
end

const Avalog = {
	config = config,
}
type Avalog = typeof(Avalog)

--[[
Initializes and starts Avalog.
]]
function Avalog.start(self: Avalog)
	if client then
		client.start()
	elseif server then
		server.start()
	end
end

--[[
Stops and deconstructs Avalog.
]]
function Avalog.destroy(self: Avalog)
	if client then
		client.destroy()
	elseif server then
		server.destroy()
	end
end

--[[
Returns whether Avalog is open or not.
]]
function Avalog.isOpen(self: Avalog): boolean
	assert(client, errorMessageForMethod("isOpen", "client"))
	return client.open()
end

--[[
Returns whether Avalog is locked or not.
]]
function Avalog.isLocked(self: Avalog): boolean
	assert(client, errorMessageForMethod("isLocked", "client"))
	return client.isLocked()
end

--[[
Sets Avalog open/closed.
]]
function Avalog.setOpen(self: Avalog, open: boolean)
	assert(client, errorMessageForMethod("setOpen", "client"))
	client.setOpen(open)
end

--[[
Toggles Avalog open/closed.
]]
function Avalog.toggleOpen(self: Avalog)
	assert(client, errorMessageForMethod("toggleOpen", "client"))
	client.toggleOpen()
end

--[[
Overrides the active search within Avalog.
]]
function Avalog.setSearch(self: Avalog, query: string, parameters: SearchParameters?)
	assert(client, errorMessageForMethod("setSearch", "client"))
	client.setSearch(query, parameters)
end

function Avalog.setCategory(self: Avalog, category: string, subcategory: string?)
	assert(client, errorMessageForMethod("setCategory", "client"))
	client.setCategory(category, subcategory)
end

--[[
Prompts the purchase of all unowned items currently equipped
]]
function Avalog.promptPurchaseOutfit(self: Avalog)
	assert(client, errorMessageForMethod("promptPurchaseOutfit", "client"))
	client.promptPurchaseOutfit()
end

--[[
Disables Avalog for all players.
]]
function Avalog.lock(self: Avalog)
	assert(server, errorMessageForMethod("lock", "server"))
	server.lock()
end

--[[
Re-enables Avalog for all players.
]]
function Avalog.unlock(self: Avalog)
	assert(server, errorMessageForMethod("unlock", "server"))
	server.unlock()
end

--[[
Disables Avalog for given players.
]]
function Avalog.lockFor(self: Avalog, players: { Player })
	assert(server, errorMessageForMethod("lockFor", "server"))
	server.lockFor(players)
end

--[[
Re-enables Avalog for given players.
]]
function Avalog.unlockFor(self: Avalog, players: { Player })
	assert(server, errorMessageForMethod("unlockFor", "server"))
	server.unlockFor(players)
end

--[[
Returns the avatar Avalog has saved for given player.
]]
function Avalog.getAvatar(self: Avalog, player: Player): AvatarData
	assert(server, errorMessageForMethod("getAvatar", "server"))
	return server.getAvatar(player)
end

--[[
Overrides avatar data and applies it for the given player.
]]
function Avalog.setAvatar(self: Avalog, player: Player, avatar: AvatarData)
	assert(server, errorMessageForMethod("setAvatar", "server"))
	server.setAvatar(player, avatar)
end

return Avalog
