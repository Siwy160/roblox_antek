-- Building types. Each building is generated from a small description: size,
-- floors, rooms per floor, colours. A building's local frame has its origin at
-- the middle of the front wall on the ground; the front faces local -Z and the
-- building extends towards +Z.
local Builder = require(script.Parent.Builder)

local Buildings = {}
local C = Color3.fromRGB

local FLOOR_H = 12
local STAIR_W = 4
local DOOR_W, DOOR_H = 6, 9
local INNER_DOOR_W = 5

Buildings.types = {
	houseA = { tier = "small", width = 22, depth = 18, floors = 1, rooms = 2, wall = C(240, 170, 150), roof = "gable", roofColor = C(170, 60, 50) },
	houseB = { tier = "small", width = 28, depth = 18, floors = 1, rooms = 3, wall = C(150, 200, 235), roof = "gable", roofColor = C(60, 70, 120) },
	houseC = { tier = "small", width = 22, depth = 20, floors = 1, rooms = 2, wall = C(250, 220, 120), roof = "flat", roofColor = C(200, 150, 70) },
	houseD = { tier = "small", width = 28, depth = 18, floors = 1, rooms = 3, wall = C(170, 220, 160), roof = "gable", roofColor = C(110, 70, 45) },
	apartment = { tier = "medium", width = 60, depth = 36, floors = 3, rooms = 3, wall = C(210, 120, 90), roof = "flat", roofColor = C(120, 120, 120), sign = "🏢" },
	office = { tier = "medium", width = 48, depth = 34, floors = 2, rooms = 3, wall = C(170, 185, 200), roof = "flat", roofColor = C(90, 100, 110), sign = "💼" },
	library = { tier = "medium", width = 48, depth = 34, floors = 2, rooms = 3, wall = C(190, 150, 120), roof = "flat", roofColor = C(110, 70, 50), sign = "📚" },
	cafe = { tier = "medium", width = 36, depth = 28, floors = 2, rooms = 2, wall = C(240, 205, 165), roof = "flat", roofColor = C(150, 90, 60), sign = "☕", awning = C(200, 50, 50) },
	grocery = { tier = "medium", width = 56, depth = 30, floors = 1, rooms = 3, wall = C(250, 235, 200), roof = "flat", roofColor = C(60, 140, 70), sign = "🛒", awning = C(60, 170, 80) },
	toyShop = { tier = "large", width = 56, depth = 30, floors = 2, rooms = 3, wall = C(200, 165, 230), roof = "flat", roofColor = C(120, 80, 160), sign = "🧸", awning = C(60, 160, 220) },
	school = { tier = "large", width = 64, depth = 44, floors = 2, rooms = 3, wall = C(230, 200, 110), roof = "flat", roofColor = C(160, 60, 50), sign = "🏫" },
	stationOffice = { tier = "none", width = 20, depth = 20, floors = 1, rooms = 1, wall = C(190, 60, 50), roof = "flat", roofColor = C(80, 80, 80), sign = "🚒" },
}

local OCCUPANTS = { "person", "animal", "stretcher" }
local FLOOR_COLOR = C(200, 190, 170)
local INNER_WALL = C(235, 230, 220)
local WINDOW_SILL, WINDOW_TOP, WINDOW_W = 4, 8, 4

-- Builds a building and returns its info: { id, tier, model, entrance, hydrant, safeZone, slots }.
-- overrides (optional) replace fields of the type, e.g. { floors = 4, tier = "large" }.
function Buildings.make(id: string, typeName: string, frame: CFrame, parent: Instance, overrides: { [string]: any }?)
	local t = table.clone(assert(Buildings.types[typeName], "unknown building type " .. typeName))
	for k, v in overrides or {} do
		t[k] = v
	end
	local model = Instance.new("Model")
	model.Name = id
	model:SetAttribute("BuildingId", id)
	model:SetAttribute("BuildingType", typeName)
	model.Parent = parent

	local W, D, H, n = t.width, t.depth, FLOOR_H, t.rooms
	local left = -W / 2
	local rw = W / n
	local function roomCx(i: number): number
		return left + rw * (i - 0.5)
	end
	local doorRoom = math.ceil(n / 2)
	local doorX = roomCx(doorRoom)
	local slots = {}
	local function slot(kind: string, pos: Vector3, room: string, size: Vector3?, extra: { [string]: any }?)
		local s = {
			id = string.format("%s_%s%d", id, kind, #slots + 1),
			kind = kind,
			cframe = frame * CFrame.new(pos),
			room = room,
			size = size,
			buildingId = id,
		}
		if extra then
			for k, v in extra do
				s[k] = v
			end
		end
		table.insert(slots, s)
	end

	-- Ground floor.
	Builder.box(model, frame, Vector3.new(0, 0.1, D / 2), Vector3.new(W, 0.2, D), FLOOR_COLOR)

	local roomIndex = 0
	for f = 0, t.floors - 1 do
		local y0 = f * H
		-- Front and back walls with the door and windows.
		local front, back = {}, {}
		for i = 1, n do
			if f == 0 and i == doorRoom then
				table.insert(front, { c = doorX, w = DOOR_W, bottom = 0, top = DOOR_H })
			else
				table.insert(front, { c = roomCx(i) + rw * 0.2, w = WINDOW_W, bottom = WINDOW_SILL, top = WINDOW_TOP })
			end
			table.insert(back, { c = roomCx(i), w = WINDOW_W, bottom = WINDOW_SILL, top = WINDOW_TOP })
		end
		Builder.wall(model, frame, "x", 0.5, left, -left, y0, H, 1, t.wall, front)
		Builder.wall(model, frame, "x", D - 0.5, left, -left, y0, H, 1, t.wall, back)

		-- Interior walls with doorways; each doorway can hold an obstacle.
		for i = 1, n - 1 do
			local bx = left + rw * i
			local dz = D * 0.3
			Builder.wall(model, frame, "z", bx, 1, D - 1, y0, H, 0.6, INNER_WALL, {
				{ c = dz, w = INNER_DOOR_W, bottom = 0, top = DOOR_H },
			})
			slot("obstacle", Vector3.new(bx, y0 + DOOR_H / 2, dz), string.format("F%dR%d", f, i + 1), Vector3.new(1, DOOR_H, INNER_DOOR_W))
		end

		-- Slots in each room.
		for i = 1, n do
			roomIndex += 1
			local cx = roomCx(i)
			local sx = cx + (if i == n and n > 1 then -1 else 1) -- away from the side-wall stairs
			local room = string.format("F%dR%d", f, i)
			slot("fire", Vector3.new(sx, y0 + 0.2, D * 0.55), room)
			slot(OCCUPANTS[(roomIndex - 1) % 3 + 1], Vector3.new(sx, y0 + 0.2, D * 0.8), room)
			slot("roomCheck", Vector3.new(cx, y0 + H / 2, D / 2), room, Vector3.new(rw - 1, H - 1, D - 2))
			if t.tier ~= "small" then
				slot("smokeRoom", Vector3.new(cx, y0 + H / 2, D / 2), room, Vector3.new(rw - 1, H - 1, D - 2), {
					vent = frame * CFrame.new(cx, y0 + (WINDOW_SILL + WINDOW_TOP) / 2, D - 0.5),
					ventSize = Vector3.new(WINDOW_W, WINDOW_TOP - WINDOW_SILL, 1),
				})
			end
			if i == 1 then
				slot("fuseBox", Vector3.new(left + 1.6, y0 + 4.5, 1.4), room)
			end
			if f == 0 and i == n then
				slot("gasValve", Vector3.new(roomCx(n) - rw * 0.32, y0 + 3, D - 1.4), room)
			end
		end

		-- Ceiling: a slab with a stair hole (all but the top floor), then the stairs.
		-- Stairs alternate sides floor by floor, so they never stack.
		local top = (f + 1) * H
		if f < t.floors - 1 then
			local side = if f % 2 == 0 then -1 else 1
			local edge = side * W / 2
			local L = D - 8
			local holeZ = D - 1 - L
			local stripW = STAIR_W + 1
			Builder.box(model, frame, Vector3.new(-side * stripW / 2, top - 0.5, D / 2), Vector3.new(W - stripW, 1, D), FLOOR_COLOR)
			Builder.box(model, frame, Vector3.new(edge - side * stripW / 2, top - 0.5, holeZ / 2), Vector3.new(stripW, 1, holeZ), FLOOR_COLOR)
			Builder.box(model, frame, Vector3.new(edge - side * (1 + STAIR_W / 2), y0 + H / 2, D - 1 - L / 2), Vector3.new(STAIR_W, H, L), C(150, 110, 80), {
				ClassName = "WedgePart",
			})
		end
	end

	-- Side walls (no openings) and the roof.
	local totalH = t.floors * H
	Builder.box(model, frame, Vector3.new(left + 0.5, totalH / 2, D / 2), Vector3.new(1, totalH, D), t.wall)
	Builder.box(model, frame, Vector3.new(-left - 0.5, totalH / 2, D / 2), Vector3.new(1, totalH, D), t.wall)
	if t.roof == "gable" then
		local rh = 6
		Builder.box(model, frame, Vector3.new(0, totalH + 0.25, D / 2), Vector3.new(W, 0.5, D), t.roofColor)
		Builder.part({
			ClassName = "WedgePart",
			Parent = model,
			Size = Vector3.new(D + 2, rh, W / 2 + 1),
			CFrame = frame * CFrame.new(-W / 4 - 0.5, totalH + 0.5 + rh / 2, D / 2) * CFrame.Angles(0, math.pi / 2, 0),
			Color = t.roofColor,
		})
		Builder.part({
			ClassName = "WedgePart",
			Parent = model,
			Size = Vector3.new(D + 2, rh, W / 2 + 1),
			CFrame = frame * CFrame.new(W / 4 + 0.5, totalH + 0.5 + rh / 2, D / 2) * CFrame.Angles(0, -math.pi / 2, 0),
			Color = t.roofColor,
		})
	else
		Builder.box(model, frame, Vector3.new(0, totalH + 0.5, D / 2), Vector3.new(W + 1, 1, D + 1), t.roofColor)
	end

	if t.awning then
		Builder.box(model, frame, Vector3.new(0, DOOR_H + 0.6, -1.5), Vector3.new(W, 0.4, 3), t.awning)
	end
	if t.sign then
		Builder.sign(model, frame, Vector3.new(doorX, DOOR_H + 2, -0.2), Vector3.new(5, 3, 0.4), t.roofColor, t.sign)
	end

	slot("lockedDoor", Vector3.new(doorX, DOOR_H / 2, 0.5), "F0R" .. doorRoom, Vector3.new(DOOR_W, DOOR_H, 1))

	return {
		id = id,
		tier = t.tier,
		model = model,
		entrance = (frame * CFrame.new(doorX, 0, -3)).Position,
		hydrant = (frame * CFrame.new(left + 3, 0, -4)).Position,
		safeZone = (frame * CFrame.new(W * 0.3, 0, -5.5)).Position,
		slots = slots,
	}
end

-- The fire station: an open garage for the truck plus a small office.
function Buildings.station(frame: CFrame, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "FireStation"
	model.Parent = parent
	local red, grey = C(190, 60, 50), C(150, 150, 150)
	local GW, GD, GH = 22, 34, 16
	Builder.box(model, frame, Vector3.new(0, 0.1, GD / 2), Vector3.new(GW, 0.2, GD), grey)
	Builder.box(model, frame, Vector3.new(-GW / 2 + 0.5, GH / 2, GD / 2), Vector3.new(1, GH, GD), red)
	Builder.box(model, frame, Vector3.new(GW / 2 - 0.5, GH / 2, GD / 2), Vector3.new(1, GH, GD), red)
	Builder.box(model, frame, Vector3.new(0, GH / 2, GD - 0.5), Vector3.new(GW, GH, 1), red)
	Builder.box(model, frame, Vector3.new(0, GH + 0.5, GD / 2), Vector3.new(GW + 1, 1, GD + 1), C(80, 80, 80))
	Builder.box(model, frame, Vector3.new(0, GH - 1.5, 0.5), Vector3.new(GW, 3, 1), red)
	Builder.sign(model, frame, Vector3.new(0, GH - 1.5, -0.1), Vector3.new(8, 2.6, 0.2), red, "🚒 112")
	Buildings.make("StationOffice", "stationOffice", frame * CFrame.new(GW / 2 + 11, 0, 0), model)
	return {
		truckSpawn = frame * CFrame.new(0, 0, GD / 2),
		spawn = frame * CFrame.new(-GW / 2 - 8, 0, -4),
	}
end

return Buildings
