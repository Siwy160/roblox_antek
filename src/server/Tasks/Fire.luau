-- A fire: hold the button with a hose that is connected to a hydrant.
local Common = require(script.Parent.Common)

local Fire = {}

function Fire.spawn(slot, ctx)
	local folder = Instance.new("Folder")
	folder.Name = slot.id
	folder.Parent = ctx.parent
	local handle = Common.handle(folder)

	local base = Common.part(folder, Vector3.new(4, 0.4, 4), slot.cframe * CFrame.new(0, 0.2, 0), Color3.fromRGB(40, 30, 30), {
		CanCollide = false,
	})
	local flame = Instance.new("Fire")
	flame.Size = 9
	flame.Heat = 12
	flame.Parent = base
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 40)
	light.Range = 18
	light.Brightness = 3
	light.Parent = base
	Common.icon(base, "💧", 7)

	local prompt = Common.prompt(base, "Spray", "🔥", 2, "hose:connected")
	table.insert(handle.connections, prompt.PromptButtonHoldBegan:Connect(function(player)
		ctx.tools:spray(player, true)
	end))
	table.insert(handle.connections, prompt.PromptButtonHoldEnded:Connect(function(player)
		ctx.tools:spray(player, false)
	end))
	table.insert(handle.connections, prompt.Triggered:Connect(function(player)
		ctx.tools:spray(player, false)
		if not ctx.tools:hoseConnected(player) then
			return
		end
		if handle:finish(player.UserId) then
			prompt:Destroy()
			flame.Enabled = false
			light.Enabled = false
			local smoke = Instance.new("Smoke")
			smoke.Color = Color3.fromRGB(220, 220, 220)
			smoke.Size = 4
			smoke.Parent = base
			task.delay(2, function()
				smoke.Enabled = false
			end)
		end
	end))
	return handle
end

return Fire
