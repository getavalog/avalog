const j = require("@devPackages/JestGlobals")
local createFakePlayer = require("../support/createFakePlayer")
local createFakePlayers = require("../support/createFakePlayers")
local mockNet = require("../support/mockNet")
local mockServices = require("../support/mockServices")

const net = mockNet()
const services: { [string]: any } = {}
mockServices(services)

j.describe("avatarLock", function()
	local avatarLock: any
	local first: any
	local second: any

	j.beforeEach(function()
		j.jest.resetModules()
		net.setLocked.fire.mockReset()
		first = createFakePlayer(1)
		second = createFakePlayer(2)
		services.Players = createFakePlayers({ first, second })
		avatarLock = require("@src/avatar/avatarLock") :: any
		avatarLock.start()
		return nil
	end)

	j.it("starts with everyone unlocked", function()
		j.expect(avatarLock.isLocked(first)).toBe(false)
	end)

	j.it("locks and unlocks only the given players, telling them", function()
		avatarLock.lockFor({ first })
		j.expect(avatarLock.isLocked(first)).toBe(true)
		j.expect(avatarLock.isLocked(second)).toBe(false)
		j.expect(net.setLocked.fire.mock.calls).toEqual({ { first, true } })
		avatarLock.unlockFor({ first })
		j.expect(avatarLock.isLocked(first)).toBe(false)
		j.expect(net.setLocked.fire).toHaveBeenLastCalledWith(first, false)
	end)

	j.it("locks everyone, including players who join later", function()
		avatarLock.lock()
		const late = createFakePlayer(3)
		services.Players.join(late)
		for _, player in { first, second, late } do
			j.expect(avatarLock.isLocked(player)).toBe(true)
		end
	end)

	j.it("unlocks everyone, including those locked individually", function()
		avatarLock.lockFor({ first })
		avatarLock.lock()
		avatarLock.unlock()
		const late = createFakePlayer(3)
		services.Players.join(late)
		for _, player in { first, second, late } do
			j.expect(avatarLock.isLocked(player)).toBe(false)
		end
	end)

	j.it("can unlock one player while everyone else stays locked", function()
		avatarLock.lock()
		avatarLock.unlockFor({ first })
		j.expect(avatarLock.isLocked(first)).toBe(false)
		j.expect(avatarLock.isLocked(second)).toBe(true)
	end)

	j.it("ignores players who already left", function()
		services.Players.leave(first)
		avatarLock.lockFor({ first })
		j.expect(avatarLock.isLocked(first)).toBe(false)
		j.expect(net.setLocked.fire).never.toHaveBeenCalled()
	end)

	j.it("forgets a locked player who leaves", function()
		avatarLock.lockFor({ first })
		services.Players.leave(first)
		j.expect(avatarLock.isLocked(first)).toBe(false)
	end)

	j.it("connects once when started twice and disconnects when destroyed", function()
		avatarLock.start()
		j.expect(services.Players.PlayerAdded:getConnectionCount()).toBe(1)
		avatarLock.destroy()
		j.expect(services.Players.PlayerAdded:getConnectionCount()).toBe(0)
		j.expect(services.Players.PlayerRemoving:getConnectionCount()).toBe(0)
	end)
end)
