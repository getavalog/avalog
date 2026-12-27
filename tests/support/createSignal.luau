export type FakeSignal = {
	Connect: (self: FakeSignal, listener: (...any) -> ()) -> { Disconnect: (self: any) -> () },
	Wait: (self: FakeSignal) -> ...any,
	fire: (self: FakeSignal, ...any) -> (),
	getConnectionCount: (self: FakeSignal) -> number,
}

--[[
An RBXScriptSignal stand-in that passes tables by reference and runs its listeners before `fire` returns.
]]
const function createSignal(): FakeSignal
	const listeners: { [{}]: (...any) -> () } = {}
	const signal = {} :: FakeSignal

	function signal.Connect(_, listener)
		const key = {}
		listeners[key] = listener
		return {
			Disconnect = function()
				listeners[key] = nil
			end,
		}
	end

	function signal.Wait(_)
		const thread = coroutine.running()
		local connection: any = nil
		connection = signal:Connect(function(...)
			connection:Disconnect()
			task.spawn(thread, ...)
		end)
		return coroutine.yield()
	end

	function signal.fire(_, ...)
		for _, listener in table.clone(listeners) do
			task.spawn(listener, ...)
		end
	end

	function signal.getConnectionCount(_)
		local count = 0
		for _ in listeners do
			count += 1
		end
		return count
	end

	return signal
end

return createSignal
