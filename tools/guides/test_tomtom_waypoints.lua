local root = assert(arg[1], "addon root required")

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local currentWaypoint
local removedWaypoint

GetMapZones = function(continent)
	if continent == 1 then return "Ashenvale" end
end
TomTom = {
	AddZWaypoint = function(_, continent, zone, x, y, title)
		currentWaypoint = {continent = continent, zone = zone, x = x, y = y, text = title}
		return currentWaypoint
	end,
	RemoveWaypoint = function(_, waypoint)
		removedWaypoint = waypoint
	end,
}

local tocFile = assert(io.open(root .. "/AzerothQuest.toc", "rb"))
local toc = tocFile:read("*a")
tocFile:close()
assert(not toc:find("LibRover", 1, true) and not toc:find("LibTaxi", 1, true),
	"AzerothQuest should not load LibRover or LibTaxi")
assert(addon.LibRover == nil and addon.LibRoverHost == nil,
	"AzerothQuest should not initialize LibRover")

local waypoint = {
	continent = 1,
	mapZone = "Ashenvale",
	text = "Quest giver",
	x = 42,
	y = 30,
}
assert(addon:SetWaypoint(waypoint, true), "direct TomTom waypoint should be accepted")
assert(currentWaypoint.continent == 1 and currentWaypoint.zone == 1
	and currentWaypoint.x == 42 and currentWaypoint.y == 30,
	"TomTom should receive the selected quest destination directly")

waypoint.x = 44
assert(addon:SetWaypoint(waypoint, true), "updated TomTom waypoint should be accepted")
assert(removedWaypoint and removedWaypoint.x == 42 and currentWaypoint.x == 44,
	"replacing a waypoint should remove the old TomTom marker")

-- Quest waypoints say why to go there; the shared waypoint table stays unchanged.
local piznik = {continent = 1, mapZone = "Ashenvale", text = "Piznik", x = 50, y = 50}
local withPurpose = addon.Waypoints.withPurpose
local pickup = withPurpose(piznik, "pickup", {text = "Gerenzo's Orders (1090)"})
assert(pickup.title == "Piznik - Pick up: Gerenzo's Orders" and pickup.text == "Piznik" and pickup.x == 50,
	"a pickup waypoint should name the action and quest")
assert(withPurpose(piznik, "turnin", {text = "Gerenzo's Orders (1092)"}).title == "Piznik - Turn in: Gerenzo's Orders",
	"a turn-in waypoint should name the quest to turn in")
assert(piznik.title == nil, "the shared waypoint table must not be modified")
assert(addon:SetWaypoint(pickup, true) and currentWaypoint.text == "Piznik - Pick up: Gerenzo's Orders",
	"TomTom should show the waypoint's purpose")

local originalTomTom = TomTom
TomTom = nil
assert(not addon:SetWaypoint(waypoint, true), "waypoint requests should fail cleanly without TomTom")
TomTom = originalTomTom

print("PASS: direct TomTom waypoints work without LibRover")