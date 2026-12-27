const v = require("@packages/vide")
const ItemPanel = require("@src/components/ItemPanel")
const PanelSlot = require("@src/components/PanelSlot")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")
const tag = require("@src/styling/tag")

return story {
	fill = true,
	controls = {
		Name = "Example item test",
		Creator = "Avafe",
		Description = "Consequat cupidatat aliquip consequat aute tempor nostrud pariatur tempor aute enim cupidatat aliqua aliqua. Fugiat deserunt Lorem consectetur exercitation exercitation id aliquip sint qui ullamco ipsum qui excepteur incididunt enim. Qui cupidatat est cillum sunt laboris Lorem nulla ea minim est est. Dolor elit sunt in qui ea anim ipsum adipisicing Lorem elit irure.",
		Price = 240,
		OffSale = false,
		Cosmetic = false,
		Equipped = true,
	},
	render = function(controls)
		const item = table.clone(catalogState.mockItems(1)[1])
		item.name = controls.Name
		item.creator = controls.Creator
		item.description = controls.Description
		item.price = if controls.OffSale then nil else controls.Price
		item.cosmetic = controls.Cosmetic

		return v.create "Frame" {
			tag("flex-1 flex flex-row items-stretch content-stretch"),
			Name = "ItemPanelContainer",

			PanelSlot {
				{
					ItemPanel {
						item = function()
							return item
						end,
						equipped = function()
							return controls.Equipped
						end,
						onClose = function()
							print("ItemPanel close")
						end,
						onPurchase = function(purchased)
							print("ItemPanel purchase:", purchased.name)
						end,
					},
				},
			},
		}
	end,
}
