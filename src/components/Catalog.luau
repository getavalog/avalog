local assets = require("@src/assets")
local v = require("@packages/vide")
local avalogState = require("../state/avalogState")
local constants = require("@src/constants")
local catalogState = require("@src/state/catalogState")
local tag = require("@src/styling/tag")
local CategoryTabs = require("./CategoryTabs")
local CustomizePage = require("./CustomizePage")
local HomePage = require("./HomePage")
local IconButton = require("./IconButton")
local ItemsPage = require("./ItemsPage")
local LoadingScroller = require("./LoadingScroller")
local SearchBar = require("./SearchBar")

type Item = catalogState.Item

export type Props = {
	category: () -> string,
	subcategory: () -> string?,
	query: () -> string,
	items: () -> { Item },
	sections: () -> { [string]: { Item } },
	loading: () -> boolean,
	onLoadMoreItems: (() -> ())?,
	onCategory: ((id: string) -> ())?,
	onSubcategory: ((id: string?) -> ())?,
	onSearch: ((query: string) -> ())?,
	onSearchOptions: (() -> ())?,
	onItemPress: ((item: Item) -> ())?,
	onItemDetails: ((item: Item) -> ())?,
	isItemEquipped: ((item: Item) -> boolean)?,
	[number]: any?,
}

--[[
The pages are created when the menu first opens, then kept while it's closed so it reopens at the same scroll position.
]]
const function Catalog(props: Props)
	const hasOpened = v.source(false)
	v.effect(function()
		if avalogState.open() then
			hasOpened(true)
		end
	end)

	return v.create "Frame" {
		tag("auto-none bg-background px-3 pt-3 flex flex-col items-stretch justify-stretch"),
		Name = "Catalog",

		v.create "Frame" {
			tag("flex flex-col items-stretch justify-stretch gap-2 pb-2"),
			Name = "Header",
			LayoutOrder = 1,

			v.create "Frame" {
				tag("flex flex-row items-center justify-center gap-1"),
				Name = "SearchBarContainer",
				LayoutOrder = 1,

				SearchBar {
					query = props.query,
					onSubmit = props.onSearch,
					{
						LayoutOrder = 1,
					},
				},
				IconButton {
					icon = assets.icons["options.svg"],
					variant = "ghost",
					onPress = props.onSearchOptions,
					{
						Name = "SearchOptions",
						LayoutOrder = 2,
					},
				},
			},

			CategoryTabs {
				categories = function()
					return constants.categories
				end,
				active = props.category,
				activeSubcategory = props.subcategory,
				onSelect = props.onCategory,
				onSelectSubcategory = props.onSubcategory,
				{
					LayoutOrder = 2,
				},
			},
		},

		v.show(hasOpened, function()
			return v.switch(function()
				const category = props.category()
				return if category == "home" or category == "customize" then category else "items"
			end)({
				home = function()
					return HomePage {
						sections = props.sections,
						onPress = props.onItemPress,
						onDetails = props.onItemDetails,
						isEquipped = props.isItemEquipped,
						{
							tag("flex-1 p-2"),
							LayoutOrder = 2,
							Selectable = false,
						},
					}
				end,
				customize = function()
					return LoadingScroller {
						{
							tag("flex-1 p-2"),
							Name = "Content",
							LayoutOrder = 2,
							Selectable = false,

							CustomizePage {},
						},
					}
				end,
				items = function()
					return ItemsPage {
						items = props.items,
						loading = props.loading,
						onLoadMore = props.onLoadMoreItems,
						onPress = props.onItemPress,
						onDetails = props.onItemDetails,
						isEquipped = props.isItemEquipped,
						{
							tag("flex-1 p-2"),
							LayoutOrder = 2,
						},
					}
				end,
			})
		end),

		table.unpack(props),
	}
end

return Catalog
