--[[
The game settings Avalog needs. The server checks them (`permissions/server`) and the client gets them from the
server (`state/permissionsState`), storing them here. Until they arrive, every permission counts as granted, so the
menu isn't blocked by a slow or failed request. `thirdPartyAssets` only blocks while `canVerifyThirdPartyAssets` is
true, and Avalog avatars are withheld while it's known to be missing.
]]

local v = require("@packages/vide")

export type Permissions = {
	thirdPartyAssets: boolean,
	canVerifyThirdPartyAssets: boolean,
	http: boolean,
	studioDataStores: boolean,
	unsandboxed: boolean,
}

const ALL_GRANTED: Permissions = {
	thirdPartyAssets = true,
	canVerifyThirdPartyAssets = true,
	http = true,
	studioDataStores = true,
	unsandboxed = true,
}

const permissionsSource = v.source(ALL_GRANTED)
local hasBeenSet = false
const threadsWaitingForSet: { thread } = {}
const changedListeners: { [{}]: () -> () } = {}

const permissions = {
	allGranted = ALL_GRANTED,
}

function permissions.get(): Permissions
	return permissionsSource()
end

function permissions.set(newPermissions: Permissions)
	permissionsSource(newPermissions)
	hasBeenSet = true
	for _, thread in threadsWaitingForSet do
		task.spawn(thread, newPermissions)
	end
	table.clear(threadsWaitingForSet)
	for _, listener in changedListeners do
		task.spawn(listener)
	end
end

--[[
Yields until the permissions have been set at least once, then returns them.
]]
function permissions.awaitChecked(): Permissions
	if hasBeenSet then
		return permissionsSource()
	end
	table.insert(threadsWaitingForSet, coroutine.running())
	return coroutine.yield()
end

--[[
Calls `listener` whenever the permissions are set. Returns a function that disconnects it.
]]
function permissions.onChanged(listener: () -> ()): () -> ()
	const key = {}
	changedListeners[key] = listener
	return function()
		changedListeners[key] = nil
	end
end

const function hasThirdPartyAssets(checked: Permissions): boolean
	return checked.thirdPartyAssets or not checked.canVerifyThirdPartyAssets
end

function permissions.isMissingAny(checked: Permissions): boolean
	return not (hasThirdPartyAssets(checked) and checked.http and checked.studioDataStores and checked.unsandboxed)
end

--[[
Whether Avalog avatars may be applied: not while third-party assets are known to be off, since their items would
fail to load.
]]
function permissions.canApplyAvatars(checked: Permissions): boolean
	return hasThirdPartyAssets(checked)
end

return permissions
