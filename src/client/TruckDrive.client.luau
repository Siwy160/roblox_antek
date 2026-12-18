-- Drives the truck while the local player sits in the driver's seat.
-- Phones get big buttons: steer left/right on the left, gas/brake on the right,
-- plus an exit button. Keyboard/gamepad still work through the VehicleSeat.
-- The server gives the driver physics ownership, so this runs on their device.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MAX_SPEED = 50
local REVERSE_SPEED = 18
local ACCEL = 22
local BRAKE = 60
local COAST = 18
local TURN_RATE = 1.3 -- radians per second at speed

local me = Players.LocalPlayer
local truck = workspace:WaitForChild("FireTruck")
local seat = truck:WaitForChild("DriverSeat") :: VehicleSeat
local chassis = truck:WaitForChild("Chassis")
local drive = chassis:WaitForChild("Drive") :: LinearVelocity
local steer = chassis:WaitForChild("Steer") :: AngularVelocity

-- On-screen controls -------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "DriveControls"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = me:WaitForChild("PlayerGui")

local held = { left = false, right = false, gas = false, brake = false }

local function makeButton(name: string, text: string, color: Color3, anchor: Vector2, pos: UDim2, size: Vector2)
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = anchor
	b.Position = pos
	b.Size = UDim2.fromOffset(size.X, size.Y)
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.25
	b.AutoButtonColor = false
	b.TextScaled = true
	b.Font = Enum.Font.FredokaOne
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.4
	stroke.Parent = b
	return b
end

local function hold(button: GuiButton, key: string)
	local touches = 0
	local function set(on: boolean)
		held[key] = on
		button.BackgroundTransparency = if on then 0 else 0.25
	end
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			touches += 1
			set(true)
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			touches = math.max(touches - 1, 0)
			if touches == 0 then
				set(false)
			end
		end
	end)
end

local BIG = Vector2.new(110, 110)
local GREY, GREEN, RED = Color3.fromRGB(60, 60, 70), Color3.fromRGB(40, 170, 70), Color3.fromRGB(200, 50, 50)
hold(makeButton("Left", "◀", GREY, Vector2.new(0, 1), UDim2.new(0, 20, 1, -24), BIG), "left")
hold(makeButton("Right", "▶", GREY, Vector2.new(0, 1), UDim2.new(0, 145, 1, -24), BIG), "right")
hold(makeButton("Gas", "▲", GREEN, Vector2.new(1, 1), UDim2.new(1, -20, 1, -150), BIG), "gas")
hold(makeButton("Brake", "▼", RED, Vector2.new(1, 1), UDim2.new(1, -20, 1, -24), Vector2.new(110, 110)), "brake")
local exit = makeButton("Exit", "🚪 ✖", Color3.fromRGB(240, 150, 30), Vector2.new(0, 0), UDim2.new(0, 20, 0, 60), Vector2.new(100, 60))

-- An exit button for every truck seat (passengers too), shown by the loop below.
exit.Activated:Connect(function()
	local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		hum.Sit = false
		hum.Jump = true
	end
end)

local touchGui: ScreenGui? = nil
local function setDefaultTouchControls(visible: boolean)
	touchGui = touchGui or me.PlayerGui:FindFirstChild("TouchGui") :: ScreenGui?
	if touchGui then
		touchGui.Enabled = visible
	end
end

-- Driving --------------------------------------------------------------------
local speed = 0
local wasDriving = false

local function approach(v: number, target: number, step: number): number
	if v < target then
		return math.min(v + step, target)
	end
	return math.max(v - step, target)
end

RunService.Heartbeat:Connect(function(dt)
	local character = me.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local seatPart = hum and hum.SeatPart
	local inTruck = seatPart ~= nil and seatPart:IsDescendantOf(truck)
	local driving = seatPart == seat
	local onPhone = UserInputService.TouchEnabled

	-- Buttons: driving controls for the driver, exit for anyone in the truck.
	gui.Enabled = inTruck
	for _, name in { "Left", "Right", "Gas", "Brake" } do
		(gui:FindFirstChild(name) :: GuiObject).Visible = driving and onPhone
	end
	if driving ~= wasDriving then
		setDefaultTouchControls(not driving)
		wasDriving = driving
		if not driving then
			for k in held do
				held[k] = false
			end
		end
	end
	if not driving then
		speed = 0
		return
	end

	-- Gas forward; brake slows down, then reverses once stopped.
	local throttle, steerInput
	if held.gas or held.brake or held.left or held.right then
		throttle = (if held.gas then 1 else 0) - (if held.brake then 1 else 0)
		steerInput = (if held.right then 1 else 0) - (if held.left then 1 else 0)
	else
		throttle = seat.ThrottleFloat
		steerInput = seat.SteerFloat
	end
	if truck:GetAttribute("Locked") then
		throttle = 0
	end
	local target = if throttle > 0 then throttle * MAX_SPEED elseif throttle < 0 then throttle * REVERSE_SPEED else 0
	local braking = target ~= 0 and speed ~= 0 and math.sign(target) ~= math.sign(speed)
	local rate = if target == 0 then COAST elseif braking then BRAKE else ACCEL
	speed = approach(speed, target, rate * dt)
	drive.PlaneVelocity = Vector2.new(speed, 0)
	-- Steering works even when nearly stopped, so a child can turn on the spot a little.
	local grip = math.clamp(math.abs(speed) / 12, 0.35, 1) * (if speed < -0.5 then -1 else 1)
	steer.AngularVelocity = Vector3.new(0, -steerInput * TURN_RATE * grip, 0)
end)
