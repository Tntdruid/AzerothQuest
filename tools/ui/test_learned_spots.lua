-- Waypoints that learn: where an objective counted up is kept account wide, and from three spots in the
-- guide waypoint's zone the arrow goes where most were found. Other zones and the first scan after login
-- are not counted, and /aq learn turns it off.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
local LearnedSpots = addon.LearnedSpots
local getTaskWaypoint = addon.Waypoints.getTaskWaypoint

local x, y, zoneName = 0.30, 0.40, "Westfall"
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return x, y end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return zoneName == "Westfall" and 1 or 2 end
GetMapZones = function() return "Westfall", "Duskwood" end
GetRealZoneText = function() return zoneName end
local eyes = 0
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "Westfall Stew", 13, nil, 0, nil, nil, nil, nil, 38 end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return ("Murloc Eye: %d/3"):format(eyes), "item", eyes >= 3 end

addon.db = {global = {}}
-- Without the spots shipped with the addon (QuestSpotsData.lua) first; they are tested at the end.
local shippedSpots = addon.SHIPPED_SPOTS
addon.SHIPPED_SPOTS = {}
state.db = {learnedWaypoints = true}
LearnedSpots.reset()

local guide = {continent = 2, mapZone = "Westfall", text = "Murlocs", x = 47.38, y = 9.94}
local task = {questId = 38, text = "Westfall Stew (38)",
	objectiveWaypoints = {{objectiveText = "Murloc Eye", waypoint = guide}}}
local function arrow()
	return getTaskWaypoint(task, "active", {("Murloc Eye: %d/3"):format(eyes)})
end

LearnedSpots.recordProgress() -- the first scan only sets the counts
eyes = 1
LearnedSpots.recordProgress()
x, y = 0.31, 0.41
eyes = 2
LearnedSpots.recordProgress()
assert(arrow() == guide, "two spots are not enough to leave the guide's waypoint")

-- A kill in another zone is kept for that zone and does not count here.
zoneName = "Duskwood"
eyes = 3
LearnedSpots.recordProgress()
eyes = 2
LearnedSpots.recordProgress()
assert(arrow() == guide, "a spot in another zone does not count for Westfall")

zoneName, x, y = "Westfall", 0.32, 0.40
eyes = 3
LearnedSpots.recordProgress()
local learned = arrow()
-- The objective is done at 3/3; the arrow asks about the unfinished one the player would still be after.
eyes = 2
learned = arrow()
assert(learned ~= guide and learned.learned and learned.mapZone == "Westfall"
	and math.abs(learned.x - 31) < 0.5 and math.abs(learned.y - 40.33) < 0.5,
	"from three spots in Westfall the arrow goes where they were found: " .. tostring(learned.x) .. ", " .. tostring(learned.y))
assert(learned.text == "Murloc Eye (where you found them)", "and says so")
assert(arrow() == learned, "the same waypoint while no spot is added")

-- Spots shipped with the addon count for a character that found none: another account's Murloc Eyes.
addon.db = {global = {}}
addon.SHIPPED_SPOTS = {[38] = {["Murloc Eye"] = {{2, "Westfall", 60, 20}, {2, "Westfall", 61, 21}, {2, "Westfall", 60, 22}}}}
LearnedSpots.reset()
local shipped = arrow()
assert(shipped ~= guide and math.abs(shipped.x - 60.33) < 0.5 and shipped.text == "Murloc Eye (where players found them)",
	"shipped spots lead the arrow: " .. tostring(shipped.text))
addon.SHIPPED_SPOTS = shippedSpots

state.db.learnedWaypoints = false
assert(arrow() == guide, "/aq learn turns it off")

print("PASS: waypoints learn where objectives were found")
