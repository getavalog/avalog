const j = require("@devPackages/JestGlobals")
local createFakeHttpService = require("../support/createFakeHttpService")
local createFakeRunService = require("../support/createFakeRunService")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

j.describe("permissions", function()
	local permissions: any
	j.beforeEach(function()
		j.jest.resetModules()
		permissions = require("@src/permissions") :: any
		return nil
	end)

	j.it("counts everything as granted until told otherwise", function()
		j.expect(permissions.get()).toBe(permissions.allGranted)
		j.expect(permissions.isMissingAny(permissions.get())).toBe(false)
	end)

	j.it("notices any single missing permission", function()
		for name in permissions.allGranted do
			if name == "canVerifyThirdPartyAssets" then
				continue
			end
			const checked = table.clone(permissions.allGranted)
			checked[name] = false
			j.expect(permissions.isMissingAny(checked)).toBe(true)
			permissions.set(checked)
			j.expect(permissions.get()[name]).toBe(false)
		end
	end)

	j.it("withholds avatars only while third-party assets are known to be off", function()
		const checked = table.clone(permissions.allGranted)
		checked.http = false
		j.expect(permissions.canApplyAvatars(checked)).toBe(true)
		checked.thirdPartyAssets = false
		j.expect(permissions.canApplyAvatars(checked)).toBe(false)
		checked.canVerifyThirdPartyAssets = false
		j.expect(permissions.canApplyAvatars(checked)).toBe(true)
	end)

	j.it("makes waiting threads and listeners wait for the first set", function()
		local answer: any = nil
		task.spawn(function()
			answer = permissions.awaitChecked()
		end)
		const listener = j.jest.fn()
		const disconnect = permissions.onChanged(function()
			listener()
		end)
		j.expect(answer).toBeNil()

		const checked = table.clone(permissions.allGranted)
		checked.http = false
		permissions.set(checked)
		j.expect(answer).toBe(checked)
		j.expect(listener).toHaveBeenCalledTimes(1)
		j.expect(permissions.awaitChecked()).toBe(checked)

		disconnect()
		permissions.set(permissions.allGranted)
		j.expect(listener).toHaveBeenCalledTimes(1)
	end)

	j.it("doesn't count third-party assets as missing when they can't be verified", function()
		const checked = table.clone(permissions.allGranted)
		checked.thirdPartyAssets = false
		checked.canVerifyThirdPartyAssets = false
		j.expect(permissions.isMissingAny(checked)).toBe(false)

		checked.http = false
		j.expect(permissions.isMissingAny(checked)).toBe(true)
	end)
end)

j.describe("permissionsServer", function()
	local permissionsServer: any
	local cloud: any
	local config: any
	local loadAsset: any
	local getDataStore: any
	local warnMock: any

	const function failRequest()
		error("not allowed")
	end

	const function setCosmetics(cosmeticItems: { any })
		cloud.setAppConfig({
			latestVersion = "1.0.0",
			shownCosmetics = {},
			featuredItems = {},
			cosmeticItems = cosmeticItems,
		})
	end

	const function setProbeCosmetic()
		setCosmetics({
			{
				id = "avalogSparkles",
				modelId = "7",
			},
		})
	end

	const function load(isStudio: boolean, hasAppConfig: boolean?)
		j.jest.resetModules()
		services.RunService = createFakeRunService({ IsStudio = isStudio })
		config = require("@src/config") :: any
		cloud = require("@src/cloud") :: any
		if hasAppConfig ~= false then
			setProbeCosmetic()
		end
		permissionsServer = require("@src/permissions/server") :: any
	end

	j.beforeEach(function()
		j.jest.useFakeTimers()
		warnMock = spyOnWarn()
		net.permissionsUpdated.fireAll.mockReset()
		loadAsset = j.jest.fn(function()
			return Instance.new("Model")
		end)
		getDataStore = j.jest.fn()
		services.HttpService = createFakeHttpService()
		services.AssetService = { LoadAssetAsync = loadAsset }
		services.DataStoreService = { GetDataStore = getDataStore }
		load(false)
		return nil
	end)

	j.afterEach(function()
		permissionsServer.destroy()
		j.jest.useRealTimers()
		return nil
	end)

	j.it("grants everything when every check passes", function()
		permissionsServer.start()
		const checked = net.callbacks.getPermissions()
		j.expect(checked.thirdPartyAssets).toBe(true)
		j.expect(checked.canVerifyThirdPartyAssets).toBe(true)
		j.expect(checked.http).toBe(true)
		j.expect(checked.studioDataStores).toBe(true)
		j.expect(loadAsset).toHaveBeenCalledWith(services.AssetService, 7)
	end)

	j.it("waits for the app config before loading its probe cosmetic", function()
		load(false, false)
		permissionsServer.start()
		local answer: any = nil
		task.spawn(function()
			answer = net.callbacks.getPermissions()
		end)
		j.expect(answer).toBeNil()
		j.expect(loadAsset).never.toHaveBeenCalled()

		setProbeCosmetic()
		j.expect(answer.thirdPartyAssets).toBe(true)
		j.expect(loadAsset).toHaveBeenCalledWith(services.AssetService, 7)
	end)

	j.it("doesn't wait for an app config that can't load without HTTP", function()
		services.HttpService.HttpEnabled = false
		load(false, false)
		permissionsServer.start()
		const checked = net.callbacks.getPermissions()
		j.expect(checked.http).toBe(false)
		j.expect(checked.thirdPartyAssets).toBe(false)
		j.expect(loadAsset).never.toHaveBeenCalled()
	end)

	j.it("retries until the app config has the probe cosmetic", function()
		load(false, false)
		setCosmetics({})
		permissionsServer.start()
		j.expect(net.callbacks.getPermissions().thirdPartyAssets).toBe(false)
		j.expect(loadAsset).never.toHaveBeenCalled()

		setProbeCosmetic()
		j.jest.advanceTimersByTime(2000)
		j.expect(net.callbacks.getPermissions().thirdPartyAssets).toBe(true)
		j.expect(net.permissionsUpdated.fireAll).toHaveBeenCalledTimes(1)
	end)

	j.it("reports HTTP requests being off", function()
		services.HttpService.HttpEnabled = false
		permissionsServer.start()
		j.expect(net.callbacks.getPermissions().http).toBe(false)
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)

	j.it("checks DataStores only in Studio with persistence on", function()
		getDataStore.mockImplementation(failRequest)
		permissionsServer.start()
		j.expect(net.callbacks.getPermissions().studioDataStores).toBe(true)

		load(true)
		permissionsServer.start()
		j.expect(net.callbacks.getPermissions().studioDataStores).toBe(false)

		load(true)
		config.persistenceEnabled = false
		permissionsServer.start()
		j.expect(net.callbacks.getPermissions().studioDataStores).toBe(true)
	end)

	j.it("makes clients wait for the first check", function()
		loadAsset.mockImplementation(function()
			task.wait(5)
			return Instance.new("Model")
		end)
		permissionsServer.start()
		const answers: { any } = {}
		for _ = 1, 2 do
			task.spawn(function()
				const answer = net.callbacks.getPermissions()
				table.insert(answers, answer)
			end)
		end
		j.expect(#answers).toBe(0)
		j.jest.advanceTimersByTime(5000)
		j.expect(#answers).toBe(2)
		j.expect(answers[1].thirdPartyAssets).toBe(true)
	end)

	j.it("keeps retrying third-party assets, then tells clients", function()
		loadAsset.mockImplementation(failRequest)
		permissionsServer.start()
		j.expect(net.callbacks.getPermissions().thirdPartyAssets).toBe(false)
		j.jest.advanceTimersByTime(2000)
		j.expect(loadAsset).toHaveBeenCalledTimes(2)
		j.jest.advanceTimersByTime(3900)
		j.expect(loadAsset).toHaveBeenCalledTimes(2)
		loadAsset.mockImplementation(function()
			return Instance.new("Model")
		end)
		j.expect(net.permissionsUpdated.fireAll).never.toHaveBeenCalled()
		j.jest.advanceTimersByTime(100)
		j.expect(net.permissionsUpdated.fireAll).toHaveBeenCalledTimes(1)
		j.expect(net.callbacks.getPermissions().thirdPartyAssets).toBe(true)
		j.jest.advanceTimersByTime(600000)
		j.expect(loadAsset).toHaveBeenCalledTimes(3)
	end)

	j.it("skips the third-party check in Studio, without warning or retrying", function()
		load(true)
		permissionsServer.start()
		const checked = net.callbacks.getPermissions()
		j.expect(checked.thirdPartyAssets).toBe(false)
		j.expect(checked.canVerifyThirdPartyAssets).toBe(false)
		j.expect(warnMock).never.toHaveBeenCalled()
		j.jest.advanceTimersByTime(600000)
		j.expect(loadAsset).never.toHaveBeenCalled()
	end)

	j.it("never waits more than a minute between retries", function()
		loadAsset.mockImplementation(failRequest)
		permissionsServer.start()
		for attempt = 1, 30 do
			j.jest.advanceTimersByTime(math.min(attempt * 2, 60) * 1000)
		end
		const callCount = #loadAsset.mock.calls
		j.jest.advanceTimersByTime(60000)
		j.expect(#loadAsset.mock.calls).toBe(callCount + 1)
	end)

	j.it("starts once and stops answering when destroyed", function()
		permissionsServer.start()
		permissionsServer.start()
		j.expect(loadAsset).toHaveBeenCalledTimes(1)
		permissionsServer.destroy()
		j.expect(net.callbacks.getPermissions).toBeNil()
	end)
end)
