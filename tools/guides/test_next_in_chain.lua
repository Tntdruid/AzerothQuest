-- A level 22 night elf with Gerenzo Wrenchwhistle (1096) in the log was sent from Ashenvale to Ratchet for Ziz
-- Fizziks (1483), the walk to Ziz that leads to Super Reaper 6000 (1093): the server does not call it a breadcrumb,
-- and the chain was taken without it. A delivery whose next quest in Questie's chain is taken or done is closed.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 3, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}}
addon:FinalizeGuides()
UnitLevel = function() return 22 end
local log = {}
GetNumQuestLogEntries = function() return #log, #log end
GetQuestLogTitle = function(index)
	local entry = log[index]
	if not entry then return nil end
	return entry[1], 27, nil, 0, nil, nil, nil, nil, entry[2]
end
GetNumQuestLeaderBoards = function() return 0 end
local function refresh(entries)
	log = entries
	if addon.QuestState.invalidateQuestLog then addon.QuestState.invalidateQuestLog() end
end

assert(addon.QUEST_NEXT_IN_CHAIN[1483] == 1093, "Questie: Ziz Fizziks leads to Super Reaper 6000")
local found = 0
for _, step in ipairs(addon.guides.kalimdor.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 1483 then
			found = found + 1
			refresh({})
			assert(not addon.QuestState.isTaskSuperseded(task), "a new character still gets Ziz Fizziks")
			addon.state.db.completedQuests = {[1093] = true, [1094] = true, [1095] = true}
			refresh({{"Gerenzo Wrenchwhistle", 1096}})
			assert(addon.QuestState.isTaskSuperseded(task), "with Super Reaper 6000 done, Ziz Fizziks is closed")
			addon.state.db.completedQuests = {}
			refresh({{"Ziz Fizziks", 1483}, {"Super Reaper 6000", 1093}})
			assert(not addon.QuestState.isTaskSuperseded(task), "in the log it is still handed in")
		end
	end
end
assert(found >= 1, "Ziz Fizziks is in the Kalimdor guide")
print("PASS: a delivery whose next quest is taken or done is closed (Ziz Fizziks)")
