local cloud = require("@src/cloud")
local config = require("@src/config")
local constants = require("@src/constants")
local catalogState = require("@src/state/catalogState")
local orderHomeSections = require("@src/utils/orderHomeSections")
local ItemSections = require("./ItemSections")

type Item = catalogState.Item

export type Props = {
	sections: () -> { [string]: { Item } },
	onPress: ((item: Item) -> ())?,
	onDetails: ((item: Item) -> ())?,
	isEquipped: ((item: Item) -> boolean)?,
	[number]: any?,
}

const function getHomeSectionOrdering(): { string }?
	if config.homeSectionOrdering ~= nil then
		return config.homeSectionOrdering
	end
	const appConfig = cloud.getAppConfig()
	return if appConfig ~= nil then appConfig.homeSectionOrdering else nil
end

const function HomePage(props: Props)
	return ItemSections {
		sections = function(): { ItemSections.ItemSection }
			const itemsBySectionId = props.sections()
			const sections: { ItemSections.ItemSection } = {}
			for _, section in orderHomeSections(constants.homeSections, getHomeSectionOrdering()) do
				table.insert(sections, {
					id = section.id,
					title = section.title,
					items = itemsBySectionId[section.id] or {},
					maxRows = section.maxRows,
					isHiddenWhenEmpty = section.isHiddenWhenEmpty,
				})
			end
			return sections
		end,
		onPress = props.onPress,
		onDetails = props.onDetails,
		isEquipped = props.isEquipped,
		{
			Name = "HomePage",
		},

		table.unpack(props),
	}
end

return HomePage
