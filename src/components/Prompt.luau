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
	body: CanBe<string>?,
	bodyOverride: (() -> any)?,
	actions: CanBe<{ Action }>?,
	[number]: any?,
}

--[[
A confirmation dialog: title, wrapped body text, and a row of buttons (the first is primary).
`bodyOverride` creates custom UI to show in place of the body text.
]]
const function Prompt(props: Props)
	return v.create "Frame" {
		tag("w-sm bg-background rounded-3xl px-8 py-6 shadow-xl flex flex-col gap-6"),
		Name = "Prompt",

		v.create "Frame" {
			tag("w-80 auto-y flex flex-col items-stretch justify-stretch"),
			Name = "Text",
			LayoutOrder = 1,

			v.create "TextLabel" {
				tag("h-8 text-xl text-gray-100 font-semibold align-middle whitespace-nowrap"),
				Name = "Title",
				Text = props.title,
				LayoutOrder = 1,
			},

			if props.bodyOverride
				then v.create "Frame" {
					tag("w-full auto-y flex flex-col"),
					Name = "BodyOverride",
					LayoutOrder = 2,

					props.bodyOverride(),
				}
				else v.create "TextLabel" {
					-- py-0.6 pads the glyphs out to Figma's 24px line boxes
					tag("w-80 py-0.6 text-base text-gray-300 leading-tight whitespace-normal"),
					Name = "Body",
					AutomaticSize = Enum.AutomaticSize.Y, -- Wraps at the fixed width instead of growing
					Text = function()
						return (v.read(props.body) or "") :: string
					end,
					Visible = function()
						return (v.read(props.body) or "") ~= ""
					end,
					LayoutOrder = 2,
				},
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

return Prompt
