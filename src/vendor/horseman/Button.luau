local v = require(script.Parent.Parent.Parent.Parent.vide)

type CanBe<T> = (() -> T) | T

export type Props = {
	disabled: CanBe<boolean>?,
	onPress: (() -> ())?,
	onHover: (() -> ())?,
	[number]: any?,
}

const function Button(props: Props)
	const function disabled()
		return v.read(props.disabled) or false
	end

	return v.create "TextButton" {
		Text = "",

		Active = function()
			return not disabled()
		end,
		Interactable = function()
			return not disabled()
		end,
		AutoButtonColor = false,

		Activated = function()
			if not disabled() and props.onPress then
				props.onPress()
			end
		end,
		MouseEnter = function()
			if props.onHover then
				props.onHover()
			end
		end,

		table.unpack(props),
	}
end

return Button
