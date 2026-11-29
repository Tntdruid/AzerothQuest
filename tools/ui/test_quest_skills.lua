-- Liquid Stone needs Alchemy, and the arrow sent a hunter without it to Lucien Tosselwrench. A quest needing a
-- profession or skill the player lacks is left out like another class's; in the log it stays.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local QuestState = addon.QuestState
assert(addon.QUEST_SKILLS[715][1] == "Alchemy", "Liquid Stone needs Alchemy")
assert(addon.QUEST_SKILLS[6032][1] == "Tailoring" and addon.QUEST_SKILLS[6032][2] == 290, "Sacred Cloth: Tailoring 290")
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
local lines = {{"Professions", true, true}, {"Mining", false, true, 150}}
GetNumSkillLines = function() return #lines end
local unpackLine = unpack or table.unpack
GetSkillLineInfo = function(index) return unpackLine(lines[index]) end
local logged = false
GetNumQuestLogEntries = function() return logged and 1 or 0 end
GetQuestLogTitle = function() return "Liquid Stone", 37, nil, 0, nil, nil, nil, nil, 715 end

local liquidStone, cloth, plain = {questId = 715}, {questId = 6032}, {questId = 1}
local available = QuestState.taskIsPlayerRaceAvailable
assert(not available(liquidStone), "no Alchemy: left out")
assert(available(plain), "a quest with no skill is not touched")
logged = true
assert(available(liquidStone), "already in the log: it stays")
logged = false
lines[#lines + 1] = {"Alchemy", false, true, 1}
assert(not available(liquidStone), "the skill list is read once until it changes")
QuestState.invalidateSkills()
assert(available(liquidStone), "with Alchemy it is back")
lines[#lines + 1] = {"Tailoring", false, true, 200}
QuestState.invalidateSkills()
assert(not available(cloth), "Tailoring 200 is below 290")
-- Shadoweaver (Searing Gorge) is for tailors from 230.
local shadoweaver = {questId = 3379}
assert(addon.QUEST_SKILLS[3379][1] == "Tailoring" and addon.QUEST_SKILLS[3379][2] == 230, "Shadoweaver: Tailoring 230")
assert(not available(shadoweaver), "Tailoring 200: Shadoweaver left out")
lines[#lines][4] = 230
QuestState.invalidateSkills()
assert(available(shadoweaver), "Tailoring 230: Shadoweaver is offered")
assert(not available({questId = 3385}), "The Undermarket, after it, needs Tailoring 250")
-- A collapsed header hides skills: nothing is hidden on a guess.
lines = {{"Professions", true, false}}
QuestState.invalidateSkills()
assert(available(liquidStone), "a collapsed skill list hides no quest")
print("PASS: quests needing a skill the player lacks are left out")
