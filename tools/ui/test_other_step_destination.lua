-- After Elmore's Task in Stormwind, on the way to Redridge at level 11, the arrow pointed 4900 yards back to Loch
-- Modan to hand in Stormpike's Delivery: that quest belongs to a Loch Modan step and was looked at because its
-- giver, Grimand Elmore, stands in Stormwind. Another step's quest only pulls the arrow to a destination in the
-- player's zone.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

UnitLevel = function() return 11 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Stormwind City" end
local log = {{"Stormpike's Delivery", 353, 1}}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(index) return log[index][1], 11, nil, 0, nil, nil, log[index][3], nil, log[index][2] end
GetNumQuestLeaderBoards = function() return 0 end
local alliance = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local function place(zone, text, x) return {continent = 2, mapZone = zone, text = text, x = x or 50, y = 50} end
local delivery = {questId = 353, text = "Stormpike's Delivery (353)", minLevel = 10,
	pickupWaypoint = place("Stormwind City", "Grimand Elmore"), turninWaypoint = place("Loch Modan", "Mountaineer Stormpike")}
local loch = {zone = "Loch Modan: Stormpike and the Stormwind deliveries", minLevel = 10, maxLevel = 18, races = alliance,
	questIds = {353}, tasks = {delivery}}
local stormwind = {questId = 999, text = "A Stormwind Errand (999)", minLevel = 10,
	pickupWaypoint = place("Stormwind City", "Someone", 40), turninWaypoint = place("Stormwind City", "Someone", 40)}
local redridge = {zone = "Redridge: Lakeshire and the west gate", minLevel = 11, maxLevel = 18, races = alliance,
	questIds = {244}, tasks = {{questId = 244, text = "Encroaching Gnolls (244)", minLevel = 10,
		pickupWaypoint = place("Redridge Mountains", "Guard Parker"), turninWaypoint = place("Redridge Mountains", "Deputy Feldon")}}}
state.activeGuide = {steps = {loch, redridge, {zone = "Stormwind errands", races = alliance, questIds = {999}, tasks = {stormwind}}}}
state.activeGuideId = "test"
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}}

local targets = {}
for _, candidate in ipairs(addon.Waypoints.collectActionableWaypoints(redridge)) do
	targets[candidate.waypoint.text] = true
end
assert(not targets["Mountaineer Stormpike"], "Stormpike's Delivery does not pull the arrow back to Loch Modan")
assert(targets["Guard Parker"], "the current step's quest keeps its arrow")
assert(targets["Someone"], "another step's quest with its destination in Stormwind still counts")
print("PASS: another step's quest only pulls the arrow within the player's zone")
