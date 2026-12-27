const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")

mockNet()
const players: any = createFakePlayers()
players.LocalPlayer = createFakePlayer(1)
mockServices({ Players = players })

j.jest.mock(avalogModule.utils.createTopbarButton, function()
	return function() end
end)
local tillyLoadCount = 0
j.jest.mock(avalogModule.styling.tilly, function()
	tillyLoadCount += 1
	return {
		addTags = function() end,
		getTokens = function()
			return {}
		end,
	}
end)

j.describe("theme loading", function()
	j.it("doesn't build the theme before start, so games can set themeTokens first", function()
		require("@src/loader/client")
		j.expect(tillyLoadCount).toBe(0)
	end)

	j.it("builds the theme once a component loads", function()
		require("@src/components/Button")
		j.expect(tillyLoadCount).toBe(1)
	end)
end)
