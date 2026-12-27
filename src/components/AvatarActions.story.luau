const AvatarActions = require("@src/components/AvatarActions")
const story = require("@src/story")

return story {
	controls = {
		CanUndo = true,
		CanRedo = true,
		CanPurchase = true,
	},
	render = function(controls)
		return AvatarActions {
			canUndo = controls.CanUndo,
			canRedo = controls.CanRedo,
			canPurchase = controls.CanPurchase,
			onClear = function()
				print("Clear pressed")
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
		}
	end,
}
