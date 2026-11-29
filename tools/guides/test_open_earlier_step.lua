-- A saved step can run ahead of the player (steps inserted by an update, or a step reached too early).
-- A level 29 Human in Duskwood stood on Arathi (level 30) waiting, while Southshore before it was open.
-- An earlier open step with something to do must win over waiting for a level.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
local level = 29
UnitLevel = function() return level end
GetRealZoneText = function() return "Duskwood" end
GetNumQuestLogEntries = function() return 0 end
GetQuestLogTitle = function() return nil end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}}

local function place(zone, x, y) return {continent = 2, mapZone = zone, text = zone, x = x, y = y} end
local southshore = {zone = "Hillsbrad Foothills: Southshore", minLevel = 28, maxLevel = 36, questIds = {536},
	races = {"Human"}, tasks = {{questId = 536, minLevel = 25, text = "Down the Coast (536)",
		pickupWaypoint = place("Hillsbrad Foothills", 50, 57), turninWaypoint = place("Hillsbrad Foothills", 50, 57)}}}
local arathi = {zone = "Arathi Highlands: Refuge Pointe", minLevel = 30, maxLevel = 40, questIds = {681},
	races = {"Human"}, tasks = {{questId = 681, minLevel = 30, text = "Northfold Manor (681)",
		pickupWaypoint = place("Arathi Highlands", 45, 47), turninWaypoint = place("Arathi Highlands", 45, 47)}}}
state.activeGuideId, state.activeGuide = "test", {steps = {southshore, arathi}}

state.currentStep = 2
assert(addon.Steps.findCurrentStep() == southshore and state.currentStep == 1,
	"an open earlier step should beat waiting for the next step's level")

-- Once the earlier step is done, the guide waits for the next one as before. (Outside its zone a
-- finished step is deliberately kept on screen, so this happens in Hillsbrad.)
state.db.completedQuests[536] = true
GetRealZoneText = function() return "Hillsbrad Foothills" end
state.currentStep = 1
assert(addon.Steps.findCurrentStep() == arathi, "with nothing left before it, the next step is shown to wait for")

-- At the right level the saved step simply continues (away from both zones).
state.db.completedQuests[536] = nil
GetRealZoneText = function() return "Duskwood" end
level = 31
state.currentStep = 2
assert(addon.Steps.findCurrentStep() == arathi, "an available saved step keeps its place")

-- A finished step from another zone is not held in a zone the guide routes: done with Wetlands and
-- standing in Duskwood (where an earlier step has quests), the guide moves to the next open step.
local wetlands = {zone = "Wetlands", minLevel = 20, maxLevel = 30, questIds = {324}, races = {"Human"},
	tasks = {{questId = 324, minLevel = 20, text = "The Lost Ingots (324)",
		pickupWaypoint = place("Wetlands", 10, 60), turninWaypoint = place("Wetlands", 10, 60)}}}
local duskwoodDone = {zone = "Duskwood", minLevel = 17, maxLevel = 30, questIds = {173}, races = {"Human"},
	tasks = {{questId = 173, minLevel = 23, text = "Worgen in the Woods (173)",
		pickupWaypoint = place("Duskwood", 75, 47), turninWaypoint = place("Duskwood", 75, 47)}}}
state.activeGuide = {steps = {duskwoodDone, wetlands, southshore, arathi}}
state.db.completedQuests = {[173] = true, [324] = true}
level = 29
GetRealZoneText = function() return "Duskwood" end
state.currentStep = 2
assert(addon.Steps.findCurrentStep() == southshore, "a finished Wetlands step must not be held in routed Duskwood")
-- In a zone without any route (a sea crossing) the finished step is still kept.
GetRealZoneText = function() return "The Great Sea" end
state.currentStep = 2
assert(addon.Steps.findCurrentStep() == wetlands, "a finished step is kept while crossing an unrouted zone")

print("PASS: an open earlier step wins over waiting for a later step's level")
