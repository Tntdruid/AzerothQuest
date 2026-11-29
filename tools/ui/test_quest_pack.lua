-- The quest pack's quests (Guides/QuestPack.lua) exist only on servers that applied the pack's SQL. Each task names
-- a quest item of its pack; until the server answers an item query for it, the task is not offered. In the log it
-- always is.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 2, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
addon:FinalizeGuides()
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
local scales
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 900001 then scales = task end
	end
end
assert(scales and scales.packItem == 900001 and scales.optional, "Whelp Scales is in the Badlands step, optional")
local queried = {}
CreateFrame = function()
	return {SetOwner = function() end, Hide = function() end,
		SetHyperlink = function(_, link) queried[#queried + 1] = link end}
end
local known = false
GetItemInfo = function(item) return known and "Scalding Whelp Scale" or nil end
GetNumQuestLogEntries = function() return 0 end
local available = addon.QuestState.taskIsPlayerRaceAvailable
assert(not available(scales), "the server has not answered for the pack's item: not offered")
assert(queried[1] == "item:900001", "the item is asked for: " .. tostring(queried[1]))
available(scales)
assert(#queried == 1, "asked once")
known = true
assert(available(scales), "the server knows the item: the pack's quests are offered")
known = false
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "Whelp Scales", 45, nil, 0, nil, nil, nil, nil, 900001 end
addon.QuestState.invalidateFrameCache()
assert(available(scales), "in the log, the quest exists")
-- The pack's item quests get the tracker's target button too: Moonstalker Pelts had none (QuestTargets.lua).
local drops = addon.QUEST_ITEM_DROPS[900074] and addon.QUEST_ITEM_DROPS[900074]["Moonstalker Pelt"]
assert(drops and drops[1] == "Moonstalker", "Moonstalker Pelts targets the Moonstalkers")
-- The Western Plaguelands pack fills Chillwind Camp's gap at 50-52 (its own quests open at 52-53).
local chillwind
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 900081 then chillwind = step end
	end
end
assert(chillwind and chillwind.zone == "Western Plaguelands: Chillwind Camp", "Hearts of the Blight at Chillwind Camp")
-- Above its MaxLevel (QUEST_MAX_LEVELS) a quest is no longer offered: Witherbark Cruelty stops at 49.
local cruelty
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 900051 then cruelty = task end
	end
end
GetItemInfo = function() return "x" end
GetNumQuestLogEntries = function() return 0 end
addon.QuestState.invalidateFrameCache()
UnitLevel = function() return 49 end
assert(available(cruelty), "at 49 it is offered")
UnitLevel = function() return 51 end
assert(not available(cruelty), "at 51 it is not")
print("PASS: the quest pack's quests are offered only on servers that have the pack")
