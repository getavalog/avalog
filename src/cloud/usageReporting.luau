--[[
Records usage on the server and posts it to avalog-cloud's usage endpoint every 15 minutes and on shutdown. Totals only
grow; each report sends what they gained since the last successful report, so a failed report is covered by the next
one. Time still running (players in the server, menus open) is counted up to each report. Unique counts are players
seen for the first time in this server.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local constants = require("@src/constants")
local isAnalyticsEnabled = require("@src/cloud/isAnalyticsEnabled")
local net = require("@net/server")

type Totals = {
	avalogSessions: number,
	avalogTime: number,
	playSessions: number,
	playTime: number,
	uniqueSessions: number,
	uniqueAvalogSessions: number,
}

const USAGE_PATH = "/api/usage"
const REPORT_INTERVAL_SECONDS = 15 * 60
const MENU_OPEN_COOLDOWN_SECONDS = 1

const playTimeCheckpoints: { [Player]: number } = {}
const avalogTimeCheckpoints: { [Player]: number } = {}
const lastMenuOpenTimes: { [Player]: number } = {}
const sessionUserIds: { [number]: true } = {}
const avalogSessionUserIds: { [number]: true } = {}

local isStarted = false
local isShutdownBound = false
local reportThread: thread? = nil
local connections: { RBXScriptConnection } = {}
local disconnectRecordMenuOpen: (() -> ())? = nil

const function createTotals(): Totals
	return {
		avalogSessions = 0,
		avalogTime = 0,
		playSessions = 0,
		playTime = 0,
		uniqueSessions = 0,
		uniqueAvalogSessions = 0,
	}
end

local totals = createTotals()
local reportedTotals = createTotals()

const function accrueRunningTime()
	const now = os.clock()
	for player, checkpoint in playTimeCheckpoints do
		totals.playTime += now - checkpoint
		playTimeCheckpoints[player] = now
	end
	for player, checkpoint in avalogTimeCheckpoints do
		totals.avalogTime += now - checkpoint
		avalogTimeCheckpoints[player] = now
	end
end

const function recordMenuOpen(player: Player, isOpen: boolean)
	const checkpoint = avalogTimeCheckpoints[player]
	if isOpen and checkpoint == nil and playTimeCheckpoints[player] ~= nil then
		const now = os.clock()
		const lastMenuOpenTime = lastMenuOpenTimes[player]
		if lastMenuOpenTime ~= nil and now - lastMenuOpenTime < MENU_OPEN_COOLDOWN_SECONDS then
			return
		end
		lastMenuOpenTimes[player] = now
		totals.avalogSessions += 1
		if avalogSessionUserIds[player.UserId] == nil then
			avalogSessionUserIds[player.UserId] = true
			totals.uniqueAvalogSessions += 1
		end
		avalogTimeCheckpoints[player] = now
	elseif not isOpen and checkpoint ~= nil then
		totals.avalogTime += os.clock() - checkpoint
		avalogTimeCheckpoints[player] = nil
	end
end

const function startPlaySession(player: Player)
	if playTimeCheckpoints[player] ~= nil then
		return
	end
	totals.playSessions += 1
	if sessionUserIds[player.UserId] == nil then
		sessionUserIds[player.UserId] = true
		totals.uniqueSessions += 1
	end
	playTimeCheckpoints[player] = os.clock()
end

const function endPlaySession(player: Player)
	recordMenuOpen(player, false)
	const checkpoint = playTimeCheckpoints[player]
	if checkpoint ~= nil then
		totals.playTime += os.clock() - checkpoint
		playTimeCheckpoints[player] = nil
	end
	lastMenuOpenTimes[player] = nil
end

--[[
Posts what the totals gained since the last successful report. Yields.
]]
const function report()
	accrueRunningTime()
	const reportingTotals = table.clone(totals)
	if
		reportingTotals.playSessions == reportedTotals.playSessions
		and reportingTotals.playTime < reportedTotals.playTime + 1
	then
		return
	end

	const body = HttpService:JSONEncode({
		avalogVersion = constants.currentVersion,
		experienceId = tostring(game.GameId),
		jobId = game.JobId,
		avalogSessions = reportingTotals.avalogSessions - reportedTotals.avalogSessions,
		avalogTime = math.floor(reportingTotals.avalogTime - reportedTotals.avalogTime),
		playSessions = reportingTotals.playSessions - reportedTotals.playSessions,
		playTime = math.floor(reportingTotals.playTime - reportedTotals.playTime),
		uniqueSessions = reportingTotals.uniqueSessions - reportedTotals.uniqueSessions,
		uniqueAvalogSessions = reportingTotals.uniqueAvalogSessions - reportedTotals.uniqueAvalogSessions,
	})
	const success, result = pcall(function()
		return HttpService:PostAsync(
			constants.cloud.baseUrl .. USAGE_PATH,
			body,
			Enum.HttpContentType.ApplicationJson,
			false
		)
	end)
	if not success then
		warn("Couldn't send Avalog usage:", result)
		return
	end
	reportedTotals = reportingTotals
end

const usageReporting = {}

function usageReporting.start()
	if isStarted or not isAnalyticsEnabled() then
		return
	end
	isStarted = true

	disconnectRecordMenuOpen = net.recordMenuOpen.setCallback(recordMenuOpen)
	table.insert(connections, Players.PlayerAdded:Connect(startPlaySession))
	table.insert(connections, Players.PlayerRemoving:Connect(endPlaySession))
	for _, player in Players:GetPlayers() do
		startPlaySession(player)
	end

	reportThread = task.spawn(function()
		while true do
			task.wait(REPORT_INTERVAL_SECONDS)
			report()
		end
	end)

	if not isShutdownBound then
		isShutdownBound = true
		-- BindToClose can't be unbound, so it checks whether reporting is still running.
		game:BindToClose(function()
			if not isStarted then
				return
			end
			for _, player in Players:GetPlayers() do
				endPlaySession(player)
			end
			report()
		end)
	end
end

function usageReporting.destroy()
	if not isStarted then
		return
	end
	isStarted = false

	if reportThread ~= nil then
		task.cancel(reportThread)
		reportThread = nil
	end
	if disconnectRecordMenuOpen ~= nil then
		disconnectRecordMenuOpen()
		disconnectRecordMenuOpen = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(playTimeCheckpoints)
	table.clear(avalogTimeCheckpoints)
	table.clear(lastMenuOpenTimes)
	table.clear(sessionUserIds)
	table.clear(avalogSessionUserIds)
	totals = createTotals()
	reportedTotals = createTotals()
end

return usageReporting
