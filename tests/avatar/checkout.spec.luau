const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

const trackPrompt = j.jest.fn()
j.jest.mock(avalogModule.avatar.salesTracking, function()
	return { trackPrompt = trackPrompt }
end)

const EMPTY_ORIGIN = {
	category = "",
	subcategory = "",
	searchQuery = "",
	isFeatured = false,
}

j.describe("checkout", function()
	local checkout: any
	local marketplace: any
	local player: any
	local warnMock: any

	const function request(items: { any }, requestingPlayer: any?)
		net.callbacks.promptPurchase(requestingPlayer or player, { items = items })
	end

	const function createItem(id: number, isBundle: boolean?, origin: any): any
		return {
			id = id,
			isBundle = isBundle == true,
			origin = origin,
		}
	end

	j.beforeEach(function()
		j.jest.resetModules()
		j.jest.useFakeTimers()
		warnMock = spyOnWarn()
		trackPrompt.mockReset()
		marketplace = {
			PromptPurchase = j.jest.fn(),
			PromptBundlePurchase = j.jest.fn(),
			PromptBulkPurchase = j.jest.fn(),
		}
		player = createFakePlayer(1)
		services.MarketplaceService = marketplace
		services.Players = createFakePlayers({ player })
		checkout = require("@src/avatar/checkout") :: any
		checkout.start()
		return nil
	end)

	j.afterEach(function()
		checkout.destroy()
		j.jest.useRealTimers()
		return nil
	end)

	j.it("opens the prompt that fits the items", function()
		request({ createItem(5) })
		j.expect(marketplace.PromptPurchase).toHaveBeenCalledWith(marketplace, player, 5)

		j.jest.advanceTimersByTime(3000)
		request({ createItem(6, true) })
		j.expect(marketplace.PromptBundlePurchase).toHaveBeenCalledWith(marketplace, player, 6)

		j.jest.advanceTimersByTime(3000)
		request({ createItem(7), createItem(7, true) })
		j.expect(marketplace.PromptBulkPurchase).toHaveBeenCalledWith(marketplace, player, {
			{
				Type = Enum.MarketplaceProductType.AvatarAsset,
				Id = "7",
			},
			{
				Type = Enum.MarketplaceProductType.AvatarBundle,
				Id = "7",
			},
		}, {})
		j.expect(trackPrompt).toHaveBeenCalledTimes(3)
	end)

	j.it("rejects the whole request for an invalid id", function()
		for _, id in { 0, -1, 1.5, 0 / 0, math.huge, 2 ^ 53 } do
			request({ createItem(1), createItem(id) })
		end
		j.expect(marketplace.PromptBulkPurchase).never.toHaveBeenCalled()
		j.expect(trackPrompt).never.toHaveBeenCalled()
	end)

	j.it("rejects repeated items", function()
		request({ createItem(5), createItem(5) })
		j.expect(marketplace.PromptBulkPurchase).never.toHaveBeenCalled()
	end)

	j.it("doesn't start the cooldown for a rejected request", function()
		request({ createItem(0) })
		request({ createItem(5) })
		j.expect(marketplace.PromptPurchase).toHaveBeenCalledTimes(1)
	end)

	j.it("limits each player to a request every 3 seconds", function()
		request({ createItem(5) })
		j.jest.advanceTimersByTime(2900)
		request({ createItem(5) })
		j.expect(marketplace.PromptPurchase).toHaveBeenCalledTimes(1)
		request({ createItem(5) }, createFakePlayer(2))
		j.expect(marketplace.PromptPurchase).toHaveBeenCalledTimes(2)
		j.jest.advanceTimersByTime(100)
		request({ createItem(5) })
		j.expect(marketplace.PromptPurchase).toHaveBeenCalledTimes(3)
	end)

	j.it("forgets the cooldown of a player who leaves", function()
		request({ createItem(5) })
		services.Players.leave(player)
		request({ createItem(5) })
		j.expect(marketplace.PromptPurchase).toHaveBeenCalledTimes(2)
	end)

	j.it("warns when the prompt fails", function()
		marketplace.PromptPurchase.mockImplementation(function()
			error("boom")
		end)
		request({ createItem(5) })
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)

	j.it("starts once and stops listening when destroyed", function()
		checkout.start()
		j.expect(services.Players.PlayerRemoving:getConnectionCount()).toBe(1)
		checkout.destroy()
		j.expect(net.callbacks.promptPurchase).toBeNil()
		j.expect(services.Players.PlayerRemoving:getConnectionCount()).toBe(0)
	end)

	j.describe("origins", function()
		const function trackedOrigin(origin: any): any
			trackPrompt.mockClear()
			j.jest.advanceTimersByTime(3000)
			request({ createItem(5, false, origin) })
			return trackPrompt.mock.calls[1][2][1].origin
		end

		const function createOrigin(overrides: { [string]: any }): any
			const origin: { [string]: any } = {
				category = "accessories",
				subcategory = "",
				searchQuery = "",
				isFeatured = false,
			}
			for key, value in overrides do
				origin[key] = value
			end
			return origin
		end

		j.it("keeps valid origins", function()
			for _, origin in
				{
					createOrigin({}),
					createOrigin({ subcategory = "hats" }),
					createOrigin({ category = "all" }),
					createOrigin({ searchQuery = string.rep("é", 100) }),
					createOrigin({
						category = "home",
						isFeatured = true,
					}),
				}
			do
				j.expect(trackedOrigin(origin)).toEqual(origin)
			end
		end)

		j.it("empties invalid origins but still prompts", function()
			for _, origin in
				{
					createOrigin({ category = "unknown" }),
					createOrigin({ subcategory = "shirts" }),
					createOrigin({
						category = "all",
						subcategory = "hats",
					}),
					createOrigin({ searchQuery = string.rep("é", 101) }),
					createOrigin({ searchQuery = "\255" }),
					createOrigin({ isFeatured = true }),
				}
			do
				j.expect(trackedOrigin(origin)).toEqual(EMPTY_ORIGIN)
			end
			j.expect(trackedOrigin(nil)).toEqual(EMPTY_ORIGIN)
			j.expect(marketplace.PromptPurchase).toHaveBeenCalledTimes(7)
		end)

		j.it("drops unknown fields", function()
			j.expect(trackedOrigin(createOrigin({ extra = true })).extra).toBeNil()
		end)
	end)
end)
