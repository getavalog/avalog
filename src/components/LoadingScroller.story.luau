const v = require("@packages/vide")
const ItemButton = require("@src/components/ItemButton")
const LoadingScroller = require("@src/components/LoadingScroller")
const catalogState = require("@src/state/catalogState")
const story = require("@src/story")
const tag = require("@src/styling/tag")

return story {
	fill = true,
	controls = {
		PageSize = 12,
		Pages = 4,
		LoadSeconds = 0.5,
	},
	render = function(controls)
		const items = v.source(catalogState.mockItems(math.max(controls.PageSize, 0)))
		local loadedPages = 1
		local isLoading = false

		return LoadingScroller {
			onLoadMore = function()
				if isLoading or loadedPages >= controls.Pages then
					return
				end
				isLoading = true
				task.delay(controls.LoadSeconds, function()
					const nextItems = table.clone(items())
					const page = catalogState.mockItems(math.max(controls.PageSize, 0))
					table.move(page, 1, #page, #nextItems + 1, nextItems)
					items(nextItems)
					loadedPages += 1
					isLoading = false
				end)
			end,
			{
				tag("flex-1"),

				v.create "Frame" {
					tag("flex flex-row flex-wrap gap-3"),
					Name = "Items",

					v.values(items, function(item: catalogState.Item, index: () -> number)
						return ItemButton {
							item = item,
							{
								LayoutOrder = index,
							},
						}
					end),
				},
			},
		}
	end,
}
