-- Pamela's Doll is put together from its head, left and right side, which lie in Darrowshire's houses. The arrow
-- stood at Pamela with the quest in the log. A quest in the log with a preparation goes to the nearest part still
-- missing, then to its finish.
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
local doll
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 5149 then doll = task end
	end
end
assert(doll and doll.preparation, "Pamela's Doll has its parts")
local bags = {}
GetItemCount = function(item) return bags[item] or 0 end
local function target() return addon.Waypoints.getTaskWaypoint(doll, "active", {"Pamela's Doll: 0/1"}).text end
assert(target():find("Doll's", 1, true), "a part first: " .. target())
bags[12886], bags[12887] = 1, 1
assert(target():find("Right Side", 1, true), "the part still missing: " .. target())
bags[12888] = 1
assert(target() == "Pamela Redpath", "all parts: back to Pamela")
-- All Along the Watchtowers: the log says "Tower One marked", the guide "Andorhal Tower One". With Tower Four marked
-- the arrow stayed at Tower Four.
local towers
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 5097 then towers = task end
	end
end
local log = {"Tower One marked: 0/1", "Tower Two marked: 0/1", "Tower Three marked: 0/1", "Tower Four marked: 1/1"}
for _ = 1, 3 do
	local spot = addon.Waypoints.getTaskWaypoint(towers, "active", log).text
	assert(spot ~= "Andorhal Tower Four", "a tower still to mark, not Tower Four")
end
-- When Smokey Sings: eight Scourge Structures, one counted objective. The arrow skips those where the count went up.
local smokey
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 6041 then smokey = task end
	end
end
assert(smokey and #smokey.objectiveWaypoints == 8, "the eight structures")
local first = smokey.objectiveWaypoints[1].waypoint
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Eastern Plaguelands" end
GetRealZoneText = function() return "Eastern Plaguelands" end
GetPlayerMapPosition = function() return first.x / 100, first.y / 100 end
local count = 0
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "When Smokey Sings, I Get Violent", 56, nil, 0, nil, nil, nil, nil, 6041 end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return ("Scourge Structures Destroyed: %d/8"):format(count), "monster", false end
addon.LearnedSpots.recordProgress()
count = 1
addon.LearnedSpots.recordProgress()
local log = {"Scourge Structures Destroyed: 1/8"}
local spots = {}
for _, destination in ipairs(smokey.objectiveWaypoints) do spots[#spots + 1] = destination.waypoint end
local left = addon.LearnedSpots.notVisited(6041, spots)
assert(#left == 7, "the destroyed one is left out: " .. #left)
-- The Stones That Bind Us: "Servants of Grol Freed: 3/3" for the guide's "Servant of Grol". With Grol's done the
-- arrow stayed at the Servants of Grol.
local namesMatch = addon.Waypoints.namesMatch
assert(namesMatch("Servants of Grol Freed", "Servant of Grol"), "plural and Freed aside")
assert(not namesMatch("Servants of Razelikh Freed", "Servant of Grol"), "another servant")
assert(namesMatch("Tower One marked", "Andorhal Tower One"), "the shorter log name")
local stones
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 2681 then stones = task end
	end
end
local stonesLog = {"Servants of Razelikh Freed: 0/9", "Servants of Grol Freed: 3/3", "Servants of Allistarj Freed: 0/3",
	"Servants of Sevine Freed: 0/3"}
GetPlayerMapPosition = function() return 0.412, 0.144 end -- at the Servants of Grol
assert(addon.Waypoints.getTaskWaypoint(stones, "active", stonesLog).text ~= "Servant of Grol", "on to the others")
-- From the server's data (QUEST_PREPARATIONS): quests only handed in get where their items are found, then the
-- hand-in; trade goods (Traitor to the Bloodsail's Silk Cloth) do not.
assert(addon.QUEST_PREPARATIONS[2741] and addon.QUEST_PREPARATIONS[2741][1], "The Super Egg-O-Matic is only handed in")
assert(not addon.QUEST_PREPARATIONS[9259], "no preparation for cloth")
print("PASS: a quest made from parts goes to the parts still missing")
