const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createFakeRunService = require("../support/createFakeRunService")
local mockServices = require("../support/mockServices")

const services: { [string]: any } = {}
mockServices(services)
j.jest.mock(avalogModule.components.UpdatePromptBody, function()
	return function(props: any)
		return props
	end
end)

j.describe("updatePromptState", function()
	local cloud: any
	local constants: any
	local promptsState: any
	local updatePromptState: any

	const function setLatestVersion(latestVersion: string, latestFeatures: { string }?)
		cloud.setAppConfig({
			latestVersion = latestVersion,
			shownCosmetics = {},
			latestFeatures = latestFeatures,
			featuredItems = {},
			cosmeticItems = {},
		})
	end

	const function load(isStudio: boolean)
		j.jest.resetModules()
		services.RunService = createFakeRunService({ IsStudio = isStudio })
		cloud = require("@src/cloud")
		constants = require("@src/constants")
		constants.currentVersion = "2.0.0"
		promptsState = require("@src/state/promptsState")
	end

	const function start()
		updatePromptState = require("@src/state/updatePromptState")
	end

	j.beforeEach(function()
		load(true)
		return nil
	end)

	const function destroy()
		if updatePromptState ~= nil then
			updatePromptState:destroy()
			updatePromptState = nil
		end
	end

	j.afterEach(function()
		destroy()
		return nil
	end)

	j.it("lists the missing features when the loaded config has a newer version", function()
		setLatestVersion("2.1.0", { "Outfits", "Search" })
		start()
		j.expect(promptsState.current().bodyOverride()).toEqual({
			latestVersion = "2.1.0",
			features = { "Outfits", "Search" },
			url = constants.devforumUrl,
		})
		j.expect(promptsState.queue()).toHaveLength(1)
	end)

	j.it("stays quiet until an updated config has a newer version", function()
		start()
		j.expect(promptsState.current()).toBeNil()
		setLatestVersion("2.0.0", { "Outfits" })
		setLatestVersion("1.9.0", { "Outfits" })
		j.expect(promptsState.current()).toBeNil()
		setLatestVersion("2.0.1", { "Search" })
		j.expect(promptsState.current().bodyOverride().features).toEqual({ "Search" })
	end)

	j.it("prompts without a list when the config has no features", function()
		start()
		setLatestVersion("2.1.0")
		j.expect(promptsState.current().bodyOverride().features).toEqual({})
	end)

	j.it("doesn't repeat a dismissed version, but announces the next one", function()
		start()
		setLatestVersion("2.1.0", { "Outfits" })
		promptsState.pop(promptsState.current().guid)
		setLatestVersion("2.1.0", { "Outfits", "Search" })
		j.expect(promptsState.current()).toBeNil()
		setLatestVersion("2.2.0", { "Emotes" })
		j.expect(promptsState.current().bodyOverride().features).toEqual({ "Emotes" })
	end)

	j.it("replaces its waiting prompt when an even newer version arrives", function()
		start()
		promptsState.push({ title = "Reset?" })
		setLatestVersion("2.1.0", { "Outfits" })
		setLatestVersion("2.2.0", { "Emotes" })
		const queue = promptsState.queue()
		j.expect(queue).toHaveLength(2)
		j.expect(queue[1].title).toBe("Reset?")
		j.expect(queue[2].bodyOverride().features).toEqual({ "Emotes" })
	end)

	j.it("never prompts players outside Studio", function()
		load(false)
		setLatestVersion("2.1.0", { "Outfits" })
		start()
		setLatestVersion("2.2.0", { "Emotes" })
		j.expect(promptsState.current()).toBeNil()
	end)

	j.it("stops prompting once destroyed", function()
		start()
		destroy()
		setLatestVersion("2.1.0", { "Outfits" })
		j.expect(promptsState.current()).toBeNil()
	end)
end)
