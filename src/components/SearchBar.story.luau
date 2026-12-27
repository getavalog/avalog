const v = require("@packages/vide")
const SearchBar = require("@src/components/SearchBar")
const story = require("@src/story")
const tag = require("@src/styling/tag")

return story {
	fill = true,
	controls = {
		Query = "",
		Placeholder = "Search...",
	},
	render = function(controls)
		return v.create "Frame" {
			tag("flex flex-row"),
			Name = "SearchBarContainer",

			SearchBar {
				query = controls.Query,
				placeholder = controls.Placeholder,
				onSubmit = function(query)
					print("Search submitted:", query)
				end,
			},
		}
	end,
}
