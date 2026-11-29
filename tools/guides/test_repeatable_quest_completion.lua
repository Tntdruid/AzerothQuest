local root = assert(arg[1], "addon root required")

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local task = {questId = 9642, completeOnce = true}
addon.guides = {kalimdor = {steps = {{tasks = {task}}}}}

local database = {completedQuests = {}, completedOnceQuests = {}}
addon.state.db = database
local trackQuestLogChanges = addon.QuestState.trackQuestLogChanges

-- The quest log, as returned by the 3.3.5 GetQuestLogTitle layout.
local questLog = {}
GetNumQuestLogEntries = function()
	local count = 0
	for _ in pairs(questLog) do count = count + 1 end
	return count
end
GetQuestLogTitle = function(index)
	local position = 0
	for questId, entry in pairs(questLog) do
		position = position + 1
		if position == index then
			return "Quest " .. questId, 20, nil, 0, nil, nil, entry.complete and 1 or nil, nil, questId
		end
	end
end

questLog[9642] = {complete = false}
trackQuestLogChanges()
questLog = {}
trackQuestLogChanges()
assert(not database.completedOnceQuests[9642], "abandoning an incomplete repeatable quest must not count")
database.completedQuests[9642] = nil

questLog[9642] = {complete = true}
trackQuestLogChanges()
questLog = {}
trackQuestLogChanges()
assert(database.completedOnceQuests[9642], "turning in the repeatable quest should be remembered once")

local status = addon.QuestState.getQuestTaskState(task)
assert(status == "done", "the repeatable task should stay done after its first completion")

print("Repeatable quest completion regression passed")