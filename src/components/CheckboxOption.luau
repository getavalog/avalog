local HeadlessButton = require("@src/vendor/horseman/Button")
local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local Checkbox = require("./Checkbox")

type CanBe<T> = (() -> T) | T

export type Props = {
	label: CanBe<string>,
	checked: CanBe<boolean>,
	onChange: ((checked: boolean) -> ())?,
	[number]: any?,
}

const function CheckboxOption(props: Props)
	return HeadlessButton {
		onPress = function()
			if props.onChange then
				props.onChange(not v.read(props.checked))
			end
		end,
		{
			tag("py-1 flex flex-row items-center content-center justify-between gap-2"),
			Name = "CheckboxOption",

			v.create "TextLabel" {
				tag("h-6 text-base text-gray-300 font-medium align-middle whitespace-nowrap"),
				Name = "Label",
				LayoutOrder = 1,
				Text = props.label,
			},
			Checkbox {
				checked = props.checked,
				{
					LayoutOrder = 2,
				},
			},
		},

		table.unpack(props),
	}
end

return CheckboxOption
