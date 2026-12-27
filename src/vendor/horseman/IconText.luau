local v = require(script.Parent.Parent.Parent.Parent.vide)

type CanBe<T> = (() -> T) | T

export type Props = {
	content: CanBe<{ string }>?,
	[number]: any?,
}

const function IconText(props: Props)
	const function content(): { string }
		return v.read(props.content) :: { string } or {}
	end

	return v.create "Frame" {
		v.values(content, function(contentString, index)
			return v.switch(v.source(string.find(contentString, "rbxassetid://", 1, true) == nil)) {
				[true] = function()
					return v.create "TextLabel" {
						Text = contentString,
						LayoutOrder = index,
					}
				end,
				[false] = function()
					return v.create "ImageLabel" {
						Image = contentString,
						LayoutOrder = index,
					}
				end,
			}
		end),

		table.unpack(props),
	}
end

return IconText
