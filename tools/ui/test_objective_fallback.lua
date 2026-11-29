-- Westfall Stew (38) had a "Westfall gathering area" waypoint in the middle of the zone for when its objectives
-- are not read yet, and the arrow stayed there with only the Murloc Eyes left on the coast. The area is gone, and
-- with unread objectives the arrow takes the nearest of the quest's own objective spots.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
local stew
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 38 then stew = task end
	end
end
assert(not stew.objectiveWaypoint, "no spot between the ingredients")
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.47, 0.11 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Westfall" end
local unread = addon.Waypoints.getTaskWaypoint(stew, "active", {})
assert(unread.text == "Murlocs", "with nothing read the nearest ingredient spot: " .. tostring(unread.text))
local murlocs = addon.Waypoints.getTaskWaypoint(stew, "active",
	{"Stringy Vulture Meat: 3/3", "Murloc Eye: 0/3", "Goretusk Snout: 3/3", "Okra: 3/3"})
assert(murlocs.text == "Murlocs", "only the Murloc Eyes left: the murlocs")
-- The Algaz Gauntlet: with the Dragonmaw dead only "Traverse Dun Algaz" is left, an objective without a count.
-- The arrow stayed on the Dragonmaw Grunts and Scouts; it goes to the north end of the pass.
local gauntlet
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 455 then gauntlet = task end
	end
end
GetMapZones = function() return "Wetlands" end
GetPlayerMapPosition = function() return 0.49, 0.77 end
local traverse = addon.Waypoints.getTaskWaypoint(gauntlet, "active",
	{"Dragonmaw Scout slain: 8/8", "Dragonmaw Grunt slain: 6/6", "Traverse Dun Algaz"})
assert(traverse.text == "Traverse Dun Algaz", "only the pass left: " .. tostring(traverse.text))
-- Traversed first, with Dragonmaw still to kill: the done objective without a count is not pointed to.
local traversedFirst = {"Dragonmaw Scout slain: 8/8", "Dragonmaw Grunt slain: 2/6", "Traverse Dun Algaz"}
traversedFirst.done = {["Traverse Dun Algaz"] = true}
GetPlayerMapPosition = function() return 0.537, 0.703 end
assert(addon.Waypoints.getTaskWaypoint(gauntlet, "active", traversedFirst).text == "Dragonmaw Grunts",
	"the pass done: the grunts")
-- Bhag'thera is one spawn pool of three places: the arrow takes the nearest while the fang is missing.
local bhagthera
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 193 then bhagthera = task end
	end
end
assert(#bhagthera.objectiveWaypoints == 3, "all three of Bhag'thera's spawn places")
GetMapZones = function() return "Stranglethorn Vale" end
GetPlayerMapPosition = function() return 0.47, 0.30 end
GetTime = function() return 100 end -- the position is cached for half a second
local panther = addon.Waypoints.getTaskWaypoint(bhagthera, "active", {"Fang of Bhag'thera: 0/1"})
assert(panther.x == 47.15, "the nearest place: " .. tostring(panther.x))
-- A quest in the log with no objectives goes on to its finisher: Cortello's Riddle, taken from the scroll on the
-- shore, is handed in to A Soggy Scroll in Swamp of Sorrows.
local riddle = {questId = 624, text = "Cortello's Riddle (624)",
	pickupWaypoint = {continent = 2, mapZone = "Stranglethorn Vale", text = "Cortello's Riddle", x = 30.64, y = 90.17},
	turninWaypoint = {continent = 2, mapZone = "Swamp of Sorrows", text = "A Soggy Scroll", x = 22.87, y = 48.19}}
assert(addon.Waypoints.getTaskWaypoint(riddle, "active", {}).text == "A Soggy Scroll", "on to the next scroll")
print("PASS: quests with several objective spots never point between them")
