const v = require("@packages/vide")
const AvatarPanel = require("@src/components/AvatarPanel")
const PanelSlot = require("@src/components/PanelSlot")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")
const tag = require("@src/styling/tag")

return story {
	fill = true,
	controls = {
		Worn = 4,
		Selected = 0, -- 0 selects nothing
		CanUndo = true,
		CanRedo = true,
	},
	render = function(controls)
		const outfit = v.source(catalogState.mockItems(math.max(controls.Worn, 0)))
		const selected: v.Source<number?> = v.source(if controls.Selected > 0 then controls.Selected else nil)

		return v.create "Frame" {
			tag("flex-1 flex flex-row items-stretch content-stretch"),
			Name = "AvatarPanelContainer",

			PanelSlot {
				{
					AvatarPanel {
						assets = outfit,
						selected = selected,
						canUndo = function()
							return controls.CanUndo
						end,
						canRedo = function()
							return controls.CanRedo
						end,
						onReelPress = function(index)
							selected(if (selected :: any)() == index then nil else index)
						end,
						onReset = function()
							outfit({})
						end,
						onUndo = function()
							print("Undo pressed")
						end,
						onRedo = function()
							print("Redo pressed")
						end,
						onPurchase = function()
							print("Purchase pressed")
						end,
						onDone = function()
							print("Done pressed")
						end,
					},
				},
			},
		}
	end,
}
