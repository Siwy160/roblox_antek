-- "Easy" traffic: a few cars on fixed looping routes, moved kinematically.
-- They stop if something is right in front of them and pull over for the truck.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Traffic = {}
local C = Color3.fromRGB
local SPEED = 20
local LANE = 5
local PULL_OVER = 6
local LOOK_AHEAD = 12
local COLORS = { C(240, 200, 40), C(60, 130, 230), C(240, 240, 240), C(120, 200, 90), C(230, 120, 40), C(170, 90, 200) }

local function right(d: Vector3): Vector3
	return Vector3.new(-d.Z, 0, d.X)
end

-- Lane points: each point of a centre-line loop moved into the right-hand lane.
-- A two-point route is an out-and-back shuttle: one lane each way.
local function laneOf(route: { Vector3 }): { Vector3 }
	local n = #route
	if n == 2 then
		local r = right((route[2] - route[1]).Unit) * LANE
		return { route[1] + r, route[2] + r, route[2] - r, route[1] - r }
	end
	local lane = {}
	for i = 1, n do
		local prev, cur, nxt = route[(i - 2) % n + 1], route[i], route[i % n + 1]
		local rIn, rOut = right((cur - prev).Unit), right((nxt - cur).Unit)
		table.insert(lane, cur + (rIn + rOut) * (LANE / (1 + rIn:Dot(rOut))))
	end
	return lane
end

local function makeCar(color: Color3): Model
	local model = Instance.new("Model")
	model.Name = "Car"
	local function part(size, pos, col, props)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false -- moved by script: never shove people or the truck
		p.Size = size
		p.CFrame = CFrame.new(pos)
		p.Color = col
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		if props then
			for k, v in props do
				(p :: any)[k] = v
			end
		end
		p.Parent = model
		return p
	end
	local body = part(Vector3.new(6, 2, 11), Vector3.new(0, 2, 0), color)
	part(Vector3.new(5.6, 2, 5.5), Vector3.new(0, 4, 0.8), C(180, 220, 250), { Transparency = 0.2 })
	for _, x in { -2.9, 2.9 } do
		for _, z in { -3.5, 3.5 } do
			part(Vector3.new(1, 2.2, 2.2), Vector3.new(x, 1.1, z), C(25, 25, 25), { Shape = Enum.PartType.Cylinder })
		end
	end
	model.PrimaryPart = body
	body.PivotOffset = CFrame.new(0, -2, 0)
	return model
end

local function setGhost(car, on: boolean)
	car.ghost = on
	car.ghostClear = 0
	for _, p in car.model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanQuery = not on
		end
	end
end

function Traffic.start(routes: { { Vector3 } }, truck)
	local town = workspace:FindFirstChild("Town") or Instance.new("Folder")
	local folder = Instance.new("Folder")
	folder.Name = "Traffic"
	folder.Parent = workspace
	local cars = {}
	-- { route, where along it (0-1) }
	local plan = { { 1, 0.0 }, { 1, 0.35 }, { 1, 0.7 }, { 2, 0.0 }, { 2, 0.5 }, { 3, 0.0 } }
	for k, p in plan do
		local lane = laneOf(routes[p[1]])
		local seg = math.floor(p[2] * #lane) + 1
		local car = {
			model = makeCar(COLORS[k]),
			lane = lane,
			seg = seg,
			t = 0,
			offset = 0,
			pullUntil = 0,
			blockedSince = nil,
			ghost = false,
		}
		car.model.Parent = folder
		table.insert(cars, car)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude

	truck.honked:Connect(function(pos: Vector3, look: Vector3)
		for _, car in cars do
			local p = car.model:GetPivot().Position
			local to = p - pos
			if to.Magnitude <= 60 and to.Unit:Dot(look) > 0.5 then
				car.pullUntil = os.clock() + 5
			end
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local tcf = truck:pivot()
		local siren = truck:isSirenOn()
		for _, car in cars do
			local a = car.lane[car.seg]
			local b = car.lane[car.seg % #car.lane + 1]
			local segLen = (b - a).Magnitude
			local dir = (b - a).Unit
			local pos = a + dir * car.t
			-- Pull over when the truck with its siren on is close behind.
			local fromTruck = pos - tcf.Position
			local behind = fromTruck.Magnitude <= 40 and fromTruck.Unit:Dot(dir) > 0.5
			local pullOver = (siren and behind) or now < car.pullUntil
			local target = if pullOver then PULL_OVER else 0
			car.offset += math.clamp(target - car.offset, -8 * dt, 8 * dt)

			local speed = if pullOver then 0 else SPEED
			local blocked = false
			if speed > 0 then
				params.FilterDescendantsInstances = { car.model, town }
				local origin = pos + right(dir) * car.offset + Vector3.new(0, 2.5, 0) + dir * 6
				local hit = workspace:Blockcast(CFrame.lookAt(origin, origin + dir), Vector3.new(6, 3, 1), dir * LOOK_AHEAD, params)
				if hit then
					local character = hit.Instance:FindFirstAncestorOfClass("Model")
					local isPlayer = character ~= nil and Players:GetPlayerFromCharacter(character) ~= nil
					-- Always wait for people. Anything else (a parked truck, another car)
					-- is driven through after a while, so traffic never jams for good.
					-- (Cars never collide; they only look ahead.)
					if isPlayer or not car.ghost then
						blocked = true
					end
				end
			end
			if blocked then
				speed = 0
				car.blockedSince = car.blockedSince or now
				if now - car.blockedSince > 5 then
					setGhost(car, true)
				end
			else
				car.blockedSince = nil
				if car.ghost and not pullOver then
					car.ghostClear = (car.ghostClear or 0) + dt
					if car.ghostClear > 3 then
						setGhost(car, false)
					end
				end
			end
			car.t += speed * dt
			if car.t >= segLen then
				car.t -= segLen
				car.seg = car.seg % #car.lane + 1
			end
			local p = a + dir * math.min(car.t, segLen) + right(dir) * car.offset
			car.model:PivotTo(CFrame.lookAt(p, p + dir))
		end
	end)
end

return Traffic
