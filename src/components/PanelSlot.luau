local v = require("@packages/vide")
local tag = require("@src/styling/tag")

export type Props = {
	isPortrait: (() -> boolean)?,
	[number]: any?,
}

--[[
Sizes the Avalog side panel as a fraction of its parent; the panel inside should be `flex-1` to fill it
]]
const function PanelSlot(props: Props)
	const function isPortrait(): boolean
		return props.isPortrait ~= nil and props.isPortrait()
	end

	return v.create "Frame" {
		tag("auto-none flex flex-row items-stretch content-stretch"),
		Name = "PanelSlot",
		Size = function()
			return if isPortrait() then UDim2.fromScale(1, 0.5) else UDim2.fromScale(0.4, 1)
		end,

		table.unpack(props),
	}
end

return PanelSlot
