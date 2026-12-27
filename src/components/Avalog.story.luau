const v = require("@packages/vide")
const Avalog = require("@src/components/Avalog")
const avalogState = require("@src/state/avalogState")
const catalogState = require("@src/state/catalogState")
const constants = require("@src/constants")
const avatarState = require("@src/state/avatarState")
const story = require("@src/story")

const CATEGORY_IDS = {}
for _, category in constants.categories do
	table.insert(CATEGORY_IDS, category.id)
end

return story {
	fill = true,
	controls = {
		Category = CATEGORY_IDS[1],
		Worn = 4, -- Up to the number of distinct mock items
	},
	options = {
		Category = CATEGORY_IDS,
	},
	render = function(controls)
		const previousCategory = avalogState.category()
		avalogState.setCategory(controls.Category)

		v.cleanup(function()
			avatarState.clear()
			avalogState.setCategory(previousCategory)
		end)

		return Avalog {
			isOpen = function()
				return true
			end,
		}
	end,
}
