local scriptPath = debug.getinfo(1, "S").source:sub(2)
local scriptDirectory = scriptPath:match("^(.*)[/\\]") or "."
local root = arg[1] or scriptDirectory .. "/../.."

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end
dofile(root .. "/tools/load_addon.lua")(root)
for line in io.lines(root .. "/AzerothQuest.toc") do
	local guideFile = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if guideFile then assert(loadfile(root .. "/" .. guideFile))() end
end

-- 3.3.5 continent indexes (GetMapContinents / Astrolabe): 1 Kalimdor, 2 Eastern Kingdoms, 4 Northrend.
-- Zone names must match GetMapZones, e.g. "Stormwind City", not "Stormwind".
local continents = {
	[1] = {"Ashenvale", "Azshara", "Azuremyst Isle", "Bloodmyst Isle", "Darkshore", "Darnassus", "Desolace",
		"Durotar", "Dustwallow Marsh", "Felwood", "Feralas", "Moonglade", "Mulgore", "Orgrimmar", "Silithus",
		"Stonetalon Mountains", "Tanaris", "Teldrassil", "The Barrens", "The Exodar", "Thousand Needles",
		"Thunder Bluff", "Un'Goro Crater", "Winterspring"},
	[2] = {"Alterac Mountains", "Arathi Highlands", "Badlands", "Blasted Lands", "Burning Steppes",
		"Deadwind Pass", "Dun Morogh", "Duskwood", "Eastern Plaguelands", "Elwynn Forest", "Eversong Woods",
		"Ghostlands", "Hillsbrad Foothills", "Ironforge", "Isle of Quel'Danas", "Loch Modan", "Redridge Mountains",
		"Searing Gorge", "Silvermoon City", "Silverpine Forest", "Stormwind City", "Stranglethorn Vale",
		"Swamp of Sorrows", "The Hinterlands", "Tirisfal Glades", "Undercity", "Western Plaguelands", "Westfall",
		"Wetlands"},
	[3] = {"Blade's Edge Mountains", "Hellfire Peninsula", "Nagrand", "Netherstorm", "Shadowmoon Valley",
		"Shattrath City", "Terokkar Forest", "Zangarmarsh"},
	[4] = {"Borean Tundra", "Crystalsong Forest", "Dalaran", "Dragonblight", "Grizzly Hills", "Howling Fjord",
		"Hrothgar's Landing", "Icecrown", "Sholazar Basin", "The Storm Peaks", "Wintergrasp", "Zul'Drak"},
}
local continentByZone = {}
for continent, zones in pairs(continents) do
	for _, zone in ipairs(zones) do continentByZone[zone] = continent end
end

local checked, problems = 0, {}
local visited = {}
local function visit(value, path)
	if type(value) ~= "table" or visited[value] then return end
	visited[value] = true
	if value.mapZone and value.x then
		checked = checked + 1
		local expected = continentByZone[value.mapZone]
		if not expected then
			problems[#problems + 1] = ("%s: unknown zone name %q"):format(path, value.mapZone)
		elseif value.continent ~= expected then
			problems[#problems + 1] = ("%s: %s uses continent %s, expected %d"):format(
				path, value.mapZone, tostring(value.continent), expected)
		end
	end
	for key, child in pairs(value) do visit(child, path .. "." .. tostring(key)) end
end
visit(AzerothQuest.guides, "guides")

assert(checked > 1000, "expected to check the guide waypoints")
assert(#problems == 0, table.concat(problems, "\n"))
print(("PASS: %d guide waypoints use valid 3.3.5 zone names and continents"):format(checked))
