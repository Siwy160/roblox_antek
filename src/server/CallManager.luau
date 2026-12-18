-- Runs the endless series of calls: picks a building and tasks, spawns them,
-- tracks completions and shows the result, then starts the next call.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local TaskPicker = require(ReplicatedStorage.Shared.TaskPicker)
local Scoring = require(ReplicatedStorage.Shared.Scoring)
local Signal = require(script.Parent.Signal)

local CallManager = {}
CallManager.__index = CallManager

local Tasks = script.Parent.Tasks
local MODULES = {
	fire = require(Tasks.Fire),
	lockedDoor = require(Tasks.Barrier),
	obstacle = require(Tasks.Barrier),
	person = require(Tasks.Rescue),
	animal = require(Tasks.Rescue),
	stretcher = require(Tasks.Rescue),
	smokeRoom = require(Tasks.Smoke),
	roomCheck = require(Tasks.RoomCheck),
	fuseBox = require(Tasks.Utility),
	gasValve = require(Tasks.Utility),
}
local RESCUE = { person = true, animal = true, stretcher = true }
local ARRIVE_DISTANCE = 70
local CALL_TIMEOUT = 8 * 60 -- a call that can't be finished ends anyway
local SAFE_RADIUS = 4

function CallManager.new(town, flow, tools, truck, remotes, state: Folder)
	local self = setmetatable({}, CallManager)
	self.town, self.flow, self.tools, self.truck = town, flow, tools, truck
	self.remotes, self.state = remotes, state
	self.picker = TaskPicker.new(Config)
	self.rng = Random.new()
	self.callNumber = 0
	self.playerGone = Signal.new()
	self.byId = {}
	for _, b in town.buildings do
		self.byId[b.id] = b
	end
	self.folder = Instance.new("Folder")
	self.folder.Name = "CallTasks"
	self.folder.Parent = workspace

	Players.PlayerRemoving:Connect(function(player)
		self.playerGone:Fire(player)
	end)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			local hum = character:WaitForChild("Humanoid", 10)
			if hum then
				hum.Died:Connect(function()
					self.playerGone:Fire(player)
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	return self
end

local function marker(parent: Instance, building)
	local cf, size = building.model:GetBoundingBox()
	local top = cf.Position + Vector3.new(0, size.Y / 2, 0)
	local beam = Instance.new("Part")
	beam.Name = "TargetBeam"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(255, 70, 40)
	beam.Transparency = 0.5
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(120, 3, 3)
	beam.CFrame = CFrame.new(top + Vector3.new(0, 60, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beam.Parent = parent
	local bb = Instance.new("BillboardGui")
	bb.Name = "TargetIcon"
	bb.Size = UDim2.fromOffset(70, 70)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.StudsOffsetWorldSpace = Vector3.new(0, -54, 0) -- just above the roof
	bb.Parent = beam
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = "🔥"
	label.Parent = bb
	return function()
		beam:Destroy()
	end
end

local function safeZone(parent: Instance, pos: Vector3)
	local ring = Instance.new("Part")
	ring.Name = "SafeZone"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(60, 220, 90)
	ring.Transparency = 0.4
	ring.Size = Vector3.new(0.3, SAFE_RADIUS * 2, SAFE_RADIUS * 2)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = parent
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(56, 56)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	bb.LightInfluence = 0
	bb.Parent = ring
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = "⛑️"
	label.Parent = bb
	return ring
end

function CallManager:runCall()
	local ok, err = pcall(self.runCallInner, self)
	-- Clean up whatever the call left behind, even after an error.
	for _, h in self.handles or {} do
		pcall(h.destroy, h)
	end
	self.handles = nil
	if self.callFolder then
		self.callFolder:Destroy()
		self.callFolder = nil
	end
	if not ok then
		error(err, 0)
	end
end

function CallManager:runCallInner()
	self.callNumber += 1
	local n = self.callNumber
	local list = {}
	for _, b in self.town.buildings do
		table.insert(list, { id = b.id, tier = b.tier })
	end
	local buildingId = self.picker.pickBuilding(n, list, self.rng, self.lastBuilding)
	self.lastBuilding = buildingId
	local building = self.byId[buildingId]
	local ids = self.picker.pickTasks(n, building.slots, building.tier, self.rng)
	local slotById = {}
	for _, s in building.slots do
		slotById[s.id] = s
	end

	local folder = Instance.new("Folder")
	folder.Name = "Call" .. n
	folder.Parent = self.folder
	self.callFolder = folder
	local ctx = {
		parent = folder,
		tools = self.tools,
		rng = self.rng,
		safeZone = building.safeZone,
		safeRadius = SAFE_RADIUS,
		playerGone = self.playerGone,
	}
	local needsSafeZone = false
	for _, id in ids do
		if RESCUE[slotById[id].kind] then
			needsSafeZone = true
		end
	end
	if needsSafeZone then
		safeZone(folder, building.safeZone)
	end
	local clearMarker = marker(folder, building)

	local tally = Scoring.newTally()
	local now = os.clock()
	self.flow:startCall(ids, now)
	local handles = {}
	self.handles = handles
	local doneSignal = Instance.new("BindableEvent")
	local left = #ids
	for _, id in ids do
		local slot = slotById[id]
		local ok, handle = pcall(MODULES[slot.kind].spawn, slot, ctx)
		if not ok then
			warn("task spawn failed", id, handle)
			-- Never let a broken task block the call.
			self.flow:completeTask(id, 0, os.clock())
			left -= 1
		else
			table.insert(handles, handle)
			handle.completed:Connect(function(userId: number)
				if self.flow:completeTask(id, userId, os.clock()) then
					tally:add(userId, slot.kind)
					left -= 1
					self.state:SetAttribute("TasksLeft", left)
					if left == 0 then
						doneSignal:Fire()
					end
				end
			end)
		end
	end

	self.state:SetAttribute("CallNumber", n)
	self.state:SetAttribute("TargetPosition", building.entrance)
	self.state:SetAttribute("TasksTotal", #ids)
	self.state:SetAttribute("TasksLeft", left)
	self.state:SetAttribute("Phase", "Responding")
	self.truck:setSiren(true)
	print(string.format("Call %d: %s (%s), tasks: %s", n, buildingId, building.tier, table.concat(ids, ", ")))

	local arrival
	arrival = RunService.Heartbeat:Connect(function()
		local dist = (self.truck:pivot().Position - building.entrance).Magnitude
		if dist <= ARRIVE_DISTANCE then
			self.flow:arrive()
			self.truck:setSiren(false)
			self.state:SetAttribute("Phase", "OnScene")
			arrival:Disconnect()
		end
	end)

	local timedOut = false
	if left > 0 then
		local timer = task.delay(CALL_TIMEOUT, function()
			timedOut = true
			warn("call timed out with tasks left:", left)
			for _, id in ids do
				self.flow:completeTask(id, 0, os.clock())
			end
			doneSignal:Fire()
		end)
		doneSignal.Event:Wait()
		task.cancel(timer)
	end
	doneSignal:Destroy()
	if arrival.Connected then
		arrival:Disconnect()
	end
	self.truck:setSiren(false)
	self.state:SetAttribute("Phase", "PackingUp")
	local elapsed = self.flow:elapsed(os.clock())
	local stars = if timedOut then 1 else Scoring.stars(elapsed, #ids)
	self.remotes.CallEnded:FireAllClients(stars, tally:results(), math.floor(elapsed))
	print(string.format("Call %d done in %ds: %d stars", n, elapsed, stars))

	clearMarker()
	task.wait(Config.ResultsSeconds)
end

function CallManager:start()
	task.spawn(function()
		-- Wait for the first player, so the first alarm isn't missed.
		while #Players:GetPlayers() == 0 do
			task.wait(1)
		end
		task.wait(3)
		while true do
			local ok, err = pcall(self.runCall, self)
			if not ok then
				warn("call failed:", err)
				task.wait(2)
			end
		end
	end)
	-- Tools still out 20 s after a call fly back to the truck.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, toolId in self.flow:toolsToAutoReturn(os.clock()) do
				self.tools:returnTool(toolId)
			end
		end
	end)
end

return CallManager
