-- At 25 in Lakeshire with the Ashenvale step current, the arrow pointed 30,400 yards to Ashenvale, while Rethban Ore
-- was ready for Brother Paxton in Elwynn Forest and The Absent Minded Prospector for Menethil Harbor, where the boat to
-- Kalimdor leaves. When all the step has left lies across the sea, quests ready to hand in on this continent come first.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
for line in io.lines(root .. "/AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(root .. "/" .. f))() end
end
state.db = {questLevelLead = 3}
addon:FinalizeGuides()
local guide = addon.guides.kalimdor
UnitRace = function() return "NightElf", "NightElf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 25 end
GetRealZoneText = function() return "Redridge Mountains" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.3057, 0.4803 end
local continent = 2
GetCurrentMapContinent = function() return continent end
GetCurrentMapZone = function() return 1 end
GetMapZones = function(c) if c == 2 then return "Redridge Mountains" end return "Ashenvale" end
-- The quest log of the report.
local log = {{"Raene's Cleansing", 1026, 27}, {"Fallen Sky Lake", 1035, 30},
	{"The Absent Minded Prospector", 942, 20, true}, {"The Tower of Althalaxx", 1140, 28},
	{"Gerenzo Wrenchwhistle", 1096, 27}, {"Reclaiming the Charred Vale", 1059, 27}, {"Wounded Ancients", 1084, 28},
	{"Rethban Ore", 347, 24, true}}
GetNumQuestLogEntries = function() return #log, #log end
GetQuestLogTitle = function(i) local e = log[i] if not e then return nil end return e[1], e[3], nil, 0, nil, nil, e[4] and 1 or nil, nil, e[2] end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return "Something: 0/1", "monster", nil end
-- Everything up to 25 not in the log is done, as in Redridge by then.
local inLog, done = {}, {}
for _, e in ipairs(log) do inLog[e[2]] = true end
for _, s in ipairs(guide.steps) do
	for _, t in ipairs(s.tasks or {}) do
		if type(t) == "table" and t.questId and (t.minLevel or 0) <= 25 and not inLog[t.questId] then done[t.questId] = true end
	end
end
state.db = {questLevelLead = 3, completedQuests = done, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
state.activeGuideId, state.activeGuide = "kalimdor", guide
local step
for _, s in ipairs(guide.steps) do
	if s.zone == "Ashenvale: Raene's Cleansing" then step = s break end
end
assert(step, "the Ashenvale step of the report")

local function destinations()
	local zones = {}
	for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints(step)) do
		zones[#zones + 1] = ("%s:%s:%s"):format(entry.status, entry.waypoint.mapZone, tostring(entry.waypoint.continent))
	end
	return zones
end
local found = destinations()
local text = table.concat(found, ", ")
assert(#found > 0, "something to do")
for _, zone in ipairs(found) do
	assert(zone:find("^turnin:") and zone:find(":2$"), "only hand-ins on this continent first: " .. text)
end
assert(text:find("Elwynn Forest", 1, true), "Rethban Ore for Brother Paxton: " .. text)
assert(text:find("Wetlands", 1, true), "The Absent Minded Prospector in Menethil: " .. text)

-- The route between them: Brother Paxton, a flight to Stormwind away, before The Absent Minded Prospector in
-- Menethil, two flights and a long walk away. Its Darkshore hand-in priority sent the arrow to Ironforge first.
local zones = {"Dun Morogh", "Elwynn Forest", "Ironforge", "Redridge Mountains", "Stormwind City", "Wetlands"}
-- Astrolabe's sizes and offsets of the zones, in yards.
local size = {{4925.0, 3283.3, 16369.9, 15053.5}, {3470.8, 2314.6, 16636.6, 19116.0}, {790.6, 527.6, 18885.6, 15745.6},
	{2170.8, 1447.9, 19742.8, 19751.4}, {1737.5, 1158.3, 16449.1, 19172.3}, {4135.4, 2756.3, 18561.6, 13324.3}}
GetMapZones = function(c) if c == 2 then return (table.unpack or unpack)(zones) end return "Ashenvale" end
GetCurrentMapZone = function() return 4 end
local function world(z, x, y) local d = size[z] return d[3] + d[1] * x, d[4] + d[2] * y end
Astrolabe = {ComputeDistance = function(_, c1, z1, x1, y1, c2, z2, x2, y2)
	if c1 ~= c2 or not size[z1] or not size[z2] then return nil end
	local ax, ay = world(z1, x1, y1)
	local bx, by = world(z2, x2, y2)
	return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end}
state.db.knownFlightPaths = {["Lakeshire, Redridge"] = true, ["Stormwind, Elwynn"] = true, ["Ironforge, Dun Morogh"] = true}
addon.Route.reset()
local stops = addon.Route.plan(addon.Waypoints.collectActionableWaypoints(step))
assert(stops and stops[1], "a route")
assert(stops[1].waypoint.mapZone == "Elwynn Forest", "Brother Paxton first, on the way: " .. stops[1].waypoint.mapZone)
GetMapZones = function(c) if c == 2 then return "Redridge Mountains" end return "Ashenvale" end
GetCurrentMapZone = function() return 1 end

-- In Kalimdor the step's own quests, as before.
continent = 1
GetMapZones = function(c) if c == 1 then return "Ashenvale" end return "Redridge Mountains" end
GetRealZoneText = function() return "Ashenvale" end
local there = table.concat(destinations(), ", ")
assert(there:find("Ashenvale", 1, true), "in Kalimdor the Ashenvale step: " .. there)
print("PASS: quests ready to hand in on this continent come before a step that lies across the sea")
