const v = require("@packages/vide")
const Tabs = require("@src/components/Tabs")
const constants = require("@src/constants")
const story = require("@src/story")

const TAB_IDS = {}
const TABS: { Tabs.Tab } = {}
for _, category in constants.categories do
	table.insert(TAB_IDS, category.id)
	table.insert(TABS, {
		id = category.id,
		label = category.label,
	})
end

return story {
	fill = true,
	controls = {
		Active = TAB_IDS[1],
	},
	options = {
		Active = TAB_IDS,
	},
	render = function(controls)
		const active = v.source(controls.Active :: string)

		return Tabs {
			tabs = function()
				return TABS
			end,
			active = active,
			onSelect = function(id)
				active(id)
			end,
		}
	end,
}
