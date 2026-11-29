-- Breadcrumbs are taken for their XP: the step waits for the pickup, not for the turn-in in the next area.
local root = assert(arg[1], "addon root required")
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
local Steps = addon.Steps

UnitRace = function() return "Night Elf", "NightElf" end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitLevel = function() return 20 end
local questLog = {}
GetNumQuestLogEntries = function() return #questLog end
GetQuestLogTitle = function(index)
	local entry = questLog[index]
	return entry.title, 20, nil, 0, nil, nil, nil, nil, entry.questId
end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}

local breadcrumb = {questId = 1056, text = "Journey to Stonetalon Peak (1056)", minLevel = 18, breadcrumb = true,
	supersededByQuestIds = {1057}}
local step = {questIds = {1056}, tasks = {breadcrumb}}

assert(addon.QuestState.isTaskRequired(breadcrumb), "a breadcrumb is part of the route, not optional")
assert(not Steps.isCompleted(step) and Steps.stepHasActionableQuest(step),
	"the step should send the player to pick up the breadcrumb")

questLog = {{title = "Journey to Stonetalon Peak", questId = 1056}}
assert(Steps.isCompleted(step), "a breadcrumb in the quest log no longer holds its step")
assert(not Steps.stepHasActionableQuest(step), "a taken breadcrumb is turned in later, not in this step")

questLog = {}
state.db.completedQuests[1057] = true
assert(Steps.isCompleted(step) and addon.QuestState.getQuestTaskState(breadcrumb) == "done",
	"a breadcrumb whose follow-up is done is no longer offered")

print("PASS: breadcrumb tasks are picked up in their step and turned in later")
