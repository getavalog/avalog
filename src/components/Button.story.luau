const Button = require("@src/components/Button")
const story = require("@src/story")

return story {
	controls = {
		Text = "Button",
		Variant = "secondary",
		Size = "medium",
		Disabled = false,
	},
	options = {
		Variant = { "secondary", "primary", "danger", "cosmetic", "ghost" },
		Size = { "large", "medium", "small" },
	},
	render = function(controls)
		return Button {
			content = { controls.Text },
			variant = controls.Variant,
			size = controls.Size,
			disabled = controls.Disabled,
			onPress = function()
				print("Button pressed")
			end,
		}
	end,
}
