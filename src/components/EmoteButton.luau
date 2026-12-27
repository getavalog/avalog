local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local Button = require("./Button")

type CanBe<T> = (() -> T) | T

export type Props = {
	icon: CanBe<string>,
	playing: CanBe<boolean>?, -- Highlighted while the emote plays
	onPress: (() -> ())?,
	[number]: any?,
}

const function EmoteButton(props: Props)
	return Button {
		variant = function()
			return if v.read(props.playing) then "primary" else "secondary"
		end,
		onPress = props.onPress,
		padding = {
			x = 2,
			y = 2,
		},
		rounded = "rounded-xl",
		children = {
			v.create "ImageLabel" {
				tag("size-8"),
				Name = "Icon",
				Image = props.icon,
			},
		},

		table.unpack(props),
	}
end

return EmoteButton
