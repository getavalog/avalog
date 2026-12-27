local avatarBackgrounds = require("@src/avatar/avatarBackgrounds")
local avatarLock = require("@src/avatar/avatarLock")
local avatarSync = require("@src/avatar/avatarSync")
local cosmeticModels = require("@src/avatar/cosmeticModels")
local checkout = require("@src/avatar/checkout")
local salesTracking = require("@src/avatar/salesTracking")
local cloudServer = require("@src/cloud/server")
local salesReporting = require("@src/cloud/salesReporting")
local usageReporting = require("@src/cloud/usageReporting")
local permissionsServer = require("@src/permissions/server")
local playerData = require("@src/playerData")

const server = {
	lock = avatarLock.lock,
	unlock = avatarLock.unlock,
	lockFor = avatarLock.lockFor,
	unlockFor = avatarLock.unlockFor,
	getAvatar = avatarSync.getAvatar,
	setAvatar = avatarSync.setAvatar,
}

function server.start()
	permissionsServer.start()
	playerData.start()
	cloudServer.start()
	usageReporting.start()
	salesReporting.start()
	salesTracking.start()
	avatarLock.start()
	cosmeticModels.start()
	avatarBackgrounds.start()
	avatarSync.start()
	checkout.start()
end

function server.destroy()
	avatarSync.destroy()
	cosmeticModels.destroy()
	avatarBackgrounds.destroy()
	checkout.destroy()
	salesTracking.destroy()
	avatarLock.destroy()
	salesReporting.destroy()
	usageReporting.destroy()
	cloudServer.destroy()
	playerData.destroy()
	permissionsServer.destroy()
end

return server
