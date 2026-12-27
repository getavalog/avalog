const v = require("@packages/vide")
const ItemsPage = require("@src/components/ItemsPage")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")
const tag = require("@src/styling/tag")

return story {
	fill = true,
	controls = {
		Items = 12,
		Loading = false,
	},
	render = function(controls)
		return ItemsPage {
			items = v.source(catalogState.mockItems(math.max(controls.Items, 0))),
			loading = v.source(controls.Loading),
			onPress = function(item)
				print("Item pressed:", item.name)
			end,
			tag("flex-1"),
		}
	end,
}
