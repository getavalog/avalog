local RunService = game:GetService("RunService")

const DEVELOPMENT_PLACE_ID = 94182880077838
const IS_DEVELOPMENT_SESSION = RunService:IsStudio() and game.PlaceId == DEVELOPMENT_PLACE_ID

export type Category = {
	id: string,
	label: string,
	subcategories: { { id: string, label: string } }?,
}

export type HomeSectionSearchParameters = {
	categoryFilter: Enum.CatalogCategoryFilter?,
	sortType: Enum.CatalogSortType?,
	sortAggregation: Enum.CatalogSortAggregation?,
	minPrice: number?,
	limit: number?,
}

export type CatalogSort = {
	id: string,
	label: string,
	sortType: Enum.CatalogSortType,
}

export type CatalogFilter = "limited" | "offsale" | "byRoblox" | "cosmetics"

export type SearchParameters = {
	sort: ("relevance" | "favorites" | "bestselling" | "lowPrice" | "highPrice")?,
	filters: { CatalogFilter }?,
}

export type HomeSection = {
	id: string,
	title: string,
	searchParameters: HomeSectionSearchParameters?,
	maxRows: number?,
	withFeaturedItems: boolean?,
	isHiddenWhenEmpty: boolean?,
}

const CONSTANTS = {
	name = "Avalog",
	currentVersion = "2.0.2",
	devforumUrl = "https://devforum.roblox.com/t/3513102",
	permissionsGuideUrl = "https://devforum.roblox.com/t/3513102/94",
	catalog = {
		pageSize = 30,
		maxPagesPerLoad = 5,
		sorts = {
			{
				id = "relevance",
				label = "Relevance",
				sortType = Enum.CatalogSortType.Relevance,
			},
			{
				id = "favorites",
				label = "Favorites",
				sortType = Enum.CatalogSortType.MostFavorited,
			},
			{
				id = "bestselling",
				label = "Bestselling",
				sortType = Enum.CatalogSortType.Bestselling,
			},
			{
				id = "lowPrice",
				label = "Low price",
				sortType = Enum.CatalogSortType.PriceLowToHigh,
			},
			{
				id = "highPrice",
				label = "High price",
				sortType = Enum.CatalogSortType.PriceHighToLow,
			},
		} :: { CatalogSort },
		filters = {
			{
				id = "offsale" :: CatalogFilter,
				label = "Include offsale",
			},
			{
				id = "limited" :: CatalogFilter,
				label = "Only limiteds",
			},
			{
				id = "byRoblox" :: CatalogFilter,
				label = "Only Roblox",
			},
			{
				id = "cosmetics" :: CatalogFilter,
				label = "Only cosmetics",
			},
		},
	},
	avatar = {
		accessoryAdjustmentLimits = {
			position = {
				min = -0.25,
				max = 0.25,
			},
			rotation = {
				min = -30,
				max = 30,
			},
			scale = {
				min = 0.8,
				max = 1.2,
			},
		},
		historyLimit = 50,
		historyMergeSeconds = 1,
		maxHeadShapeLength = 64,
		scaleLimits = {
			bodyType = {
				min = 0,
				max = 1,
			},
			proportion = {
				min = 0,
				max = 1,
			},
			height = {
				min = 0.9,
				max = 1.05,
			},
			width = {
				min = 0.7,
				max = 1,
			},
			depth = {
				min = 0.85,
				max = 1,
			},
			head = {
				min = 0.95,
				max = 1,
			},
		},
	},
	cloud = {
		baseUrl = if IS_DEVELOPMENT_SESSION then "http://localhost:5173" else "https://getavalog.com",
		isDevelopmentSession = IS_DEVELOPMENT_SESSION,
		isSaleOwnershipSpoofed = RunService:IsStudio() and true,
		maxSearchQueryLength = 100,
	},
	cosmetics = {
		isLoadingDisabled = RunService:IsStudio() and not IS_DEVELOPMENT_SESSION,
		maxWorn = 16,
		modelFolderName = "AvalogCosmetics",
		idAttribute = "AvalogCosmeticId",
		lockedAttribute = "AvalogLockedCosmetics",
		loadAttempts = 3,
		loadRetryDelaySeconds = 2,
		requestRetrySeconds = 30,
		maxRequestsPerWindow = 20,
		requestWindowSeconds = 10,
	},
	backgrounds = {
		folderName = "AvalogBackgrounds",
		attribute = "AvalogBackground",
		profileAttribute = "AvalogProfileBackground",
		fallbackImageId = 6444884337,
		loadAttempts = 3,
		loadRetryDelaySeconds = 2,
		requestRetrySeconds = 30,
		maxRequestsPerWindow = 20,
		requestWindowSeconds = 10,
	},
	permissions = {
		assetRetryDelaySeconds = 2,
		maxAssetRetryDelaySeconds = 60,
		probeCosmeticId = "avalogSparkles",
	},
	avatarStage = {
		position = Vector3.new(10_000, 10_000, 10_000),
		fieldOfView = 30,
		avatarFillRatio = 0.8,
		rotationDegreesPerPixel = 1,
		scaleMargin = 1.05,
		lightOffset = Vector3.new(5, 4, -5.5),
		maxLightDistance = 30,
		referenceAvatarHeight = 5,
		maxScale = 50,
	},
	categories = {
		{
			id = "home",
			label = "Home",
		},
		{
			id = "customize",
			label = "Customize",
		},
		{
			id = "inventory",
			label = "Inventory",
			subcategories = {
				{
					id = "inventoryOutfits",
					label = "Outfits",
				},
				{
					id = "inventoryBody",
					label = "Body",
				},
				{
					id = "inventoryClothing",
					label = "Clothing",
				},
				{
					id = "inventoryAccessories",
					label = "Accessories",
				},
				{
					id = "inventoryAnimations",
					label = "Animations",
				},
				{
					id = "inventoryMakeup",
					label = "Makeup",
				},
			},
		},
		{
			id = "body",
			label = "Body",
			subcategories = {
				{
					id = "bodies",
					label = "Bodies",
				},
				{
					id = "heads",
					label = "Heads",
				},
				{
					id = "eyebrows",
					label = "Eyebrows",
				},
				{
					id = "eyelashes",
					label = "Eyelashes",
				},
			},
		},
		{
			id = "clothing",
			label = "Clothing",
			subcategories = {
				{
					id = "shirts",
					label = "Shirts",
				},
				{
					id = "tShirts",
					label = "T-Shirts",
				},
				{
					id = "sweaters",
					label = "Sweaters",
				},
				{
					id = "jackets",
					label = "Jackets",
				},
				{
					id = "pants",
					label = "Pants",
				},
				{
					id = "shorts",
					label = "Shorts",
				},
				{
					id = "dresses",
					label = "Dresses",
				},
				{
					id = "shoes",
					label = "Shoes",
				},
				{
					id = "classicShirts",
					label = "Classic Shirts",
				},
				{
					id = "classicTShirts",
					label = "Classic T-Shirts",
				},
				{
					id = "classicPants",
					label = "Classic Pants",
				},
			},
		},
		{
			id = "accessories",
			label = "Accessories",
			subcategories = {
				{
					id = "hats",
					label = "Hats",
				},
				{
					id = "hair",
					label = "Hair",
				},
				{
					id = "face",
					label = "Face",
				},
				{
					id = "neck",
					label = "Neck",
				},
				{
					id = "shoulder",
					label = "Shoulder",
				},
				{
					id = "front",
					label = "Front",
				},
				{
					id = "back",
					label = "Back",
				},
				{
					id = "waist",
					label = "Waist",
				},
			},
		},
		{
			id = "animations",
			label = "Animations",
			subcategories = {
				{
					id = "emotes",
					label = "Emotes",
				},
				{
					id = "animationPacks",
					label = "Packs",
				},
			},
		},
		{
			id = "makeup",
			label = "Makeup",
			subcategories = {
				{
					id = "faceMakeup",
					label = "Face",
				},
				{
					id = "lips",
					label = "Lips",
				},
				{
					id = "eyes",
					label = "Eyes",
				},
			},
		},
	} :: { Category },
	homeSections = {
		{
			id = "promoted",
			title = "By this developer",
			isHiddenWhenEmpty = true,
		},
		{
			id = "featured",
			title = "Featured",
			maxRows = 3,
			withFeaturedItems = true,
			searchParameters = {
				categoryFilter = Enum.CatalogCategoryFilter.Recommended,
			},
		},
		{
			id = "all",
			title = "All items",
			searchParameters = {
				categoryFilter = Enum.CatalogCategoryFilter.Recommended,
				limit = 120,
			},
		},
		{
			id = "cosmetics",
			title = "Cosmetics",
			maxRows = 2,
		},
	} :: { HomeSection },
}

return CONSTANTS
