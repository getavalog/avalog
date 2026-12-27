local Icon = require("@packages/topbarplus")
local v = require("@packages/vide")
local assets = require("@src/assets")
local avalogState = require("@src/state/avalogState")

--[[
Adds the topbar button that opens and closes the menu. Call it in a Vide scope, which removes it on cleanup.
]]
const function createTopbarButton()
	const icon = Icon.new()
		:setName("Avalog")
		:setCaption("Avalog")
		:setImage(assets.icons["avalog.svg"])
		:setImageScale(0.6)
		:bindEvent("selected", function(selectedIcon)
			avalogState.setOpen(true)
			if not avalogState.open() then
				selectedIcon:deselect()
			end
		end)
		:bindEvent("deselected", function()
			avalogState.setOpen(false)
		end)

	v.effect(function()
		if avalogState.open() then
			icon:select()
		else
			icon:deselect()
		end
	end)

	v.cleanup(function()
		icon:destroy()
	end)
end

return createTopbarButton
