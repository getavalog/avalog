const j = require("@devPackages/JestGlobals")
local avalogModule = require("../support/avalogModule")
local createAvatarData = require("../support/createAvatarData")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local mockServices = require("../support/mockServices")
local spyOnWarn = require("../support/spyOnWarn")

const services: { [string]: any } = {}
mockServices(services)

const createStore = j.jest.fn()
j.jest.mock(avalogModule.Parent.skilift, function()
	return { store = createStore }
end)

const function createSession(): any
	const session: { [string]: any } = {
		isLoaded = true,
		badReason = nil,
		waitingThreads = {},
		patch = j.jest.fn(),
		stop = j.jest.fn(),
		userid = j.jest.fn(),
	}

	function session.updated(_, listener: (data: any) -> ())
		session.update = listener
	end

	function session.loaded(_): boolean
		return session.isLoaded
	end

	function session.bad(_): string?
		return session.badReason
	end

	function session.await(_)
		if not session.isLoaded then
			table.insert(session.waitingThreads, coroutine.running())
			coroutine.yield()
		end
	end

	function session.finishLoading()
		session.isLoaded = true
		for _, thread in session.waitingThreads do
			task.spawn(thread)
		end
		table.clear(session.waitingThreads)
	end

	return session
end

j.describe("playerData", function()
	local playerData: any
	local savedAvatar: any
	local config: any
	local session: any
	local load: any
	local player: any
	local warnMock: any

	j.beforeEach(function()
		j.jest.resetModules()
		warnMock = spyOnWarn()
		session = createSession()
		load = j.jest.fn(function()
			return session
		end)
		createStore.mockReset()
		createStore.mockImplementation(function()
			return {
				action = function() end,
				load = load,
			}
		end)
		player = createFakePlayer(1)
		services.Players = createFakePlayers({ player })
		config = require("@src/config") :: any
		savedAvatar = require("@src/playerData/savedAvatar") :: any
		playerData = require("@src/playerData") :: any
		return nil
	end)

	j.afterEach(function()
		playerData.destroy()
		return nil
	end)

	j.it("loads a session for players already here and those who join", function()
		playerData.start()
		services.Players.join(createFakePlayer(2))
		j.expect(load.mock.calls[1][2]).toBe("1")
		j.expect(load.mock.calls[2][2]).toBe("2")
		j.expect(createStore).toHaveBeenCalledTimes(1)
	end)

	j.it("returns a saved avatar", function()
		playerData.start()
		const avatar = createAvatarData({ face = 5 })
		session.update({ avatar = savedAvatar.encode(avatar) })
		j.expect(playerData.getAvatar(player)).toEqual(avatar)
	end)

	j.it("returns nil for a player who hasn't saved one", function()
		playerData.start()
		session.update({})
		j.expect(playerData.getAvatar(player)).toBeNil()
	end)

	j.it("returns nil for a saved avatar that can't be decoded", function()
		playerData.start()
		session.update({ avatar = {} })
		j.expect(playerData.getAvatar(player)).toBeNil()
		j.expect(warnMock).toHaveBeenCalledTimes(1)
	end)

	j.it("waits for a session that's still loading", function()
		session.isLoaded = false
		playerData.start()
		local avatar: any = nil
		task.spawn(function()
			avatar = playerData.getAvatar(player)
		end)
		j.expect(avatar).toBeNil()
		session.update({ avatar = savedAvatar.encode(createAvatarData({ face = 5 })) })
		session.finishLoading()
		j.expect(avatar.face).toBe(5)
	end)

	j.it("returns nil when the player leaves while loading", function()
		session.isLoaded = false
		playerData.start()
		local avatar: any = "pending"
		task.spawn(function()
			avatar = playerData.getAvatar(player)
		end)
		services.Players.leave(player)
		session.update({ avatar = savedAvatar.encode(createAvatarData()) })
		session.finishLoading()
		j.expect(avatar).toBeNil()
	end)

	j.it("saves an avatar in its JSON shape", function()
		playerData.start()
		const avatar = createAvatarData({ face = 5 })
		playerData.setAvatar(player, avatar)
		j.expect(session.patch.mock.calls[1][3]).toEqual(savedAvatar.encode(avatar))
	end)

	j.it("warns when a save throws, but keeps the avatar for this server", function()
		playerData.start()
		session.patch.mockImplementation(function()
			error("schema failed")
		end)
		playerData.setAvatar(player, createAvatarData({ face = 5 }))
		j.expect(warnMock).toHaveBeenCalledTimes(1)
		j.expect(playerData.getAvatar(player).face).toBe(5)
	end)

	j.it("warns on every load and save of a failed session, and doesn't save to it", function()
		playerData.start()
		session.badReason = "DataStore failed"
		j.expect(playerData.getAvatar(player)).toBeNil()
		j.expect(warnMock).toHaveBeenCalledTimes(1)
		playerData.setAvatar(player, createAvatarData({ face = 5 }))
		j.expect(warnMock).toHaveBeenCalledTimes(2)
		j.expect(session.patch).never.toHaveBeenCalled()
		j.expect(playerData.getAvatar(player).face).toBe(5)
	end)

	j.it("ends the session of a player who leaves and forgets their avatar", function()
		playerData.start()
		playerData.setAvatar(player, createAvatarData())
		services.Players.leave(player)
		j.expect(session.stop).toHaveBeenCalledTimes(1)
		j.expect(playerData.getAvatar(player)).toBeNil()
		playerData.setAvatar(player, createAvatarData())
		j.expect(playerData.getAvatar(player)).toBeNil()
	end)

	j.it("warns once and works without saving when the DataStore can't be opened", function()
		createStore.mockImplementation(function()
			error("You must publish this place")
		end)
		playerData.start()
		services.Players.join(createFakePlayer(2))
		j.expect(createStore).toHaveBeenCalledTimes(1)
		j.expect(warnMock).toHaveBeenCalledTimes(1)
		playerData.setAvatar(player, createAvatarData({ face = 5 }))
		j.expect(playerData.getAvatar(player).face).toBe(5)
	end)

	j.it("keeps avatars only for the session when persistence is off", function()
		config.persistenceEnabled = false
		playerData.start()
		j.expect(createStore).never.toHaveBeenCalled()
		playerData.setAvatar(player, createAvatarData({ face = 5 }))
		j.expect(playerData.getAvatar(player).face).toBe(5)
		services.Players.leave(player)
		j.expect(playerData.getAvatar(player)).toBeNil()
	end)

	j.it("doesn't let callers change the avatar it keeps", function()
		config.persistenceEnabled = false
		playerData.start()
		const avatar = createAvatarData({ face = 5 })
		playerData.setAvatar(player, avatar)
		avatar.face = 6
		playerData.getAvatar(player).face = 7
		j.expect(playerData.getAvatar(player).face).toBe(5)
	end)

	j.it("starts once, and ends every session when destroyed", function()
		playerData.start()
		playerData.start()
		j.expect(load).toHaveBeenCalledTimes(1)
		playerData.destroy()
		j.expect(session.stop).toHaveBeenCalledTimes(1)
		j.expect(services.Players.PlayerAdded:getConnectionCount()).toBe(0)
	end)
end)
