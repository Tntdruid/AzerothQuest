-- Boats between continents: from Ironforge the arrow pointed 25,000 yards across the sea at Liv Rizzlefix in
-- Ratchet. A target on another continent is reached by the crossing (Crossings.lua, from the server's transports)
-- with the shortest walks to its dock and from its other dock, for the player's faction.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
local Waypoints = addon.Waypoints

local function crossing(name)
	for _, entry in ipairs(addon.CROSSINGS or {}) do
		if entry.name == name then return entry end
	end
end
local maidens = assert(crossing("The Maiden's Fancy"), "Booty Bay - Ratchet")
local mehley = assert(crossing("The Lady Mehley"), "Menethil Harbor - Theramore")
assert(crossing("The Bravery"), "Stormwind - Auberdine")
assert(maidens.faction == "Neutral" and mehley.faction == "Alliance")
for _, entry in ipairs(addon.CROSSINGS) do
	assert(entry.ends[1].continent ~= entry.ends[2].continent, entry.name .. " crosses between continents")
end

-- A small world: each zone has an offset on its continent, distances in map units * 100 yards.
local zones = {[1] = {"The Barrens", "Dustwallow Marsh", "Darkshore", "Un'Goro Crater", "Durotar", "Orgrimmar"},
	[2] = {"Ironforge", "Wetlands", "Stranglethorn Vale", "Stormwind City", "Tirisfal Glades"}}
local offsets = {["The Barrens"] = {60, 40}, ["Dustwallow Marsh"] = {75, 95}, ["Darkshore"] = {40, 10},
	["Un'Goro Crater"] = {50, 90}, ["Durotar"] = {70, 30}, ["Orgrimmar"] = {70, 25},
	["Ironforge"] = {50, 40}, ["Wetlands"] = {45, 30}, ["Stranglethorn Vale"] = {40, 90},
	["Stormwind City"] = {35, 60}, ["Tirisfal Glades"] = {40, 5}}
GetMapZones = function(continent) return unpack(zones[continent] or {}) end
local function place(continent, zone, x, y)
	local offset = offsets[zones[continent][zone]]
	return offset[1] * 10 + x / 10, offset[2] * 10 + y / 10
end
Astrolabe = {ComputeDistance = function(_, c1, z1, x1, y1, c2, z2, x2, y2)
	if c1 ~= c2 then return nil end
	local ax, ay = place(c1, z1, x1 * 100, y1 * 100)
	local bx, by = place(c2, z2, x2 * 100, y2 * 100)
	return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) * 100
end}
unpack = unpack or table.unpack
local race = "Dwarf"
UnitRace = function() return race, race end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
local here = {continent = 2, zone = 1, zoneName = "Ironforge", x = 0.5, y = 0.5}
GetPlayerMapPosition = function() return here.x, here.y end
GetCurrentMapContinent = function() return here.continent end
GetCurrentMapZone = function() return here.zone end
GetRealZoneText = function() return here.zoneName end
state.db = {knownFlightPaths = {}}

local liv = {continent = 1, mapZone = "The Barrens", text = "Liv Rizzlefix", x = 62.4, y = 37.6,
	title = "Liv Rizzlefix - Pick up: Volcanic Activity"}
local plan = assert(Waypoints.planCrossing(liv), "from Ironforge to Ratchet: a crossing")
assert(plan.continent == 2, "the dock is on this continent")
assert(plan.title == "Boat to The Barrens: Liv Rizzlefix (Stranglethorn Vale)" and plan.crossing == "The Maiden's Fancy",
	"short: the boat's zone and the target's name: " .. plan.title)
-- Theramore's boat for a target in Dustwallow Marsh.
local theramore = {continent = 1, mapZone = "Dustwallow Marsh", text = "Lady Jaina Proudmoore", x = 66, y = 49,
	title = "Jaina"}
plan = assert(Waypoints.planCrossing(theramore), "to Theramore")
assert(plan.crossing == "The Lady Mehley", plan.crossing)
-- Horde characters do not take Alliance boats; their zeppelins instead.
race = "Orc"
plan = assert(Waypoints.planCrossing(theramore), "a Horde crossing")
assert(plan.crossing ~= "The Lady Mehley", plan.crossing)
race = "Dwarf"
-- With the flight path to the dock's zone known, the arrow goes to the flight master first.
state.db.knownFlightPaths = {["Ironforge"] = true, ["Booty Bay"] = true, ["Menethil Harbor"] = true}
plan = assert(Waypoints.planCrossing(liv), "by air to the dock")
assert(plan.title:find("Fly to", 1, true) and plan.title:find("Boat to The Barrens: Liv Rizzlefix", 1, true), plan.title)
-- On the target's continent: no crossing.
here.continent, here.zone, here.zoneName = 1, 4, "Un'Goro Crater"
state.db.knownFlightPaths = {}
assert(not Waypoints.planCrossing(liv), "same continent: no boat")
print("PASS: a target on another continent is reached by boat or zeppelin")
