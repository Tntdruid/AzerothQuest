local root = assert(arg[1], "addon root required")

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.guides = {kalimdor = {steps = {}}, eastern_kingdoms = {steps = {}}}
assert(loadfile(root .. "/Guides/Ashenvale.lua"))()

local ruuzelTask
for _, step in ipairs(addon.guides.kalimdor.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 1009 then
			ruuzelTask = task
		end
	end
end
assert(ruuzelTask, "Ashenvale should include Ruuzel")

local function getUpvalue(fn, targetName)
	for index = 1, 100 do
		local name, value = debug.getupvalue(fn, index)
		if not name then break end
		if name == targetName then return value end
	end
	error("missing upvalue: " .. targetName)
end

local collectActionableWaypoints = getUpvalue(addon.AutoWaypoint, "collectActionableWaypoints")
local getQuestTaskState = getUpvalue(collectActionableWaypoints, "getQuestTaskState")
local getTaskWaypoint = getUpvalue(collectActionableWaypoints, "getTaskWaypoint")
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function()
	return "Ruuzel", 20, nil, 0, false, false, false, false, 1009
end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function()
	return "Ring of Zoram: 1/1", "item", true
end

local status, objectives = getQuestTaskState(ruuzelTask)
assert(status == "turnin", "completed Ruuzel objectives should set the quest to turn-in")
assert(getTaskWaypoint(ruuzelTask, status, objectives) == ruuzelTask.turninWaypoint,
	"completed Ruuzel should route back to Talen")

print("PASS: completed Ruuzel objectives route to Talen")