-- With The Embalmer's Heart looted, Bride of the Embalmer is ready to hand in, and the arrow still sent the player to
-- Eliza's Grave Dirt to take Digging Through the Dirt, which only summons Eliza. A quest taken only while its parent
-- is in the log is not needed once the parent is ready.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
UnitLevel = function() return 30 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
local complete = false
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "Bride of the Embalmer", 30, nil, 0, nil, nil, complete and 1 or nil, nil, 253 end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return complete and "The Embalmer's Heart: 1/1" or "The Embalmer's Heart: 0/1",
	"item", complete end

local digging = {questId = 254, minLevel = 20, activeParentQuestIds = {253}, optional = true,
	text = "Digging Through the Dirt (254)",
	pickupWaypoint = {continent = 2, mapZone = "Duskwood", text = "Eliza's Grave Dirt", x = 28.87, y = 30.75}}
assert(not addon.QuestState.isTaskSuperseded(digging), "the heart not looted yet: dig to summon Eliza")
complete = true
addon.QuestState.invalidateFrameCache()
assert(addon.QuestState.isTaskSuperseded(digging), "the heart looted: no need to dig")
assert(addon.QuestState.getQuestTaskState(digging) == "done", "nothing to pick up")
print("PASS: a helper quest is not needed once its parent is ready to hand in")
