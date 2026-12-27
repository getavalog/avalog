const j = require("@devPackages/JestGlobals")
local createFakePlayers = require("../support/createFakePlayers")
local createFakeRunService = require("../support/createFakeRunService")
local createSignal = require("../support/createSignal")
local flushDeferred = require("../support/flushDeferred")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const services: { [string]: any } = {}
mockServices(services)

const PAGE_SIZE = 30

const function createEntry(id: number, overrides: { [string]: any }?): any
	const entry: { [string]: any } = {
		Id = id,
		Name = `Item{id}`,
		CreatorName = "Creator",
		ItemType = "Asset",
		AssetType = "Hat",
		Price = 10,
	}
	for key, value in overrides or {} do
		entry[key] = value
	end
	return entry
end

const function createEntries(first: number, last: number, overrides: { [string]: any }?): { any }
	const entries = {}
	for id = first, last do
		table.insert(entries, createEntry(id, overrides))
	end
	return entries
end

const function createPages(pageList: { { any } }): any
	const pages: { [string]: any } = {
		index = 1,
		IsFinished = #pageList <= 1,
	}

	function pages.AdvanceToNextPageAsync(self: any)
		self.index += 1
		self.IsFinished = self.index >= #pageList
	end

	function pages.GetCurrentPage(self: any): { any }
		return pageList[self.index]
	end

	return pages
end

j.describe("catalogState", function()
	local catalogState: any
	local avalogState: any
	local cloud: any
	local editor: any
	local pageList: { { any } }
	local productInfoById: { [number]: any }
	local bundleInfoById: { [number]: any }

	const function load(isRunning: boolean)
		j.jest.resetModules()
		services.RunService = createFakeRunService({ IsRunning = isRunning })
		const config: any = require("@src/config")
		config.groupCosmetic.groupId = 463515448
		config.promotedItems = {}
		cloud = require("@src/cloud")
		avalogState = require("@src/state/avalogState")
		catalogState = require("@src/state/catalogState")
		flushDeferred()
		editor.SearchCatalog.mockClear()
	end

	const function itemIds(items: { any }): { number }
		const ids = {}
		for _, item in items do
			table.insert(ids, item.id)
		end
		return ids
	end

	const function lastSearch(): any
		const calls = editor.SearchCatalog.mock.calls
		return calls[#calls][2]
	end

	const function search(category: string, subcategory: string?): any
		avalogState.setCategory(category)
		avalogState.setSubcategory(subcategory)
		catalogState.refresh()
		return lastSearch()
	end

	j.beforeEach(function()
		spyOnWarn()
		pageList = { {} }
		productInfoById = {}
		bundleInfoById = {}
		editor = {
			SearchCatalog = j.jest.fn(function()
				return createPages(pageList)
			end),
			GetInventory = j.jest.fn(function()
				return createPages(pageList)
			end),
			GetOutfitsAsync = j.jest.fn(function()
				return createPages(pageList)
			end),
			PromptAllowInventoryReadAccess = function()
				task.defer(function()
					editor.PromptAllowInventoryReadAccessCompleted:fire(editor.accessResult)
				end)
			end,
			PromptAllowInventoryReadAccessCompleted = createSignal(),
			accessResult = Enum.AvatarPromptResult.Success,
		}
		services.AvatarEditorService = editor
		services.Players = createFakePlayers()
		services.MarketplaceService = {
			GetProductInfoAsync = function(_, id, infoType)
				const infoById = if infoType == Enum.InfoType.Bundle then bundleInfoById else productInfoById
				return infoById[id] or error("not found")
			end,
		}
		load(true)
		return nil
	end)

	j.describe("outside a running game", function()
		j.beforeEach(function()
			load(false)
			return nil
		end)

		j.it("shows mock items without searching", function()
			catalogState.refresh()
			j.expect(#catalogState.items()).toBe(PAGE_SIZE)
			j.expect(catalogState.loading()).toBe(false)
			j.expect(editor.SearchCatalog).never.toHaveBeenCalled()
		end)

		j.it("shows mock cosmetics for the cosmetics filter", function()
			avalogState.setFilter("cosmetics", true)
			catalogState.refresh()
			j.expect(catalogState.items()[1].cosmetic).toBe(true)
		end)

		j.it("fills every home section but an empty promoted one", function()
			const constants = require("@src/constants")
			for _, section in constants.homeSections do
				j.expect(#catalogState.sections()[section.id]).toBe(if section.id == "promoted" then 0 else PAGE_SIZE)
			end
		end)

		j.it("shows a sample item for each promoted item", function()
			const config: any = require("@src/config")
			config.promotedItems = {
				{
					itemId = 1,
					itemType = "Asset",
				},
				{
					itemId = 2,
					itemType = "Bundle",
				},
			}
			catalogState.loadPromotedSection()
			j.expect(#catalogState.sections().promoted).toBe(2)
			j.expect(editor.SearchCatalog).never.toHaveBeenCalled()
		end)

		j.it("has nothing more to load", function()
			catalogState.refresh()
			catalogState.loadMoreItems()
			j.expect(#catalogState.items()).toBe(PAGE_SIZE)
		end)

		j.it("makes any number of mock items", function()
			j.expect(catalogState.mockItems(0)).toEqual({})
			const items = catalogState.mockItems(5)
			j.expect(items[5].id).toBe(items[1].id)
			j.expect(items[5]).never.toBe(items[1])
		end)
	end)

	j.describe("search parameters", function()
		j.it("uses the query, sort and default options", function()
			avalogState.setQuery("cat ears")
			avalogState.setSort("lowPrice")
			const params = search("accessories")
			j.expect(params.SearchKeyword).toBe("cat ears")
			j.expect(params.SortType).toBe(Enum.CatalogSortType.PriceLowToHigh)
			j.expect(params.IncludeOffSale).toBe(false)
			j.expect(params.Limit).toBe(PAGE_SIZE)
		end)

		j.it("falls back to relevance for an unknown sort", function()
			avalogState.setSort("unknown")
			j.expect(search("accessories").SortType).toBe(Enum.CatalogSortType.Relevance)
		end)

		j.it("gives a subcategory's types priority over its category's", function()
			j.expect(#search("accessories").AssetTypes).toBe(8)
			j.expect(search("accessories", "hats").AssetTypes).toEqual({ Enum.AvatarAssetType.Hat })
			j.expect(search("animations", "animationPacks").AssetTypes).toEqual({})
			j.expect(lastSearch().BundleTypes).toEqual({ Enum.BundleType.Animations })
		end)

		j.it("has types for every searchable category and subcategory", function()
			const constants = require("@src/constants")
			for _, category in constants.categories do
				if category.id == "home" or category.id == "customize" or category.id == "inventory" then
					continue
				end
				const ids: { string | false } = { false }
				for _, subcategory in category.subcategories or {} do
					table.insert(ids, subcategory.id)
				end
				for _, subcategoryId in ids do
					const params = search(category.id, subcategoryId or nil)
					j.expect(#params.AssetTypes + #params.BundleTypes).toBeGreaterThan(0)
				end
			end
		end)

		j.it("doesn't limit types when searching everything", function()
			const params = search("all")
			j.expect(#params.AssetTypes + #params.BundleTypes).toBe(0)
		end)

		j.it("leaves out free limiteds unless offsale items are included", function()
			avalogState.setFilter("limited", true)
			const params = search("all")
			j.expect(params.SalesTypeFilter).toBe(Enum.SalesTypeFilter.Collectibles)
			j.expect(params.MinPrice).toBe(1)
			avalogState.setFilter("offsale", true)
			j.expect(search("all").MinPrice).toBe(0)
			j.expect(lastSearch().IncludeOffSale).toBe(true)
		end)

		j.it("can search only Roblox's items", function()
			avalogState.setFilter("byRoblox", true)
			j.expect(search("all").CreatorName).toBe("Roblox")
		end)
	end)

	j.describe("results", function()
		const function searchEntry(overrides: { [string]: any }): any
			pageList = { { createEntry(1, overrides) } }
			search("all")
			return catalogState.items()[1]
		end

		j.it("converts assets and bundles", function()
			const asset = searchEntry({ Description = "A hat" })
			j.expect(asset).toEqual({
				id = 1,
				name = "Item1",
				creator = "Creator",
				description = "A hat",
				price = 10,
				isBundle = false,
				assetType = Enum.AvatarAssetType.Hat,
				cosmetic = false,
			})
			const bundle = searchEntry({ ItemType = "Bundle" })
			j.expect(bundle.isBundle).toBe(true)
			j.expect(bundle.assetType).toBeNil()
		end)

		j.it("reads asset types given as ids, names or not at all", function()
			j.expect(searchEntry({ AssetType = Enum.AvatarAssetType.Pants.Value }).assetType)
				.toBe(Enum.AvatarAssetType.Pants)
			j.expect(searchEntry({ AssetType = "NotAType" }).assetType).toBeNil()
			j.expect(searchEntry({ AssetType = false }).assetType).toBeNil()
		end)

		j.it("marks linked cosmetics but not a bundle with the same id", function()
			cloud.setAppConfig({
				latestVersion = "1.0.0",
				shownCosmetics = {},
				featuredItems = {},
				cosmeticItems = {
					{
						id = "linked",
						modelId = "2",
						itemId = "1",
					},
				},
			})
			j.expect(searchEntry({}).cosmetic).toBe(true)
			j.expect(searchEntry({ ItemType = "Bundle" }).cosmetic).toBe(false)
		end)

		const function createUnobtainableEntries(): { any }
			const noPrice = createEntry(1)
			noPrice.Price = nil
			return {
				noPrice,
				createEntry(2, { PriceStatus = "Off Sale" }),
				createEntry(3, { SaleLocationType = "ExperiencesById" }),
				createEntry(4, {
					SaleLocationType = "ExperiencesDevApiOnly",
					CreatorType = "User",
					CreatorTargetId = -1,
				}),
				createEntry(5, {
					SaleLocationType = "MyExperiencesOnly",
					CreatorType = "Group",
					CreatorTargetId = -1,
				}),
				createEntry(6, {
					ItemRestrictions = { "Collectible" },
					UnitsAvailableForConsumption = 0,
					HasResellers = false,
				}),
			}
		end

		j.it("leaves out items that can't be obtained", function()
			pageList = { createUnobtainableEntries() }
			search("all")
			j.expect(catalogState.items()).toEqual({})
		end)

		j.it("shows them as offsale with the offsale filter", function()
			avalogState.setFilter("offsale", true)
			pageList = { createUnobtainableEntries() }
			search("all")
			j.expect(#catalogState.items()).toBe(6)
			for _, item in catalogState.items() do
				j.expect(item.price).toBeNil()
			end
		end)

		j.it("keeps free, resold and this creator's own items", function()
			pageList = {
				{
					createEntry(1, { Price = 0 }),
					createEntry(2, {
						ItemRestrictions = { "Collectible" },
						UnitsAvailableForConsumption = 0,
						HasResellers = true,
					}),
					createEntry(3, {
						ItemRestrictions = { "Collectible" },
						UnitsAvailableForConsumption = 5,
					}),
					createEntry(4, {
						SaleLocationType = "MyExperiencesOnly",
						CreatorType = if game.CreatorType == Enum.CreatorType.Group then "Group" else "User",
						CreatorTargetId = game.CreatorId,
					}),
				},
			}
			search("all")
			j.expect(itemIds(catalogState.items())).toEqual({ 1, 2, 3, 4 })
		end)

		j.it("shows nothing when the search fails", function()
			editor.SearchCatalog.mockImplementation(function()
				error("HTTP 429")
			end)
			search("all")
			j.expect(catalogState.items()).toEqual({})
			j.expect(catalogState.loading()).toBe(false)
			catalogState.loadMoreItems()
			j.expect(catalogState.loading()).toBe(false)
		end)

		j.it("ignores a slow search once a newer one starts", function()
			editor.SearchCatalog.mockImplementationOnce(function()
				task.wait(0.1)
				return createPages({ { createEntry(1) } })
			end)
			catalogState.refresh()
			j.expect(catalogState.loading()).toBe(true)
			pageList = { { createEntry(2) } }
			catalogState.refresh()
			task.wait(0.2)
			j.expect(itemIds(catalogState.items())).toEqual({ 2 })
			j.expect(catalogState.loading()).toBe(false)
		end)
	end)

	j.describe("pages", function()
		j.it("keeps loading until a page's worth of items is left", function()
			const mostlyOffsale = createEntries(1, 20, { PriceStatus = "Off Sale" })
			table.insert(mostlyOffsale, createEntry(21))
			pageList = { mostlyOffsale, createEntries(30, 59), createEntries(60, 90) }
			search("all")
			j.expect(#catalogState.items()).toBe(31)
		end)

		j.it("gives up after five pages with nothing to show", function()
			pageList = {}
			for page = 1, 8 do
				table.insert(pageList, createEntries(page, page, { PriceStatus = "Off Sale" }))
			end
			const pages = createPages(pageList)
			editor.SearchCatalog.mockImplementation(function()
				return pages
			end)
			search("all")
			j.expect(pages.index).toBe(5)
			catalogState.loadMoreItems()
			j.expect(pages.index).toBe(8)
		end)

		j.it("appends more items until the last page", function()
			pageList = { createEntries(1, 30), createEntries(31, 40) }
			search("all")
			const firstItems = catalogState.items()
			catalogState.loadMoreItems()
			j.expect(#firstItems).toBe(30)
			j.expect(#catalogState.items()).toBe(40)
			catalogState.loadMoreItems()
			j.expect(#catalogState.items()).toBe(40)
		end)

		j.it("loads one page at a time, and drops it if the search changes", function()
			const pages = createPages({ createEntries(1, 30), createEntries(31, 60) })
			const advance = pages.AdvanceToNextPageAsync
			local advanceCount = 0
			pages.AdvanceToNextPageAsync = function(self: any)
				advanceCount += 1
				task.wait(0.1)
				advance(self)
			end
			editor.SearchCatalog.mockImplementationOnce(function()
				return pages
			end)
			search("all")
			catalogState.loadMoreItems()
			catalogState.loadMoreItems()
			j.expect(advanceCount).toBe(1)
			pageList = { { createEntry(99) } }
			catalogState.refresh()
			task.wait(0.2)
			j.expect(itemIds(catalogState.items())).toEqual({ 99 })
		end)
	end)

	j.it("searches again when the menu is open and the search changes", function()
		avalogState.setQuery("hat")
		j.expect(editor.SearchCatalog).never.toHaveBeenCalled()
		avalogState.setOpen(true)
		j.expect(lastSearch().SearchKeyword).toBe("hat")
		avalogState.setQuery("cap")
		j.expect(lastSearch().SearchKeyword).toBe("cap")
	end)

	j.describe("reopening the menu", function()
		const function reopen()
			avalogState.setOpen(false)
			avalogState.setOpen(true)
			flushDeferred()
		end

		j.it("keeps every loaded page without searching again", function()
			pageList = { createEntries(1, 30), createEntries(31, 60), createEntries(61, 70) }
			avalogState.setOpen(true)
			catalogState.loadMoreItems()
			const items = catalogState.items()
			j.expect(#items).toBe(60)
			reopen()
			j.expect(editor.SearchCatalog).toHaveBeenCalledTimes(1)
			j.expect(catalogState.items()).toBe(items)
			catalogState.loadMoreItems()
			j.expect(#catalogState.items()).toBe(70)
		end)

		j.it("searches again if the search changed while closed", function()
			pageList = { { createEntry(1) } }
			avalogState.setOpen(true)
			avalogState.setOpen(false)
			avalogState.setFilter("limited", true)
			j.expect(editor.SearchCatalog).toHaveBeenCalledTimes(1)
			avalogState.setOpen(true)
			j.expect(editor.SearchCatalog).toHaveBeenCalledTimes(2)
		end)

		j.it("doesn't restart a search that's still loading", function()
			editor.SearchCatalog.mockImplementationOnce(function()
				task.wait(0.1)
				return createPages({ { createEntry(1) } })
			end)
			avalogState.setOpen(true)
			reopen()
			task.wait(0.2)
			j.expect(editor.SearchCatalog).toHaveBeenCalledTimes(1)
			j.expect(itemIds(catalogState.items())).toEqual({ 1 })
		end)

		j.it("tries again after a failed search, but only when reopened", function()
			editor.SearchCatalog.mockImplementationOnce(function()
				error("HTTP 429")
			end)
			pageList = { { createEntry(1) } }
			avalogState.setOpen(true)
			flushDeferred()
			j.expect(catalogState.items()).toEqual({})
			j.expect(editor.SearchCatalog).toHaveBeenCalledTimes(1)
			reopen()
			j.expect(itemIds(catalogState.items())).toEqual({ 1 })
		end)

		j.it("refreshes the inventory only once marked stale, even when it's empty", function()
			avalogState.setCategory("inventory")
			avalogState.setOpen(true)
			flushDeferred()
			reopen()
			j.expect(editor.GetInventory).toHaveBeenCalledTimes(1)
			catalogState.markInventoryStale()
			reopen()
			j.expect(editor.GetInventory).toHaveBeenCalledTimes(2)
			reopen()
			j.expect(editor.GetInventory).toHaveBeenCalledTimes(2)
		end)

		j.it("keeps other results when the inventory is marked stale", function()
			pageList = { { createEntry(1) } }
			avalogState.setOpen(true)
			catalogState.markInventoryStale()
			reopen()
			j.expect(editor.SearchCatalog).toHaveBeenCalledTimes(1)
		end)
	end)

	j.describe("searching by id", function()
		const function searchFor(query: string)
			avalogState.setCategory("all")
			avalogState.setQuery(query)
			catalogState.refresh()
		end

		j.beforeEach(function()
			productInfoById = {
				[5] = {
					Name = "Hat",
					AssetTypeId = Enum.AssetType.Hat.Value,
					IsForSale = true,
					PriceInRobux = 50,
				},
				[6] = {
					Name = "Decal",
					AssetTypeId = Enum.AssetType.Decal.Value,
				},
			}
			bundleInfoById = {
				[5] = {
					Name = "Body",
					IsForSale = true,
					UserBasePriceInRobux = 250,
				},
				[7] = {
					Name = "Offsale Body",
					IsForSale = false,
				},
			}
			pageList = { createEntries(1, 3) }
			return nil
		end)

		j.it("shows the asset and bundle with that id before the search results", function()
			searchFor(" 5 ")
			const items = catalogState.items()
			j.expect(itemIds(items)).toEqual({ 5, 5, 1, 2, 3 })
			j.expect(items[1].name).toBe("Hat")
			j.expect(items[1].price).toBe(50)
			j.expect(items[1].assetType).toBe(Enum.AvatarAssetType.Hat)
			j.expect(items[2].name).toBe("Body")
			j.expect(items[2].isBundle).toBe(true)
			j.expect(items[2].price).toBe(250)
			j.expect(lastSearch().SearchKeyword).toBe(" 5 ")
		end)

		j.it("leaves out assets that aren't avatar items and ids with nothing", function()
			searchFor("6")
			j.expect(itemIds(catalogState.items())).toEqual({ 1, 2, 3 })
			searchFor("404")
			j.expect(itemIds(catalogState.items())).toEqual({ 1, 2, 3 })
		end)

		j.it("ignores the category and filters, showing offsale items without a price", function()
			avalogState.setFilter("byRoblox", true)
			avalogState.setCategory("clothing")
			avalogState.setSubcategory("shoes")
			avalogState.setQuery("7")
			catalogState.refresh()
			const items = catalogState.items()
			j.expect(items[1].name).toBe("Offsale Body")
			j.expect(items[1].price).toBeNil()
			j.expect(#items).toBe(4)
		end)

		j.it("shows the item with the cosmetics filter too", function()
			avalogState.setFilter("cosmetics", true)
			searchFor("5")
			j.expect(itemIds(catalogState.items())).toEqual({ 5, 5 })
		end)

		j.it("doesn't repeat the found items in the search results or later pages", function()
			const firstPage = createEntries(10, 39)
			table.insert(firstPage, 1, createEntry(5, { ItemType = "Bundle" }))
			const secondPage = createEntries(40, 42)
			table.insert(secondPage, createEntry(5))
			pageList = {
				firstPage,
				secondPage,
			}
			searchFor("5")
			catalogState.loadMoreItems()
			const expectedIds = { 5, 5 }
			for id = 10, 42 do
				table.insert(expectedIds, id)
			end
			j.expect(itemIds(catalogState.items())).toEqual(expectedIds)
		end)

		j.it("shows only the item for catalog and bundle links", function()
			searchFor("https://www.roblox.com/catalog/5/Hat")
			const assetItems = catalogState.items()
			j.expect(#assetItems).toBe(1)
			j.expect(assetItems[1].name).toBe("Hat")
			searchFor("https://www.roblox.com/bundles/5/Body")
			const bundleItems = catalogState.items()
			j.expect(#bundleItems).toBe(1)
			j.expect(bundleItems[1].name).toBe("Body")
			j.expect(editor.SearchCatalog).never.toHaveBeenCalled()
		end)

		j.it("searches only by keyword outside a running game", function()
			load(false)
			avalogState.setQuery("5")
			catalogState.refresh()
			j.expect(#catalogState.items()).toBe(PAGE_SIZE)
			j.expect(catalogState.items()[1].name).toBe("Curtsy")
		end)
	end)

	j.describe("inventory", function()
		const function searchInventory(subcategory: string?)
			avalogState.setCategory("inventory")
			avalogState.setSubcategory(subcategory)
			catalogState.refresh()
			flushDeferred()
		end

		const function createOwned(id: number, name: string): any
			return {
				AssetId = id,
				Name = name,
				AssetType = "Hat",
			}
		end

		j.it("filters names without treating the query as a pattern", function()
			pageList = {
				{ createOwned(1, "100% Cool Hat"), createOwned(2, "1000 Hats") },
				{ createOwned(3, "COOL 100% Cap") },
			}
			avalogState.setCategory("inventory")
			avalogState.setQuery("100%")
			searchInventory()
			j.expect(itemIds(catalogState.items())).toEqual({ 1, 3 })
			j.expect(catalogState.items()[1].price).toBeNil()
		end)

		j.it("lists a subcategory's asset types, and never gear", function()
			searchInventory("inventoryMakeup")
			j.expect(#editor.GetInventory.mock.calls[1][2]).toBe(3)
			searchInventory()
			const assetTypes = editor.GetInventory.mock.calls[2][2]
			j.expect(table.find(assetTypes, Enum.AvatarAssetType.Gear)).toBeNil()
		end)

		j.it("shows nothing when the player refuses access or the request fails", function()
			editor.accessResult = Enum.AvatarPromptResult.PermissionDenied
			searchInventory()
			j.expect(catalogState.items()).toEqual({})
			j.expect(editor.GetInventory).never.toHaveBeenCalled()

			load(true)
			editor.accessResult = Enum.AvatarPromptResult.Success
			editor.GetInventory.mockImplementation(function()
				error("HTTP 500")
			end)
			searchInventory()
			j.expect(catalogState.items()).toEqual({})
			j.expect(catalogState.loading()).toBe(false)
		end)

		j.describe("outfits", function()
			const function createOutfit(id: number, name: string): any
				return {
					Id = id,
					Name = name,
					IsEditable = true,
				}
			end

			j.it("lists the player's own avatar outfits, filtered by name", function()
				pageList = {
					{ createOutfit(1, "Summer Fit"), createOutfit(2, "Winter") },
					{ createOutfit(3, "summer 2") },
				}
				avalogState.setCategory("inventory")
				avalogState.setQuery("summer")
				searchInventory("inventoryOutfits")
				const call = editor.GetOutfitsAsync.mock.calls[1]
				j.expect(call[2]).toBe(Enum.OutfitSource.Created)
				j.expect(call[3]).toBe(Enum.OutfitType.Avatar)
				j.expect(editor.GetInventory).never.toHaveBeenCalled()
				j.expect(catalogState.items()).toEqual({
					{
						id = 1,
						name = "Summer Fit",
						creator = "",
						isOutfit = true,
					},
					{
						id = 3,
						name = "summer 2",
						creator = "",
						isOutfit = true,
					},
				})
			end)

			j.it("isn't listed with the rest of the inventory", function()
				searchInventory()
				j.expect(editor.GetOutfitsAsync).never.toHaveBeenCalled()
			end)

			j.it("shows nothing when the player refuses access or the request fails", function()
				editor.accessResult = Enum.AvatarPromptResult.PermissionDenied
				searchInventory("inventoryOutfits")
				j.expect(catalogState.items()).toEqual({})
				j.expect(editor.GetOutfitsAsync).never.toHaveBeenCalled()

				load(true)
				editor.accessResult = Enum.AvatarPromptResult.Success
				editor.GetOutfitsAsync.mockImplementation(function()
					error("HTTP 500")
				end)
				searchInventory("inventoryOutfits")
				j.expect(catalogState.items()).toEqual({})
				j.expect(catalogState.loading()).toBe(false)
			end)
		end)
	end)

	j.describe("cosmetics", function()
		const GROUP_MODEL_ID = 131198996948875

		j.beforeEach(function()
			productInfoById = {
				[GROUP_MODEL_ID] = {
					Name = "Sparkles",
					AssetTypeId = Enum.AssetType.Model.Value,
				},
				[50] = {
					Name = "Linked Hat",
					AssetTypeId = Enum.AssetType.Hat.Value,
					IsForSale = true,
					PriceInRobux = 25,
				},
			}
			cloud.setAppConfig({
				latestVersion = "1.0.0",
				shownCosmetics = { "missing", "linked" },
				featuredItems = {},
				cosmeticItems = {
					{
						id = "linked",
						modelId = "2",
						itemId = "50",
					},
					{
						id = "missing",
						modelId = "404",
					},
					{
						id = "hidden",
						modelId = "3",
					},
				},
			})
			avalogState.setFilter("cosmetics", true)
			return nil
		end)

		j.it("lists the group cosmetic, then the shown ones, without ones it can't name", function()
			catalogState.refresh()
			const items = catalogState.items()
			j.expect(#items).toBe(2)
			j.expect(items[1].cosmeticId).toBe("groupCosmetic")
			j.expect(items[1].name).toBe("Sparkles")
			j.expect(items[2].id).toBe(50)
			j.expect(items[2].price).toBe(25)
			j.expect(editor.SearchCatalog).never.toHaveBeenCalled()
		end)

		j.it("reloads the Home section when the shown cosmetics change", function()
			const function sectionKeys(): { any }
				const keys = {}
				for _, item in catalogState.sections().cosmetics do
					table.insert(keys, item.cosmeticId or item.id)
				end
				return keys
			end

			flushDeferred()
			j.expect(sectionKeys()).toEqual({ "groupCosmetic", 50 })

			cloud.setAppConfig({
				latestVersion = "1.0.0",
				shownCosmetics = {},
				featuredItems = {},
				cosmeticItems = {
					{
						id = "linked",
						modelId = "2",
						itemId = "50",
					},
				},
			})
			flushDeferred()
			j.expect(sectionKeys()).toEqual({ "groupCosmetic" })
		end)

		j.it("leaves the group cosmetic out of games without a group", function()
			const config: any = require("@src/config")
			config.groupCosmetic.groupId = nil
			catalogState.refresh()
			const items = catalogState.items()
			j.expect(#items).toBe(1)
			j.expect(items[1].id).toBe(50)
		end)

		j.it("filters them by name, ignoring case", function()
			avalogState.setQuery("SPARK")
			catalogState.refresh()
			j.expect(#catalogState.items()).toBe(1)
		end)

		j.it("makes items only for known catalog-less cosmetics", function()
			const model = {
				id = 1,
				name = "Model",
				creator = "Creator",
			}
			j.expect(catalogState.cosmeticItem("groupCosmetic", model).name).toBe("Model")
			j.expect(catalogState.cosmeticItem("linked", model)).toBeNil()
			j.expect(catalogState.cosmeticItem("unknown", model)).toBeNil()
		end)
	end)

	j.describe("featured items", function()
		j.beforeEach(function()
			productInfoById = {
				[1] = {
					Name = "Featured",
					AssetTypeId = Enum.AssetType.Hat.Value,
				},
			}
			bundleInfoById = {
				[2] = {
					Name = "Featured Bundle",
					IsForSale = true,
					UserBasePriceInRobux = 250,
				},
			}
			pageList = { createEntries(1, 3) }
			catalogState.loadSections()
			cloud.setAppConfig({
				latestVersion = "1.0.0",
				shownCosmetics = {},
				cosmeticItems = {},
				featuredItems = {
					{
						itemId = "2",
						itemType = "Bundle",
					},
					{
						itemId = "1",
						itemType = "Asset",
					},
					{
						itemId = "404",
						itemType = "Asset",
					},
					{
						itemId = "abc",
						itemType = "Asset",
					},
				},
			})
			flushDeferred()
			return nil
		end)

		j.it("come first, aren't repeated, and don't hide a bundle's asset twin", function()
			const items = catalogState.sections().featured
			j.expect(itemIds(items)).toEqual({ 2, 1, 2, 3 })
			j.expect(items[1].isBundle).toBe(true)
			j.expect(items[3].isBundle).toBe(false)
		end)

		j.it("stay out of other sections", function()
			j.expect(itemIds(catalogState.sections().all)).toEqual({ 1, 2, 3 })
		end)

		j.it("are recognized by id and kind", function()
			j.expect(catalogState.isFeatured({ id = 1 })).toBe(true)
			j.expect(catalogState.isFeatured({ id = 2 })).toBe(false)
			j.expect(catalogState.isFeatured({
				id = 2,
				isBundle = true,
			})).toBe(true)
		end)

		j.it("leave when the config drops them", function()
			cloud.setAppConfig({
				latestVersion = "1.0.0",
				shownCosmetics = {},
				cosmeticItems = {},
				featuredItems = {},
			})
			flushDeferred()
			j.expect(itemIds(catalogState.sections().featured)).toEqual({ 1, 2, 3 })
		end)
	end)

	j.describe("promoted items", function()
		local config: any

		j.beforeEach(function()
			productInfoById = {
				[1] = {
					Name = "Promoted",
					AssetTypeId = Enum.AssetType.Hat.Value,
				},
			}
			bundleInfoById = {
				[2] = {
					Name = "Promoted Bundle",
					IsForSale = true,
					UserBasePriceInRobux = 250,
				},
			}
			pageList = { createEntries(1, 3) }
			config = require("@src/config")
			return nil
		end)

		j.it("are empty by default, so the section hides", function()
			catalogState.loadSections()
			flushDeferred()
			j.expect(catalogState.sections().promoted).toEqual({})
		end)

		j.it("follow the config's order and skip items that can't load", function()
			config.promotedItems = {
				{
					itemId = 2,
					itemType = "Bundle",
				},
				{
					itemId = 404,
					itemType = "Asset",
				},
				{
					itemId = 1,
					itemType = "Asset",
				},
			}
			catalogState.loadPromotedSection()
			const items = catalogState.sections().promoted
			j.expect(itemIds(items)).toEqual({ 2, 1 })
			j.expect(items[1].isBundle).toBe(true)
			j.expect(items[1].price).toBe(250)
			j.expect(items[2].isBundle).toBeNil()
		end)

		j.it("aren't featured, repeated elsewhere, or removed from other sections", function()
			config.promotedItems = {
				{
					itemId = 1,
					itemType = "Asset",
				},
			}
			catalogState.loadSections()
			flushDeferred()
			j.expect(itemIds(catalogState.sections().promoted)).toEqual({ 1 })
			j.expect(itemIds(catalogState.sections().featured)).toEqual({ 1, 2, 3 })
			j.expect(catalogState.isFeatured({ id = 1 })).toBe(false)
		end)

		j.it("pick up config changes made after the module loaded", function()
			catalogState.loadSections()
			flushDeferred()
			config.promotedItems = {
				{
					itemId = 1,
					itemType = "Asset",
				},
			}
			catalogState.loadPromotedSection()
			j.expect(itemIds(catalogState.sections().promoted)).toEqual({ 1 })
			config.promotedItems = {}
			catalogState.loadPromotedSection()
			j.expect(catalogState.sections().promoted).toEqual({})
		end)
	end)

	j.describe("formatting", function()
		j.it("formats prices", function()
			j.expect(catalogState.formatPrice({})).toBeNil()
			j.expect(catalogState.formatPrice({ price = 0 })).toBe("Free")
			j.expect(catalogState.formatPrice({ price = 1500 })).toBe("1500")
		end)

		j.it("picks the right thumbnail", function()
			j.expect(catalogState.thumbnail({ id = 5 })).toBe("rbxthumb://type=Asset&id=5&w=150&h=150")
			j.expect(catalogState.thumbnail({
				id = 5,
				isBundle = true,
			}, 420)).toBe("rbxthumb://type=BundleThumbnail&id=5&w=420&h=420")
			j.expect(catalogState.thumbnail({
				id = 0,
				cosmeticId = "groupCosmetic",
			})).toBe("rbxthumb://type=Asset&id=131198996948875&w=150&h=150")
			j.expect(catalogState.thumbnail({
				id = 5,
				isOutfit = true,
			})).toBe("rbxthumb://type=Outfit&id=5&w=150&h=150")
		end)

		j.it("reads product info with missing fields", function()
			const item = catalogState.itemFromProductInfo(5, {
				Name = "Hat",
				AssetTypeId = Enum.AssetType.Hat.Value,
			})
			j.expect(item.creator).toBe("")
			j.expect(item.price).toBeNil()
			j.expect(catalogState.itemFromProductInfo(5, {
				Name = "Hat",
				AssetTypeId = Enum.AssetType.Hat.Value,
				IsForSale = true,
			}).price).toBe(0)
		end)
	end)
end)
