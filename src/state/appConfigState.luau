local net = require("@net/client")
local cloud = require("@src/cloud")

local requestCount = 0

--[[
Asks the server for the app config and stores it. Yields. Responses to older requests are dropped.
]]
const function fetch()
	requestCount += 1
	const thisRequest = requestCount
	const success, appConfig = pcall(function()
		return net.getAppConfig.call()
	end)
	if not success then
		warn("Couldn't get the Avalog app config:", appConfig)
		return
	end
	if appConfig ~= nil and thisRequest == requestCount then
		cloud.setAppConfig(appConfig)
	end
end

const disconnectUpdated = net.appConfigUpdated.setCallback(function()
	task.spawn(fetch)
end)
task.spawn(fetch)

const appConfigState = {}

function appConfigState.destroy(self: typeof(appConfigState))
	disconnectUpdated()
end

return appConfigState
