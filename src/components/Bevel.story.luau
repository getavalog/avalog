const v = require("@packages/vide")
const Bevel = require("@src/components/Bevel")
const story = require("@src/story")
const tag = require("@src/styling/tag")

return story {
	controls = {
		Color = "secondary",
		Lip = 3, -- Pixels
		Darken = 0.3, -- 0 to 1
		Rounded = "rounded-xl",
		Size = 24,
	},
	options = {
		Color = { "secondary", "secondary-light", "secondary-dark", "primary", "danger", "cosmetic" },
		Rounded = { "rounded-xl", "rounded-lg", "rounded-2xl", "rounded-full" },
	},
	render = function(controls)
		return v.create "Frame" {
			tag(function()
				return `bg-{controls.Color} {controls.Rounded} size-{controls.Size}`
			end),

			Bevel {
				lip = function()
					return math.max(controls.Lip, 0)
				end,
				color = function()
					const brightness = 1 - math.clamp(controls.Darken, 0, 1)
					return Color3.new(brightness, brightness, brightness)
				end,
			},
		}
	end,
}
