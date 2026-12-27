local AssetService = game:GetService("AssetService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local net = require("@net/server")
local cloud = require("@src/cloud")
local config = require("@src/config")
local constants = require("@src/constants")
local permissions = require("@src/permissions")

type Permissions = permissions.Permissions

const DATA_STORE_CHECK_NAME = "AvalogPermissionCheck"

local disconnectGetPermissions: (() -> ())? = nil
local checkThread: thread? = nil
local isChecked = false
local hasLoadedThirdPartyAsset = false
const threadsWaitingForCheck: { thread } = {}

--[[
DataStores always work in live servers. In Studio, `GetDataStore` throws when the place is unpublished or Studio
access to API services is off.
]]
const function canUseDataStores(): boolean
	if not config.persistenceEnabled or not RunService:IsStudio() then
		return true
	end
	const success = pcall(function()
		return DataStoreService:GetDataStore(DATA_STORE_CHECK_NAME)
	end)
	return success
end

--[[
Reading `Sandboxed` can itself fail inside a sandbox without the CapabilityControl capability, which also means
Avalog is sandboxed.
]]
const function isUnsandboxed(): boolean
	local instance: Instance? = script
	while instance ~= nil and instance ~= game do
		const current = instance
		const success, isSandboxed = pcall(function()
			return current.Sandboxed
		end)
		if not success or isSandboxed then
			return false
		end
		instance = current.Parent
	end
	return true
end

--[[
`LoadAssetAsync` only loads assets the experience creator owns unless Allow Loading Third Party Assets is on, so this
loads the model of the app config's probe cosmetic, which Avalog's creator owns. The permission error can't be told
apart from a failed request. One success is enough for the rest of the server's life, so later calls return true
without loading. Yields.
]]
const function tryLoadThirdPartyAsset(): (boolean, unknown)
	if hasLoadedThirdPartyAsset then
		return true, nil
	end
	const probeCosmetic = cloud.getCosmetic(constants.permissions.probeCosmeticId)
	if probeCosmetic == nil then
		return false, `the app config has no {constants.permissions.probeCosmeticId} cosmetic`
	end
	const success, result = pcall(function()
		return AssetService:LoadAssetAsync(cloud.modelAssetId(probeCosmetic))
	end)
	if success then
		hasLoadedThirdPartyAsset = true
		result:Destroy()
	end
	return success, result
end

--[[
Retries the third-party asset load forever, since a failure may only be a failed request, and tells every client once
it works. Yields.
]]
const function retryThirdPartyAssets()
	local attempt = 0
	while true do
		attempt += 1
		task.wait(
			math.min(
				constants.permissions.assetRetryDelaySeconds * attempt,
				constants.permissions.maxAssetRetryDelaySeconds
			)
		)
		if tryLoadThirdPartyAsset() then
			const updated = table.clone(permissions.get())
			updated.thirdPartyAssets = true
			permissions.set(updated)
			net.permissionsUpdated.fireAll()
			return
		end
	end
end

const function warnMissing(checked: Permissions)
	const missingNames = {}
	for name, isGranted in checked :: { [string]: boolean } do
		if
			name == "canVerifyThirdPartyAssets"
			or (name == "thirdPartyAssets" and not checked.canVerifyThirdPartyAssets)
		then
			continue
		end
		if not isGranted then
			table.insert(missingNames, name)
		end
	end
	if #missingNames > 0 then
		warn(`Avalog won't open until these game permissions are granted: {table.concat(missingNames, ", ")}`)
	end
end

const permissionsServer = {}

function permissionsServer.start()
	if disconnectGetPermissions ~= nil then
		return
	end

	disconnectGetPermissions = net.getPermissions.setCallback(function()
		if not isChecked then
			table.insert(threadsWaitingForCheck, coroutine.running())
			coroutine.yield()
		end
		return permissions.get()
	end)

	checkThread = task.spawn(function()
		-- Studio can't load group-owned public assets in group-owned games, and the engine warns about every failed load
		const canVerifyThirdPartyAssets = not RunService:IsStudio()
		local canLoadThirdPartyAssets = false
		local loadError: unknown = nil
		if canVerifyThirdPartyAssets then
			-- Without HTTP the app config never loads, and the HTTP check still has to reach clients
			if HttpService.HttpEnabled then
				cloud.awaitAppConfig()
			end
			canLoadThirdPartyAssets, loadError = tryLoadThirdPartyAsset()
		end
		const checked: Permissions = {
			thirdPartyAssets = canLoadThirdPartyAssets,
			canVerifyThirdPartyAssets = canVerifyThirdPartyAssets,
			http = HttpService.HttpEnabled,
			studioDataStores = canUseDataStores(),
			unsandboxed = isUnsandboxed(),
		}
		permissions.set(checked)
		isChecked = true
		for _, thread in threadsWaitingForCheck do
			task.spawn(thread)
		end
		table.clear(threadsWaitingForCheck)

		warnMissing(checked)
		if not canLoadThirdPartyAssets and canVerifyThirdPartyAssets then
			warn("Avalog couldn't load a third-party asset, retrying until it can:", loadError)
			retryThirdPartyAssets()
		end
	end)
end

function permissionsServer.destroy()
	if checkThread ~= nil then
		task.cancel(checkThread)
		checkThread = nil
	end
	if disconnectGetPermissions ~= nil then
		disconnectGetPermissions()
		disconnectGetPermissions = nil
	end
end

return permissionsServer
