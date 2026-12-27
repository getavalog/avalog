local v = require("@packages/vide")
local tilly = require("@src/styling/tilly")
local tag = require("@src/styling/tag")

export type Values = { [string]: any }

export type Definition = {
	-- UI Labs primitive controls: each value is a string, number, boolean or Color3 default
	controls: { [string]: string | number | boolean | Color3 }?,
	-- Allowed values for string controls that act as dropdowns. Anything else typed in falls back to the control's
	-- default.
	options: { [string]: { string } }?,
	-- Stretch the content to fill the story, for components that take their size from a flex parent
	fill: boolean?,
	render: (values: Values) -> any,
}

type Props = {
	controls: { [string]: () -> any },
	target: GuiObject,
}

--[[
Builds a UI Labs Vide story. The content sits in a styled, full-size frame, gets plain control values, and is
remounted whenever a control changes, so it can pass them to props that aren't reactive.
]]
return function(definition: Definition)
	const defaults = definition.controls or {}
	const options = definition.options or {}

	return {
		vide = v,
		controls = definition.controls,
		story = function(props: Props)
			-- UI Labs passes every control as a Vide source. A fresh table whenever one changes makes v.values remount.
			const function snapshot(): { Values }
				const values = {}
				for key, source in props.controls do
					local value = source()
					if options[key] ~= nil and table.find(options[key], value) == nil then
						value = defaults[key]
					end
					values[key] = value
				end
				return { values }
			end

			const root = v.create "Frame" {
				tag("bg-gray-950 p-4 flex flex-col"),
				tag(function()
					return if definition.fill then "items-stretch justify-stretch" else "gap-4"
				end),
				Name = "Story",
				Size = UDim2.fromScale(1, 1),

				v.values(snapshot, function(values: Values)
					return definition.render(values)
				end),
			}
			tilly:mount(root)

			-- UI Labs requires modules afresh for every story load, so this Tilly instance isn't reused
			v.cleanup(function()
				root:Destroy()
				tilly:destroy()
			end)

			return root
		end,
	}
end
