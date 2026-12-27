const j = require("@devPackages/JestGlobals")
local avalogModule = require("./avalogModule")
local createFakeNet = require("./createFakeNet")

--[[
Replaces both generated Zap modules, which refuse to load in the other realm, and returns the shared stand-in.
]]
const function mockNet(): any
	const net = createFakeNet()
	j.jest.mock(avalogModule.network.client, function()
		return net
	end)
	j.jest.mock(avalogModule.network.server, function()
		return net
	end)
	return net
end

return mockNet
