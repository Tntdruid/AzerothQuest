-- A client with an added map (Northshire Valley as a map of its own, zone 35 of Eastern Kingdoms): Astrolabe has no
-- size for it, so positions on it landed in the continent's corner, Theocritus in Elwynn Forest was 28,000 yards from
-- Northshire, and the zone name (Northshire Valley) matched no guide zone. The player is placed on the real zone
-- under it, from the continent's map.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local Waypoints = addon.Waypoints
WorldMapFrame = nil
local zoomedOut = false
SetMapZoom = function() zoomedOut = true end
SetMapToCurrentZone = function() zoomedOut = false end
GetPlayerMapPosition = function()
	if zoomedOut then return 0.42, 0.78 end   -- on the continent's map
	return 0.3251, 0.5380                     -- on Northshire's own map
end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 2 end
GetMapZones = function() return "Elwynn Forest", "Northshire Valley" end
GetRealZoneText = function() return "Northshire Valley" end
Astrolabe = {
	ComputeDistance = function(_, _, zone1, x1, y1, _, zone2, x2, y2)
		if zone1 == 2 or zone2 == 2 then return 0 end   -- no size known for the added map
		return math.sqrt(((x1 - x2) * 3000) ^ 2 + ((y1 - y2) * 2000) ^ 2)
	end,
	-- Elwynn Forest covers the continent's map from (0.30, 0.70) to (0.50, 0.90).
	TranslateWorldMapPosition = function(_, _, _, x, y, _, zone)
		if zone ~= 1 then return nil end
		return (x - 0.30) / 0.20, (y - 0.70) / 0.20
	end,
}
local continent, zone, x, y = Waypoints.getPlayerZonePosition()
assert(continent == 2 and zone == 1, "placed on Elwynn Forest: zone " .. tostring(zone))
assert(math.abs(x - 60) < 0.01 and math.abs(y - 40) < 0.01, ("at %.1f, %.1f in Elwynn"):format(x, y))
assert(addon.Steps.getCurrentZoneName() == "Elwynn Forest", "the guide's zone name: " .. tostring(addon.Steps.getCurrentZoneName()))
-- On a map Astrolabe knows nothing changes.
GetCurrentMapZone = function() return 1 end
GetRealZoneText = function() return "Elwynn Forest" end
continent, zone, x = Waypoints.getPlayerZonePosition()
assert(zone == 1 and math.abs(x - 32.51) < 0.01, "a known map is used as it is")
-- A cave's floor map (The Grizzled Den in Dun Morogh, from the WDM patch): the position is on the cave's map.
GetCurrentMapDungeonLevel = function() return 1 end
continent, zone, x, y = Waypoints.getPlayerZonePosition()
assert(zone == 1 and math.abs(x - 60) < 0.01, "on a floor map: placed from the continent's map")
GetCurrentMapDungeonLevel = function() return 0 end
-- Astrolabe knowing the added map (the WDM patch's data, revision 108): still not a zone of the guide's places, so
-- the guide's zone under it. Brother Paxton's hand-in, in another step, got no arrow in "Northshire Valley".
addon.guides = {test = {steps = {{tasks = {{questId = 344, turninWaypoint = {continent = 2, mapZone = "Elwynn Forest",
	x = 49.6, y = 40.4, text = "Brother Paxton"}}}}}}}
local knownAstrolabe = Astrolabe.ComputeDistance
Astrolabe.ComputeDistance = function(self, c1, z1, x1, y1, c2, z2, x2, y2)
	if z1 == 2 and z2 == 2 then return math.sqrt(((x1 - x2) * 968) ^ 2 + ((y1 - y2) * 645) ^ 2) end
	return knownAstrolabe(self, c1, z1 == 2 and 1 or z1, x1, y1, c2, z2 == 2 and 1 or z2, x2, y2)
end
GetCurrentMapZone = function() return 2 end
GetRealZoneText = function() return "Northshire Valley" end
continent, zone, x, y = Waypoints.getPlayerZonePosition()
assert(zone == 1 and addon.Steps.getCurrentZoneName() == "Elwynn Forest",
	"a map the guide has no places in is placed on the guide's zone: " .. tostring(zone))
print("PASS: an added zone map (Northshire Valley) is placed on the real zone under it")
