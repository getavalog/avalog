const v = require("@packages/vide")
const Slider = require("@src/components/Slider")
const story = require("@src/story")
const tag = require("@src/styling/tag")

return story {
	controls = {
		Variant = "secondary",
		Progress = 0.6, -- 0 to 1
	},
	options = {
		Variant = { "primary", "secondary" },
	},
	render = function(controls)
		const progress = v.source(controls.Progress)

		return v.create "Frame" {
			tag("w-80 flex flex-row items-center content-center"),
			Name = "SliderContainer",

			Slider {
				variant = controls.Variant,
				progress = progress,
				onChange = function(value: number)
					progress(value)
				end,
			},
		}
	end,
}
