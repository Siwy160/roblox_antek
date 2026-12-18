local T = require("./TestLib")
local Config = require("../src/shared/Config")
local TaskPicker = require("../src/shared/TaskPicker")

local picker = TaskPicker.new(Config)

local buildings = {
	{ id = "house1", tier = "small" },
	{ id = "house2", tier = "small" },
	{ id = "apartment", tier = "medium" },
	{ id = "school", tier = "large" },
}

local function slotsOf(kinds)
	local slots = {}
	for i, kind in kinds do
		table.insert(slots, { id = kind .. i, kind = kind })
	end
	return slots
end

local richSlots = slotsOf({
	"fire", "fire", "fire", "lockedDoor", "lockedDoor", "person", "animal", "stretcher",
	"smokeRoom", "roomCheck", "obstacle", "fuseBox", "gasValve",
})

local function kindOf(slots, id)
	for _, s in slots do
		if s.id == id then
			return s.kind
		end
	end
	return nil
end

T.describe("TaskPicker", function()
	T.it("never picks a person on call 1", function()
		for seed = 1, 50 do
			local ids = picker.pickTasks(1, richSlots, "small", T.stubRandom(seed))
			for _, id in ids do
				T.expectTrue(kindOf(richSlots, id) == "fire" or kindOf(richSlots, id) == "lockedDoor")
			end
		end
	end)

	T.it("always picks a small building on calls 1 and 2", function()
		for seed = 1, 50 do
			for call = 1, 2 do
				local id = picker.pickBuilding(call, buildings, T.stubRandom(seed))
				T.expectTrue(id == "house1" or id == "house2")
			end
		end
	end)

	T.it("can pick a smoke room on call 3", function()
		local seen = false
		for seed = 1, 100 do
			for _, id in picker.pickTasks(3, richSlots, "medium", T.stubRandom(seed)) do
				if kindOf(richSlots, id) == "smokeRoom" then
					seen = true
				end
			end
		end
		T.expectTrue(seen)
	end)

	T.it("unlocks people and fuse boxes from call 5", function()
		local seen = {}
		for seed = 1, 200 do
			for _, id in picker.pickTasks(5, richSlots, "large", T.stubRandom(seed)) do
				seen[kindOf(richSlots, id)] = true
			end
		end
		T.expectTrue(seen.person and seen.fuseBox and seen.gasValve and seen.stretcher)
	end)

	T.it("keeps the count within the tier bounds", function()
		for seed = 1, 50 do
			for tier, bounds in Config.Tiers do
				local n = #picker.pickTasks(6, richSlots, tier, T.stubRandom(seed))
				T.expectTrue(n >= bounds.minTasks and n <= bounds.maxTasks)
			end
		end
	end)

	T.it("returns distinct slot ids", function()
		for seed = 1, 50 do
			local seenIds = {}
			for _, id in picker.pickTasks(6, richSlots, "large", T.stubRandom(seed)) do
				T.expectTrue(not seenIds[id])
				seenIds[id] = true
			end
		end
	end)

	T.it("always includes a fire when the building has one", function()
		local slots = slotsOf({ "lockedDoor", "lockedDoor", "lockedDoor", "lockedDoor", "fire" })
		for seed = 1, 50 do
			local hasFire = false
			for _, id in picker.pickTasks(1, slots, "small", T.stubRandom(seed)) do
				if kindOf(slots, id) == "fire" then
					hasFire = true
				end
			end
			T.expectTrue(hasFire)
		end
	end)

	T.it("returns all allowed slots when there are fewer than minTasks", function()
		local slots = slotsOf({ "fire", "person" })
		local ids = picker.pickTasks(1, slots, "medium", T.stubRandom(3))
		T.expectEq(ids, { "fire1" })
	end)

	T.it("falls back to any building when no building matches the tier", function()
		local id = picker.pickBuilding(1, { { id = "school", tier = "large" } }, T.stubRandom(1))
		T.expectEq(id, "school")
	end)

	T.it("avoids repeating the previous building when it can", function()
		for seed = 1, 50 do
			local id = picker.pickBuilding(1, buildings, T.stubRandom(seed), "house1")
			T.expectEq(id, "house2")
		end
	end)
end)
return nil
