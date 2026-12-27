const v = require("@packages/vide")
const CategoryTabs = require("@src/components/CategoryTabs")
const constants = require("@src/constants")
const story = require("@src/story")

const CATEGORY_IDS = {}
for _, category in constants.categories do
	table.insert(CATEGORY_IDS, category.id)
end

return story {
	fill = true,
	controls = {
		Active = "clothing",
	},
	options = {
		Active = CATEGORY_IDS,
	},
	render = function(controls)
		const active = v.source(controls.Active :: string)
		const subcategory = v.source(nil :: string?)

		return CategoryTabs {
			categories = function()
				return constants.categories
			end,
			active = active,
			activeSubcategory = subcategory,
			onSelect = function(id)
				if id ~= active() then
					subcategory(nil)
				end
				active(id)
			end,
			onSelectSubcategory = function(id)
				subcategory(id)
			end,
		}
	end,
}
