-- Crystal in the Mountains (635) starts from Pendant of Myzrael, a 5% drop from hundreds of Arathi
-- creatures. The arrow sent the player to a spot to "pick up" the pendant. Random-drop quests now get
-- no arrow, no tracker row and do not hold up the step until the item is looted.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()

local crystal, ringReturn
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				if task.randomDrop then
					assert((task.startItem or task.dropItemIds) and task.pickupHint,
						(task.text or "?") .. ": a random drop needs its item and a hint")
				end
				if task.questId == 635 then
					crystal = task
				elseif task.questId == 2947 then
					ringReturn = task
				end
			end
		end
	end
end
assert(crystal and crystal.randomDrop, "Crystal in the Mountains should be a random drop")
assert(ringReturn and ringReturn.randomDropPrerequisites,
	"Return of the Ring should wait on the Grime-Encrusted Ring drop")

UnitLevel = function() return 35 end
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
addon.state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
GetNumQuestLogEntries = function() return 0 end
GetRealZoneText = function() return "Arathi Highlands" end
local bags = 0
GetItemCount = function() return bags end

local QuestState = addon.QuestState
local step = {questIds = {635}, tasks = {crystal}}
assert(#addon.Waypoints.collectActionableWaypoints(step) == 0, "no arrow to a pendant that has not dropped")
assert(not QuestState.isTaskRequired(crystal) and not QuestState.isTaskRequired(ringReturn),
	"steps do not wait for a random drop or the quests after it")
assert(addon.Steps.isCompleted(step), "the step does not wait for the pendant")

bags = 1
assert(QuestState.isTaskRequired(crystal), "once looted, the quest is part of the step")
-- Looted, the pendant is used from the bags: the tracker has a button for it, and the arrow does not go back to
-- where it dropped (Theocritus' Retrieval sent the player back to the Shadowhide gnolls).
assert(#addon.Waypoints.collectActionableWaypoints(step) == 0, "once looted, nothing to walk to")
assert(addon.QuestItems.GetTrackerItemButton(crystal, "pickup"), "once looted, a button to use it")

print("PASS: random-drop quests wait until their item is looted")
