local root = assert(arg[1], "addon root required")

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
assert(loadfile(root .. "/Guides/EasternKingdoms.lua"))()
for _, guideFile in ipairs({
	"LochModan.lua",
	"HillsbradArathi.lua",
	"BadlandsSwampOfSorrows.lua",
	"HinterlandsSearingGorge.lua",
	"RedridgeMountains.lua",
	"Westfall.lua",
}) do
	assert(loadfile(root .. "/Guides/" .. guideFile))()
end
addon.guides.kalimdor = {steps = {}}
for _, guideFile in ipairs({"StartingZones.lua", "Darkshore.lua", "Ashenvale.lua"}) do
	assert(loadfile(root .. "/Guides/" .. guideFile))()
end

local updateFrame = addon.GuideFrame.update
local getStepTasks = addon.Steps.getStepTasks
local getVisibleRouteWaypoints = addon.Steps.getVisibleRouteWaypoints
local isFlightPathKnown = addon.Steps.isFlightPathKnown
local knownFlightPaths = {}
state.db = {knownFlightPaths = knownFlightPaths}
UnitRace = function() return "Dwarf", "Dwarf" end

local thelsamarStep
local flightPathCount = 0
local flightPathIds = {}
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, flightPath in ipairs(step.flightPaths or {}) do
			flightPathCount = flightPathCount + 1
			flightPathIds[flightPath.id] = true
			local matchingWaypoint
			for _, waypoint in ipairs(step.waypoints or {}) do
				if type(waypoint) == "table" and waypoint.flightPathId == flightPath.id then
					matchingWaypoint = waypoint
					break
				end
			end
			assert(matchingWaypoint, "missing waypoint for " .. flightPath.id)
			local _, notes = getStepTasks(step)
			local reminderVisible = false
			for _, note in ipairs(notes) do
				if note == flightPath.text then reminderVisible = true end
			end
			assert(reminderVisible, "missing reminder for " .. flightPath.id)

			knownFlightPaths[flightPath.id] = true
			local _, knownNotes = getStepTasks(step)
			for _, note in ipairs(knownNotes) do
				assert(note ~= flightPath.text, "known flight path reminder remains: " .. flightPath.id)
			end
			for _, waypoint in ipairs(getVisibleRouteWaypoints(step)) do
				assert(waypoint.flightPathId ~= flightPath.id,
					"known flight path waypoint remains: " .. flightPath.id)
			end
			knownFlightPaths[flightPath.id] = nil
			if flightPath.id == "Thelsamar" then
				thelsamarStep = step
			end
		end
	end
end
assert(flightPathCount == 17, "expected all seventeen registered guide flight paths")
for _, flightPathId in ipairs({"Thelsamar", "Lakeshire", "Stormwind", "Refuge Pointe", "Aerie Peak",
	"Kargath", "Auberdine", "Astranaar", "Zoram'gar Outpost", "Splintertree Post", "Southshore",
	"Tarren Mill", "Hammerfall", "Stonard", "Revantusk Village", "Thorium Point"}) do
	assert(flightPathIds[flightPathId], "missing registered flight path " .. flightPathId)
end

WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.3394, 0.5095 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function(continent)
	if continent == 2 then return "Loch Modan" end
end

addon.RefreshGuide = function() end
addon.AutoWaypoint = function() end
addon:OnTaxiMapOpened()
assert(knownFlightPaths.Thelsamar, "opening the flight map at the flight master must save the path")

knownFlightPaths.Thelsamar = nil
WorldMapFrame = {IsShown = function() return true end}
local taxiNodes = {
	{ name = "Auberdine", nodeType = "CURRENT" },
	{ name = "Astranaar", nodeType = "REACHABLE" },
	{ name = "Zoram'gar Outpost", nodeType = "NONE" },
}
NumTaxiNodes = function() return #taxiNodes end
TaxiNodeName = function(index) return taxiNodes[index].name end
TaxiNodeGetType = function(index) return taxiNodes[index].nodeType end
GetPlayerMapPosition = function() return 0, 0 end
addon:OnTaxiMapOpened()
	assert(knownFlightPaths.Auberdine,
	"opening the taxi map should save its current node even when player map coordinates are unavailable")
assert(knownFlightPaths.Astranaar, "opening the taxi map should save all reachable flight paths")
assert(not knownFlightPaths["Zoram'gar Outpost"], "unreachable flight paths should not be marked known")

WorldMapFrame = nil
NumTaxiNodes = nil
TaxiNodeName = nil
TaxiNodeGetType = nil
GetPlayerMapPosition = function() return 0.3394, 0.5095 end
knownFlightPaths.Thelsamar = nil
ERR_NEWTAXIPATH = "NEW_TAXI_PATH"
addon:OnFlightPathMessage("UI_INFO_MESSAGE", 0, ERR_NEWTAXIPATH)
assert(knownFlightPaths.Thelsamar, "the new-flight-path message must save the path")

knownFlightPaths.Thelsamar = nil
local updateFlightPathTracking = addon.Waypoints.updateFlightPathTracking
updateFlightPathTracking(1)
assert(knownFlightPaths.Thelsamar, "walking near a registered flight master must save the path")

print("PASS: flight paths are saved and known-route reminders and waypoints are hidden")