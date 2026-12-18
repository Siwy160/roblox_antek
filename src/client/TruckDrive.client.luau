-- Drives the truck while the local player sits in the driver's seat.
-- The server gives the driver physics ownership, so this runs on their phone.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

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

local speed = 0

local function approach(v: number, target: number, step: number): number
	if v < target then
		return math.min(v + step, target)
	end
	return math.max(v - step, target)
end

RunService.Heartbeat:Connect(function(dt)
	local character = me.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.SeatPart ~= seat then
		speed = 0
		return
	end
	local throttle = seat.ThrottleFloat
	if truck:GetAttribute("Locked") then
		throttle = 0
	end
	local target = if throttle > 0 then throttle * MAX_SPEED elseif throttle < 0 then throttle * REVERSE_SPEED else 0
	local rate = if target == 0 then COAST elseif math.sign(target) ~= math.sign(speed) and speed ~= 0 then BRAKE else ACCEL
	speed = approach(speed, target, rate * dt)
	drive.PlaneVelocity = Vector2.new(speed, 0)
	local grip = math.clamp(math.abs(speed) / 12, 0, 1) * math.sign(speed)
	steer.AngularVelocity = Vector3.new(0, -seat.SteerFloat * TURN_RATE * grip, 0)
end)
