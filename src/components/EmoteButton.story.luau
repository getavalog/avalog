const EmoteButton = require("@src/components/EmoteButton")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")

return story {
	controls = {
		Playing = false,
	},
	render = function(controls)
		return EmoteButton {
			icon = catalogState.thumbnail(catalogState.mockItems(1)[1], 150),
			playing = controls.Playing,
			onPress = function()
				print("EmoteButton pressed")
			end,
		}
	end,
}
