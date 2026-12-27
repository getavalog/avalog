const v = require("@packages/vide")
const VirtualList = require("@src/components/VirtualList")
const story = require("@src/story")
const tag = require("@src/styling/tag")

return story {
	fill = true,
	controls = {
		Items = 10000,
		ItemHeight = 40,
		Gap = 8,
	},
	render = function(controls)
		const labels = {}
		for index = 1, math.max(controls.Items, 0) do
			table.insert(labels, `Item {index}`)
		end

		return VirtualList {
			items = v.source(labels),
			itemHeight = controls.ItemHeight,
			gap = controls.Gap,
			onEndReached = function()
				print("End reached")
			end,
			render = function(label: () -> string)
				return v.create "TextLabel" {
					tag("w-full h-full bg-gray-800 rounded-md px-3 text-base text-gray-100 font-medium align-middle"),
					Text = label,
				}
			end,
			{
				tag("flex-1"),
			},
		}
	end,
}
