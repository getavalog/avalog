local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

const v = require("@packages/vide")

--[[
The topbar's bottom-right corner from the physical screen's top-left, for GUIs with `ScreenInsets.None`. `TopbarInset` is measured from the device safe area, which starts below the notch in portrait.
]]
const function getInset(): Vector2
	if not RunService:IsRunning() then
		return Vector2.zero
	end
	const screenArea = GuiService:GetInsetArea(Enum.ScreenInsets.None)
	const deviceSafeArea = GuiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
	return GuiService.TopbarInset.Max + deviceSafeArea.Min - screenArea.Min
end

const topbarState = {
	inset = v.source(getInset()),
}

const connection = GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function()
	topbarState.inset(getInset())
end)

function topbarState.destroy(_self: typeof(topbarState))
	connection:Disconnect()
end

return topbarState
