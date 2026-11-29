local root = arg[1] or "."
local steps = {}
local allianceRaces = {Human = true, Dwarf = true, Gnome = true, NightElf = true, Draenei = true}
local hordeRaces = {Orc = true, Scourge = true, Tauren = true, Troll = true, BloodElf = true}

AzerothQuest = {
	RegisterGuideSection = function(_, guideId, sections)
		assert(guideId == "kalimdor", "Ashenvale must remain in the shared Kalimdor guide")
		for _, step in ipairs(sections) do
			steps[#steps + 1] = step
		end
	end,
}

assert(loadfile(root .. "/Guides/Ashenvale.lua"))()
assert(#steps == 5, "Ashenvale should append exactly five guide steps")

local expectedQuestIds = {
	[1007] = true, [1008] = true, [1009] = true, [1010] = true, [1016] = true, [1017] = true,
	[1020] = true,
	[1023] = true, [1024] = true, [1025] = true, [1026] = true, [1027] = true, [1028] = true,
	[1029] = true, [1030] = true, [1033] = true, [1034] = true, [1035] = true, [1045] = true,
	[1046] = true, [1055] = true, [1134] = true,
	[991] = true, [2] = true, [23] = true, [24] = true, [25] = true, [216] = true,
	[6383] = true, [6441] = true, [6442] = true, [6482] = true, [6503] = true, [6544] = true,
}
-- Server quests added from tools/guides/generate_zone_tasks.py; optional so they never block a step.
local addedQuestIds = {
	9432, 1056, 1054, 9533, 4581,
	9519, 9517, 9518, 1011, 1022, 1037, 1038, 1039, 1040, 1041, 1042, 1043, 1044, 9516, 9520, 9526,
	1012, 1021, 1031, 1032, 9522,
	6641, 6462, 6621,
	9428, 824, 1918, 6571, 247, 6504, 9534, 9535, 9536,
}
local added = {}
for _, questId in ipairs(addedQuestIds) do
	expectedQuestIds[questId] = true
	added[questId] = true
end
local seen = {}
local expectedPrerequisites = {[1009] = 1007, [1017] = 1016, [1020] = 1010, [1033] = 1020, [1034] = 1033,
	[1035] = 1034, [1023] = 991, [1024] = 1023, [1025] = 1023, [1026] = 1024,
	[1027] = 1026, [1028] = 1027, [1055] = 1028, [1029] = 1055, [1030] = 1029,
	[1045] = 1030, [1046] = 1045, [1134] = 1008,
	[2] = 6383, [23] = 6383, [24] = 6383}
-- The Tower of Althalaxx from part 5 opens at 19-26, after Ashenvale starts, so it is not waited for.
local darkshoreRequiredQuestIds = {
	2118, 2138, 2139, 4811, 4812, 4813, 984, 985, 4761, 4762, 4763,
	953, 954, 955, 956, 957,
	965, 966, 967, 970,
}

local function assertWaypoint(value, questId)
	local allowedZones = {Ashenvale = true, ["Stonetalon Mountains"] = true, ["The Barrens"] = true,
		-- Cross-zone legs of the Velinde, Warsong Supplies and emissary quests.
		Darnassus = true, Duskwood = true, Orgrimmar = true, ["Stranglethorn Vale"] = true}
	local continents = {Duskwood = 2, ["Stranglethorn Vale"] = 2}
	assert(value and allowedZones[value.mapZone],
		("Ashenvale quest %d has an unresolved waypoint zone"):format(questId))
	assert(value.continent == (continents[value.mapZone] or 1) and type(value.x) == "number" and value.x >= 0 and value.x <= 100
		and type(value.y) == "number" and value.y >= 0 and value.y <= 100,
		("Ashenvale quest %d has invalid waypoint coordinates"):format(questId))
end

for stepIndex, step in ipairs(steps) do
	local allowedRaces = stepIndex <= 3 and allianceRaces or hordeRaces
	if stepIndex <= 3 then
		assert(#(step.prerequisiteQuestIds or {}) == #darkshoreRequiredQuestIds,
			("Alliance Ashenvale step %d should wait for the required Darkshore route"):format(stepIndex))
		for index, questId in ipairs(darkshoreRequiredQuestIds) do
			assert(step.prerequisiteQuestIds[index] == questId,
				("Alliance Ashenvale step %d has an incomplete Darkshore prerequisite gate"):format(stepIndex))
		end
	else
		assert(not step.prerequisiteQuestIds, "Horde Ashenvale steps must not wait for the Alliance Darkshore route")
	end
	assert(step.races and #step.races == 5, ("Ashenvale step %d must have a faction race gate"):format(stepIndex))
	for _, race in ipairs(step.races) do
		assert(allowedRaces[race], ("Ashenvale step %d has wrong-faction race %s"):format(stepIndex, race))
	end
	local gated = {}
	for _, questId in ipairs(step.questIds or {}) do
		gated[questId] = true
	end
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId then
			local questId = task.questId
			assert(expectedQuestIds[questId], ("unexpected Ashenvale quest %d"):format(questId))
			assert(not seen[questId], ("Ashenvale quest %d appears more than once"):format(questId))
			assert(gated[questId], ("Ashenvale quest %d is missing from its step questIds"):format(questId))
			assert(task.turninWaypoint, ("Ashenvale quest %d needs a turn-in waypoint"):format(questId))
			if added[questId] then
				-- Server breadcrumbs are taken for their XP; the other added quests stay optional.
				local breadcrumb = questId == 1056 or questId == 4581 or questId == 9533
				assert(breadcrumb and task.breadcrumb and not task.optional or not breadcrumb and task.optional,
					("added Ashenvale quest %d must be %s"):format(questId, breadcrumb and "a breadcrumb" or "optional"))
			end
				if stepIndex == 3 then
					assert(not task.optional, ("Raene's Cleansing quest %d must not be skippable"):format(questId))
				end
			if task.pickupWaypoint then assertWaypoint(task.pickupWaypoint, questId) end
			if task.objectiveWaypoint then assertWaypoint(task.objectiveWaypoint, questId) end
			assertWaypoint(task.turninWaypoint, questId)
			local predecessor = expectedPrerequisites[questId]
			if predecessor then
				assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == predecessor,
					("Ashenvale quest %d should follow quest %d"):format(questId, predecessor))
			end
			if not added[questId] and (questId == 1007 or questId == 1009 or (questId >= 1020 and questId <= 1029))
				or questId == 1016 or questId == 1017 or questId == 1030 or questId == 1045
				or questId == 1046 or questId == 1055 or questId == 1134
				or (questId >= 1033 and questId <= 1035) or questId == 2 or questId == 23 or questId == 24 then
				assert(task.waypointPriority and task.turninPriority,
					("Ashenvale chain quest %d should retain waypoint priority"):format(questId))
			end
			if questId == 1007 then
				assert(task.objectiveWaypoint.text == "Ancient Statuette"
					and task.objectiveWaypoint.x == 14.2 and task.objectiveWaypoint.y == 20.7,
					"The Ancient Statuette objective should point to its Ashenvale gameobject spawn")
			end
			if questId == 1009 then
				assert(task.turninWaypoint.text == "Talen"
					and task.turninWaypoint.x == 15.0 and task.turninWaypoint.y == 31.6,
					"Ruuzel should return to Talen at the Questie turn-in location")
			end
			if questId == 1016 then
				assert(task.useItemId == 5456 and task.useItemName == "Divining Scroll"
					and task.objectiveWaypoint.text == "Water elementals at Mystral Lake",
					"Elemental Bracers should route to Mystral Lake and expose the Divining Scroll")
			elseif questId == 1017 then
				assert(task.objectiveWaypoint.mapZone == "The Barrens"
					and task.objectiveWaypoint.x == 48.0 and task.objectiveWaypoint.y == 19.0,
					"Mage Summoner should route to Sarilus Foulborne in the Barrens")
			elseif questId == 1134 then
				assert(not task.optional and task.objectiveWaypoint.mapZone == "Stonetalon Mountains"
					and task.objectiveWaypoint.x == 53.03 and task.objectiveWaypoint.y == 39.69,
					"Pridewings of Stonetalon should remain required and route to the wyvern area")
			end
			if questId == 1026 then
				assert(task.useItemId == 5475 and task.useItemName == "Wooden Key"
					and task.objectiveWaypoint.x == 54.0 and task.objectiveWaypoint.y == 35.0,
					"Raene's Cleansing (4) should route to the Wooden Key area and expose its use action")
			elseif questId == 1027 then
				assert(task.objectiveWaypoint.x == 76.0 and task.objectiveWaypoint.y == 76.0,
					"Raene's Cleansing (5) should route to the Rotting Slime area")
			elseif questId == 1028 then
				assert(task.useItemId == 5462 and task.useItemName == "Dartol's Rod of Transformation"
					and task.objectiveWaypoint.text == "Hidden Shrine"
					and task.objectiveWaypoint.x == 56.4 and task.objectiveWaypoint.y == 49.2,
					"Raene's Cleansing (6) should use the rod at the Hidden Shrine")
			elseif questId == 1030 then
				assert(task.useItemId == 5462 and task.objectiveWaypoint.text == "Krolg"
					and task.objectiveWaypoint.x == 50.8 and task.objectiveWaypoint.y == 75.1,
					"Raene's Cleansing (9) should use the rod on Krolg")
			elseif questId == 1045 then
				assert(task.objectiveWaypoint.x == 55.0 and task.objectiveWaypoint.y == 77.0,
					"Raene's Cleansing (10) should route to the Bloodtooth camp")
			elseif questId == 1046 then
				assert(task.navigateToTurnin and task.turninWaypoint.text == "Raene Wolfrunner",
					"Raene's Cleansing (11) should route to Raene for its turn-in")
			end
			if questId == 2 or questId == 23 or questId == 24 then
				assert(task.startItem and task.startItemId and task.pickupHint,
					("Ashenvale hunt quest %d needs item-start guidance"):format(questId))
			end
			seen[questId] = true
		end
	end
end

for questId in pairs(expectedQuestIds) do
	assert(seen[questId], ("Ashenvale quest %d is missing from the route"):format(questId))
end

print("PASS: Ashenvale Alliance route, quest gates, prerequisites, and waypoints")