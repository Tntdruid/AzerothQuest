-- The route on the world map went in straight dotted lines from stop to stop, over the mountains around Redridge.
-- With mod-coordinates' PATHMAP each leg follows the walking path the server gives, and a line leads from the player
-- to the first stop; without it the legs stay straight.
local root = arg[1] or "."
LibStub = function(library)
	if library == "AceAddon-3.0" then return {NewAddon = function() return {} end} end
	return {}
end
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.state.db = {instanceArrow = true}
local InstanceArrow, RouteMap = addon.InstanceArrow, addon.RouteMap
local sent = {}
SendAddonMessage = function(_, message) sent[#sent + 1] = message end
UnitName = function() return "Tester" end
IsInInstance = function() return false, "none" end
local now = 100
GetTime = function() return now end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Westfall" end
Astrolabe = {}
local function receive(message) InstanceArrow.onAddonMessage("AQCOORD", message, "WHISPER", "Tester") end

-- Frames that remember where the dots are put.
local placed = {}
local function stub()
	local frame = {}
	return setmetatable(frame, {__index = function(_, method)
		if method == "GetWidth" or method == "GetHeight" then return function() return 1000 end end
		if method == "GetFrameLevel" then return function() return 1 end end
		if method == "IsShown" then return function() return true end end
		if method == "CreateTexture" or method == "CreateFontString" then return function() return stub() end end
		if method == "SetPoint" then return function(_, point, relative, relativePoint, x, y)
			if point == "CENTER" and relative == WorldMapButton and relativePoint == "TOPLEFT" then placed[frame] = {x, y} end
		end end
		return function() end
	end})
end
CreateFrame = function() return stub() end
WorldMapButton = stub()
WorldMapFrame = stub()

local function at(x, y) return {continent = 2, mapZone = "Westfall", x = x, y = y} end
local stops = {{kind = "pickup", waypoint = at(20, 50)}, {kind = "active", waypoint = at(80, 50)}}
addon.Route.getLastStops = function() return stops end

-- Dots more than 100 pixels off the straight line y = 50 (pixel y -500).
local function dotsOffTheLine()
	local count = 0
	for _, position in pairs(placed) do
		if position[2] and math.abs(position[2] + 500) > 100 then count = count + 1 end
	end
	return count
end

-- Without PATHMAP on the server: straight, and nothing asked.
InstanceArrow.onZoneChanged("PLAYER_ENTERING_WORLD")
receive("HELLO 2 POS,WHERE,BOSSES,PATH,FIND")
sent = {}
local _, straightDots = RouteMap.updateWorldMap()
assert(straightDots > 0, "a straight line between the stops")
assert(#sent == 0, "no path asked for without PATHMAP: " .. tostring(sent[1]))
assert(dotsOffTheLine() == 0, "the straight line stays on y = 50")

-- With PATHMAP: the player's leg and the leg between the stops are asked for.
receive("HELLO 2 POS,WHERE,BOSSES,PATH,FIND,PATHMAP")
RouteMap.updateWorldMap()
assert(sent[1] == "PATHMAP 1;-;-;-;Westfall;20.00;50.00", "the player's leg: " .. tostring(sent[1]))
assert(sent[2] == "PATHMAP 2;Westfall;20.00;50.00;Westfall;80.00;50.00", "the leg between the stops: " .. tostring(sent[2]))
-- Not again at once.
RouteMap.updateWorldMap()
assert(#sent == 2, "asked once")

-- The road between the stops goes round the mountain to the south.
receive("MAPPT 2 0 20.00 50.00 Westfall")
receive("MAPPT 2 1 50.00 80.00 Westfall")
receive("MAPPT 2 2 80.00 50.00 Westfall")
receive("MAPEND 2 3 ok")
local path = RouteMap.getLegPath(stops[1].waypoint, stops[2].waypoint)
assert(path and #path.points == 3 and path.result == "ok", "the leg's road is kept")
placed = {}
RouteMap.updateWorldMap()
assert(dotsOffTheLine() > 10, "the dots follow the road south: " .. dotsOffTheLine())

-- The player's leg: drawn from the player, partial (the server had only part of the world loaded): the rest straight.
receive("MAPPT 1 0 10.00 10.00 Westfall")
receive("MAPPT 1 1 15.00 30.00 Westfall")
receive("MAPEND 1 2 partial")
assert(RouteMap.getLegPath(nil, stops[1].waypoint).result == "partial", "the player's leg is kept")
placed = {}
local _, roadDots = RouteMap.updateWorldMap()
local nearPlayer = false
for _, position in pairs(placed) do
	if position[1] and position[1] < 150 and position[2] > -250 then nearPlayer = true end
end
assert(nearPlayer, "dots from the player at 10,10 toward the first stop")
assert(roadDots > straightDots, "more dots along the roads than the straight line")

-- An answer to nothing asked is ignored; "none" leaves the leg straight.
receive("MAPEND 99 0 none")
now = now + 10
stops[3] = {kind = "turnin", waypoint = at(80, 20)}
sent = {}
RouteMap.updateWorldMap()
assert(sent[1] == "PATHMAP 3;Westfall;80.00;50.00;Westfall;80.00;20.00", "the new leg is asked for: " .. tostring(sent[1]))
receive("MAPEND 3 0 none")
assert(#RouteMap.getLegPath(stops[2].waypoint, stops[3].waypoint).points == 0, "no road: straight")
print("PASS: the route on the world map follows the server's roads between its stops and from the player")
