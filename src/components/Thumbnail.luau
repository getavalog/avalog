local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local v = require("@packages/vide")
local tag = require("@src/styling/tag")
local tilly = require("@src/styling/tilly")
local Bevel = require("./Bevel")

const LIP_HEIGHT = 1
const LIP_COLOR = Color3.new(0.8, 0.8, 0.8)
const COSMETIC_TRANSPARENCY = 0.93
const SHIMMER_SWEEP = 1.2 -- Seconds for the sheen to cross the thumbnail
const SHIMMER_PERIOD = 3 -- Seconds between sweeps, including the sweep
const SHIMMER_TRAVEL = 0.8 -- Offset at each end of the sweep, far enough to move the sheen fully off the thumbnail

--[[
Every thumbnail uses the same clock, so their sheens move in step. Rests just past the bottom left corner between
sweeps.
]]
const function shimmerOffsetAt(now: number): Vector2
	const sweepProgress = math.min((now % SHIMMER_PERIOD) / SHIMMER_SWEEP, 1)
	const easedProgress = sweepProgress * sweepProgress * (3 - 2 * sweepProgress) -- Smoothstep
	const distance = SHIMMER_TRAVEL * (2 * easedProgress - 1)
	-- Along the gradient's direction, from the top right corner to the bottom left
	return Vector2.new(-distance, distance)
end

type CanBe<T> = (() -> T) | T

export type Props = {
	image: CanBe<string>,
	size: number, -- In spacing units
	color: CanBe<string>?, -- Tilly color name, secondary by default
	cosmetic: CanBe<boolean>?,
	outlined: CanBe<boolean>?, -- A light outline replaces the lip, for equipped items
	[number]: any?,
}

const function Thumbnail(props: Props)
	const function isCosmetic(): boolean
		return v.read(props.cosmetic) == true
	end
	const function isOutlined(): boolean
		return v.read(props.outlined) == true
	end
	const function lipHeight(): number
		return if isOutlined() then 0 else LIP_HEIGHT
	end

	-- With reduced motion the sheen stays still, centered as in Figma
	const shimmerOffset = v.source(Vector2.zero)
	v.effect(function()
		if not isCosmetic() or GuiService.ReducedMotionEnabled then
			return
		end

		const heartbeatConnection = RunService.Heartbeat:Connect(function()
			shimmerOffset(shimmerOffsetAt(os.clock()))
		end)
		v.cleanup(function()
			heartbeatConnection:Disconnect()
			shimmerOffset(Vector2.zero)
		end)
	end)

	return v.create "Frame" {
		tag(function()
			return `size-{props.size} bg-{v.read(props.color) or "secondary"} rounded-xl`
		end),
		tag("flex flex-row items-stretch content-stretch"),
		Name = "Thumbnail",

		Bevel {
			lip = function()
				return lipHeight() * tilly:getTokens()["spacing"]
			end,
			color = LIP_COLOR,
		},

		v.create "Frame" {
			tag("bg-cosmetic rounded-xl flex-1 flex flex-row items-stretch content-stretch"),
			Name = "CosmeticTint",
			BackgroundTransparency = function()
				return if isCosmetic() then COSMETIC_TRANSPARENCY else 1
			end,

			v.create "Frame" {
				tag("bg-white rounded-xl flex-1 flex flex-row items-stretch content-stretch"),
				Name = "CosmeticSheen",
				BackgroundTransparency = function()
					return if isCosmetic() then 0 else 1
				end,

				v.create "UIGradient" {
					Rotation = 135,
					Offset = shimmerOffset,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.3, 1),
						NumberSequenceKeypoint.new(0.5, COSMETIC_TRANSPARENCY),
						NumberSequenceKeypoint.new(0.7, 1),
						NumberSequenceKeypoint.new(1, 1),
					}),
				},
				v.create "ImageLabel" {
					tag("flex-1 rounded-xl"),
					tag(function()
						return if isOutlined() then "border-2 border-gray-100" else ""
					end),
					Name = "Image",
					Image = props.image,
				},
			},
		},

		table.unpack(props),
	}
end

return Thumbnail
