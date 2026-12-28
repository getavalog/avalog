local assets = require("@src/assets")
local v = require("@packages/vide")
local catalogState = require("@src/state/catalogState")
local tag = require("@src/styling/tag")
local Button = require("./Button")
local IconButton = require("./IconButton")
local Thumbnail = require("./Thumbnail")

type Item = catalogState.Item

export type Props = {
	item: () -> Item,
	equipped: () -> boolean,
	locked: (() -> boolean)?,
	onPurchase: ((item: Item) -> ())?,
	onJoinGroup: ((item: Item) -> ())?,
	onClose: (() -> ())?,
	[number]: any?,
}

const function ItemPanel(props: Props)
	const function isOffsale(): boolean
		return props.item().price == nil
	end

	const function isCatalogLess(): boolean
		return props.item().cosmeticId ~= nil
	end

	const function isLocked(): boolean
		return props.locked ~= nil and props.locked()
	end

	v.effect(function()
		if not props.equipped() and props.onClose ~= nil then
			props.onClose()
		end
	end)

	return v.create "Frame" {
		tag("flex-1 auto-none bg-background-light p-4 flex flex-col items-stretch justify-stretch gap-2"),
		Name = "ItemPanel",

		v.create "Frame" {
			tag("flex flex-row"),
			Name = "Header",
			LayoutOrder = 1,

			IconButton {
				icon = assets.icons["arrowLeft.svg"],
				variant = "ghost",
				padding = {
					x = 0,
					y = 0,
				},
				onPress = props.onClose,
				{
					Name = "Back",
				},
			},
		},

		v.create "Frame" {
			tag("flex-1 flex flex-col items-stretch justify-stretch gap-2"),
			Name = "Details",
			LayoutOrder = 2,

			v.create "Frame" {
				tag("flex flex-col items-stretch justify-stretch"),
				Name = "Text",
				LayoutOrder = 1,

				v.create "TextLabel" {
					tag("h-7 text-lg text-gray-100 font-semibold align-middle truncate whitespace-nowrap"),
					Name = "Name",
					LayoutOrder = 1,
					Text = function()
						return props.item().name
					end,
					AutoLocalize = false,
				},
				v.create "TextLabel" {
					tag("h-6 text-base text-gray-400 font-medium align-middle truncate whitespace-nowrap"),
					Name = "Creator",
					LayoutOrder = 2,
					Text = function()
						return props.item().creator
					end,
					AutoLocalize = false,
				},
			},

			v.create "Frame" {
				tag("flex flex-row items-center content-center justify-center"),
				Name = "ThumbnailContainer",
				LayoutOrder = 2,

				Thumbnail {
					size = 40,
					image = function()
						return catalogState.thumbnail(props.item(), 420)
					end,
					cosmetic = function()
						return props.item().cosmetic == true
					end,
				},
			},

			v.switch(function(): string?
				const item = props.item()
				if item.cosmetic then
					return "cosmetic"
				end
				return if item.description ~= nil and item.description ~= "" then "description" else nil
			end)({
				cosmetic = function()
					return v.create "Frame" {
						tag("flex flex-row items-center content-center gap-2 bg-secondary rounded-lg p-3"),
						Name = "CosmeticNote",
						LayoutOrder = 3,

						v.create "TextLabel" {
							tag("text-base text-gray-300 font-medium align-middle"),
							Text = "Wear this cosmetic's special effects across all games using Avalog",
						},
					}
				end,
				description = function()
					return v.create "TextLabel" {
						tag("h-12 auto-none text-base text-gray-300 font-medium truncate"),
						Name = "Description",
						LayoutOrder = 3,
						Text = function()
							return props.item().description or ""
						end,
						AutoLocalize = false,
					}
				end,
			}),
		},

		v.create "Frame" {
			tag("flex flex-row items-center gap-2"),
			Name = "Buttons",
			LayoutOrder = 3,

			Button {
				variant = function()
					return if props.item().cosmetic then "cosmetic" else "primary"
				end,
				disabled = function()
					return if isCatalogLess() then not isLocked() else isOffsale()
				end,
				onPress = function()
					if isCatalogLess() then
						if props.onJoinGroup then
							props.onJoinGroup(props.item())
						end
					elseif props.onPurchase then
						props.onPurchase(props.item())
					end
				end,
				content = function()
					if isCatalogLess() then
						return { if isLocked() then "Join group" else "Unlocked" }
					end

					const price = catalogState.formatPrice(props.item())
					return if price == nil
						then { "Offsale" }
						else {
							assets.icons["robux.svg"],
							price,
						}
				end,
				{
					tag("flex-1"),
					Name = "Purchase",
				},
			},
		},

		table.unpack(props),
	}
end

return ItemPanel
