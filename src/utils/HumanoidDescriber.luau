--[[
	Wraps a HumanoidDescription in plain, serializable data that can be diffed, saved and sent over the network.
	Edit the data through the methods; each edit writes the description and notifies `onUpdated` listeners.
	Apply the description to a Humanoid yourself (for example with `Humanoid:ApplyDescriptionReset`).

	Accessories and equipped emotes keep Roblox's own shapes, since they're passed straight to
	`SetAccessories` and `SetEquippedEmotes`.

	Catalog-less cosmetics are kept as ids in `cosmetics`. Their models aren't part of the data, so pass them to
	`createDescription`, which adds them as AccessoryDescriptions with `Instance` set.

	`background` is the worn AvatarBackground asset. Descriptions don't carry one, so reading a description leaves it
	nil (unknown), while removing it sets 0.
]]

local constants = require("@src/constants")
local accessoryTypes = require("./accessoryTypes")
local deepCopy = require("./deepCopy")
local getProductInfo = require("./getProductInfo")

-- An entry from HumanoidDescription:GetAccessories
export type Accessory = {
	AssetId: number,
	AccessoryType: Enum.AccessoryType,
	IsLayered: boolean,
	Order: number?,
	Puffiness: number?,
	Position: Vector3?,
	Rotation: Vector3?,
	Scale: Vector3?,
}
export type EquippedEmote = { Name: string, Slot: number }
-- A MakeupDescription child of the HumanoidDescription. Higher orders are drawn over lower ones.
export type Makeup = {
	AssetId: number,
	MakeupType: Enum.MakeupType,
	Order: number,
}
export type BodyPartValues<T> = {
	head: T,
	torso: T,
	leftArm: T,
	rightArm: T,
	leftLeg: T,
	rightLeg: T,
}
export type Data = {
	accessories: { Accessory },
	-- Sorted by Order
	makeup: { Makeup },
	-- Emote name to asset ids. Includes emotes that aren't in a slot.
	emotes: { [string]: { number } },
	equippedEmotes: { EquippedEmote },
	face: number,
	scale: {
		bodyType: number,
		proportion: number,
		height: number,
		width: number,
		depth: number,
		head: number,
	},
	animations: {
		idle: number,
		walk: number,
		run: number,
		jump: number,
		fall: number,
		climb: number,
		swim: number,
		mood: number,
	},
	bodyParts: BodyPartValues<number>,
	bodyPartColors: BodyPartValues<Color3>,
	clothing: {
		shirt: number,
		tShirt: number,
		pants: number,
	},
	-- Catalog-less cosmetic ids; nil wears none
	cosmetics: { string }?,
	background: number?,
	headShape: string?,
	staticFacialAnimation: boolean?,
}
export type BundleAsset = {
	id: number,
	assetType: Enum.AvatarAssetType,
}

const MAX_EMOTE_SLOTS = 8

const MAKEUP_TYPES: { [Enum.AvatarAssetType]: Enum.MakeupType } = {
	[Enum.AvatarAssetType.FaceMakeup] = Enum.MakeupType.Face,
	[Enum.AvatarAssetType.LipMakeup] = Enum.MakeupType.Lip,
	[Enum.AvatarAssetType.EyeMakeup] = Enum.MakeupType.Eye,
}

--[[
	Accessory types with their own HumanoidDescription property (HatAccessory and so on). SetAccessories files
	entries without an Order under these properties. Every other type (layered clothing, eyebrows, eyelashes)
	is only kept with an Order and without `IsLayered = false`, as checked in Studio.
]]
const RIGID_ACCESSORY_TYPES: { [Enum.AccessoryType]: true } = {
	[Enum.AccessoryType.Hat] = true,
	[Enum.AccessoryType.Hair] = true,
	[Enum.AccessoryType.Face] = true,
	[Enum.AccessoryType.Neck] = true,
	[Enum.AccessoryType.Shoulder] = true,
	[Enum.AccessoryType.Front] = true,
	[Enum.AccessoryType.Back] = true,
	[Enum.AccessoryType.Waist] = true,
}

-- HumanoidDescription properties mirrored in Data. `group` is nil for top-level fields.
const PROPERTIES: { { group: string?, key: string, property: string } } = {
	{
		key = "face",
		property = "Face",
	},

	{
		group = "scale",
		key = "bodyType",
		property = "BodyTypeScale",
	},
	{
		group = "scale",
		key = "proportion",
		property = "ProportionScale",
	},
	{
		group = "scale",
		key = "height",
		property = "HeightScale",
	},
	{
		group = "scale",
		key = "width",
		property = "WidthScale",
	},
	{
		group = "scale",
		key = "depth",
		property = "DepthScale",
	},
	{
		group = "scale",
		key = "head",
		property = "HeadScale",
	},

	{
		group = "animations",
		key = "idle",
		property = "IdleAnimation",
	},
	{
		group = "animations",
		key = "walk",
		property = "WalkAnimation",
	},
	{
		group = "animations",
		key = "run",
		property = "RunAnimation",
	},
	{
		group = "animations",
		key = "jump",
		property = "JumpAnimation",
	},
	{
		group = "animations",
		key = "fall",
		property = "FallAnimation",
	},
	{
		group = "animations",
		key = "climb",
		property = "ClimbAnimation",
	},
	{
		group = "animations",
		key = "swim",
		property = "SwimAnimation",
	},
	{
		group = "animations",
		key = "mood",
		property = "MoodAnimation",
	},

	{
		group = "bodyParts",
		key = "head",
		property = "Head",
	},
	{
		group = "bodyParts",
		key = "torso",
		property = "Torso",
	},
	{
		group = "bodyParts",
		key = "leftArm",
		property = "LeftArm",
	},
	{
		group = "bodyParts",
		key = "rightArm",
		property = "RightArm",
	},
	{
		group = "bodyParts",
		key = "leftLeg",
		property = "LeftLeg",
	},
	{
		group = "bodyParts",
		key = "rightLeg",
		property = "RightLeg",
	},

	{
		group = "bodyPartColors",
		key = "head",
		property = "HeadColor",
	},
	{
		group = "bodyPartColors",
		key = "torso",
		property = "TorsoColor",
	},
	{
		group = "bodyPartColors",
		key = "leftArm",
		property = "LeftArmColor",
	},
	{
		group = "bodyPartColors",
		key = "rightArm",
		property = "RightArmColor",
	},
	{
		group = "bodyPartColors",
		key = "leftLeg",
		property = "LeftLegColor",
	},
	{
		group = "bodyPartColors",
		key = "rightLeg",
		property = "RightLegColor",
	},

	{
		group = "clothing",
		key = "shirt",
		property = "Shirt",
	},
	{
		group = "clothing",
		key = "tShirt",
		property = "GraphicTShirt",
	},
	{
		group = "clothing",
		key = "pants",
		property = "Pants",
	},
}

-- Asset types worn as a single id in Data. `group` is nil for top-level fields.
const ASSET_SLOTS: { [Enum.AvatarAssetType]: { group: string?, key: string } } = {
	[Enum.AvatarAssetType.Face] = { key = "face" },
	[Enum.AvatarAssetType.AvatarBackground] = { key = "background" },

	[Enum.AvatarAssetType.Shirt] = {
		group = "clothing",
		key = "shirt",
	},
	[Enum.AvatarAssetType.TShirt] = {
		group = "clothing",
		key = "tShirt",
	},
	[Enum.AvatarAssetType.Pants] = {
		group = "clothing",
		key = "pants",
	},

	[Enum.AvatarAssetType.IdleAnimation] = {
		group = "animations",
		key = "idle",
	},
	[Enum.AvatarAssetType.WalkAnimation] = {
		group = "animations",
		key = "walk",
	},
	[Enum.AvatarAssetType.RunAnimation] = {
		group = "animations",
		key = "run",
	},
	[Enum.AvatarAssetType.JumpAnimation] = {
		group = "animations",
		key = "jump",
	},
	[Enum.AvatarAssetType.FallAnimation] = {
		group = "animations",
		key = "fall",
	},
	[Enum.AvatarAssetType.ClimbAnimation] = {
		group = "animations",
		key = "climb",
	},
	[Enum.AvatarAssetType.SwimAnimation] = {
		group = "animations",
		key = "swim",
	},
	[Enum.AvatarAssetType.MoodAnimation] = {
		group = "animations",
		key = "mood",
	},

	[Enum.AvatarAssetType.DynamicHead] = {
		group = "bodyParts",
		key = "head",
	},
	[Enum.AvatarAssetType.Torso] = {
		group = "bodyParts",
		key = "torso",
	},
	[Enum.AvatarAssetType.LeftArm] = {
		group = "bodyParts",
		key = "leftArm",
	},
	[Enum.AvatarAssetType.RightArm] = {
		group = "bodyParts",
		key = "rightArm",
	},
	[Enum.AvatarAssetType.LeftLeg] = {
		group = "bodyParts",
		key = "leftLeg",
	},
	[Enum.AvatarAssetType.RightLeg] = {
		group = "bodyParts",
		key = "rightLeg",
	},
}

-- PROPERTIES entries that hold an asset id, in PROPERTIES order
const ASSET_FIELDS: { { group: string?, key: string, property: string } } = {}
for _, field in PROPERTIES do
	for _, slot in ASSET_SLOTS do
		if slot.group == field.group and slot.key == field.key then
			table.insert(ASSET_FIELDS, field)
			break
		end
	end
end

--[[
Returns the table holding a field: Data itself for top-level fields, otherwise the group
]]
const function fieldTable(data: Data, group: string?): { [string]: any }
	return if group == nil then data :: any else (data :: any)[group]
end

--[[
Puts an asset id in a slot. A head shape belongs to the head it was chosen for, so changing the head clears it.
]]
const function writeSlot(data: Data, slot: { group: string?, key: string }, assetId: number)
	const fields = fieldTable(data, slot.group)
	if slot.group == "bodyParts" and slot.key == "head" and fields[slot.key] ~= assetId then
		data.headShape = nil
	end
	fields[slot.key] = assetId
end

const function readMakeup(description: HumanoidDescription): { Makeup }
	const makeup: { Makeup } = {}
	for _, child in description:GetChildren() do
		if child:IsA("MakeupDescription") then
			table.insert(makeup, {
				AssetId = child.AssetId,
				MakeupType = child.MakeupType,
				Order = child.Order,
			})
		end
	end
	table.sort(makeup, function(first: Makeup, second: Makeup)
		return first.Order < second.Order
	end)
	return makeup
end

--[[
	HumanoidDescription has no method for makeup, so it's written as MakeupDescription children. They're only
	replaced when the makeup changed, so other edits don't recreate them.
]]
const function writeMakeup(description: HumanoidDescription, makeup: { Makeup })
	const current = readMakeup(description)
	if #current == #makeup then
		local isUnchanged = true
		for index, entry in makeup do
			const existing = current[index]
			if
				existing.AssetId ~= entry.AssetId
				or existing.MakeupType ~= entry.MakeupType
				or existing.Order ~= entry.Order
			then
				isUnchanged = false
				break
			end
		end
		if isUnchanged then
			return
		end
	end

	for _, child in description:GetChildren() do
		if child:IsA("MakeupDescription") then
			child:Destroy()
		end
	end
	for _, entry in makeup do
		const makeupDescription = Instance.new("MakeupDescription")
		makeupDescription.AssetId = entry.AssetId
		makeupDescription.MakeupType = entry.MakeupType
		makeupDescription.Order = entry.Order
		makeupDescription.Parent = description
	end
end

--[[
Catalog-less cosmetics, from AccessoryDescriptions whose Instance carries `constants.cosmetics.idAttribute`
]]
const function readCosmetics(description: HumanoidDescription): { string }
	const cosmetics: { string } = {}
	for _, child in description:GetChildren() do
		const accessory = if child:IsA("AccessoryDescription") then child.Instance else nil
		if accessory == nil then
			continue
		end
		const cosmeticId = accessory:GetAttribute(constants.cosmetics.idAttribute)
		if type(cosmeticId) == "string" and table.find(cosmetics, cosmeticId) == nil then
			table.insert(cosmetics, cosmeticId)
		end
	end
	return cosmetics
end

const function findHeadDescription(description: HumanoidDescription): BodyPartDescription?
	for _, child in description:GetChildren() do
		if child:IsA("BodyPartDescription") and child.BodyPart == Enum.BodyPart.Head then
			return child
		end
	end
	return nil
end

const function readHeadShape(description: HumanoidDescription): string?
	const headDescription = findHeadDescription(description)
	return if headDescription ~= nil and headDescription.HeadShape ~= "" then headDescription.HeadShape else nil
end

--[[
Call after writing `Head`, since the engine clears the shape when the head changes.
]]
const function writeHeadShape(description: HumanoidDescription, headShape: string?)
	const headDescription = findHeadDescription(description)
	if headDescription ~= nil then
		headDescription.HeadShape = headShape or ""
	end
end

const function readDescription(description: HumanoidDescription): Data
	const accessories: { Accessory } = {}
	for _, accessory in description:GetAccessories(true) do
		if accessory.AssetId ~= 0 then
			table.insert(accessories, accessory :: any)
		end
	end

	const data = {
		accessories = accessories,
		makeup = readMakeup(description),
		emotes = description:GetEmotes(),
		equippedEmotes = description:GetEquippedEmotes(),
		scale = {},
		animations = {},
		bodyParts = {},
		bodyPartColors = {},
		clothing = {},
		cosmetics = readCosmetics(description),
		headShape = readHeadShape(description),
		staticFacialAnimation = description.StaticFacialAnimation,
	} :: any

	for _, field in PROPERTIES do
		fieldTable(data, field.group)[field.key] = (description :: any)[field.property]
	end

	return data
end

const function writeDescription(description: HumanoidDescription, data: Data)
	for _, field in PROPERTIES do
		const value = fieldTable(data, field.group)[field.key]
		if (description :: any)[field.property] ~= value then
			(description :: any)[field.property] = value
		end
	end

	writeHeadShape(description, data.headShape)
	description.StaticFacialAnimation = data.staticFacialAnimation == true

	-- Match what SetAccessories expects, so entries from older or hand-written data aren't moved or dropped
	local lastOrder = 0
	for _, accessory in data.accessories do
		if accessory.Order ~= nil and not RIGID_ACCESSORY_TYPES[accessory.AccessoryType] then
			lastOrder = math.max(lastOrder, accessory.Order)
		end
	end

	const accessories = {}
	for _, accessory in data.accessories do
		const entry = table.clone(accessory)
		if RIGID_ACCESSORY_TYPES[entry.AccessoryType] then
			entry.IsLayered = false
			entry.Order = nil
		else
			entry.IsLayered = true
			if entry.Order == nil then
				lastOrder += 1
				entry.Order = lastOrder
			end
		end
		table.insert(accessories, entry)
	end

	description:SetAccessories(accessories, true)
	description:SetEmotes(data.emotes)
	description:SetEquippedEmotes(data.equippedEmotes :: any)
	writeMakeup(description, data.makeup)
end

const function findMakeup(data: Data, assetId: number): number?
	for index, makeup in data.makeup do
		if makeup.AssetId == assetId then
			return index
		end
	end
	return nil
end

const function findAccessory(data: Data, assetId: number): number?
	for index, accessory in data.accessories do
		if accessory.AssetId == assetId then
			return index
		end
	end
	return nil
end

const function findEmoteName(data: Data, assetId: number): string?
	for name, assetIds in data.emotes do
		if table.find(assetIds, assetId) ~= nil then
			return name
		end
	end
	return nil
end

const function findEquippedEmote(data: Data, name: string): number?
	for index, emote in data.equippedEmotes do
		if emote.Name == name then
			return index
		end
	end
	return nil
end

const function firstFreeEmoteSlot(data: Data): number
	for slot = 1, MAX_EMOTE_SLOTS do
		local taken = false
		for _, emote in data.equippedEmotes do
			if emote.Slot == slot then
				taken = true
				break
			end
		end
		if not taken then
			return slot
		end
	end

	-- Every slot is full, so the last one is replaced
	return MAX_EMOTE_SLOTS
end

const function writeEmoteEquipped(data: Data, name: string, equip: boolean, slot: number?)
	const existing = findEquippedEmote(data, name)
	if equip and existing ~= nil and (slot == nil or data.equippedEmotes[existing].Slot == slot) then
		return
	end
	if existing ~= nil then
		table.remove(data.equippedEmotes, existing)
	end
	if not equip then
		return
	end

	const targetSlot = slot or firstFreeEmoteSlot(data)
	for index, emote in data.equippedEmotes do
		if emote.Slot == targetSlot then
			table.remove(data.equippedEmotes, index)
			break
		end
	end

	table.insert(data.equippedEmotes, {
		Name = name,
		Slot = targetSlot,
	})
end

const function nextAccessoryOrder(data: Data): number
	local order = 0
	for _, accessory in data.accessories do
		if accessory.Order ~= nil and not RIGID_ACCESSORY_TYPES[accessory.AccessoryType] then
			order = math.max(order, accessory.Order)
		end
	end
	return order + 1
end

const function isAssetEquippedIn(data: Data, assetId: number, assetType: Enum.AvatarAssetType): boolean
	if accessoryTypes[assetType] ~= nil then
		return findAccessory(data, assetId) ~= nil
	elseif MAKEUP_TYPES[assetType] ~= nil then
		return findMakeup(data, assetId) ~= nil
	elseif assetType == Enum.AvatarAssetType.EmoteAnimation then
		const name = findEmoteName(data, assetId)
		return name ~= nil and findEquippedEmote(data, name) ~= nil
	end

	const slot = ASSET_SLOTS[assetType]
	return slot ~= nil and fieldTable(data, slot.group)[slot.key] == assetId
end

--[[
Writes one asset into data. An emote that isn't in data.emotes yet needs its `emoteName`.
]]
const function writeAssetEquipped(
	data: Data,
	assetId: number,
	assetType: Enum.AvatarAssetType,
	equip: boolean,
	emoteName: string?
)
	const accessoryType = accessoryTypes[assetType]
	if accessoryType ~= nil then
		const index = findAccessory(data, assetId)
		if equip and index == nil then
			const isRigid = RIGID_ACCESSORY_TYPES[accessoryType] == true
			table.insert(data.accessories, {
				AssetId = assetId,
				AccessoryType = accessoryType,
				IsLayered = not isRigid,
				Order = if isRigid then nil else nextAccessoryOrder(data),
			})
		elseif not equip and index ~= nil then
			table.remove(data.accessories, index)
		end
		return
	end

	const makeupType = MAKEUP_TYPES[assetType]
	if makeupType ~= nil then
		const index = findMakeup(data, assetId)
		if equip and index == nil then
			const lastMakeup = data.makeup[#data.makeup]
			table.insert(data.makeup, {
				AssetId = assetId,
				MakeupType = makeupType,
				-- On top of everything already worn
				Order = if lastMakeup ~= nil then lastMakeup.Order + 1 else 1,
			})
		elseif not equip and index ~= nil then
			table.remove(data.makeup, index)
		end
		return
	end

	if assetType == Enum.AvatarAssetType.EmoteAnimation then
		local name = findEmoteName(data, assetId)
		if name == nil and equip and emoteName ~= nil then
			name = emoteName
			data.emotes[emoteName] = { assetId }
		end
		if name ~= nil then
			writeEmoteEquipped(data, name, equip)
		end
		return
	end

	const slot = ASSET_SLOTS[assetType]
	if slot == nil then
		return
	end

	if equip then
		writeSlot(data, slot, assetId)
	elseif fieldTable(data, slot.group)[slot.key] == assetId then
		writeSlot(data, slot, 0)
	end
end

const HumanoidDescriber = {}
HumanoidDescriber.__index = HumanoidDescriber

type Listener = (old: Data, new: Data) -> ()
type Fields = {
	-- Nil when the describer only edits data
	description: HumanoidDescription?,
	data: Data,
	_listeners: { [{}]: Listener },
}
export type HumanoidDescriber = typeof(setmetatable({} :: Fields, HumanoidDescriber))

--[[
Reads a description into data, without wrapping it
]]
function HumanoidDescriber.readDescription(description: HumanoidDescription): Data
	return readDescription(description)
end

--[[
Creates a description from data, without wrapping it. `cosmeticAccessories` are worn on top as AccessoryDescriptions
with `Instance` set; the engine clones them when the description is applied.
]]
function HumanoidDescriber.createDescription(data: Data, cosmeticAccessories: { Instance }?): HumanoidDescription
	const description = Instance.new("HumanoidDescription")
	writeDescription(description, data)
	-- Added after writeDescription, since SetAccessories removes AccessoryDescriptions it didn't create
	for _, accessory in cosmeticAccessories or {} do
		if not accessory:IsA("Accessory") then
			continue
		end
		const accessoryDescription = Instance.new("AccessoryDescription")
		accessoryDescription.Instance = accessory
		accessoryDescription.AccessoryType = accessory.AccessoryType
		accessoryDescription.Parent = description
	end
	return description
end

--[[
	Reads `description` into data. Later edits write back to the same description.
	Without a description, it starts from a blank avatar and only edits data, which skips writing a description on
	every edit. Use `createDescription` to get one when needed.
]]
function HumanoidDescriber.new(description: HumanoidDescription?): HumanoidDescriber
	return setmetatable(
		{
			description = description,
			data = readDescription(description or Instance.new("HumanoidDescription")),
			_listeners = {},
		} :: Fields,
		HumanoidDescriber
	)
end

--[[
Returns a copy of the data, safe to keep or modify
]]
function HumanoidDescriber.getData(self: HumanoidDescriber): Data
	return deepCopy(self.data)
end

--[[
	Replaces the data with what `modifier` returns. It gets a copy of the current data, which it may modify and return.
	Writes the description (if there is one) unless `updateDescription` is false, then notifies listeners.
]]
function HumanoidDescriber.updateData(
	self: HumanoidDescriber,
	modifier: (data: Data) -> Data,
	updateDescription: boolean?
)
	const old = self.data
	const new = modifier(deepCopy(old))
	assert(new ~= nil, "Data was not returned.")

	self.data = new
	if self.description ~= nil and updateDescription ~= false then
		writeDescription(self.description, new)
	end

	for _, listener in self._listeners do
		task.spawn(listener, old, deepCopy(new))
	end
end

--[[
Calls `listener` with the old and new data after every edit. Returns a function that disconnects it.
]]
function HumanoidDescriber.onUpdated(self: HumanoidDescriber, listener: Listener): () -> ()
	const key = {}
	self._listeners[key] = listener
	return function()
		self._listeners[key] = nil
	end
end

--[[
Replaces the data with another description's, like a player's avatar to reset to
]]
function HumanoidDescriber.readFromDescription(self: HumanoidDescriber, description: HumanoidDescription)
	const data = readDescription(description)
	self:updateData(function()
		return data
	end, description ~= self.description)
end

function HumanoidDescriber.isAssetEquipped(
	self: HumanoidDescriber,
	assetId: number,
	assetType: Enum.AvatarAssetType
): boolean
	return isAssetEquippedIn(self.data, assetId, assetType)
end

--[[
	Wears or removes an asset. Equipping replaces whatever is in the same slot, except accessories and makeup, which stack.
	Equipping an emote not yet in the data yields to look up its name.
	Gear isn't supported and is ignored.
]]
function HumanoidDescriber.setAssetEquipped(
	self: HumanoidDescriber,
	assetId: number,
	assetType: Enum.AvatarAssetType,
	equip: boolean
)
	if isAssetEquippedIn(self.data, assetId, assetType) == equip then
		return
	end

	const emoteName = self:_resolveEmoteName(assetId, assetType, equip)
	self:updateData(function(data)
		writeAssetEquipped(data, assetId, assetType, equip, emoteName)
		return data
	end)
end

function HumanoidDescriber.equipAsset(self: HumanoidDescriber, assetId: number, assetType: Enum.AvatarAssetType)
	self:setAssetEquipped(assetId, assetType, true)
end

function HumanoidDescriber.unequipAsset(self: HumanoidDescriber, assetId: number, assetType: Enum.AvatarAssetType)
	self:setAssetEquipped(assetId, assetType, false)
end

function HumanoidDescriber.toggleAsset(self: HumanoidDescriber, assetId: number, assetType: Enum.AvatarAssetType)
	self:setAssetEquipped(assetId, assetType, not self:isAssetEquipped(assetId, assetType))
end

--[[
Whether every asset in a bundle (see `getBundleAssets`) is worn
]]
function HumanoidDescriber.isBundleEquipped(self: HumanoidDescriber, assets: { BundleAsset }): boolean
	if #assets == 0 then
		return false
	end

	for _, asset in assets do
		if not isAssetEquippedIn(self.data, asset.id, asset.assetType) then
			return false
		end
	end
	return true
end

--[[
Wears or removes every asset in a bundle (see `getBundleAssets`) as one edit
]]
function HumanoidDescriber.setBundleEquipped(self: HumanoidDescriber, assets: { BundleAsset }, equip: boolean)
	const emoteNames = {}
	for _, asset in assets do
		emoteNames[asset.id] = self:_resolveEmoteName(asset.id, asset.assetType, equip)
	end

	self:updateData(function(data)
		for _, asset in assets do
			writeAssetEquipped(data, asset.id, asset.assetType, equip, emoteNames[asset.id])
		end
		return data
	end)
end

function HumanoidDescriber.isCosmeticEquipped(self: HumanoidDescriber, cosmeticId: string): boolean
	return table.find(self.data.cosmetics or {}, cosmeticId) ~= nil
end

--[[
Wears or removes a catalog-less cosmetic by id
]]
function HumanoidDescriber.setCosmeticEquipped(self: HumanoidDescriber, cosmeticId: string, equip: boolean)
	if self:isCosmeticEquipped(cosmeticId) == equip then
		return
	end

	self:updateData(function(data)
		const cosmetics = data.cosmetics or {}
		const index = table.find(cosmetics, cosmeticId)
		if equip and index == nil then
			table.insert(cosmetics, cosmeticId)
		elseif not equip and index ~= nil then
			table.remove(cosmetics, index)
		end
		data.cosmetics = cosmetics
		return data
	end)
end

function HumanoidDescriber.getAccessory(self: HumanoidDescriber, assetId: number): (number?, Accessory?)
	const index = findAccessory(self.data, assetId)
	if index == nil then
		return nil, nil
	end
	return index, table.clone(self.data.accessories[index])
end

function HumanoidDescriber.addAccessory(self: HumanoidDescriber, accessory: Accessory)
	if findAccessory(self.data, accessory.AssetId) ~= nil then
		return
	end

	self:updateData(function(data)
		table.insert(data.accessories, accessory)
		return data
	end)
end

function HumanoidDescriber.removeAccessory(self: HumanoidDescriber, assetId: number)
	if findAccessory(self.data, assetId) == nil then
		return
	end

	self:updateData(function(data)
		table.remove(data.accessories, findAccessory(data, assetId))
		return data
	end)
end

function HumanoidDescriber.toggleAccessory(self: HumanoidDescriber, accessory: Accessory)
	if findAccessory(self.data, accessory.AssetId) ~= nil then
		self:removeAccessory(accessory.AssetId)
	else
		self:addAccessory(accessory)
	end
end

function HumanoidDescriber.getEmote(self: HumanoidDescriber, name: string): { number }?
	const assetIds = self.data.emotes[name]
	return if assetIds ~= nil then table.clone(assetIds) else nil
end

function HumanoidDescriber.getEmoteByAssetId(self: HumanoidDescriber, assetId: number): (string?, { number }?)
	const name = findEmoteName(self.data, assetId)
	if name == nil then
		return nil, nil
	end
	return name, table.clone(self.data.emotes[name])
end

--[[
Adds an emote by name, or removes it (and unequips it) when `assetIds` is nil or empty
]]
function HumanoidDescriber.setEmote(self: HumanoidDescriber, name: string, assetIds: { number }?)
	if assetIds ~= nil and #assetIds == 0 then
		assetIds = nil
	end

	self:updateData(function(data)
		data.emotes[name] = assetIds
		if assetIds == nil then
			writeEmoteEquipped(data, name, false)
		end
		return data
	end)
end

function HumanoidDescriber.getEquippedEmote(self: HumanoidDescriber, name: string): (number?, EquippedEmote?)
	const index = findEquippedEmote(self.data, name)
	if index == nil then
		return nil, nil
	end
	return index, table.clone(self.data.equippedEmotes[index])
end

function HumanoidDescriber.getEquippedEmoteBySlot(self: HumanoidDescriber, slot: number): (number?, EquippedEmote?)
	for index, emote in self.data.equippedEmotes do
		if emote.Slot == slot then
			return index, table.clone(emote)
		end
	end
	return nil, nil
end

--[[
	Puts an emote from the data in a slot (1 to 8), or takes it out. Without a slot, it takes the first free one,
	or replaces slot 8 if they're all full.
]]
function HumanoidDescriber.setEmoteEquipped(self: HumanoidDescriber, name: string, equip: boolean, slot: number?)
	self:updateData(function(data)
		writeEmoteEquipped(data, name, equip, slot)
		return data
	end)
end

function HumanoidDescriber.setScale(self: HumanoidDescriber, key: string, value: number)
	self:updateData(function(data)
		if (data.scale :: any)[key] ~= nil then
			(data.scale :: any)[key] = value
		end
		return data
	end)
end

--[[
Colors the given body parts, or every body part
]]
function HumanoidDescriber.setBodyPartColors(self: HumanoidDescriber, color: Color3, parts: { string }?)
	self:updateData(function(data)
		const colors = data.bodyPartColors :: any
		for _, part in parts or { "head", "torso", "leftArm", "rightArm", "leftLeg", "rightLeg" } do
			if colors[part] ~= nil then
				colors[part] = color
			end
		end
		return data
	end)
end

--[[
	Lists the ids of everything worn: face, accessories, makeup, emotes and clothing, plus animations and body parts unless
	`ignoreBundleAssets` is true. Has no duplicates or zeros.
]]
function HumanoidDescriber.getAssets(self: HumanoidDescriber, ignoreBundleAssets: boolean?): { number }
	const data = self.data
	const assetIds = {}
	const seen = {}

	const function add(assetId: number)
		if assetId ~= 0 and not seen[assetId] then
			seen[assetId] = true
			table.insert(assetIds, assetId)
		end
	end

	add(data.face)
	for _, accessory in data.accessories do
		add(accessory.AssetId)
	end
	for _, makeup in data.makeup do
		add(makeup.AssetId)
	end
	for _, emoteAssetIds in data.emotes do
		for _, assetId in emoteAssetIds do
			add(assetId)
		end
	end
	for _, assetId in data.clothing :: { [string]: number } do
		add(assetId)
	end

	if not ignoreBundleAssets then
		for _, assetId in data.animations :: { [string]: number } do
			add(assetId)
		end
		for _, assetId in data.bodyParts :: { [string]: number } do
			add(assetId)
		end
	end

	return assetIds
end

--[[
	Lists the ids of everything worn: accessories and makeup, then face, animations, body parts and clothing, then equipped
	emotes by slot. Unlike `getAssets`, emotes that aren't in a slot are left out. Has no duplicates or zeros.
]]
function HumanoidDescriber.getWornAssets(self: HumanoidDescriber): { number }
	return HumanoidDescriber.listWornAssets(self.data)
end

--[[
`getWornAssets` for data that isn't wrapped
]]
function HumanoidDescriber.listWornAssets(data: Data): { number }
	const assetIds = {}
	const seen = {}

	const function add(assetId: number)
		if assetId ~= 0 and not seen[assetId] then
			seen[assetId] = true
			table.insert(assetIds, assetId)
		end
	end

	for _, accessory in data.accessories do
		add(accessory.AssetId)
	end
	for _, makeup in data.makeup do
		add(makeup.AssetId)
	end
	for _, field in ASSET_FIELDS do
		add(fieldTable(data, field.group)[field.key])
	end
	add(data.background or 0)

	const equippedEmotes = table.clone(data.equippedEmotes)
	table.sort(equippedEmotes, function(first: EquippedEmote, second: EquippedEmote)
		return first.Slot < second.Slot
	end)
	for _, emote in equippedEmotes do
		for _, assetId in data.emotes[emote.Name] or {} do
			add(assetId)
		end
	end

	return assetIds
end

--[[
Takes an asset off wherever it's worn, without needing its asset type. An emote stays in `emotes`, out of its slot.
]]
function HumanoidDescriber.removeAsset(self: HumanoidDescriber, assetId: number)
	self:updateData(function(data)
		const accessoryIndex = findAccessory(data, assetId)
		if accessoryIndex ~= nil then
			table.remove(data.accessories, accessoryIndex)
		end

		const makeupIndex = findMakeup(data, assetId)
		if makeupIndex ~= nil then
			table.remove(data.makeup, makeupIndex)
		end

		for _, field in ASSET_FIELDS do
			if fieldTable(data, field.group)[field.key] == assetId then
				writeSlot(data, field, 0)
			end
		end
		if data.background == assetId then
			data.background = 0
		end

		const emoteName = findEmoteName(data, assetId)
		if emoteName ~= nil then
			writeEmoteEquipped(data, emoteName, false)
		end

		return data
	end)
end

function HumanoidDescriber.destroy(self: HumanoidDescriber)
	table.clear(self._listeners)
end

--[[
Looks up an emote's name when equipping one that isn't in the data yet. Yields.
]]
function HumanoidDescriber._resolveEmoteName(
	self: HumanoidDescriber,
	assetId: number,
	assetType: Enum.AvatarAssetType,
	equip: boolean
): string?
	if not equip or assetType ~= Enum.AvatarAssetType.EmoteAnimation or findEmoteName(self.data, assetId) ~= nil then
		return nil
	end

	const info = getProductInfo(assetId, Enum.InfoType.Asset)
	return if info ~= nil then info.Name else nil
end

return HumanoidDescriber
