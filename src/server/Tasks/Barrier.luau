-- Locked doors (crowbar) and obstacles (chainsaw): something blocks a doorway
-- until a player with the right tool holds the button.
local Common = require(script.Parent.Common)

local Barrier = {}
local C = Color3.fromRGB

function Barrier.spawn(slot, ctx)
	local folder = Instance.new("Folder")
	folder.Name = slot.id
	folder.Parent = ctx.parent
	local handle = Common.handle(folder)
	local size = slot.size or Vector3.new(5, 9, 1)
	local isDoor = slot.kind == "lockedDoor"
	local toolId = if isDoor then "crowbar" else "chainsaw"

	local main
	if isDoor then
		main = Common.part(folder, size, slot.cframe, C(130, 80, 40), { Material = Enum.Material.Wood })
		Common.part(folder, Vector3.new(0.6, 0.6, size.Z + 0.4), slot.cframe * CFrame.new(size.X * 0.3, 0, 0), C(240, 200, 40))
	else
		-- Planks across the doorway (the doorway runs along local Z).
		main = Common.part(folder, size, slot.cframe, C(150, 110, 60), { Transparency = 1 })
		for k = -1, 1 do
			Common.part(folder, Vector3.new(0.5, 1.2, size.Z + 1), slot.cframe * CFrame.new(0, k * 2.6, 0) * CFrame.Angles(math.rad(12 * k), 0, 0), C(170, 120, 60), {
				Material = Enum.Material.WoodPlanks,
			})
		end
	end
	Common.icon(main, if isDoor then "🔧" else "🪚", size.Y / 2 + 1.5)
	local prompt = Common.prompt(main, if isDoor then "Open" else "Cut", if isDoor then "🔒" else "🪵", 1.5, "tool:" .. toolId)
	table.insert(handle.connections, prompt.Triggered:Connect(function(player)
		if not ctx.tools:holds(player, toolId) then
			return
		end
		if handle:finish(player.UserId) then
			for _, p in folder:GetChildren() do
				p:Destroy()
			end
		end
	end))
	return handle
end

return Barrier
