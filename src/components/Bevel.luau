local v = require("@packages/vide")

type CanBe<T> = (() -> T) | T

export type Props = {
	lip: CanBe<number>,
	color: CanBe<Color3>,
}

const UNTINTED = Color3.new(1, 1, 1)
const EDGE_WIDTH = 1e-4

const function Bevel(props: Props)
	const parentHeight = v.source(0)

	const function colorSequence(): ColorSequence
		const lipColor = v.read(props.color) :: Color3
		const lipHeight = v.read(props.lip) :: number
		if lipHeight <= 0 or parentHeight() <= 0 then
			return ColorSequence.new(UNTINTED)
		end

		const lipStart = 1 - lipHeight / parentHeight()
		if lipStart <= EDGE_WIDTH then
			return ColorSequence.new(lipColor)
		end

		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, UNTINTED),
			ColorSequenceKeypoint.new(lipStart - EDGE_WIDTH, UNTINTED),
			ColorSequenceKeypoint.new(lipStart, lipColor),
			ColorSequenceKeypoint.new(1, lipColor),
		})
	end

	return v.create "UIGradient" {
		Name = "Bevel",
		Rotation = 90,
		Color = colorSequence,

		-- Keypoints are fractions of the parent's height, so the lip needs that height to stay a fixed thickness
		(v.action :: any)(function(gradient: UIGradient)
			local sizeConnection: RBXScriptConnection? = nil

			const function stopTrackingParent()
				if sizeConnection ~= nil then
					sizeConnection:Disconnect()
					sizeConnection = nil
				end
			end

			const function trackParent()
				stopTrackingParent()
				const parent = gradient.Parent
				if parent == nil or not parent:IsA("GuiObject") then
					parentHeight(0)
					return
				end

				parentHeight(parent.AbsoluteSize.Y)
				sizeConnection = parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
					parentHeight(parent.AbsoluteSize.Y)
				end)
			end

			gradient:GetPropertyChangedSignal("Parent"):Connect(trackParent)
			trackParent()
			v.cleanup(stopTrackingParent)
		end),
	}
end

return Bevel
