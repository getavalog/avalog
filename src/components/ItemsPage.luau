local v = require("@packages/vide")
local catalogState = require("@src/state/catalogState")
local tag = require("@src/styling/tag")
local ItemSections = require("./ItemSections")

type Item = catalogState.Item

export type Props = {
	items: () -> { Item },
	loading: () -> boolean,
	onLoadMore: (() -> ())?,
	onPress: ((item: Item) -> ())?,
	onDetails: ((item: Item) -> ())?,
	isEquipped: ((item: Item) -> boolean)?,
	[number]: any?,
}

const function ItemsPage(props: Props)
	return ItemSections {
		sections = function(): { ItemSections.ItemSection }
			return {
				{
					id = "items",
					items = props.items(),
				},
			}
		end,
		onLoadMore = props.onLoadMore,
		onPress = props.onPress,
		onDetails = props.onDetails,
		isEquipped = props.isEquipped,
		{
			Name = "ItemsPage",

			v.show(function()
				return #props.items() == 0 or props.loading()
			end, function()
				return v.create "TextLabel" {
					tag("text-base text-gray-400 font-medium"),
					Name = "Status",
					LayoutOrder = 1,
					Text = function()
						return if props.loading() then "Loading..." else "No items found"
					end,
				}
			end),
		},

		table.unpack(props),
	}
end

return ItemsPage
