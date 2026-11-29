-- Argent Dawn Commission is one quest from three givers (5401 Chillwind Camp, 5405 The Bulwark, 5503 Light's Hope),
-- all for the commission. With 5401 done, the arrow went 4000 yards to Light's Hope for 5503. The same quest from
-- several givers (QUEST_ALTERNATIVES: one title, one reward item) is done once; a chain of one name is not merged.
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
GetNumQuestLogEntries = function() return 0 end
GetQuestLogTitle = function() return nil end
addon.QuestState.invalidateFrameCache()
local found = {}
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId then found[task.questId] = task end
	end
end
assert(found[5503], "Light's Hope's commission is in the guide")
assert(not addon.QuestState.isTaskSuperseded(found[5503]), "not done anywhere: still wanted")
addon.state.db.completedQuests[5401] = true
assert(addon.QuestState.isTaskSuperseded(found[5503]), "done at Chillwind Camp: Light's Hope's is not wanted")
-- Signal for Pickup 3483 needs 3451 first: the same name and reward, but a chain.
assert(not (addon.QUEST_ALTERNATIVES[3483] or {})[1], "a chain of one name is not merged")
print("PASS: the same quest from several givers is done once")
