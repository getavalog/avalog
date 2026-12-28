local assets = require("@src/assets")
local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local tilly = require("@src/styling/tilly")
local Bevel = require("./Bevel")

const tokens = tilly:getTokens()

const LIP_HEIGHT = 3
const LIP_COLOR = Color3.new(0.8, 0.8, 0.8)

type CanBe<T> = (() -> T) | T

export type Props = {
	query: CanBe<string>?,
	placeholder: CanBe<string>?,
	onChange: ((query: string) -> ())?,
	onSubmit: ((query: string) -> ())?,
	[number]: any?,
}

const function SearchBar(props: Props)
	return v.create "Frame" {
		tag("h-10 max-w-lg grow bg-secondary-dark rounded-full px-4 flex flex-row items-center content-center gap-1"),
		Name = "SearchBar",

		Bevel {
			lip = LIP_HEIGHT,
			color = LIP_COLOR,
		},

		v.create "ImageLabel" {
			tag("size-6 fill-gray-100"),
			Name = "Icon",
			Image = assets.icons["search.svg"],
			LayoutOrder = 1,
		},

		v.create "TextBox" {
			tag("flex-1 h-6 text-base text-gray-100 font-medium align-middle whitespace-nowrap"),
			Name = "Input",
			LayoutOrder = 2,
			ClearTextOnFocus = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			PlaceholderColor3 = tokens["color-gray-400"], -- Tilly has no placeholder utility
			PlaceholderText = function()
				return (v.read(props.placeholder :: any) or "Search...") :: string
			end,
			Text = function()
				return (v.read(props.query :: any) or "") :: string
			end,

			v.changed("Text", function(text: string)
				if props.onChange then
					props.onChange(text)
				end
			end),

			(v.action :: any)(function(textBox: TextBox)
				textBox.FocusLost:Connect(function(enterPressed: boolean)
					if enterPressed and props.onSubmit then
						props.onSubmit(textBox.Text)
					end
				end)
			end),
		},

		table.unpack(props),
	}
end

return SearchBar
