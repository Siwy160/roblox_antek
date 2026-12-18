-- Shows each tap button only to players who can use it right now (for example,
-- "Spray" only while holding a connected hose). The server checks again.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local me = Players.LocalPlayer

local function heldBySomeone(toolId: string): boolean
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("HeldTool") == toolId then
			return true
		end
	end
	return false
end

local function allowed(prompt: ProximityPrompt): boolean
	if prompt:GetAttribute("Off") then
		return false
	end
	local needs = prompt:GetAttribute("Needs")
	local held = me:GetAttribute("HeldTool")
	local busy = me:GetAttribute("Carrying") or me:GetAttribute("Helping")
	if type(needs) ~= "string" then
		return true
	end
	local kind, arg = string.match(needs, "^(%w+):?(%w*)$")
	if kind == "rack" then
		if held == arg then
			prompt.ActionText = "Return"
			return true
		end
		prompt.ActionText = if held then "Swap" else "Take"
		return not busy and not heldBySomeone(arg)
	elseif kind == "empty" then
		return held == nil and not busy
	elseif kind == "tool" then
		return held == arg
	elseif kind == "hose" then
		local connected = me:GetAttribute("HoseConnected") == true
		return held == "hose" and (if arg == "connected" then connected else not connected)
	end
	return true
end

while true do
	for _, prompt in CollectionService:GetTagged("GatedPrompt") do
		local ok = allowed(prompt)
		if prompt.Enabled ~= ok then
			prompt.Enabled = ok
		end
	end
	task.wait(0.2)
end
