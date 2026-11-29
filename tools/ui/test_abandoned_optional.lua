-- Cortello's Riddle, an optional quest, was abandoned, and the arrow sent the player back to its scroll on the shore.
-- An optional guide quest that leaves the log without being completed on the server is skipped; a required one stays.
unpack = unpack or table.unpack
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
wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end return t end

assert(addon.QuestState.isOptionalGuideQuest(580), "Whiskey Slim's Lost Grog is optional")
assert(not addon.QuestState.isOptionalGuideQuest(613), "Cracking Maury's Foot is required")

-- Both left the log (marked done at once), and the server's list has neither: abandoned.
GetNumQuestLogEntries = function() return 0 end
addon.state.db.completedQuests[580] = true
addon.state.db.completedQuests[613] = true
GetQuestsCompleted = function(list) list[1] = true end
addon.QuestState.refreshCompletedCache()
addon.QuestState.reconcileCompletedQuests()
assert(not addon.state.db.completedQuests[580] and not addon.state.db.completedQuests[613], "not completed")
assert(addon.state.db.skippedQuests[580], "the abandoned optional quest is skipped")
assert(not addon.state.db.skippedQuests[613], "the abandoned required quest is not")
print("PASS: an abandoned optional quest is skipped")
