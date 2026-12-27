local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local TabButton = require("./TabButton")

export type Tab = {
	id: string,
	label: string,
}

export type Props = {
	tabs: () -> { Tab },
	active: () -> string,
	onSelect: ((id: string) -> ())?,
	[number]: any?,
}

--[[
Scrolls sideways when the tabs don't fit, as in the narrow Figma viewport. Takes its width from its flex parent.
Auto-sizing its width as well would grow it to fit every tab and collapse each tab to zero width.
]]
const function Tabs(props: Props)
	return (v.create :: any) "ScrollingFrame" {
		tag("auto-y h-9 flex flex-row"),
		Name = "Tabs",
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		ElasticBehavior = Enum.ElasticBehavior.Never,

		v.values(props.tabs, function(tab: Tab, index: () -> number)
			return TabButton {
				text = tab.label,
				active = function()
					return props.active() == tab.id
				end,
				onPress = function()
					if props.onSelect then
						props.onSelect(tab.id)
					end
				end,
				{
					Name = tab.id,
					LayoutOrder = index,
				},
			}
		end),

		table.unpack(props),
	}
end

return Tabs
