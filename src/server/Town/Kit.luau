-- Loads Kenney kit models and places their pieces (MeshParts) onto buildings.
local KitAssets = require(script.Parent.KitAssets)
local KitPieces = require(script.Parent.KitPieces)

local Kit = {}

-- When true every kit counts as available and place() makes plain Part placeholders.
Kit.simulate = false

-- Warning sink (tests replace it).
Kit.warn = warn

local templates: { [string]: { [string]: BasePart } } = {}
local loaded = false
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, msg: string)
	if not warned[key] then
		warned[key] = true
		Kit.warn(msg)
	end
end

function Kit.load(): boolean
	if loaded then
		return next(templates) ~= nil
	end
	loaded = true
	for kitName, id in KitAssets :: any do
		if kitName ~= "textures" and type(id) == "number" and id ~= 0 then
			local ok, result = pcall(function()
				return game:GetService("InsertService"):LoadAsset(id)
			end)
			if ok and result then
				local byName = {}
				for _, d in result:GetDescendants() do
					if d:IsA("MeshPart") then
						byName[d.Name] = d
					end
				end
				templates[kitName] = byName
			else
				warnOnce("load:" .. kitName, `Kit: could not load {kitName} kit ({id}): {result}`)
			end
		end
	end
	return next(templates) ~= nil
end

function Kit.available(kitName: string): boolean
	return Kit.simulate or templates[kitName] ~= nil
end

function Kit.transform(box, frame: CFrame, scale: Vector3): (CFrame, Vector3)
	local mn = Vector3.new(box.min[1], box.min[2], box.min[3])
	local mx = Vector3.new(box.max[1], box.max[2], box.max[3])
	return frame * CFrame.new(((mn + mx) / 2) * scale), (mx - mn) * scale
end

function Kit.place(parent: Instance, kitName: string, piece: string, frame: CFrame, opts: {
	scale: Vector3,
	texture: string?,
	color: Color3?,
	collide: boolean?,
}): BasePart?
	if not Kit.available(kitName) then
		return nil
	end
	local box = (KitPieces :: any)[kitName] and (KitPieces :: any)[kitName][piece]
	if not box then
		warnOnce(`piece:{kitName}/{piece}`, `Kit: unknown piece {kitName}/{piece}`)
		return nil
	end
	local part: BasePart
	if Kit.simulate then
		part = Instance.new("Part")
		part.Name = piece
	else
		local template = templates[kitName][piece]
		if not template then
			warnOnce(`template:{kitName}/{piece}`, `Kit: no template for {kitName}/{piece}`)
			return nil
		end
		part = template:Clone()
	end
	local cf, size = Kit.transform(box, frame, opts.scale)
	part.Size = size
	part.CFrame = cf
	part.Anchored = true
	part.CanCollide = opts.collide == true
	part.CanQuery = false
	part.CanTouch = false
	part:SetAttribute("Kit", kitName)
	part:SetAttribute("KitPiece", piece)
	if opts.texture and part:IsA("MeshPart") then
		part.TextureID = opts.texture
	end
	if opts.color then
		part.Color = opts.color
	end
	part.Parent = parent
	return part
end

return Kit
