-- The Hidden Key (Bookie Herod's Strongbox) and Special Forces (Kurzen Commandos) are in one cave of
-- Kurzen's Compound, 170-240 yards apart, but the tracker only grouped quests with the very same
-- target. Targets within 250 yards now count as the same spot.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local Waypoints = AzerothQuest.Waypoints

GetMapZones = function() return "Stranglethorn Vale" end
local strongbox = {continent = 2, mapZone = "Stranglethorn Vale", text = "Bookie Herod's Strongbox", x = 49.62, y = 7.56}
local commando = {continent = 2, mapZone = "Stranglethorn Vale", text = "Kurzen Commando", x = 45.93, y = 7.9}
local camp = {continent = 2, mapZone = "Stranglethorn Vale", text = "Lieutenant Doren", x = 38.04, y = 3.01}
-- Stranglethorn's map is 6381 x 4254 yards.
Astrolabe = {ComputeDistance = function(_, _, _, x1, y1, _, _, x2, y2)
	return math.sqrt(((x1 - x2) * 6381) ^ 2 + ((y1 - y2) * 4254) ^ 2)
end}
assert(Waypoints.areWaypointsClose(strongbox, commando, 250), "the strongbox and the commandos are in one cave")
assert(not Waypoints.areWaypointsClose(strongbox, camp, 250), "the Rebel Camp is not the same spot")
Astrolabe = nil
assert(not Waypoints.areWaypointsClose(strongbox, commando, 250), "without map sizes nothing is close")

print("PASS: targets within 250 yards count as the same spot")
