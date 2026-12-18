-- Fuse box (electricity) and gas valve: hold the button, no tool needed.
local Common = require(script.Parent.Common)

local Utility = {}
local C = Color3.fromRGB

function Utility.spawn(slot, ctx)
	local folder = Instance.new("Folder")
	folder.Name = slot.id
	folder.Parent = ctx.parent
	local handle = Common.handle(folder)
	local isFuse = slot.kind == "fuseBox"
	local main
	if isFuse then
		main = Common.part(folder, Vector3.new(2, 2.6, 0.6), slot.cframe, C(120, 120, 130))
		Common.part(folder, Vector3.new(1.2, 1.2, 0.1), slot.cframe * CFrame.new(0, 0.2, 0.35), C(250, 210, 40), { Material = Enum.Material.Neon })
	else
		Common.part(folder, Vector3.new(0.5, 4, 0.5), slot.cframe * CFrame.new(0, -1, 0), C(200, 170, 40))
		main = Common.part(folder, Vector3.new(0.4, 1.8, 1.8), slot.cframe * CFrame.new(0, 0.5, 0.4) * CFrame.Angles(0, math.rad(90), 0), C(210, 40, 40), {
			Shape = Enum.PartType.Cylinder,
		})
	end
	Common.icon(main, if isFuse then "⚡" else "⛽", 2.5)
	local prompt = Common.prompt(main, if isFuse then "Switch off" else "Close", if isFuse then "⚡" else "⛽", 1.5, nil)
	table.insert(handle.connections, prompt.Triggered:Connect(function(player)
		if handle:finish(player.UserId) then
			prompt:Destroy()
			local icon = main:FindFirstChild("Icon")
			if icon then
				icon:Destroy()
			end
			Common.icon(main, "✅", 2.5)
			if isFuse then
				for _, p in folder:GetChildren() do
					if p:IsA("BasePart") and p.Material == Enum.Material.Neon then
						p.Material = Enum.Material.SmoothPlastic
						p.Color = C(60, 60, 60)
					end
				end
			end
		end
	end))
	return handle
end

return Utility
