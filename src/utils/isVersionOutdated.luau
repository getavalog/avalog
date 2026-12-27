const function parseVersion(version: string): { number }
	const parts = {}
	for part in string.gmatch(version, "%d+") do
		table.insert(parts, tonumber(part) :: number)
	end
	return parts
end

--[[
Compares dotted version numbers (e.g. "0.1.0" < "0.10.0"). Missing parts count as 0.
]]
const function isVersionOutdated(current: string, latest: string): boolean
	const currentParts = parseVersion(current)
	const latestParts = parseVersion(latest)
	for index = 1, math.max(#currentParts, #latestParts) do
		const currentPart = currentParts[index] or 0
		const latestPart = latestParts[index] or 0
		if currentPart ~= latestPart then
			return currentPart < latestPart
		end
	end
	return false
end

return isVersionOutdated
