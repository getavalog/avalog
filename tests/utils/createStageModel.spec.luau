const j = require("@devPackages/JestGlobals")
local mockServices = require("../support/mockServices")

const COVE_SIZE = Vector3.new(39.2, 16.2, 16.2)
const WHITE = Color3.new(1, 1, 1)

const services: { [string]: any } = {}
mockServices(services)

j.describe("createStageModel", function()
	local createStageModel: any

	j.beforeEach(function()
		j.jest.resetModules()
		services.AssetService = {
			CreateMeshPartAsync = function()
				const cove = Instance.new("MeshPart")
				cove.Size = COVE_SIZE
				return cove
			end,
		}
		createStageModel = require("@src/utils/createStageModel") :: any
		return nil
	end)

	j.it("stands the cove on the ground", function()
		const stage = createStageModel()
		j.expect(stage.coveMin.Y).toBeCloseTo(0)
		j.expect((stage.coveMax - stage.coveMin - COVE_SIZE).Magnitude).toBeCloseTo(0)
		j.expect(stage.cove.Parent).toBe(stage.model)
		j.expect(stage.light.Parent).toBe(stage.lightAttachment)
		j.expect(stage.lightAttachment.Parent).toBe(stage.cove)
	end)

	j.it("stands the avatar over a third of the way back across the cove's floor", function()
		const stage = createStageModel()
		j.expect(-stage.coveMin.Z / COVE_SIZE.Z).toBeCloseTo(0.363)
	end)

	j.it("fits the cove inside the box", function()
		const stage = createStageModel()
		for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
			j.expect(stage.coveMin:Dot(axis)).toBeGreaterThanOrEqual(stage.interiorMin:Dot(axis))
			j.expect(stage.coveMax:Dot(axis)).toBeLessThanOrEqual(stage.interiorMax:Dot(axis))
		end
	end)

	j.it("closes the box on every side without filling its inside", function()
		const stage = createStageModel()
		const center = (stage.interiorMin + stage.interiorMax) / 2
		const halfSize = (stage.interiorMax - stage.interiorMin) / 2

		const function isInsideWall(point: Vector3): boolean
			for _, wall in stage.model:GetChildren() do
				if wall.Name == "Wall" then
					const offset = wall.CFrame:PointToObjectSpace(point)
					const halfWall = wall.Size / 2
					if
						math.abs(offset.X) < halfWall.X
						and math.abs(offset.Y) < halfWall.Y
						and math.abs(offset.Z) < halfWall.Z
					then
						return true
					end
				end
			end
			return false
		end

		j.expect(isInsideWall(center)).toBe(false)
		for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
			for _, side in { -1, 1 } do
				const face = center + halfSize * axis * side
				j.expect(isInsideWall(face + axis * side * 0.1)).toBe(true)
				j.expect(isInsideWall(face - axis * side * 0.1)).toBe(false)
			end
		end
	end)

	j.it("starts with the fallback background image, untinted", function()
		const constants = require("@src/constants") :: any
		const stage = createStageModel()
		j.expect(stage.cove.TextureContent.Uri).toBe(`rbxassetid://{constants.backgrounds.fallbackImageId}`)
		j.expect(stage.cove.Color).toEqual(WHITE)
	end)

	j.it("draws a worn background on the cove", function()
		const stage = createStageModel()
		const color = Color3.fromRGB(200, 100, 50)
		stage.setBackground({
			imageId = 123,
			color = color,
		})
		j.expect(stage.cove.TextureContent.Uri).toBe("rbxassetid://123")
		j.expect(stage.cove.Color).toEqual(color)
	end)

	j.it("goes back to the fallback image when the background is taken off", function()
		const stage = createStageModel()
		const fallbackUri = stage.cove.TextureContent.Uri
		stage.setBackground({
			imageId = 123,
			color = Color3.fromRGB(200, 100, 50),
		})
		stage.setBackground(nil)
		j.expect(stage.cove.TextureContent.Uri).toBe(fallbackUri)
		j.expect(stage.cove.Color).toEqual(WHITE)
	end)

	j.it("errors when the mesh can't load", function()
		services.AssetService.CreateMeshPartAsync = function()
			error("HTTP 500")
		end
		j.expect(function()
			createStageModel()
		end).toThrow("HTTP 500")
	end)
end)
