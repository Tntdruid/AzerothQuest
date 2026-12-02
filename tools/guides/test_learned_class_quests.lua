-- A level 24 hunter made by playerbots, with a pet and Tame Beast, was told "Class quest: Taming the Beast from
-- Dazalar (Teldrassil)". A class quest whose chain teaches spells the character knows (QUEST_LEARNED_SPELLS) counts
-- as done; a hunter without them still gets the reminder.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 3, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
addon:FinalizeGuides()
addon.state.activeGuideId, addon.state.activeGuide = "kalimdor", addon.guides.kalimdor
UnitRace = function() return "NightElf", "NightElf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 24 end
GetRealZoneText = function() return "Ashenvale" end
GetNumQuestLogEntries = function() return 0, 0 end
GetQuestLogTitle = function() return nil end

assert(addon.QUEST_LEARNED_SPELLS[6063][1] == 1515, "Taming the Beast teaches Tame Beast")
assert(addon.QUEST_LEARNED_SPELLS[6101], "the whole chain, from its first part")
assert(not addon.QUEST_LEARNED_SPELLS[2500], "a quest done for its XP is not left out for a known recipe")

local known = {}
IsSpellKnown = function(spellId) return known[spellId] or false end
local function classReminders()
	local found = {}
	for _, step in ipairs(addon.guides.kalimdor.steps) do
		for _, reminder in ipairs(addon.Steps.getStepReminders(step)) do
			if reminder.kind == "classQuest" then found[#found + 1] = reminder.text end
		end
		if #found > 0 then break end
	end
	return table.concat(found, "\n")
end
local text = classReminders()
assert(text:find("Taming the Beast", 1, true), "without Tame Beast the hunter is reminded:\n" .. text)
known = {[1515] = true, [883] = true, [2641] = true}
assert(addon.QuestState.isQuestSatisfied(6063) and addon.QuestState.isQuestSatisfied(6101),
	"with Tame Beast, Call Pet and Dismiss Pet the chain is done")
text = classReminders()
assert(not text:find("Taming the Beast", 1, true), "no reminder for a hunter with a pet:\n" .. text)
known = {[1515] = true}
assert(not addon.QuestState.isQuestSatisfied(6063), "all the spells it teaches must be known")
print("PASS: class quests teaching spells the character knows are left out")
