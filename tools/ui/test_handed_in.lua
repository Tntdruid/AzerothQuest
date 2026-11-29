-- Locked Away is handed in twice without ever being in the log (the outhouse and the cabinet only ask for a key).
-- The guide saw quests done only when they left the log, so after the cabinet the arrow came back to it. The game's
-- "<quest> completed." marks the guide task of that title done, the one handed in nearest when several share it.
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
ERR_QUEST_COMPLETE_S = "%s completed."
UnitLevel = function() return 52 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetNumQuestLogEntries = function() return 0 end
GetQuestLogTitle = function() return nil end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Western Plaguelands" end
GetRealZoneText = function() return "Western Plaguelands" end
local x, y = 0.4735, 0.4963 -- at the cabinet
GetPlayerMapPosition = function() return x, y end
GetTime = function() return 1 end
addon.QuestState.invalidateFrameCache()
local db = addon.state.db

assert(not addon.noteHandedIn("Something else entirely."), "other messages are not hand-ins")
assert(addon.noteHandedIn("Locked Away completed."), "a hand-in of a guide quest")
assert(db.completedQuests[5060] and not db.completedQuests[5059], "at the cabinet: the cabinet's Locked Away")
-- At the outhouse: the outhouse's, repeatable, counted once.
x, y = 0.4811, 0.4965
GetTime = function() return 100 end
assert(addon.noteHandedIn("Locked Away completed."), "the other Locked Away")
assert(db.completedQuests[5059] and db.completedOnceQuests[5059], "the outhouse's, done once")
print("PASS: a quest handed in without being in the log is marked done")
