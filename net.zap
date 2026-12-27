opt remote_scope = "AVALOG"
opt remote_folder = "AVALOG_NET"
opt casing = "camelCase"

type ItemOrigin = struct {
	category: string.utf8(..32),
	subcategory: string.utf8(..32),
	searchQuery: string.utf8(..100),
	isFeatured: boolean,
}

event promptPurchase = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: struct {
		items: struct {
			id: f64,
			isBundle: boolean,
			origin: ItemOrigin?,
		}[1..20],
	},
}

type Accessory = struct {
	AssetId: f64,
	AccessoryType: u16,
	IsLayered: boolean,
	Order: f64?,
	Puffiness: f64?,
	Position: Vector3?,
	Rotation: Vector3?,
	Scale: Vector3?,
}

type Makeup = struct {
	AssetId: f64,
	MakeupType: u16,
	Order: f64,
}

type EquippedEmote = struct {
	Name: string.utf8(..100),
	Slot: u8(1..8),
}

type AvatarData = struct {
	accessories: Accessory[..64],
	makeup: Makeup[..16],
	emotes: map { [string.utf8(..100)]: f64[..16] },
	equippedEmotes: EquippedEmote[..8],
	face: f64,
	scale: struct {
		bodyType: f64,
		proportion: f64,
		height: f64,
		width: f64,
		depth: f64,
		head: f64,
	},
	animations: struct {
		idle: f64,
		walk: f64,
		run: f64,
		jump: f64,
		fall: f64,
		climb: f64,
		swim: f64,
		mood: f64,
	},
	bodyParts: struct {
		head: f64,
		torso: f64,
		leftArm: f64,
		rightArm: f64,
		leftLeg: f64,
		rightLeg: f64,
	},
	bodyPartColors: struct {
		head: Color3,
		torso: Color3,
		leftArm: Color3,
		rightArm: Color3,
		leftLeg: Color3,
		rightLeg: Color3,
	},
	clothing: struct {
		shirt: f64,
		tShirt: f64,
		pants: f64,
	},
	cosmetics: string.utf8(..64)[..16],
	background: f64?,
	headShape: string.utf8(..64)?,
	staticFacialAnimation: boolean?,
}

event updateAvatar = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: AvatarData,
}

event requestCosmetic = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: string.utf8(..64),
}

event requestBackground = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: f64,
}

event setLocked = {
	from: Server,
	type: Reliable,
	call: SingleSync,
	data: boolean,
}

type ItemType = enum { Asset, Bundle }

event reportPurchases = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: struct {
		purchasedItems: struct {
			id: f64,
			itemType: ItemType,
		}[..20],
	},
}

type AppConfig = struct {
	latestVersion: string.utf8,
	latestFeatures: string.utf8[]?,
	featuredItems: struct {
		itemId: string.utf8,
		itemType: ItemType,
	}[],
	cosmeticItems: struct {
		id: string.utf8,
		itemId: string.utf8?,
		itemType: ItemType?,
		modelId: string.utf8?,
		groupId: string.utf8?,
	}[],
	shownCosmetics: string.utf8[],
	homeSectionOrdering: string.utf8[]?,
}

funct getAppConfig = {
	call: Async,
	rets: AppConfig?,
}

event appConfigUpdated = {
	from: Server,
	type: Reliable,
	call: SingleSync,
}

event recordMenuOpen = {
	from: Client,
	type: Reliable,
	call: SingleSync,
	data: boolean,
}

type Permissions = struct {
	thirdPartyAssets: boolean,
	canVerifyThirdPartyAssets: boolean,
	http: boolean,
	studioDataStores: boolean,
	unsandboxed: boolean,
}

funct getPermissions = {
	call: Async,
	rets: Permissions,
}

event permissionsUpdated = {
	from: Server,
	type: Reliable,
	call: SingleSync,
}
