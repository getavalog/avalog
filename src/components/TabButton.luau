local HeadlessButton = require("@src/vendor/horseman/Button")
local v = require("@packages/vide")
local tag = require("@src/styling/tag")

type CanBe<T> = (() -> T) | T

export type Props = {
	text: CanBe<string>,
	active: CanBe<boolean>?,
	onPress: (() -> ())?,
	[number]: any?,
}

--[[
The underline sits under the padded label and spans the whole button
]]
const function TabButton(props: Props)
	return HeadlessButton {
		tag("flex flex-col items-stretch justify-stretch"),
		{
			BackgroundTransparency = 1,
		},

		onPress = props.onPress,

		v.create "Frame" {
			tag("px-2.5 py-2"),
			Name = "Content",
			LayoutOrder = 1,

			v.create "TextLabel" {
				tag("h-6 text-base text-gray-200 font-semibold align-middle whitespace-nowrap"),
				Name = "Label",
				Text = props.text,
			},
		},

		-- Always takes up its height, so the label doesn't shift when the tab changes
		v.create "Frame" {
			tag(function()
				return if v.read(props.active) == true then "h-0.5 bg-gray-200" else "h-0.5"
			end),
			Name = "Underline",
			LayoutOrder = 2,
		},

		table.unpack(props),
	}
end

return TabButton
