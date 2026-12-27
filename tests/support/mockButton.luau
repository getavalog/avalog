const j = require("@devPackages/JestGlobals")
local avalogModule = require("./avalogModule")

const propsByButton: { [Instance]: any } = setmetatable({}, { __mode = "k" }) :: any

--[[
Replaces the headless Button with one that remembers its props, since scripts can't fire `Activated`. Call before
requiring components. Returns a function that presses a button as a player would, doing nothing while it's disabled.
]]
const function mockButton(): (button: any) -> ()
	j.jest.mock(avalogModule.vendor.horseman.Button, function()
		const v: any = require("@packages/vide")
		return function(props: any): any
			const button = v.create "TextButton" {
				Interactable = function()
					return not v.read(props.disabled)
				end,

				table.unpack(props),
			}
			propsByButton[button] = props
			return button
		end
	end)

	return function(button: any)
		const props = propsByButton[button]
		if props == nil then
			error(`{button} isn't a button`)
		end
		const onPress: (() -> ())? = props.onPress
		if button.Interactable and onPress then
			onPress()
		end
	end
end

return mockButton
