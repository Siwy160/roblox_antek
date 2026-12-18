-- Tools on the truck: take/return prompts, the copy in the player's hand,
-- the hose and hydrants, and returning tools of players who leave or die.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Signal = require(script.Parent.Parent.Signal)

local ToolService = {}
ToolService.__index = ToolService

local C = Color3.fromRGB
ToolService.icons = { hose = "💧", crowbar = "🔧", chainsaw = "🪚", flashlight = "🔦" }

-- Builds a tool's look as a model whose Handle points along -Z.
local function makeToolModel(toolId: string): Model
	local model = Instance.new("Model")
	model.Name = toolId
	local function part(name, size, offset, color, props)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(offset)
		p.Color = color
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.Material = Enum.Material.SmoothPlastic
		if props then
			for k, v in props do
				(p :: any)[k] = v
			end
		end
		p.Parent = model
		return p
	end
	local handle
	if toolId == "hose" then
		handle = part("Handle", Vector3.new(0.6, 0.6, 2.4), Vector3.zero, C(40, 40, 40))
		part("Coil", Vector3.new(0.8, 2.6, 2.6), Vector3.new(0, 0, 1.6), C(210, 40, 40), { Shape = Enum.PartType.Cylinder })
		local spray = Instance.new("ParticleEmitter")
		spray.Name = "Spray"
		spray.Enabled = false
		spray.Color = ColorSequence.new(C(150, 200, 255))
		spray.Size = NumberSequence.new(0.4, 1.4)
		spray.Transparency = NumberSequence.new(0.2, 1)
		spray.Speed = NumberRange.new(30, 40)
		spray.Lifetime = NumberRange.new(0.4, 0.6)
		spray.Rate = 60
		spray.SpreadAngle = Vector2.new(6, 6)
		spray.EmissionDirection = Enum.NormalId.Front
		spray.Parent = handle
	elseif toolId == "crowbar" then
		handle = part("Handle", Vector3.new(0.4, 0.4, 3.6), Vector3.zero, C(200, 40, 40), { Material = Enum.Material.Metal })
		part("Hook", Vector3.new(0.4, 1, 0.4), Vector3.new(0, 0.3, -1.8), C(200, 40, 40), { Material = Enum.Material.Metal })
	elseif toolId == "chainsaw" then
		handle = part("Handle", Vector3.new(1, 1.2, 1.8), Vector3.zero, C(240, 130, 20))
		part("Blade", Vector3.new(0.2, 0.6, 2.6), Vector3.new(0, 0, -2.1), C(160, 160, 170), { Material = Enum.Material.Metal })
	else
		handle = part("Handle", Vector3.new(0.7, 0.7, 2), Vector3.zero, C(250, 210, 40))
		part("Lens", Vector3.new(0.9, 0.9, 0.2), Vector3.new(0, 0, -1.05), C(255, 255, 220), { Material = Enum.Material.Neon })
		local light = Instance.new("SpotLight")
		light.Name = "Beam"
		light.Face = Enum.NormalId.Front
		light.Range = 40
		light.Angle = 70
		light.Brightness = 4
		light.Enabled = false
		light.Parent = handle
	end
	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.Position = Vector3.new(0, 0, handle.Size.Z / 2)
	tip.Parent = handle
	model.PrimaryPart = handle
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= handle then
			local w = Instance.new("WeldConstraint")
			w.Part0 = handle
			w.Part1 = p
			w.Parent = p
		end
	end
	return model
end

function ToolService.new(flow, truck)
	local self = setmetatable({}, ToolService)
	self.flow = flow
	self.truck = truck
	self.changed = Signal.new() -- fires when a tool is taken or returned
	self.inHand = {} -- toolId -> Model in the player's hand
	self.onRack = {} -- toolId -> Model on the truck
	self.beams = {} -- userId -> Beam (hose to hydrant)

	for toolId, holder in truck.toolRack do
		local rackModel = makeToolModel(toolId)
		rackModel:PivotTo(holder.CFrame * CFrame.new(0, 0, 0.6) * CFrame.Angles(math.rad(90), 0, 0))
		for _, p in rackModel:GetDescendants() do
			if p:IsA("BasePart") then
				local w = Instance.new("WeldConstraint")
				w.Part0 = holder
				w.Part1 = p
				w.Parent = p
			end
		end
		rackModel.Parent = holder
		self.onRack[toolId] = rackModel

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ToolPrompt"
		prompt.ActionText = "Take"
		prompt.ObjectText = ToolService.icons[toolId]
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
		prompt:SetAttribute("Needs", "rack:" .. toolId)
		prompt.Parent = holder
		CollectionService:AddTag(prompt, "GatedPrompt")
		prompt.Triggered:Connect(function(player)
			self:onRackPrompt(player, toolId)
		end)
	end

	for _, hydrant in CollectionService:GetTagged("Hydrant") do
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Connect"
		prompt.ObjectText = "💧"
		prompt.HoldDuration = 0.5
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
		prompt:SetAttribute("Needs", "hose:unconnected")
		prompt.Parent = hydrant
		CollectionService:AddTag(prompt, "GatedPrompt")
		prompt.Triggered:Connect(function(player)
			self:connectHose(player, hydrant)
		end)
	end

	local function watchCharacter(player: Player, character: Model)
		local hum = character:WaitForChild("Humanoid", 10)
		if hum then
			hum.Died:Connect(function()
				self:playerGone(player)
			end)
		end
	end
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			watchCharacter(player, character)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character)
			watchCharacter(player, character)
		end)
		if player.Character then
			task.spawn(watchCharacter, player, player.Character)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		self:playerGone(player)
	end)
	return self
end

function ToolService:holds(player: Player, toolId: string): boolean
	return self.flow:holding(player.UserId) == toolId
end

function ToolService:hoseConnected(player: Player): boolean
	return self:holds(player, "hose") and player:GetAttribute("HoseConnected") == true
end

function ToolService:handOf(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	return (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
end

function ToolService:onRackPrompt(player: Player, toolId: string)
	local uid = player.UserId
	local held = self.flow:holding(uid)
	if held == toolId then
		self:returnTool(toolId)
		return
	end
	if player:GetAttribute("Carrying") or player:GetAttribute("Helping") then
		return
	end
	if self.flow.holder[toolId] ~= false then
		return -- someone else just took it
	end
	if held then
		self:returnTool(held) -- swap: put the other tool back first
	end
	local hand = self:handOf(player)
	if not hand or not self.flow:takeTool(toolId, uid) then
		return
	end
	local m = makeToolModel(toolId)
	m:PivotTo(hand.CFrame * CFrame.new(0, -hand.Size.Y / 2, -0.8))
	local w = Instance.new("WeldConstraint")
	w.Part0 = hand
	w.Part1 = m.PrimaryPart
	w.Parent = m.PrimaryPart
	m.Parent = player.Character
	local beamLight = m.PrimaryPart:FindFirstChild("Beam")
	if beamLight then
		beamLight.Enabled = true
	end
	self.inHand[toolId] = m
	for _, p in self.onRack[toolId]:GetDescendants() do
		if p:IsA("BasePart") then
			p.Transparency = 1
		end
	end
	player:SetAttribute("HeldTool", toolId)
	player:SetAttribute("HoseConnected", false)
	self.changed:Fire()
end

-- Puts a tool back on the truck, wherever it is.
function ToolService:returnTool(toolId: string)
	local uid = nil
	for _, player in Players:GetPlayers() do
		if self.flow:holding(player.UserId) == toolId then
			uid = player.UserId
			player:SetAttribute("HeldTool", nil)
			player:SetAttribute("HoseConnected", nil)
		end
	end
	if uid and self.beams[uid] then
		self.beams[uid]:Destroy()
		self.beams[uid] = nil
	end
	self.flow:returnTool(toolId)
	if self.inHand[toolId] then
		self.inHand[toolId]:Destroy()
		self.inHand[toolId] = nil
	end
	for _, p in self.onRack[toolId]:GetDescendants() do
		if p:IsA("BasePart") then
			p.Transparency = 0
		end
	end
	self.changed:Fire()
end

function ToolService:playerGone(player: Player)
	local held = self.flow:holding(player.UserId)
	if held then
		self:returnTool(held)
	end
	self.flow:playerGone(player.UserId)
end

function ToolService:connectHose(player: Player, hydrant: BasePart)
	if not self:holds(player, "hose") or player:GetAttribute("HoseConnected") then
		return
	end
	local m = self.inHand.hose
	local from = hydrant:FindFirstChild("HoseAttachment")
	if not m or not from then
		return
	end
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = m.PrimaryPart:FindFirstChild("Tip")
	beam.Width0 = 0.5
	beam.Width1 = 0.5
	beam.Color = ColorSequence.new(C(210, 40, 40))
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Parent = m.PrimaryPart
	self.beams[player.UserId] = beam
	player:SetAttribute("HoseConnected", true)
end

function ToolService:spray(player: Player, on: boolean)
	local m = self.inHand.hose
	if m and self:holds(player, "hose") then
		local spray = m.PrimaryPart:FindFirstChild("Spray")
		if spray then
			spray.Enabled = on
		end
	end
end

function ToolService:toolsOut(): number
	local n = 0
	for toolId in self.onRack do
		if self.inHand[toolId] then
			n += 1
		end
	end
	return n
end

return ToolService
