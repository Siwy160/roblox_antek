-- Alarm banner, the task counter, and the stars + scores after each call.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)

local me = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local gui = Instance.new("ScreenGui")
gui.Name = "CallUi"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = me:WaitForChild("PlayerGui")

local function label(parent: Instance, text: string, pos: UDim2, size: UDim2, anchor: Vector2?)
	local l = Instance.new("TextLabel")
	l.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
	l.Position = pos
	l.Size = size
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.3
	l.Text = text
	l.Parent = parent
	return l
end

-- Task counter at the top.
local counter = label(gui, "", UDim2.new(0.5, 0, 0, 44), UDim2.fromOffset(200, 44), Vector2.new(0.5, 0))
local function updateCounter()
	local left, total = state:GetAttribute("TasksLeft"), state:GetAttribute("TasksTotal")
	if not total then
		counter.Text = ""
		return
	end
	local phase = state:GetAttribute("Phase")
	if phase == "PackingUp" then
		local out = state:GetAttribute("ToolsOut") or 0
		counter.Text = if out > 0 then "🧰 " .. out else "🚒 ✅"
	else
		counter.Text = string.format("🔥 %d / %d", total - (left or 0), total)
	end
end
for _, a in { "TasksLeft", "TasksTotal", "Phase", "ToolsOut" } do
	state:GetAttributeChangedSignal(a):Connect(updateCounter)
end
updateCounter()

-- Alarm.
local beep = Instance.new("Sound")
beep.SoundId = "rbxasset://sounds/electronicpingshort.wav"
beep.Volume = 1
beep.Parent = gui
local alarm = label(gui, "🚨🚒🔥", UDim2.fromScale(0.5, 0.3), UDim2.fromOffset(320, 110))
alarm.Visible = false

local function showAlarm()
	alarm.Visible = true
	task.spawn(function()
		for _ = 1, 4 do
			beep:Play()
			alarm.Size = UDim2.fromOffset(360, 124)
			TweenService:Create(alarm, TweenInfo.new(0.35), { Size = UDim2.fromOffset(300, 100) }):Play()
			task.wait(0.6)
		end
		alarm.Visible = false
	end)
end
state:GetAttributeChangedSignal("CallNumber"):Connect(showAlarm)

-- Results: stars and one row per player (avatar + points).
local results = Instance.new("Frame")
results.AnchorPoint = Vector2.new(0.5, 0.5)
results.Position = UDim2.fromScale(0.5, 0.5)
results.Size = UDim2.fromOffset(340, 300)
results.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
results.BackgroundTransparency = 0.15
results.Visible = false
results.Parent = gui
Instance.new("UICorner").Parent = results
local starsLabel = label(results, "", UDim2.new(0.5, 0, 0, 40), UDim2.fromOffset(300, 64))
local list = Instance.new("Frame")
list.Position = UDim2.new(0, 20, 0, 86)
list.Size = UDim2.new(1, -40, 1, -96)
list.BackgroundTransparency = 1
list.Parent = results
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.Parent = list

remotes:WaitForChild("CallEnded").OnClientEvent:Connect(function(stars: number, rows, _seconds: number)
	starsLabel.Text = string.rep("⭐", stars) .. string.rep("☆", 3 - stars)
	for _, c in list:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	for i, row in rows do
		if i > 5 then
			break
		end
		local f = Instance.new("Frame")
		f.Size = UDim2.new(1, 0, 0, 36)
		f.BackgroundTransparency = 1
		f.Parent = list
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromOffset(36, 36)
		img.BackgroundTransparency = 1
		img.Parent = f
		task.spawn(function()
			local ok, url = pcall(Players.GetUserThumbnailAsync, Players, row.userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
			if ok then
				img.Image = url
			end
		end)
		local p = Players:GetPlayerByUserId(row.userId)
		local name = label(f, if p then p.DisplayName else "", UDim2.new(0, 44, 0.5, 0), UDim2.new(1, -110, 0.8, 0), Vector2.new(0, 0.5))
		name.TextXAlignment = Enum.TextXAlignment.Left
		label(f, tostring(row.points) .. " ✋", UDim2.new(1, 0, 0.5, 0), UDim2.fromOffset(70, 30), Vector2.new(1, 0.5))
	end
	results.Visible = true
	task.delay(Config.ResultsSeconds, function()
		results.Visible = false
	end)
end)
