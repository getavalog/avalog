--[[
Avalog cloud data, mirroring the app config served by avalog-cloud (`apps/web/lib/app-config.ts`). The server
fetches it (`cloud/server`) and the client gets it from the server (`state/appConfigState`); both store it here.
Lookups read a Vide source, so reactive code updates when a new config arrives, and they never yield.
The built-in group cosmetic is always included, whatever the cloud returns.
]]

local config = require("@src/config")
local v = require("@packages/vide")

export type ItemType = "Asset" | "Bundle"

export type Item = {
	itemId: string,
	itemType: ItemType,
}

export type CosmeticItem = {
	id: string,
	itemId: string?,
	itemType: ItemType?,
	modelId: string?,
	groupId: string?,
}

export type AppConfig = {
	latestVersion: string,
	latestFeatures: { string }?,
	featuredItems: { Item },
	cosmeticItems: { CosmeticItem },
	shownCosmetics: { string },
	homeSectionOrdering: { string }?,
}

export type Cosmetic = CosmeticItem

type CosmeticIndex = {
	cosmetics: { Cosmetic },
	byId: { [string]: Cosmetic },
	byLinkedAssetId: { [number]: Cosmetic },
}

const GROUP_COSMETIC_ID = "groupCosmetic"

--[[
Developers may change the config after this module loads, so it's read on every access. Nil in games without a group,
since the cosmetic would otherwise be free for everyone.
]]
const function getGroupCosmetic(): Cosmetic?
	const groupCosmetic = config.groupCosmetic
	if groupCosmetic.groupId == nil then
		return nil
	end
	return {
		id = GROUP_COSMETIC_ID,
		modelId = tostring(groupCosmetic.modelId),
		groupId = tostring(groupCosmetic.groupId),
	}
end

--[[
Whether a cosmetic can be used. Bundle-linked cosmetics aren't supported yet, and every id must be a number.
]]
const function isUsableCosmetic(cosmetic: Cosmetic): boolean
	if cosmetic.modelId == nil or tonumber(cosmetic.modelId) == nil then
		return false
	end
	if cosmetic.groupId ~= nil and tonumber(cosmetic.groupId) == nil then
		return false
	end
	if cosmetic.itemType == "Bundle" then
		return false
	end
	return cosmetic.itemId == nil or tonumber(cosmetic.itemId) ~= nil
end

const function indexCosmetics(cosmeticItems: { CosmeticItem }): CosmeticIndex
	const indexed: CosmeticIndex = {
		cosmetics = {},
		byId = {},
		byLinkedAssetId = {},
	}

	for _, cosmetic in cosmeticItems do
		if not isUsableCosmetic(cosmetic) then
			warn(`Skipping unsupported cosmetic {cosmetic.id}`)
			continue
		end
		if indexed.byId[cosmetic.id] ~= nil or cosmetic.id == GROUP_COSMETIC_ID then
			continue
		end

		table.insert(indexed.cosmetics, cosmetic)
		indexed.byId[cosmetic.id] = cosmetic
		const linkedAssetId = if cosmetic.itemId ~= nil then tonumber(cosmetic.itemId) else nil
		if linkedAssetId ~= nil then
			indexed.byLinkedAssetId[linkedAssetId] = cosmetic
		end
	end
	return indexed
end

const appConfig = v.source(nil :: AppConfig?) :: v.Source<AppConfig?>
const index = v.source(indexCosmetics({})) :: v.Source<CosmeticIndex>
const threadsWaitingForAppConfig: { thread } = {}

const cloud = {}

--[[
The current app config, reactively. Nil until it has loaded, and always in stories and edit mode.
]]
function cloud.getAppConfig(): AppConfig?
	return (appConfig :: () -> AppConfig?)()
end

--[[
Yields until an app config has loaded, then returns it.
]]
function cloud.awaitAppConfig(): AppConfig
	const current = (appConfig :: () -> AppConfig?)()
	if current ~= nil then
		return current
	end
	table.insert(threadsWaitingForAppConfig, coroutine.running())
	return coroutine.yield()
end

function cloud.setAppConfig(newAppConfig: AppConfig)
	index(indexCosmetics(newAppConfig.cosmeticItems))
	appConfig(newAppConfig)

	const waitingThreads = table.clone(threadsWaitingForAppConfig)
	table.clear(threadsWaitingForAppConfig)
	for _, thread in waitingThreads do
		task.spawn(thread, newAppConfig)
	end
end

--[[
The cosmetics listed in the catalog, reactively: the group cosmetic, then the app config's `shownCosmetics` in its
order. Unknown and repeated ids are skipped. Other cosmetics can still be worn.
]]
function cloud.getShownCosmetics(): { Cosmetic }
	const cosmetics: { Cosmetic } = {}
	const groupCosmetic = getGroupCosmetic()
	if groupCosmetic ~= nil then
		table.insert(cosmetics, groupCosmetic)
	end

	const appConfig = cloud.getAppConfig()
	const byId = index().byId
	const isShown: { [string]: boolean } = {}
	for _, cosmeticId in if appConfig ~= nil then appConfig.shownCosmetics else {} do
		const cosmetic = byId[cosmeticId]
		if cosmetic ~= nil and not isShown[cosmeticId] then
			table.insert(cosmetics, cosmetic)
			isShown[cosmeticId] = true
		end
	end
	return cosmetics
end

function cloud.getCosmetic(id: string): Cosmetic?
	if id == GROUP_COSMETIC_ID then
		return getGroupCosmetic()
	end
	return index().byId[id]
end

function cloud.getLinkedCosmetic(assetId: number): Cosmetic?
	return index().byLinkedAssetId[assetId]
end

function cloud.modelAssetId(cosmetic: Cosmetic): number
	return tonumber(cosmetic.modelId) :: number
end

--[[
The catalog asset a cosmetic is linked to, or nil for a catalog-less cosmetic
]]
function cloud.linkedAssetId(cosmetic: Cosmetic): number?
	return if cosmetic.itemId ~= nil then tonumber(cosmetic.itemId) else nil
end

function cloud.groupId(cosmetic: Cosmetic): number?
	return if cosmetic.groupId ~= nil then tonumber(cosmetic.groupId) else nil
end

return cloud
