-- Geometry checks on the generated town (run: lune run tools/geometry-check).
-- 1. Stairs of consecutive floors must not sit on top of each other.
-- 2. Every building has a hydrant within 45 studs of its entrance.
-- 3. No tree or hydrant stands on a road.
local Sim = require("./sim")
local process = require("@lune/process")
local Vector3 = require("@lune/roblox").Vector3
local Layout = Sim.require("src/server/Town/Layout.luau")
local info = Layout.build(Sim.workspace)
local failures = 0
local function fail(msg)
	failures += 1
	print("FAIL " .. msg)
end

for _, b in info.buildings do
	local wedges = {}
	for _, p in b.model:GetDescendants() do
		if p.ClassName == "WedgePart" and p.Size.Y == 12 then
			table.insert(wedges, p)
		end
	end
	for i = 1, #wedges do
		for j = i + 1, #wedges do
			local a, c = wedges[i], wedges[j]
			local dx = math.abs(a.CFrame.Position.X - c.CFrame.Position.X)
			local dz = math.abs(a.CFrame.Position.Z - c.CFrame.Position.Z)
			local w = math.max(a.Size.X, a.Size.Z) -- rotated footprints: be generous
			if dx < 3 and dz < 3 and math.abs(a.CFrame.Position.Y - c.CFrame.Position.Y) < 13 then
				fail(string.format("%s: stairs stacked at y=%.0f and y=%.0f (w %.0f)", b.id, a.CFrame.Position.Y, c.CFrame.Position.Y, w))
			end
		end
	end
end

local hydrants = {}
for _, p in Sim.workspace:GetDescendants() do
	if p.Name == "Hydrant" then
		table.insert(hydrants, p.CFrame.Position)
	end
end
for _, b in info.buildings do
	local best = math.huge
	for _, h in hydrants do
		best = math.min(best, (Vector3.new(h.X, 0, h.Z) - b.entrance).Magnitude)
	end
	if best > 45 then
		fail(string.format("%s: nearest hydrant %.0f studs away", b.id, best))
	end
end

-- Roads: strips in Town.Ground that are 28 wide.
local roads = {}
for _, p in Sim.workspace.Town.Ground:GetChildren() do
	if p.ClassName == "Part" and p.Size.X == 28 and p.Size.Y < 0.1 then
		table.insert(roads, p)
	end
end
local function onRoad(pos)
	for _, r in roads do
		local l = r.CFrame:PointToObjectSpace(Vector3.new(pos.X, r.CFrame.Position.Y, pos.Z))
		if math.abs(l.X) < 14 and math.abs(l.Z) < r.Size.Z / 2 then
			return true
		end
	end
	return false
end
for _, h in hydrants do
	if onRoad(h) then
		fail(string.format("hydrant on a road at map (%.0f, %.0f)", h.X + 400, h.Z + 450))
	end
end
for _, p in Sim.workspace.Town:GetChildren() do
	if p.ClassName == "Part" and math.abs(p.Size.X - 1.5 * (p.Size.Y / 6)) < 0.01 and p.Size.Y >= 6 then
		if onRoad(p.CFrame.Position) then
			fail(string.format("tree on a road at map (%.0f, %.0f)", p.CFrame.Position.X + 400, p.CFrame.Position.Z + 450))
		end
	end
end

print(if failures == 0 then "geometry OK" else failures .. " geometry failures")
process.exit(if failures == 0 then 0 else 1)
