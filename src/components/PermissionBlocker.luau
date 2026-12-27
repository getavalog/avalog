local HeadlessButton = require("@src/vendor/horseman/Button")
local assets = require("@src/assets")
local permissions = require("@src/permissions")
local v = require("@packages/vide")
local tag = require("@src/styling/tag")

type CanBe<T> = (() -> T) | T
type Permissions = permissions.Permissions

export type Props = {
	permissions: CanBe<Permissions>,
	guideUrl: CanBe<string>,
	[number]: any?,
}

type PermissionRow = {
	key: string?,
	verifiedKey: string?,
	label: string,
}

type Status = "granted" | "missing" | "reminder"

const PERMISSION_ROWS: { PermissionRow } = {
	{
		key = "http",
		label = "HTTP requests",
	},
	{
		key = "unsandboxed",
		label = "Model sandboxing off",
	},
	{
		key = "studioDataStores",
		label = "Studio DataStore access",
	},
	{
		key = "thirdPartyAssets",
		verifiedKey = "canVerifyThirdPartyAssets",
		label = "Third-party assets",
	},
	{
		label = "Third-party sales",
	},
}

const OVERLAY_TRANSPARENCY = 0.3

--[[
A translucent overlay over the menu for when the game is missing settings Avalog needs, so developers still see what
they'd get. Lists each permission with whether it's granted, and shows a copyable link to the DevForum guide that
explains how to grant them. Rows without a key are reminders for settings scripts can't read (the Game Settings
third-party sales toggle doesn't change `Workspace.AllowThirdPartySales`), shown with a neutral dash. A row whose
`verifiedKey` permission is false becomes a reminder too. Missing
permissions come first, then reminders, then granted ones, each in list order. Scrolls when the card is taller than
the screen.

The root is a button because Roblox gives hover and clicks to the topmost GuiButton under the cursor, even through
an `Active` frame, so only a button stops the menu's buttons behind it from reacting.
]]
const function PermissionBlocker(props: Props)
	const function isGranted(key: string): boolean
		return (v.read(props.permissions :: any) :: { [string]: boolean })[key]
	end

	const function getStatus(permission: PermissionRow): Status
		const key = permission.key
		const verifiedKey = permission.verifiedKey
		if key == nil or (verifiedKey ~= nil and not isGranted(verifiedKey)) then
			return "reminder"
		end
		return if isGranted(key) then "granted" else "missing"
	end

	const function createStatusIcon(permission: PermissionRow): GuiObject
		return v.create "Frame" {
			tag("size-5 auto-none flex flex-row items-center content-center justify-center"),
			Name = "Status",
			LayoutOrder = 1,

			v.show(function()
				return getStatus(permission) ~= "reminder"
			end, function()
				return v.create "ImageLabel" {
					tag("size-5"),
					tag(function()
						return if getStatus(permission) == "granted" then "fill-green-500" else "fill-danger"
					end),
					Name = "Icon",
					Image = function()
						return if getStatus(permission) == "granted"
							then assets.icons["checkmark.svg"]
							else assets.icons["dismiss.svg"]
					end,
				}
			end, function()
				return v.create "Frame" {
					tag("w-3 h-0.5 bg-gray-400 rounded-full"),
					Name = "Dash",
				}
			end),
		}
	end

	const rows = {}
	for index, permission in PERMISSION_ROWS do
		const key = permission.key
		table.insert(
			rows,
			v.create "Frame" {
				tag("flex flex-row items-center gap-3 py-1"),
				Name = key or permission.label,
				LayoutOrder = function()
					const status = getStatus(permission)
					const group = if status == "missing" then 1 elseif status == "reminder" then 2 else 3
					return group * #PERMISSION_ROWS + index
				end,

				createStatusIcon(permission),
				v.create "TextLabel" {
					tag("h-6 text-base font-medium align-middle whitespace-nowrap"),
					tag(function()
						return if getStatus(permission) == "granted" then "text-gray-500" else "text-gray-300"
					end),
					Name = "Label",
					LayoutOrder = 2,
					Text = permission.label,
				},
			}
		)
	end

	return HeadlessButton {
		{
			tag("auto-none bg-black"),
			Name = "PermissionBlocker",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = OVERLAY_TRANSPARENCY,
			InputSink = Enum.InputSink.All,

			v.create "ScrollingFrame" {
				tag("auto-none p-3 flex flex-col items-center justify-center"),
				Name = "Content",
				Size = UDim2.fromScale(1, 1),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				ScrollBarThickness = 0,

				v.create "Frame" {
					tag("bg-background-light rounded-2xl p-6 flex flex-col gap-5"),
					Name = "Card",

					v.create "Frame" {
						tag("w-108 flex flex-col gap-1"),
						Name = "Header",
						LayoutOrder = 1,

						v.create "TextLabel" {
							tag("h-7 text-xl text-gray-100 font-bold align-middle whitespace-nowrap"),
							Name = "Title",
							LayoutOrder = 1,
							Text = "Avalog needs a few permissions",
						},
						v.create "TextLabel" {
							tag("w-108 text-base text-gray-400 font-medium leading-tight whitespace-normal"),
							Name = "Description",
							AutomaticSize = Enum.AutomaticSize.Y, -- Wraps at the fixed width instead of growing
							LayoutOrder = 2,
							Text = "This game is missing a few settings Avalog needs to function. Follow the DevForum guide to turn them on.",
						},
					},

					v.create "Frame" {
						tag("flex flex-col"),
						Name = "Permissions",
						LayoutOrder = 2,

						rows,
					},

					v.create "Frame" {
						tag("w-108 flex flex-row items-center content-center"),
						Name = "Guide",
						LayoutOrder = 3,

						v.create "TextBox" {
							tag(
								"flex-1 h-10 text-base text-gray-100 font-medium align-middle whitespace-nowrap bg-background px-3 rounded-lg"
							),
							Name = "GuideUrl",
							LayoutOrder = 1,
							TextEditable = false,
							ClearTextOnFocus = false,
							TextTruncate = Enum.TextTruncate.AtEnd,
							Text = props.guideUrl,
							AutoLocalize = false,
						},
					},
				},
			},

			table.unpack(props),
		},
	}
end

return PermissionBlocker
