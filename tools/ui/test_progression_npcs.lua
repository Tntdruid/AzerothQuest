-- mod-individual-progression hides some NPCs until (or after) a progression stage: Jessica Chambers, Light's Hope
-- Chapel's innkeeper, shows only after Ahn'Qiraj (npc_ipp_naxx40), and the guide told a level 52 to bind there.
-- PROGRESSION_NPCS (from the server's npc_ipp_* scripts) and the player's stage leave such NPCs out.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
assert(addon.PROGRESSION_NPCS["Jessica Chambers"], "Jessica Chambers is hidden by progression")
assert(not addon.PROGRESSION_NPCS["Carlin Redpath"], "Carlin Redpath is always there")
local stage = 0
addon.ProgressionTab = {getStage = function() return stage end}
assert(addon.QuestState.isNpcHidden("Jessica Chambers"), "before Ahn'Qiraj she is hidden")
stage = 6
assert(not addon.QuestState.isNpcHidden("Jessica Chambers"), "after Ahn'Qiraj she is there")
-- A quest whose giver is hidden is not offered.
stage = 0
GetNumQuestLogEntries = function() return 0 end
addon.QuestState.invalidateFrameCache()
local task = {questId = 999999, text = "Test (999999)", pickupWaypoint = {text = "Jessica Chambers"}}
assert(not addon.QuestState.taskIsPlayerRaceAvailable(task), "her quest waits for her")
stage = 6
assert(addon.QuestState.taskIsPlayerRaceAvailable(task), "then it is offered")
print("PASS: NPCs the progression module hides are left out until the player's stage shows them")
