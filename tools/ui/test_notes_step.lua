-- Skipping Tundra MacGrann's Stolen Stash finished the Kharanos step and left the guide on "Stormwind /
-- Ironforge", a step of notes only (train your level 10 abilities): with no quests it never finished, so the
-- guide stood there from level 10 to 12 with Loch Modan open. A notes step now only holds the guide while no
-- later open step has a quest to do.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

local level = 10
UnitLevel = function() return level end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Dun Morogh" end
GetNumQuestLogEntries = function() return 0 end
local alliance = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local function place(zone, text) return {continent = 2, mapZone = zone, text = text, x = 50, y = 50} end
local kharanos = {zone = "Dun Morogh", minLevel = 5, maxLevel = 10, races = alliance, questIds = {312},
	tasks = {{questId = 312, text = "Tundra MacGrann's Stolen Stash (312)", minLevel = 5,
		pickupWaypoint = place("Dun Morogh", "Tundra MacGrann"), turninWaypoint = place("Dun Morogh", "Tundra MacGrann")}}}
local notes = {zone = "Stormwind / Ironforge", minLevel = 10, maxLevel = 12, races = alliance,
	tasks = {"Train your level 10 class abilities."}}
local loch = {zone = "Loch Modan: Thelsamar arrival", minLevel = 10, maxLevel = 16, races = alliance, questIds = {416},
	tasks = {{questId = 416, text = "Rat Catching (416)", minLevel = 10,
		pickupWaypoint = place("Loch Modan", "Mountaineer Kadrell"), turninWaypoint = place("Loch Modan", "Mountaineer Kadrell")}}}
state.activeGuide = {steps = {kharanos, notes, loch}}
state.activeGuideId = "test"
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {[312] = true}, guideRaces = {},
	guideSteps = {}, knownFlightPaths = {}}
state.currentStep = 1

assert(addon.Steps.findCurrentStep() == loch, "with Kharanos skipped at level 10 the guide goes on to Loch Modan")
state.currentStep = 2
assert(addon.Steps.findCurrentStep() == loch, "a saved notes step does not hold the guide either")

-- With nothing to do after it, the notes step is still shown.
state.db.completedQuests[416] = true
state.currentStep = 2
assert(addon.Steps.findCurrentStep() == notes, "the notes step shows when no later step has a quest to do")
-- In Dun Morogh at level 10 the Kharanos step still had a quest the player could not take (its prerequisite
-- undone): nothing to do there, yet the guide kept it as the zone's step instead of going on to Loch Modan.
state.db.completedQuests[416] = nil
state.db.skippedQuests[312] = nil
kharanos.tasks[1].prerequisiteQuestIds = {311}
state.currentStep = 1
assert(addon.Steps.findCurrentStep() == loch, "a zone step with nothing to do now does not hold the guide")
-- Level 9 with Dun Morogh done: Westfall and Loch Modan open at 10, so the guide waited on the notes. A step one
-- level away with quests for now opens early, the one whose quest givers are nearest: Loch Modan from Dun Morogh.
local westfall = {zone = "Westfall: Saldean's and Furlbrow's Farms", minLevel = 10, maxLevel = 16, races = alliance,
	questIds = {9}, tasks = {{questId = 9, text = "The Killing Fields (9)", minLevel = 8,
		pickupWaypoint = place("Westfall", "Farmer Furlbrow"), turninWaypoint = place("Westfall", "Farmer Furlbrow")}}}
kharanos.tasks[1].prerequisiteQuestIds = nil
state.db.completedQuests[312] = true
loch.tasks[1].minLevel = 8
state.activeGuide = {steps = {kharanos, notes, westfall, loch}}
level = 9
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.34, 0.51 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 7 end
WorldMapFrame = nil
addon.Waypoints.getWaypointDistance = function(_, _, _, _, waypoint)
	return waypoint.mapZone == "Loch Modan" and 900 or 4000
end
state.currentStep = 2
assert(addon.Steps.findCurrentStep() == loch, "at level 9 Loch Modan opens early, nearer than Westfall")
-- And the arrow points to its quests: it locked a step's pickups below the step's level.
local targets = addon.Waypoints.collectActionableWaypoints(loch)
assert(#targets == 1 and targets[1].status == "pickup", "the arrow can send a level 9 to Rat Catching")
-- In Loch Modan with nothing left to pick up there, Westfall's nearer-looking pickup must not win: a step with
-- quests in the player's zone goes first.
GetRealZoneText = function() return "Loch Modan" end
loch.tasks[2] = {questId = 418, text = "Thelsamar Blood Sausages (418)", minLevel = 11,
	pickupWaypoint = place("Loch Modan", "Vidra Hearthstove"), turninWaypoint = place("Loch Modan", "Vidra Hearthstove")}
loch.questIds = {416, 418}
addon.Waypoints.getWaypointDistance = function(_, _, _, _, waypoint)
	return waypoint.mapZone == "Loch Modan" and 300 or 5900
end
state.currentStep = 2
assert(addon.Steps.findCurrentStep() == loch, "in Loch Modan the Loch Modan step opens early, not Westfall")
GetRealZoneText = function() return "Dun Morogh" end
level = 8
state.currentStep = 2
assert(addon.Steps.findCurrentStep() == notes, "two levels away it does not open early")
print("PASS: steps with nothing to do now do not hold the guide while a later step has quests")
