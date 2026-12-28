local assets = require("@src/assets")
local v = require("@packages/vide")
local tag = require("@src/styling/tag")

type CanBe<T> = (() -> T) | T

export type Variant = "primary" | "secondary"

type VariantColors = {
	surface: string,
	checkmark: string,
}

const COLORS_BY_VARIANT: { [Variant]: VariantColors } = {
	primary = {
		surface = "primary",
		checkmark = "gray-100",
	},
	secondary = {
		surface = "gray-100",
		checkmark = "background",
	},
}

export type Props = {
	checked: CanBe<boolean>,
	variant: CanBe<Variant>?,
	[number]: any?,
}

const function Checkbox(props: Props)
	const function colors()
		return COLORS_BY_VARIANT[(v.read(props.variant) or "secondary") :: Variant]
	end

	return v.create "Frame" {
		tag(function()
			const surface = colors().surface
			return `size-6 rounded-md {if v.read(props.checked) then `bg-{surface}` else `border border-{surface}`}`
		end),
		Name = "Checkbox",

		v.show(function()
			return v.read(props.checked)
		end, function()
			return v.create "ImageLabel" {
				tag(function()
					return `size-6 fill-{colors().checkmark}`
				end),
				Name = "Checkmark",
				Image = assets.icons["checkmark.svg"],
			}
		end),

		table.unpack(props),
	}
end

return Checkbox
