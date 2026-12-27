local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

type Controls = {
	Enable: (self: Controls) -> (),
	Disable: (self: Controls) -> (),
}

const function getControls(): Controls?
	const playerScripts = Players.LocalPlayer:FindFirstChildOfClass("PlayerScripts")
	const playerModule = playerScripts and playerScripts:FindFirstChild("PlayerModule")
	if playerModule == nil or not playerModule:IsA("ModuleScript") then
		return nil
	end

	const success, controls = pcall(function()
		return (require :: any)(playerModule):GetControls()
	end)
	return if success then controls else nil
end

--[[
Hides every core GUI and the touch controls and disables character movement. Returns a function that restores
them to how they were. Client only.
]]
const function disableCoreUi(): () -> ()
	const enabledCoreGuiTypes: { Enum.CoreGuiType } = {}
	for _, coreGuiType in Enum.CoreGuiType:GetEnumItems() do
		if coreGuiType ~= Enum.CoreGuiType.All and StarterGui:GetCoreGuiEnabled(coreGuiType) then
			table.insert(enabledCoreGuiTypes, coreGuiType)
		end
	end
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)

	const wereTouchControlsEnabled = GuiService.TouchControlsEnabled
	GuiService.TouchControlsEnabled = false

	const controls = getControls()
	if controls ~= nil then
		controls:Disable()
	end

	return function()
		for _, coreGuiType in enabledCoreGuiTypes do
			StarterGui:SetCoreGuiEnabled(coreGuiType, true)
		end
		GuiService.TouchControlsEnabled = wereTouchControlsEnabled
		if controls ~= nil then
			controls:Enable()
		end
	end
end

return disableCoreUi
