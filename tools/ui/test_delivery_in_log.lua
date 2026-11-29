-- At 52 in the west of the Eastern Plaguelands with Auntie Marlene and Uncle Carlin in the log, the server never
-- marked them complete: with no objective, they counted as quests in progress, and the arrow went 1100 yards to the
-- termites past Marlene. A delivery in the log with no objective is ready to hand in; an escort is not.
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
UnitLevel = function() return 52 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end

local log = {}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(index)
	local entry = log[index]
	return entry.title, entry.level, nil, 0, nil, nil, entry.complete, nil, entry.id
end
GetNumQuestLeaderBoards = function(index) return #log[index].objectives end
GetQuestLogLeaderBoard = function(objective, index) return log[index].objectives[objective], "monster", false end

local function findTask(questId)
	for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId == questId then return task end
		end
	end
end
local function status(questId)
	addon.QuestState.invalidateFrameCache()
	return (addon.QuestState.getQuestTaskState or addon.getQuestTaskState)(findTask(questId))
end

assert(addon.QUEST_DELIVERIES[5152] and addon.QUEST_DELIVERIES[5241], "Auntie Marlene and Uncle Carlin are deliveries")
log = {
	{title = "Auntie Marlene", level = 56, id = 5152, objectives = {}},
	{title = "Uncle Carlin", level = 56, id = 5241, objectives = {}},
	{title = "A Plague Upon Thee", level = 55, id = 5903, objectives = {"Plagueland Termites: 0/100"}},
}
assert(status(5152) == "turnin", "Auntie Marlene is ready to hand in: " .. tostring(status(5152)))
assert(status(5241) == "turnin", "Uncle Carlin is ready to hand in")
assert(status(5903) == "active", "the termites are still to collect")
assert(addon.QuestState.isQuestReadyToTurnIn(5152), "ready for a follow-up waiting on it")

-- A quest with no objective in the log that is not a delivery (an escort, a scripted event) is not done yet.
local escort
for questId in pairs(addon.QUEST_LEVELS or {}) do
	if not addon.QUEST_DELIVERIES[questId] and not (addon.QUEST_WAIT_TO_HAND_IN or {})[questId] and findTask(questId) then
		escort = questId
		break
	end
end
assert(escort, "a guide quest that is no delivery")
log = {{title = "Escort", level = 50, id = escort, objectives = {}}}
assert(not addon.QuestState.isQuestReadyToTurnIn(escort), "no objective but no delivery: not ready")
print("PASS: a delivery in the log with no objective is ready to hand in")
