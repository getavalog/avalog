const v = require("@packages/vide")
const SearchPanel = require("@src/components/SearchPanel")
const PanelSlot = require("@src/components/PanelSlot")
const constants = require("@src/constants")
const story = require("@src/story")
const tag = require("@src/styling/tag")

type CatalogFilter = constants.CatalogFilter

return story {
	fill = true,
	render = function()
		const sort = v.source("relevance")
		const filters = v.source({} :: { [CatalogFilter]: true })

		return v.create "Frame" {
			tag("flex-1 flex flex-row items-stretch content-stretch"),
			Name = "SearchPanelContainer",

			PanelSlot {
				{
					SearchPanel {
						sort = sort,
						isFilterEnabled = function(filter)
							return filters()[filter] == true
						end,
						onSort = function(selectedSort)
							sort(selectedSort)
						end,
						onFilter = function(filter, enabled)
							const updatedFilters = table.clone(filters())
							updatedFilters[filter] = if enabled then true else nil
							filters(updatedFilters)
						end,
						onClose = function()
							print("SearchPanel close")
						end,
					},
				},
			},
		}
	end,
}
