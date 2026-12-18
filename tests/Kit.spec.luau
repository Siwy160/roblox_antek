local T = require("./TestLib")
local Sim = require("../tools/sim")
local roblox = require("@lune/roblox")
local Kit = Sim.require("src/server/Town/Kit.luau")
local V3, CF = roblox.Vector3, roblox.CFrame

local cube = { min = { -0.5, 0, -0.5 }, max = { 0.5, 1, 0.5 } }
local function near(a, b)
	return math.abs(a - b) < 1e-6
end

T.describe("Kit", function()
	T.it("transforms the test cube with identity frame", function()
		Kit.simulate = false
		local cf, size = Kit.transform(cube, CF.new(), V3.new(4, 12, 4))
		T.expectTrue(near(cf.Position.X, 0) and near(cf.Position.Y, 6) and near(cf.Position.Z, 0))
		T.expectTrue(near(size.X, 4) and near(size.Y, 12) and near(size.Z, 4))
	end)
	T.it("transforms under a 90 degree frame", function()
		local box = { min = { 0, 0, 0 }, max = { 2, 1, 1 } }
		local cf = Kit.transform(box, CF.new(10, 0, 0) * CF.Angles(0, math.pi / 2, 0), V3.new(1, 1, 1))
		T.expectTrue(near(cf.Position.X, 10.5) and near(cf.Position.Y, 0.5) and near(cf.Position.Z, -1))
	end)
	T.it("is unavailable and places nothing when not simulating and ids are 0", function()
		Kit.simulate = false
		local parent = roblox.Instance.new("Folder")
		T.expectEq(Kit.load(), false)
		T.expectEq(Kit.available("building"), false)
		T.expectEq(Kit.place(parent, "building", "test-cube", CF.new(), { scale = V3.new(1, 1, 1) }), nil)
		T.expectEq(#parent:GetChildren(), 0)
	end)
	T.it("places a simulated piece with attributes and collision flags", function()
		Kit.simulate = true
		local parent = roblox.Instance.new("Folder")
		local p = Kit.place(parent, "building", "test-cube", CF.new(), { scale = V3.new(1, 1, 1) })
		T.expectTrue(p ~= nil)
		T.expectEq(p:GetAttribute("Kit"), "building")
		T.expectEq(p:GetAttribute("KitPiece"), "test-cube")
		T.expectEq(p.CanCollide, false)
		T.expectEq(p.CanQuery, false)
		T.expectEq(p.CanTouch, false)
		T.expectEq(p.Anchored, true)
		local f = Kit.place(parent, "building", "test-cube", CF.new(), { scale = V3.new(1, 1, 1), collide = true })
		T.expectEq(f.CanCollide, true)
		Kit.simulate = false
	end)
	T.it("returns nil for an unknown piece", function()
		Kit.simulate = true
		local warnings = 0
		Kit.warn = function() warnings += 1 end
		local parent = roblox.Instance.new("Folder")
		T.expectEq(Kit.place(parent, "building", "nope", CF.new(), { scale = V3.new(1, 1, 1) }), nil)
		T.expectEq(Kit.place(parent, "building", "nope", CF.new(), { scale = V3.new(1, 1, 1) }), nil)
		T.expectEq(warnings, 1)
		Kit.warn = warn
		T.expectEq(#parent:GetChildren(), 0)
		Kit.simulate = false
	end)
end)
return nil
