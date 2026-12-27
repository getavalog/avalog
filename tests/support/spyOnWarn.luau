const j = require("@devPackages/JestGlobals")

--[[
Silences `warn` and returns its mock, with earlier calls cleared.
]]
const function spyOnWarn(): any
	const warnMock: any = j.jest.spyOn(j.jest.globalEnv :: any, "warn")
	warnMock.mockClear()
	warnMock.mockImplementation(function() end)
	return warnMock
end

return spyOnWarn
