const HttpService = game:GetService("HttpService")

const j = require("@devPackages/JestGlobals")
local createFakeHttpService = require("../support/createFakeHttpService")
local createFakeRunService = require("../support/createFakeRunService")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

const REFRESH_MILLISECONDS = 15 * 60 * 1000

const function createAppConfig(overrides: { [string]: any }?): any
	const appConfig: { [string]: any } = {
		latestVersion = "2.1.0",
		shownCosmetics = { "wings" },
		featuredItems = {
			{
				itemId = "5",
				itemType = "Asset",
			},
		},
		cosmeticItems = {
			{
				id = "wings",
				modelId = "1",
			},
		},
	}
	for key, value in overrides or {} do
		appConfig[key] = value
	end
	return appConfig
end

j.describe("cloudServer", function()
	local cloud: any
	local cloudServer: any
	local warnMock: any
	local httpService: any

	const function respondWith(value: any)
		httpService.GetAsync.mockImplementation(function()
			return HttpService:JSONEncode(value)
		end)
	end

	j.beforeEach(function()
		j.jest.resetModules()
		j.jest.useFakeTimers()
		warnMock = spyOnWarn()
		net.appConfigUpdated.fireAll.mockReset()
		httpService = createFakeHttpService()
		services.HttpService = httpService
		services.RunService = createFakeRunService()
		respondWith(createAppConfig())
		cloud = require("@src/cloud") :: any
		cloudServer = require("@src/cloud/server") :: any
		return nil
	end)

	j.afterEach(function()
		cloudServer.destroy()
		j.jest.useRealTimers()
		return nil
	end)

	j.it("fetches the config on start, stores it and tells clients", function()
		cloudServer.start()
		j.expect(httpService.GetAsync).toHaveBeenCalledWith(httpService, "https://getavalog.com/app-config.json", true)
		j.expect(cloud.getAppConfig()).toEqual(createAppConfig())
		j.expect(net.callbacks.getAppConfig()).toEqual(createAppConfig())
		j.expect(net.appConfigUpdated.fireAll).toHaveBeenCalledTimes(1)
	end)

	j.it("answers nil until a config has loaded", function()
		httpService.GetAsync.mockImplementation(function()
			error("HTTP 500")
		end)
		cloudServer.start()
		j.expect(net.callbacks.getAppConfig()).toBeNil()
	end)

	j.it("tells clients again only when the config changes", function()
		cloudServer.start()
		j.jest.advanceTimersByTime(REFRESH_MILLISECONDS)
		j.expect(httpService.GetAsync).toHaveBeenCalledTimes(2)
		j.expect(net.appConfigUpdated.fireAll).toHaveBeenCalledTimes(1)
		respondWith(createAppConfig({ latestVersion = "3.0.0" }))
		j.jest.advanceTimersByTime(REFRESH_MILLISECONDS)
		j.expect(net.appConfigUpdated.fireAll).toHaveBeenCalledTimes(2)
		j.expect(cloud.getAppConfig().latestVersion).toBe("3.0.0")
	end)

	j.it("keeps the last config and keeps polling after a failure", function()
		cloudServer.start()
		httpService.GetAsync.mockImplementation(function()
			error("HTTP 500")
		end)
		j.jest.advanceTimersByTime(REFRESH_MILLISECONDS)
		j.expect(cloud.getAppConfig().latestVersion).toBe("2.1.0")
		j.expect(warnMock).toHaveBeenCalledTimes(1)
		respondWith(createAppConfig({ latestVersion = "3.0.0" }))
		j.jest.advanceTimersByTime(REFRESH_MILLISECONDS)
		j.expect(cloud.getAppConfig().latestVersion).toBe("3.0.0")
	end)

	j.it("accepts every optional cosmetic field", function()
		const cosmeticItem = {
			id = "linked",
			itemId = "50",
			itemType = "Asset",
			modelId = "1",
			groupId = "9",
		}
		respondWith(createAppConfig({ cosmeticItems = { cosmeticItem } }))
		cloudServer.start()
		j.expect(cloud.getCosmetic("linked")).toEqual(cosmeticItem)
	end)

	j.it("accepts a list of the latest features", function()
		respondWith(createAppConfig({ latestFeatures = { "Outfits", "Search" } }))
		cloudServer.start()
		j.expect(cloud.getAppConfig().latestFeatures).toEqual({ "Outfits", "Search" })
	end)

	j.it("accepts a Home section ordering", function()
		respondWith(createAppConfig({ homeSectionOrdering = { "all", "featured" } }))
		cloudServer.start()
		j.expect(cloud.getAppConfig().homeSectionOrdering).toEqual({ "all", "featured" })
	end)

	j.it("needs the list of shown cosmetics", function()
		const appConfig = createAppConfig()
		appConfig.shownCosmetics = nil
		respondWith(appConfig)
		cloudServer.start()
		j.expect(cloud.getAppConfig()).toBeNil()
	end)

	j.it("ignores a config that doesn't match the schema", function()
		const invalidConfigs: { any } = {
			"text",
			createAppConfig({ latestVersion = 2 }),
			createAppConfig({ latestFeatures = "Outfits" }),
			createAppConfig({ latestFeatures = { "Outfits", 5 } }),
			createAppConfig({ shownCosmetics = "wings" }),
			createAppConfig({ shownCosmetics = { "wings", 5 } }),
			createAppConfig({ homeSectionOrdering = "all" }),
			createAppConfig({ homeSectionOrdering = { "all", 5 } }),
			createAppConfig({ featuredItems = "none" }),
			createAppConfig({ cosmeticItems = 5 }),
			createAppConfig({ featuredItems = { "5" } }),
			createAppConfig({ featuredItems = { { itemId = "5" } } }),
			createAppConfig({
				featuredItems = {
					{
						itemId = 5,
						itemType = "Asset",
					},
				},
			}),
			createAppConfig({
				featuredItems = {
					{
						itemId = "5",
						itemType = "Gamepass",
					},
				},
			}),
			createAppConfig({ cosmeticItems = { { modelId = "1" } } }),
			createAppConfig({
				cosmeticItems = {
					{
						id = "wings",
						modelId = 1,
					},
				},
			}),
			createAppConfig({
				cosmeticItems = {
					{
						id = "wings",
						groupId = 1,
					},
				},
			}),
			createAppConfig({
				cosmeticItems = {
					{
						id = "wings",
						itemType = "Gamepass",
					},
				},
			}),
		}
		for index, invalidConfig in invalidConfigs do
			respondWith(invalidConfig)
			cloudServer.start()
			cloudServer.destroy()
			j.expect(cloud.getAppConfig()).toBeNil()
			j.expect(warnMock).toHaveBeenCalledTimes(index)
		end
	end)

	j.it("ignores a response that isn't JSON", function()
		for _, response in { "<html></html>", "", "null" } do
			httpService.GetAsync.mockReturnValue(response)
			httpService.GetAsync.mockImplementation(function()
				return response
			end)
			cloudServer.start()
			cloudServer.destroy()
			j.expect(cloud.getAppConfig()).toBeNil()
		end
		j.expect(warnMock).toHaveBeenCalledTimes(3)
	end)

	j.it("starts once, and cancels polling when destroyed", function()
		cloudServer.start()
		cloudServer.start()
		j.expect(httpService.GetAsync).toHaveBeenCalledTimes(1)
		const cancelMock: any = task.cancel
		cancelMock.mockClear()
		cloudServer.destroy()
		j.expect(cancelMock).toHaveBeenCalledTimes(1)
		j.expect(net.callbacks.getAppConfig).toBeNil()
	end)
end)
