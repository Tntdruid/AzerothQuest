-- With the Glowing Shadowhide Pendant in the bags, the arrow went back to the Shadowhide gnolls with "Pick up:
-- Theocritus' Retrieval" and the player did not know what to fetch there. The item is used, not walked to.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
UnitLevel = function() return 21 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Redridge Mountains" end
GetNumQuestLogEntries = function() return 0 end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.6, 0.5 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Redridge Mountains" end
local pendant = 0
GetItemCount = function(item) return (item == 1962 or item == "Glowing Shadowhide Pendant") and pendant or 0 end

local theocritus = {questId = 178, minLevel = 15, randomDrop = true, text = "Theocritus' Retrieval (178)",
	startItem = "Glowing Shadowhide Pendant", startItemId = 1962,
	pickupWaypoint = {continent = 2, mapZone = "Redridge Mountains", text = "Shadowhide gnolls", x = 78.86, y = 47.37},
	turninWaypoint = {continent = 2, mapZone = "Elwynn Forest", text = "Theocritus", x = 65.22, y = 69.71}}
local step = {tasks = {theocritus}}
assert(#addon.Waypoints.collectActionableWaypoints(step) == 0, "not looted yet: nothing to walk to")
pendant = 1
assert(#addon.Waypoints.collectActionableWaypoints(step) == 0, "looted: used from the bags, not walked to")
local useItem = addon.QuestItems.GetTrackerItemButton(theocritus, "pickup")
assert(useItem, "the tracker offers a button to use the pendant")
print("PASS: a quest started by an item in the bags is used, not walked to")
