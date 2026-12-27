local createSignal = require("./createSignal")

const function createFakePlayer(userId: number, properties: { [string]: any }?): any
	const attributes: { [string]: any } = {}
	const player: { [string]: any } = {
		Name = `Player{userId}`,
		UserId = userId,
		Parent = {},
		HasRobloxSubscription = false,
		CharacterAdded = createSignal(),
		CharacterAppearanceLoaded = createSignal(),
	}

	function player.GetAttribute(_, name: string): any
		return attributes[name]
	end

	function player.SetAttribute(_, name: string, value: any)
		attributes[name] = value
	end

	function player.HasAppearanceLoaded(_): boolean
		return false
	end

	function player.IsInGroupAsync(_, _groupId: number): boolean
		return false
	end

	for name, value in properties or {} do
		player[name] = value
	end
	return player
end

return createFakePlayer
