local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local Button = require("./Button")

type CanBe<T> = (() -> T) | T

export type Props = {
	icon: CanBe<string>,
	variant: CanBe<Button.Variant>?,
	padding: CanBe<Button.Padding>?,
	disabled: CanBe<boolean>?,
	onPress: (() -> ())?,
	onHover: (() -> ())?,
	[number]: any?,
}

const DEFAULT_PADDING: Button.Padding = {
	x = 2.5,
	y = 2.5,
}

const function IconButton(props: Props)
	return Button {
		variant = props.variant,
		disabled = props.disabled,
		onPress = props.onPress,
		onHover = props.onHover,
		padding = props.padding or DEFAULT_PADDING,
		children = {
			v.create "ImageLabel" {
				tag("size-6 fill-gray-100"),
				Name = "Icon",
				BackgroundTransparency = 1,
				Image = props.icon,
			},
		},

		table.unpack(props),
	}
end

return IconButton
