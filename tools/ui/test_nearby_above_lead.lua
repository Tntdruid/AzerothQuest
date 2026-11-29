-- At 52 with the lead at 3, Demon Dogs (level 56, from 53) was in the log and its Plaguehounds stood around the player,
-- but it waited for 53 and the arrow went 1000 yards to the termites. A quest in the log above the lead whose objective
-- is within 300 yards is done now, unless red; farther away it still waits.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 3, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
addon:FinalizeGuides()
addon.state.activeGuide = addon.guides.eastern_kingdoms
addon.state.activeGuideId = "eastern_kingdoms"
UnitLevel = function() return 52 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Eastern Plaguelands" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Eastern Plaguelands" end
GetNumQuestLeaderBoards = function() return 1 end
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "Demon Dogs", 56, nil, 0, nil, nil, nil, nil, 5542 end
GetQuestLogLeaderBoard = function() return "Plaguehound Runt slain: 1/20", "monster", false end
addon.QuestState.invalidateFrameCache()
local dogs, step
for _, guideStep in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(guideStep.tasks or {}) do
		if type(task) == "table" and task.questId == 5542 then dogs, step = task, guideStep end
	end
end
assert(dogs and addon.QuestState.getWaitLevel(dogs, "active"), "Demon Dogs is above the lead at 52")
local spot = addon.Waypoints.getTaskWaypoint(dogs, "active", {"Plaguehound Runt slain: 1/20"})
local function offered()
	for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints({zone = step.zone, tasks = {dogs}})) do
		if entry.waypoint == spot or entry.waypoint.text == spot.text then return not entry.waitingFallback end
	end
	return false
end
-- Eastern Plaguelands is about 4000 by 2700 yards.
Astrolabe = {ComputeDistance = function(_, _, _, x1, y1, _, _, x2, y2)
	return math.sqrt(((x1 - x2) * 4000) ^ 2 + ((y1 - y2) * 2700) ^ 2)
end}
local x, y = spot.x / 100, spot.y / 100
GetPlayerMapPosition = function() return x, y end
GetTime = function() return 1 end
assert(offered(), "its hounds around the player: done now")
x, y = 0.04, 0.37
GetTime = function() return 100 end
assert(not offered(), "far away: it waits for its level")
-- Unless a hound counted up here a moment ago: the runts are all over the zone, not only at the guide's spot.
local count = 2
GetQuestLogLeaderBoard = function() return ("Plaguehound Runt slain: %d/20"):format(count), "monster", false end
addon.LearnedSpots.recordProgress()
count = 3
addon.LearnedSpots.recordProgress()
GetTime = function() return 200 end
assert(offered(), "progress here a moment ago: done now")
GetTime = function() return 900 end
assert(not offered(), "ten minutes later it waits again")
print("PASS: a quest in the log above the lead is done when its objective is close")
