-- Smoke test for server code outside Roblox: loads modules with a fake `script`
-- and `game`, using Lune's Roblox datatypes and instances.
-- Usage: lune run tools/sim -- <entry module path relative to repo>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Sim = {}
local cache = {}
local env
local game = roblox.Instance.new("DataModel")
local workspace = game:GetService("Workspace")

-- Eager tree of {__path, Parent, <child name> = node} for src/ (no yielding metamethods).
local nodes = {}
local function scan(dir: string, parent)
	local node = { __path = dir, Parent = parent }
	nodes[dir] = node
	for _, name in fs.readDir(dir) do
		local full = dir .. "/" .. name
		if fs.isDir(full) then
			node[name] = scan(full, node)
		else
			local short = string.match(name, "^(.-)%.server%.luau$") or string.match(name, "^(.-)%.client%.luau$") or string.match(name, "^(.-)%.luau$")
			if short then
				node[short] = { __path = full, Parent = node }
				nodes[full] = node[short]
			end
		end
	end
	return node
end
scan("src", nil)
local function fileProxy(path: string)
	return assert(nodes[path], "sim: unknown path " .. path)
end

local function simRequire(target)
	if type(target) == "table" and target.__path then
		local path = target.__path
		if cache[path] == nil then
			local chunk = luau.load(fs.readFile(path), {
				debugName = path,
				environment = (function()
					local e = table.clone(env)
					e.script = fileProxy(path)
					return e
				end)(),
			})
			cache[path] = chunk() or true
		end
		return cache[path]
	end
	return require(target)
end

local services = {
	ReplicatedStorage = setmetatable({}, {
		__index = function(_, key)
			if key == "Shared" then
				return fileProxy("src/shared")
			end
			return game:GetService("ReplicatedStorage"):FindFirstChild(key)
		end,
	}),
}

local fakeGame = setmetatable({}, {
	__index = function(_, key)
		if key == "GetService" then
			return function(_, name)
				return services[name] or game:GetService(name)
			end
		end
		return game[key]
	end,
})

env = {
	require = simRequire,
	game = fakeGame,
	workspace = workspace,
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	Vector2 = roblox.Vector2,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	UDim2 = roblox.UDim2,
	UDim = roblox.UDim,
	Enum = roblox.Enum,
	NumberSequence = roblox.NumberSequence,
	ColorSequence = roblox.ColorSequence,
	NumberRange = roblox.NumberRange,
	Random = { new = function(seed) return { NextInteger = function(_, a, b) return math.random(a, b) end, NextNumber = function() return math.random() end } end },
}
for _, name in { "print", "warn", "error", "assert", "pairs", "ipairs", "type", "typeof", "tostring", "tonumber", "math", "string", "table", "task", "os", "pcall", "select", "setmetatable", "getmetatable", "rawget", "rawset", "next", "unpack", "coroutine", "buffer", "utf8", "bit32", "xpcall" } do
	if env[name] == nil then
		env[name] = (getfenv(1) :: any)[name]
	end
end

Sim.services = services
Sim.require = function(path: string)
	return simRequire(fileProxy(path))
end
Sim.workspace = workspace
Sim.game = game
return Sim
