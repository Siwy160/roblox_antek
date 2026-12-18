-- Truck buttons and signs: siren lights, "pack the tools" notice for the
-- driver, the horn for anyone in the truck, and the teleport-to-truck button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local me = Players.LocalPlayer
local truck = workspace:WaitForChild("FireTruck")
local chassis = truck:WaitForChild("Chassis") :: BasePart
local driverSeat = truck:WaitForChild("DriverSeat")
local lights = { truck:WaitForChild("LightBarRed"), truck:WaitForChild("LightBarBlue") }
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local ICONS = { hose = "💧", crowbar = "🔧", chainsaw = "🪚", flashlight = "🔦" }

local gui = Instance.new("ScreenGui")
gui.Name = "TruckUi"
gui.ResetOnSpawn = false
gui.Parent = me:WaitForChild("PlayerGui")

local function button(text: string, pos: UDim2, size: number): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = pos
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = Color3.fromRGB(200, 40, 40)
	b.BackgroundTransparency = 0.1
	b.TextScaled = true
	b.Text = text
	b.Visible = false
	b.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = b
	return b
end

local horn = button("📯", UDim2.new(1, -16, 0.42, 0), 76)
local teleport = button("🚒", UDim2.new(1, -16, 0.42, 0), 84)
local packNotice = Instance.new("TextLabel")
packNotice.AnchorPoint = Vector2.new(0.5, 0)
packNotice.Position = UDim2.new(0.5, 0, 0, 70)
packNotice.Size = UDim2.fromOffset(260, 56)
packNotice.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
packNotice.BackgroundTransparency = 0.3
packNotice.TextScaled = true
packNotice.TextColor3 = Color3.new(1, 1, 1)
packNotice.Visible = false
packNotice.Parent = gui
Instance.new("UICorner").Parent = packNotice

local lastHorn = -math.huge
horn.Activated:Connect(function()
	if os.clock() - lastHorn < Config.HornCooldown then
		return
	end
	lastHorn = os.clock()
	remotes.Horn:FireServer()
end)
teleport.Activated:Connect(function()
	remotes.TeleportToTruck:FireServer()
	teleport.Visible = false
end)

local movingSince, farSince = nil, nil
local stuckSince, lastPos = nil, nil
local flash = false
while true do
	local now = os.clock()
	local character = me.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local seat = hum and hum.SeatPart
	local inTruck = seat ~= nil and seat:IsDescendantOf(truck)

	-- Siren lights.
	flash = not flash
	local siren = truck:GetAttribute("Siren") == true
	lights[1].Transparency = if siren and flash then 0.7 else 0
	lights[2].Transparency = if siren and not flash then 0.7 else 0

	-- Driver: which tools are still missing.
	if seat == driverSeat and truck:GetAttribute("Locked") then
		local missing = {}
		for _, p in Players:GetPlayers() do
			local t = p:GetAttribute("HeldTool")
			if t then
				table.insert(missing, ICONS[t] or "?")
			end
		end
		packNotice.Text = "🧰❗ " .. table.concat(missing, " ")
		packNotice.Visible = true
	else
		packNotice.Visible = false
	end

	-- Horn: anyone sitting in the truck.
	horn.Visible = inTruck
	horn.BackgroundTransparency = if now - lastHorn < Config.HornCooldown then 0.6 else 0.1

	-- Teleport: not in the truck while it drives away, or far from it for a while.
	local moving = chassis.AssemblyLinearVelocity.Magnitude > 4 and driverSeat.Occupant ~= nil
	movingSince = if moving then (movingSince or now) else nil
	local far = root and (root.Position - chassis.Position).Magnitude > 80 or (hum ~= nil and hum.Health > 0 and root == nil)
	farSince = if far then (farSince or now) else nil
	-- Stuck: barely moved for a while, not seated, not right next to the truck.
	if root and not inTruck and lastPos and (root.Position - lastPos).Magnitude < 2 and (root.Position - chassis.Position).Magnitude > 20 then
		stuckSince = stuckSince or now
	else
		stuckSince = nil
		lastPos = root and root.Position
	end
	local delay = Config.TeleportButtonDelay
	teleport.Visible = not inTruck
		and hum ~= nil
		and hum.Health > 0
		and ((movingSince ~= nil and now - movingSince >= delay)
			or (farSince ~= nil and now - farSince >= delay)
			or (stuckSince ~= nil and now - stuckSince >= 20))
	task.wait(0.3)
end
