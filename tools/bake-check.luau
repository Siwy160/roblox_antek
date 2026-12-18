-- Temporary (deleted with Bake). Bakes the town into Sim.workspace, reads the
-- markers back and compares with the generator's data. Usage: lune run tools/bake-check
local process = require("@lune/process")
local Sim = require("./sim")
local Bake = Sim.require("src/server/Town/Bake.luau")
local Reader = Sim.require("src/server/Town/Reader.luau")

local function fail(msg: string)
	print("bake-check FAILED: " .. msg)
	process.exit(1)
end

local function near(a: Vector3, b: Vector3): boolean
	return (a - b).Magnitude <= 0.01
end

local function sameFrame(a: CFrame, b: CFrame): boolean
	return near(a.Position, b.Position) and a.LookVector:Dot(b.LookVector) > 0.999
end

local info = Bake.run(Sim.workspace)
local town = Reader.read(Sim.workspace)

if #town.buildings ~= #info.buildings then
	fail(string.format("building count %d vs %d", #town.buildings, #info.buildings))
end
local slotTotal = 0
for i, want in info.buildings do
	local got = town.buildings[i]
	local where = want.id
	if got.id ~= want.id then
		fail(string.format("building %d id %s vs %s", i, got.id, want.id))
	end
	if got.tier ~= want.tier then
		fail(where .. " tier " .. tostring(got.tier) .. " vs " .. tostring(want.tier))
	end
	if got.model ~= want.model then
		fail(where .. " model differs")
	end
	if not near(got.entrance, want.entrance) then
		fail(where .. " entrance")
	end
	if not near(got.safeZone, want.safeZone) then
		fail(where .. " safeZone")
	end
	if #got.slots ~= #want.slots then
		fail(string.format("%s slot count %d vs %d", where, #got.slots, #want.slots))
	end
	for j, ws in want.slots do
		local gs = got.slots[j]
		local sw = where .. " slot " .. ws.id
		slotTotal += 1
		if gs.id ~= ws.id then
			fail(string.format("%s id %s", sw, gs.id))
		end
		if gs.kind ~= ws.kind then
			fail(sw .. " kind " .. tostring(gs.kind))
		end
		if gs.room ~= ws.room then
			fail(sw .. " room " .. tostring(gs.room))
		end
		if gs.buildingId ~= ws.buildingId then
			fail(sw .. " buildingId")
		end
		if (gs.size == nil) ~= (ws.size == nil) or (ws.size and not near(gs.size, ws.size)) then
			fail(sw .. " size")
		end
		if not sameFrame(gs.cframe, ws.cframe) then
			fail(sw .. " cframe")
		end
		if (gs.vent == nil) ~= (ws.vent == nil) then
			fail(sw .. " vent presence")
		end
		if ws.vent and not (sameFrame(gs.vent, ws.vent) and near(gs.ventSize, ws.ventSize)) then
			fail(sw .. " vent")
		end
	end
end

if not sameFrame(town.base.truckSpawn, info.base.truckSpawn) then
	fail("truckSpawn")
end

local wantRoutes, gotRoutes = info.roads.routes, town.roads.routes
if #gotRoutes ~= #wantRoutes then
	fail(string.format("route count %d vs %d", #gotRoutes, #wantRoutes))
end
for k, route in wantRoutes do
	if #gotRoutes[k] ~= #route then
		fail(string.format("route %d length %d vs %d", k, #gotRoutes[k], #route))
	end
	for p, point in route do
		if not near(gotRoutes[k][p], point) then
			fail(string.format("route %d point %d", k, p))
		end
	end
end

print(string.format("bake-check OK: %d buildings, %d slots", #info.buildings, slotTotal))
