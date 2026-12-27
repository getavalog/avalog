local HttpService = game:GetService("HttpService")

local v = require("@packages/vide")

export type Action = {
	text: string,
	variant: ("primary" | "secondary" | "danger" | "warning" | "cosmetic" | "ghost")?,
	onPress: (() -> ())?,
	popOnPress: boolean?,
}

export type Prompt = {
	title: string,
	body: string?,
	bodyOverride: (() -> any)?,
	actions: { Action }?,
}

export type QueuedPrompt = Prompt & {
	guid: string,
}

const promptsState = {
	queue = v.source({}) :: v.Source<{ QueuedPrompt }>,
}

function promptsState.current(): QueuedPrompt?
	return promptsState.queue()[1]
end

--[[
Queues a prompt behind any already waiting. Returns the guid that `pop` takes.
]]
function promptsState.push(prompt: Prompt): string
	const guid = HttpService:GenerateGUID(false)
	const queue = table.clone(promptsState.queue())
	table.insert(queue, {
		guid = guid,
		title = prompt.title,
		body = prompt.body,
		bodyOverride = prompt.bodyOverride,
		actions = prompt.actions,
	})
	promptsState.queue(queue)
	return guid
end

function promptsState.pop(guid: string)
	const queue = {}
	for _, prompt in promptsState.queue() do
		if prompt.guid ~= guid then
			table.insert(queue, prompt)
		end
	end
	promptsState.queue(queue)
end

function promptsState.clear()
	promptsState.queue({})
end

function promptsState.destroy(self: typeof(promptsState))
	promptsState.clear()
end

return promptsState
