const HttpService = game:GetService("HttpService")

const j = require("@devPackages/JestGlobals")

--[[
An HttpService stand-in with working JSON methods and mocked requests.
]]
const function createFakeHttpService(): any
	return {
		HttpEnabled = true,
		GetAsync = j.jest.fn(),
		PostAsync = j.jest.fn(),
		JSONEncode = function(_, value: any): string
			return HttpService:JSONEncode(value)
		end,
		JSONDecode = function(_, json: string): any
			return HttpService:JSONDecode(json)
		end,
	}
end

return createFakeHttpService
