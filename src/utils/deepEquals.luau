--[[
Compares two values, recursing into tables. Both tables must have the same keys.
]]
const function deepEquals(first: any, second: any): boolean
	if first == second then
		return true
	end
	if type(first) ~= "table" or type(second) ~= "table" then
		return false
	end

	for key, value in first do
		if not deepEquals(value, second[key]) then
			return false
		end
	end
	for key in second do
		if first[key] == nil then
			return false
		end
	end

	return true
end

return deepEquals
