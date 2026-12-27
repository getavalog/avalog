local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local Button = require("./Button")

type CanBe<T> = (() -> T) | T

export type Action = {
	text: string,
	variant: Button.Variant?,
	onPress: (() -> ())?,
}

export type Props = {
	title: CanBe<string>,
	actions: CanBe<{ Action }>?,
	[number]: any?,
}

--[[
A short message with small buttons, e.g. "You got toasted!" [Okay] [What]
]]
const function Toast(props: Props)
	return v.create "Frame" {
		tag("bg-background rounded-2xl p-4 shadow-lg flex flex-row items-center gap-9"),
		Name = "Toast",

		v.create "TextLabel" {
			tag("h-7 text-lg text-gray-100 font-bold align-middle whitespace-nowrap"),
			Name = "Title",
			Text = props.title,
			LayoutOrder = 1,
		},

		v.create "Frame" {
			tag("flex flex-row gap-2"),
			Name = "Actions",
			LayoutOrder = 2,

			v.values(function()
				return (v.read(props.actions) or {}) :: { Action }
			end, function(action: Action, index: () -> number)
				return Button {
					content = { action.text },
					variant = action.variant or if index() == 1 then "primary" else "secondary",
					size = "small",
					onPress = action.onPress,
					{
						LayoutOrder = index,
					},
				}
			end),
		},

		table.unpack(props),
	}
end

return Toast
