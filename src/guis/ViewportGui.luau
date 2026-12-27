local v = require("@packages/vide")
local tilly = require("@src/styling/tilly")
local Gui = require("@src/components/Gui")

const function getGuis(): v.Source<{ () -> ScreenGui }>
	local guis = v.source({})

	for _, guiModule in script.Parent:GetChildren() do
		if guiModule ~= script and string.match(guiModule.Name, "%.story$") == nil then
			guis(table.insert(guis(), require(guiModule) :: () -> ScreenGui)) -- Type cast to make the warning shut up)
		end
	end

	return guis
end

export type Props = {
	Parent: Instance?,
}

const function ViewportGui(props: Props)
	const gui = Gui({
		name = script.Name,
		parent = props.Parent,

		v.indexes(getGuis(), function(GuiComponent: any)
			return GuiComponent()({})
		end),
	})
	tilly:mount(gui)

	return gui
end

return ViewportGui
