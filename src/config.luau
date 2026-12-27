export type GroupCosmetic = {
	groupId: number?,
	modelId: number,
}
export type Item = {
	itemId: number,
	itemType: "Asset" | "Bundle",
}

export type Config = {
	--[[
	Saves player avatars with DataStores.
	]]
	persistenceEnabled: boolean,
	disableTopbarButton: boolean,
	promotedItems: { Item }?,
	groupCosmetic: GroupCosmetic,
	homeSectionOrdering: { string }?,
	themeTokens: { [string]: any },
}

const config: Config = {
	persistenceEnabled = true,
	disableTopbarButton = false,
	promotedItems = {},
	groupCosmetic = {
		groupId = if game.CreatorType == Enum.CreatorType.Group then game.CreatorId else nil,
		modelId = 131198996948875,
	},
	homeSectionOrdering = nil,
	themeTokens = {},
}

return config
