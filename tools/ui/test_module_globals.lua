-- Every addon module must reach other modules through addon.<Module> or its own locals. A
-- lower-case global (getQuestTaskState, frame, db, ...) means a missing import or a leaked
-- local, which works in no WoW client. WoW API and Lua globals start with an upper-case letter
-- or are listed below.
local root = arg[1] or "."
local allowed = {
	-- Lua standard library
	assert = true, error = true, ipairs = true, next = true, pairs = true, pcall = true, print = true,
	rawget = true, rawset = true, select = true, setmetatable = true, getmetatable = true, tonumber = true,
	tostring = true, type = true, unpack = true, math = true, string = true, table = true, wipe = true,
	strsplit = true, strtrim = true, date = true, time = true, debugstack = true, hooksecurefunc = true,
	-- WoW globals with lower-case names
	geterrorhandler = true,
}

local modules = {}
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^([^#][^/]*%.lua)%s*$")
	if file then modules[#modules + 1] = file end
end

local problems = {}
for _, file in ipairs(modules) do
	local listing = assert(io.popen(('luac -l -l -p "%s/%s" 2>&1'):format(root, file)))
	for line in listing:lines() do
		-- Lua 5.4: GETTABUP/SETTABUP on _ENV with a constant string key are global accesses.
		local op, name = line:match("%s([GS]ETTABUP)%s.-_ENV%s+\"([%w_]+)\"")
		if name and name:match("^%l") and not allowed[name] then
			problems[#problems + 1] = ("%s %s global '%s'"):format(file, op == "SETTABUP" and "writes" or "reads", name)
		end
	end
	listing:close()
end

local unique, seen = {}, {}
for _, problem in ipairs(problems) do
	if not seen[problem] then
		seen[problem] = true
		unique[#unique + 1] = problem
	end
end
assert(#unique == 0, table.concat(unique, "\n"))

-- Every addon.<Module>.<name> a module refers to must exist once the addon is loaded; a typo
-- or a missing export would otherwise only show up as a nil call in game.
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local missing = {}
for _, file in ipairs(modules) do
	local handle = assert(io.open(root .. "/" .. file, "rb"))
	local source = handle:read("*a"):gsub("%-%-[^\n]*", "")
	handle:close()
	for module, name in source:gmatch("addon%.(%u%w+)%.([%a_][%w_]*)") do
		local table_ = addon[module]
		if type(table_) == "table" and module ~= "RACE_FACTIONS" and table_[name] == nil then
			missing[#missing + 1] = ("%s uses addon.%s.%s, which is not defined"):format(file, module, name)
		end
	end
end
assert(#missing == 0, table.concat(missing, "\n"))
print(("PASS: %d addon modules use no stray lower-case globals or missing module members"):format(#modules))
