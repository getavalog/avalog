const v = require("@packages/vide")
const ItemButton = require("@src/components/ItemButton")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")

return story {
	controls = {
		Name = "Curtsy",
		Creator = "Roblox",
		Price = 75, -- 0 shows Free
		OffSale = false,
		Cosmetic = false,
		Equipped = false,
		Hovered = false,
	},
	render = function(controls)
		const item = table.clone(catalogState.mockItems(1)[1])
		item.name = controls.Name
		item.creator = controls.Creator
		item.price = if controls.OffSale then nil else controls.Price
		item.cosmetic = controls.Cosmetic

		return ItemButton {
			item = item,
			equipped = controls.Equipped,
			hovered = v.source(controls.Hovered),
			onPress = function(pressed)
				print("ItemButton pressed:", pressed.name)
			end,
			onDetails = function(pressed)
				print("ItemButton details:", pressed.name)
			end,
		}
	end,
}
