local HttpService = game:GetService("HttpService")

local net = require("@net/server")
local constants = require("@src/constants")
local cloud = require("@src/cloud")

type AppConfig = cloud.AppConfig

const APP_CONFIG_PATH = "/app-config.json"
const APP_CONFIG_REFRESH_SECONDS = 15 * 60

local pollThread: thread? = nil
local disconnectGetAppConfig: (() -> ())? = nil
local lastEncodedAppConfig: string? = nil

const function isItemType(value: unknown): boolean
	return value == "Asset" or value == "Bundle"
end

const function isOptionalString(value: unknown): boolean
	return value == nil or type(value) == "string"
end

const function isStringArray(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	for _, item in value :: { [unknown]: unknown } do
		if type(item) ~= "string" then
			return false
		end
	end
	return true
end

const function isOptionalStringArray(value: unknown): boolean
	return value == nil or isStringArray(value)
end

--[[
Checks that the decoded JSON matches the cloud's `AppConfigSchema`, and returns it as is. Returns nil and a reason if it
doesn't match.
]]
const function parseAppConfig(decoded: unknown): (AppConfig?, string?)
	if type(decoded) ~= "table" then
		return nil, "not an object"
	end
	const raw = decoded :: { [string]: any }
	if type(raw.latestVersion) ~= "string" then
		return nil, "latestVersion isn't a string"
	end
	if not isOptionalStringArray(raw.latestFeatures) then
		return nil, "latestFeatures isn't an array of strings"
	end
	if not isStringArray(raw.shownCosmetics) then
		return nil, "shownCosmetics isn't an array of strings"
	end
	if not isOptionalStringArray(raw.homeSectionOrdering) then
		return nil, "homeSectionOrdering isn't an array of strings"
	end
	if type(raw.featuredItems) ~= "table" or type(raw.cosmeticItems) ~= "table" then
		return nil, "featuredItems or cosmeticItems isn't an array"
	end

	for _, item: { [string]: any } in raw.featuredItems do
		if type(item) ~= "table" or type(item.itemId) ~= "string" or not isItemType(item.itemType) then
			return nil, "a featured item is malformed"
		end
	end
	for _, item: { [string]: any } in raw.cosmeticItems do
		if
			type(item) ~= "table"
			or type(item.id) ~= "string"
			or not isOptionalString(item.itemId)
			or not (item.itemType == nil or isItemType(item.itemType))
			or not isOptionalString(item.modelId)
			or not isOptionalString(item.groupId)
		then
			return nil, "a cosmetic item is malformed"
		end
	end
	return raw :: AppConfig, nil
end

--[[
Fetches the app config and stores it, telling every client when it changed. Yields. Keeps the current config if the
request fails.
]]
const function refresh()
	const success, response = pcall(function()
		return HttpService:GetAsync(constants.cloud.baseUrl .. APP_CONFIG_PATH, true)
	end)
	if not success then
		warn("Couldn't fetch the Avalog app config:", response)
		return
	end

	const decodeSuccess, decoded = pcall(function()
		return HttpService:JSONDecode(response)
	end)
	const appConfig, reason = parseAppConfig(if decodeSuccess then decoded else nil)
	if appConfig == nil then
		warn("Ignoring invalid Avalog app config:", reason or decoded)
		return
	end

	const encoded = HttpService:JSONEncode(appConfig)
	if encoded == lastEncodedAppConfig then
		return
	end
	lastEncodedAppConfig = encoded
	cloud.setAppConfig(appConfig)
	net.appConfigUpdated.fireAll()
end

const cloudServer = {}

function cloudServer.start()
	if pollThread ~= nil then
		return
	end

	disconnectGetAppConfig = net.getAppConfig.setCallback(function()
		return cloud.getAppConfig()
	end)
	pollThread = task.spawn(function()
		while true do
			refresh()
			task.wait(APP_CONFIG_REFRESH_SECONDS)
		end
	end)
end

function cloudServer.destroy()
	if pollThread ~= nil then
		task.cancel(pollThread)
		pollThread = nil
	end
	if disconnectGetAppConfig ~= nil then
		disconnectGetAppConfig()
		disconnectGetAppConfig = nil
	end
end

return cloudServer
