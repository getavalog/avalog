local v = require("@packages/vide")
local tag = require("@src/styling/tag")

export type Props = {
	latestVersion: string,
	features: { string },
	url: string,
	[number]: any?,
}

--[[
The body of the out-of-date prompt: the version to update to, its features, and a copyable link.

Everything is `w-full auto-y` rather than stretched by flex, down from the prompt's fixed-width text column. Wrapping
labels only get the right height when every ancestor up to a fixed width has a definite one: a stretched or
automatic width is still unknown when Roblox measures the text.
]]
const function UpdatePromptBody(props: Props)
	return v.create "Frame" {
		tag("w-full auto-y flex flex-col gap-4"),

		v.create "TextLabel" {
			tag("w-full py-0.6 text-base text-gray-300 leading-tight whitespace-normal"),
			AutomaticSize = Enum.AutomaticSize.Y,
			Text = `Hey dev! Update to v{props.latestVersion} to get the latest features and fixes.`,
			LayoutOrder = 1,
		},
		v.create "Frame" {
			tag("w-full auto-y flex flex-col"),
			Visible = #props.features > 0,
			LayoutOrder = 2,

			v.indexes(function()
				return props.features
			end, function(feature: () -> string, index: number)
				return v.create "TextLabel" {
					tag("w-full py-0.6 text-base text-gray-300 leading-tight whitespace-normal"),
					AutomaticSize = Enum.AutomaticSize.Y,
					Text = function()
						return `• {feature()}`
					end,
					LayoutOrder = index,
				}
			end),
		},
		v.create "Frame" {
			tag("w-full auto-y flex flex-row items-center content-center"),
			LayoutOrder = 3,

			v.create "TextBox" {
				tag(
					"flex-1 h-10 text-base text-gray-100 font-medium align-middle whitespace-nowrap bg-background-light px-3 rounded-lg"
				),
				TextEditable = false,
				ClearTextOnFocus = false,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Text = props.url,
				AutoLocalize = false,
			},
		},

		table.unpack(props),
	}
end

return UpdatePromptBody
