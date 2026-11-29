-- The server offers a chain's next quest (RewardNextQuest) the moment the previous one is handed in,
-- before the quest log update marks the turn-in. Auto-accept must already see the follow-up as
-- available: The Doomed Fleet (270) -> Lightforge Iron (321) at Glorin Steelbrow.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitLevel = function() return 29 end
addon.Print = function() end
local now = 1000
GetTime = function() return now end
local questLog = {{title = "The Doomed Fleet", questId = 270, complete = 1}}
GetNumQuestLogEntries = function() return #questLog end
GetQuestLogTitle = function(index)
	local entry = questLog[index]
	return entry.title, 29, nil, 0, nil, nil, entry.complete, nil, entry.questId
end

state.db = {autoAcceptQuests = true, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}}
state.activeGuideId = "test"
state.activeGuide = {steps = {{tasks = {
	{questId = 270, text = "The Doomed Fleet (270)"},
	{questId = 321, text = "Lightforge Iron (321)", prerequisiteQuestIds = {270}},
}}}}
local lightforge = state.activeGuide.steps[1].tasks[2]

local accepted
GetTitleText = function() return "Lightforge Iron" end
QuestDetailAcceptButton_OnClick = function() accepted = true end

assert(addon.QuestState.getQuestTaskState(lightforge) == "locked", "Lightforge Iron waits for The Doomed Fleet")
-- Taking the reward: the quest is still in the log when the follow-up opens.
assert(addon.QuestState.recordTurnIn("The Doomed Fleet") == 270, "the hand-in is matched to its quest ID")
addon:OnQuestDetail()
assert(accepted, "the follow-up offered right after the hand-in should be auto-accepted")

-- A hand-in that never went through (full bags) stops counting after a short while.
now = now + 11
assert(addon.QuestState.getQuestTaskState(lightforge) == "locked", "an unconfirmed hand-in expires")

-- Core records every reward, from the player or from auto-turn-in.
local coreFile = assert(io.open(root .. "/Core.lua", "rb"))
local core = coreFile:read("*a")
coreFile:close()
assert(core:find('hooksecurefunc("GetQuestReward"', 1, true) and core:find("recordTurnIn", 1, true),
	"Core should hook GetQuestReward to record hand-ins")

print("PASS: a chain's next quest is auto-accepted right after the previous hand-in")
