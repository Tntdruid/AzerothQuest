-- After blowing up the Thandol Span (633) the turn-in, Rhag Garmason, is across the bridge (~800 yards)
-- while the Witherbark trolls for Worth Its Weight in Gold (691) are ~650 yards away. The arrow sent the
-- player to the trolls; a quest ready to hand in now wins unless it is more than twice as far.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local Waypoints = addon.Waypoints

WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.4879, 0.8805 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Arathi Highlands", "Wetlands" end
local distances = {["Rhag Garmason"] = 800, ["Witherbark Tusk"] = 650, ["Far Turn-in"] = 1400,
	["Delgren the Purifier"] = 2241, ["Stormscale Siren"] = 1534}
Astrolabe = {ComputeDistance = function(_, _, _, _, _, _, _, x)
	for name, place in pairs(distances) do
		if math.abs(place / 10000 - x) < 1e-9 then return distances[name] end
	end
end}
local function place(name, zone)
	return {continent = 2, mapZone = zone, text = name, x = distances[name] / 100, y = 50}
end
local rhag = place("Rhag Garmason", "Wetlands")
local trolls = place("Witherbark Tusk", "Arathi Highlands")
local far = place("Far Turn-in", "Wetlands")

assert(Waypoints.pickNearestWaypoint({{waypoint = trolls, status = "active", currentStep = true},
	{waypoint = rhag, status = "turnin", currentStep = true}}) == rhag,
	"the turn-in across the bridge comes before the trolls")
assert(Waypoints.pickNearestWaypoint({{waypoint = trolls, status = "active", currentStep = true},
	{waypoint = far, status = "turnin", currentStep = true}}) == trolls,
	"a turn-in more than twice as far waits for the nearby objective")

-- Half the distance, but at most 500 yards less: Delgren the Purifier in Ashenvale (2241 yards) took a level 16 out
-- of Darkshore past the Stormscale naga (1534) and the rest of the step there.
local naga = place("Stormscale Siren", "Arathi Highlands")
local delgren = place("Delgren the Purifier", "Wetlands")
assert(Waypoints.pickNearestWaypoint({{waypoint = delgren, status = "turnin", currentStep = true},
	{waypoint = naga, status = "active", currentStep = true}}) == naga,
	"a turn-in far away counts at most 500 yards less: the quests nearby first")

-- The installed !Astrolabe leaves no global and is found through DongleStub, like TomTom loads it.
-- Without it Rhag Garmason, in another zone, had no distance and the arrow went to the trolls.
local library = Astrolabe
Astrolabe = nil
-- DongleStub is a table whose __call returns the registered library.
DongleStub = setmetatable({}, {__call = function(_, major)
	assert(major == "Astrolabe-0.4", "Astrolabe is looked up by its DongleStub name")
	return library
end})
assert(Waypoints.pickNearestWaypoint({{waypoint = trolls, status = "active", currentStep = true},
	{waypoint = rhag, status = "turnin", currentStep = true}}) == rhag,
	"distances across zones come from the DongleStub Astrolabe")

print("PASS: a quest ready to hand in comes first unless it is twice as far, or 500 yards farther")
