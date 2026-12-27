local v = require("@packages/vide")
local constants = require("@src/constants")

type CatalogFilter = constants.CatalogFilter

const avalogState = {
	open = v.source(false) :: v.Source<boolean>,
	isLocked = v.source(false) :: v.Source<boolean>,
	category = v.source("home") :: v.Source<string>,
	subcategory = v.source(nil :: string?) :: v.Source<string?>, -- nil shows the whole category
	query = v.source("") :: v.Source<string>,
	sort = v.source("relevance") :: v.Source<string>, -- An id in constants.catalog.sorts
	filters = v.source({}) :: v.Source<{ [CatalogFilter]: true }>,
	isSearchPanelOpen = v.source(false) :: v.Source<boolean>,
}

function avalogState.setOpen(open: boolean)
	avalogState.open(open and not avalogState.isLocked())
end

function avalogState.toggle()
	avalogState.setOpen(not avalogState.open())
end

function avalogState.setLocked(isLocked: boolean)
	avalogState.isLocked(isLocked)
	if isLocked then
		avalogState.open(false)
	end
end

function avalogState.setCategory(category: string)
	if category ~= avalogState.category() then
		avalogState.subcategory(nil)
	end
	avalogState.category(category)
end

function avalogState.setSubcategory(subcategory: string?)
	avalogState.subcategory(subcategory)
end

function avalogState.setQuery(query: string)
	avalogState.query(query)

	-- Searching from Home would show nothing new, so jump to All
	if query ~= "" and avalogState.category() == "home" then
		avalogState.setCategory("all")
	end
end

function avalogState.setSort(sort: string)
	avalogState.sort(sort)
end

function avalogState.setFilter(filter: CatalogFilter, enabled: boolean)
	const filters = table.clone(avalogState.filters())
	filters[filter] = if enabled then true else nil
	avalogState.filters(filters)
end

function avalogState.isFilterEnabled(filter: CatalogFilter): boolean
	return avalogState.filters()[filter] == true
end

function avalogState.setSearchPanelOpen(open: boolean)
	avalogState.isSearchPanelOpen(open)
end

return avalogState
