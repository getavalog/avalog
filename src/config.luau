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
	themeTokens = {
		["color-primary"] = Color3.fromHex("A9C0FF"),
		["color-primary-dark"] = Color3.fromHex("8FABFA"),
		["color-secondary-light"] = Color3.fromHex("E8EAEF"),
		["color-secondary"] = Color3.fromHex("DDE0E7"),
		["color-secondary-dark"] = Color3.fromHex("C9CDD6"),
		["color-background"] = Color3.fromHex("FFFFFF"),
		["color-background-light"] = Color3.fromHex("F3F4F6"),
		["color-gray-100"] = Color3.fromHex("16181D"),
		["color-gray-200"] = Color3.fromHex("272A34"),
		["color-gray-300"] = Color3.fromHex("3B4150"),
		["color-gray-400"] = Color3.fromHex("5B6475"),
		["color-gray-500"] = Color3.fromHex("737C8C"),
		["color-gray-800"] = Color3.fromHex("D5D9E1"),
		["color-gray-950"] = Color3.fromHex("FAFAFB"),
	},
}

return config
