local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local v = require("@packages/vide")
local uploadAvatar = require("@src/avatar/uploadAvatar")
local cloud = require("@src/cloud")
local constants = require("@src/constants")
local permissions = require("@src/permissions")
local HumanoidDescriber = require("@src/utils/HumanoidDescriber")
local deepEquals = require("@src/utils/deepEquals")
local getBundleAssets = require("@src/utils/getBundleAssets")
local getOutfitDescription = require("@src/utils/getOutfitDescription")
local getProductInfo = require("@src/utils/getProductInfo")
local getSavedAvatarDescription = require("@src/utils/getSavedAvatarDescription")
local getWornCosmetics = require("@src/utils/getWornCosmetics")
local inverseLerp = require("@src/utils/inverseLerp")
local playerIsInGroup = require("@src/utils/playerIsInGroup")
local playerOwnsItem = require("@src/utils/playerOwnsItem")
local promptPurchase = require("@src/utils/promptPurchase")
local promptSaveAvatar = require("@src/utils/promptSaveAvatar")
local avalogState = require("./avalogState")
local catalogState = require("./catalogState")
local groupState = require("./groupState")
local inspectState = require("./inspectState")
local itemInfoState = require("./itemInfoState")
local itemOriginState = require("./itemOriginState")
local promptsState = require("./promptsState")

type Item = catalogState.Item
type Data = HumanoidDescriber.Data
type BundleAsset = HumanoidDescriber.BundleAsset
type KnownBundle = {
	item: Item,
	assets: { BundleAsset },
}

-- Worn cosmetics the server left off the character because the player can't use them yet
type LockedCosmetics = {
	cosmeticIds: { string },
	-- Catalog assets of locked linked cosmetics, which the server leaves off too
	linkedAssets: { BundleAsset },
}

type ReelEntry = {
	item: Item,
	-- Set when the entry stands for a whole bundle
	bundle: KnownBundle?,
}

-- A Customize slider's progress, 0 to 1
export type Control = {
	get: () -> number,
	set: (progress: number) -> (),
}

-- Does the edits. Its data is always the same as `avatar`'s. It has no description, since only the stage applies one.
const describer = HumanoidDescriber.new()

-- Everything describing the preview avatar. Loaded from the player's character each time the menu opens, and nil
-- until then. Stories and edit mode start from a blank avatar instead.
const avatar = v.source(if RunService:IsRunning() then nil else describer:getData()) :: v.Source<Data?>
-- Calling an optional source with no arguments is ambiguous to the type checker
const readAvatar = avatar :: () -> Data?
-- Index into `items` of the reel item being highlighted for removal
const selected = v.source(nil :: number?) :: v.Source<number?>

-- Undo and redo stacks, most recent last. They only change along with `avatar`, so reading `avatar` tracks them.
const history: { Data } = {}
const future: { Data } = {}
-- The last edit that can absorb the next one, so dragging a slider is one undo step
local lastMerge: { key: string, time: number }? = nil

-- Bundles worn from the catalog. The reel shows each as one item while all of its assets are worn.
const knownBundles: { [number]: KnownBundle } = {}
const equipOrders: { [number | string]: number } = {}
const cosmeticItemsByModel: { [Item]: Item } = {}
local equipCount = 0
-- Items being toggled, which ignore further presses until their info arrives
const pendingToggles: { [Item]: true } = {}
-- The avatar as loaded from the character, so closing the menu without changes doesn't upload it
local loadedAvatar: Data? = nil
-- Set while the saved avatar is being fetched, so repeated presses don't queue more requests
local isResetting = false
local hasJoinedGroup = false
-- Worn cosmetics the player can't use yet, which the server leaves off their character. Rechecked in the background
-- whenever the avatar changes.
local lockedCosmeticItems: { Item } = {}
local lockCheckCount = 0
-- Set when the menu closes with a locked cosmetic worn, and shown in the item panel once the menu reopens and loads
local lockedCosmeticToShow: Item? = nil

-- HSV of the last skin color set from a slider. Converting a color back to HSV loses the hue of grays and the
-- saturation of black, so the sliders read these back while the avatar still has that color.
local lastSkinColor: Color3? = nil
local lastSkinHsv = { 0, 0, 1 }

const function show(data: Data)
	describer:updateData(function()
		return data
	end)
	selected(nil)
	avatar(describer:getData())
end

--[[
Applies `edit` to the describer as one undo step. Edits with the same `mergeKey` less than
`constants.avatar.historyMergeSeconds` apart share a step. Doesn't yield, so edits can't interleave.
]]
const function commit(edit: () -> (), mergeKey: string?)
	const previous = readAvatar()
	if previous == nil then
		return
	end

	edit()
	const data = describer:getData()
	if deepEquals(data, previous) then
		return
	end

	const now = os.clock()
	const merges = mergeKey ~= nil
		and lastMerge ~= nil
		and lastMerge.key == mergeKey
		and now - lastMerge.time < constants.avatar.historyMergeSeconds
	lastMerge = if mergeKey ~= nil
		then {
			key = mergeKey,
			time = now,
		}
		else nil

	if not merges then
		table.insert(history, previous)
		if #history > constants.avatar.historyLimit then
			table.remove(history, 1)
		end
	end
	table.clear(future)

	selected(nil)
	avatar(data)
end

const function getCharacterHumanoid(): Humanoid?
	const player = Players.LocalPlayer
	if player == nil then
		return nil
	end

	const character = player.Character or player.CharacterAdded:Wait()
	const humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid == nil or not humanoid:IsA("Humanoid") then
		return nil
	end
	return humanoid
end

--[[
Reads the locked cosmetics the server listed on the Humanoid. Linked ones yield to look up their catalog asset's type,
and are skipped if that fails.
]]
const function readLockedCosmetics(humanoid: Humanoid): LockedCosmetics
	const locked: LockedCosmetics = {
		cosmeticIds = {},
		linkedAssets = {},
	}
	const encoded = humanoid:GetAttribute(constants.cosmetics.lockedAttribute)
	if type(encoded) ~= "string" then
		return locked
	end

	const success, decoded = pcall(function()
		return HttpService:JSONDecode(encoded)
	end)
	if not success or type(decoded) ~= "table" then
		return locked
	end

	for _, cosmeticId in decoded do
		const cosmetic = if type(cosmeticId) == "string" then cloud.getCosmetic(cosmeticId) else nil
		if cosmetic == nil then
			continue
		end

		const linkedAssetId = cloud.linkedAssetId(cosmetic)
		if linkedAssetId == nil then
			table.insert(locked.cosmeticIds, cosmetic.id)
			continue
		end

		const info = getProductInfo(linkedAssetId, Enum.InfoType.Asset)
		const assetType = if info ~= nil then Enum.AvatarAssetType:FromValue(info.AssetTypeId) else nil
		if assetType ~= nil then
			table.insert(locked.linkedAssets, {
				id = linkedAssetId,
				assetType = assetType,
			})
		end
	end
	return locked
end

const function readProfileBackground(): number?
	const player = Players.LocalPlayer
	const background = if player ~= nil then player:GetAttribute(constants.backgrounds.profileAttribute) else nil
	return if type(background) == "number" then background else nil
end

--[[
The background of the avatar the server applied, or the player's Roblox profile background when that avatar has none
saved
]]
const function readAppliedBackground(humanoid: Humanoid): number?
	const background = humanoid:GetAttribute(constants.backgrounds.attribute)
	return if type(background) == "number" then background else readProfileBackground()
end

const function setBackground(background: number?)
	describer:updateData(function(data)
		data.background = background
		return data
	end)
end

const function load(humanoid: Humanoid, lockedCosmetics: LockedCosmetics)
	table.clear(history)
	table.clear(future)
	table.clear(equipOrders)
	lastMerge = nil
	hasJoinedGroup = false

	describer:readFromDescription(humanoid:GetAppliedDescription())
	setBackground(readAppliedBackground(humanoid))
	for _, cosmeticId in lockedCosmetics.cosmeticIds do
		describer:setCosmeticEquipped(cosmeticId, true)
	end
	if #lockedCosmetics.linkedAssets > 0 then
		describer:setBundleEquipped(lockedCosmetics.linkedAssets, true)
	end
	loadedAvatar = describer:getData()
	selected(nil)
	avatar(describer:getData())

	-- After the avatar loads, since the item panel closes itself while its item isn't worn
	const item = lockedCosmeticToShow
	lockedCosmeticToShow = nil
	const isWorn = item ~= nil
		and if item.cosmeticId ~= nil
			then describer:isCosmeticEquipped(item.cosmeticId)
			else table.find(describer:getWornAssets(), item.id) ~= nil
	if item ~= nil and isWorn then
		-- Deferred because opening the menu closes the item panel, and when nothing above yielded this runs before that
		task.defer(function()
			if avalogState.open() then
				avalogState.setSearchPanelOpen(false)
				inspectState.inspect(item)
			end
		end)
	end
end

const function markEquipped(id: number | string)
	equipCount += 1
	equipOrders[id] = equipCount
end

--[[
A catalog-less cosmetic as an item, reactively. Its name comes from its model's asset info, looked up in the background.
]]
const function getCosmeticItem(cosmeticId: string): Item?
	const cosmetic = cloud.getCosmetic(cosmeticId)
	if cosmetic == nil or cloud.linkedAssetId(cosmetic) ~= nil then
		return nil
	end

	const model = itemInfoState.item(cloud.modelAssetId(cosmetic))
	local item = cosmeticItemsByModel[model]
	if item == nil then
		item = catalogState.cosmeticItem(cosmeticId, model)
		cosmeticItemsByModel[model] = item
	end
	return item
end

--[[
Whether the local player can wear a cosmetic on their character, decided the same way as the server. True in stories
and edit mode. Yields.
]]
const function canUseCosmetic(cosmetic: cloud.Cosmetic): boolean
	const player = Players.LocalPlayer
	if player == nil then
		return true
	end

	const groupId = cloud.groupId(cosmetic)
	if groupId ~= nil and playerIsInGroup(player, groupId) then
		return true
	end
	const linkedAssetId = cloud.linkedAssetId(cosmetic)
	if linkedAssetId ~= nil then
		return playerOwnsItem(player, linkedAssetId)
	end
	return groupId == nil
end

--[[
The item a cosmetic's panel shows. Linked cosmetics are their catalog asset, which yields to load its info. Nil if that
fails.
]]
const function itemForCosmetic(cosmetic: cloud.Cosmetic): Item?
	const linkedAssetId = cloud.linkedAssetId(cosmetic)
	if linkedAssetId == nil then
		return getCosmeticItem(cosmetic.id)
	end

	const info = getProductInfo(linkedAssetId, Enum.InfoType.Asset)
	return if info ~= nil then catalogState.itemFromProductInfo(linkedAssetId, info) else nil
end

const function takeOff(entry: ReelEntry)
	const cosmeticId = entry.item.cosmeticId
	if cosmeticId ~= nil then
		describer:setCosmeticEquipped(cosmeticId, false)
	elseif entry.bundle ~= nil then
		describer:setBundleEquipped(entry.bundle.assets, false)
	else
		describer:removeAsset(entry.item.id)
	end
end

const function scaleControl(key: string): Control
	const limits = (constants.avatar.scaleLimits :: any)[key]
	return {
		get = function()
			const data = readAvatar()
			if data == nil then
				return 0
			end
			return math.clamp(inverseLerp(limits.min, limits.max, (data.scale :: any)[key]), 0, 1)
		end,
		set = function(progress)
			commit(function()
				describer:setScale(key, math.lerp(limits.min, limits.max, progress))
			end, `scale.{key}`)
		end,
	}
end

const function skinHsv(): { number }
	const data = readAvatar()
	if data == nil or data.bodyPartColors.head == lastSkinColor then
		return table.clone(lastSkinHsv)
	end
	return { data.bodyPartColors.head:ToHSV() }
end

const function skinControl(component: number): Control
	return {
		get = function()
			return skinHsv()[component]
		end,
		set = function(progress)
			const hsv = skinHsv()
			hsv[component] = progress
			const color = Color3.fromHSV(hsv[1], hsv[2], hsv[3])
			lastSkinHsv = hsv
			lastSkinColor = color
			commit(function()
				describer:setBodyPartColors(color)
			end, "skinColor")
		end,
	}
end

local reelEntries: () -> { ReelEntry }
local wornAssetIds: () -> { [number]: true }

const destroyRoot = v.root(function()
	-- Shared by every isWearing call, so a catalog page doesn't rebuild the worn list once per item
	wornAssetIds = v.derive(function(): { [number]: true }
		const ids: { [number]: true } = {}
		if readAvatar() ~= nil then
			for _, assetId in describer:getWornAssets() do
				ids[assetId] = true
			end
		end
		return ids
	end)

	reelEntries = v.derive(function(): { ReelEntry }
		if readAvatar() == nil then
			return {}
		end

		const bundleOfAsset: { [number]: KnownBundle } = {}
		for _, bundle in knownBundles do
			if describer:isBundleEquipped(bundle.assets) then
				for _, asset in bundle.assets do
					bundleOfAsset[asset.id] = bundleOfAsset[asset.id] or bundle
				end
			end
		end

		const entries: { ReelEntry } = {}
		const entryOfBundle: { [KnownBundle]: ReelEntry } = {}
		const equipOrderOf: { [ReelEntry]: number } = {}
		const positionOf: { [ReelEntry]: number } = {}
		for _, assetId in describer:getWornAssets() do
			const bundle = bundleOfAsset[assetId]
			local entry: ReelEntry
			if bundle ~= nil then
				entry = entryOfBundle[bundle]
				if entry == nil then
					entry = {
						item = bundle.item,
						bundle = bundle,
					} :: ReelEntry
					entryOfBundle[bundle] = entry
				end
			else
				entry = {
					item = itemInfoState.item(assetId),
				} :: ReelEntry
			end

			if positionOf[entry] == nil then
				table.insert(entries, entry)
				positionOf[entry] = #entries
			end
			-- A bundle counts as put on when its newest asset was
			equipOrderOf[entry] = math.max(equipOrderOf[entry] or 0, equipOrders[assetId] or 0)
		end

		for _, cosmeticId in (readAvatar() :: Data).cosmetics or {} do
			const item = getCosmeticItem(cosmeticId)
			if item ~= nil then
				const entry = {
					item = item,
				} :: ReelEntry
				table.insert(entries, entry)
				positionOf[entry] = #entries
				equipOrderOf[entry] = equipOrders[cosmeticId] or 0
			end
		end

		const isCosmetic: { [ReelEntry]: boolean } = {}
		for _, entry in entries do
			isCosmetic[entry] = entry.item.cosmeticId ~= nil
				or (entry.bundle == nil and cloud.getLinkedCosmetic(entry.item.id) ~= nil)
		end

		-- Cosmetics first, then newest first. Ties (everything worn before the menu opened) keep getWornAssets' order.
		table.sort(entries, function(first: ReelEntry, second: ReelEntry)
			if isCosmetic[first] ~= isCosmetic[second] then
				return isCosmetic[first]
			end
			if equipOrderOf[first] ~= equipOrderOf[second] then
				return equipOrderOf[first] > equipOrderOf[second]
			end
			return positionOf[first] < positionOf[second]
		end)
		return entries
	end)

	-- Bumped on every open, so a slow load from an earlier open doesn't replace a newer one
	local loadGeneration = 0
	v.effect(function()
		if not avalogState.open() or not RunService:IsRunning() then
			return
		end

		loadGeneration += 1
		const thisGeneration = loadGeneration
		-- Cleared first so edits can't be made to the old avatar and then lost when the load lands
		avatar(nil)

		task.spawn(function()
			const humanoid = getCharacterHumanoid()
			if humanoid == nil then
				return
			end
			const lockedCosmetics = readLockedCosmetics(humanoid)
			if thisGeneration == loadGeneration then
				load(humanoid, lockedCosmetics)
			end
		end)
	end)

	v.effect(function()
		const data = readAvatar()
		lockCheckCount += 1
		const thisCheck = lockCheckCount
		if data == nil then
			lockedCosmeticItems = {}
			return
		end

		const wornCosmetics = getWornCosmetics(data)
		task.spawn(function()
			const items: { Item } = {}
			for _, cosmetic in wornCosmetics do
				if canUseCosmetic(cosmetic) then
					continue
				end
				const item = itemForCosmetic(cosmetic)
				if item ~= nil then
					table.insert(items, item)
				end
			end
			if thisCheck == lockCheckCount then
				lockedCosmeticItems = items
			end
		end)
	end)

	local wasOpen = false
	v.effect(function()
		const isOpen = avalogState.open()
		if wasOpen and not isOpen and RunService:IsRunning() and not v.untrack(avalogState.isLocked) then
			const data = v.untrack(readAvatar)
			if data ~= nil and (loadedAvatar == nil or hasJoinedGroup or not deepEquals(data, loadedAvatar)) then
				uploadAvatar(data)
				hasJoinedGroup = false
			end
			lockedCosmeticToShow = lockedCosmeticItems[1]
		end
		wasOpen = isOpen
	end)
end)

-- Counts purchases, so a prompt that's been superseded doesn't lead to another prompt when it closes
local purchaseCount = 0

--[[
Prompts the purchase of the items the player doesn't own, then calls `onEverythingOwned` if they own every item on
sale afterwards. Yields in a new thread. Does nothing in stories and edit mode, where there's no player.
]]
const function purchase(items: { Item }, onEverythingOwned: (() -> ())?)
	const player = Players.LocalPlayer
	if not RunService:IsRunning() or player == nil then
		return
	end

	purchaseCount += 1
	const thisPurchase = purchaseCount
	const purchasableItems: { promptPurchase.PurchasableItem } = {}
	for _, item in items do
		table.insert(purchasableItems, {
			id = item.id,
			isBundle = item.isBundle,
			price = item.price,
			origin = itemOriginState.get(item),
		})
	end
	task.spawn(function()
		const isEverythingOwned = promptPurchase(player, purchasableItems, catalogState.markInventoryStale)
		if isEverythingOwned and thisPurchase == purchaseCount and onEverythingOwned ~= nil then
			onEverythingOwned()
		end
	end)
end

const avatarState = {
	avatar = readAvatar,
	selected = selected,
	-- Customize sliders, by the slider ids in CustomizePage
	controls = {
		bodyType = scaleControl("bodyType"),
		proportion = scaleControl("proportion"),
		height = scaleControl("height"),
		width = scaleControl("width"),
		depth = scaleControl("depth"),
		head = scaleControl("head"),
		hue = skinControl(1),
		saturation = skinControl(2),
		brightness = skinControl(3),
	} :: { [string]: Control },
}

--[[
The avatar the preview stage shows, reactively. Nil while Avalog avatars are withheld, so the stage shows the character
as it is.
]]
function avatarState.previewAvatar(): Data?
	if not permissions.canApplyAvatars(permissions.get()) then
		return nil
	end
	return readAvatar()
end

--[[
Everything worn, as reel items. Assets worn before the menu opened get their info looked up.
]]
function avatarState.items(): { Item }
	const items = {}
	for _, entry in reelEntries() do
		table.insert(items, entry.item)
	end
	return items
end

function avatarState.isWearing(item: Item): boolean
	if item.isOutfit then
		return false
	end
	const cosmeticId = item.cosmeticId
	if cosmeticId ~= nil then
		const data = readAvatar()
		return data ~= nil and table.find(data.cosmetics or {}, cosmeticId) ~= nil
	end
	if item.isBundle then
		readAvatar()
		const bundle = knownBundles[item.id]
		return bundle ~= nil and describer:isBundleEquipped(bundle.assets)
	end
	return wornAssetIds()[item.id] == true
end

const function wearOutfit(item: Item)
	pendingToggles[item] = true
	task.spawn(function()
		const description = getOutfitDescription(item.id)
		if description ~= nil then
			const background = describer:getData().background
			commit(function()
				describer:readFromDescription(description)
				setBackground(background)
			end)
		end
		pendingToggles[item] = nil
	end)
end

--[[
Wears or removes a catalog item. Yields in a new thread to look up the item's assets. An outfit replaces the whole
avatar but the background, and is never worn, so pressing it again puts it back on.
]]
function avatarState.toggle(item: Item)
	if readAvatar() == nil or pendingToggles[item] then
		return
	end
	if item.isOutfit then
		wearOutfit(item)
		return
	end

	const equip = not avatarState.isWearing(item)
	const cosmeticId = item.cosmeticId
	if cosmeticId ~= nil then
		if equip and constants.cosmetics.isLoadingDisabled then
			promptsState.push({
				title = "Cosmetics unavailable in Studio",
				body = "Cosmetics can't be loaded in Studio. Try them on in a live game.",
				actions = {
					{
						text = "Got it",
					},
				},
			})
			return
		end
		if equip then
			markEquipped(cosmeticId)
		end
		commit(function()
			describer:setCosmeticEquipped(cosmeticId, equip)
		end)
		return
	end

	pendingToggles[item] = true

	task.spawn(function()
		if item.isBundle then
			const assets = getBundleAssets(item.id)
			if assets ~= nil then
				knownBundles[item.id] = {
					item = item,
					assets = assets,
				}
				if equip then
					for _, asset in assets do
						markEquipped(asset.id)
					end
				end
				commit(function()
					describer:setBundleEquipped(assets, equip)
				end)
			end
		else
			const assetType = itemInfoState.resolveAssetType(item)
			if assetType ~= nil then
				itemInfoState.remember(item)
				if equip then
					markEquipped(item.id)
				end
				commit(function()
					describer:setAssetEquipped(item.id, assetType, equip)
				end)
			end
		end

		pendingToggles[item] = nil
	end)
end

function avatarState.remove(index: number)
	const entry = reelEntries()[index]
	if entry ~= nil then
		commit(function()
			takeOff(entry)
		end)
	end
end

--[[
Takes off everything in the reel, as one undo step
]]
function avatarState.clear()
	const entries = reelEntries()
	commit(function()
		for _, entry in entries do
			takeOff(entry)
		end
	end)
end

--[[
First press highlights a reel item, second press removes it
]]
function avatarState.pressReelItem(index: number)
	if (selected :: () -> number?)() == index then
		avatarState.remove(index)
	else
		selected(index)
	end
end

--[[
Replaces the avatar with the one the player has saved on Roblox, and their profile background, as one undo step. Yields in a new thread to fetch it.
Does nothing in stories and edit mode, where there's no player.
]]
function avatarState.reset()
	const player = Players.LocalPlayer
	if isResetting or player == nil or readAvatar() == nil then
		return
	end

	isResetting = true
	task.spawn(function()
		const description = getSavedAvatarDescription(player.UserId)
		if description ~= nil then
			commit(function()
				describer:readFromDescription(description)
				setBackground(readProfileBackground())
			end)
		end
		isResetting = false
	end)
end

function avatarState.canUndo(): boolean
	readAvatar()
	return #history > 0
end

function avatarState.undo()
	const previous = table.remove(history)
	const current = readAvatar()
	if previous ~= nil and current ~= nil then
		table.insert(future, current)
		lastMerge = nil
		show(previous)
	end
end

function avatarState.canRedo(): boolean
	readAvatar()
	return #future > 0
end

function avatarState.redo()
	const nextAvatar = table.remove(future)
	const current = readAvatar()
	if nextAvatar ~= nil and current ~= nil then
		table.insert(history, current)
		lastMerge = nil
		show(nextAvatar)
	end
end

function avatarState.purchase()
	const data = readAvatar()
	if data == nil then
		return
	end
	purchase(avatarState.items(), function()
		promptSaveAvatar(data)
	end)
end

function avatarState.purchaseItem(item: Item)
	purchase({ item })
end

const function findGroupId(item: Item): number?
	const cosmetic = if item.cosmeticId ~= nil then cloud.getCosmetic(item.cosmeticId) else nil
	return if cosmetic ~= nil then cloud.groupId(cosmetic) else nil
end

--[[
Whether a catalog-less cosmetic needs its group joined before the server applies it, reactively. Treated as locked
until membership is known.
]]
function avatarState.isCosmeticLocked(item: Item): boolean
	const groupId = findGroupId(item)
	return groupId ~= nil and groupState.isMember(groupId) ~= true
end

--[[
Prompts the player to join a catalog-less cosmetic's group. Yields in a new thread.
]]
function avatarState.joinGroup(item: Item)
	const groupId = findGroupId(item)
	if groupId == nil then
		return
	end

	task.spawn(function()
		if groupState.join(groupId) then
			hasJoinedGroup = true
		end
	end)
end

function avatarState.destroy(_self: typeof(avatarState))
	destroyRoot()
end

return avatarState
