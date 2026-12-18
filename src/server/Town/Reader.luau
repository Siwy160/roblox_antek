-- Reads the town stored in the place (Workspace.Town) back into the tables the
-- game uses. Marker parts carry the data; see the Town in Studio design.
-- Must not require Config or Roblox services so Lune can load it.
local Reader = {}

local function numericSuffix(name: string): number
	return tonumber(string.match(name, "(%d+)$")) or 0
end

local function sortedChildren(parent: Instance): { Instance }
	local list = parent:GetChildren()
	table.sort(list, function(a, b)
		local na, nb = numericSuffix(a.Name), numericSuffix(b.Name)
		if na ~= nb then
			return na < nb
		end
		return a.Name < b.Name
	end)
	return list
end

local function readSlot(marker: Instance, buildingId: string)
	local kind = marker:GetAttribute("Kind")
	if type(kind) ~= "string" then
		warn(string.format("Reader: marker %s.%s has no Kind, skipped", buildingId, marker.Name))
		return nil
	end
	local slot = {
		id = buildingId .. "_" .. marker.Name,
		kind = kind,
		cframe = marker.CFrame,
		room = marker:GetAttribute("Room") or "",
		size = if marker:GetAttribute("Sized") == true then marker.Size else nil,
		buildingId = buildingId,
		vent = nil,
		ventSize = nil,
	}
	local vent = marker:FindFirstChild("Vent")
	if vent and vent:IsA("BasePart") then
		slot.vent = vent.CFrame
		slot.ventSize = vent.Size
	end
	return slot
end

local function readBuilding(model: Model, id: string)
	local markers = model:FindFirstChild("Markers")
	local entrance = markers and markers:FindFirstChild("Entrance")
	local safeZone = markers and markers:FindFirstChild("SafeZone")
	if not (entrance and safeZone) then
		warn(string.format("Reader: building %s needs Markers.Entrance and Markers.SafeZone, skipped", id))
		return nil
	end
	local tier = model:GetAttribute("Tier")
	if type(tier) ~= "string" then
		warn(string.format("Reader: building %s has a non-string Tier, skipped", id))
		return nil
	end
	local slots = {}
	local usedIds: { [string]: number } = {}
	for _, child in sortedChildren(markers) do
		if child:IsA("BasePart") and child ~= entrance and child ~= safeZone and child:GetAttribute("Kind") ~= "truckSpawn" then
			local slot = readSlot(child, id)
			if slot then
				local count = (usedIds[slot.id] or 0) + 1
				usedIds[slot.id] = count
				if count > 1 then
					local unique = string.format("%s_%d", slot.id, count)
					warn(string.format("Reader: duplicate slot marker %s in %s, using id %s", child.Name, id, unique))
					slot.id = unique
				end
				table.insert(slots, slot)
			end
		end
	end
	if #slots == 0 then
		warn(string.format("Reader: building %s has no valid slot markers, skipped", id))
		return nil
	end
	return {
		id = id,
		tier = tier,
		model = model,
		entrance = entrance.CFrame.Position,
		safeZone = safeZone.CFrame.Position,
		slots = slots,
	}
end

local function readRoutes(town: Instance): { { Vector3 } }
	local routes = {}
	local folder = town:FindFirstChild("Routes")
	if not folder then
		return routes
	end
	for _, route in sortedChildren(folder) do
		local points = {}
		for _, part in route:GetChildren() do
			if part:IsA("BasePart") and tonumber(part.Name) then
				table.insert(points, part)
			end
		end
		table.sort(points, function(a, b)
			return tonumber(a.Name) < tonumber(b.Name)
		end)
		local path = {}
		for _, part in points do
			table.insert(path, part.CFrame.Position)
		end
		if #path >= 2 then
			table.insert(routes, path)
		else
			warn(string.format("Reader: route %s has fewer than 2 points, skipped", route.Name))
		end
	end
	return routes
end

function Reader.read(root: Instance, opts: { keepMarkers: boolean? }?)
	local town = root:FindFirstChild("Town")
	if not town then
		error("Reader: Town is missing under " .. root.Name)
	end

	local buildings = {}
	local used: { [string]: number } = {}
	for _, child in town:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("Tier") ~= nil then
			local count = (used[child.Name] or 0) + 1
			used[child.Name] = count
			local id = child.Name
			if count > 1 then
				id = string.format("%s_%d", child.Name, count)
				warn(string.format("Reader: duplicate building name %s, using id %s", child.Name, id))
			end
			local b = readBuilding(child, id)
			if b then
				table.insert(buildings, b)
			end
		end
	end
	if #buildings == 0 then
		error("Reader: no buildings found under Town (models with a Tier attribute and Markers)")
	end

	local truckSpawn
	for _, d in town:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Kind") == "truckSpawn" then
			truckSpawn = d.CFrame
			break
		end
	end
	if not truckSpawn then
		error("Reader: no TruckSpawn marker (attribute Kind = \"truckSpawn\") found under Town")
	end

	local routes = readRoutes(town)

	if not (opts and opts.keepMarkers) then
		local doomed = {}
		for _, d in town:GetDescendants() do
			if d.Name == "Markers" and d:IsA("Folder") then
				table.insert(doomed, d)
			end
		end
		for _, d in doomed do
			d:Destroy()
		end
		local folder = town:FindFirstChild("Routes")
		if folder then
			folder:Destroy()
		end
	end

	local partCount = 0
	for _, d in town:GetDescendants() do
		if d:IsA("BasePart") then
			partCount += 1
		end
	end

	return {
		buildings = buildings,
		base = { truckSpawn = truckSpawn },
		roads = { routes = routes },
		partCount = partCount,
	}
end

return Reader
