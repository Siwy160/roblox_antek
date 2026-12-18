-- Small build-version label in the corner, so playtest reports name the build.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Version = require(ReplicatedStorage.Shared.Version)

local gui = Instance.new("ScreenGui")
gui.Name = "VersionHud"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0.5, 1)
label.Position = UDim2.new(0.5, 0, 1, -2)
label.Size = UDim2.fromOffset(160, 18)
label.BackgroundTransparency = 1
label.TextColor3 = Color3.new(1, 1, 1)
label.TextStrokeTransparency = 0.4
label.Font = Enum.Font.GothamBold
label.TextSize = 12
label.Text = if game.PlaceVersion > 0 then "build v" .. game.PlaceVersion else "build " .. Version
label.Parent = gui
