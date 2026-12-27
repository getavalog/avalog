local tilly = require("@src/styling/tilly")

const tokens = tilly:getTokens()

const MIN_ITEM_WIDTH = tokens.spacing * 32
const GAP = tokens.spacing * 3

export type ItemGridLayout = {
	columns: number,
	itemWidth: number,
	gap: number,
}

--[[
Fits as many item columns into `width` as possible and splits the row evenly between them. Items are sized in pixels
rather than with flex grow so every item, and its square thumbnail, comes out the same size and the gaps stay constant.
The gap matches the `gap-3` tag.
]]
const function getItemGridLayout(width: number): ItemGridLayout
	const columns = math.max(math.floor((width + GAP) / (MIN_ITEM_WIDTH + GAP)), 1)
	return {
		columns = columns,
		itemWidth = math.max(math.floor((width - GAP * (columns - 1)) / columns), MIN_ITEM_WIDTH),
		gap = GAP,
	}
end

return getItemGridLayout
