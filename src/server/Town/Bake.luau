-- One-off: runs the generator and stores the town in the place as models plus
-- marker parts (see Reader). Run once in Studio Edit mode, then delete.
-- Must not require Config or Roblox services so Lune can load it.
local Layout = require(script.Parent.Layout)

local Bake = {}

local KIND_COLORS = {
	entrance = Color3.fromRGB(80, 200, 80),
	safeZone = Color3.fromRGB(80, 200, 200),
	truckSpawn = Color3.fromRGB(230, 60, 60),
	route = Color3.fromRGB(240, 220, 60),
}
local SLOT_COLOR = Color3.fromRGB(240, 140, 40)
local POINT_SIZE = Vector3.new(1, 1, 1)

local function marker(parent: Instance, name: string, cframe: CFrame, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Transparency = 0.6
	part.Color = color
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

local function markersFolder(model: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Markers"
	folder.Parent = model
	return folder
end

local function bakeBuilding(b)
	b.model:SetAttribute("Tier", b.tier)
	local folder = markersFolder(b.model)
	marker(folder, "Entrance", CFrame.new(b.entrance), POINT_SIZE, KIND_COLORS.entrance)
	marker(folder, "SafeZone", CFrame.new(b.safeZone), POINT_SIZE, KIND_COLORS.safeZone)
	local prefix = b.id .. "_"
	for _, s in b.slots do
		assert(string.sub(s.id, 1, #prefix) == prefix, "slot id " .. s.id .. " does not start with " .. prefix)
		local part = marker(folder, string.sub(s.id, #prefix + 1), s.cframe, s.size or POINT_SIZE, SLOT_COLOR)
		part:SetAttribute("Kind", s.kind)
		part:SetAttribute("Room", s.room)
		if s.size then
			part:SetAttribute("Sized", true)
		end
		if s.vent then
			marker(part, "Vent", s.vent, s.ventSize or POINT_SIZE, SLOT_COLOR)
		end
	end
end

-- Builds ground, walls, spawn pad and the town under root. Returns the generator's info.
function Bake.run(root: Instance)
	-- Same as Main.server.luau.
	local base = Instance.new("Part")
	base.Name = "Baseplate"
	base.Anchored = true
	base.Size = Vector3.new(1024, 4, 1024)
	base.CFrame = CFrame.new(0, -2, 0)
	base.Color = Color3.fromRGB(106, 170, 80)
	base.Material = Enum.Material.Grass
	base.TopSurface = Enum.SurfaceType.Smooth
	base.Parent = root
	for _, w in { { 0, 500, 1024, 2 }, { 0, -500, 1024, 2 }, { 500, 0, 2, 1024 }, { -500, 0, 2, 1024 } } do
		local wall = Instance.new("Part")
		wall.Name = "EdgeWall"
		wall.Anchored = true
		wall.Transparency = 1
		wall.Size = Vector3.new(w[3], 60, w[4])
		wall.CFrame = CFrame.new(w[1], 30, w[2])
		wall.Parent = root
	end

	local info = Layout.build(root)
	local town = assert(root:FindFirstChild("Town"), "Layout.build did not create Town")

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Anchored = true
	spawnPad.Size = Vector3.new(8, 0.4, 8)
	spawnPad.CFrame = info.base.spawn * CFrame.new(0, 0.2, 0)
	spawnPad.Neutral = true
	spawnPad.Duration = 0
	spawnPad.Color = Color3.fromRGB(200, 60, 50)
	spawnPad.Parent = root

	for _, b in info.buildings do
		bakeBuilding(b)
	end

	local station = assert(town:FindFirstChild("FireStation"), "FireStation model missing")
	local truck = marker(markersFolder(station), "TruckSpawn", info.base.truckSpawn, POINT_SIZE, KIND_COLORS.truckSpawn)
	truck:SetAttribute("Kind", "truckSpawn")

	local routes = Instance.new("Folder")
	routes.Name = "Routes"
	routes.Parent = town
	for k, route in info.roads.routes do
		local folder = Instance.new("Folder")
		folder.Name = "Route" .. k
		folder.Parent = routes
		for p, point in route do
			marker(folder, tostring(p), CFrame.new(point), POINT_SIZE, KIND_COLORS.route)
		end
	end

	return info
end

return Bake
