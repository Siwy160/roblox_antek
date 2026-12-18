-- The fire truck: built from parts, driven by a client script through a
-- LinearVelocity/AngularVelocity pair on the chassis (it cannot tip over).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Signal = require(script.Parent.Signal)

local Truck = {}
Truck.__index = Truck

local C = Color3.fromRGB
local RED, WHITE, DARK, CHROME = C(200, 30, 30), C(240, 240, 240), C(40, 40, 45), C(190, 190, 200)

Truck.toolOrder = { "hose", "crowbar", "chainsaw", "flashlight" }

local function weldTo(root: BasePart, part: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = part
	w.Parent = part
end

function Truck.spawn(cframe: CFrame)
	local self = setmetatable({}, Truck)
	local model = Instance.new("Model")
	model.Name = "FireTruck"
	self.model = model
	self.honked = Signal.new()
	self.toolRack = {}
	self.seats = {}
	self.lastHorn = -math.huge

	-- Build in a local frame at the origin, then move it into place.
	local parts = {}
	local function add(className: string, name: string, size: Vector3, pos: Vector3, color: Color3, props: { [string]: any }?)
		local p = Instance.new(className)
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(pos)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		if props then
			for k, v in props do
				(p :: any)[k] = v
			end
		end
		p.Parent = model
		table.insert(parts, p)
		return p
	end

	local chassis = add("Part", "Chassis", Vector3.new(9, 1.5, 26), Vector3.new(0, 2.25, 0), DARK)
	model.PrimaryPart = chassis
	chassis.PivotOffset = CFrame.new(0, -2.25, 0) -- pivot on the ground
	local noFriction = PhysicalProperties.new(0.7, 0, 0, 100, 1)
	for _, x in { -4.6, 4.6 } do
		for _, z in { -8.5, 8.5 } do
			add("Part", "Wheel", Vector3.new(1.4, 3.5, 3.5), Vector3.new(x, 1.75, z), C(25, 25, 25), {
				Shape = Enum.PartType.Cylinder,
				CustomPhysicalProperties = noFriction,
			})
		end
	end
	-- Cab: hood in front, open seats behind it, a roof on posts.
	add("Part", "Hood", Vector3.new(9, 3, 4), Vector3.new(0, 4.5, -11), RED)
	add("Part", "Bumper", Vector3.new(9.4, 1, 0.6), Vector3.new(0, 2.5, -13.2), CHROME)
	add("Part", "Grille", Vector3.new(6, 1.6, 0.2), Vector3.new(0, 4.3, -13.05), CHROME)
	for _, x in { -3.2, 3.2 } do
		add("Part", "Headlight", Vector3.new(1.2, 1, 0.2), Vector3.new(x, 4.3, -13.1), C(255, 250, 200), { Material = Enum.Material.Neon })
	end
	add("Part", "Windshield", Vector3.new(9, 3, 0.3), Vector3.new(0, 7.5, -9), C(170, 220, 255), { Transparency = 0.5 })
	for _, x in { -4.3, 4.3 } do
		add("Part", "Post", Vector3.new(0.4, 6, 0.4), Vector3.new(x, 6, -0.5), RED)
		add("Part", "Door", Vector3.new(0.4, 2, 9), Vector3.new(x, 4, -4.5), RED)
	end
	add("Part", "CabRoof", Vector3.new(9, 0.6, 9), Vector3.new(0, 9.3, -4.5), RED)
	local lightL = add("Part", "LightBarRed", Vector3.new(3.5, 0.8, 1.2), Vector3.new(-1.9, 10, -6.5), C(255, 40, 40), { Material = Enum.Material.Neon })
	local lightR = add("Part", "LightBarBlue", Vector3.new(3.5, 0.8, 1.2), Vector3.new(1.9, 10, -6.5), C(40, 90, 255), { Material = Enum.Material.Neon })
	self.lights = { lightL, lightR }
	add("Part", "SeatBase", Vector3.new(9, 1, 9), Vector3.new(0, 3.5, -4.5), DARK)

	-- Seats: driver + front passenger, then a row of three.
	local driver: VehicleSeat = add("VehicleSeat", "DriverSeat", Vector3.new(2.6, 1, 2.6), Vector3.new(-2.2, 4.5, -6.5), C(60, 60, 60), {
		MaxSpeed = 0,
		Torque = 0,
		TurnSpeed = 0,
		HeadsUpDisplay = false,
	})
	self.driverSeat = driver
	table.insert(self.seats, driver)
	for _, pos in { Vector3.new(2.2, 4.5, -6.5), Vector3.new(-3, 4.5, -2), Vector3.new(0, 4.5, -2), Vector3.new(3, 4.5, -2) } do
		table.insert(self.seats, add("Seat", "Seat", Vector3.new(2.6, 1, 2.6), pos, C(60, 60, 60)))
	end

	-- Rear body (water tank) with a ladder on top and the tool rack at the back.
	add("Part", "Body", Vector3.new(9, 5, 13), Vector3.new(0, 5.5, 6.5), RED)
	add("Part", "Stripe", Vector3.new(9.1, 0.6, 13.1), Vector3.new(0, 5, 6.5), WHITE)
	for _, x in { -1.5, 1.5 } do
		add("Part", "LadderRail", Vector3.new(0.4, 0.4, 16), Vector3.new(x, 8.3, 4), CHROME)
	end
	for k = 0, 5 do
		add("Part", "LadderRung", Vector3.new(3, 0.3, 0.3), Vector3.new(0, 8.3, -3 + k * 2.8), CHROME)
	end
	add("Part", "RackBoard", Vector3.new(9, 4, 0.4), Vector3.new(0, 5, 13.2), C(90, 90, 95))
	for k, toolId in Truck.toolOrder do
		local holder = add("Part", "Rack_" .. toolId, Vector3.new(2, 3.6, 0.6), Vector3.new(-3.3 + (k - 1) * 2.2, 5, 13.6), C(70, 70, 75))
		holder:SetAttribute("ToolId", toolId)
		self.toolRack[toolId] = holder
	end

	for _, p in parts do
		p.CFrame = cframe * p.CFrame
		if p ~= chassis then
			p.Massless = true
			weldTo(chassis, p)
		end
	end

	local att = Instance.new("Attachment")
	att.Name = "DriveAttachment"
	att.Parent = chassis
	local lv = Instance.new("LinearVelocity")
	lv.Name = "Drive"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.Attachment0
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.new(0, 0, -1)
	lv.SecondaryTangentAxis = Vector3.new(1, 0, 0)
	lv.PlaneVelocity = Vector2.zero
	lv.MaxForce = 4e5
	lv.Parent = chassis
	local av = Instance.new("AngularVelocity")
	av.Name = "Steer"
	av.Attachment0 = att
	av.RelativeTo = Enum.ActuatorRelativeTo.World
	av.AngularVelocity = Vector3.zero
	av.MaxTorque = 1e8
	av.Parent = chassis
	self.drive, self.steer = lv, av

	local horn = Instance.new("Sound")
	horn.Name = "Horn"
	horn.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	horn.PlaybackSpeed = 0.5
	horn.Volume = 1
	horn.Parent = chassis
	self.hornSound = horn

	model:SetAttribute("Locked", false)
	model:SetAttribute("Siren", false)
	model.Parent = workspace
	for _, p in parts do
		p.Anchored = false
	end

	-- The driver owns the physics, so driving feels instant on their phone.
	driver:GetPropertyChangedSignal("Occupant"):Connect(function()
		local hum = driver.Occupant
		local player = hum and Players:GetPlayerFromCharacter(hum.Parent)
		lv.PlaneVelocity = Vector2.zero
		av.AngularVelocity = Vector3.zero
		if chassis:CanSetNetworkOwnership() then
			chassis:SetNetworkOwner(player)
		end
	end)
	if chassis:CanSetNetworkOwnership() then
		chassis:SetNetworkOwner(nil)
	end
	return self
end

function Truck:setLocked(locked: boolean)
	self.model:SetAttribute("Locked", locked)
end

function Truck:setSiren(on: boolean)
	self.model:SetAttribute("Siren", on)
end

function Truck:isSirenOn(): boolean
	return self.model:GetAttribute("Siren") == true
end

function Truck:pivot(): CFrame
	return self.model.PrimaryPart.CFrame
end

function Truck:speed(): number
	return self.model.PrimaryPart.AssemblyLinearVelocity.Magnitude
end

function Truck:seatOf(humanoid: Humanoid): Seat?
	for _, seat in self.seats do
		if seat.Occupant == humanoid then
			return seat
		end
	end
	return nil
end

function Truck:honk(player: Player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or not self:seatOf(hum) then
		return
	end
	local now = os.clock()
	if now - self.lastHorn < Config.HornCooldown then
		return
	end
	self.lastHorn = now
	self.hornSound:Play()
	local cf = self:pivot()
	self.honked:Fire(cf.Position, cf.LookVector)
end

-- Puts a character into a free seat, or next to the truck when all are taken.
function Truck:board(character: Model)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return
	end
	if hum.SeatPart then
		return
	end
	for _, seat in self.seats do
		if not seat.Occupant and seat ~= self.driverSeat then
			character:PivotTo(seat.CFrame * CFrame.new(0, 3, 0))
			seat:Sit(hum)
			return
		end
	end
	self:placeBeside(character)
end

-- Next to the truck: right side, else left, else behind, else on the roof.
function Truck:placeBeside(character: Model)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, self.model }
	local base = self:pivot()
	for _, offset in { CFrame.new(9, 3, 0), CFrame.new(-9, 3, 0), CFrame.new(0, 3, 18), CFrame.new(0, 3, -18) } do
		local spot = base * offset
		if #workspace:GetPartBoundsInBox(spot, Vector3.new(4, 5, 4), params) == 0 then
			character:PivotTo(spot)
			return
		end
	end
	character:PivotTo(base * CFrame.new(0, 12, 4))
end

-- Brings the truck back to the station if it falls below the map.
function Truck:watchFallen(home: CFrame)
	local chassis = self.model.PrimaryPart
	task.spawn(function()
		while chassis.Parent do
			task.wait(1)
			if chassis.Position.Y < -15 then
				for _, seat in self.seats do
					local hum = seat.Occupant
					if hum then
						hum.Sit = false
					end
				end
				chassis.AssemblyLinearVelocity = Vector3.zero
				chassis.AssemblyAngularVelocity = Vector3.zero
				self.model:PivotTo(home * CFrame.new(0, 1, 0))
			end
		end
	end)
end

return Truck
