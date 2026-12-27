local Players = game:GetService("Players")

local net = require("@net/client")
local v = require("@packages/vide")
local avalogState = require("@src/state/avalogState")
local avatarState = require("@src/state/avatarState")
local catalogState = require("@src/state/catalogState")
local config = require("@src/config")
local constants = require("@src/constants")
local createTopbarButton = require("@src/utils/createTopbarButton")
local disableCoreUi = require("@src/utils/disableCoreUi")
local state = require("@src/state")

type CatalogFilter = constants.CatalogFilter

type SearchParameters = constants.SearchParameters

local destroyRoot: (() -> ())? = nil
local disconnectLocked: (() -> ())? = nil

const client = {
	open = avalogState.open,
	setOpen = avalogState.setOpen,
	toggleOpen = avalogState.toggle,
	isLocked = avalogState.isLocked,
	promptPurchaseOutfit = avatarState.purchase,
}

const function findCategory(categoryId: string): constants.Category?
	for _, category in constants.categories do
		if category.id == categoryId then
			return category
		end
	end
	return nil
end

const function isValidSort(sortId: string): boolean
	for _, sort in constants.catalog.sorts do
		if sort.id == sortId then
			return true
		end
	end
	return false
end

const function isValidFilter(filterId: string): boolean
	for _, filter in constants.catalog.filters do
		if filter.id == filterId then
			return true
		end
	end
	return false
end

--[[
Sets the search query. `sort` and `filters` replace the current ones when given; `filters` lists every
filter to enable.
]]
function client.setSearch(query: string, parameters: SearchParameters?)
	if parameters then
		if parameters.sort ~= nil then
			assert(isValidSort(parameters.sort), `Unknown sort "{parameters.sort}"`)
		end
		if parameters.filters ~= nil then
			for _, filter in parameters.filters do
				assert(isValidFilter(filter), `Unknown filter "{filter}"`)
			end
		end

		if parameters.sort ~= nil then
			avalogState.setSort(parameters.sort)
		end
		if parameters.filters ~= nil then
			const enabledFilters: { [CatalogFilter]: true } = {}
			for _, filter in parameters.filters do
				enabledFilters[filter] = true
			end
			avalogState.filters(enabledFilters)
		end
	end

	avalogState.setQuery(query)
end

function client.setCategory(categoryId: string, subcategoryId: string?)
	const category = findCategory(categoryId)
	assert(category, `Unknown category "{categoryId}"`)

	if subcategoryId ~= nil then
		local hasSubcategory = false
		for _, subcategory in category.subcategories or {} do
			if subcategory.id == subcategoryId then
				hasSubcategory = true
				break
			end
		end
		assert(hasSubcategory, `Category "{categoryId}" has no subcategory "{subcategoryId}"`)
	end

	avalogState.setCategory(categoryId)
	avalogState.setSubcategory(subcategoryId)
end

function client.start()
	if destroyRoot ~= nil then
		return
	end

	disconnectLocked = net.setLocked.setCallback(avalogState.setLocked)
	catalogState.loadPromotedSection()
	state:start()

	-- Required here because loading the UI builds the theme, which must see the game's `config.themeTokens`
	const ViewportGui = require("@src/guis/ViewportGui")

	destroyRoot = v.root(function()
		v.effect(function()
			if avalogState.open() then
				v.cleanup(disableCoreUi())
			end
		end)

		local wasOpen = false
		v.effect(function()
			const isOpen = avalogState.open()
			if isOpen ~= wasOpen then
				wasOpen = isOpen
				net.recordMenuOpen.fire(isOpen)
			end
		end)

		ViewportGui {
			Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		}

		if not config.disableTopbarButton then
			createTopbarButton()
		end
	end)
end

function client.destroy()
	if destroyRoot == nil then
		return
	end

	destroyRoot()
	destroyRoot = nil
	if disconnectLocked ~= nil then
		disconnectLocked()
		disconnectLocked = nil
	end
	state:destroy()
end

return client
