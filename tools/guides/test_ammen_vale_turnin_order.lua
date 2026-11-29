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
assert(loadfile(root .. "/Guides/StartingZones.lua"))()

local tasksByQuestId = {}
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and (task.questId == 9303 or task.questId == 9305) then
				tasksByQuestId[task.questId] = task
			end
		end
	end
end
local inoculationTask = assert(tasksByQuestId[9303], "the guide should include Inoculation")
assert(tasksByQuestId[9305], "the guide should include Spare Parts")

local function getUpvalue(fn, targetName)
	for index = 1, 100 do
		local name, value = debug.getupvalue(fn, index)
		if not name then break end
		if name == targetName then return value end
	end
	error("missing upvalue: " .. targetName)
end

local collectActionableWaypoints = getUpvalue(addon.AutoWaypoint, "collectActionableWaypoints")
local getTaskWaypoint = getUpvalue(collectActionableWaypoints, "getTaskWaypoint")
local sparePartsComplete = false
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function()
	return "Spare Parts", 4, nil, 0, false, false, sparePartsComplete, false, 9305
end

assert(getTaskWaypoint(inoculationTask, "turnin", {}) == nil,
	"Inoculation turn-in should wait while Spare Parts objectives remain incomplete")

sparePartsComplete = true
assert(getTaskWaypoint(inoculationTask, "turnin", {}) == inoculationTask.turninWaypoint,
	"Inoculation turn-in should become actionable when Spare Parts is ready to turn in")

print("PASS: Ammen Vale turn-ins wait until both quest objectives are ready")