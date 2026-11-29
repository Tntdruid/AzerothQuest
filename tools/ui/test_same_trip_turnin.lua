-- At Stonewatch in Redridge the Blackrock Champions were 300 yards north and Verner Osgood, ready for Howling in
-- the Hills, 300 yards south in Lakeshire. The turn-in counted half and won, though Blackrock Bounty is handed in to
-- Guard Howe in Lakeshire too: north first, then both hand-ins on one trip.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local Waypoints = addon.Waypoints

WorldMapFrame = nil
SetMapToCurrentZone = function() end
local px, py = 36.9, 28.6
GetPlayerMapPosition = function() return px / 100, py / 100 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Redridge Mountains" end
-- Map units to yards, about Redridge's scale.
Astrolabe = {ComputeDistance = function(_, _, _, x1, y1, _, _, x2, y2)
	local dx, dy = (x2 - x1) * 100 * 1.5, (y2 - y1) * 100
	return math.sqrt(dx * dx + dy * dy) * 14.4
end}
local function place(name, x, y) return {continent = 2, mapZone = "Redridge Mountains", text = name, x = x, y = y} end
local champions, howe = place("Blackrock Champion", 29.6, 11.2), place("Guard Howe", 31.54, 57.85)
local verner = place("Verner Osgood", 31.0, 47.3)
local bounty = {waypoint = champions, status = "active", currentStep = true, finishWaypoint = howe}
local howling = {waypoint = verner, status = "turnin"}
assert(Waypoints.pickNearestWaypoint({bounty, howling}) == champions,
	"the champions first: Verner is handed in on the way back to Guard Howe")
-- Passing by Verner, it is handed in at once.
px, py = 31.5, 45.5
assert(Waypoints.pickNearestWaypoint({bounty, howling}) == verner, "close by, the turn-in is done in passing")
-- Without a quest ending near it, the turn-in still comes first.
px, py = 36.9, 28.6
bounty.finishWaypoint = place("Somewhere else", 80, 80)
assert(Waypoints.pickNearestWaypoint({bounty, howling}) == verner, "a turn-in elsewhere keeps its head start")
-- Unless the hand-in leads away: in Darkshire, Gather Rot Blossoms (Tavernkeep Smitts) gives Juice Delivery for
-- Abercrombie in the west, where The Night Watch's skeletons are too. Smitts first, then one trip west.
px, py = 60, 60
local althea, skeletons = place("Commander Althea", 73.54, 46.82), place("Skeletal Fiends", 17.6, 47.2)
local nightWatch = {waypoint = skeletons, status = "active", currentStep = true, finishWaypoint = althea}
local smittsSpot = place("Tavernkeep Smitts", 73.8, 44.5)
local rotBlossoms = {waypoint = smittsSpot, status = "turnin",
	followUps = {{turninWaypoint = place("Abercrombie", 28.11, 31.46)}}}
assert(Waypoints.pickNearestWaypoint({nightWatch, rotBlossoms}) == smittsSpot,
	"Smitts first: Juice Delivery goes west, where the skeletons are")
rotBlossoms.followUps = nil
assert(Waypoints.pickNearestWaypoint({nightWatch, rotBlossoms}) == skeletons,
	"without a follow-up leading away, Smitts waits for the trip back to Althea")
-- The tracker shows the quest the arrow goes to first: in Darkshire it put Gather Rot Blossoms (Tavernkeep Smitts)
-- on top while the arrow went west to Jitters.
local smitts, jitters = place("Tavernkeep Smitts", 73.8, 44.5), place("Jitters", 18.4, 56.4)
local entries = {{waypoint = smitts, status = "turnin", task = {}}, {waypoint = jitters, status = "turnin", task = {}}}
local getAutoDestination = Waypoints.getAutoDestination
Waypoints.getAutoDestination = function() return {mapZone = "Redridge Mountains", x = 18.4, y = 56.4} end
addon.Tracker.putArrowTargetFirst(entries)
Waypoints.getAutoDestination = getAutoDestination
assert(entries[1].waypoint == jitters, "the arrow's target is the tracker's first quest")
-- Above the level lead too: in Wetlands at 25 (+2) the arrow went to War Banners (level 28) with nothing else left,
-- and the tracker hid it among the quests for later.
local banners = place("Dragonmaw War Banner", 43.0, 41.9)
entries = {{waypoint = smitts, status = "active", task = {}}, {waypoint = banners, status = "active", task = {}, tooHigh = 26}}
Waypoints.getAutoDestination = function() return {mapZone = "Redridge Mountains", x = 43.0, y = 41.9} end
addon.Tracker.putArrowTargetFirst(entries)
Waypoints.getAutoDestination = getAutoDestination
assert(entries[1].waypoint == banners and entries[1].arrowTarget, "the arrow's quest leads, though above the lead")
print("PASS: a turn-in near where an active quest ends is done on the same trip")
