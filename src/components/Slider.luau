local v = require("@packages/vide")
local tag = require("@src/styling/tag")

const UserInputService = game:GetService("UserInputService")

type CanBe<T> = (() -> T) | T

export type Variant = "primary" | "secondary"

export type Props = {
	progress: CanBe<number>,
	variant: CanBe<Variant>?,
	onChange: ((progress: number) -> ())?,
	[number]: any?,
}

const FILL_STEP = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.5 + 1e-4, 1),
	NumberSequenceKeypoint.new(1, 1),
})

const COLORS_BY_VARIANT: { [Variant]: string } = {
	primary = "primary",
	secondary = "gray-100",
}

const function readProgress(props: Props): number
	return math.clamp(v.read(props.progress) :: number, 0, 1)
end

const function variantColor(props: Props): string
	return COLORS_BY_VARIANT[(v.read(props.variant) or "secondary") :: Variant]
end

const function Slider(props: Props)
	return v.create "Frame" {
		tag("flex-1 h-10 flex flex-row items-center content-center"),
		Name = script.Name,
		Active = true,
		Selectable = true,

		v.action(function(surface)
			const surface: Frame = surface :: Frame
			local activeInput: InputObject? = nil

			const function reportPosition(input: InputObject)
				if props.onChange ~= nil and surface.AbsoluteSize.X > 0 then
					props.onChange(
						math.clamp((input.Position.X - surface.AbsolutePosition.X) / surface.AbsoluteSize.X, 0, 1)
					)
				end
			end

			const connections = {
				surface.InputBegan:Connect(function(input: InputObject)
					const isPress = input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					if isPress and activeInput == nil then
						activeInput = input
						reportPosition(input)
					end
				end),
				UserInputService.InputChanged:Connect(function(input: InputObject)
					if
						activeInput ~= nil
						and (input == activeInput or input.UserInputType == Enum.UserInputType.MouseMovement)
					then
						reportPosition(input)
					end
				end),
				UserInputService.InputEnded:Connect(function(input: InputObject)
					if input == activeInput then
						activeInput = nil
					end
				end),
			}
			v.cleanup(function()
				for _, connection in connections do
					connection:Disconnect()
				end
			end)
		end),

		v.create "Frame" {
			tag("flex-1 h-3 bg-secondary rounded-full"),
			Name = "Track",

			v.create "Frame" {
				tag(function()
					return `bg-{variantColor(props)} rounded-full`
				end),
				Name = "Fill",
				Size = UDim2.fromScale(1, 1),

				v.create "UIGradient" {
					Transparency = FILL_STEP,
					Offset = function()
						return Vector2.new(readProgress(props) - 0.5, 0)
					end,
				},
			},

			v.create "Frame" {
				tag(function()
					return `size-6 bg-{variantColor(props)} rounded-full border-3 border-secondary`
				end),
				Name = "Handle",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromScale(readProgress(props), 0.5)
				end,
			},
		},

		table.unpack(props),
	}
end

return Slider
