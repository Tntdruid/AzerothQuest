-- The taxi map's tooltip says how long a flight takes: the estimate from FlightTimes.lua, a route's hops added up,
-- and the time measured once the player has flown it.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local Waypoints = addon.Waypoints
addon.db = {global = {}}

-- Taxi map at Thelsamar: Ironforge direct, Menethil Harbor through Ironforge.
local nodes = {
	{name = "Thelsamar, Loch Modan", type = "CURRENT", x = 0.5, y = 0.5},
	{name = "Ironforge, Dun Morogh", type = "REACHABLE", x = 0.4, y = 0.5},
	{name = "Menethil Harbor, Wetlands", type = "REACHABLE", x = 0.4, y = 0.3},
}
NumTaxiNodes = function() return #nodes end
TaxiNodeName = function(index) return nodes[index].name end
TaxiNodeGetType = function(index) return nodes[index].type end
TaxiNodePosition = function(index) return nodes[index].x, nodes[index].y end
local hops = {[2] = {{1, 2}}, [3] = {{1, 2}, {2, 3}}}
GetNumRoutes = function(slot) return #hops[slot] end
TaxiGetSrcX = function(slot, route) return nodes[hops[slot][route][1]].x end
TaxiGetSrcY = function(slot, route) return nodes[hops[slot][route][1]].y end
TaxiGetDestX = function(slot, route) return nodes[hops[slot][route][2]].x end
TaxiGetDestY = function(slot, route) return nodes[hops[slot][route][2]].y end

local direct = addon.FLIGHT_TIMES["Thelsamar, Loch Modan"]["Ironforge, Dun Morogh"]
local onward = addon.FLIGHT_TIMES["Ironforge, Dun Morogh"]["Menethil Harbor, Wetlands"]
assert(direct and onward, "FlightTimes.lua knows the flights")
local seconds, measured = Waypoints.getFlightTime(2)
assert(seconds == direct and not measured, "a direct flight is its estimate")
assert(Waypoints.getFlightTime(3) == direct + onward, "a route adds up its hops")

-- The tooltip line, through the taxi map's own hook.
local hooks = {}
hooksecurefunc = function(name, handler) hooks[name] = handler end
TaxiNodeOnButtonEnter = function() end
TakeTaxiNode = function() end
local lines = {}
GameTooltip = {AddLine = function(_, text) lines[#lines + 1] = text end, Show = function() end}
Waypoints.installFlightHooks()
hooks.TaxiNodeOnButtonEnter({GetID = function() return 2 end})
assert(lines[1] == ("Flight time: %s (estimate)"):format(Waypoints.formatFlightTime(direct)), tostring(lines[1]))

-- With FlightMap installed its own line is enough.
FLIGHTMAP_FLIGHTS = {}
lines = {}
hooks.TaxiNodeOnButtonEnter({GetID = function() return 2 end})
assert(#lines == 0, "no second flight time next to FlightMap's")
FLIGHTMAP_FLIGHTS = nil

-- Flying it: the measured time replaces the estimate for that route.
local now = 1000
GetTime = function() return now end
UnitOnTaxi = function() return false end
hooks.TakeTaxiNode(2)
Waypoints.markFlightDeparted()
now = now + 95
Waypoints.finishFlight()
seconds, measured = Waypoints.getFlightTime(2)
assert(seconds == 95 and measured, "the flown time is kept: " .. tostring(seconds))
-- The timer bar counts the flight down while flying, and can be switched off.
local function newFrame()
	local frame = {shown = false, scripts = {}}
	return setmetatable(frame, {__index = function(_, method)
		return function(self, ...)
			local value = ...
			if method == "Show" then self.shown = true
			elseif method == "Hide" then self.shown = false
			elseif method == "SetScript" then self.scripts[value] = select(2, ...)
			elseif method == "SetText" then self.value = value
			elseif method == "SetValue" then self.progress = value
			elseif method == "CreateFontString" or method == "CreateTexture" then return newFrame()
			end
		end
	end})
end
CreateFrame = function() return newFrame() end
UIParent = newFrame()
addon.state.db = {}
hooks.TakeTaxiNode(2)
Waypoints.markFlightDeparted()
local bar = AzerothQuestFlightTimer or addon.Waypoints.getFlightBarForTest and addon.Waypoints.getFlightBarForTest()
assert(bar and bar.shown, "the timer bar shows during the flight")
now = now + 30
bar.scripts.OnUpdate(bar)
assert(bar.text.value == "Ironforge  1:05" and math.abs(bar.progress - 30 / 95) < 0.001,
	"it shows where to and the time left: " .. tostring(bar.text.value))
now = now + 65
Waypoints.finishFlight()
assert(not bar.shown, "it hides on landing")
addon.state.db.flightTimerBar = false
hooks.TakeTaxiNode(2)
Waypoints.markFlightDeparted()
assert(not bar.shown, "switched off in the options it stays hidden")
Waypoints.finishFlight()
addon.state.db.flightTimerBar = nil

-- A click that never took off is not timed.
hooks.TakeTaxiNode(3)
now = now + 400
Waypoints.finishFlight()
assert(not addon.db.global.flightTimes["Thelsamar, Loch Modan > Menethil Harbor, Wetlands"], "no flight, no time")
print("PASS: the taxi map shows flight times, estimated and measured")
