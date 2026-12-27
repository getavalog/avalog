local net = require("@net/client")
local permissions = require("@src/permissions")

local requestCount = 0

--[[
Asks the server for the game permissions and stores them. Yields. Responses to older requests are dropped.
]]
const function fetch()
	requestCount += 1
	const thisRequest = requestCount
	const success, checked = pcall(function()
		return net.getPermissions.call()
	end)
	if not success then
		warn("Couldn't get Avalog's game permissions:", checked)
		return
	end
	if thisRequest == requestCount then
		permissions.set(checked)
	end
end

const disconnectUpdated = net.permissionsUpdated.setCallback(function()
	task.spawn(fetch)
end)
task.spawn(fetch)

const permissionsState = {}

function permissionsState.destroy(self: typeof(permissionsState))
	disconnectUpdated()
end

return permissionsState
