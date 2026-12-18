-- Tiny test library for Lune.
local TestLib = {}

local results = { passed = 0, failed = {} }
local prefix = {}

local function fmt(v)
	if type(v) == "table" then
		local parts = {}
		for k, x in pairs(v) do
			table.insert(parts, tostring(k) .. "=" .. fmt(x))
		end
		table.sort(parts)
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(v)
end

local function deepEq(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in pairs(a) do
		if not deepEq(v, b[k]) then
			return false
		end
	end
	for k in pairs(b) do
		if a[k] == nil then
			return false
		end
	end
	return true
end

function TestLib.describe(name: string, fn: () -> ())
	table.insert(prefix, name)
	fn()
	table.remove(prefix)
end

function TestLib.it(name: string, fn: () -> ())
	local full = table.concat(prefix, " > ") .. " > " .. name
	local ok, err = pcall(fn)
	if ok then
		results.passed += 1
	else
		table.insert(results.failed, { name = full, err = tostring(err) })
	end
end

function TestLib.expectEq(actual, expected)
	if not deepEq(actual, expected) then
		error(string.format("expected %s, got %s", fmt(expected), fmt(actual)), 2)
	end
end

function TestLib.expectTrue(v)
	if not v then
		error("expected truthy, got " .. fmt(v), 2)
	end
end

-- Deterministic stand-in for Roblox's Random (Lune has none).
function TestLib.stubRandom(seed: number)
	local state = seed
	return {
		NextInteger = function(_self, a: number, b: number): number
			state = (state * 1103515245 + 12345) % 2147483648
			return a + (state % (b - a + 1))
		end,
	}
end

TestLib.results = results
return TestLib
