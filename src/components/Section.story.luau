const Section = require("@src/components/Section")
const story = require("@src/story")

return story {
	controls = {
		Title = "Body scale",
		Size = "large",
	},
	options = {
		Size = { "large", "small" },
	},
	render = function(controls)
		return Section {
			title = controls.Title,
			size = controls.Size,
		}
	end,
}
