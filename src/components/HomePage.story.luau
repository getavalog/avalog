const v = require("@packages/vide")
const HomePage = require("@src/components/HomePage")
const catalogState = require("@src/state/catalogState")
const constants = require("@src/constants")
const story = require("@src/story")
const tag = require("@src/styling/tag")

return story {
	fill = true,
	controls = {
		ItemsPerSection = 6,
	},
	render = function(controls)
		const sections = {}
		for index, section in constants.homeSections do
			sections[section.id] = catalogState.mockItems(math.max(controls.ItemsPerSection, 0), index == 1)
		end

		return HomePage {
			sections = v.source(sections),
			onPress = function(item)
				print("Item pressed:", item.name)
			end,
			{
				tag("flex-1"),
			},
		}
	end,
}
