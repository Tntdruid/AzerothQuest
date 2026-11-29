local scriptPath = debug.getinfo(1, "S").source:sub(2)
local scriptDirectory = scriptPath:match("^(.*)[/\\]") or "."
local root = arg[1] or scriptDirectory .. "/../.."

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest

local state = addon.state
local findCurrentStep = addon.Steps.findCurrentStep
local areTaskPrerequisitesMet = addon.QuestState.areTaskPrerequisitesMet

local completed, questLog = {}, {}
IsQuestFlaggedCompleted = function(questId) return completed[questId] == true end
GetNumQuestLogEntries = function() return #questLog end
GetQuestLogTitle = function(index)
	local questId = questLog[index]
	return "Quest " .. questId, 20, nil, 0, nil, nil, nil, nil, questId
end
UnitLevel = function() return 20 end
UnitRace = function() return "Orc", "Orc" end
GetRealZoneText = function() return "Testzone" end

local function task(questId, options)
	local result = {questId = questId, text = "Quest " .. questId, minLevel = 1}
	for key, value in pairs(options or {}) do result[key] = value end
	return result
end
local function step(tasks)
	local questIds = {}
	for _, entry in ipairs(tasks) do questIds[#questIds + 1] = entry.questId end
	return {zone = "Testzone", minLevel = 1, maxLevel = 60, questIds = questIds, tasks = tasks}
end

-- Step 1 only has a quest unlocked by step 2's chain; step 2 is actionable now.
local guide = {steps = {
	step({task(102, {prerequisiteQuestIds = {201}})}),
	step({task(201), task(202, {prerequisiteQuestIds = {201}})}),
}}
state.db = {guideSteps = {}, guideRaces = {}}
state.activeGuideId = "test"
state.currentStep = 1
state.activeGuide = guide

assert(findCurrentStep() == guide.steps[2],
	"a step whose remaining quests wait on a later chain must not hold the guide")
completed[201] = true
assert(findCurrentStep() == guide.steps[1],
	"the earlier step must be selected again once its quest unlocks")

-- With nothing actionable anywhere, the first open step in the zone is still shown.
completed[201] = nil
guide.steps[2].tasks[1] = task(201, {prerequisiteQuestIds = {999}})
assert(findCurrentStep() == guide.steps[1], "without actionable steps the first open zone step remains selected")

-- Quests offered only while their parent quest is in the quest log.
local update = task(6545, {activeParentQuestIds = {6543}})
assert(not areTaskPrerequisitesMet(update), "an active-parent quest must stay locked before its parent is accepted")
questLog = {6543}
assert(areTaskPrerequisitesMet(update), "an active-parent quest must unlock while its parent is in the quest log")
questLog = {}
completed[6543] = true
assert(not areTaskPrerequisitesMet(update), "an active-parent quest must lock again once its parent is turned in")

print("PASS: guide flow skips blocked steps and supports active-parent quests")
