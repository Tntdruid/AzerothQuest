-- Suntara Stones is level 48, but its escort meets level 44 Dark Irons at most: at lead 2 it opens at 42 (done after
-- Caught!, level 45), not 46. Its letter to Ironforge holds no fight and keeps the server's level.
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
local found = {}
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" then found[task.questId] = task end
	end
end
assert(addon.QUEST_LEVELS[3367] == 48, "the server's level")
assert(found[3367].minLevel == 42, "Suntara Stones opens at 44 - 2: " .. found[3367].minLevel)
assert(found[4449].minLevel <= 43 and found[3367].minLevel <= found[4449].minLevel, "no later than Caught!")
assert(found[3368].minLevel == 40 and found[3368].leadMinLevel == 46, "the letter keeps the server's level")
-- Rescue OOX-09/HL! is level 48, but its escort meets level 46 mobs: at lead 2 it opens at 44, not 46.
assert(found[836].minLevel == 44, "Rescue OOX-09/HL! opens at 46 - 2: " .. found[836].minLevel)
-- Set Them Ablaze! is level 52, but the Sentry Braziers stand among level 48 Dark Irons: at lead 2 it opens at 46.
assert(found[3463].minLevel == 46, "Set Them Ablaze! opens at 48 - 2: " .. found[3463].minLevel)
-- Gor'tesh the Brute Lord is level 53, but Gor'tesh stands among level 55-57 Blackrock orcs (QUEST_FIGHT_LEVELS):
-- at lead 2 it opens at 55, not 51.
assert(addon.QUEST_FIGHT_LEVELS[3824] and addon.QUEST_FIGHT_LEVELS[3824] > addon.QUEST_LEVELS[3824], "the camp counts")
assert(found[3824].minLevel == addon.QUEST_FIGHT_LEVELS[3824] - 2, "Gor'tesh opens by the camp: " .. found[3824].minLevel)
-- Little Pamela is a walk to Darrowshire (a delivery to the server data, from 50), but through level 55 mobs:
-- its fightLevel makes it a fight, at lead 2 from 53.
assert(addon.QUEST_DELIVERIES[5142] and found[5142].minLevel == 53, "Little Pamela by its fight: " .. found[5142].minLevel)
-- Augustus' Receipt Book is level 55, but Terrordale's mobs are 54-60: at lead 2 it opens at 55, not 53.
assert(found[6164].minLevel == 55, "Augustus by Terrordale: " .. found[6164].minLevel)
-- A Plague Upon Thee's termites are among level 55-58 Scourge and Monstrous Plaguebats: at lead 2 from 55.
assert(found[5903].minLevel == 55, "the termites by their camp: " .. found[5903].minLevel)
-- Margol's Horn in the bags at 43: The Horn of the Beast (level 48, held to 46 by the lead) can be taken, as the fight
-- for it (Margol the Rager) is done. Without the horn it waits.
UnitLevel = function() return 43 end
UnitRace = function() return "Dwarf", "Dwarf" end
GetNumQuestLogEntries = function() return 0 end
GetQuestLogTitle = function() return nil end
local horn = 0
GetItemCount = function(item) return (item == 10000 or item == "Margol's Horn") and horn or 0 end
assert(found[3181].minLevel == 46, "held back by the lead: " .. found[3181].minLevel)
assert(addon.QuestState.getQuestTaskState(found[3181]) == "locked", "no horn: it waits")
horn = 1
assert(addon.QuestState.getQuestTaskState(found[3181]) == "pickup", "the horn in the bags: take it now")
assert(found[3182].minLevel == 40, "Proof of Deed, the horn to Ironforge, is not held back")
-- The Key to Freedom starts from a key the Dark Irons drop now and then: not walked to until it is in the bags.
assert(found[4451].randomDrop, "The Key to Freedom is a random drop")
assert(addon.QuestState.isRandomDropPending(found[4451]), "no key: nothing to walk to")
print("PASS: fightLevel sets the level lead by what the quest fights")
