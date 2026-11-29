-- Rage of Ages and the other Blasted Lands buff quests are repeatable after the first time; repeatable quests never
-- reach the server's list of completed quests, so the guide offered them again and again. Handed in once, a quest
-- the server lets the player repeat (QUEST_REPEATABLE) is done for the guide, and not taken for abandoned.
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
wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end return t end
UnitLevel = function() return 50 end

assert(addon.QUEST_REPEATABLE[2582] and not addon.QUEST_REPEATABLE[2581], "Rage of Ages repeats; Snickerfang Jowls does not")
local rage
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 2582 then rage = task end
	end
end
assert(rage and rage.completeOnce, "Rage of Ages is done once handed in")

-- In the log and complete, then handed in: gone from the log, never on the server's list.
local log = {{"Rage of Ages", 2582, true}}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(i) return log[i][1], 50, nil, 0, nil, nil, log[i][3] and 1 or nil, nil, log[i][2] end
addon.QuestState.invalidateFrameCache()
addon.QuestState.trackQuestLogChanges()
log = {}
addon.QuestState.invalidateFrameCache()
addon.QuestState.trackQuestLogChanges()
GetQuestsCompleted = function(list) end
addon.QuestState.refreshCompletedCache()
addon.QuestState.reconcileCompletedQuests()
assert(addon.QuestState.isTaskCompleted(rage), "handed in once: done")
assert(not addon.state.db.skippedQuests[2582], "done, not abandoned")
-- A Boar's Vitality skipped: Spirit of the Boar after it can never be taken, and held the Blasted Lands step as locked.
local spirit
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 2584 then spirit = task end
	end
end
assert(not addon.QuestState.isTaskCompleted(spirit), "A Boar's Vitality still to do: Spirit of the Boar waits")
addon.state.db.skippedQuests[2583] = true
assert(addon.QuestState.isTaskCompleted(spirit), "its prerequisite skipped: Spirit of the Boar is out of the way")
assert(addon.QuestState.getQuestTaskState(spirit) == "skipped", "and shown as skipped")
addon.state.db.completedQuests[2583] = true
assert(addon.QuestState.isPrerequisiteSkipped(spirit) == false, "done after all: Spirit of the Boar is back")
print("PASS: repeatable quests are done once handed in")
