-- WoW reads the file paths in an XML file relative to that file's folder. Libs\embeds.xml named its libraries as
-- "Libs\LibStub\LibStub.lua", so WoW looked in Libs\Libs and loaded none of them (FrameXML.log): AzerothQuest ran on
-- another addon's Ace3 and on TomTom's Astrolabe. Every file the TOC loads, and every file its XML loads, must exist.
local root = arg[1] or "."
local function exists(path)
	local handle = io.open(path, "rb")
	if handle then handle:close() return true end
	return false
end
local missing, checked, seen = {}, 0, {}
local function checkXml(path)
	if seen[path] then return end
	seen[path] = true
	local handle = assert(io.open(path, "rb"), "cannot open " .. path)
	local text = handle:read("*a")
	handle:close()
	text = text:gsub("<!%-%-.-%-%->", "")
	local folder = path:match("^(.*)/") or "."
	for kind, file in text:gmatch("<(%a+)%s+file=\"([^\"]+)\"") do
		local target = folder .. "/" .. file:gsub("\\", "/")
		checked = checked + 1
		if not exists(target) then
			missing[#missing + 1] = path .. ": " .. file
		elseif kind == "Include" then
			checkXml(target)
		end
	end
end
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\r", ""):match("^([^#%s].-)%s*$")
	if file and file ~= "" then
		local target = root .. "/" .. file:gsub("\\", "/")
		checked = checked + 1
		if not exists(target) then
			missing[#missing + 1] = "AzerothQuest.toc: " .. file
		elseif target:lower():match("%.xml$") then
			checkXml(target)
		end
	end
end
assert(#missing == 0, "files that would not load:\n  " .. table.concat(missing, "\n  "))
assert(seen[root .. "/Libs/!Astrolabe/Load.xml"], "Astrolabe is loaded from Libs/embeds.xml")
print(("PASS: all %d files the TOC and its XML name exist where WoW looks for them"):format(checked))
