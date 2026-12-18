-- Check a room: walk into it holding the flashlight.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Common = require(script.Parent.Common)

local RoomCheck = {}

function RoomCheck.spawn(slot, ctx)
	local folder = Instance.new("Folder")
	folder.Name = slot.id
	folder.Parent = ctx.parent
	local handle = Common.handle(folder)
	local volume = Common.part(folder, slot.size, slot.cframe, Color3.new(1, 1, 1), {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	local icon = Common.icon(volume, "🔦❓", 0)
	icon.Size = UDim2.fromOffset(80, 40)
	local half = slot.size / 2

	local acc = 0
	table.insert(handle.connections, RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 or handle.done then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and ctx.tools:holds(player, "flashlight") then
				local p = volume.CFrame:PointToObjectSpace(root.Position)
				if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y + 2 and math.abs(p.Z) <= half.Z then
					if handle:finish(player.UserId) then
						icon:Destroy()
						Common.icon(volume, "✅", 0)
					end
					return
				end
			end
		end
	end))
	return handle
end

return RoomCheck
