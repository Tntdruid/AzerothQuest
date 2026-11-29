-- After logging out or /reload the guide sometimes showed other quests and steps: it chose, and saved, a step
-- before the server's list of completed quests had arrived. Until the list is in (or 10 seconds have passed)
-- the saved step is kept as it is.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local QuestState = addon.QuestState
local now = 100
GetTime = function() return now end
QueryQuestsCompleted = function() end
assert(QuestState.isLoginDataReady() == false or QuestState.isLoginDataReady() == true, "callable before asking")
QuestState.requestCompletedQuests()
assert(not QuestState.isLoginDataReady(), "just asked: not ready")
now = 105
assert(not QuestState.isLoginDataReady(), "five seconds on: still waiting for the list")

addon.state.activeGuide = {steps = {{zone = "A", tasks = {}}, {zone = "B", tasks = {}}, {zone = "C", tasks = {}}}}
addon.state.activeGuideId = "test"
addon.state.db = {guideSteps = {test = 3}, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}}
addon.state.currentStep = 3
assert(addon.Steps.findCurrentStep() == addon.state.activeGuide.steps[3], "the saved step is kept while waiting")
assert(addon.state.db.guideSteps.test == 3, "and nothing is saved over it")

wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end end
GetQuestsCompleted = function(list) list[1] = true end
QuestState.refreshCompletedCache()
assert(QuestState.isLoginDataReady(), "the list is in: ready")
QueryQuestsCompleted = nil
print("PASS: the saved step is kept until the server's completed quests are known")
