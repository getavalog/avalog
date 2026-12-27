local AvatarEditorService = game:GetService("AvatarEditorService")

export type SearchOptions = {
	searchKeyword: string?,
	minPrice: number?,
	maxPrice: number?,
	sortType: Enum.CatalogSortType?,
	sortAggregation: Enum.CatalogSortAggregation?,
	categoryFilter: Enum.CatalogCategoryFilter?,
	salesTypeFilter: Enum.SalesTypeFilter?,
	assetTypes: { Enum.AvatarAssetType }?,
	bundleTypes: { Enum.BundleType }?,
	includeOffSale: boolean?,
	creatorName: string?,
	limit: number?,
}

const PROPERTIES: { [string]: string } = {
	searchKeyword = "SearchKeyword",
	minPrice = "MinPrice",
	maxPrice = "MaxPrice",
	sortType = "SortType",
	sortAggregation = "SortAggregation",
	categoryFilter = "CategoryFilter",
	salesTypeFilter = "SalesTypeFilter",
	assetTypes = "AssetTypes",
	bundleTypes = "BundleTypes",
	includeOffSale = "IncludeOffSale",
	creatorName = "CreatorName",
	limit = "Limit",
}

const function searchCatalog(options: SearchOptions): CatalogPages?
	const params = CatalogSearchParams.new()
	for key, value in options :: { [string]: any } do
		const property = PROPERTIES[key]
		if property ~= nil then
			(params :: any)[property] = value
		end
	end

	const success, pages = pcall(AvatarEditorService.SearchCatalog, AvatarEditorService, params)
	if not success then
		warn("Catalog search failed:", pages)
		return nil
	end

	return pages
end

return searchCatalog
