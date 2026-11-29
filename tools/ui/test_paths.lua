-- /aq path: the way down to Faldir's Cove winds along Arathi's coast. A recorded path is followed point by point
-- when the arrow's target lies at its end, from either end, and only near the path.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local Paths = assert(addon.Paths, "Paths.lua is in the TOC")
addon.db = {global = {}}
addon.Print = function() end
addon.AutoWaypoint = function() end
local px, py = 0.40, 0.70
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return px, py end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Arathi Highlands" end
GetRealZoneText = function() return "Arathi Highlands" end

-- Record: start at 40, 70 and walk south-west to the cove at 32, 81.
Paths.start("Faldir's Cove")
assert(Paths.isRecording(), "recording")
for step = 1, 12 do
	px, py = (40 - step * 0.66) / 100, (70 + step * 0.92) / 100
	Paths.update(0.6)
end
Paths.stop()
local saved = addon.db.global.recordedPaths["Faldir's Cove"]
assert(saved and #saved >= 10, "the path is saved: " .. tostring(saved and #saved))

-- Following it: at the start, the arrow aims a few points ahead, not straight at the cove.
local cove = {continent = 2, mapZone = "Arathi Highlands", text = "Shakes O'Breen", x = 32.28, y = 81.38,
	title = "Shakes O'Breen - Turn in: Land Ho!"}
px, py = 0.40, 0.70
local along = assert(Paths.steer(cove), "the target at the path's end: along the path")
assert(along.x < 40 and along.x > 37 and along.title:find("Path to Faldir's Cove", 1, true), along.title)
-- Halfway, further along.
px, py = 0.36, 0.755
local later = Paths.steer(cove)
assert(later.x < along.x, "further along the path")
-- A target out in the cove beyond the path's end (Deep Sea Salvage's ships) is reached along it too.
px, py = 0.40, 0.70
assert(Paths.steer({continent = 2, mapZone = "Arathi Highlands", text = "Ships", x = 26, y = 86}),
	"beyond the path's end: along the path")
px, py = 0.31, 0.83
assert(not Paths.steer({continent = 2, mapZone = "Arathi Highlands", text = "Ships", x = 26, y = 86}),
	"down in the cove: straight at the ships")
-- At the cove the arrow points at the target itself.
px, py = 0.323, 0.813
assert(not Paths.steer(cove), "at the end: no path needed")
-- Away from the path but nearer its start than the cove: to the start.
px, py = 0.45, 0.62
local start = Paths.steer(cove)
assert(start and start.title:find("(start)", 1, true) and start.x == saved[1].x, "to the start of the path")
-- Far away, beyond the cove: no path.
px, py = 0.20, 0.95
assert(not Paths.steer(cove), "nearer the cove than the path's start: not used")
-- Names come in lower case from the slash command.
Paths.start("the hidden road")
for step = 1, 5 do
	px, py = (50 + step) / 100, 0.5
	Paths.update(0.6)
end
Paths.stop()
assert(addon.db.global.recordedPaths["The Hidden Road"] and not addon.db.global.recordedPaths["the hidden road"],
	"saved with capitals")
-- Deleting and recording again take the name in any case: "/aq path delete slag pit" found no "Slag Pit".
addon.db.global.recordedPaths["Slag Pit"] = {{}, {}, {}}
Paths.delete("slag pit")
assert(not addon.db.global.recordedPaths["Slag Pit"], "deleted whatever the case")
addon.db.global.recordedPaths["Path Shael'dryn"] = {{}, {}, {}}
Paths.delete("  path shael'dryn ")
assert(not addon.db.global.recordedPaths["Path Shael'dryn"], "deleted with an apostrophe and spaces")
local hiddenRoad = addon.db.global.recordedPaths["The Hidden Road"]
Paths.start("THE HIDDEN ROAD")
for step = 1, 5 do
	px, py = (50 + step) / 100, 0.5
	Paths.update(0.6)
end
Paths.stop()
assert(addon.db.global.recordedPaths["The Hidden Road"] ~= hiddenRoad and not addon.db.global.recordedPaths["THE HIDDEN ROAD"],
	"recorded again under the name it had, not beside it")
-- A target elsewhere does not use it.
px, py = 0.40, 0.70
assert(not Paths.steer({continent = 2, mapZone = "Arathi Highlands", text = "Refuge Pointe", x = 45, y = 46}),
	"another target: not this path")
-- Back up: the start is the target, walked from the cove.
px, py = 0.323, 0.81
local back = Paths.steer({continent = 2, mapZone = "Arathi Highlands", text = "Road", x = 40, y = 70})
assert(back and back.y < 81, "walked from either end")

-- Across zones: the shipped To Badlands path goes from the Badlands' west edge through the pass into Searing Gorge.
local pass = assert(addon.SHIPPED_PATHS and addon.SHIPPED_PATHS["To Badlands"], "To Badlands is shipped")
local zone = "Searing Gorge"
GetMapZones = function() return "Badlands", "Searing Gorge" end
GetCurrentMapZone = function() return zone == "Badlands" and 1 or 2 end
GetRealZoneText = function() return zone end
local kargath = {continent = 2, mapZone = "Badlands", text = "Kargath", x = 4, y = 45, title = "Kargath"}
-- On the path in Searing Gorge, a target anywhere in the Badlands: along it, back towards its Badlands end.
local onPath = pass[#pass - 3]
px, py = onPath.x / 100, onPath.y / 100
local through = assert(Paths.steer(kargath), "in Searing Gorge on the path: along it to the Badlands")
assert(through.title:find("^Path to Badlands %(") and through.x > onPath.x, through.title .. " " .. through.x)
-- Elsewhere in Searing Gorge: to where the path begins there.
px, py = 0.40, 0.30
local entry = assert(Paths.steer(kargath), "away from the path: to its start in Searing Gorge")
assert(entry.title:find("(start)", 1, true) and entry.mapZone == "Searing Gorge" and entry.x == pass[#pass].x, entry.title)
-- In the Badlands with the target there: the arrow goes straight at it.
zone = "Badlands"
px, py = 0.05, 0.60
assert(not Paths.steer(kargath), "in the target's zone: no path")
-- Back to Searing Gorge from the Badlands: along it the other way, named for Searing Gorge.
local gorge = {continent = 2, mapZone = "Searing Gorge", text = "Thorium Point", x = 38, y = 27}
px, py = pass[1].x / 100, pass[1].y / 100
local back = assert(Paths.steer(gorge), "from the Badlands to Searing Gorge along it")
assert(back.title:find("^Path to Searing Gorge %(") and back.mapZone == "Badlands", back.title)
-- Within Searing Gorge, a target by the path's end there (the Wooden Outhouse of Caught!): the one-zone rule, and the
-- arrow did not say "Path to To Badlands".
zone = "Searing Gorge"
local before = pass[#pass - 5]
px, py = before.x / 100, before.y / 100
local outhouse = {continent = 2, mapZone = "Searing Gorge", text = "Wooden Outhouse", title = "Wooden Outhouse",
	x = pass[#pass].x - 3, y = pass[#pass].y + 3}
local inside = assert(Paths.steer(outhouse), "a target by the end in Searing Gorge: along the path")
assert(inside.title:find("^Path %(") and not inside.title:find("To Badlands", 1, true), inside.title)
zone = "Badlands"
-- A target in a third zone: not this path.
assert(not Paths.steer({continent = 2, mapZone = "Loch Modan", text = "Thelsamar", x = 35, y = 47}), "Loch Modan")
print("PASS: recorded paths are followed to targets at their ends")
