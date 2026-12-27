const j = require("@devPackages/JestGlobals")
local turnAroundPoint = require("@src/utils/turnAroundPoint")

const function expectCloseTo(actual: Vector3, expected: Vector3)
	j.expect((actual - expected).Magnitude).toBeLessThan(1e-4)
end

j.describe("turnAroundPoint", function()
	j.it("leaves the CFrame unchanged at yaw 0", function()
		const cframe = CFrame.new(3, 4, 5) * CFrame.Angles(0, 1, 0)
		const turned = turnAroundPoint(cframe, Vector3.new(1, 2, 3), 0)
		expectCloseTo(turned.Position, cframe.Position)
		expectCloseTo(turned.LookVector, cframe.LookVector)
	end)

	j.it("swings the position around the point, keeping its height", function()
		const turned = turnAroundPoint(CFrame.new(12, 7, 10), Vector3.new(10, 0, 10), math.pi / 2)
		expectCloseTo(turned.Position, Vector3.new(10, 7, 8))
	end)

	j.it("turns the orientation by the yaw", function()
		const turned = turnAroundPoint(CFrame.new(), Vector3.new(5, 0, 5), math.pi / 2)
		expectCloseTo(turned.LookVector, Vector3.new(-1, 0, 0))
	end)

	j.it("keeps a CFrame at the point in place", function()
		const point = Vector3.new(4, 1, -2)
		expectCloseTo(turnAroundPoint(CFrame.new(point), point, 2).Position, point)
	end)
end)
