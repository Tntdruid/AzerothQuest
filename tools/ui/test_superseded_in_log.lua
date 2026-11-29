-- Shimmer Stout (413) was marked as superseded by Rejold's New Brew (415), the server's breadcrumb to it: with 415
-- done, 413 vanished from the tracker and the guide while it was in the log on the way to Loch Modan. The mark is
-- gone, and a quest in the log is never treated as superseded.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
local shimmer
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 413 then shimmer = task end
	end
end
for _, questId in ipairs(shimmer.supersededByQuestIds or {}) do
	assert(questId ~= 415, "Rejold's New Brew leads to Shimmer Stout and does not replace it")
end

UnitLevel = function() return 10 end
UnitRace = function() return "Dwarf", "Dwarf" end
local log = {}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(index) return log[index][1], 10, nil, 0, nil, nil, nil, nil, log[index][2] end
GetNumQuestLeaderBoards = function() return 0 end
addon.state.db = {completedQuests = {[415] = true}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {},
	guideSteps = {}, knownFlightPaths = {}}
local task = {questId = 413, text = "Shimmer Stout (413)", supersededByQuestIds = {415}}
assert(addon.QuestState.isTaskSuperseded(task), "out of the log a superseded quest stays superseded")
log = {{"Shimmer Stout", 413}}
assert(not addon.QuestState.isTaskSuperseded(task), "in the log it is never superseded")
print("PASS: a quest in the log is never superseded")
