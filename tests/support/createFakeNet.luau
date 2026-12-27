const j = require("@devPackages/JestGlobals")

const CALLBACK_NAMES = {
	"promptPurchase",
	"updateAvatar",
	"requestCosmetic",
	"requestBackground",
	"reportPurchases",
	"recordMenuOpen",
	"getAppConfig",
	"getPermissions",
	"setLocked",
	"appConfigUpdated",
	"permissionsUpdated",
}

--[[
A stand-in for both generated Zap modules. `callbacks` holds each event's current `setCallback` listener.
]]
const function createFakeNet(): any
	const callbacks: { [string]: (...any) -> ...any } = {}
	const net: { [string]: any } = {
		callbacks = callbacks,
	}
	for _, name in CALLBACK_NAMES do
		net[name] = {
			fire = j.jest.fn(),
			fireAll = j.jest.fn(),
			call = j.jest.fn(),
			setCallback = function(callback: (...any) -> ...any): () -> ()
				callbacks[name] = callback
				return function()
					callbacks[name] = nil
				end
			end,
		}
	end
	return net
end

return createFakeNet
