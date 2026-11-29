-- At level 21 in Menethil Harbor (quest level lead +2) the Wetlands step only waited for The Third Fleet, the
-- Wetlands quests in the log were red, and Shadow Magic (Redridge) was in the log too: the arrow showed nothing.
-- With nothing to do in the step or the zone, it goes to the nearest quest in the log that can be done now.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 2, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
addon:FinalizeGuides()
addon.state.activeGuide = addon.guides.eastern_kingdoms
addon.state.activeGuideId = "eastern_kingdoms"

UnitLevel = function() return 21 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Wetlands" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.108, 0.599 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Wetlands" end

local log = {{"Shadow Magic", 115, "Midnight Orb: 0/3"}, {"Blisters on The Land", 275, "Fen Creeper slain: 0/12"}}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(i) return log[i][1], 23, nil, 0, nil, nil, nil, nil, log[i][2] end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function(_, i) return log[i][3], "item", false end
addon.QuestState.invalidateFrameCache()

-- Every Wetlands quest is done but those in the report: The Third Fleet (level 25) and the red ones in the log.
local open = {[288] = true, [275] = true, [471] = true, [115] = true}
local wetlands
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 288 then wetlands = step end
		if type(task) == "table" and task.questId and not open[task.questId] then
			for _, key in ipairs({"pickupWaypoint", "objectiveWaypoint", "turninWaypoint"}) do
				if task[key] and task[key].mapZone == "Wetlands" then addon.state.db.completedQuests[task.questId] = true end
			end
		end
	end
end
local entries = addon.Waypoints.collectActionableWaypoints(wetlands)
assert(#entries >= 1, "the arrow has somewhere to go")
for _, entry in ipairs(entries) do
	assert(entry.elsewhere, "only quests from the log elsewhere")
	assert(entry.waypoint.mapZone == "Redridge Mountains", "Shadow Magic in Redridge, not the red Blisters on The Land: "
		.. tostring(entry.waypoint.mapZone))
end
-- A dungeon guide's quest ready to hand in counts too: Bring the Light (Razorfen Downs) for Archbishop Benedictus
-- in Stormwind, while the active guide had nothing to do. Its dungeon objectives are not pointed to.
log = {{"Bring the Light", 3636, "Amnennar the Coldbringer slain: 1/1"}}
local complete = true
GetQuestLogTitle = function(i) return log[i][1], 42, nil, 0, nil, nil, complete and 1 or nil, nil, log[i][2] end
addon.QuestState.invalidateFrameCache()
local handIn = addon.Waypoints.collectActionableWaypoints(wetlands)
assert(#handIn == 1 and handIn[1].status == "turnin" and handIn[1].waypoint.mapZone == "Stormwind City",
	"to Stormwind with Bring the Light")
complete = false
addon.QuestState.invalidateFrameCache()
-- (Quests to take elsewhere may come instead: nothing else is left.)
for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints(wetlands)) do
	assert(entry.openElsewhere or entry.waypoint.mapZone ~= "Stormwind City" and not entry.waypoint.text:find("Amnennar", 1, true),
		"not into the dungeon for its objective")
end
GetQuestLogTitle = function(i) return log[i][1], 23, nil, 0, nil, nil, nil, nil, log[i][2] end

-- A running timer comes first, in any step or zone: A Meal Served Cold, 30 minutes, took second place to Arathi.
log = {{"A Meal Served Cold", 212, "Chilled Basilisk Haunch: 0/1"}, {"Shadow Magic", 115, "Midnight Orb: 0/3"}}
GetQuestTimers = function() return 1500 end
GetQuestIndexForTimer = function() return 1 end
addon.QuestState.invalidateFrameCache()
local timed = addon.Waypoints.collectActionableWaypoints(wetlands)
assert(#timed == 1 and timed[1].timed and timed[1].waypoint.mapZone == "Stranglethorn Vale",
	"the timed quest takes the arrow")
-- Two timers: the one with less time left comes first. MacKreel's Moonshine (15 minutes) with one minute left
-- beats A Meal Served Cold with 25.
log = {{"A Meal Served Cold", 212, "Chilled Basilisk Haunch: 0/1"}, {"MacKreel's Moonshine", 647, ""}}
GetQuestTimers = function() return 1500, 60 end
GetQuestIndexForTimer = function(timer) return timer end
addon.QuestState.invalidateFrameCache()
timed = addon.Waypoints.collectActionableWaypoints(wetlands)
assert(#timed == 1 and timed[1].waypoint.mapZone ~= "Stranglethorn Vale",
	"the moonshine first: " .. tostring(timed[1] and timed[1].waypoint.mapZone))
GetQuestTimers = function() return 60, 1500 end
addon.QuestState.invalidateFrameCache()
timed = addon.Waypoints.collectActionableWaypoints(wetlands)
assert(#timed == 1 and timed[1].waypoint.mapZone == "Stranglethorn Vale", "the haunch first when it has less time")
GetQuestTimers = function() end
addon.QuestState.invalidateFrameCache()
for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints(wetlands)) do
	assert(not entry.timed, "no timer running, no priority")
end
print("PASS: with nothing to do in the step or zone, the arrow goes to a quest in the log elsewhere")
