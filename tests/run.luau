-- Runs every tests/*.spec.luau. Usage: lune run tests/run
local fs = require("@lune/fs")
local process = require("@lune/process")
local TestLib = require("./TestLib")

local files = fs.readDir("tests")
table.sort(files)
for _, file in files do
	local name = string.match(file, "^(.+)%.spec%.luau$")
	if name then
		local ok, err = pcall(require, "./" .. name .. ".spec")
		if not ok then
			table.insert(TestLib.results.failed, { name = file .. " (load)", err = tostring(err) })
		end
	end
end

local r = TestLib.results
for _, f in r.failed do
	print("FAIL " .. f.name .. "\n     " .. f.err)
end
print(string.format("%d passed, %d failed", r.passed, #r.failed))
process.exit(if #r.failed > 0 then 1 else 0)
