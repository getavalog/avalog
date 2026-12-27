local v = require("@packages/vide")
local constants = require("@src/constants")
local tag = require("@src/styling/tag")
local Tabs = require("./Tabs")

export type Subcategory = Tabs.Tab

export type Category = constants.Category

export type Props = {
	categories: () -> { Category },
	active: () -> string,
	activeSubcategory: () -> string?,
	onSelect: ((id: string) -> ())?,
	-- nil when All is pressed, to show the whole category
	onSelectSubcategory: ((id: string?) -> ())?,
	[number]: any?,
}

-- Stands for a nil subcategory. Not a valid subcategory id, so it can't clash with one.
const ALL_TAB: Subcategory = {
	id = "",
	label = "All",
}

--[[
Category tabs, with a darker row of subcategory tabs under them when the active category has any. The row
starts with an All tab, active while no subcategory is.
Takes its width from its flex parent.
]]
const function CategoryTabs(props: Props)
	const subcategories = v.derive(function(): { Subcategory }?
		const active = props.active()
		for _, category in props.categories() do
			if category.id == active then
				return category.subcategories
			end
		end
		return nil
	end)

	return v.create "Frame" {
		tag("flex flex-col items-stretch justify-stretch"),
		Name = "CategoryTabs",

		Tabs {
			tag("rounded-md"),
			tabs = props.categories :: any, -- Categories are tabs with extra fields
			active = props.active,
			onSelect = props.onSelect,
			{
				Name = "Categories",
				LayoutOrder = 1,
			},
		},

		v.show(function()
			const list = subcategories()
			return list ~= nil and #list > 0
		end, function()
			return Tabs {
				tag("bg-secondary-dark rounded-md"),
				tabs = function()
					const tabs = { ALL_TAB }
					const list = subcategories() or {}
					table.move(list, 1, #list, 2, tabs)
					return tabs
				end,
				active = function()
					return props.activeSubcategory() or ALL_TAB.id
				end,
				onSelect = function(id)
					if props.onSelectSubcategory then
						props.onSelectSubcategory(if id == ALL_TAB.id then nil else id)
					end
				end,
				{
					Name = "Subcategories",
					LayoutOrder = 2,
				},
			}
		end),

		table.unpack(props),
	}
end

return CategoryTabs
