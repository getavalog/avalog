const v = require("@packages/vide")
const ItemReel = require("@src/components/ItemReel")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")

return story {
	controls = {
		Items = 4,
		Selected = 0, -- 0 selects nothing
		Cosmetic = false,
	},
	render = function(controls)
		const items = v.source(catalogState.mockItems(math.max(controls.Items, 0), controls.Cosmetic))
		const selected: v.Source<number?> = v.source(if controls.Selected > 0 then controls.Selected else nil)

		return ItemReel {
			items = items,
			selected = selected,
			onPress = function(index)
				selected(if (selected :: any)() == index then nil else index)
			end,
		}
	end,
}
