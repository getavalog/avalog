const v = require("@packages/vide")
const Catalog = require("@src/components/Catalog")
const catalogState = require("@src/state/catalogState")
const constants = require("@src/constants")
const story = require("@src/story")
const tag = require("@src/styling/tag")

const CATEGORY_IDS = {}
for _, category in constants.categories do
	table.insert(CATEGORY_IDS, category.id)
end

return story {
	fill = true,
	controls = {
		Category = CATEGORY_IDS[1],
		Query = "",
		Items = 12,
		ItemsPerSection = 6,
		Loading = false,
	},
	options = {
		Category = CATEGORY_IDS,
	},
	render = function(controls)
		const category = v.source(controls.Category :: string)
		const subcategory = v.source(nil :: string?)
		const query = v.source(controls.Query :: string)

		const sections = {}
		for index, section in constants.homeSections do
			sections[section.id] = catalogState.mockItems(math.max(controls.ItemsPerSection, 0), index == 1)
		end

		return Catalog {
			category = category,
			subcategory = subcategory,
			query = query,
			items = v.source(catalogState.mockItems(math.max(controls.Items, 0))),
			sections = v.source(sections),
			loading = v.source(controls.Loading),
			onCategory = function(id)
				if id ~= category() then
					subcategory(nil)
				end
				category(id)
			end,
			onSubcategory = function(id)
				subcategory(id)
			end,
			onSearch = function(text)
				query(text)
			end,
			onItemPress = function(item)
				print("Item pressed:", item.name)
			end,
			{
				tag("flex-1"),
			},
		}
	end,
}
