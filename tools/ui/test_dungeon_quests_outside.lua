-- At level 44 in Booty Bay the Searing Gorge step only waited (levels 45-48) and the log held Uldaman's quests,
-- which only the dungeon guide has: the arrow showed nothing. Those whose objective lies out in the world (Agmond's
-- Fate's urns, Solution to Doom's tablet) count now; work inside the dungeon (The Hidden Chamber) does not.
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
UnitLevel = function() return 44 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Stranglethorn Vale" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.2717, 0.7691 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Stranglethorn Vale" end

local log = {{"Agmond's Fate", 704, "Carved Stone Urn: 0/4"}, {"The Hidden Chamber", 2240, "Explore the Hidden Chamber"},
	{"Badlands Reagent Run II", 2501, "Vessel of Dragon's Blood: 0/3"}}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(i) return log[i][1], 40, nil, 0, nil, nil, nil, nil, log[i][2] end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function(_, i) return log[i][3], "item", false end
addon.QuestState.invalidateFrameCache()

-- Stranglethorn's quests are done, as the player's were: nothing to do in the zone.
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId and task.questId ~= 704 and task.questId ~= 2240 and task.questId ~= 2501 then
				for _, key in ipairs({"pickupWaypoint", "objectiveWaypoint", "turninWaypoint"}) do
					if task[key] and task[key].mapZone == "Stranglethorn Vale" then
						addon.state.db.completedQuests[task.questId] = true
					end
				end
			end
		end
	end
end
-- The Searing Gorge step with only its waiting quests left: a fake step of one quest at level 46.
local gorge = {zone = "Searing Gorge", tasks = {{questId = 3441, text = "Divine Retribution (3441)", minLevel = 46,
	pickupWaypoint = {continent = 2, mapZone = "Searing Gorge", text = "Kalaran Windblade", x = 39.06, y = 38.99}}}}
local entries = addon.Waypoints.collectActionableWaypoints(gorge)
assert(#entries >= 1, "the arrow has somewhere to go")
local found = {}
for _, entry in ipairs(entries) do
	assert(entry.elsewhere, "a quest in the log elsewhere")
	found[entry.waypoint.text or ""] = true
	assert(not (entry.waypoint.text or ""):find("entrance", 1, true), "not to Uldaman's entrance for work inside")
end
assert(found["Carved Stone Urn"], "Agmond's Fate's urns, out in the world")
assert(found["Scalding Whelp"], "Badlands Reagent Run II (Uldaman's guide): the whelps in Lethlor Ravine")
print("PASS: dungeon quests with objectives out in the world give the arrow somewhere to go")
