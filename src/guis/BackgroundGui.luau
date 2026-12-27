local v = require("@packages/vide")
local topbarState = require("../state/topbarState")
local Gui = require("@src/components/Gui")
local avalogState = require("@src/state/avalogState")
local tag = require("@src/styling/tag")

export type Props = {
	[number]: any,
}

return function(props: Props)
	return Gui {
		name = script.Name,
		displayOrder = 4,
		enabled = avalogState.open,
		screenInsets = Enum.ScreenInsets.None,

		v.create "Frame" {
			tag("bg-background"),
			Name = "Background",
			Size = function()
				return UDim2.fromScale(1, 0) + UDim2.fromOffset(0, topbarState.inset().Y)
			end,
			BorderSizePixel = 0,
		},

		table.unpack(props),
	}
end
