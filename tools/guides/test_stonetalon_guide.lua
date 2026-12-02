local root = arg[1] or "."
local steps = {}

AzerothQuest = {
	RegisterGuideSection = function(_, guideId, sections)
		assert(guideId == "kalimdor", "Stonetalon must remain in the shared Kalimdor guide")
		for _, step in ipairs(sections) do
			steps[#steps + 1] = step
		end
	end,
}

assert(loadfile(root .. "/Guides/StonetalonMountains.lua"))()
assert(#steps == 2, "Stonetalon should append exactly two faction-gated steps")

local allianceQuestIds = {
	[1070] = true, [1085] = true, [1071] = true, [1072] = true, [1073] = true, [1074] = true,
	[1079] = true, [1075] = true, [1076] = true, [1077] = true, [1080] = true,
	[1082] = true, [1081] = true, [1091] = true, [1090] = true, [1057] = true, [1083] = true, [1084] = true,
	[1092] = true, [1059] = true, [1078] = true,
	-- Windshear Crag goblin chain, open to both factions.
	[1483] = true, [1093] = true, [1094] = true, [1095] = true, [1096] = true,
}
local prerequisites = {
	[1071] = 1085, [1072] = 1071, [1073] = 1072, [1074] = 1073, [1079] = 1074,
	[1075] = 1071, [1076] = 1075, [1077] = 1076, [1080] = 1077,
	[1081] = 1082, [1083] = 1091, [1084] = 1091, [1092] = 1090, [1059] = 1057,
	[1091] = 1079, [1082] = 1083,
	[1094] = 1093, [1095] = 1094, [1096] = 1095,
}
-- Server NextQuestID links with negative exclusive groups: these need both earlier quests.
local secondPrerequisites = {[1079] = 1077, [1080] = 1074, [1091] = 1080, [1082] = 1084}
local expectedContinent = {
	Ashenvale = 1,
	Darnassus = 1,
	Feralas = 1,
	Orgrimmar = 1,
	["Stonetalon Mountains"] = 1,
	["Thunder Bluff"] = 1,
	["Hillsbrad Foothills"] = 2,
	["The Barrens"] = 1,
	Ironforge = 2,
	["Stormwind City"] = 2,
	Westfall = 2,
}
local seenAlliance = {}

for stepIndex, step in ipairs(steps) do
	assert(step.races and #step.races == 5, ("Stonetalon step %d needs a faction race gate"):format(stepIndex))
	local tunnelWaypoint = step.waypoints and step.waypoints[1]
	assert(tunnelWaypoint and tunnelWaypoint.text == "Talondeep Path tunnel to Stonetalon Mountains"
		and tunnelWaypoint.mapZone == "Ashenvale" and tunnelWaypoint.continent == 1
		and tunnelWaypoint.x == 42.3 and tunnelWaypoint.y == 71.0,
		("Stonetalon step %d needs the Talondeep Path tunnel waypoint"):format(stepIndex))
	local hasTunnelNote = false
	for _, guideTask in ipairs(step.tasks or {}) do
		if guideTask == "Take the Talondeep Path tunnel here to enter Stonetalon Mountains." then
			hasTunnelNote = true
		end
	end
	assert(hasTunnelNote, ("Stonetalon step %d needs the Talondeep Path tunnel note"):format(stepIndex))
	local gates = {}
	for _, questId in ipairs(step.questIds or {}) do
		gates[questId] = true
	end
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId then
			assert(task.turninWaypoint, ("Stonetalon quest %d needs a turn-in waypoint"):format(task.questId))
			assert(gates[task.questId], ("Stonetalon quest %d is missing from step.questIds"):format(task.questId))
			for _, destination in ipairs({task.pickupWaypoint, task.objectiveWaypoint, task.turninWaypoint}) do
				if destination then
					assert(expectedContinent[destination.mapZone] == destination.continent,
						("Stonetalon quest %d has an incorrect continent for %s")
							:format(task.questId, destination.mapZone))
					assert(destination.x >= 0 and destination.x <= 100 and destination.y >= 0 and destination.y <= 100,
						("Stonetalon quest %d has invalid coordinates"):format(task.questId))
				end
			end
			if stepIndex == 1 then
				assert(allianceQuestIds[task.questId], ("unexpected Stonetalon Alliance quest %d"):format(task.questId))
				-- Retrieval for Mauren (1078) is given in Stormwind City, so it is optional too.
				local mayBeOptional = task.questId == 1070 or task.questId == 1483 or task.questId == 1078
				assert(not task.optional == not mayBeOptional,
					("Stonetalon Alliance quest %d: only the On Guard, Ziz Fizziks and Mauren quests may be optional"):format(task.questId))
				local successor = ({[1070] = 1085, [1085] = 1071, [1082] = 1081})[task.questId]
				if successor then
					assert(task.supersededByQuestIds and task.supersededByQuestIds[1] == successor,
						("Stonetalon quest %d should be superseded by quest %d"):format(task.questId, successor))
				end
				local prerequisite = prerequisites[task.questId]
				if prerequisite then
					assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == prerequisite,
						("Stonetalon quest %d should follow quest %d"):format(task.questId, prerequisite))
				end
				if secondPrerequisites[task.questId] then
					assert(task.prerequisiteQuestIds[2] == secondPrerequisites[task.questId],
						("Stonetalon quest %d should also require quest %d"):format(task.questId, secondPrerequisites[task.questId]))
				end
				seenAlliance[task.questId] = true
			end
		end
	end
end

for questId in pairs(allianceQuestIds) do
	assert(seenAlliance[questId], ("Stonetalon Alliance quest %d is missing from the route"):format(questId))
end

local updateTask
local tyrandeTask
for _, task in ipairs(steps[1].tasks) do
	if task.questId == 1082 then
		updateTask = task
	elseif task.questId == 1081 then
		tyrandeTask = task
	end
end
assert(updateTask and updateTask.pickupWaypoint.mapZone == "Stonetalon Mountains"
	and updateTask.pickupWaypoint.x == 59.9 and updateTask.pickupWaypoint.y == 66.85
	and updateTask.turninWaypoint.mapZone == "Ashenvale"
	and updateTask.turninWaypoint.x == 34.89 and updateTask.turninWaypoint.y == 49.79,
	"Update for Sentinel Thenysil should route from Kaela to Thenysil in Ashenvale")
assert(tyrandeTask and tyrandeTask.navigateToTurnin
	and tyrandeTask.turninWaypoint.text == "Tyrande Whisperwind"
	and tyrandeTask.turninWaypoint.mapZone == "Darnassus"
	and tyrandeTask.turninWaypoint.continent == 1,
	"Reception from Tyrande should route to Tyrande in Darnassus on Kalimdor")

local hordeTasks = {}
for _, task in ipairs(steps[2].tasks) do
	if type(task) == "table" then hordeTasks[task.questId] = task end
end
assert(hordeTasks[6523].turninWaypoint.text == "Makaba Flathoof" and hordeTasks[6523].turninWaypoint.mapZone == "The Barrens",
	"Protect Kaya should end at Makaba Flathoof on the Barrens edge")
assert(hordeTasks[6548].objectiveWaypoints and not hordeTasks[6548].navigateToTurnin,
	"kill quests need objective waypoints instead of routing straight to the turn-in")
assert(hordeTasks[1065].optional and hordeTasks[1065].turninWaypoint.mapZone == "Hillsbrad Foothills",
	"the Tarren Mill leg of the Elder Crone chain is optional and routes to Hillsbrad")
for _, questId in ipairs({1090, 1092, 1093, 1094, 1095, 1096}) do
	assert(hordeTasks[questId], ("Windshear Crag quest %d is open to the Horde route as well"):format(questId))
end
assert(hordeTasks[1094].turninWaypoint.text == "Sputtervalve" and hordeTasks[1094].turninWaypoint.mapZone == "The Barrens",
	"Further Instructions should route to Sputtervalve in Ratchet")
for _, questId in ipairs({6545, 6546, 6547}) do
	assert(hordeTasks[questId].activeParentQuestIds[1] == 6543,
		("Warsong update %d is only offered while The Warsong Reports is active"):format(questId))
end

-- Covert Ops - Alpha and Beta, both from Gaxim with their objectives close together: the arrow handed in Alpha before
-- doing Beta. Neither hand-in has turninPriority, so both are done in one trip.
local allianceTasks = {}
for _, task in ipairs(steps[1].tasks) do
	if type(task) == "table" then allianceTasks[task.questId] = task end
end
for _, questId in ipairs({1079, 1080}) do
	assert(not allianceTasks[questId].turninPriority, ("Covert Ops %d is handed in with the other, not first"):format(questId))
end

print("PASS: Stonetalon Alliance chain, required quest gates, race gates, and waypoints")