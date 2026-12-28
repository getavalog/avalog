local HeadlessButton = require("@src/vendor/horseman/Button")
local IconText = require("@src/vendor/horseman/IconText")
local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local Bevel = require("./Bevel")

const LIP_HEIGHT = 3
const LIP_COLOR = Color3.new(0.7, 0.7, 0.7)
const DISABLED_TRANSPARENCY = 0.5

type CanBe<T> = (() -> T) | T
export type Size = "large" | "medium" | "small"
export type Variant = "primary" | "secondary" | "danger" | "warning" | "cosmetic" | "ghost"
export type Padding = { x: number, y: number } -- In spacing units

const PADDING_BY_SIZE: { [Size]: Padding } = {
	large = {
		x = 5,
		y = 3,
	},
	medium = {
		x = 4,
		y = 2.5,
	},
	small = {
		x = 3,
		y = 1.5,
	},
}

const CONTENT_TAGS_BY_SIZE: { [Size]: string } = {
	large = "*:size-7 *:text-lg",
	medium = "*:size-6 *:text-base",
	small = "*:size-6 *:text-base",
}

const COLORS_BY_VARIANT: { [Variant]: { idle: string, pressed: string }? } = {
	primary = {
		idle = "primary",
		pressed = "primary-dark",
	},
	secondary = {
		idle = "secondary",
		pressed = "secondary-dark",
	},
	danger = {
		idle = "danger",
		pressed = "danger-dark",
	},
	warning = {
		idle = "amber-500",
		pressed = "amber-600",
	},
	cosmetic = {
		idle = "violet-500",
		pressed = "violet-600",
	},
}

export type Props = {
	content: CanBe<{ string }>?,
	children: { any }?,
	variant: CanBe<Variant>?,
	size: CanBe<Size>?,
	padding: CanBe<Padding>?,
	rounded: string?,
	disabled: CanBe<boolean>?,
	onPress: (() -> ())?,
	onHover: (() -> ())?,
	[number]: any?,
}

const function Button(props: Props)
	const isPressed = v.source(false)

	const function size(): Size
		return (v.read(props.size) or "medium") :: Size
	end

	const function variantColors()
		return COLORS_BY_VARIANT[(v.read(props.variant) or "secondary") :: Variant]
	end

	return HeadlessButton {
		tag(function()
			const surfaceColors = variantColors()
			const padding = (v.read(props.padding) or PADDING_BY_SIZE[size()]) :: Padding
			const tags = {
				props.rounded or "rounded-lg",
				`px-{padding.x} py-{padding.y}`,
				"flex flex-row items-center justify-center gap-2",
			}
			if surfaceColors ~= nil then
				table.insert(tags, `bg-{if isPressed() then surfaceColors.pressed else surfaceColors.idle}`)
			end
			return table.concat(tags, " ")
		end),
		{
			BackgroundTransparency = function()
				return if v.read(props.disabled) and variantColors() ~= nil then DISABLED_TRANSPARENCY else 0
			end,
		},

		disabled = props.disabled,
		onPress = props.onPress,
		onHover = props.onHover,

		v.changed("GuiState", function(state: Enum.GuiState)
			isPressed(state == Enum.GuiState.Press)
		end),

		Bevel {
			lip = function()
				return if variantColors() ~= nil and not isPressed() then LIP_HEIGHT else 0
			end,
			color = LIP_COLOR,
		},

		v.show(function()
			return v.read(props.content) ~= nil
		end, function()
			return IconText {
				tag(function()
					return `flex flex-row items-center gap-2 {CONTENT_TAGS_BY_SIZE[size()]} *:text-gray-100 *:fill-gray-100 *:font-semibold *:align-middle *:whitespace-nowrap`
				end),
				content = props.content,
			}
		end),

		props.children or {},
		table.unpack(props),
	}
end

return Button
