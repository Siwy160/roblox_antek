-- Server entry point: reads the town from the place and builds the truck, then runs the calls.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Version = require(ReplicatedStorage.Shared.Version)
local CallFlow = require(ReplicatedStorage.Shared.CallFlow)
local Reader = require(script.Parent.Town.Reader)
local Truck = require(script.Parent.Truck)
local ToolService = require(script.Parent.Tools.ToolService)
local CallManager = require(script.Parent.CallManager)
local Traffic = require(script.Parent.Traffic)

print("Fire Department server, build " .. if game.PlaceVersion > 0 then "v" .. game.PlaceVersion else Version)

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

-- The town lives in the place (baked once in Studio); read it.
local town = Reader.read(workspace, { keepMarkers = Config.Debug })
print(string.format("Town: %d buildings, %d parts", #town.buildings, town.partCount))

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
