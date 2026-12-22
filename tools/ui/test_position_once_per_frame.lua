-- The player's position is read once per frame: the tracker, the steps, the route and the arrows all ask during one
-- update, and every read moves the map to the player's zone (which other addons see as well).
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local Waypoints = AzerothQuest.Waypoints

local now, moves, mapOpen, px, py = 10, 0, false, 0.4, 0.5
GetTime = function() return now end
SetMapToCurrentZone = function() moves = moves + 1 end
GetPlayerMapPosition = function() return px, py end
GetCurrentMapContinent, GetCurrentMapZone = function() return 2 end, function() return 12 end
GetCurrentMapDungeonLevel = function() return 0 end
WorldMapFrame = {IsShown = function() return mapOpen end}

for _ = 1, 5 do
	local continent, zone, x, y = Waypoints.getPlayerZonePosition()
	assert(continent == 2 and zone == 12 and math.abs(x - 40) < 1e-9 and y == 50, "the position: " .. tostring(x))
end
assert(moves == 1, "five reads in one frame move the map once, not " .. moves)

now, px = now + 0.02, 0.41
local _, _, x = Waypoints.getPlayerZonePosition()
assert(moves == 2 and math.abs(x - 41) < 1e-9, "the next frame reads again")

mapOpen, now = true, now + 0.02
assert(Waypoints.getPlayerZonePosition() == nil and moves == 2, "an open world map is not moved")

mapOpen = false
px, py = 0, 0
Waypoints.forgetPlayerPosition()
assert(Waypoints.getPlayerZonePosition() == nil and moves == 3, "no position (0,0) reads as nil, after a forced read")
print("PASS: the player's position is read once per frame")
