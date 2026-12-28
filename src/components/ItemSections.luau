local v = require("@packages/vide")
local catalogState = require("@src/state/catalogState")
local tag = require("@src/styling/tag")
local tilly = require("@src/styling/tilly")
local getItemGridLayout = require("@src/utils/getItemGridLayout")
local getItemSectionRows = require("@src/utils/getItemSectionRows")
local ItemButton = require("./ItemButton")
local VirtualList = require("./VirtualList")

const tokens = tilly:getTokens()

const TITLE_HEIGHT = tokens.spacing * 7
const EXTRA_SECTION_GAP = tokens.spacing

type Item = catalogState.Item
type Row = getItemSectionRows.ItemSectionRow<Item>
export type ItemSection = getItemSectionRows.ItemSection<Item>

export type Props = {
	sections: () -> { ItemSection },
	onLoadMore: (() -> ())?,
	onPress: ((item: Item) -> ())?,
	onDetails: ((item: Item) -> ())?,
	isEquipped: ((item: Item) -> boolean)?,
	[number]: any?,
}

--[[
Must match ItemButton's layout: the square thumbnail, `gap-2`, two `h-6` name lines overlapping by one spacing unit
and, for items with a price, `gap-1` and the `h-6` price line.
]]
const function getItemButtonHeight(itemWidth: number, hasPrice: boolean): number
	const lineHeight = tokens.spacing * 6
	const namesHeight = lineHeight * 2 - tokens.spacing
	const priceHeight = if hasPrice then tokens.spacing + lineHeight else 0
	return itemWidth + tokens.spacing * 2 + namesHeight + priceHeight
end

const function hasPricedItem(items: { Item }): boolean
	for _, item in items do
		if item.price ~= nil then
			return true
		end
	end
	return false
end

--[[
A scrolling list of item sections that only creates the rows in view. Give it a size, such as `flex-1` in a flex parent.
`onLoadMore` fires near the end of the whole list, so only the last section can grow.
]]
const function ItemSections(props: Props)
	const width = v.source(0)

	const layout = v.derive(function(): getItemGridLayout.ItemGridLayout
		return getItemGridLayout(width())
	end)

	const function getRowHeight(row: Row, index: number): number
		if row.kind == "title" then
			return if index == 1 then TITLE_HEIGHT else TITLE_HEIGHT + EXTRA_SECTION_GAP
		end
		return getItemButtonHeight(layout().itemWidth, hasPricedItem(row.items))
	end

	const function renderTitle(row: () -> Row)
		return v.create "TextLabel" {
			tag("h-7 text-lg text-gray-100 font-semibold align-middle whitespace-nowrap"),
			Name = "Title",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Text = function()
				const current = row()
				return if current.kind == "title" then current.title else ""
			end,
		}
	end

	const function renderItems(row: () -> Row)
		return v.create "Frame" {
			tag("flex flex-row gap-3"),
			Name = "Items",

			v.values(function(): { Item }
				const current = row()
				return if current.kind == "items" then current.items else {}
			end, function(item: Item, index: () -> number)
				return ItemButton {
					item = item,
					equipped = function()
						return props.isEquipped ~= nil and props.isEquipped(item)
					end,
					onPress = props.onPress,
					onDetails = props.onDetails,
					width = function()
						return layout().itemWidth
					end,
					{
						Name = item.name,
						LayoutOrder = index,
					},
				}
			end),
		}
	end

	return VirtualList {
		items = function(): { Row }
			return getItemSectionRows(props.sections(), layout().columns)
		end,
		itemHeight = getRowHeight,
		gap = function()
			return layout().gap
		end,
		onWidthChanged = function(newWidth: number)
			width(newWidth)
		end,
		onEndReached = props.onLoadMore,
		render = function(row: () -> Row)
			return v.switch(function()
				return row().kind
			end)({
				title = function()
					return renderTitle(row)
				end,
				items = function()
					return renderItems(row)
				end,
			} :: any)
		end,

		table.unpack(props),
	}
end

return ItemSections
