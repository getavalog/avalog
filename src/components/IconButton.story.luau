const IconButton = require("@src/components/IconButton")
const assets = require("@src/assets")
const story = require("@src/story")

return story {
	controls = {
		Icon = "undo.svg",
		Variant = "secondary",
		Disabled = false,
	},
	options = {
		Icon = { "undo.svg", "cart.svg", "delete.svg", "dismiss.svg", "search.svg", "robux.svg" },
		Variant = { "secondary", "primary", "danger", "cosmetic", "ghost" },
	},
	render = function(controls)
		return IconButton {
			icon = (assets.icons :: { [string]: string })[controls.Icon],
			variant = controls.Variant,
			disabled = controls.Disabled,
			onPress = function()
				print("IconButton pressed")
			end,
		}
	end,
}
