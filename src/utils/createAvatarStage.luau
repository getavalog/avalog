local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local backgroundPreviews = require("@src/avatar/backgroundPreviews")
local cosmeticPreviewModels = require("@src/avatar/cosmeticPreviewModels")
local constants = require("@src/constants")
local HumanoidDescriber = require("./HumanoidDescriber")
local cloneCharacter = require("./cloneCharacter")
local createStageModel = require("./createStageModel")
local deepEquals = require("./deepEquals")
local getWornCosmetics = require("./getWornCosmetics")
local trackCameraSubject = require("./trackCameraSubject")
local turnAroundPoint = require("./turnAroundPoint")

const RENDER_STEP_NAME = "AvalogAvatarStage"
const CLONE_PIVOT = CFrame.new(constants.avatarStage.position)
-- The unturned clone faces -Z, so the camera stands on that side looking toward +Z
const CAMERA_ROTATION = CFrame.lookAt(Vector3.zero, Vector3.zAxis)

type Bounds = {
	center: Vector3,
	size: Vector3,
}

type StageModel = createStageModel.StageModel

export type AvatarStage = {
	--[[
	Dresses the clone as `avatar` describes, or leaves it as it is while `avatar` is nil. Doesn't yield.
	]]
	setAvatar: (avatar: HumanoidDescriber.Data?) -> (),
	destroy: () -> (),
}

--[[
The models of the cosmetics `data` wears that have arrived. The rest are requested, and left off until they arrive.
]]
const function findCosmeticModels(data: HumanoidDescriber.Data): { Instance }
	const accessories: { Instance } = {}
	for _, cosmetic in getWornCosmetics(data) do
		const accessory = cosmeticPreviewModels.find(cosmetic.id)
		if accessory ~= nil then
			table.insert(accessories, accessory)
		end
	end
	return accessories
end

--[[
`data` without its background, which the stage draws behind the clone instead of dressing it
]]
const function withoutBackground(data: HumanoidDescriber.Data): HumanoidDescriber.Data
	const outfit = table.clone(data)
	outfit.background = nil
	return outfit
end

--[[
Places the camera so the bounds appear centered in `viewArea`, filling `constants.avatarStage.avatarFillRatio` of it.
Roblox has no lens shift, so the camera is moved sideways rather than aimed, which keeps the avatar facing it head-on.
Returns whether the camera was placed.
]]
const function frameBounds(camera: Camera, viewArea: GuiObject, bounds: Bounds): boolean
	const areaSize = viewArea.AbsoluteSize
	const viewportHeight = camera.ViewportSize.Y
	if areaSize.X <= 0 or areaSize.Y <= 0 or viewportHeight <= 0 then
		return false
	end

	const fill = constants.avatarStage.avatarFillRatio
	const halfFieldOfViewTangent = math.tan(math.rad(camera.FieldOfView) / 2)
	const studsPerPixelNeeded = math.max(bounds.size.Y / (fill * areaSize.Y), bounds.size.X / (fill * areaSize.X))
	-- Depth to the front of the bounds, plus half their depth to reach the center
	const depth = studsPerPixelNeeded * viewportHeight / (2 * halfFieldOfViewTangent) + bounds.size.Z / 2

	-- ScreenPointToRay accounts for the GUI inset, matching AbsolutePosition
	const areaCenter = viewArea.AbsolutePosition + areaSize / 2
	const ray = camera:ScreenPointToRay(areaCenter.X, areaCenter.Y)
	const localDirection = camera.CFrame:VectorToObjectSpace(ray.Direction.Unit)
	if localDirection.Z >= 0 then
		return false
	end

	const offset = CAMERA_ROTATION:VectorToWorldSpace(localDirection * (depth / -localDirection.Z))
	camera.CFrame = CAMERA_ROTATION + (bounds.center - offset)
	return true
end

--[[
The scale at which the stage covers every ray through `viewArea`'s corners, so the cove's edges never show, with the
camera and `lightPosition` (in stage space) inside the box. The stage stands at `stage`, facing the camera from +Z. Each corner ray needs the cove wide and
tall enough where it meets the wall, and the floor deep enough where it meets the floor.
]]
const function findStageScale(
	camera: Camera,
	viewArea: GuiObject,
	stage: CFrame,
	stageModel: StageModel,
	lightPosition: Vector3
): number
	const wallDepth = stageModel.coveMax.Z
	const floorFrontDepth = -stageModel.coveMin.Z
	const cameraPosition = stage:PointToObjectSpace(camera.CFrame.Position)
	local scale = 1

	const function requireScale(needed: number, perScale: number)
		if perScale > 0 then
			scale = math.max(scale, needed / perScale)
		elseif needed > 0 then
			scale = math.huge
		end
	end

	for _, position in { cameraPosition, lightPosition } do
		for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
			const offset = position:Dot(axis)
			requireScale(offset, stageModel.interiorMax:Dot(axis))
			requireScale(-offset, -stageModel.interiorMin:Dot(axis))
		end
	end

	const areaPosition = viewArea.AbsolutePosition
	const areaSize = viewArea.AbsoluteSize
	for _, corner in { Vector2.zero, Vector2.xAxis, Vector2.yAxis, Vector2.one } do
		const screenPoint = areaPosition + areaSize * corner
		const direction = stage:VectorToObjectSpace(camera:ScreenPointToRay(screenPoint.X, screenPoint.Y).Direction)
		if direction.Z <= 0 then
			continue
		end
		const sideSlope = direction.X / direction.Z
		const riseSlope = direction.Y / direction.Z

		-- At the wall, x = sideAtStage + sideSlope * wallDepth * scale, which has to stay between the cove's sides
		const sideAtStage = cameraPosition.X - sideSlope * cameraPosition.Z
		requireScale(sideAtStage, stageModel.coveMax.X - sideSlope * wallDepth)
		requireScale(-sideAtStage, sideSlope * wallDepth - stageModel.coveMin.X)
		requireScale(cameraPosition.Y - riseSlope * cameraPosition.Z, stageModel.coveMax.Y - riseSlope * wallDepth)

		if riseSlope < 0 and cameraPosition.Y > 0 then
			const floorHitDepth = cameraPosition.Z + cameraPosition.Y / -riseSlope
			const floorHitSide = cameraPosition.X + sideSlope * (floorHitDepth - cameraPosition.Z)
			requireScale(-floorHitDepth, floorFrontDepth)
			requireScale(floorHitSide, stageModel.coveMax.X)
			requireScale(-floorHitSide, -stageModel.coveMin.X)
		end
	end

	return math.min(scale * constants.avatarStage.scaleMargin, constants.avatarStage.maxScale)
end

--[[
Stands the stage under the bounds, facing the camera, and scales it to fill `viewArea`. The light
keeps its full range and is placed by the avatar's height instead of the stage's scale, so zooming out for a large avatar
doesn't leave it out of reach, up to `constants.avatarStage.maxLightDistance` away.
]]
const function placeStage(camera: Camera, viewArea: GuiObject, bounds: Bounds, stageModel: StageModel)
	const stage = CFrame.new(bounds.center - Vector3.yAxis * (bounds.size.Y / 2))
	const lightScale = math.min(
		bounds.size.Y / constants.avatarStage.referenceAvatarHeight,
		constants.avatarStage.maxLightDistance / constants.avatarStage.lightOffset.Magnitude
	)
	const lightPosition = constants.avatarStage.lightOffset * lightScale
	const scale = findStageScale(camera, viewArea, stage, stageModel, lightPosition)
	const model = stageModel.model

	if math.abs(scale - model:GetScale()) > scale * 0.01 then
		model:ScaleTo(scale)
	end
	model:PivotTo(stage)

	stageModel.lightAttachment.WorldCFrame = stage * CFrame.lookAt(lightPosition, Vector3.yAxis * (bounds.size.Y / 2))
end

--[[
Shows a still clone of the local character at `constants.avatarStage.position` and takes over the camera so the clone
appears inside `viewArea`, turning the clone by `getAvatarYaw()` radians around its center (read every frame) while the
camera, stage and lights stay put. The clone is refreshed on
respawn and keeps the avatar set with `setAvatar`. Once its mesh loads, the clone stands in the stage from
`createStageModel`: the worn background on a cove (a fallback image when none is worn or until the server has loaded it),
inside a thick box with its own lights, so the game's lighting stays out. Destroying the stage removes both and restores the camera.
]]
const function createAvatarStage(viewArea: GuiObject, getAvatarYaw: (() -> number)?): AvatarStage
	const player = Players.LocalPlayer
	const camera = workspace.CurrentCamera
	if player == nil or camera == nil then
		return {
			setAvatar = function() end,
			destroy = function() end,
		}
	end

	const previousCameraType = camera.CameraType
	const previousCameraCFrame = camera.CFrame
	const previousFieldOfView = camera.FieldOfView
	const followRespawnedCharacter = trackCameraSubject(camera, player)

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = constants.avatarStage.fieldOfView

	local model: Model? = nil
	local turnedModel: Model? = nil
	local turnedPivot: CFrame? = nil
	-- Of the unturned clone, so the camera framing doesn't move as it turns
	local bounds: Bounds = {
		center = constants.avatarStage.position,
		size = Vector3.new(4, 5, 1),
	}
	-- Bumped on every refresh, so a slow WaitForChild from an older character doesn't replace a newer clone
	local generation = 0

	local avatarData: HumanoidDescriber.Data? = nil
	-- What the clone is wearing, to skip reapplying an unchanged description
	local cloneData: HumanoidDescriber.Data? = nil
	local cloneCosmeticModels: { Instance } = {}
	-- Applies run one at a time, so a burst of edits (like a slider drag) becomes a few applies instead of a queue
	local isApplying = false

	local stageModel: StageModel? = nil
	local isDestroyed = false

	const function updateBackground()
		const shownStage = stageModel
		if shownStage == nil then
			return
		end
		const assetId = if avatarData ~= nil then avatarData.background else nil
		shownStage.setBackground(if assetId ~= nil and assetId > 0 then backgroundPreviews.find(assetId) else nil)
	end

	task.spawn(function()
		const success, result = pcall(createStageModel)
		if not success then
			warn("Couldn't build the avatar stage, so backgrounds won't show:", result)
			return
		end
		if isDestroyed then
			result.model:Destroy()
			return
		end
		stageModel = result
		updateBackground()
		result.model.Parent = workspace
	end)

	const function updateBounds(clone: Model)
		const boundsCFrame, boundsSize = clone:GetBoundingBox()
		bounds = {
			center = CLONE_PIVOT * clone:GetPivot():PointToObjectSpace(boundsCFrame.Position),
			size = boundsSize,
		}
	end

	--[[
	Brings the clone in line with `avatarData`, then again for any change made meanwhile. Yields.
	]]
	const function reconcile()
		if isApplying then
			return
		end
		isApplying = true

		while true do
			const clone = model
			const avatar = avatarData
			const data = if avatar ~= nil then withoutBackground(avatar) else nil
			const humanoid = if clone ~= nil then clone:FindFirstChildOfClass("Humanoid") else nil
			if clone == nil or humanoid == nil or data == nil then
				break
			end
			const cosmeticModels = findCosmeticModels(data)
			if deepEquals(data, cloneData) and deepEquals(cosmeticModels, cloneCosmeticModels) then
				break
			end

			const description = HumanoidDescriber.createDescription(data, cosmeticModels)

			-- ApplyDescription only changes what differs from the clone's current description, where
			-- ApplyDescriptionReset rebuilds the whole body, which flickers. But ApplyDescription leaves classic clothing
			-- on the clone unchanged, so that still needs a reset. Both are allowed on the client because the clone is local.
			const wornData = cloneData
			const needsReset = wornData == nil or not deepEquals(data.clothing, wornData.clothing)
			const success, err = pcall(function()
				if needsReset then
					humanoid:ApplyDescriptionReset(description)
				else
					humanoid:ApplyDescription(description)
				end
			end)
			if not success then
				warn("Couldn't dress the avatar stage clone:", err)
				break
			end

			-- A respawn may have replaced the clone meanwhile, and the next pass dresses the new one
			if model == clone then
				cloneData = data
				cloneCosmeticModels = cosmeticModels
				updateBounds(clone)
			end
		end

		isApplying = false
	end

	const function removeModel()
		if model ~= nil then
			model:Destroy()
			model = nil
		end
	end

	const function show(character: Model)
		generation += 1
		const showGeneration = generation

		const root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		if root == nil or showGeneration ~= generation then
			return
		end

		removeModel()

		const clone = cloneCharacter(character)
		clone.Name = "AvalogAvatar"

		const cloneRoot = clone:FindFirstChild("HumanoidRootPart") :: BasePart?
		if cloneRoot ~= nil then
			cloneRoot.Anchored = true
		end

		const humanoid = clone:FindFirstChildOfClass("Humanoid")
		if humanoid ~= nil then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end

		clone:PivotTo(CLONE_PIVOT)
		clone.Parent = workspace
		model = clone
		updateBounds(clone)

		-- Left nil so the first apply is a reset. The clone's accessories were copied rather than added by a
		-- description, so ApplyDescription doesn't know to take them off.
		cloneData = nil
		cloneCosmeticModels = {}
		reconcile()
	end

	const connections = {
		player.CharacterAdded:Connect(show),
		-- Accessories and clothing can arrive after CharacterAdded
		player.CharacterAppearanceLoaded:Connect(show),
	}
	if player.Character ~= nil then
		task.spawn(show, player.Character)
	end
	const disconnectModelAdded = cosmeticPreviewModels.onModelAdded(function()
		task.spawn(reconcile)
	end)
	const disconnectBackgroundAdded = backgroundPreviews.onBackgroundAdded(updateBackground)

	-- Runs every frame, after the default camera, so game camera scripts can't pull the camera away
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = constants.avatarStage.fieldOfView

		const clone = model
		if clone ~= nil then
			const yaw = if getAvatarYaw ~= nil then getAvatarYaw() else 0
			const pivot = turnAroundPoint(CLONE_PIVOT, bounds.center, yaw)
			if clone ~= turnedModel or pivot ~= turnedPivot then
				clone:PivotTo(pivot)
				turnedModel = clone
				turnedPivot = pivot
			end
		end

		const isFramed = frameBounds(camera, viewArea, bounds)
		const shownStage = stageModel
		if isFramed and shownStage ~= nil then
			placeStage(camera, viewArea, bounds, shownStage)
		end
	end)

	return {
		setAvatar = function(avatar)
			avatarData = avatar
			updateBackground()
			task.spawn(reconcile)
		end,
		destroy = function()
			RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
			for _, connection in connections do
				connection:Disconnect()
			end
			disconnectModelAdded()
			disconnectBackgroundAdded()
			generation += 1
			removeModel()
			isDestroyed = true
			if stageModel ~= nil then
				stageModel.model:Destroy()
				stageModel = nil
			end

			followRespawnedCharacter()
			camera.CameraType = previousCameraType
			camera.FieldOfView = previousFieldOfView
			camera.CFrame = previousCameraCFrame
		end,
	}
end

return createAvatarStage
