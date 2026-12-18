-- Shared helpers for task modules.
local CollectionService = game:GetService("CollectionService")
local Signal = require(script.Parent.Parent.Signal)

local Common = {}

function Common.part(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, props: { [string]: any }?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- A big tap button. needs: nil (anyone), "empty" (no tool, not carrying),
-- "tool:<id>", "hose:connected", "hose:unconnected".
function Common.prompt(parent: Instance, action: string, object: string, hold: number, needs: string?)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	if needs then
		prompt:SetAttribute("Needs", needs)
		CollectionService:AddTag(prompt, "GatedPrompt")
	end
	prompt.Parent = parent
	return prompt
end

-- A floating icon above a target that says what it needs.
function Common.icon(parent: BasePart, text: string, offsetY: number?)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Icon"
	bb.Size = UDim2.fromOffset(56, 56)
	bb.StudsOffsetWorldSpace = Vector3.new(0, offsetY or 4, 0)
	bb.MaxDistance = 80
	bb.LightInfluence = 0
	bb.Parent = parent
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = text
	label.Parent = bb
	return bb
end

-- A new handle: { completed = Signal, destroy = fn }.
function Common.handle(folder: Instance)
	local handle = { completed = Signal.new(), done = false, connections = {} }
	function handle:finish(userId: number)
		if self.done then
			return false
		end
		self.done = true
		self.completed:Fire(userId)
		return true
	end
	function handle:destroy()
		for _, c in self.connections do
			c:Disconnect()
		end
		folder:Destroy()
	end
	return handle
end

return Common
