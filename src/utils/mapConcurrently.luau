const function mapConcurrently<T, U>(values: { T }, transform: (T) -> U): { U }
	const results: { U } = {}
	local remaining = #values
	if remaining == 0 then
		return results
	end

	const thread = coroutine.running()
	-- Transforms that don't yield return straight away, so every one can finish before this thread waits
	local isWaiting = false
	for index, value in values do
		task.spawn(function()
			const success, result = pcall(function()
				return transform(value)
			end)
			if success then
				results[index] = result
			else
				warn("A concurrent transform failed:", result)
			end
			remaining -= 1
			if remaining == 0 and isWaiting then
				task.spawn(thread)
			end
		end)
	end

	if remaining > 0 then
		isWaiting = true
		coroutine.yield()
	end
	return results
end

return mapConcurrently
