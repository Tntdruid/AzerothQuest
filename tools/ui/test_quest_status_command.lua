-- /aq quest shows each completion source for a guide quest, so a wrong status can be explained.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

local printed = {}
addon.Print = function(_, message) printed[#printed + 1] = message end
UnitRace = function() return "Night Elf", "NightElf" end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitLevel = function() return 20 end
GetNumQuestLogEntries = function() return 0 end
GetQuestLogTitle = function() return nil end
state.db = {completedQuests = {[1056] = true}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
state.activeGuide = {steps = {{tasks = {
	{questId = 1056, text = "Journey to Stonetalon Peak (1056)", optional = true},
	{questId = 1057, text = "Reclaiming the Charred Vale (1057)", prerequisiteQuestIds = {1056, 999}},
}}}}

addon:SlashCommand("quest 1056")
local output = table.concat(printed, "\n")
assert(output:find("Journey to Stonetalon Peak (1056): done (optional)", 1, true), "the status line names the quest")
assert(output:find("server completed list: |cffff6060not received yet", 1, true),
	"a missing server list must be reported")
assert(output:find("recorded turn-in: |cff67d391yes", 1, true), "the addon's own turn-in record must be shown")

printed = {}
addon:SlashCommand("quest reclaiming")
output = table.concat(printed, "\n")
assert(output:find("Reclaiming the Charred Vale (1057): locked", 1, true) and output:find("Waiting for: 999", 1, true),
	"a locked quest lists the prerequisites it is still waiting for")

print("PASS: /aq quest explains a guide quest's status")
