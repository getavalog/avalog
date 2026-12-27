const TabButton = require("@src/components/TabButton")
const story = require("@src/story")

return story {
	controls = {
		Text = "Accessories",
		Active = false,
	},
	render = function(controls)
		return TabButton {
			text = controls.Text,
			active = controls.Active,
			onPress = function()
				print("TabButton pressed")
			end,
		}
	end,
}
