-- At 49 the Blasted Lands step was done and Burning Steppes opened at 50, with nothing in the log to do: the arrow had
-- nothing, while Extinguish the Firegut (Burning Steppes, from 49) could be taken. With nothing in the step and the
-- log, the arrow goes to the nearest quest of the guide that can be taken now, on this continent.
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
UnitLevel = function() return 49 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Ironforge" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.2124, 0.7809 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Ironforge" end
GetNumQuestLogEntries = function() return 0 end
GetItemInfo = function() return "Scalding Whelp Scale" end -- the server has the quest pack
GetQuestLogTitle = function() return nil end
addon.QuestState.invalidateFrameCache()

-- Every quest of the guide is done but Extinguish the Firegut, and the quest pack's Glass in the Webs in Searing Gorge: an
-- earlier step's quest, mostly one left out on purpose, comes only when no later step has one.
local blasted
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	if step.zone == "Blasted Lands" and not blasted then blasted = step end
	for _, task in ipairs(step.tasks or {}) do
		for _, questId in ipairs(type(task) == "table" and (task.questIds or {task.questId}) or {}) do
			if questId ~= 3823 and questId ~= 900004 then addon.state.db.completedQuests[questId] = true end
		end
	end
end
assert(blasted, "the Blasted Lands step")
local entries = addon.Waypoints.collectActionableWaypoints(blasted)
assert(#entries == 1 and entries[1].openElsewhere and entries[1].status == "pickup", "a quest to take: " .. #entries)
assert(entries[1].waypoint.mapZone == "Burning Steppes", "Extinguish the Firegut in the Burning Steppes, not "
	.. tostring(entries[1].waypoint.mapZone))
addon.state.db.completedQuests[3823] = true
entries = addon.Waypoints.collectActionableWaypoints(blasted)
assert(#entries == 1 and entries[1].waypoint.mapZone == "Searing Gorge", "then the earlier step's quest")
addon.state.db.completedQuests[3823] = nil
-- Not one that would be grey, nor with the quest log full.
UnitLevel = function() return 60 end
addon.QuestState.invalidateFrameCache()
for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints(blasted)) do
	assert(not entry.openElsewhere or not addon.QuestState.isQuestTrivial(3823), "no grey quest")
end
print("PASS: with nothing in the step or the log, the arrow goes to a quest that can be taken now")
