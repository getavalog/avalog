const v = require("@packages/vide")

const ViewportGui = require("@src/guis/ViewportGui")
const tilly = require("@src/styling/tilly")

return {
	vide = v,
	story = function(props: { target: GuiObject })
		const gui = ViewportGui({
			Parent = props.target,
		})

		v.cleanup(function()
			gui:Destroy()
			tilly:destroy()
		end)

		return nil -- The Gui is already parented to the target
	end,
}
