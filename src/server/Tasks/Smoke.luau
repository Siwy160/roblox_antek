-- A smoke-filled room: dark inside (a flashlight helps). Cut open the boarded
-- window with the chainsaw to let the smoke out.
local Common = require(script.Parent.Common)

local Smoke = {}

function Smoke.spawn(slot, ctx)
	local folder = Instance.new("Folder")
	folder.Name = slot.id
	folder.Parent = ctx.parent
	local handle = Common.handle(folder)

	local volume = Common.part(folder, slot.size, slot.cframe, Color3.new(0.3, 0.3, 0.3), {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	volume:AddTag("SmokeVolume")
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(90, 90, 90)
	smoke.Opacity = 0.35
	smoke.Size = 10
	smoke.RiseVelocity = 1
	smoke.Parent = volume

	local board = Common.part(folder, slot.ventSize + Vector3.new(0.4, 0.4, 0.2), slot.vent, Color3.fromRGB(110, 80, 50), {
		Material = Enum.Material.WoodPlanks,
	})
	Common.icon(board, "🪚", 3.5)
	local prompt = Common.prompt(board, "Cut", "💨", 1.5, "tool:chainsaw")
	table.insert(handle.connections, prompt.Triggered:Connect(function(player)
		if not ctx.tools:holds(player, "chainsaw") then
			return
		end
		if handle:finish(player.UserId) then
			board:Destroy()
			volume:RemoveTag("SmokeVolume")
			smoke.Enabled = false
		end
	end))
	return handle
end

return Smoke
