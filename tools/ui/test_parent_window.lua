-- Guarded Thunderbrew Barrel (403) is offered only while Bitter Rivals (310) is in the log. Handing in Bitter
-- Rivals first made it impossible to take, yet the Kharanos step waited for it for good. Once the parent is
-- handed in and the quest is not in the log, the guide no longer waits for it.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local QuestState = addon.QuestState

UnitLevel = function() return 10 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
local log = {}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(index) return log[index][1], 5, nil, 0, nil, nil, nil, nil, log[index][2] end
GetNumQuestLeaderBoards = function() return 0 end
addon.state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}}
local barrel = {questId = 403, text = "Guarded Thunderbrew Barrel (403)", minLevel = 1, activeParentQuestIds = {310}}
local step = {questIds = {403}, tasks = {barrel}}

assert(QuestState.isTaskRequired(barrel) and not addon.Steps.isCompleted(step), "before Bitter Rivals the barrel is part of the step")
log = {{"Bitter Rivals", 310}}
assert(QuestState.isTaskRequired(barrel), "with Bitter Rivals in the log the barrel can be taken")
log = {}
addon.state.db.completedQuests[310] = true
assert(not QuestState.isTaskRequired(barrel), "with Bitter Rivals handed in the barrel can no longer be taken")
assert(addon.Steps.isCompleted(step), "and the step does not wait for it")
log = {{"Guarded Thunderbrew Barrel", 403}}
assert(QuestState.isTaskRequired(barrel), "taken in time, the barrel is still part of the step")
print("PASS: a quest offered only during its parent is not waited for once the parent is handed in")
