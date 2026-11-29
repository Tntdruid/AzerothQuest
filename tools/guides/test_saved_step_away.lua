-- Away from the saved step's zone the guide keeps that step while travelling, but not past an earlier
-- open step with quests in the log: a level 13 dwarf in Westfall had Redridge saved while Loch Modan,
-- before it in the guide, had Filthy Paws in the log, and the arrow said to fly to Lakeshire. An earlier
-- step skipped with the step arrows, with nothing in the log, stays skipped.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 13 end
GetRealZoneText = function() return "Westfall" end
local log = {}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(index) return log[index][1], 13, nil, 0, nil, nil, nil, nil, log[index][2] end
GetNumQuestLeaderBoards = function() return 0 end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}}

local function place(zone, x, y) return {continent = 2, mapZone = zone, text = zone, x = x, y = y} end
local westfall = {zone = "Westfall", minLevel = 10, maxLevel = 16, questIds = {38}, races = {"Dwarf"},
	tasks = {{questId = 38, minLevel = 9, text = "Westfall Stew (38)",
		pickupWaypoint = place("Westfall", 56, 30), turninWaypoint = place("Westfall", 56, 30)}}}
local lochModan = {zone = "Loch Modan", minLevel = 10, maxLevel = 18, questIds = {307, 416}, races = {"Dwarf"},
	tasks = {{questId = 307, minLevel = 10, text = "Filthy Paws (307)",
		pickupWaypoint = place("Loch Modan", 37, 49), turninWaypoint = place("Loch Modan", 37, 49)},
		{questId = 416, minLevel = 10, text = "Rat Catching (416)",
		pickupWaypoint = place("Loch Modan", 34, 46), turninWaypoint = place("Loch Modan", 34, 46)}}}
local redridge = {zone = "Redridge Mountains", minLevel = 11, maxLevel = 18, questIds = {244}, races = {"Dwarf"},
	tasks = {{questId = 244, minLevel = 11, text = "Encroaching Gnolls (244)",
		pickupWaypoint = place("Redridge Mountains", 15, 71), turninWaypoint = place("Redridge Mountains", 30, 44)}}}
state.activeGuideId, state.activeGuide = "test", {steps = {westfall, lochModan, redridge}}
state.db.completedQuests[38] = true

-- Loch Modan skipped with nothing in the log: the saved Redridge step stays.
state.currentStep = 3
assert(addon.Steps.findCurrentStep() == redridge, "a skipped earlier step without quests in the log stays skipped")

-- With Filthy Paws in the log, Loch Modan comes first.
log = {{"Filthy Paws", 307}}
state.currentStep = 3
assert(addon.Steps.findCurrentStep() == lochModan and state.currentStep == 2,
	"an earlier open step with a quest in the log should beat a saved step from another zone")

-- In Redridge itself the zone's step stays, even with Loch Modan's quest in the log.
GetRealZoneText = function() return "Redridge Mountains" end
state.currentStep = 3
assert(addon.Steps.findCurrentStep() == redridge, "the step of the zone the player is in stays")

print("PASS: a saved step from another zone does not hold the guide past an earlier step with quests in the log")
