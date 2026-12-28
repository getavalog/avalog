local v = require("@packages/vide")
local tag = require("@src/styling/tag")

type CanBe<T> = (() -> T) | T

export type Size = "large" | "small"

export type Props = {
	title: CanBe<string>,
	size: Size?,
	[number]: any?,
}

const TITLE_TAGS_BY_SIZE: { [Size]: string } = {
	large = "h-7 text-lg",
	small = "h-6 text-base",
}

const function Section(props: Props)
	return v.create "Frame" {
		tag("flex flex-col items-stretch justify-stretch gap-2"),
		Name = script.Name,

		v.create "TextLabel" {
			tag(function()
				return `{TITLE_TAGS_BY_SIZE[(props.size or "small") :: Size]} text-gray-100 font-semibold align-middle whitespace-nowrap`
			end),
			Name = "Title",
			Text = props.title,
			LayoutOrder = -1,
		},

		table.unpack(props),
	}
end

return Section
