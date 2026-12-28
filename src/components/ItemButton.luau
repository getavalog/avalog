local HeadlessButton = require("@src/vendor/horseman/Button")
local assets = require("@src/assets")
local v = require("@packages/vide")
local catalogState = require("@src/state/catalogState")
local tag = require("@src/styling/tag")
local tilly = require("@src/styling/tilly")
local Button = require("./Button")
local Thumbnail = require("./Thumbnail")

const tokens = tilly:getTokens()

const NAME_GAP = -tokens.spacing -- Name and creator overlap slightly in Figma
const DEFAULT_WIDTH = tokens.spacing * 32

type Item = catalogState.Item
type CanBe<T> = (() -> T) | T

export type Props = {
	item: Item,
	equipped: CanBe<boolean>?, -- Outlines the thumbnail and swaps the text for a Details button
	hovered: (() -> boolean)?, -- Forces the hover look, for stories
	width: (() -> number)?, -- In pixels, 128 by default. The thumbnail stays square
	onPress: ((item: Item) -> ())?,
	onDetails: ((item: Item) -> ())?,
	[number]: any?,
}

--[[
One line of text, cut off at the button's width (without max-w-32, the text would widen the button)
]]
const function Line(text: string?, tags: string, layoutOrder: number)
	return v.create "TextLabel" {
		tag(function()
			return `h-6 max-w-32 text-base {tags} align-middle truncate whitespace-nowrap`
		end),
		LayoutOrder = layoutOrder,
		Text = text or "",
	}
end

const function ItemButton(props: Props)
	const item = props.item
	const price = catalogState.formatPrice(item)
	const hovered = v.source(false)

	const isEquipped = v.derive(function(): boolean
		return v.read(props.equipped) == true
	end)
	const function isHovered(): boolean
		return hovered() or (props.hovered ~= nil and props.hovered())
	end
	const function width(): number
		return if props.width then props.width() else DEFAULT_WIDTH
	end

	return HeadlessButton {
		onPress = function()
			if props.onPress then
				props.onPress(item)
			end
		end,

		{
			tag("flex flex-col items-stretch justify-stretch gap-2"),
			{
				Name = "ItemButton",
				BackgroundTransparency = 1,
				Size = function()
					return UDim2.fromOffset(width(), 0)
				end,
			},

			v.changed("GuiState", function(state: Enum.GuiState)
				hovered(state == Enum.GuiState.Hover or state == Enum.GuiState.Press)
			end),

			Thumbnail {
				size = 32,
				image = catalogState.thumbnail(item, 150),
				cosmetic = item.cosmetic,
				outlined = isEquipped,
				color = function()
					return if isHovered() then "secondary-light" else "secondary"
				end,
				{
					Size = function()
						return UDim2.fromOffset(width(), width())
					end,
					LayoutOrder = 1,
				},
			},

			v.show(isEquipped, function()
				return Button {
					content = { "Details" },
					variant = if item.cosmetic then "cosmetic" else "primary",
					onPress = function()
						if props.onDetails then
							props.onDetails(item)
						end
					end,
					{
						Name = "Details",
						LayoutOrder = 2,
					},
				}
			end, function()
				return v.create "Frame" {
					tag("flex flex-col items-stretch justify-stretch gap-1"),
					Name = "Text",
					LayoutOrder = 2,
					AutoLocalize = false,

					v.create "Frame" {
						Name = "Names",
						LayoutOrder = 1,

						-- Tilly's gap can't be negative
						(v.create :: any)("UIListLayout")({
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, NAME_GAP),
							ItemLineAlignment = Enum.ItemLineAlignment.Stretch,
							HorizontalFlex = Enum.UIFlexAlignment.Fill,
						}),

						Line(item.name, "text-gray-100 font-semibold", 1),
						Line(item.creator, "text-gray-400 font-medium", 2),
					},

					v.show(function()
						return price ~= nil
					end, function()
						return v.create "Frame" {
							tag("flex flex-row items-center"),
							Name = "Price",
							LayoutOrder = 2,

							v.create "ImageLabel" {
								tag("size-6 fill-gray-100"),
								Name = "RobuxIcon",
								BackgroundTransparency = 1,
								Image = assets.icons["robux.svg"],
								LayoutOrder = 1,
							},
							v.create "TextLabel" {
								tag("h-6 text-base text-gray-100 font-medium align-middle whitespace-nowrap"),
								Name = "Amount",
								Text = price,
								LayoutOrder = 2,
							},
						}
					end),
				}
			end),
		},

		table.unpack(props),
	}
end

return ItemButton
