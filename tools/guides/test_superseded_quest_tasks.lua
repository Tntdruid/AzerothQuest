local root = assert(arg[1], "addon root required")

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.guides = {
	eastern_kingdoms = {steps = {}},
	kalimdor = {steps = {}},
}
assert(loadfile(root .. "/Guides/StartingZones.lua"))()

local vindicatorTask
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId == 10304 then
				vindicatorTask = task
			end
		end
	end
end
assert(vindicatorTask, "the guide should include Vindicator Aldar")
assert(vindicatorTask.supersededByQuestIds[1] == 9303,
	"Vindicator Aldar should be superseded by Inoculation")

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
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function(index)
	if index == 1 then
		return "Inoculation", 2, nil, 0, false, false, false, false, 9303
	end
end
UnitLevel = function() return 4 end

local status = getQuestTaskState(vindicatorTask)
assert(status == "done", "Vindicator Aldar should be hidden after Inoculation is accepted")

GetNumQuestLogEntries = function() return 0 end
status = getQuestTaskState(vindicatorTask)
assert(status == "locked", "Vindicator Aldar should remain gated before Inoculation")

print("PASS: superseded quest tasks follow their active follow-up")