local AvatarEditorService = game:GetService("AvatarEditorService")
local RunService = game:GetService("RunService")

local v = require("@packages/vide")
local cloud = require("@src/cloud")
local config = require("@src/config")
local constants = require("@src/constants")
local avatarAssetTypes = require("@src/utils/avatarAssetTypes")
local createPager = require("@src/utils/createPager")
local deepEquals = require("@src/utils/deepEquals")
local getProductInfo = require("@src/utils/getProductInfo")
local mapConcurrently = require("@src/utils/mapConcurrently")
local parseItemIdQuery = require("@src/utils/parseItemIdQuery")
local searchCatalog = require("@src/utils/searchCatalog")
local requestInventoryAccess = require("@src/utils/requestInventoryAccess")
local avalogState = require("./avalogState")

export type Item = {
	id: number,
	name: string,
	creator: string,
	description: string?,
	price: number?, -- nil when off sale
	isBundle: boolean?,
	isOutfit: boolean?,
	assetType: Enum.AvatarAssetType?,
	cosmetic: boolean?,
	cosmeticId: string?,
}

type CatalogFilter = constants.CatalogFilter

type SearchFilter = {
	assetTypes: { Enum.AvatarAssetType }?,
	bundleTypes: { Enum.BundleType }?,
}

type Search = {
	category: string,
	subcategory: string?,
	query: string,
	sort: string,
	filters: { [CatalogFilter]: true },
}

--[[
Asset and bundle types searched for each category and subcategory, keyed by their ids in
constants.categories. A subcategory's filter replaces its category's.
]]
const SEARCH_FILTERS: { [string]: SearchFilter } = {
	body = {
		assetTypes = {
			Enum.AvatarAssetType.DynamicHead,
			Enum.AvatarAssetType.EyebrowAccessory,
			Enum.AvatarAssetType.EyelashAccessory,
		},
		bundleTypes = {
			Enum.BundleType.BodyParts,
			Enum.BundleType.DynamicHeadAvatar,
			Enum.BundleType.DynamicHead,
		},
	},
	bodies = {
		bundleTypes = { Enum.BundleType.BodyParts, Enum.BundleType.DynamicHeadAvatar },
	},
	heads = {
		assetTypes = { Enum.AvatarAssetType.DynamicHead },
		bundleTypes = { Enum.BundleType.DynamicHead },
	},
	eyebrows = {
		assetTypes = { Enum.AvatarAssetType.EyebrowAccessory },
	},
	eyelashes = {
		assetTypes = { Enum.AvatarAssetType.EyelashAccessory },
	},

	clothing = {
		assetTypes = avatarAssetTypes.clothing,
		bundleTypes = { Enum.BundleType.Shoes },
	},
	shirts = {
		assetTypes = { Enum.AvatarAssetType.ShirtAccessory },
	},
	tShirts = {
		assetTypes = { Enum.AvatarAssetType.TShirtAccessory },
	},
	sweaters = {
		assetTypes = { Enum.AvatarAssetType.SweaterAccessory },
	},
	jackets = {
		assetTypes = { Enum.AvatarAssetType.JacketAccessory },
	},
	pants = {
		assetTypes = { Enum.AvatarAssetType.PantsAccessory },
	},
	shorts = {
		assetTypes = { Enum.AvatarAssetType.ShortsAccessory },
	},
	dresses = {
		assetTypes = { Enum.AvatarAssetType.DressSkirtAccessory },
	},
	shoes = {
		assetTypes = { Enum.AvatarAssetType.LeftShoeAccessory, Enum.AvatarAssetType.RightShoeAccessory },
		bundleTypes = { Enum.BundleType.Shoes },
	},
	classicShirts = {
		assetTypes = { Enum.AvatarAssetType.Shirt },
	},
	classicTShirts = {
		assetTypes = { Enum.AvatarAssetType.TShirt },
	},
	classicPants = {
		assetTypes = { Enum.AvatarAssetType.Pants },
	},

	accessories = {
		assetTypes = avatarAssetTypes.rigidAccessories,
	},
	hats = {
		assetTypes = { Enum.AvatarAssetType.Hat },
	},
	hair = {
		assetTypes = { Enum.AvatarAssetType.HairAccessory },
	},
	face = {
		assetTypes = { Enum.AvatarAssetType.FaceAccessory },
	},
	neck = {
		assetTypes = { Enum.AvatarAssetType.NeckAccessory },
	},
	shoulder = {
		assetTypes = { Enum.AvatarAssetType.ShoulderAccessory },
	},
	front = {
		assetTypes = { Enum.AvatarAssetType.FrontAccessory },
	},
	back = {
		assetTypes = { Enum.AvatarAssetType.BackAccessory },
	},
	waist = {
		assetTypes = { Enum.AvatarAssetType.WaistAccessory },
	},

	animations = {
		assetTypes = avatarAssetTypes.emotes,
		bundleTypes = { Enum.BundleType.Animations },
	},
	emotes = {
		assetTypes = avatarAssetTypes.emotes,
	},
	animationPacks = {
		bundleTypes = { Enum.BundleType.Animations },
	},

	makeup = {
		assetTypes = avatarAssetTypes.makeup,
	},
	faceMakeup = {
		assetTypes = { Enum.AvatarAssetType.FaceMakeup },
	},
	lips = {
		assetTypes = { Enum.AvatarAssetType.LipMakeup },
	},
	eyes = {
		assetTypes = { Enum.AvatarAssetType.EyeMakeup },
	},
}

--[[
Asset types listed in the inventory category and each of its subcategories, keyed by their ids in
constants.categories. Gear is left out because HumanoidDescriber can't equip it.
]]
const INVENTORY_ASSET_TYPES: { [string]: { Enum.AvatarAssetType } } = {
	inventory = avatarAssetTypes.combine({
		avatarAssetTypes.accessories,
		avatarAssetTypes.classicClothing,
		avatarAssetTypes.makeup,
		avatarAssetTypes.animations,
		avatarAssetTypes.bodyParts,
		avatarAssetTypes.emotes,
	}),
	inventoryBody = avatarAssetTypes.combine({
		avatarAssetTypes.bodyParts,
		avatarAssetTypes.facialFeatures,
	}),
	inventoryClothing = avatarAssetTypes.clothing,
	inventoryAccessories = avatarAssetTypes.rigidAccessories,
	inventoryAnimations = avatarAssetTypes.combine({
		avatarAssetTypes.emotes,
		avatarAssetTypes.animations,
	}),
	inventoryMakeup = avatarAssetTypes.makeup,
}

-- Real catalog emotes, used when the catalog can't be searched (stories, edit mode, useMockCatalog)
const MOCK_ITEMS: { Item } = {
	{
		id = 4646306583,
		name = "Curtsy",
		creator = "Roblox",
		description = "Bow with a graceful curtsy.",
		price = 75,
		assetType = Enum.AvatarAssetType.EmoteAnimation,
	},
	{
		id = 3823158750,
		name = "Godlike",
		creator = "Roblox",
		description = "Raise your arms and soak in the power.",
		price = 75,
		assetType = Enum.AvatarAssetType.EmoteAnimation,
	},
	{
		id = 4849499887,
		name = "Happy",
		creator = "Roblox",
		description = "Show everyone how happy you are.",
		price = 75,
		assetType = Enum.AvatarAssetType.EmoteAnimation,
	},
	{
		id = 5104377791,
		name = "Hero Landing",
		creator = "Roblox",
		description = "Land on one knee like a hero.",
		price = 75,
		assetType = Enum.AvatarAssetType.EmoteAnimation,
	},
}

const function mockItems(count: number, cosmetic: boolean?): { Item }
	const items = {}
	for index = 1, count do
		const item = table.clone(MOCK_ITEMS[(index - 1) % #MOCK_ITEMS + 1])
		item.cosmetic = cosmetic
		table.insert(items, item)
	end
	return items
end

const function canSearch(): boolean
	return RunService:IsRunning()
end

--[[
Catalog search results give the asset type as an id or a name, depending on the endpoint
]]
const function parseAssetType(value: unknown): Enum.AvatarAssetType?
	if type(value) == "number" then
		return Enum.AvatarAssetType:FromValue(value)
	elseif type(value) == "string" then
		return Enum.AvatarAssetType:FromName(value)
	end
	return nil
end

-- SaleLocationType values for items sold only in their creator's experiences. ExperiencesDevApiOnly is how free UGC
-- limiteds are given out, and the cheapest limiteds are full of them.
const CREATOR_EXPERIENCES_SALE_LOCATIONS: { [string]: true } = {
	MyExperiencesOnly = true,
	ExperiencesDevApiOnly = true,
}

const function isCreatorOfThisExperience(entry: any): boolean
	const creatorType = if game.CreatorType == Enum.CreatorType.Group then "Group" else "User"
	return entry.CreatorType == creatorType and entry.CreatorTargetId == game.CreatorId
end

const function isSoldOut(entry: any): boolean
	const isCollectible = table.find(entry.ItemRestrictions or {}, "Collectible") ~= nil
	return isCollectible and entry.UnitsAvailableForConsumption == 0 and not entry.HasResellers
end

--[[
Whether the player can get the item, here or in the catalog shop. Catalog results also include items given out only in
other experiences, which often show up as free. Off sale items have no Price, or a "Off Sale" PriceStatus with a
leftover Price.
]]
const function isObtainable(entry: any): boolean
	if entry.Price == nil or entry.PriceStatus == "Off Sale" or isSoldOut(entry) then
		return false
	end
	if CREATOR_EXPERIENCES_SALE_LOCATIONS[entry.SaleLocationType] then
		return isCreatorOfThisExperience(entry)
	end
	return entry.SaleLocationType ~= "ExperiencesById"
end

--[[
Items that can't be obtained are left out unless `includeOffsale` is set, in which case they're shown as off sale
]]
const function toItems(entries: { any }, includeOffsale: boolean): { Item }
	const items: { Item } = {}
	for _, entry in entries do
		const isEntryObtainable = isObtainable(entry)
		if not isEntryObtainable and not includeOffsale then
			continue
		end

		const isAsset = entry.ItemType == "Asset"
		table.insert(items, {
			id = entry.Id,
			name = entry.Name,
			creator = entry.CreatorName,
			description = entry.Description,
			price = if isEntryObtainable then entry.Price else nil,
			isBundle = entry.ItemType == "Bundle",
			assetType = if isAsset then parseAssetType(entry.AssetType) else nil,
			cosmetic = isAsset and cloud.getLinkedCosmetic(entry.Id) ~= nil,
		})
	end
	return items
end

--[[
Loads a search's results a page at a time
]]
type ItemSource = {
	loadNext: () -> { Item },
	isFinished: () -> boolean,
}

const function catalogSource(pager: createPager.Pager, includeOffsale: boolean): ItemSource
	return {
		--[[
		Keeps loading until a page's worth is left after filtering, so the grid stays tall enough to scroll. Capped,
		since every request counts towards the experience-wide rate limit.
		]]
		loadNext = function()
			const items: { Item } = {}
			local pagesLoaded = 0
			repeat
				const page = pager.loadNext()
				pagesLoaded += 1
				const pageItems = toItems(page, includeOffsale)
				table.move(pageItems, 1, #pageItems, #items + 1, items)
			until #page == 0
				or #items >= constants.catalog.pageSize
				or pager.finished
				or pagesLoaded >= constants.catalog.maxPagesPerLoad
			return items
		end,
		isFinished = function()
			return pager.finished
		end,
	}
end

const function ownedAssetItem(entry: any): Item
	return {
		id = entry.AssetId,
		name = entry.Name,
		creator = "",
		assetType = parseAssetType(entry.AssetType),
	}
end

const function outfitItem(entry: any): Item
	return {
		id = entry.Id,
		name = entry.Name,
		creator = "",
		isOutfit = true,
	}
end

--[[
GetInventory and GetOutfits have no keyword search, so the query filters names here. Their pages don't include
creators or prices; owned items have nothing to buy anyway.
]]
const function inventorySource(pager: createPager.Pager, query: string, toItem: (entry: any) -> Item): ItemSource
	const lowercaseQuery = string.lower(query)

	const function matchesQuery(name: string): boolean
		return string.find(string.lower(name), lowercaseQuery, 1, true) ~= nil
	end

	return {
		-- Keeps loading until a page's worth matches, so a narrow query doesn't leave the grid too short to scroll
		loadNext = function()
			const items: { Item } = {}
			repeat
				const page = pager.loadNext()
				for _, entry in page do
					if matchesQuery(entry.Name) then
						table.insert(items, toItem(entry))
					end
				end
			until #page == 0 or #items >= constants.catalog.pageSize or pager.finished
			return items
		end,
		isFinished = function()
			return pager.finished
		end,
	}
end

const function searchOutfits(query: string): ItemSource?
	const success, pages = pcall(function()
		return AvatarEditorService:GetOutfitsAsync(Enum.OutfitSource.Created, Enum.OutfitType.Avatar)
	end)
	if not success then
		warn("Outfit search failed:", pages)
		return nil
	end

	return inventorySource(createPager(pages), query, outfitItem)
end

const function searchInventory(subcategory: string?, query: string): ItemSource?
	if not requestInventoryAccess() then
		return nil
	end

	if subcategory == "inventoryOutfits" then
		return searchOutfits(query)
	end

	const assetTypes = (if subcategory ~= nil then INVENTORY_ASSET_TYPES[subcategory] else nil)
		or INVENTORY_ASSET_TYPES.inventory
	const success, pages = pcall(AvatarEditorService.GetInventory, AvatarEditorService, assetTypes)
	if not success then
		warn("Inventory search failed:", pages)
		return nil
	end

	return inventorySource(createPager(pages :: InventoryPages), query, ownedAssetItem)
end

const function findSortType(sort: string): Enum.CatalogSortType
	for _, option in constants.catalog.sorts do
		if option.id == sort then
			return option.sortType
		end
	end
	return Enum.CatalogSortType.Relevance
end

--[[
Inventory searches ignore sorts and filters. The offsale filter also includes items that can't be obtained. The
cosmetics filter is handled by `catalogState.refresh` instead.
]]
const function search(
	category: string,
	subcategory: string?,
	query: string,
	sort: string,
	filters: { [CatalogFilter]: true }
): ItemSource?
	if not canSearch() then
		return nil
	end

	if category == "inventory" then
		return searchInventory(subcategory, query)
	end

	const params = CatalogSearchParams.new()
	params.SearchKeyword = query
	params.IncludeOffSale = filters.offsale == true
	params.Limit = constants.catalog.pageSize
	params.SortType = findSortType(sort)
	if filters.limited then
		params.SalesTypeFilter = Enum.SalesTypeFilter.Collectibles
		-- Free limiteds are almost all given out in their creator's experiences, so isObtainable drops them. Sorted by
		-- price, they fill the first thousand or so results and would leave the grid empty.
		if not filters.offsale then
			params.MinPrice = 1
		end
	end
	if filters.byRoblox then
		params.CreatorName = "Roblox"
	end

	const filter = (if subcategory ~= nil then SEARCH_FILTERS[subcategory] else nil) or SEARCH_FILTERS[category]
	if filter ~= nil then
		params.AssetTypes = filter.assetTypes or {}
		params.BundleTypes = filter.bundleTypes or {}
	end

	const success, pages = pcall(AvatarEditorService.SearchCatalog, AvatarEditorService, params)
	if not success then
		warn("Catalog search failed:", pages)
		return nil
	end

	return catalogSource(createPager(pages :: CatalogPages), filters.offsale == true)
end

const function searchHomeSection(searchParameters: constants.HomeSectionSearchParameters): { Item }
	const pages = searchCatalog({
		categoryFilter = searchParameters.categoryFilter,
		sortType = searchParameters.sortType,
		sortAggregation = searchParameters.sortAggregation,
		includeOffSale = false,
		minPrice = searchParameters.minPrice,
		limit = searchParameters.limit,
	})
	if pages == nil then
		return {}
	end

	const items = toItems(pages:GetCurrentPage(), false)
	return table.move(items, 1, #items, 1, {})
end

const function itemFromProductInfo(assetId: number, info: { [string]: any }): Item
	const assetTypeId: number? = info.AssetTypeId
	return {
		id = assetId,
		name = info.Name,
		creator = if info.Creator ~= nil then (info.Creator :: any).Name else "",
		description = info.Description,
		price = if info.IsForSale then info.PriceInRobux or info.UserBasePriceInRobux or 0 else nil,
		assetType = if assetTypeId ~= nil then Enum.AvatarAssetType:FromValue(assetTypeId) else nil,
		cosmetic = cloud.getLinkedCosmetic(assetId) ~= nil,
	}
end

const function bundleFromProductInfo(bundleId: number, info: { [string]: any }): Item
	const item = itemFromProductInfo(bundleId, info)
	item.isBundle = true
	item.assetType = nil
	item.cosmetic = false
	return item
end

--[[
A catalog-less cosmetic as an item, named after its model's asset
]]
const function cosmeticItem(cosmetic: cloud.Cosmetic, model: Item): Item
	return {
		id = 0,
		name = model.name,
		creator = model.creator,
		description = model.description,
		cosmetic = true,
		cosmeticId = cosmetic.id,
	}
end

--[[
Cosmetics as items, with linked ones as their catalog asset. Cosmetics whose product info can't be loaded are left out.
Yields.
]]
const function getCosmeticItems(cosmetics: { cloud.Cosmetic }): { Item }
	const items: { Item } = {}
	for _, cosmetic in cosmetics do
		const linkedAssetId = cloud.linkedAssetId(cosmetic)
		const assetId = linkedAssetId or cloud.modelAssetId(cosmetic)
		const info = getProductInfo(assetId, Enum.InfoType.Asset)
		if info == nil then
			continue
		end

		const item = itemFromProductInfo(assetId, info)
		table.insert(items, if linkedAssetId ~= nil then item else cosmeticItem(cosmetic, item))
	end
	return items
end

--[[
The listed items, in order. Items whose product info can't be loaded are left out. Yields.
]]
const function getListedItems(listedItems: { cloud.Item }): { Item }
	const items: { Item } = {}
	for _, listedItem in listedItems do
		const id = tonumber(listedItem.itemId)
		if id == nil then
			continue
		end

		const isBundle = listedItem.itemType == "Bundle"
		const info = getProductInfo(id, if isBundle then Enum.InfoType.Bundle else Enum.InfoType.Asset)
		if info == nil then
			continue
		end

		table.insert(items, if isBundle then bundleFromProductInfo(id, info) else itemFromProductInfo(id, info))
	end
	return items
end

--[[
The avatar items with the queried id, the asset before the bundle. Ids of other kinds of assets find nothing. Yields.
]]
const function findItemsById(itemIdQuery: parseItemIdQuery.ItemIdQuery): { Item }
	const infoTypes: { Enum.InfoType } = {}
	if itemIdQuery.includesAssets then
		table.insert(infoTypes, Enum.InfoType.Asset)
	end
	if itemIdQuery.includesBundles then
		table.insert(infoTypes, Enum.InfoType.Bundle)
	end

	const foundItems = mapConcurrently(infoTypes, function(infoType): Item | false
		const info = getProductInfo(itemIdQuery.id, infoType)
		if info == nil then
			return false
		elseif infoType == Enum.InfoType.Bundle then
			return bundleFromProductInfo(itemIdQuery.id, info)
		end
		const item = itemFromProductInfo(itemIdQuery.id, info)
		return if item.assetType ~= nil then item else false
	end)

	const items: { Item } = {}
	for index = 1, #infoTypes do
		const item = foundItems[index]
		if item then
			table.insert(items, item)
		end
	end
	return items
end

const function searchCosmetics(query: string): { Item }
	const lowercaseQuery = string.lower(query)
	const items: { Item } = {}
	for _, item in getCosmeticItems(cloud.getShownCosmetics()) do
		if string.find(string.lower(item.name), lowercaseQuery, 1, true) ~= nil then
			table.insert(items, item)
		end
	end
	return items
end

const catalogState = {
	items = v.source({}) :: v.Source<{ Item }>,
	sections = v.source({}) :: v.Source<{ [string]: { Item } }>,
	loading = v.source(false) :: v.Source<boolean>,
}

-- Results from an older request are dropped if a newer one started
local requestId = 0
local sectionsRequestId = 0
local featuredItemsRequestId = 0
local promotedSectionRequestId = 0
local cosmeticsSectionRequestId = 0

local loadedSections: { [string]: { Item } } = {}
local featuredItems: { Item } = {}

-- Pages of the latest search. Nil when it showed mock items or failed, so there's nothing more to load.
local itemsSource: ItemSource? = nil
local itemKeysFoundById: { [string]: true } = {}

local latestSearch: Search? = nil

--[[
Sample items, the same ones used when the catalog can't be searched. Stories use these too.
]]
function catalogState.mockItems(count: number, cosmetic: boolean?): { Item }
	return mockItems(count, cosmetic)
end

function catalogState.itemFromProductInfo(assetId: number, info: { [string]: any }): Item
	return itemFromProductInfo(assetId, info)
end

--[[
A catalog-less cosmetic as an item, named after `model`, its model's asset. Nil if the id is unknown or linked.
]]
function catalogState.cosmeticItem(cosmeticId: string, model: Item): Item?
	const cosmetic = cloud.getCosmetic(cosmeticId)
	return if cosmetic ~= nil and cloud.linkedAssetId(cosmetic) == nil then cosmeticItem(cosmetic, model) else nil
end

function catalogState.thumbnail(item: Item, size: number?): string
	const pixels = size or 150
	const cosmetic = if item.cosmeticId ~= nil then cloud.getCosmetic(item.cosmeticId) else nil
	if cosmetic ~= nil then
		return `rbxthumb://type=Asset&id={cloud.modelAssetId(cosmetic)}&w={pixels}&h={pixels}`
	end
	const thumbnailType = if item.isOutfit then "Outfit" elseif item.isBundle then "BundleThumbnail" else "Asset"
	return `rbxthumb://type={thumbnailType}&id={item.id}&w={pixels}&h={pixels}`
end

function catalogState.formatPrice(item: Item): string?
	if item.price == nil then
		return nil
	end
	return if item.price == 0 then "Free" else tostring(item.price)
end

const function itemKey(item: Item): string
	return `{if item.isOutfit then "outfit" elseif item.isBundle then "bundle" else "asset"}{item.id}`
end

const function withoutItemsFoundById(items: { Item }): { Item }
	const remainingItems: { Item } = {}
	for _, item in items do
		if not itemKeysFoundById[itemKey(item)] then
			table.insert(remainingItems, item)
		end
	end
	return remainingItems
end

const function readSearch(): Search
	return {
		category = avalogState.category(),
		subcategory = (avalogState.subcategory :: () -> string?)(),
		query = avalogState.query(),
		sort = avalogState.sort(),
		filters = avalogState.filters(),
	}
end

--[[
A query holding an item id or link also shows that item first, whatever the category and filters. A link searches for
nothing else.
]]
function catalogState.refresh()
	requestId += 1
	const id = requestId
	const currentSearch = readSearch()
	const query, filters = currentSearch.query, currentSearch.filters
	latestSearch = currentSearch

	catalogState.loading(true)
	task.spawn(function()
		const itemIdQuery = if canSearch() then parseItemIdQuery(query) else nil
		const itemsFoundById = if itemIdQuery ~= nil then findItemsById(itemIdQuery) else {}
		const isKeywordSearched = itemIdQuery == nil or not itemIdQuery.isLink
		const isCosmeticsSearch = filters.cosmetics == true and canSearch()
		const source = if isCosmeticsSearch or not isKeywordSearched
			then nil
			else search(currentSearch.category, currentSearch.subcategory, query, currentSearch.sort, filters)
		const items = if not isKeywordSearched
			then {}
			elseif isCosmeticsSearch then searchCosmetics(query)
			elseif source ~= nil then source.loadNext()
			elseif canSearch() then {}
			else mockItems(constants.catalog.pageSize, filters.cosmetics)
		if id == requestId then
			itemsSource = source
			itemKeysFoundById = {}
			for _, item in itemsFoundById do
				itemKeysFoundById[itemKey(item)] = true
			end
			const shownItems = table.clone(itemsFoundById)
			const keywordItems = withoutItemsFoundById(items)
			table.move(keywordItems, 1, #keywordItems, #shownItems + 1, shownItems)
			catalogState.items(shownItems)
			catalogState.loading(false)
		end
	end)
end

--[[
Whether the shown items can be kept for the current search. Empty results are searched again, in case the search
failed, except in the inventory, which only refreshes after a purchase.
]]
const function hasCurrentItems(): boolean
	const currentSearch = readSearch()
	if not deepEquals(currentSearch, latestSearch) then
		return false
	end
	return currentSearch.category == "inventory"
		or v.untrack(function()
			return catalogState.loading() or #catalogState.items() > 0
		end)
end

--[[
Makes the inventory load again the next time the menu opens, if it's what the catalog is showing.
]]
function catalogState.markInventoryStale()
	if latestSearch ~= nil and latestSearch.category == "inventory" then
		latestSearch = nil
	end
end

--[[
Appends the next page of the latest search. Does nothing while a page is loading or after the last one.
]]
function catalogState.loadMoreItems()
	const source = itemsSource
	if source == nil or source.isFinished() or catalogState.loading() then
		return
	end

	const id = requestId
	catalogState.loading(true)
	task.spawn(function()
		const page = withoutItemsFoundById(source.loadNext())
		if id ~= requestId then
			return
		end

		const items = table.clone(catalogState.items())
		table.move(page, 1, #page, #items + 1, items)
		catalogState.items(items)
		catalogState.loading(false)
	end)
end

--[[
Shows the loaded sections, with the featured items first in the sections that take them. Items already featured are
left out of the rest of those sections.
]]
const function showSections()
	const sections: { [string]: { Item } } = {}
	for _, section in constants.homeSections do
		const items = loadedSections[section.id] or {}
		if not section.withFeaturedItems or #featuredItems == 0 then
			sections[section.id] = items
			continue
		end

		const combined = table.clone(featuredItems)
		const isFeatured: { [string]: true } = {}
		for _, item in featuredItems do
			isFeatured[itemKey(item)] = true
		end
		for _, item in items do
			if not isFeatured[itemKey(item)] then
				table.insert(combined, item)
			end
		end
		sections[section.id] = combined
	end
	catalogState.sections(sections)
end

--[[
Whether the item is one of the app config's featured items.
]]
function catalogState.isFeatured(item: Item): boolean
	const key = itemKey(item)
	for _, featuredItem in featuredItems do
		if itemKey(featuredItem) == key then
			return true
		end
	end
	return false
end

const function loadFeaturedItems(appConfigFeaturedItems: { cloud.Item })
	featuredItemsRequestId += 1
	const id = featuredItemsRequestId
	-- Deferred so the effect that calls this doesn't track the sections it writes, even when nothing yields
	task.defer(function()
		const items = getListedItems(appConfigFeaturedItems)
		if id == featuredItemsRequestId then
			featuredItems = items
			showSections()
		end
	end)
end

const function loadCosmeticsSection(cosmetics: { cloud.Cosmetic })
	cosmeticsSectionRequestId += 1
	const id = cosmeticsSectionRequestId
	task.spawn(function()
		const items = getCosmeticItems(cosmetics)
		if id == cosmeticsSectionRequestId then
			loadedSections.cosmetics = items
			showSections()
		end
	end)
end

--[[
Lists `config.promotedItems` in the promoted section, or sample items when the catalog can't be searched. Reads the
config when called, so the client loader calls it again on start, after games have changed the config.
]]
function catalogState.loadPromotedSection()
	promotedSectionRequestId += 1
	const id = promotedSectionRequestId
	const promotedItems: { cloud.Item } = {}
	for _, item in config.promotedItems or {} do
		table.insert(promotedItems, {
			itemId = tostring(item.itemId),
			itemType = item.itemType,
		})
	end

	if #promotedItems == 0 or not canSearch() then
		loadedSections.promoted = mockItems(#promotedItems)
		showSections()
		return
	end

	loadedSections.promoted = {}
	showSections()
	task.spawn(function()
		const items = getListedItems(promotedItems)
		if id == promotedSectionRequestId then
			loadedSections.promoted = items
			showSections()
		end
	end)
end

--[[
Fills each home section. Sections with `searchParameters` search the catalog, the cosmetics section lists the shown
cosmetics (reloading whenever they change) and the promoted section lists `config.promotedItems`, in the background,
updating as their results arrive; the rest (and every section when the catalog can't be searched) show sample items.
Sections with `withFeaturedItems` list the app config's featured items first.
]]
function catalogState.loadSections()
	sectionsRequestId += 1
	const id = sectionsRequestId

	const sections: { [string]: { Item } } = {}
	const loaders: { [string]: () -> { Item } } = {}
	for _, section in constants.homeSections do
		const searchParameters = section.searchParameters
		if section.id == "promoted" then
			sections[section.id] = {}
		elseif not canSearch() then
			sections[section.id] = mockItems(constants.catalog.pageSize, section.id == "cosmetics")
		elseif section.id == "cosmetics" then
			sections[section.id] = {}
		elseif searchParameters ~= nil then
			sections[section.id] = {}
			loaders[section.id] = function()
				return searchHomeSection(searchParameters)
			end
		else
			sections[section.id] = mockItems(constants.catalog.pageSize)
		end
	end
	-- Set before any loader runs, since a loader that doesn't yield would otherwise be overwritten
	loadedSections = sections
	catalogState.loadPromotedSection()
	if canSearch() then
		loadCosmeticsSection(cloud.getShownCosmetics())
	end

	for sectionId, loadItems in loaders do
		task.spawn(function()
			const items = loadItems()
			if id ~= sectionsRequestId then
				return
			end

			loadedSections[sectionId] = items
			showSections()
		end)
	end
end

catalogState.loadSections()
catalogState.items(mockItems(constants.catalog.pageSize))

const destroyRoot = v.root(function()
	v.effect(function()
		const appConfig = cloud.getAppConfig()
		loadFeaturedItems(if appConfig ~= nil then appConfig.featuredItems else {})
	end)

	v.effect(function()
		const cosmetics = cloud.getShownCosmetics()
		if canSearch() then
			-- Deferred so this effect doesn't track the sections it writes
			task.defer(loadCosmeticsSection, cosmetics)
		end
	end)

	v.effect(function()
		if avalogState.open() and not hasCurrentItems() then
			catalogState.refresh()
		end
	end)
end)

function catalogState.destroy(_self: typeof(catalogState))
	destroyRoot()
end

return catalogState
