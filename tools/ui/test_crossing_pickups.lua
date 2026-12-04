-- At 59 in Stormwind the arrow sent a dwarf to Duke Hydraxis' island in Azshara for two quests to pick up, Poisoned
-- Water and Stormers and Rumblers: a long trip for little. Quests to pick up on another continent are worth the boat
-- for three or more of them in the step, not fewer.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 59 end
GetRealZoneText = function() return "Stormwind City" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.627, 0.729 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function(continent) if continent == 2 then return "Stormwind City" end return "Azshara" end
GetNumQuestLogEntries = function() return 0, 0 end
GetQuestLogTitle = function() return nil end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}}
local function pickup(questId, title)
	return {questId = questId, text = ("%s (%d)"):format(title, questId), minLevel = 55,
		pickupWaypoint = {continent = 1, mapZone = "Azshara", text = "Duke Hydraxis", x = 79.3, y = 73.7},
		turninWaypoint = {continent = 1, mapZone = "Azshara", text = "Duke Hydraxis", x = 79.3, y = 73.7}}
end
local function destinations(tasks)
	local step = {zone = "Azshara", minLevel = 55, maxLevel = 60, tasks = tasks}
	state.activeGuideId, state.activeGuide = "test", {steps = {step}}
	local found = {}
	for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints(step)) do
		if entry.waypoint and entry.waypoint.mapZone == "Azshara" then found[#found + 1] = entry end
	end
	return #found
end
assert(destinations({pickup(6804, "Poisoned Water"), pickup(6805, "Stormers and Rumblers")}) == 0,
	"two quests to pick up across the sea are not worth the trip")
assert(destinations({pickup(6804, "Poisoned Water"), pickup(6805, "Stormers and Rumblers"),
	pickup(6821, "Eye of the Emberseer")}) == 3, "three are")
print("PASS: quests to pick up on another continent take the arrow there only three or more at a time")
