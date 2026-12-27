const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createFakePlayer = require("../support/createFakePlayer")
local createFakeRunService = require("../support/createFakeRunService")
local mockServices = require("../support/mockServices")

const services: { [string]: any } = {}
mockServices(services)

const CLIENT_METHODS = {
	"isOpen",
	"isLocked",
	"setOpen",
	"toggleOpen",
	"setSearch",
	"setCategory",
	"promptPurchaseOutfit",
}
const SERVER_METHODS = {
	"lock",
	"unlock",
	"lockFor",
	"unlockFor",
	"getAvatar",
	"setAvatar",
}

const function createLoader(methodNames: { string }): any
	const loader: { [string]: any } = {
		start = j.jest.fn(),
		destroy = j.jest.fn(),
	}
	for _, methodName in methodNames do
		loader[methodName] = j.jest.fn()
	end
	return loader
end

const client = createLoader({
	"open",
	"isLocked",
	"setOpen",
	"toggleOpen",
	"setSearch",
	"setCategory",
	"promptPurchaseOutfit",
})
const server = createLoader(SERVER_METHODS)
local clientLoadCount = 0
local serverLoadCount = 0
j.jest.mock(avalogModule.loader.client, function()
	clientLoadCount += 1
	return client
end)
j.jest.mock(avalogModule.loader.server, function()
	serverLoadCount += 1
	return server
end)

const function loadAvalog(realm: "client" | "server"): any
	j.jest.resetModules()
	clientLoadCount = 0
	serverLoadCount = 0
	services.RunService = createFakeRunService({
		IsClient = realm == "client",
		IsServer = realm == "server",
	})
	return require("@src") :: any
end

j.describe("Avalog", function()
	j.beforeEach(function()
		for _, loader in { client, server } do
			for _, method in loader do
				method.mockReset()
			end
		end
		return nil
	end)

	j.it("only requires the current realm's loader", function()
		loadAvalog("client")
		j.expect(clientLoadCount).toBe(1)
		j.expect(serverLoadCount).toBe(0)
		loadAvalog("server")
		j.expect(clientLoadCount).toBe(0)
		j.expect(serverLoadCount).toBe(1)
	end)

	j.it("starts and stops the current realm", function()
		for _, realm in { "client" :: "client", "server" :: "server" } do
			const Avalog = loadAvalog(realm)
			Avalog:start()
			Avalog:destroy()
		end
		for _, loader in { client, server } do
			j.expect(loader.start).toHaveBeenCalledTimes(1)
			j.expect(loader.destroy).toHaveBeenCalledTimes(1)
		end
	end)

	j.it("errors for a method from the other realm", function()
		const onServer = loadAvalog("server")
		for _, methodName in CLIENT_METHODS do
			j.expect(function()
				onServer[methodName](onServer)
			end).toThrow(`{methodName} can only be called on the client`)
		end
		const onClient = loadAvalog("client")
		for _, methodName in SERVER_METHODS do
			j.expect(function()
				onClient[methodName](onClient)
			end).toThrow(`{methodName} can only be called on the server`)
		end
	end)

	j.it("forwards client methods", function()
		const Avalog = loadAvalog("client")
		client.open.mockReturnValue(true)
		client.isLocked.mockReturnValue(false)
		j.expect(Avalog:isOpen()).toBe(true)
		j.expect(Avalog:isLocked()).toBe(false)
		Avalog:setOpen(true)
		j.expect(client.setOpen).toHaveBeenCalledWith(true)
		Avalog:toggleOpen()
		j.expect(client.toggleOpen).toHaveBeenCalledTimes(1)
		Avalog:setSearch("hat", { sort = "favorites" })
		j.expect(client.setSearch).toHaveBeenCalledWith("hat", { sort = "favorites" })
		Avalog:setCategory("clothing", "pants")
		j.expect(client.setCategory).toHaveBeenCalledWith("clothing", "pants")
		Avalog:promptPurchaseOutfit()
		j.expect(client.promptPurchaseOutfit).toHaveBeenCalledTimes(1)
	end)

	j.it("forwards server methods", function()
		const Avalog = loadAvalog("server")
		const player = createFakePlayer(1)
		const avatar = {}
		server.getAvatar.mockReturnValue(avatar)
		j.expect(Avalog:getAvatar(player)).toBe(avatar)
		Avalog:setAvatar(player, avatar)
		j.expect(server.setAvatar).toHaveBeenCalledWith(player, avatar)
		Avalog:lock()
		Avalog:unlock()
		Avalog:lockFor({ player })
		Avalog:unlockFor({ player })
		for _, methodName in { "lock", "unlock", "lockFor", "unlockFor" } do
			j.expect(server[methodName]).toHaveBeenCalledTimes(1)
		end
		j.expect(server.lockFor).toHaveBeenCalledWith({ player })
	end)
end)
