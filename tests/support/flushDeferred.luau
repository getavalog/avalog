const RunService = game:GetService("RunService")

--[[
Yields until deferred threads, and those they defer, have run. Unlike `task.wait`, works with fake timers.
Waits on a real engine event, since the engine drops `task.defer` calls that are chained too deeply.
]]
const function flushDeferred()
	for _ = 1, 2 do
		RunService.Heartbeat:Wait()
	end
end

return flushDeferred
