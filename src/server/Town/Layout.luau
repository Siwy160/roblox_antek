-- Lays out "River town" (layout chosen by Patryk): a river with two bridges,
-- the old town and Apartment street on the east bank, houses and the school on
-- the west bank. Map units are studs: x to the east, y to the south (world Z);
-- the map's (400, 450) is the world origin. Returns TownInfo.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Builder = require(script.Parent.Builder)
local Buildings = require(script.Parent.Buildings)

local Layout = {}
local C = Color3.fromRGB
local ROAD_W, DRIVE_W, RIVER_W = 28, 22, 64
local ASPHALT, LINE, WATER, WOOD = C(70, 70, 75), C(240, 210, 60), C(70, 160, 225), C(150, 105, 60)

local function W(x: number, y: number): Vector3
	return Vector3.new(x - 400, 0, y - 450)
end

local function bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, steps: number): { Vector3 }
	local pts = {}
	for i = 0, steps do
		local t = i / steps
		local u = 1 - t
		table.insert(pts, p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t))
	end
	return pts
end

-- A flat strip between two points (roads, river pieces), plus a round cap.
local function strip(parent: Instance, a: Vector3, b: Vector3, width: number, y: number, color: Color3, cap: boolean?)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	if len < 0.1 then
		return
	end
	Builder.part({
		Parent = parent,
		Size = Vector3.new(width, 0.05, len),
		CFrame = CFrame.lookAt(mid, mid + (b - a)) + Vector3.new(0, y - 0.025, 0),
		Color = color,
		CanCollide = false,
		CanQuery = false,
	})
	if cap then
		Builder.part({
			Parent = parent,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.05, width, width),
			CFrame = CFrame.new(b + Vector3.new(0, y - 0.03, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = color,
			CanCollide = false,
			CanQuery = false,
		})
	end
end

local function polyline(parent: Instance, pts: { Vector3 }, width: number, y: number, color: Color3, caps: boolean)
	for i = 1, #pts - 1 do
		strip(parent, pts[i], pts[i + 1], width, y, color, caps and i < #pts - 1)
	end
end

local function disk(parent: Instance, center: Vector3, radius: number, y: number, color: Color3)
	Builder.part({
		Parent = parent,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.05, radius * 2, radius * 2),
		CFrame = CFrame.new(center + Vector3.new(0, y - 0.025, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		CanCollide = false,
		CanQuery = false,
	})
end

local function hydrant(parent: Instance, pos: Vector3)
	local body = Builder.part({
		Parent = parent,
		Name = "Hydrant",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3, 1.6, 1.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color = C(220, 40, 40),
	})
	Builder.part({
		Parent = body,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.6, 1.6, 1.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)),
		Color = C(240, 200, 40),
	})
	local att = Instance.new("Attachment")
	att.Name = "HoseAttachment"
	att.Parent = body
	body:AddTag("Hydrant")
	return body
end

-- Facing: the direction the front door looks (towards the road).
local FACING = {
	N = Vector3.new(0, 0, -1),
	S = Vector3.new(0, 0, 1),
	E = Vector3.new(1, 0, 0),
	W = Vector3.new(-1, 0, 0),
}

-- Buildings: type, map centre, map footprint (w along x, h along y), facing, overrides.
-- The front wall sits on the footprint's edge on the facing side.
local LOTS = {
	{ "grocery", 530, 280, 62, 50, "S" },
	{ "toyShop", 530, 520, 62, 50, "N" },
	{ "office", 680, 270, 70, 70, "W" },
	{ "cafe", 670, 390, 48, 48, "W" },
	{ "library", 680, 510, 70, 70, "W" },
	{ "school", 270, 380, 120, 66, "W", nil, 60 },
	{ "apartment", 480, 662, 62, 66, "S", { floors = 4, tier = "large" } },
	{ "apartment", 552, 662, 62, 66, "S", { floors = 3 } },
	{ "apartment", 648, 662, 62, 66, "S", { floors = 4, tier = "large" } },
	{ "apartment", 718, 662, 62, 66, "S", { floors = 3 } },
	{ "apartment", 480, 778, 62, 66, "N", { floors = 3 } },
	{ "apartment", 552, 778, 62, 66, "N", { floors = 4, tier = "large" } },
	{ "apartment", 648, 778, 62, 66, "N", { floors = 3 } },
	{ "apartment", 718, 778, 62, 66, "N", { floors = 4, tier = "large" } },
}
local HOUSES = {
	{ 250, 162, "S" }, { 330, 162, "S" }, { 250, 238, "N" }, { 330, 238, "N" },
	{ 230, 562, "S" }, { 310, 562, "S" }, { 230, 638, "N" }, { 310, 638, "N" },
	{ 58, 300, "E" }, { 40, 400, "E" }, { 58, 500, "E" },
	{ 78, 670, "E" }, { 162, 670, "W" }, { 78, 745, "E" }, { 162, 745, "W" },
}
local HOUSE_TYPES = { "houseA", "houseB", "houseC", "houseD" }
local HYDRANTS = {
	{ 475, 300 }, { 475, 500 }, { 625, 330 }, { 625, 470 }, { 205, 345 }, { 290, 212 }, { 270, 588 }, { 740, 560 },
	{ 620, 140 }, { 90, 440 }, { 585, 690 }, { 615, 750 }, { 745, 750 }, { 450, 750 }, { 100, 710 },
	{ 290, 140 }, { 290, 260 }, { 270, 615 }, { 120, 590 },
}
local TREES = {
	{ 40, 860 }, { 200, 860 }, { 300, 870 }, { 480, 860 }, { 700, 860 }, { 650, 60 }, { 730, 90 }, { 100, 60 }, { 300, 80 }, { 250, 700 },
	{ 380, 120 }, { 380, 300 }, { 500, 120 }, { 330, 470 }, { 430, 520 }, { 500, 600 }, { 330, 780 }, { 420, 820 },
	{ 140, 140 }, { 20, 200 }, { 150, 470 }, { 20, 600 }, { 790, 300 }, { 790, 450 }, { 790, 640 }, { 210, 820 },
}

local function frameFor(cx: number, cy: number, w: number, h: number, facing: string, setback: number?): CFrame
	local f = FACING[facing]
	local half = if facing == "N" or facing == "S" then h / 2 else w / 2
	local front = W(cx, cy) + f * (half - (setback or 0))
	return CFrame.lookAt(front, front + f)
end

local function debugMarker(parent: Instance, s)
	local p = Builder.part({
		Parent = parent,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1, 1, 1),
		CFrame = s.cframe,
		Material = Enum.Material.Neon,
		Color = C(255, 0, 255),
		CanCollide = false,
		CanQuery = false,
	})
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(90, 20)
	bb.StudsOffset = Vector3.new(0, 1.5, 0)
	bb.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = s.kind
	label.Parent = bb
end

local function landmarks(parent: Instance)
	-- Market square: paving, a fountain and two stalls.
	local sq = W(534, 400)
	Builder.part({ Parent = parent, Size = Vector3.new(88, 0.1, 124), CFrame = CFrame.new(sq + Vector3.new(0, 0.05, 0)), Color = C(225, 210, 180), CanCollide = false })
	Builder.part({ Parent = parent, Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 18, 18), CFrame = CFrame.new(sq + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = C(170, 170, 175) })
	Builder.part({ Parent = parent, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 16, 16), CFrame = CFrame.new(sq + Vector3.new(0, 1.62, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = WATER, CanCollide = false })
	Builder.part({ Parent = parent, Size = Vector3.new(1.5, 6, 1.5), CFrame = CFrame.new(sq + Vector3.new(0, 3, 0)), Color = C(170, 170, 175) })
	for k, off in { Vector3.new(-28, 0, -36), Vector3.new(28, 0, 36) } do
		local p = sq + off
		Builder.part({ Parent = parent, Size = Vector3.new(8, 3, 5), CFrame = CFrame.new(p + Vector3.new(0, 1.5, 0)), Color = C(150, 105, 60) })
		Builder.part({ Parent = parent, Size = Vector3.new(9, 0.4, 6), CFrame = CFrame.new(p + Vector3.new(0, 6, 0)), Color = if k == 1 then C(220, 60, 60) else C(60, 140, 220) })
	end
	-- Football pitch with two goals.
	local pitch = W(267, 480)
	Builder.part({ Parent = parent, Size = Vector3.new(110, 0.08, 60), CFrame = CFrame.new(pitch + Vector3.new(0, 0.04, 0)), Color = C(80, 175, 70), CanCollide = false })
	Builder.part({ Parent = parent, Size = Vector3.new(0.6, 0.1, 60), CFrame = CFrame.new(pitch + Vector3.new(0, 0.07, 0)), Color = C(255, 255, 255), CanCollide = false })
	for _, sx in { -1, 1 } do
		local g = pitch + Vector3.new(sx * 53, 0, 0)
		for _, sz in { -1, 1 } do
			Builder.part({ Parent = parent, Size = Vector3.new(0.6, 6, 0.6), CFrame = CFrame.new(g + Vector3.new(0, 3, sz * 7)), Color = C(255, 255, 255) })
		end
		Builder.part({ Parent = parent, Size = Vector3.new(0.6, 0.6, 14.6), CFrame = CFrame.new(g + Vector3.new(0, 6, 0)), Color = C(255, 255, 255) })
	end
	-- Windmill.
	local mill = W(300, 740)
	Builder.part({ Parent = parent, Size = Vector3.new(14, 30, 14), CFrame = CFrame.new(mill + Vector3.new(0, 15, 0)), Color = C(244, 230, 200) })
	Builder.part({ ClassName = "WedgePart", Parent = parent, Size = Vector3.new(15, 7, 7.5), CFrame = CFrame.new(mill + Vector3.new(0, 33.5, -3.75)) * CFrame.Angles(0, math.pi, 0), Color = C(150, 60, 50) })
	Builder.part({ ClassName = "WedgePart", Parent = parent, Size = Vector3.new(15, 7, 7.5), CFrame = CFrame.new(mill + Vector3.new(0, 33.5, 3.75)), Color = C(150, 60, 50) })
	local hub = CFrame.new(mill + Vector3.new(0, 24, -7.6))
	for k = 0, 3 do
		Builder.part({ Parent = parent, Size = Vector3.new(3, 22, 0.4), CFrame = hub * CFrame.Angles(0, 0, math.rad(45 + 90 * k)) * CFrame.new(0, 11, 0), Color = C(110, 80, 55) })
	end
end

function Layout.build(parent: Instance)
	local town = Instance.new("Folder")
	town.Name = "Town"
	town.Parent = parent
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = town

	-- River (visual only: flat water the truck can drive across) and bridges.
	local river = {}
	local segs = {
		{ W(440, -10), W(455, 100), W(455, 150), W(450, 200) },
		{ W(450, 200), W(445, 300), W(440, 330), W(420, 400) },
		{ W(420, 400), W(400, 470), W(365, 520), W(370, 600) },
		{ W(370, 600), W(375, 680), W(380, 740), W(380, 910) },
	}
	for i, s in segs do
		local pts = bezier(s[1], s[2], s[3], s[4], 12)
		for k = if i == 1 then 1 else 2, #pts do
			table.insert(river, pts[k])
		end
	end
	polyline(ground, river, RIVER_W, 0.03, WATER, true)
	for _, b in { { 450, 200 }, { 370, 600 } } do
		local c = W(b[1], b[2])
		Builder.part({ Parent = ground, Size = Vector3.new(88, 0.2, 48), CFrame = CFrame.new(c + Vector3.new(0, 0.1, 0)), Color = WOOD, CanCollide = false })
		for _, sz in { -23, 23 } do
			Builder.part({ Parent = ground, Size = Vector3.new(84, 2.5, 1), CFrame = CFrame.new(c + Vector3.new(0, 1.25, sz)), Color = C(110, 75, 45) })
		end
	end

	-- Roads.
	local willow = bezier(W(200, 200), W(80, 280), W(80, 520), W(180, 600), 10)
	local straight = {
		{ W(200, 200), W(760, 200) },
		{ W(110, 600), W(760, 600) },
		{ W(600, 200), W(600, 720) },
		{ W(760, 200), W(760, 720) },
		{ W(455, 720), W(780, 720) },
		{ W(120, 600), W(120, 806) },
	}
	for _, r in straight do
		strip(ground, r[1], r[2], ROAD_W, 0.05, ASPHALT)
		strip(ground, r[1], r[2], 0.6, 0.06, LINE)
	end
	polyline(ground, willow, ROAD_W, 0.05, ASPHALT, true)
	for _, d in { { W(114, 380), W(210, 380) }, { W(560, 150), W(560, 190) }, { W(578, 400), W(600, 400) } } do
		strip(ground, d[1], d[2], DRIVE_W, 0.045, ASPHALT)
	end
	disk(ground, W(455, 720), 26, 0.05, ASPHALT)
	disk(ground, W(120, 806), 26, 0.05, ASPHALT)
	landmarks(ground)

	-- Buildings.
	local info = { buildings = {}, base = nil, roads = {} }
	local counts = {}
	local function add(kind: string, frame: CFrame, overrides)
		counts[kind] = (counts[kind] or 0) + 1
		local id = kind .. counts[kind]
		local b = Buildings.make(id, kind, frame, town, overrides)
		table.insert(info.buildings, b)
		if Config.Debug then
			for _, s in b.slots do
				debugMarker(b.model, s)
			end
		end
	end
	info.base = Buildings.station(frameFor(560, 118, 84, 62, "S"), town)
	for _, lot in LOTS do
		add(lot[1], frameFor(lot[2], lot[3], lot[4], lot[5], lot[6], lot[8]), lot[7])
	end
	for k, h in HOUSES do
		add(HOUSE_TYPES[(k - 1) % #HOUSE_TYPES + 1], frameFor(h[1], h[2], 32, 26, h[3]))
	end
	for _, h in HYDRANTS do
		hydrant(town, W(h[1], h[2]))
	end
	for k, t in TREES do
		Builder.tree(town, W(t[1], t[2]), 1 + (k % 3) * 0.2)
	end

	-- Car loops along road centre lines (Traffic keeps cars in the right lane).
	local loop1 = { W(200, 200), W(600, 200), W(600, 600), W(180, 600) }
	for k = #willow - 1, 2, -1 do
		table.insert(loop1, willow[k])
	end
	info.roads.routes = {
		loop1,
		{ W(600, 200), W(760, 200), W(760, 600), W(600, 600) },
		{ W(760, 720), W(455, 720) },
	}
	info.partCount = Builder.partCount
	return info
end

return Layout
