local scriptPath = debug.getinfo(1, "S").source:sub(2)
local scriptDirectory = scriptPath:match("^(.*)[/\\]") or "."
local projectRoot = scriptDirectory .. "/../.."
local root = arg[1] or projectRoot
local registeredSteps

AzerothQuest = {
	RegisterGuideSection = function(_, guideId, steps)
		assert(guideId == "eastern_kingdoms")
		registeredSteps = steps
	end,
}

assert(loadfile(root .. "/Guides/DuskwoodWetlands.lua"))()
local task
for _, step in ipairs(registeredSteps) do
	for _, candidate in ipairs(step.tasks or {}) do
		if type(candidate) == "table" and candidate.questId == 299 then
			task = candidate
		end
	end
end
assert(task, "missing Uncovering the Past task")
assert(#task.objectiveWaypoints == 4, "quest should route to all four tablet fragments")
assert(not task.objectiveWaypoint, "quest should not fall back to the questgiver during objectives")
assert(task.pickupWaypoint.text == "Prospector Whelgar", "pickup should remain at Whelgar")
assert(task.turninWaypoint.text == "Prospector Whelgar", "turn-in should return to Whelgar")

local expected = {
	["Ados Fragment"] = {34.99, 47.96},
	["Modr Fragment"] = {34.35, 44.46},
	["Golm Fragment"] = {35.23, 44.41},
	["Neru Fragment"] = {33.09, 46.36},
}
for _, objective in ipairs(task.objectiveWaypoints) do
	local coordinates = expected[objective.objectiveText]
	assert(coordinates, "unexpected quest objective: " .. tostring(objective.objectiveText))
	assert(objective.waypoint.mapZone == "Wetlands", "fragment waypoint must stay in Wetlands")
	assert(objective.waypoint.x == coordinates[1] and objective.waypoint.y == coordinates[2],
		"unexpected spawn coordinates for " .. objective.objectiveText)
	expected[objective.objectiveText] = nil
end
assert(not next(expected), "missing fragment waypoint")

print("PASS: Uncovering the Past uses fragment spawn waypoints")