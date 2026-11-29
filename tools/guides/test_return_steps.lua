-- Southshore gives Baron's Demise (level 40) to characters arriving at 28. Such quests move to a
-- "Return to" step of their zone, placed where the route reaches their level, and a step waiting for
-- a level no longer holds up later zones the player can quest in now.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()
addon:FinalizeGuides() -- a second call changes nothing

local function findTask(steps, questId)
	for index, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId == questId then
				return index, step
			end
		end
	end
end
local steps = addon.guides.eastern_kingdoms.steps
local southshoreIndex, southshore = findTask(steps, 536)
local returnIndex, returnStep = findTask(steps, 523)
assert(returnStep.returnStep and returnStep.zone == southshore.zone, "Baron's Demise should be in a Southshore return step")
assert(select(2, findTask(steps, 504)) == returnStep, "Crushridge Warmongers goes back to Southshore with it")
assert(select(2, findTask(steps, 500)) == southshore and select(2, findTask(steps, 522)) == southshore,
	"Crushridge Bounty (opens at 31) and Assassin's Contract (33) stay in the first visit")
for _, questId in ipairs(southshore.questIds) do
	assert(questId ~= 523, "the first visit no longer waits for Baron's Demise")
end
local bayIndex = findTask(steps, 575)
local bloodsailIndex = findTask(steps, 595)
assert(returnIndex > southshoreIndex and returnStep.minLevel == 35 and returnIndex > bayIndex and returnIndex < bloodsailIndex,
	"the return step (35) comes after Booty Bay (33) and before the Bloodsail Buccaneers (37) in Stranglethorn")
-- Chains split further when they run on: the Tower of Althalaxx reaches level 26 from a level 13 step.
local _, althalaxx5 = findTask(addon.guides.kalimdor.steps, 973)
local _, althalaxx9 = findTask(addon.guides.kalimdor.steps, 981)
assert(althalaxx5.returnStep and althalaxx9.returnStep and althalaxx9 ~= althalaxx5 and althalaxx9.minLevel == 26,
	"the Althalaxx chain should return at 19 and again at 26")

-- Step choice: a level 32 Human done with Arathi passes the Southshore return (34) for Stranglethorn.
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
local level = 32
UnitLevel = function() return level end
GetRealZoneText = function() return "Ironforge" end
GetNumQuestLogEntries = function() return 0 end
GetQuestLogTitle = function() return nil end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}}
local function place(zone) return {continent = 2, mapZone = zone, text = zone, x = 50, y = 50} end
local function step(zone, minLevel, questId, isReturn)
	return {zone = zone, minLevel = minLevel, maxLevel = minLevel + 6, questIds = {questId}, races = {"Human"},
		returnStep = isReturn, tasks = {{questId = questId, minLevel = minLevel, text = zone,
			pickupWaypoint = place(zone), turninWaypoint = place(zone)}}}
end
local back = step("Hillsbrad Foothills", 34, 523, true)
local stranglethorn = step("Stranglethorn Vale", 30, 185)
state.activeGuideId, state.activeGuide = "test", {steps = {back, stranglethorn}}
state.currentStep = 1
assert(addon.Steps.findCurrentStep() == stranglethorn, "a waiting return step must not hold up Stranglethorn")
state.db.completedQuests[185] = true
state.currentStep = 1
assert(addon.Steps.findCurrentStep() == back, "with nothing else to do, the guide waits for the return step")
level = 34
state.db.completedQuests[185] = nil
state.currentStep = 1
assert(addon.Steps.findCurrentStep() == back, "at its level the return step comes first again")

print("PASS: quests far above a step's level return later in their own zone")
