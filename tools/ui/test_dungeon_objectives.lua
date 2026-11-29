-- Inside Uldaman with Uldaman Reagent Run in the log: the dungeon arrow points at the nearest Magenta Fungus Cap,
-- also with a boss nearer, and at the boss once the caps are done.
local root = arg[1] or "."
LibStub = function(library)
	if library == "AceAddon-3.0" then return {NewAddon = function() return {} end} end
	return {}
end
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.state.db = {instanceArrow = true, completedQuests = {}, skippedQuests = {}}
local InstanceArrow = assert(addon.InstanceArrow)
local session = InstanceArrow.session
assert(addon.DUNGEON_OBJECTIVES and addon.DUNGEON_OBJECTIVES[70] and addon.DUNGEON_OBJECTIVES[70][17],
	"Uldaman Reagent Run's caps are in DungeonObjectives.lua")

SendAddonMessage = function() end
UnitName = function() return "Tnthunter" end
IsInInstance = function() return true, "party" end
local caps = "Magenta Fungus Cap: 3/12"
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "Uldaman Reagent Run", 42, nil, 0, nil, nil, nil, nil, 17 end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return caps, "item", caps:find("12/12") and 1 or nil end
local function receive(message) InstanceArrow.onAddonMessage("AQCOORD", message, "WHISPER", "Tnthunter") end

InstanceArrow.onZoneChanged("PLAYER_ENTERING_WORLD")
receive("BOSS 0 0 6910 -300 300 -50 Revelosh")
receive("BOSSEND 70 0 1")
-- Standing by the first cap spot (-359, 101), the boss 200 yards away.
receive("POS 70 1517 1517 -350 100 -50 0 1 - - - -")
local target = InstanceArrow.getArrowTarget()
assert(target and target.objective == "Magenta Fungus Cap" and target.x == -359 and target.y == 101,
	"the nearest cap: " .. tostring(target and target.name))
assert(target.name == "Magenta Fungus Cap (Uldaman Reagent Run)", target.name)
-- By the boss, the caps further away than it: still the caps, the quest comes first.
receive("POS 70 1517 1517 -305 300 -50 0 1 - - - -")
assert(InstanceArrow.getArrowTarget().objective == "Magenta Fungus Cap", "a nearer boss should not take the arrow from the quest")
-- With all caps, back to the boss from anywhere.
caps = "Magenta Fungus Cap: 12/12"
receive("POS 70 1517 1517 -350 100 -50 0 1 - - - -")
assert(InstanceArrow.getArrowTarget().name == "Revelosh", "caps done: the boss")
-- In another instance the caps are not offered.
caps = "Magenta Fungus Cap: 3/12"
receive("POS 90 133 133 -350 100 -50 0 1 - - - -")
local other = InstanceArrow.getArrowTarget()
assert(not other or other.name == "Revelosh", "Gnomeregan has no caps")
print("PASS: the dungeon arrow points at quest objectives inside the instance")
