-- The planned route (Route.lua): at a quest hub the arrow took the nearest target one at a time, handing one quest in
-- and walking back out for the next. The route picks up everything at the hub first, does the objectives that lie
-- together in one round, and hands them in together; it stays put while the quests stay the same.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
local Route = assert(addon.Route, "Route.lua is in the TOC")
state.db = {knownFlightPaths = {}}
local px, py = 0.5, 0.5
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return px, py end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Westfall" end
GetRealZoneText = function() return "Westfall" end
-- Map units * 10 as yards.
Astrolabe = {ComputeDistance = function(_, c1, _, x1, y1, c2, _, x2, y2)
	if c1 ~= c2 then return nil end
	return math.sqrt(((x1 - x2) * 1000) ^ 2 + ((y1 - y2) * 1000) ^ 2)
end}
local function at(text, x, y) return {continent = 2, mapZone = "Westfall", text = text, x = x, y = y} end
local hub = at("Hub", 50, 50)
local function quest(id, objective)
	return {questId = id, text = "Quest " .. id, pickupWaypoint = hub, turninWaypoint = hub,
		objectiveWaypoint = objective}
end
local a, b, c = quest(1, at("Camp A", 70, 50)), quest(2, at("Camp B", 72, 52)), quest(3, at("Mine", 70, 60))
local function entry(task, status)
	local waypoint = status == "pickup" and task.pickupWaypoint or status == "active" and task.objectiveWaypoint
		or task.turninWaypoint
	return {task = task, questId = task.questId, status = status, waypoint = waypoint, currentStep = true}
end
Route.reset()
local stops = assert(Route.plan({entry(c, "active"), entry(a, "pickup"), entry(b, "pickup")}), "a route")
local kinds = {}
for index, stop in ipairs(stops) do kinds[index] = stop.kind .. stop.entry.questId end
local text = table.concat(kinds, " ")
-- At the hub: both pickups before leaving it.
assert(stops[1].kind == "pickup" and stops[2].kind == "pickup", "both quests taken at the hub first: " .. text)
-- Camp A and Camp B lie together: done one after the other.
local position = {}
for index, stop in ipairs(stops) do position[stop.kind .. stop.entry.questId] = index end
assert(math.abs(position.active1 - position.active2) == 1, "the two camps in one round: " .. text)
-- Each quest in its own order, and no walk back to the hub between the camps and the mine east of it.
for id = 1, 2 do
	assert(position["pickup" .. id] < position["active" .. id] and position["active" .. id] < position["turnin" .. id], text)
end
local hubVisits, lastWasHub = 0, false
for _, stop in ipairs(stops) do
	local isHub = stop.waypoint == hub
	if isHub and not lastWasHub then hubVisits = hubVisits + 1 end
	lastWasHub = isHub
end
assert(hubVisits <= 2, "the hub at the start and once more at the end: " .. text)
-- The arrow's first stop stays while the player walks a little and the quests stay the same.
local first = Route.pick({entry(c, "active"), entry(a, "pickup"), entry(b, "pickup")})
px, py = 0.505, 0.5
assert(Route.pick({entry(c, "active"), entry(a, "pickup"), entry(b, "pickup")}) == first, "the route stays")
-- The tracker's numbers.
local order = Route.lastQuestOrder()
assert(order[1] and order[2] and order[3], "every quest has its place on the route")
-- Travel between stops (phase 2): a known flight path is used where it saves walking, and another continent is
-- reached by boat, not left out as unreachable.
UnitRace = function() return "Human", "Human" end
local savedMasters, savedCrossings = addon.FLIGHT_MASTERS, addon.CROSSINGS
addon.FLIGHT_MASTERS = {
	{continent = 2, mapZone = "Westfall", node = "West", master = "A", x = 10, y = 10, faction = "Alliance"},
	{continent = 2, mapZone = "Westfall", node = "East", master = "B", x = 90, y = 90, faction = "Alliance"},
}
state.db.knownFlightPaths = {West = true, East = true}
local from, to = at("Start", 12, 10), at("End", 90, 88)
local walk = math.sqrt(780 ^ 2 + 780 ^ 2)
local flown = Route.travelCost(from, to)
assert(flown < walk / 2, ("the flight is shorter than the walk: %.0f against %.0f"):format(flown, walk))
state.db.knownFlightPaths = {}
assert(math.abs(Route.travelCost(at("Start2", 12, 10), at("End2", 90, 88)) - walk) < 1, "without known flight paths: the walk")
addon.CROSSINGS = {{kind = "Boat", faction = "Neutral", name = "Test Ferry", ends = {
	{continent = 2, mapZone = "Westfall", x = 50, y = 90}, {continent = 1, mapZone = "Westfall", x = 50, y = 10}}}}
local abroad = {continent = 1, mapZone = "Westfall", text = "Abroad", x = 50, y = 20}
local sailed = Route.travelCost(at("Dock walk", 50, 80), abroad)
assert(sailed < 100000 and sailed > 1000, "another continent by the ferry: " .. sailed)
addon.FLIGHT_MASTERS, addon.CROSSINGS = savedMasters, savedCrossings
-- The maps (phase 3): the next stops as numbered markers on the world map shown, with dots between them.
Route.reset()
Route.plan({entry(c, "active"), entry(a, "pickup"), entry(b, "pickup")})
local function stub()
	return setmetatable({}, {__index = function(self, method)
		if method == "GetWidth" or method == "GetHeight" then return function() return 1000 end end
		if method == "GetFrameLevel" then return function() return 1 end end
		if method == "CreateTexture" or method == "CreateFontString" then return function() return stub() end end
		return function() end
	end})
end
CreateFrame = function() return stub() end
WorldMapButton = stub()
local used, dotted = addon.RouteMap.updateWorldMap()
assert(used >= 3, "numbered markers for the next stops on Westfall's map: " .. tostring(used))
assert(dotted > 0, "dots between them")
GetCurrentMapZone = function() return 2 end
assert(addon.RouteMap.updateWorldMap() == 0, "no markers on another zone's map")
GetCurrentMapZone = function() return 1 end
print("PASS: the route takes everything at the hub, in one round, by air or boat between zones, shown on the map")
