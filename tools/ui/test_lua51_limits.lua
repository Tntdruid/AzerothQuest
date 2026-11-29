-- WoW 3.3.5 runs Lua 5.1: a function may have at most 200 active locals and 60 upvalues, or the
-- client refuses to load the file. The tests run on a newer Lua with higher limits, so check the
-- addon's own files with `luac -l -l` and keep a safety margin.
local root = arg[1] or "."
local MAX_LOCALS, MAX_UPVALUES = 160, 50

local files = {}
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^([^#][^/]*%.lua)%s*$")
	if file then files[#files + 1] = file end
end
assert(#files >= 5, "expected the addon's own Lua files in the TOC")

local problems, checked = {}, 0
for _, file in ipairs(files) do
	local listing = assert(io.popen(('luac -l -l -p "%s/%s" 2>&1'):format(root, file)))
	local current
	for line in listing:lines() do
		local kind, first, last = line:match("^(%a+) <[^>]-:(%d+),(%d+)>")
		if kind then
			current = kind == "main" and (file .. " main chunk") or ("%s lines %s-%s"):format(file, first, last)
		end
		local upvalues, locals = line:match("^%d+%+? params, %d+ slots?, (%d+) upvalues?, (%d+) locals?")
		if current and upvalues then
			checked = checked + 1
			if tonumber(locals) > MAX_LOCALS then
				problems[#problems + 1] = ("%s declares %s locals (limit %d)"):format(current, locals, MAX_LOCALS)
			end
			if tonumber(upvalues) > MAX_UPVALUES then
				problems[#problems + 1] = ("%s uses %s upvalues (limit %d)"):format(current, upvalues, MAX_UPVALUES)
			end
			current = nil
		end
	end
	listing:close()
end

assert(checked > 50, "luac listing was not parsed")
assert(#problems == 0, table.concat(problems, "\n"))
print(("PASS: %d functions stay within the Lua 5.1 local and upvalue limits"):format(checked))
