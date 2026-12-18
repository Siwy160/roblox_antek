local roblox = require("@lune/roblox")
local T = require("./TestLib")
local Reader = require("../src/server/Town/Reader")

local Instance, CFrame, Vector3 = roblox.Instance, roblox.CFrame, roblox.Vector3

local function marker(parent, name, pos, attrs, size)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size or Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(pos.X, pos.Y, pos.Z)
	for k, v in attrs or {} do
		p:SetAttribute(k, v)
	end
	p.Parent = parent
	return p
end

local function building(town, name, tier, offset)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Tier", tier)
	m.Parent = town
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Parent = m
	local mk = Instance.new("Folder")
	mk.Name = "Markers"
	mk.Parent = m
	marker(mk, "Entrance", Vector3.new(offset, 0, 5))
	marker(mk, "SafeZone", Vector3.new(offset, 0, 20))
	marker(mk, "fire1", Vector3.new(offset + 1, 2, 3), { Kind = "fire", Room = "F1R1" })
	marker(
		mk,
		"roomCheck2",
		Vector3.new(offset + 2, 3, 4),
		{ Kind = "roomCheck", Room = "F1R1", Sized = true },
		Vector3.new(7, 8, 9)
	)
	return m, mk
end

local function fixture()
	local root = Instance.new("Folder")
	local town = Instance.new("Model")
	town.Name = "Town"
	town.Parent = root
	local a = building(town, "houseA1", "small", 0)
	local school, schoolMk = building(town, "school1", "large", 100)
	local smoke = marker(
		schoolMk,
		"smokeRoom3",
		Vector3.new(105, 3, 4),
		{ Kind = "smokeRoom", Room = "F1R2", Sized = true },
		Vector3.new(6, 7, 8)
	)
	local vent = marker(smoke, "Vent", Vector3.new(105, 4, 9), nil, Vector3.new(2, 3, 1))

	local station = Instance.new("Model")
	station.Name = "FireStation"
	station.Parent = town
	local smk = Instance.new("Folder")
	smk.Name = "Markers"
	smk.Parent = station
	local spawn = marker(smk, "TruckSpawn", Vector3.new(-50, 1, 0), { Kind = "truckSpawn" })

	local routes = Instance.new("Folder")
	routes.Name = "Routes"
	routes.Parent = town
	local r1 = Instance.new("Folder")
	r1.Name = "Route1"
	r1.Parent = routes
	marker(r1, "2", Vector3.new(20, 0, 0))
	marker(r1, "1", Vector3.new(10, 0, 0))
	marker(r1, "3", Vector3.new(30, 0, 0))
	return { root = root, town = town, a = a, school = school, vent = vent, smoke = smoke, spawn = spawn }
end

local function slotById(b, id)
	for _, s in b.slots do
		if s.id == id then
			return s
		end
	end
	return nil
end

T.describe("Reader", function()
	T.it("reads buildings, tiers and slot ids", function()
		local f = fixture()
		local info = Reader.read(f.root)
		T.expectEq(#info.buildings, 2)
		local a = info.buildings[1]
		T.expectEq(a.id, "houseA1")
		T.expectEq(a.tier, "small")
		T.expectEq(a.model, f.a)
		T.expectEq(info.buildings[2].tier, "large")
		local fire = slotById(a, "houseA1_fire1")
		T.expectTrue(fire)
		T.expectEq(fire.kind, "fire")
		T.expectEq(fire.room, "F1R1")
		T.expectEq(fire.buildingId, "houseA1")
		T.expectTrue(slotById(a, "houseA1_roomCheck2"))
	end)

	T.it("sized slots carry size, point slots do not", function()
		local info = Reader.read(fixture().root)
		local a = info.buildings[1]
		T.expectEq(slotById(a, "houseA1_roomCheck2").size, Vector3.new(7, 8, 9))
		T.expectEq(slotById(a, "houseA1_fire1").size, nil)
	end)

	T.it("smoke slot carries vent", function()
		local f = fixture()
		local ventCFrame, ventSize = f.vent.CFrame, f.vent.Size -- markers are destroyed by read
		local info = Reader.read(f.root)
		local s = slotById(info.buildings[2], "school1_smokeRoom3")
		T.expectEq(s.vent, ventCFrame)
		T.expectEq(s.ventSize, ventSize)
	end)

	T.it("entrance, safe zone and truck spawn", function()
		local f = fixture()
		local spawnCFrame = f.spawn.CFrame
		local info = Reader.read(f.root)
		T.expectEq(info.buildings[1].entrance, Vector3.new(0, 0, 5))
		T.expectEq(info.buildings[1].safeZone, Vector3.new(0, 0, 20))
		T.expectEq(info.base.truckSpawn, spawnCFrame)
	end)

	T.it("routes are ordered by point number", function()
		local info = Reader.read(fixture().root)
		T.expectEq(#info.roads.routes, 1)
		T.expectEq(info.roads.routes[1], { Vector3.new(10, 0, 0), Vector3.new(20, 0, 0), Vector3.new(30, 0, 0) })
	end)

	T.it("duplicate building names get unique ids", function()
		local f = fixture()
		f.school.Name = "houseA1"
		local info = Reader.read(f.root)
		T.expectEq(info.buildings[1].id, "houseA1")
		T.expectEq(info.buildings[2].id, "houseA1_2")
		T.expectTrue(slotById(info.buildings[2], "houseA1_2_fire1"))
		T.expectEq(info.buildings[2].slots[1].buildingId, "houseA1_2")
	end)

	T.it("marker without Kind is skipped", function()
		local f = fixture()
		f.a.Markers.fire1:SetAttribute("Kind", nil)
		local info = Reader.read(f.root)
		T.expectEq(#info.buildings[1].slots, 1)
		T.expectEq(#info.buildings[2].slots, 3)
	end)

	T.it("duplicate slot marker names get unique ids", function()
		local f = fixture()
		local copy = f.a.Markers.fire1:Clone()
		copy.Parent = f.a.Markers
		local info = Reader.read(f.root)
		local a = info.buildings[1]
		T.expectEq(#a.slots, 3)
		T.expectTrue(slotById(a, "houseA1_fire1"))
		T.expectTrue(slotById(a, "houseA1_fire1_2"))
		local seen = {}
		for _, s in a.slots do
			T.expectEq(seen[s.id], nil)
			seen[s.id] = true
		end
	end)

	T.it("building without valid slots is skipped", function()
		local f = fixture()
		f.a.Markers.fire1:SetAttribute("Kind", nil)
		f.a.Markers.roomCheck2:Destroy()
		local info = Reader.read(f.root)
		T.expectEq(#info.buildings, 1)
		T.expectEq(info.buildings[1].id, "school1")
	end)

	T.it("no buildings errors when all lack slots", function()
		local f = fixture()
		for _, b in { f.a, f.school } do
			b.Markers.fire1:Destroy()
			b.Markers.roomCheck2:Destroy()
		end
		f.school.Markers.smokeRoom3:Destroy()
		local ok, err = pcall(Reader.read, f.root)
		T.expectEq(ok, false)
		T.expectTrue(string.find(tostring(err), "buildings", 1, true))
	end)

	T.it("building with non-string Tier is skipped", function()
		local f = fixture()
		f.a:SetAttribute("Tier", 3)
		local info = Reader.read(f.root)
		T.expectEq(#info.buildings, 1)
		T.expectEq(info.buildings[1].id, "school1")
	end)

	T.it("building missing Entrance or SafeZone is skipped", function()
		local f = fixture()
		f.a.Markers.Entrance:Destroy()
		f.school.Markers.SafeZone:Destroy()
		local ok, err = pcall(Reader.read, f.root)
		T.expectEq(ok, false)
		T.expectTrue(string.find(tostring(err), "buildings", 1, true))
		local g = fixture()
		g.a.Markers.SafeZone:Destroy()
		local info = Reader.read(g.root)
		T.expectEq(#info.buildings, 1)
		T.expectEq(info.buildings[1].id, "school1")
	end)

	T.it("route with fewer than 2 points is skipped", function()
		local f = fixture()
		local r2 = Instance.new("Folder")
		r2.Name = "Route2"
		r2.Parent = f.town.Routes
		marker(r2, "1", Vector3.new(0, 0, 0))
		local info = Reader.read(f.root)
		T.expectEq(#info.roads.routes, 1)
	end)

	T.it("missing truck spawn errors", function()
		local f = fixture()
		f.spawn:Destroy()
		local ok, err = pcall(Reader.read, f.root)
		T.expectEq(ok, false)
		T.expectTrue(string.find(tostring(err), "TruckSpawn", 1, true))
	end)

	T.it("no buildings errors", function()
		local f = fixture()
		f.a:SetAttribute("Tier", nil)
		f.school:SetAttribute("Tier", nil)
		local ok, err = pcall(Reader.read, f.root)
		T.expectEq(ok, false)
		T.expectTrue(string.find(tostring(err), "buildings", 1, true))
	end)

	T.it("missing Town errors", function()
		local ok, err = pcall(Reader.read, Instance.new("Folder"))
		T.expectEq(ok, false)
		T.expectTrue(string.find(tostring(err), "Town", 1, true))
	end)

	T.it("markers removed unless keepMarkers", function()
		local f = fixture()
		Reader.read(f.root)
		T.expectEq(f.a:FindFirstChild("Markers"), nil)
		T.expectEq(f.school:FindFirstChild("Markers"), nil)
		T.expectEq(f.town:FindFirstChild("Routes"), nil)
		local g = fixture()
		Reader.read(g.root, { keepMarkers = true })
		T.expectTrue(g.a:FindFirstChild("Markers"))
		T.expectTrue(g.town:FindFirstChild("Routes"))
	end)

	T.it("partCount counts BaseParts under Town after cleanup", function()
		local f = fixture()
		local info = Reader.read(f.root)
		T.expectEq(info.partCount, 2) -- the two building bodies
		local g = fixture()
		T.expectEq(Reader.read(g.root, { keepMarkers = true }).partCount > 2, true)
	end)
end)
