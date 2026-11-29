-- The Green Hills of Stranglethorn: the chapters' pages drop from trolls all over the vale, and the arrow went to
-- two made-up page spots and back to Barnil Stonepot. A chapter is offered once all its pages are in the bags, and
-- The Green Hills itself has nothing to walk to while it is in the log.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {completedQuests = {[583] = true}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
addon:FinalizeGuides()
UnitLevel = function() return 35 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Stranglethorn Vale" end

local greenHills, chapterOne
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 338 then greenHills = task end
		if type(task) == "table" and task.questId == 339 then chapterOne = task end
	end
end
local bags = {}
GetItemCount = function(item) return bags[item] or 0 end
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "The Green Hills of Stranglethorn", 37, nil, 0, nil, nil, nil, nil, 338 end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return "Chapter I: 0/1", "item", false end

local step = {tasks = {greenHills, chapterOne}}
assert(#addon.Waypoints.collectActionableWaypoints(step) == 0, "no pages yet: nothing to walk to")
bags[2725], bags[2728], bags[2730] = 1, 1, 1
assert(addon.QuestState.isRandomDropPending(chapterOne), "three of the four pages: not yet")
bags[2732] = 1
assert(not addon.QuestState.isRandomDropPending(chapterOne), "all four pages: Chapter I is worth taking")
local entries = addon.Waypoints.collectActionableWaypoints(step)
assert(#entries == 1 and entries[1].waypoint.text == "Barnil Stonepot", "to Barnil with the pages")
-- Skipped by hand, an optional quest no longer takes the arrow to its giver.
GetNumQuestLogEntries = function() return 0 end
addon.QuestState.invalidateFrameCache()
assert(addon.QuestState.getQuestTaskState(greenHills) == "pickup", "not taken yet: to Barnil")
addon.state.db.skippedQuests[338] = true
assert(addon.QuestState.getQuestTaskState(greenHills) == "skipped", "skipped by hand")
for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints({tasks = {greenHills}})) do
	assert(not entry.waypoint.title or not entry.waypoint.title:find("Green Hills", 1, true), "no arrow once skipped")
end
print("PASS: Green Hills chapters wait for their pages, and the book itself has no arrow")
