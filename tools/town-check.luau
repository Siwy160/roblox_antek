-- Builds the town outside Roblox and reports counts. Usage: lune run tools/town-check
local Sim = require("./sim")
local Layout = Sim.require("src/server/Town/Layout.luau")
local info = Layout.build(Sim.workspace)
local kinds = {}
local total = 0
for _, b in info.buildings do
	for _, s in b.slots do
		kinds[s.kind] = (kinds[s.kind] or 0) + 1
		total += 1
	end
end
print("buildings", #info.buildings, "parts", info.partCount, "slots", total)
for k, v in kinds do
	print("  ", k, v)
end
local tiers = {}
for _, b in info.buildings do
	tiers[b.tier] = (tiers[b.tier] or 0) + 1
end
for k, v in tiers do
	print("tier", k, v)
end
print("truck", info.base.truckSpawn.Position, "spawn", info.base.spawn.Position)
for _, b in info.buildings do print(b.id, b.tier, #b.slots) end
