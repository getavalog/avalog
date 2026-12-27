local RunService = game:GetService("RunService")

local assets = require("@src/assets")
local constants = require("@src/constants")
local v = require("@packages/vide")
local catalogState = require("@src/state/catalogState")
local tag = require("@src/styling/tag")
local HumanoidDescriber = require("@src/utils/HumanoidDescriber")
local createAvatarStage = require("@src/utils/createAvatarStage")
local Button = require("./Button")
local IconButton = require("./IconButton")
local ItemReel = require("./ItemReel")

type Item = catalogState.Item

export type Props = {
	assets: () -> { Item },
	avatar: (() -> HumanoidDescriber.Data?)?,
	selected: () -> number?,
	canUndo: () -> boolean,
	canRedo: () -> boolean,
	isStageActive: (() -> boolean)?,
	onReelPress: ((index: number) -> ())?,
	onReset: (() -> ())?,
	onUndo: (() -> ())?,
	onRedo: (() -> ())?,
	onPurchase: (() -> ())?,
	onDone: (() -> ())?,
	[number]: any?,
}

--[[
Shows the avatar stage through this frame, which stays transparent so the stage camera's view shows behind it
]]
const function AvatarPanel(props: Props)
	const avatarYaw = v.source(0)
	local dragStartYaw = 0
	local dragStartX = 0

	return v.create "Frame" {
		tag("flex-1 auto-none px-2 flex flex-col justify-center content-between"),
		Name = "AvatarPanel",
		Selectable = false,

		(v.action :: any)(function(frame: Frame)
			const isStageActive = props.isStageActive
			if isStageActive == nil or not RunService:IsRunning() then
				return
			end

			local stage: createAvatarStage.AvatarStage? = nil

			const function destroyStage()
				if stage ~= nil then
					stage.destroy()
					stage = nil
				end
			end

			v.effect(function()
				if not isStageActive() then
					destroyStage()
					return
				end

				const activeStage = stage or createAvatarStage(frame, avatarYaw)
				stage = activeStage
				const avatar = props.avatar
				if avatar ~= nil then
					activeStage.setAvatar(avatar())
				end
			end)
			v.cleanup(destroyStage)
		end),

		-- CustomOffset leaves the frame in place, so the drag only turns the avatar
		(v.create :: any) "UIDragDetector" {
			Name = "AvatarRotation",
			ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset,

			DragStart = function(inputPosition: Vector2)
				dragStartYaw = avatarYaw()
				dragStartX = inputPosition.X
			end,
			DragContinue = function(inputPosition: Vector2)
				const dragDistance = inputPosition.X - dragStartX
				avatarYaw(dragStartYaw + math.rad(dragDistance * constants.avatarStage.rotationDegreesPerPixel))
			end,
		},

		v.create "Frame" {
			tag("bg-background rounded-b-2xl p-2 flex flex-row items-center gap-2"),
			Name = "Actions",
			LayoutOrder = 1,

			Button {
				content = { assets.icons["cart.svg"], "Save" },
				variant = "secondary",
				disabled = function()
					return #props.assets() == 0
				end,
				onPress = props.onPurchase,
				{
					Name = "Purchase",
					LayoutOrder = 1,
				},
			},
			Button {
				content = { assets.icons["checkmark.svg"], "Done" },
				variant = "primary",
				onPress = props.onDone,
				{
					Name = "Done",
					LayoutOrder = 2,
				},
			},
		},

		v.create "Frame" {
			tag("flex flex-col justify-center"),
			Name = "Bottom",
			LayoutOrder = 2,

			v.create "Frame" {
				tag("bg-background rounded-t-2xl px-2 pt-2 flex flex-row items-center gap-2"),
				Name = "Edit",
				LayoutOrder = 1,

				IconButton {
					icon = assets.icons["undo.svg"],
					variant = "secondary",
					disabled = function()
						return not props.canUndo()
					end,
					onPress = props.onUndo,
					{
						Name = "Undo",
						LayoutOrder = 1,
					},
				},
				IconButton {
					icon = assets.icons["delete.svg"],
					variant = "danger",
					onPress = props.onReset,
					{
						Name = "Reset",
						LayoutOrder = 2,
					},
				},
				IconButton {
					icon = assets.icons["redo.svg"],
					variant = "secondary",
					disabled = function()
						return not props.canRedo()
					end,
					onPress = props.onRedo,
					{
						Name = "Redo",
						LayoutOrder = 3,
					},
				},
			},
			ItemReel {
				items = props.assets,
				selected = props.selected,
				onPress = props.onReelPress,
				{
					LayoutOrder = 2,
				},
			},
		},

		table.unpack(props),
	}
end

return AvatarPanel
