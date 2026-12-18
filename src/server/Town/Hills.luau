-- Grassy hills made of Terrain (no parts, so cheap on phones): small walkable
-- hills in the open edges of the town, and big hills on the horizon beyond the
-- map's edge walls. Map units as in Layout (x east, y south; (400, 450) = origin).
local Builder = require(script.Parent.Builder)

local Hills = {}

local GRASS = Color3.fromRGB(106, 170, 80)

-- { map x, map y, radius, how far the ball's centre sits below the ground }
local NEAR = {
	{ 870, 140, 60, 35 }, { 880, 450, 70, 40 }, { 865, 790, 60, 35 },
	{ -70, 230, 60, 35 }, { -75, 620, 65, 38 },
	{ 110, -10, 60, 40 }, { 700, -15, 60, 40 },
	{ 100, 930, 60, 35 }, { 600, 940, 65, 40 },
	{ 300, 740, 70, 60 }, -- a gentle mound under the windmill
}
local FAR_RADIUS, FAR_DEPTH = 150, 75

local function W(x: number, y: number): Vector3
	return Vector3.new(x - 400, 0, y - 450)
end

function Hills.build(parent: Instance)
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Grass, GRASS)
	for k, h in NEAR do
		local center = W(h[1], h[2]) - Vector3.new(0, h[4], 0)
		terrain:FillBall(center, h[3], Enum.Material.Grass)
		local top = h[3] - h[4]
		if top > 15 and k % 2 == 1 then
			Builder.tree(parent, W(h[1], h[2]) + Vector3.new(6, top - 1, 4), 1.2)
		end
	end
	-- Horizon: a ring of big hills just outside the edge walls (at ±500).
	for a = 0, 359, 24 do
		local r = math.rad(a)
		local dir = Vector3.new(math.cos(r), 0, math.sin(r))
		-- Push the ring out to a square-ish 640 so it never reaches the town.
		local scale = 640 / math.max(math.abs(dir.X), math.abs(dir.Z))
		local center = dir * math.min(scale, 900) - Vector3.new(0, FAR_DEPTH, 0)
		terrain:FillBall(center, FAR_RADIUS + (a % 48) * 0.6, Enum.Material.Grass)
	end
	-- Ground beyond the baseplate (kept 2 studs lower so it never flickers through it).
	terrain:FillBlock(CFrame.new(0, -6, 0), Vector3.new(1600, 8, 1600), Enum.Material.Grass)
end

return Hills
