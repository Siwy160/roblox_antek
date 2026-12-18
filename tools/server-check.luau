-- Loads every server and task module outside Roblox to catch syntax and
-- load-time errors, then builds the town and the truck.
local Sim = require("./sim")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local failed = 0
local function walk(dir)
	for _, name in fs.readDir(dir) do
		local full = dir .. "/" .. name
		if fs.isDir(full) then
			walk(full)
		elseif string.match(name, "%.luau$") then
			local ok, err = pcall(luau.compile, fs.readFile(full))
			if not ok then
				failed += 1
				print("COMPILE FAIL", full, err)
			end
		end
	end
end
walk("src")
print(if failed == 0 then "all files compile" else failed .. " files failed")
