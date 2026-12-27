const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

const reportSale = j.jest.fn()
local isReportingStarted = true
j.jest.mock(avalogModule.cloud.salesReporting, function()
	return {
		reportSale = reportSale,
		isStarted = function()
			return isReportingStarted
		end,
	}
end)

const ORIGIN = {
	category = "accessories",
	subcategory = "hats",
	searchQuery = "red",
	isFeatured = false,
}

j.describe("salesTracking", function()
	local salesTracking: any
	local player: any
	local productInfo: any
	local isOwned: boolean

	const function load(isStudio: boolean?)
		j.jest.resetModules()
		services.RunService = createFakeRunService({ IsStudio = isStudio == true })
		salesTracking = require("@src/avatar/salesTracking") :: any
		salesTracking.start()
	end

	const function track(isBundle: boolean?)
		salesTracking.trackPrompt(player, {
			{
				id = 5,
				isBundle = isBundle == true,
				origin = ORIGIN,
			},
		})
	end

	const function report(itemType: string?, id: number?)
		net.callbacks.reportPurchases(player, {
			purchasedItems = {
				{
					id = id or 5,
					itemType = itemType or "Asset",
				},
			},
		})
	end

	const function buy(isBundle: boolean?)
		track(isBundle)
		isOwned = true
		report(if isBundle then "Bundle" else "Asset")
		j.jest.advanceTimersByTime(1000)
	end

	j.beforeEach(function()
		j.jest.useFakeTimers()
		spyOnWarn()
		reportSale.mockReset()
		isReportingStarted = true
		isOwned = false
		player = createFakePlayer(1)
		productInfo = {
			UserBasePriceInRobux = 100,
			AssetTypeId = Enum.AssetType.Hat.Value,
		}
		services.Players = createFakePlayers({ player })
		services.MarketplaceService = {
			GetProductInfoAsync = function()
				return productInfo
			end,
			PlayerOwnsAssetAsync = function()
				return isOwned
			end,
			PlayerOwnsBundleAsync = function()
				return isOwned
			end,
		}
		load()
		return nil
	end)

	j.afterEach(function()
		salesTracking.destroy()
		j.jest.useRealTimers()
		return nil
	end)

	j.it("reports a sale once the player owns the item", function()
		buy()
		j.expect(reportSale.mock.calls).toEqual({
			{
				{
					itemId = "5",
					itemType = "Asset",
					itemCategory = "Hat",
					itemPrice = 100,
					category = "accessories",
					subcategory = "hats",
					searchQuery = "red",
					isFeatured = false,
				},
			},
		})
	end)

	j.it("waits a second before confirming ownership", function()
		track()
		isOwned = true
		report()
		j.jest.advanceTimersByTime(900)
		j.expect(reportSale).never.toHaveBeenCalled()
		j.jest.advanceTimersByTime(100)
		j.expect(reportSale).toHaveBeenCalledTimes(1)
	end)

	j.it("doesn't believe a report for an item the player doesn't own", function()
		track()
		report()
		j.jest.advanceTimersByTime(1000)
		j.expect(reportSale).never.toHaveBeenCalled()
	end)

	j.it("doesn't count an item owned before the prompt", function()
		isOwned = true
		buy()
		j.expect(reportSale).never.toHaveBeenCalled()
	end)

	j.it("accepts one report per prompt", function()
		track()
		isOwned = true
		report()
		report()
		j.jest.advanceTimersByTime(1000)
		j.expect(reportSale).toHaveBeenCalledTimes(1)
	end)

	j.it("ignores reports without a prompt, for another item or another type", function()
		isOwned = true
		report()
		isOwned = false
		track()
		isOwned = true
		report("Asset", 6)
		isOwned = false
		track()
		isOwned = true
		report("Bundle")
		j.jest.advanceTimersByTime(1000)
		j.expect(reportSale).never.toHaveBeenCalled()
	end)

	j.it("waits for the price check when the report comes first", function()
		const getProductInfo = services.MarketplaceService.GetProductInfoAsync
		services.MarketplaceService.GetProductInfoAsync = function()
			task.wait(5)
			return getProductInfo()
		end
		track()
		task.spawn(function()
			report()
		end)
		j.jest.advanceTimersByTime(5000)
		isOwned = true
		j.jest.advanceTimersByTime(1000)
		j.expect(reportSale).toHaveBeenCalledTimes(1)
	end)

	j.it("forgets a player who leaves with the prompt open", function()
		track()
		services.Players.leave(player)
		isOwned = true
		report()
		j.jest.advanceTimersByTime(1000)
		j.expect(reportSale).never.toHaveBeenCalled()
	end)

	j.describe("prices", function()
		const function boughtPrice(info: { [string]: any }): number?
			reportSale.mockClear()
			isOwned = false
			productInfo = info
			load()
			buy()
			return if reportSale.mock.calls[1] ~= nil then reportSale.mock.calls[1][1].itemPrice else nil
		end

		const function createDiscount(discountType: string, amount: any): any
			return {
				UserBasePriceInRobux = 100,
				PriceDiscountDetails = {
					{
						Type = discountType,
						AmountInRobux = amount,
					},
				},
			}
		end

		j.it("skips items without a whole base price", function()
			j.expect(boughtPrice({})).toBeNil()
			j.expect(boughtPrice({ UserBasePriceInRobux = -1 })).toBeNil()
			j.expect(boughtPrice({ UserBasePriceInRobux = 1.5 })).toBeNil()
			j.expect(boughtPrice({ UserBasePriceInRobux = "100" })).toBeNil()
			j.expect(boughtPrice({ UserBasePriceInRobux = 0 })).toBe(0)
		end)

		j.it("skips limiteds but not other collectibles", function()
			const function withField(key: string, value: any): any
				return {
					UserBasePriceInRobux = 100,
					[key] = value,
				}
			end
			j.expect(boughtPrice(withField("IsLimited", true))).toBeNil()
			j.expect(boughtPrice(withField("IsLimitedUnique", true))).toBeNil()
			j.expect(boughtPrice(withField("CollectiblesItemDetails", { IsLimited = true }))).toBeNil()
			j.expect(boughtPrice(withField("CollectiblesItemDetails", { IsLimited = false }))).toBe(100)
		end)

		j.it("takes off the Plus discount only for subscribers", function()
			const info = createDiscount("RobloxPlusSubscription", 10)
			j.expect(boughtPrice(info)).toBe(100)
			player.HasRobloxSubscription = true
			j.expect(boughtPrice(info)).toBe(90)
		end)

		j.it("ignores other and malformed discounts and never goes below zero", function()
			player.HasRobloxSubscription = true
			j.expect(boughtPrice(createDiscount("Other", 10))).toBe(100)
			j.expect(boughtPrice(createDiscount("RobloxPlusSubscription", "10"))).toBe(100)
			j.expect(boughtPrice(createDiscount("RobloxPlusSubscription", 500))).toBe(0)
			j.expect(boughtPrice({
				UserBasePriceInRobux = 100,
				PriceDiscountDetails = "none",
			})).toBe(100)
		end)

		j.it("skips an item whose info can't be loaded", function()
			services.MarketplaceService.GetProductInfoAsync = function()
				error("HTTP 500")
			end
			load()
			buy()
			j.expect(reportSale).never.toHaveBeenCalled()
		end)
	end)

	j.describe("item categories", function()
		const function boughtCategory(isBundle: boolean, info: { [string]: any }): string
			reportSale.mockClear()
			isOwned = false
			info.UserBasePriceInRobux = 1
			productInfo = info
			load()
			buy(isBundle)
			return reportSale.mock.calls[1][1].itemCategory
		end

		j.it("names the bundle type of a bundle", function()
			j.expect(boughtCategory(true, { BundleType = "Shoes" })).toBe("Shoes")
		end)

		j.it("falls back to Unknown", function()
			j.expect(boughtCategory(true, {})).toBe("Unknown")
			j.expect(boughtCategory(true, { BundleType = "NotABundleType" })).toBe("Unknown")
			j.expect(boughtCategory(false, {})).toBe("Unknown")
			j.expect(boughtCategory(false, { AssetTypeId = 99999 })).toBe("Unknown")
		end)
	end)

	j.it("treats prompted items as bought in Studio, where test purchases grant nothing", function()
		load(true)
		track()
		report()
		j.jest.advanceTimersByTime(1000)
		j.expect(reportSale).toHaveBeenCalledTimes(1)
	end)

	j.it("does nothing while sales reporting is off", function()
		salesTracking.destroy()
		isReportingStarted = false
		load()
		j.expect(net.callbacks.reportPurchases).toBeNil()
		j.expect(function()
			track()
		end).never
			.toThrow()
	end)
end)
