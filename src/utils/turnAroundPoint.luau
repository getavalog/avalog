--[[
`cframe` turned by `yaw` radians around the vertical axis through `point`.
]]
const function turnAroundPoint(cframe: CFrame, point: Vector3, yaw: number): CFrame
	return CFrame.new(point) * CFrame.Angles(0, yaw, 0) * CFrame.new(-point) * cframe
end

return turnAroundPoint
