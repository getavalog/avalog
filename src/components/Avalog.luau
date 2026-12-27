local v = require("@packages/vide")
local avalogState = require("@src/state/avalogState")
local catalogState = require("@src/state/catalogState")
local inspectState = require("@src/state/inspectState")
local itemOriginState = require("@src/state/itemOriginState")
local avatarState = require("@src/state/avatarState")
local topbarState = require("@src/state/topbarState")
local tag = require("@src/styling/tag")
local AvatarPanel = require("./AvatarPanel")
local Catalog = require("./Catalog")
local ItemPanel = require("./ItemPanel")
local PanelSlot = require("./PanelSlot")
local SearchPanel = require("./SearchPanel")

type Item = catalogState.Item

export type Props = {
	isOpen: () -> boolean,
	[number]: any?,
}

--[[
The full-screen Avalog menu: catalog on the left, avatar preview over the avatar stage on the right
]]
const function Avalog(props: Props)
	const isPortrait = v.source(false)

	return v.create "Frame" {
		tag(function()
			return if isPortrait()
				then "auto-none flex flex-col items-stretch justify-stretch"
				else "auto-none flex flex-row items-stretch content-stretch"
		end),
		Name = "Avalog",
		Position = function()
			return UDim2.fromOffset(0, topbarState.inset().Y)
		end,
		Size = function()
			return UDim2.new(1, 0, 1, -topbarState.inset().Y)
		end,
		Active = true,
		Visible = props.isOpen,

		-- Measured on this root, not on the panel: the panel's own size depends on the layout, so it would flip itself back and forth
		(v.action :: any)(function(root: Frame)
			const function update()
				isPortrait(root.AbsoluteSize.Y > root.AbsoluteSize.X)
			end
			update()
			const connection = root:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
			v.cleanup(function()
				connection:Disconnect()
			end)
		end),

		Catalog {
			category = avalogState.category,
			subcategory = avalogState.subcategory,
			query = avalogState.query,
			items = catalogState.items,
			sections = catalogState.sections,
			loading = catalogState.loading,
			onLoadMoreItems = catalogState.loadMoreItems,
			onCategory = avalogState.setCategory,
			onSubcategory = avalogState.setSubcategory,
			onSearch = avalogState.setQuery,
			onSearchOptions = function()
				inspectState.close()
				avalogState.setSearchPanelOpen(not avalogState.isSearchPanelOpen())
			end,
			onItemPress = function(item)
				itemOriginState.record(item)
				avatarState.toggle(item)
			end,
			onItemDetails = function(item)
				itemOriginState.record(item)
				avalogState.setSearchPanelOpen(false)
				inspectState.inspect(item)
			end,
			isItemEquipped = avatarState.isWearing,
			{
				tag("flex-1"),
				LayoutOrder = function()
					return if isPortrait() then 2 else 1
				end,
			},
		},

		PanelSlot {
			isPortrait = isPortrait,
			{
				LayoutOrder = function()
					return if isPortrait() then 1 else 2
				end,

				v.switch(function()
					return if (inspectState.item :: () -> Item?)() ~= nil
						then "item"
						elseif avalogState.isSearchPanelOpen() then "search"
						else "avatar"
				end)({
					item = function()
						return ItemPanel {
							item = function()
								return (inspectState.item :: () -> Item?)() :: Item
							end,
							equipped = function()
								return avatarState.isWearing((inspectState.item :: () -> Item?)() :: Item)
							end,
							locked = function()
								return avatarState.isCosmeticLocked((inspectState.item :: () -> Item?)() :: Item)
							end,
							onPurchase = avatarState.purchaseItem,
							onJoinGroup = avatarState.joinGroup,
							onClose = inspectState.close,
						}
					end,
					search = function()
						return SearchPanel {
							sort = avalogState.sort,
							isFilterEnabled = avalogState.isFilterEnabled,
							onSort = avalogState.setSort,
							onFilter = avalogState.setFilter,
							onClose = function()
								avalogState.setSearchPanelOpen(false)
							end,
						}
					end,
					avatar = function()
						return AvatarPanel {
							isStageActive = props.isOpen,
							assets = avatarState.items,
							avatar = avatarState.previewAvatar,
							selected = avatarState.selected,
							canUndo = avatarState.canUndo,
							canRedo = avatarState.canRedo,
							onReelPress = avatarState.pressReelItem,
							onReset = avatarState.reset,
							onUndo = avatarState.undo,
							onRedo = avatarState.redo,
							onPurchase = avatarState.purchase,
							onDone = function()
								avalogState.setOpen(false)
							end,
						}
					end,
				}),
			},
		},

		table.unpack(props),
	}
end

return Avalog
