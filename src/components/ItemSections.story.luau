const v = require("@packages/vide")
const ItemSections = require("@src/components/ItemSections")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")
const tag = require("@src/styling/tag")

return story {
	fill = true,
	controls = {
		Sections = 20,
		ItemsPerSection = 40,
		MaxRows = 3,
	},
	render = function(controls)
		const sections: { ItemSections.ItemSection } = {}
		for index = 1, controls.Sections do
			table.insert(sections, {
				id = `section{index}`,
				title = `Section {index}`,
				items = catalogState.mockItems(math.max(controls.ItemsPerSection, 0), index % 2 == 0),
				maxRows = controls.MaxRows,
			})
		end

		return ItemSections {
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
