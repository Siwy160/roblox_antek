-- Inside a smoke-filled room the screen goes dark and foggy; holding the
-- flashlight lets you see much further.
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local me = Players.LocalPlayer
local normal = { FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart, FogColor = Lighting.FogColor }
local dark = Instance.new("ColorCorrectionEffect")
dark.Name = "SmokeDark"
dark.Enabled = false
dark.Brightness = -0.25
dark.Saturation = -0.6
dark.Parent = Lighting

local function inside(volume: BasePart, pos: Vector3): boolean
	local p = volume.CFrame:PointToObjectSpace(pos)
	local h = volume.Size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y + 2 and math.abs(p.Z) <= h.Z
end

while true do
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local smoky = false
	if root then
		for _, v in CollectionService:GetTagged("SmokeVolume") do
			if v:IsA("BasePart") and inside(v, root.Position) then
				smoky = true
				break
			end
		end
	end
	if smoky then
		local lamp = me:GetAttribute("HeldTool") == "flashlight"
		Lighting.FogColor = Color3.fromRGB(60, 60, 60)
		Lighting.FogStart = 0
		Lighting.FogEnd = if lamp then 45 else 10
		dark.Enabled = not lamp
	elseif dark.Enabled or Lighting.FogEnd ~= normal.FogEnd then
		Lighting.FogEnd = normal.FogEnd
		Lighting.FogStart = normal.FogStart
		Lighting.FogColor = normal.FogColor
		dark.Enabled = false
	end
	task.wait(0.2)
end
