-- Server entry point: builds the town and the truck, then runs the calls.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Version = require(ReplicatedStorage.Shared.Version)
local CallFlow = require(ReplicatedStorage.Shared.CallFlow)
local Layout = require(script.Parent.Town.Layout)
local Hills = require(script.Parent.Town.Hills)
local Truck = require(script.Parent.Truck)
local ToolService = require(script.Parent.Tools.ToolService)
local CallManager = require(script.Parent.CallManager)
local Traffic = require(script.Parent.Traffic)

print("Fire Department server, build " .. Version)

-- Shared state and remotes for the clients.
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
for _, name in { "Horn", "TeleportToTruck", "CallEnded" } do
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
end
remotes.Parent = ReplicatedStorage
local state = Instance.new("Folder")
state.Name = "GameState"
state.Parent = ReplicatedStorage

-- Ground and town.
local base = Instance.new("Part")
base.Name = "Baseplate"
base.Anchored = true
base.Size = Vector3.new(1024, 4, 1024)
base.CFrame = CFrame.new(0, -2, 0)
base.Color = Color3.fromRGB(106, 170, 80)
base.Material = Enum.Material.Grass
base.TopSurface = Enum.SurfaceType.Smooth
base.Parent = workspace
-- Invisible walls at the map edge, so nobody (and no truck) drives off.
for _, w in { { 0, 500, 1024, 2 }, { 0, -500, 1024, 2 }, { 500, 0, 2, 1024 }, { -500, 0, 2, 1024 } } do
	local wall = Instance.new("Part")
	wall.Name = "EdgeWall"
	wall.Anchored = true
	wall.Transparency = 1
	wall.Size = Vector3.new(w[3], 60, w[4])
	wall.CFrame = CFrame.new(w[1], 30, w[2])
	wall.Parent = workspace
end

local town = Layout.build(workspace)
Hills.build(workspace:FindFirstChild("Town"))
print(string.format("Town: %d buildings, %d parts", #town.buildings, town.partCount))

local spawnPad = Instance.new("SpawnLocation")
spawnPad.Anchored = true
spawnPad.Size = Vector3.new(8, 0.4, 8)
spawnPad.CFrame = town.base.spawn * CFrame.new(0, 0.2, 0)
spawnPad.Neutral = true
spawnPad.Duration = 0
spawnPad.Color = Color3.fromRGB(200, 60, 50)
spawnPad.Parent = workspace

local truck = Truck.spawn(town.base.truckSpawn)
local flow = CallFlow.new(Truck.toolOrder, Config.ToolReturnSeconds)
local tools = ToolService.new(flow, truck)

-- If the truck ever ends up below the map, put it back in the station.
truck:watchFallen(town.base.truckSpawn)

local function updateLock()
	truck:setLocked(not flow:canDepart())
	state:SetAttribute("ToolsOut", tools:toolsOut())
end
tools.changed:Connect(updateLock)
updateLock()

-- Everyone (re)spawns next to the truck, wherever it is.
local function onCharacter(character: Model)
	character:WaitForChild("HumanoidRootPart", 10)
	task.wait(0.1)
	if character.Parent then
		truck:placeBeside(character)
	end
end
local function onPlayer(player: Player)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do
	onPlayer(p)
end

remotes.Horn.OnServerEvent:Connect(function(player)
	truck:honk(player)
end)
remotes.TeleportToTruck.OnServerEvent:Connect(function(player)
	if player.Character then
		truck:board(player.Character)
	end
end)

workspace:SetAttribute("TruckName", truck.model.Name)

local calls = CallManager.new(town, flow, tools, truck, remotes, state)
calls:start()
Traffic.start(town.roads.routes, truck)
