const j = require("@devPackages/JestGlobals")

--[[
Makes `game:GetService` return these stand-ins in every module the spec requires. Other services stay real, read
through `workspace` because `game` is Jest's proxy here.
]]
const function mockServices(services: { [string]: any })
	const realGame = workspace.Parent :: any
	j.jest.spyOn(game :: any, "GetService").mockImplementation(function(_, name: string)
		const service = services[name]
		return if service ~= nil then service else realGame:GetService(name)
	end)
end

return mockServices
