-- The kill button targets the first unfinished kill objective. For Down the Coast (Torn Fin Tidehunter
-- 10/10, Torn Fin Oracle 9/10) its first-word fallback "/target Torn" picked a finished Tidehunter.
-- The fallback is now only used when no other kill objective of the quest shares that word.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitLevel = function() return 30 end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
local leaderboards = {}
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "Quest", 30, nil, 0, nil, nil, nil, nil, 536 end
GetNumQuestLeaderBoards = function() return #leaderboards end
GetQuestLogLeaderBoard = function(index) return leaderboards[index][1], "monster", leaderboards[index][2] end

local task = {questId = 536, text = "Down the Coast (536)"}
leaderboards = {{"Torn Fin Tidehunter slain: 10/10", 1}, {"Torn Fin Oracle slain: 9/10", nil}}
local status, _, target, byPrefix = addon.QuestState.getQuestTaskState(task)
assert(status == "active" and target == "Torn Fin Oracle", "the unfinished objective is the target")
assert(not byPrefix, "the first word is shared with the finished Tidehunter objective")
local macro = addon.Tracker.buildMarkTargetMacro(target, byPrefix)
assert(macro:find("/targetexact Torn Fin Oracle", 1, true) and not macro:find("[noexists] Torn\n", 1, true)
	and not macro:find("[noexists] Torn$"), "the macro must not fall back to /target Torn:\n" .. macro)

-- A lone kill objective may still fall back to its first word, and plural names to their singular.
leaderboards = {{"Defias Bandits slain: 2/8", nil}}
status, _, target, byPrefix = addon.QuestState.getQuestTaskState(task)
assert(target == "Defias Bandits" and byPrefix, "a single kill objective keeps the first-word fallback")
macro = addon.Tracker.buildMarkTargetMacro(target, byPrefix)
assert(macro:find("[noexists] Defias Bandit\n", 1, true) and macro:find("[noexists] Defias", 1, true),
	"a plural objective falls back to the singular, then the first word:\n" .. macro)

-- Item objectives: Farren's Proof collects Murloc Heads. With no kill objective left, the button
-- targets the mobs that drop the next item (QuestTargets.lua), trying each of them.
local farren = {questId = 559, text = "Farren's Proof (559)"}
local leaderboardType = "item"
GetQuestLogTitle = function() return "Farren's Proof", 32, nil, 0, nil, nil, nil, nil, 559 end
GetQuestLogLeaderBoard = function(index) return leaderboards[index][1], leaderboardType, leaderboards[index][2] end
leaderboards = {{"Murloc Head: 3/10", nil}}
local alternates
status, _, target, byPrefix, alternates = addon.QuestState.getQuestTaskState(farren)
local drops = assert(addon.QUEST_ITEM_DROPS[559]["Murloc Head"], "QuestTargets.lua should list the Murloc Head droppers")
-- "Torn Fin" is shared by the droppers and by nothing else in Hillsbrad, so one /target picks the nearest
-- of them; trying the names in turn picked a farther Coastrunner over a Muckdweller next to the player.
assert(drops.prefix == "Torn Fin", "the droppers' shared name start should be recorded")
assert(status == "active" and target == "Torn Fin" and not byPrefix and #alternates == #drops,
	"an item objective targets the nearest dropper first, then each by name")
macro = addon.Tracker.buildMarkTargetMacro(target, byPrefix, alternates)
assert(macro:find("/target [noexists] Torn Fin\n", 1, true), "the shared name start comes first:\n" .. macro)
for _, mob in ipairs(drops) do
	assert(macro:find(mob, 1, true), "the macro should still try every dropper: " .. mob)
end
leaderboards = {{"Murloc Head: 10/10", 1}}
status, _, target = addon.QuestState.getQuestTaskState(farren)
assert(not target, "a finished item objective needs no kill button")
-- Kill objectives still come first.
leaderboardType = "monster"
GetQuestLogTitle = function() return "Quest", 30, nil, 0, nil, nil, nil, nil, 536 end
leaderboards = {{"Torn Fin Oracle slain: 2/10", nil}}
status, _, target, _, alternates = addon.QuestState.getQuestTaskState(task)
assert(target == "Torn Fin Oracle" and not alternates, "kill objectives keep their own target")

print("PASS: the kill button targets kill objectives and the droppers of items to collect")
