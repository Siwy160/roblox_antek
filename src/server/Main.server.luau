-- Server entry point.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Version = require(ReplicatedStorage.Shared.Version)

print("Fire Department server, build " .. Version)

local base = Instance.new("Part")
base.Name = "Baseplate"
base.Anchored = true
base.Size = Vector3.new(512, 1, 512)
base.Position = Vector3.new(0, -0.5, 0)
base.Color = Color3.fromRGB(106, 170, 80)
base.Material = Enum.Material.Grass
base.TopSurface = Enum.SurfaceType.Smooth
base.Parent = workspace

local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(8, 1, 8)
spawn.Position = Vector3.new(0, 0.5, 0)
spawn.Neutral = true
spawn.Duration = 0
spawn.Parent = workspace
