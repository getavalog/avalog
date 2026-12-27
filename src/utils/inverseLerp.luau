--[[
Where `value` sits between `min` and `max`, as 0 to 1. The inverse of `math.lerp`.
]]
const function inverseLerp(min: number, max: number, value: number): number
	return (value - min) / (max - min)
end

return inverseLerp
