-- Clicking A Refugee's Quandary in the tracker set the arrow on Felix's Bucket of Bolts. After looting the
-- bucket from another spawn the arrow stayed there: a clicked waypoint was only let go on arrival or when
-- the whole quest was done. It is now also let go when the objective it points to is done.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()

local quandary
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 3361 then quandary = task end
	end
end
local bucket
for _, destination in ipairs(quandary.objectiveWaypoints) do
	if destination.objectiveText == "Felix's Bucket of Bolts" then bucket = destination.waypoint end
end
assert(bucket, "A Refugee's Quandary points to Felix's Bucket of Bolts")

UnitLevel = function() return 5 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Warrior", "WARRIOR" end
addon.state.db = {autoWaypoint = true, guideId = "eastern_kingdoms", completedQuests = {[179] = true, [170] = true,
	[183] = true, [182] = true, [218] = true, [233] = true, [234] = true, [3364] = true, [3365] = true},
	completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {}}
addon.state.activeGuide = addon.guides.eastern_kingdoms
addon.state.activeGuideId = "eastern_kingdoms"
addon.Print = function() end
GetRealZoneText = function() return "Dun Morogh" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
-- Looted from a bucket 6 units east of the waypoint.
GetPlayerMapPosition = function() return (bucket.x + 6) / 100, bucket.y / 100 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Dun Morogh" end
local arrow
TomTom = {AddZWaypoint = function(_, _, _, x, y, title) arrow = {x = x, y = y, title = title} return arrow end,
	RemoveWaypoint = function() end, WaypointExists = function() return false end}
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "A Refugee's Quandary", 5, nil, 0, nil, nil, nil, nil, 3361 end
local objectives = {"Felix's Box: 0/1", "Felix's Chest: 0/1", "Felix's Bucket of Bolts: 0/1"}
GetNumQuestLeaderBoards = function() return #objectives end
GetQuestLogLeaderBoard = function(index) return objectives[index], "item", objectives[index]:find("1/1") ~= nil end

addon:SetWaypoint(bucket, nil, {3361})
addon:AutoWaypoint()
assert(arrow.x == bucket.x and arrow.y == bucket.y, "the clicked waypoint holds while the bucket is still needed")

objectives[3] = "Felix's Bucket of Bolts: 1/1"
addon:AutoWaypoint()
assert(not (arrow.x == bucket.x and arrow.y == bucket.y), "with the bucket looted the arrow moves on")

print("PASS: a clicked objective waypoint is let go once its objective is done")

-- Following the guide (no click): looting fires BAG_UPDATE, whose refresh reads the log before the objective
-- changes, then QUEST_LOG_UPDATE in the same frame. The frame cache kept the old objectives, so the arrow
-- stayed on the bucket until the player moved. A quest log update now reads the log again.
GetTime = function() return 100 end
objectives[3] = "Felix's Bucket of Bolts: 0/1"
local status, before = addon.QuestState.getQuestTaskState(quandary)
assert(status == "active" and before[3]:find("0/1"), "the bucket is still needed")
objectives[3] = "Felix's Bucket of Bolts: 1/1"
addon.QuestState.invalidateFrameCache()
local _, after = addon.QuestState.getQuestTaskState(quandary)
assert(after[3]:find("1/1"), "after a quest log update the same frame reads the looted bucket")
local core = assert(io.open(root .. "/Core.lua")):read("*a")
assert(core:find("function addon:OnQuestLogUpdate%(%)%s+addon%.QuestState%.invalidateFrameCache%(%)"),
	"QUEST_LOG_UPDATE starts a new read of the quest log")
-- The bags can update after the quest log (Felix's Chest stayed the target until /reload).
local bagUpdate = core:match("function addon:OnBagUpdate%(%)(.-)\nend")
-- The refresh is gathered with the other events of a burst (ScheduleRefresh) and includes the arrow.
assert(bagUpdate:find("invalidateFrameCache()", 1, true) and bagUpdate:find("ScheduleRefresh", 1, true)
	and bagUpdate:find("waypoint = true", 1, true), "a bag update reads the log again and picks the waypoint again")
print("PASS: a quest log update in the same frame reads the new objectives")
