-- People, animals and the stretcher: pick them up with empty hands and carry
-- them into the green safe-zone circle. The stretcher is slow alone and normal
-- speed when a second player helps (stays close by).
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Common = require(script.Parent.Common)

local Rescue = {}
local C = Color3.fromRGB
local WALK = 16
local SHIRTS = { C(230, 80, 80), C(80, 160, 230), C(250, 200, 60), C(120, 200, 120), C(200, 120, 220) }

local function figure(kind: string, rng: Random): Model
	local model = Instance.new("Model")
	model.Name = kind
	local function part(name, size, pos, color, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(pos)
		p.Color = color
		p.Anchored = true
		p.CanCollide = false
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.Parent = model
		return p
	end
	local primary
	if kind == "person" then
		part("Legs", Vector3.new(2, 1.6, 1), Vector3.new(0, 0.8, 0), C(50, 70, 140))
		primary = part("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 2.6, 0), SHIRTS[rng:NextInteger(1, #SHIRTS)])
		part("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.2, 0), C(250, 205, 150))
	elseif kind == "animal" then
		local dog = rng:NextInteger(1, 2) == 1
		local fur = if dog then C(150, 100, 50) else C(140, 140, 150)
		local s = if dog then 1 else 0.75
		primary = part("Body", Vector3.new(1.4, 1.2, 2.4) * s, Vector3.new(0, 1 * s, 0), fur)
		part("Head", Vector3.new(1.1, 1.1, 1.1) * s, Vector3.new(0, 1.8 * s, -1.4 * s), fur)
		part("Tail", Vector3.new(0.3, 0.3, 1) * s, Vector3.new(0, 1.5 * s, 1.5 * s), fur)
		for _, x in { -0.45, 0.45 } do
			part("Ear", Vector3.new(0.3, 0.4, 0.3) * s, Vector3.new(x * s, 2.5 * s, -1.4 * s), fur)
		end
	else
		primary = part("Board", Vector3.new(2.4, 0.4, 6), Vector3.new(0, 1.2, 0), C(240, 240, 240))
		part("Cross", Vector3.new(1.2, 0.05, 0.4), Vector3.new(0, 1.42, 2.5), C(220, 30, 30))
		part("Body", Vector3.new(2, 1, 2.2), Vector3.new(0, 1.9, -0.2), SHIRTS[rng:NextInteger(1, #SHIRTS)])
		part("Head", Vector3.new(1.1, 1.1, 1.1), Vector3.new(0, 1.95, -2.1), C(250, 205, 150))
		part("Legs", Vector3.new(1.8, 0.9, 2.3), Vector3.new(0, 1.85, 2.1), C(50, 70, 140))
	end
	model.PrimaryPart = primary
	primary.PivotOffset = CFrame.new(0, -primary.Position.Y, 0) -- pivot at the feet
	for _, p in model:GetChildren() do
		if p ~= primary then
			local w = Instance.new("WeldConstraint")
			w.Part0 = primary
			w.Part1 = p
			w.Parent = p
		end
	end
	return model
end

local CARRY = {
	person = CFrame.new(0, 2.2, 0.4) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.new(0, -2.6, 0),
	animal = CFrame.new(0, -0.2, -1.6) * CFrame.new(0, -1, 0),
	stretcher = CFrame.new(0, -2.4, -4.2),
}

function Rescue.spawn(slot, ctx)
	local folder = Instance.new("Folder")
	folder.Name = slot.id
	folder.Parent = ctx.parent
	local handle = Common.handle(folder)
	local kind = slot.kind
	local model = figure(kind, ctx.rng)
	model:PivotTo(slot.cframe)
	model.Parent = folder
	local primary = model.PrimaryPart
	Common.icon(primary, if kind == "animal" then "🐾" elseif kind == "stretcher" then "🚑" else "🆘", 4)
	local prompt = Common.prompt(primary, if kind == "stretcher" then "Lift" else "Pick up", "🤲", 0.5, "empty")

	local carrier: Player? = nil
	local helper: Player? = nil
	local carryWeld: WeldConstraint? = nil

	local function setAnchored(anchored: boolean)
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = anchored
				p.Massless = not anchored
			end
		end
	end

	local function humanoidOf(player: Player?): Humanoid?
		local character = player and player.Character
		return character and character:FindFirstChildOfClass("Humanoid")
	end

	local function release()
		if carryWeld then
			carryWeld:Destroy()
			carryWeld = nil
		end
		local hum = humanoidOf(carrier)
		if hum then
			hum.WalkSpeed = WALK
		end
		if carrier then
			carrier:SetAttribute("Carrying", nil)
		end
		if helper then
			helper:SetAttribute("Helping", nil)
		end
		carrier, helper = nil, nil
		setAnchored(true)
	end

	local function reset()
		release()
		model:PivotTo(slot.cframe)
		prompt.ActionText = if kind == "stretcher" then "Lift" else "Pick up"
		prompt:SetAttribute("Off", false)
	end

	table.insert(handle.connections, prompt.Triggered:Connect(function(player)
		if handle.done or player:GetAttribute("Carrying") or player:GetAttribute("HeldTool") or player:GetAttribute("Helping") then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local hum = humanoidOf(player)
		if not root or not hum or hum.Health <= 0 then
			return
		end
		if carrier == nil then
			carrier = player
			player:SetAttribute("Carrying", slot.id)
			model:PivotTo(root.CFrame * CARRY[kind])
			setAnchored(false)
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = primary
			w.Parent = primary
			carryWeld = w
			if kind == "stretcher" then
				hum.WalkSpeed = WALK * Config.StretcherSoloSpeedFactor
				prompt.ActionText = "Help"
			else
				prompt:SetAttribute("Off", true)
			end
		elseif kind == "stretcher" and helper == nil and player ~= carrier then
			helper = player
			player:SetAttribute("Helping", slot.id)
			prompt:SetAttribute("Off", true)
		end
	end))

	table.insert(handle.connections, ctx.playerGone:Connect(function(player)
		if player == carrier then
			reset()
		elseif player == helper then
			helper:SetAttribute("Helping", nil)
			helper = nil
			prompt:SetAttribute("Off", false)
		end
	end))

	local acc = 0
	local lastPos, stillFor = nil, 0
	table.insert(handle.connections, RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 or not carrier then
			return
		end
		acc = 0
		local root = carrier.Character and carrier.Character:FindFirstChild("HumanoidRootPart")
		local hum = humanoidOf(carrier)
		if not root or not hum or hum.Health <= 0 or not carryWeld or not carryWeld.Parent then
			reset()
			return
		end
		-- A carrier who stands still for 45 s puts the patient back, so others can try.
		if lastPos and (root.Position - lastPos).Magnitude < 1 then
			stillFor += 0.2
			if stillFor >= 45 then
				stillFor = 0
				reset()
				return
			end
		else
			stillFor = 0
		end
		lastPos = root.Position
		if kind == "stretcher" then
			local helperRoot = helper and helper.Character and helper.Character:FindFirstChild("HumanoidRootPart")
			if helper and (not helperRoot or (helperRoot.Position - root.Position).Magnitude > 20) then
				helper:SetAttribute("Helping", nil)
				helper = nil
				prompt:SetAttribute("Off", false)
			end
			local close = helperRoot and (helperRoot.Position - root.Position).Magnitude <= 12
			hum.WalkSpeed = if close then WALK else WALK * Config.StretcherSoloSpeedFactor
		end
		local flat = Vector3.new(root.Position.X - ctx.safeZone.X, 0, root.Position.Z - ctx.safeZone.Z)
		if flat.Magnitude <= ctx.safeRadius + 1 then
			local who = carrier
			release()
			local spot = ctx.safeZone + Vector3.new(ctx.rng:NextInteger(-2, 2), 0, ctx.rng:NextInteger(-2, 2))
			model:PivotTo(CFrame.new(spot) * slot.cframe.Rotation)
			prompt:SetAttribute("Off", true)
			handle:finish(who.UserId)
		end
	end))

	local baseDestroy = handle.destroy
	function handle:destroy()
		release()
		baseDestroy(self)
	end
	return handle
end

return Rescue
