-- Route help: Huraan in Southshore was 9400 yards away from a player in Duskwood with no hint how to get
-- there. With known flight paths at both ends the arrow points to the local flight master first and says
-- where to fly; otherwise the target's title names its zone.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
local Waypoints = addon.Waypoints

local function master(node)
	for _, entry in ipairs(addon.FLIGHT_MASTERS) do
		if entry.node == node then return entry end
	end
end
local darkshire = assert(master("Darkshire, Duskwood"), "FlightMasters.lua should list Darkshire")
local southshore = assert(master("Southshore, Hillsbrad"), "FlightMasters.lua should list Southshore")
assert(darkshire.mapZone == "Duskwood" and darkshire.master == "Felicia Maline" and darkshire.faction == "Alliance")
assert(southshore.mapZone == "Hillsbrad Foothills" and southshore.master == "Darla Harris")
assert(master("Tarren Mill, Hillsbrad").mapZone == "Hillsbrad Foothills", "node names settle overlapping zone maps")
for _, entry in ipairs(addon.FLIGHT_MASTERS) do
	assert(not entry.node:find("^Quest"), "scripted quest flights are not flight destinations: " .. entry.node)
end

local race = "Human"
UnitRace = function() return race, race end
GetRealZoneText = function() return "Duskwood" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.75, 0.45 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
state.db = {knownFlightPaths = {["Darkshire, Duskwood"] = true, Southshore = true}}

local huraan = {continent = 2, mapZone = "Hillsbrad Foothills", text = "Huraan", x = 51.0, y = 58.0,
	title = "Huraan - Pick up: Missing Crystals"}
local plan = assert(Waypoints.planTravel(huraan), "known flight paths at both ends should plan a flight")
assert(plan.mapZone == "Duskwood" and plan.x == darkshire.x and plan.y == darkshire.y,
	"the arrow should point to the local flight master first")
assert(plan.title == "Felicia Maline - Fly to Southshore: Huraan - Pick up: Missing Crystals",
	"the title should say where to fly and why: " .. plan.title)

-- Without a known landing path the arrow points at the target and names its zone.
state.db.knownFlightPaths = {["Darkshire, Duskwood"] = true}
assert(not Waypoints.planTravel(huraan), "no flight without a known path at the destination")
assert(Waypoints.withZoneHint(huraan).title == "Huraan - Pick up: Missing Crystals (Hillsbrad Foothills)",
	"a target in another zone names that zone")
assert(huraan.title == "Huraan - Pick up: Missing Crystals", "the guide's own waypoint table is not changed")

-- Horde characters do not use Alliance flight paths, and nothing changes inside the target zone.
state.db.knownFlightPaths = {["Darkshire, Duskwood"] = true, Southshore = true}
race = "Orc"
assert(not Waypoints.planTravel(huraan), "Alliance flight paths are not offered to the Horde")
race = "Human"
GetRealZoneText = function() return "Hillsbrad Foothills" end
assert(not Waypoints.planTravel(huraan) and Waypoints.withZoneHint(huraan) == huraan,
	"inside the target zone the arrow points straight at the target")

-- With distances across zones (Astrolabe): walk when that is shorter. Rhag Garmason is 400 yards across
-- the Thandol Span; flying meant 1000 yards to Cedrik Prose in Refuge Pointe and a landing in Menethil.
local refuge = assert(master("Refuge Pointe, Arathi"), "FlightMasters.lua should list Refuge Pointe")
local menethil = assert(master("Menethil Harbor, Wetlands"), "FlightMasters.lua should list Menethil Harbor")
local rhag = {continent = 2, mapZone = "Wetlands", text = "Rhag Garmason", x = 49.92, y = 18.22}
GetMapZones = function() return "Arathi Highlands", "Wetlands", "Duskwood", "Hillsbrad Foothills" end
local yards = {}
Astrolabe = {ComputeDistance = function(_, _, _, x1, y1, _, _, x2, y2)
	return yards[("%.4f,%.4f>%.4f,%.4f"):format(x1, y1, x2, y2)] or 5000
end}
local function setYards(fromX, fromY, to, value)
	yards[("%.4f,%.4f>%.4f,%.4f"):format(fromX / 100, fromY / 100, to.x / 100, to.y / 100)] = value
end
GetRealZoneText = function() return "Arathi Highlands" end
GetPlayerMapPosition = function() return 0.455, 0.885 end
state.db.knownFlightPaths = {["Refuge Pointe, Arathi"] = true, ["Menethil Harbor, Wetlands"] = true}
setYards(45.5, 88.5, rhag, 400)
setYards(45.5, 88.5, refuge, 1000)
setYards(menethil.x, menethil.y, rhag, 1500)
assert(not Waypoints.planTravel(rhag), "a turn-in across the bridge is walked to, not flown to")
-- Far away the flight still wins: 9400 yards to Huraan against short walks at both ends.
GetRealZoneText = function() return "Duskwood" end
GetPlayerMapPosition = function() return 0.75, 0.45 end
state.db.knownFlightPaths = {["Darkshire, Duskwood"] = true, Southshore = true}
setYards(75, 45, huraan, 9400)
setYards(75, 45, darkshire, 300)
setYards(southshore.x, southshore.y, huraan, 200)
assert(Waypoints.planTravel(huraan), "a long trip still goes by air")
-- A city's flight master is on the city's map: Gryth Thurden was on Dun Morogh's, so Prospector Stormpike
-- in Ironforge (Report to Ironforge, 1763 yards from Loch Modan's Valley of Kings) was walked to.
local ironforge = assert(master("Ironforge, Dun Morogh"), "FlightMasters.lua should list Ironforge")
local thelsamar = assert(master("Thelsamar, Loch Modan"), "FlightMasters.lua should list Thelsamar")
assert(ironforge.mapZone == "Ironforge" and master("Stormwind, Elwynn").mapZone == "Stormwind City"
	and master("Orgrimmar, Durotar").mapZone == "Orgrimmar", "city flight masters are on the city's map")
local stormpike = {continent = 2, mapZone = "Ironforge", text = "Prospector Stormpike", x = 74.64, y = 11.74}
GetMapZones = function() return "Dun Morogh", "Ironforge", "Loch Modan" end
GetRealZoneText = function() return "Loch Modan" end
GetPlayerMapPosition = function() return 0.2341, 0.7036 end
state.db.knownFlightPaths = {["Thelsamar, Loch Modan"] = true, ["Ironforge, Dun Morogh"] = true}
setYards(23.41, 70.36, stormpike, 1763)
setYards(23.41, 70.36, thelsamar, 460)
setYards(ironforge.x, ironforge.y, stormpike, 240)
local flight = assert(Waypoints.planTravel(stormpike), "Ironforge is reached by flying from Thelsamar")
assert(flight.mapZone == "Loch Modan" and flight.text == "Thorgrum Borrelson", "the arrow goes to Thelsamar's flight master")
-- At the flight master the flight still wins: Stormpike is weighed by the trip (the flight's time as yards
-- run, then the walk from the landing), not by the straight line that made the crocolisks closer.
local crocolisks = {continent = 2, mapZone = "Loch Modan", text = "Loch Crocolisks", x = 55.8, y = 37.0}
GetPlayerMapPosition = function() return thelsamar.x / 100, thelsamar.y / 100 end
setYards(thelsamar.x, thelsamar.y, stormpike, 1300)
setYards(thelsamar.x, thelsamar.y, thelsamar, 5)
setYards(thelsamar.x, thelsamar.y, crocolisks, 656)
local trip = Waypoints.getTravelDistance(2, 3, thelsamar.x, thelsamar.y, stormpike)
assert(trip < 1300 and trip > 245, "the trip counts the flight's time: " .. tostring(trip))
assert(Waypoints.getTravelDistance(2, 3, thelsamar.x, thelsamar.y, crocolisks) == 656, "a target in this zone is a straight line")
local picked = Waypoints.pickNearestWaypoint({
	{status = "turnin", currentStep = true, waypoint = stormpike},
	{status = "active", currentStep = true, waypoint = crocolisks},
})
assert(picked == stormpike, "the arrow keeps the flight to Ironforge at the flight master")
-- No known flight path in the target's zone: land at the known one nearest to it. From Booty Bay the arrow pointed
-- 8,440 yards on foot to Lotwil Veriatus in the Badlands, which has no Alliance flight path; Thelsamar is close.
local bootyBay = assert(master("Booty Bay, Stranglethorn"), "FlightMasters.lua should list Booty Bay")
local lakeshire = assert(master("Lakeshire, Redridge"), "FlightMasters.lua should list Lakeshire")
for _, entry in ipairs(addon.FLIGHT_MASTERS) do
	if entry.node == "Booty Bay, Stranglethorn" and entry.faction == "Alliance" then bootyBay = entry end
end
local lotwil = {continent = 2, mapZone = "Badlands", text = "Lotwil Veriatus", x = 25.95, y = 44.86,
	title = "Lotwil Veriatus - Pick up: Study of the Elements: Rock"}
GetMapZones = function() return "Stranglethorn Vale", "Badlands", "Loch Modan", "Redridge Mountains" end
GetRealZoneText = function() return "Stranglethorn Vale" end
GetPlayerMapPosition = function() return 0.275, 0.77 end
state.db.knownFlightPaths = {["Booty Bay, Stranglethorn"] = true, ["Thelsamar, Loch Modan"] = true,
	["Lakeshire, Redridge"] = true}
setYards(27.5, 77, lotwil, 8440)
setYards(27.5, 77, bootyBay, 60)
setYards(thelsamar.x, thelsamar.y, lotwil, 1500)
setYards(lakeshire.x, lakeshire.y, lotwil, 2600)
local toBadlands = assert(Waypoints.planTravel(lotwil), "fly toward the Badlands from Booty Bay")
assert(toBadlands.mapZone == "Stranglethorn Vale" and toBadlands.title:find("Fly to Thelsamar", 1, true),
	"to Booty Bay's flight master, flying to Thelsamar: " .. tostring(toBadlands.title))
-- On the taxi map the flight path to fly to is marked: Thelsamar among Booty Bay's destinations.
local nodes = {"Booty Bay, Stranglethorn", "Lakeshire, Redridge", "Thelsamar, Loch Modan"}
NumTaxiNodes = function() return #nodes end
TaxiNodeName = function(index) return nodes[index] end
TaxiNodeGetType = function(index) return index == 1 and "CURRENT" or "REACHABLE" end
local stub
stub = function()
	return setmetatable({}, {__index = function(_, method)
		return function() if method == "GetFrameLevel" then return 0 end return stub() end
	end})
end
TaxiFrame = stub()
for index = 1, #nodes do _G["TaxiButton" .. index] = stub() end
CreateFrame = function() return stub() end
assert(Waypoints.markPlannedFlight() == 3, "Thelsamar is marked on the taxi map")
-- A landing outside the target's zone counts only when it is at least twice as near the target as the player: from
-- Astranaar the arrow flew a level 59 to Ratchet for Duke Hydraxis' island in Azshara, which has no known flight path.
local astranaar, ratchet
for _, entry in ipairs(addon.FLIGHT_MASTERS) do
	if entry.node == "Astranaar, Ashenvale" then astranaar = entry end
	if entry.node == "Ratchet, The Barrens" and entry.faction ~= "Horde" then ratchet = entry end
end
assert(astranaar and ratchet, "FlightMasters.lua lists Astranaar and Ratchet")
local hydraxis = {continent = 1, mapZone = "Azshara", text = "Duke Hydraxis", x = 79.3, y = 73.7}
GetMapZones = function() return "Ashenvale", "Azshara", "The Barrens" end
GetCurrentMapContinent = function() return 1 end
GetRealZoneText = function() return "Ashenvale" end
GetPlayerMapPosition = function() return 0.39, 0.439 end
state.db.knownFlightPaths = {["Astranaar, Ashenvale"] = true, ["Ratchet, The Barrens"] = true}
setYards(39, 43.9, hydraxis, 7179)
setYards(39, 43.9, astranaar, 400)
setYards(ratchet.x, ratchet.y, hydraxis, 5000)
assert(not Waypoints.planTravel(hydraxis), "Ratchet is not much nearer the island than Astranaar: no flight there")
-- Twice as near still flies: Thelsamar for Lotwil Veriatus above.
GetCurrentMapContinent = function() return 2 end
Astrolabe = nil

print("PASS: route help flies via known flight paths and names the target's zone")
