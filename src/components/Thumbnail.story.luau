const Thumbnail = require("@src/components/Thumbnail")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")

return story {
	controls = {
		Size = 32,
		Color = "secondary",
		Cosmetic = false,
	},
	options = {
		Color = { "secondary", "secondary-light", "danger", "primary" },
	},
	render = function(controls)
		return Thumbnail {
			image = catalogState.thumbnail(catalogState.mockItems(1)[1], 150),
			size = controls.Size,
			color = controls.Color,
			cosmetic = controls.Cosmetic,
		}
	end,
}
