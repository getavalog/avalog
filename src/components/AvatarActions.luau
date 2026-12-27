local assets = require("@src/assets")
local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local Button = require("./Button")
local IconButton = require("./IconButton")

type CanBe<T> = (() -> T) | T

export type Props = {
	canUndo: CanBe<boolean>?,
	canRedo: CanBe<boolean>?,
	canPurchase: CanBe<boolean>?,
	onClear: (() -> ())?,
	onUndo: (() -> ())?,
	onRedo: (() -> ())?,
	onPurchase: (() -> ())?,
	onDone: (() -> ())?,
	[number]: any?,
}

--[[
Toolbar above the avatar: clear outfit, undo, redo, buy outfit, close
]]
const function AvatarActions(props: Props)
	return v.create "Frame" {
		tag("bg-background rounded-2xl p-2 flex flex-row items-center gap-2"),
		Name = "AvatarActions",

		IconButton {
			icon = assets.icons["delete.svg"],
			variant = "danger",
			onPress = props.onClear,
			{
				Name = "Clear",
				LayoutOrder = 1,
			},
		},
		IconButton {
			icon = assets.icons["undo.svg"],
			variant = "secondary",
			disabled = function()
				return v.read(props.canUndo) == false
			end,
			onPress = props.onUndo,
			{
				Name = "Undo",
				LayoutOrder = 2,
			},
		},
		IconButton {
			icon = assets.icons["redo.svg"],
			variant = "secondary",
			disabled = function()
				return v.read(props.canRedo) == false
			end,
			onPress = props.onRedo,
			{
				Name = "Redo",
				LayoutOrder = 3,
			},
		},
		IconButton {
			icon = assets.icons["cart.svg"],
			variant = "secondary",
			disabled = function()
				return v.read(props.canPurchase) == false
			end,
			onPress = props.onPurchase,
			{
				Name = "Purchase",
				LayoutOrder = 4,
			},
		},
		Button {
			content = { "Done" },
			variant = "primary",
			onPress = props.onDone,
			{
				Name = "Done",
				LayoutOrder = 5,
			},
		},

		table.unpack(props),
	}
end

return AvatarActions
