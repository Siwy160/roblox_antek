-- Dumps every generated part as JSON lines for the preview renderer.
local Sim = require("./sim")
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local simulateKit = false
for _, a in process.args do
	if a == "--kit" then
		simulateKit = true
	end
end
if simulateKit then
	Sim.require("src/server/Town/Kit.luau").simulate = true
end
local Layout = Sim.require("src/server/Town/Layout.luau")
Layout.build(Sim.workspace)
local out = {}
for _, p in Sim.workspace:GetDescendants() do
	if p:IsA("BasePart") then
		local cf = p.CFrame
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
		local rec = {
			c = p.ClassName, n = p.Name, s = { p.Size.X, p.Size.Y, p.Size.Z },
			cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 },
			t = p.Transparency,
			col = { p.Color.R, p.Color.G, p.Color.B },
			b = (p:FindFirstAncestorWhichIsA("Model") or p).Name,
		}
		rec.kit = p:GetAttribute("Kit")
		rec.piece = p:GetAttribute("KitPiece")
		table.insert(out, rec)
	end
end
fs.writeFile("/tmp/parts.json", serde.encode("json", out))
print(#out)
