const j = require("@devPackages/JestGlobals")
local trackCameraSubject = require("@src/utils/trackCameraSubject")
local createFakePlayer = require("../support/createFakePlayer")

const function createCharacter(): (Model, Humanoid)
	const character = Instance.new("Model")
	const humanoid = Instance.new("Humanoid")
	humanoid.Parent = character
	return character, humanoid
end

j.describe("trackCameraSubject", function()
	local camera: Camera
	local player: any
	local firstHumanoid: Humanoid

	const function respawn(): Humanoid
		const character, humanoid = createCharacter()
		player.Character:Destroy()
		player.Character = character
		return humanoid
	end

	j.beforeEach(function()
		const character, humanoid = createCharacter()
		firstHumanoid = humanoid
		player = createFakePlayer(1, { Character = character })
		camera = Instance.new("Camera")
		camera.CameraSubject = humanoid
		return nil
	end)

	j.it("follows the new humanoid after a respawn", function()
		const followRespawnedCharacter = trackCameraSubject(camera, player)
		const humanoid = respawn()
		followRespawnedCharacter()
		j.expect(camera.CameraSubject).toBe(humanoid)
	end)

	j.it("follows the latest humanoid after several respawns", function()
		const followRespawnedCharacter = trackCameraSubject(camera, player)
		respawn()
		const humanoid = respawn()
		followRespawnedCharacter()
		j.expect(camera.CameraSubject).toBe(humanoid)
	end)

	j.it("stops following the seat the old character sat in", function()
		const character = player.Character
		const root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Parent = character
		character.PrimaryPart = root
		const seat = Instance.new("VehicleSeat")
		seat.Anchored = true
		seat.Parent = workspace
		character.Parent = workspace
		seat:Sit(firstHumanoid)
		j.expect(firstHumanoid.SeatPart).toBe(seat)

		camera.CameraSubject = seat
		const followRespawnedCharacter = trackCameraSubject(camera, player)
		const humanoid = respawn()
		followRespawnedCharacter()
		seat:Destroy()
		j.expect(camera.CameraSubject).toBe(humanoid)
	end)

	j.it("leaves the subject alone without a respawn", function()
		trackCameraSubject(camera, player)()
		j.expect(camera.CameraSubject).toBe(firstHumanoid)
	end)

	j.it("leaves a subject that was never the character's", function()
		const spectatedPart = Instance.new("Part")
		camera.CameraSubject = spectatedPart
		const followRespawnedCharacter = trackCameraSubject(camera, player)
		respawn()
		followRespawnedCharacter()
		j.expect(camera.CameraSubject).toBe(spectatedPart)
	end)

	j.it("leaves a subject the game set meanwhile", function()
		const followRespawnedCharacter = trackCameraSubject(camera, player)
		respawn()
		const spectatedPart = Instance.new("Part")
		camera.CameraSubject = spectatedPart
		followRespawnedCharacter()
		j.expect(camera.CameraSubject).toBe(spectatedPart)
	end)

	j.it("does nothing while the character is missing", function()
		const followRespawnedCharacter = trackCameraSubject(camera, player)
		player.Character = nil
		followRespawnedCharacter()
		j.expect(camera.CameraSubject).toBe(firstHumanoid)
	end)

	j.it("does nothing while the new character has no humanoid", function()
		const followRespawnedCharacter = trackCameraSubject(camera, player)
		player.Character = Instance.new("Model")
		followRespawnedCharacter()
		j.expect(camera.CameraSubject).toBe(firstHumanoid)
	end)
end)
