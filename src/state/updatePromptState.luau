local RunService = game:GetService("RunService")

local UpdatePromptBody = require("@src/components/UpdatePromptBody")
local cloud = require("@src/cloud")
local constants = require("@src/constants")
local isVersionOutdated = require("@src/utils/isVersionOutdated")
local promptsState = require("@src/state/promptsState")
local v = require("@packages/vide")

local lastAnnouncedVersion = constants.currentVersion
local promptGuid: string? = nil

const function promptUpdate(appConfig: cloud.AppConfig)
	promptGuid = promptsState.push({
		title = "Avalog is out of date",
		bodyOverride = function()
			return UpdatePromptBody {
				latestVersion = appConfig.latestVersion,
				features = appConfig.latestFeatures or {},
				url = constants.devforumUrl,
			}
		end,
		actions = {
			{
				text = "Got it",
			},
		},
	})
end

--[[
Only developers can update Avalog, so players in live games are never told. Each newer version is announced once, and
replaces the prompt for an older one that's still waiting.
]]
const function announceNewVersion()
	const appConfig = cloud.getAppConfig()
	if
		appConfig == nil
		or not RunService:IsStudio()
		or not isVersionOutdated(lastAnnouncedVersion, appConfig.latestVersion)
	then
		return
	end

	lastAnnouncedVersion = appConfig.latestVersion
	v.untrack(function()
		if promptGuid ~= nil then
			promptsState.pop(promptGuid)
		end
		promptUpdate(appConfig)
		return nil
	end)
end

const destroyRoot = v.root(function()
	v.effect(announceNewVersion)
end)

const updatePromptState = {}

function updatePromptState.destroy(self: typeof(updatePromptState))
	destroyRoot()
end

return updatePromptState
