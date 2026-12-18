-- Picks the building and the task slots for a call. Pure: rng is passed in
-- (Roblox Random, or anything with :NextInteger(a, b)).
local TaskPicker = {}

function TaskPicker.new(config)
	local self = {}

	local function rampFor(callNumber: number)
		for _, step in config.Ramp do
			if callNumber <= step.upTo then
				return step
			end
		end
		return config.Ramp[#config.Ramp]
	end

	local function shuffle(list, rng)
		for i = #list, 2, -1 do
			local j = rng:NextInteger(1, i)
			list[i], list[j] = list[j], list[i]
		end
		return list
	end

	-- lastId (optional): the previous call's building, avoided when another fits.
	function self.pickBuilding(callNumber: number, buildings, rng, lastId: string?): string
		local weights = rampFor(callNumber).tiers
		local function candidates(skipLast: boolean, useTier: boolean)
			local list, total = {}, 0
			for _, b in buildings do
				local w = if useTier then (weights[b.tier] or 0) else 1
				if w > 0 and not (skipLast and b.id == lastId) then
					table.insert(list, { id = b.id, w = w })
					total += w
				end
			end
			return list, total
		end
		local list, total = candidates(true, true)
		if total == 0 then
			list, total = candidates(false, true)
		end
		if total == 0 then
			list, total = candidates(true, false)
		end
		if total == 0 then
			list, total = candidates(false, false)
		end
		assert(total > 0, "no buildings")
		local roll = rng:NextInteger(1, total)
		for _, c in list do
			roll -= c.w
			if roll <= 0 then
				return c.id
			end
		end
		return list[#list].id
	end

	function self.pickTasks(callNumber: number, slots, tier: string, rng): { string }
		local allowed = {}
		for _, kind in rampFor(callNumber).kinds do
			allowed[kind] = true
		end
		local fires, others = {}, {}
		for _, slot in slots do
			if allowed[slot.kind] then
				table.insert(if slot.kind == "fire" then fires else others, slot.id)
			end
		end
		local available = #fires + #others
		local bounds = config.Tiers[tier] or config.Tiers.small
		local count = math.min(rng:NextInteger(bounds.minTasks, bounds.maxTasks), available)

		shuffle(fires, rng)
		local chosen = {}
		if #fires > 0 and count > 0 then
			table.insert(chosen, table.remove(fires, 1))
		end
		local rest = shuffle(table.move(fires, 1, #fires, #others + 1, table.clone(others)), rng)
		for i = 1, count - #chosen do
			table.insert(chosen, rest[i])
		end
		return chosen
	end

	return self
end

return TaskPicker
