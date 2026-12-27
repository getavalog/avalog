const HttpService = game:GetService("HttpService")

const j = require("@devPackages/JestGlobals")
local createFakeHttpService = require("../support/createFakeHttpService")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

const REPORT_MILLISECONDS = 15 * 60 * 1000

local httpService: any
local warnMock: any

j.beforeEach(function()
	j.jest.resetModules()
	j.jest.useFakeTimers()
	warnMock = spyOnWarn()
	httpService = createFakeHttpService()
	services.HttpService = httpService
	services.RunService = createFakeRunService()
	services.Players = createFakePlayers()
	return nil
end)

j.afterEach(function()
	j.jest.useRealTimers()
	return nil
end)

const function postedBody(call: number): any
	return HttpService:JSONDecode(httpService.PostAsync.mock.calls[call][3])
end

j.describe("isAnalyticsEnabled", function()
	j.it("is on in live servers", function()
		const isAnalyticsEnabled = require("@src/cloud/isAnalyticsEnabled")
		j.expect(isAnalyticsEnabled()).toBe(true)
	end)

	j.it("is on in Studio only for the development place", function()
		services.RunService = createFakeRunService({ IsStudio = true })
		const isAnalyticsEnabled = require("@src/cloud/isAnalyticsEnabled")
		const constants = require("@src/constants")
		constants.cloud.isDevelopmentSession = false
		j.expect(isAnalyticsEnabled()).toBe(false)
		constants.cloud.isDevelopmentSession = true
		j.expect(isAnalyticsEnabled()).toBe(true)
	end)
end)

j.describe("salesReporting", function()
	const SALE = {
		itemId = "5",
		itemType = "Asset" :: "Asset",
		itemCategory = "Hat",
		itemPrice = 100,
		category = "accessories",
		subcategory = "hats",
		searchQuery = "",
		isFeatured = false,
	}
	local salesReporting: any

	j.beforeEach(function()
		salesReporting = require("@src/cloud/salesReporting") :: any
		return nil
	end)

	j.it("posts a sale only between start and destroy", function()
		salesReporting.reportSale(SALE)
		j.expect(httpService.PostAsync).never.toHaveBeenCalled()
		salesReporting.start()
		j.expect(salesReporting.isStarted()).toBe(true)
		salesReporting.reportSale(SALE)
		j.expect(httpService.PostAsync).toHaveBeenCalledTimes(1)
		j.expect(httpService.PostAsync.mock.calls[1][2]).toBe("https://getavalog.com/api/sales")
		const body = postedBody(1)
		j.expect(body).toEqual(j.expect.objectContaining(SALE))
		j.expect(body.avalogVersion).toBe(require("@src/constants").currentVersion)
		salesReporting.destroy()
		salesReporting.reportSale(SALE)
		j.expect(httpService.PostAsync).toHaveBeenCalledTimes(1)
	end)

	j.it("stays off when analytics are", function()
		services.RunService.IsStudio = function()
			return true
		end
		salesReporting.start()
		j.expect(salesReporting.isStarted()).toBe(false)
	end)

	j.it("warns once and doesn't retry a failed post", function()
		httpService.PostAsync.mockImplementation(function()
			error("HTTP 500")
		end)
		salesReporting.start()
		salesReporting.reportSale(SALE)
		j.expect(httpService.PostAsync).toHaveBeenCalledTimes(1)
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)
end)

j.describe("usageReporting", function()
	local usageReporting: any
	local player: any

	const function setMenuOpen(isOpen: boolean, openingPlayer: any?)
		net.callbacks.recordMenuOpen(openingPlayer or player, isOpen)
	end

	j.beforeEach(function()
		player = createFakePlayer(1)
		services.Players = createFakePlayers({ player })
		usageReporting = require("@src/cloud/usageReporting") :: any
		usageReporting.start()
		return nil
	end)

	j.afterEach(function()
		usageReporting.destroy()
		return nil
	end)

	j.it("reports players already here and how long they've played", function()
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(httpService.PostAsync.mock.calls[1][2]).toBe("https://getavalog.com/api/usage")
		j.expect(postedBody(1)).toEqual(j.expect.objectContaining({
			avalogSessions = 0,
			avalogTime = 0,
			playSessions = 1,
			playTime = 900,
			uniqueSessions = 1,
			uniqueAvalogSessions = 0,
		}))
	end)

	j.it("reports only what was gained since the last report", function()
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		const body = postedBody(2)
		j.expect(body.playSessions).toBe(0)
		j.expect(body.uniqueSessions).toBe(0)
		j.expect(body.playTime).toBe(900)
	end)

	j.it("covers a failed report with the next one", function()
		httpService.PostAsync.mockImplementationOnce(function()
			error("HTTP 500")
		end)
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(warnMock).toHaveBeenCalledTimes(1)
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(postedBody(2).playSessions).toBe(1)
		j.expect(postedBody(2).playTime).toBe(1800)
	end)

	j.it("posts nothing while the server is empty", function()
		services.Players.leave(player)
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(httpService.PostAsync).toHaveBeenCalledTimes(1)
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(httpService.PostAsync).toHaveBeenCalledTimes(1)
	end)

	j.it("counts a returning player as another session but not another unique", function()
		services.Players.leave(player)
		services.Players.join(createFakePlayer(1))
		services.Players.join(createFakePlayer(2))
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		const body = postedBody(1)
		j.expect(body.playSessions).toBe(3)
		j.expect(body.uniqueSessions).toBe(2)
	end)

	j.it("counts menu opens and the time the menu was open", function()
		setMenuOpen(true)
		j.jest.advanceTimersByTime(10000)
		setMenuOpen(false)
		j.jest.advanceTimersByTime(5000)
		setMenuOpen(true)
		j.jest.advanceTimersByTime(20000)
		setMenuOpen(false)
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		const body = postedBody(1)
		j.expect(body.avalogSessions).toBe(2)
		j.expect(body.uniqueAvalogSessions).toBe(1)
		j.expect(body.avalogTime).toBe(30)
	end)

	j.it("counts the time of a menu that's still open, without counting it twice", function()
		setMenuOpen(true)
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(postedBody(1).avalogTime).toBe(900)
		j.jest.advanceTimersByTime(1000)
		setMenuOpen(false)
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(postedBody(2).avalogTime).toBe(1)
		j.expect(postedBody(2).avalogSessions).toBe(0)
	end)

	j.it("ends the menu time of a player who leaves with it open", function()
		setMenuOpen(true)
		j.jest.advanceTimersByTime(5000)
		services.Players.leave(player)
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(postedBody(1).avalogTime).toBe(5)
		j.expect(postedBody(1).playTime).toBe(5)
	end)

	j.it("counts at most one open a second and ignores repeated messages", function()
		for _ = 1, 10 do
			setMenuOpen(true)
			setMenuOpen(true)
			setMenuOpen(false)
			setMenuOpen(false)
		end
		j.jest.advanceTimersByTime(1000)
		setMenuOpen(true)
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(postedBody(1).avalogSessions).toBe(2)
	end)

	j.it("ignores menu messages from a player who isn't playing", function()
		setMenuOpen(true, createFakePlayer(99))
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(postedBody(1).avalogSessions).toBe(0)
	end)

	j.it("starts once, and starts over after it's destroyed", function()
		usageReporting.start()
		j.expect(services.Players.PlayerAdded:getConnectionCount()).toBe(1)
		usageReporting.destroy()
		j.expect(net.callbacks.recordMenuOpen).toBeNil()
		j.expect(services.Players.PlayerAdded:getConnectionCount()).toBe(0)
		j.jest.clearAllTimers()
		usageReporting.start()
		j.jest.advanceTimersByTime(REPORT_MILLISECONDS)
		j.expect(postedBody(1).playSessions).toBe(1)
	end)

	j.it("doesn't start while analytics are off", function()
		usageReporting.destroy()
		services.RunService.IsStudio = function()
			return true
		end
		usageReporting.start()
		j.expect(net.callbacks.recordMenuOpen).toBeNil()
	end)
end)
