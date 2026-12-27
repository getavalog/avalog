const v = require("@packages/vide")

const ViewportGui = require("@src/guis/ViewportGui")
const tilly = require("@src/styling/tilly")
const avalogState = require("@src/state/avalogState")
const catalogState = require("@src/state/catalogState")
const avatarState = require("@src/state/avatarState")

return {
	vide = v,
	story = function(props: { target: GuiObject })
		const previousOpen = avalogState.open()
		avalogState.setOpen(true)

		v.cleanup(function()
			avatarState.clear()
			avalogState.setOpen(previousOpen)
		end)

		const gui = ViewportGui({
			Parent = props.target,
		})

		v.cleanup(function()
			gui:Destroy()
			tilly:destroy()
		end)

		return nil
	end,
}
