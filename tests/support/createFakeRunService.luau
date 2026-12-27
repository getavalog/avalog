--[[
A RunService stand-in for a live client and server, with `overrides` changing what each method returns.
]]
const function createFakeRunService(overrides: { [string]: boolean }?): any
	const answers: { [string]: boolean } = {
		IsStudio = false,
		IsRunning = true,
		IsClient = true,
		IsServer = true,
	}
	for name, answer in overrides or {} do
		answers[name] = answer
	end

	const runService: { [string]: any } = {
		Heartbeat = game:GetService("RunService").Heartbeat,
	}
	for name in answers do
		runService[name] = function()
			return answers[name]
		end
	end
	return runService
end

return createFakeRunService
