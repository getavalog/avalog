const ItemReelButton = require("@src/components/ItemReelButton")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")

return story {
	controls = {
		Active = false,
		Cosmetic = false,
	},
	render = function(controls)
		return ItemReelButton {
			item = catalogState.mockItems(1, controls.Cosmetic)[1],
			active = controls.Active,
			onPress = function()
				print("ItemReelButton pressed")
			end,
		}
	end,
}
