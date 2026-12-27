local v = require("@packages/vide")
local catalogState = require("@src/state/catalogState")
local tag = require("@src/styling/tag")
local ItemReelButton = require("./ItemReelButton")

type Item = catalogState.Item

export type Props = {
	items: () -> { Item },
	selected: () -> number?,
	onPress: ((index: number) -> ())?,
	[number]: any?,
}

const function ItemReel(props: Props)
	return v.create "Frame" {
		tag("bg-background rounded-t-2xl p-2 flex flex-row min-w-60"),
		Name = "ItemReel",

		(v.create :: any) "ScrollingFrame" {
			tag("flex-1 h-15.5 flex flex-row gap-2"),
			Name = "Items",
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 0,

			v.values(props.items, function(item: Item, index: () -> number)
				return ItemReelButton {
					item = item,
					active = function()
						return props.selected() == index()
					end,
					onPress = function()
						if props.onPress then
							props.onPress(index())
						end
					end,
					{
						LayoutOrder = index,
					},
				}
			end),
		},

		table.unpack(props),
	}
end

return ItemReel
