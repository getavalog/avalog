const function isPartOfCharacter(subject: Instance, character: Model): boolean
	if subject:IsDescendantOf(character) then
		return true
	end
	const humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.SeatPart == subject
end

--[[
Roblox doesn't point the camera at a respawned character while the camera is `Scriptable`. Call this before taking over
the camera, and the returned function before giving it back, to follow the new character if the camera was following the
old one. A subject the game chose itself is left alone.
]]
const function trackCameraSubject(camera: Camera, player: Player): () -> ()
	const previousCharacter = player.Character
	const previousSubject = camera.CameraSubject :: Instance?
	-- Checked now because a respawn destroys the old character, which unparents its descendants
	const wasFollowingCharacter = previousCharacter ~= nil
		and previousSubject ~= nil
		and isPartOfCharacter(previousSubject, previousCharacter)

	return function()
		const character = player.Character
		if
			not wasFollowingCharacter
			or character == nil
			or character == previousCharacter
			or camera.CameraSubject ~= previousSubject
		then
			return
		end

		const humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid ~= nil then
			camera.CameraSubject = humanoid
		end
	end
end

return trackCameraSubject
