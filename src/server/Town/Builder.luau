-- Part helpers for the generated town. Everything is built relative to a frame
-- (a CFrame), so a building can be described in its own local coordinates.
local Builder = {}

Builder.partCount = 0

function Builder.part(props)
	local className = props.ClassName or "Part"
	local p = Instance.new(className)
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		if k ~= "ClassName" and k ~= "Parent" then
			(p :: any)[k] = v
		end
	end
	p.Parent = props.Parent
	Builder.partCount += 1
	return p
end

-- A box in a local frame: centre (local Vector3), size.
function Builder.box(parent: Instance, frame: CFrame, center: Vector3, size: Vector3, color: Color3, extra: { [string]: any }?)
	local props = {
		Parent = parent,
		Size = size,
		CFrame = frame * CFrame.new(center),
		Color = color,
	}
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return Builder.part(props)
end

-- A wall with rectangular openings.
-- axis "x": runs along local x at local z = fixed, from a0 to a1.
-- axis "z": runs along local z at local x = fixed.
-- openings: { {c = centre along the axis, w = width, bottom = height of the sill, top = height of the lintel} }
function Builder.wall(parent, frame, axis: string, fixed: number, a0: number, a1: number, y0: number, h: number, thickness: number, color: Color3, openings)
	local function piece(s0: number, s1: number, b: number, t: number)
		if s1 - s0 < 0.05 or t - b < 0.05 then
			return
		end
		local c = (s0 + s1) / 2
		local len = s1 - s0
		local cy = y0 + (b + t) / 2
		if axis == "x" then
			Builder.box(parent, frame, Vector3.new(c, cy, fixed), Vector3.new(len, t - b, thickness), color)
		else
			Builder.box(parent, frame, Vector3.new(fixed, cy, c), Vector3.new(thickness, t - b, len), color)
		end
	end
	local list = table.clone(openings or {})
	table.sort(list, function(a, b)
		return a.c < b.c
	end)
	local cursor = a0
	for _, o in list do
		local s0, s1 = o.c - o.w / 2, o.c + o.w / 2
		piece(cursor, s0, 0, h)
		piece(s0, s1, 0, o.bottom)
		piece(s0, s1, o.top, h)
		cursor = s1
	end
	piece(cursor, a1, 0, h)
end

-- A sign part with a big emoji/text on its front (-Z) face.
function Builder.sign(parent, frame, center: Vector3, size: Vector3, color: Color3, text: string)
	local p = Builder.box(parent, frame, center, size, color)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = gui
	return p
end

function Builder.tree(parent, position: Vector3, scale: number?)
	local s = scale or 1
	Builder.part({
		Parent = parent,
		Size = Vector3.new(1.5, 6, 1.5) * s,
		CFrame = CFrame.new(position + Vector3.new(0, 3 * s, 0)),
		Color = Color3.fromRGB(120, 80, 45),
	})
	Builder.part({
		Parent = parent,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(8, 8, 8) * s,
		CFrame = CFrame.new(position + Vector3.new(0, 8 * s, 0)),
		Color = Color3.fromRGB(60, 150, 60),
		Material = Enum.Material.Grass,
	})
end

return Builder
