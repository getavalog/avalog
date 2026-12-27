--[[
Copies a value, cloning every nested table. Non-table values are returned as-is.
]]
const function deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end

	const copy = table.clone(value :: any)
	for key, nested in copy do
		if type(nested) == "table" then
			copy[key] = deepCopy(nested)
		end
	end

	return copy :: any
end

return deepCopy
