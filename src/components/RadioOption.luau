local HeadlessButton = require("@src/vendor/horseman/Button")
local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local Radio = require("./Radio")

type CanBe<T> = (() -> T) | T

export type Props = {
	label: CanBe<string>,
	selected: CanBe<boolean>,
	onSelect: (() -> ())?,
	[number]: any?,
}

const function RadioOption(props: Props)
	return HeadlessButton {
		onPress = props.onSelect,
		{
			tag("py-1 flex flex-row items-center content-center justify-between gap-2"),
			Name = "RadioOption",

			v.create "TextLabel" {
				tag("h-6 text-base text-gray-300 font-medium align-middle whitespace-nowrap"),
				Name = "Label",
				LayoutOrder = 1,
				Text = props.label,
			},
			Radio {
				selected = props.selected,
				{
					LayoutOrder = 2,
				},
			},
		},

		table.unpack(props),
	}
end

return RadioOption
