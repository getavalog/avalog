local AssetService = game:GetService("AssetService")

local assets = require("@src/assets")
local constants = require("@src/constants")
local instantiate = require("./instantiate")

export type StageBackground = {
	imageId: number,
	color: Color3,
}

export type StageModel = {
	model: Model,
	cove: MeshPart,
	coveMin: Vector3,
	coveMax: Vector3,
	interiorMin: Vector3,
	interiorMax: Vector3,
	lightAttachment: Attachment,
	light: SpotLight,
	--[[
	Draws `background` on the cove, or `constants.backgrounds.fallbackImageId` when it's nil.
	]]
	setBackground: (background: StageBackground?) -> (),
}

const INTERIOR_MIN = Vector3.new(-20.5, -0.5, -21)
const INTERIOR_MAX = Vector3.new(20.5, 17, 11)
const WALL_THICKNESS = 4
const WALL_COLOR = Color3.fromRGB(40, 40, 46)
const DEFAULT_BACKGROUND_COLOR = Color3.fromRGB(70, 70, 70)
const COVE_STANDING_DEPTH_RATIO = 0.363

--[[
Builds the avatar stage at its unscaled size, pivoted at the origin where the avatar's feet go, facing -Z: the cove for
the background, a thick box around it and the camera that keeps the game's lighting out, and a light of its own. Scripts
can't set MeshId, so the cove comes from CreateMeshPartAsync rather than `instantiate`. Yields to load its mesh, and
errors if it can't.
]]
const function createStageModel(): StageModel
	const model = instantiate("Model", {
		Name = "AvalogAvatarStage",
		WorldPivot = CFrame.identity,
	}) :: Model

	const cove = AssetService:CreateMeshPartAsync(Content.fromUri(assets["cyclorama.fbx"]), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	const coveSize = cove.Size
	const coveCenter = Vector3.new(0, coveSize.Y / 2, (0.5 - COVE_STANDING_DEPTH_RATIO) * coveSize.Z)
	cove.Name = "Cove"
	cove.CFrame = CFrame.new(coveCenter)
	cove.Anchored = true
	cove.CastShadow = false
	cove.Material = Enum.Material.Neon
	cove.Parent = model

	const outerMin = INTERIOR_MIN - Vector3.one * WALL_THICKNESS
	const outerMax = INTERIOR_MAX + Vector3.one * WALL_THICKNESS
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		const otherAxes = Vector3.one - axis
		for _, isMaxSide in { false, true } do
			const min = if isMaxSide then outerMin * otherAxes + INTERIOR_MAX * axis else outerMin
			const max = if isMaxSide then outerMax else outerMax * otherAxes + INTERIOR_MIN * axis
			instantiate("Part", {
				Name = "Wall",
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				Material = Enum.Material.SmoothPlastic,
				Size = max - min,
				CFrame = CFrame.new((min + max) / 2),
				Color = WALL_COLOR,
				Parent = model,
			})
		end
	end

	const lightAttachment = instantiate("Attachment", {
		Name = "Light",
		Parent = cove,
	}) :: Attachment
	const light = instantiate("SpotLight", {
		Brightness = 2,
		Range = 60,
		Angle = 120,
		Shadows = false,
		Color = Color3.fromRGB(225, 235, 255),
		Parent = lightAttachment,
	}) :: SpotLight

	const function setBackground(background: StageBackground?)
		cove.TextureContent =
			Content.fromAssetId(if background ~= nil then background.imageId else constants.backgrounds.fallbackImageId)
		cove.Color = if background ~= nil then background.color else Color3.new(1, 1, 1)
	end
	setBackground(nil)

	return {
		model = model,
		cove = cove,
		coveMin = coveCenter - coveSize / 2,
		coveMax = coveCenter + coveSize / 2,
		interiorMin = INTERIOR_MIN,
		interiorMax = INTERIOR_MAX,
		lightAttachment = lightAttachment,
		light = light,
		setBackground = setBackground,
	}
end

return createStageModel
