local scriptPath = debug.getinfo(1, "S").source:sub(2)
local scriptDirectory = scriptPath:match("^(.*)[/\\]") or "."
local root = arg[1] or (scriptDirectory .. "/../..")

local sections = {}
AzerothQuest = {
	RegisterGuideSection = function(_, guideId, steps)
		sections[#sections + 1] = {guideId = guideId, steps = steps}
	end,
}

assert(loadfile(root .. "/Guides/NorthrendWaypoints.lua"))()
assert(loadfile(root .. "/Guides/Icecrown/QuestData.lua"))()
assert(loadfile(root .. "/Guides/Icecrown.lua"))()

local data = AzerothQuest.IcecrownQuestData
-- 13378 Chief Engineer Copperclaw is excluded: it has no quest starter on AzerothCore or in Questie.
assert(#data == 228, "Icecrown manifest must include all available non-daily quests")
assert(#sections == 1 and sections[1].guideId == "northrend", "Icecrown must register in Northrend")
assert(#sections[1].steps == 15, "Icecrown must expose every non-empty hub step")

local expectedIds, expectedSet = {}, {}
local expectedSum, expectedHash = 0, 0
for _, quest in ipairs(data) do
	local questId = quest[1]
	assert(type(questId) == "number" and not expectedSet[questId], "duplicate or invalid quest ID")
	expectedSet[questId] = true
	expectedIds[#expectedIds + 1] = questId
	expectedSum = expectedSum + questId
end
table.sort(expectedIds)
for _, questId in ipairs(expectedIds) do
	expectedHash = (expectedHash * 31 + questId) % 2147483647
end
assert(expectedSum == 3186578 and expectedHash == 733555482,
	"Icecrown non-daily quest manifest changed; verify the source database and daily filters")

local found, taskCount = {}, 0
for stepIndex, step in ipairs(sections[1].steps) do
	assert(step.zone == "Icecrown", "step " .. stepIndex .. " must remain in Icecrown")
	local stepQuestIds = {}
	for _, questId in ipairs(step.questIds) do
		stepQuestIds[questId] = true
	end
	for _, task in ipairs(step.tasks) do
		assert(task.questId and expectedSet[task.questId], "task references an unknown quest ID")
		assert(not found[task.questId], "quest appears in multiple steps: " .. task.questId)
		assert(stepQuestIds[task.questId], "task quest ID missing from step.questIds")
		found[task.questId] = true
		taskCount = taskCount + 1
		-- NorthrendWaypoints.lua gives every quest its turn-in; most turn in at Icecrown's hubs, a few in
		-- Dalaran, The Storm Peaks, Shattrath City (the Battered Hilt) or Moonglade.
		assert(task.turninWaypoint, ("Icecrown quest %d needs a turn-in waypoint"):format(task.questId))
		for _, waypointKey in ipairs({"pickupWaypoint", "objectiveWaypoint", "turninWaypoint"}) do
			local destination = task[waypointKey]
			if destination then
				assert(destination.continent == 4 or destination.mapZone == "Shattrath City"
					or destination.mapZone == "Moonglade", "quest waypoint must resolve in Northrend or a known turn-in city")
				assert(destination.x >= 0 and destination.x <= 100 and destination.y >= 0 and destination.y <= 100,
					"quest waypoint is outside map bounds")
			end
		end
	end
end
assert(taskCount == 228, "not every manifest quest is represented by exactly one guide task")

local tasksById = {}
for _, step in ipairs(sections[1].steps) do
	for _, task in ipairs(step.tasks) do tasksById[task.questId] = task end
end
assert(#tasksById[13044].prerequisiteQuestIds == 3 and not tasksById[13044].prerequisiteQuestAnyIds,
	"If There Are Survivors... must require all three Argent Vanguard assignments")
assert(tasksById[13039].prerequisiteQuestAnyIds[1] == 13036
	and tasksById[13040].prerequisiteQuestAnyIds[1] == 13036,
	"Argent Vanguard side quests must unlock after Honor Above All Else")
assert(tasksById[12891].prerequisiteQuestAnyIds[1] == 12887
	and tasksById[12891].prerequisiteQuestAnyIds[2] == 12892,
	"Shadow Vault intro must preserve its faction-specific prerequisite alternatives")
assert(tasksById[13117].prerequisiteQuestIds[1] == 13106 and #tasksById[13117].prerequisiteQuestIds == 1
	and tasksById[13117].prerequisiteQuestAnyIds == nil,
	"Where Are They Coming From? must follow its server PrevQuestID, Blackwatch")
assert(tasksById[13136].prerequisiteQuestIds == nil and not tasksById[13136].prerequisiteQuestAnyIds,
	"Jagged Shards is item-started with no server PrevQuestID, so the guide must not lock it")
assert(#tasksById[13144].prerequisiteQuestIds == 2 and not tasksById[13144].prerequisiteQuestAnyIds,
	"Killing Two Scourge With One Skeleton must require both prior quests")
assert(tasksById[14443].startItemId == 50379 and tasksById[14443].startItem == "Battered Hilt",
	"item-start quests must expose a usable item button with the item name")
assert(tasksById[13104].classes and tasksById[13105].classes,
	"Once More Unto The Breach variants must stay class-gated")
assert(tasksById[13221].races and tasksById[13229].races,
	"Faction quest variants must stay race-gated at task level")

print("PASS: all 228 non-daily Icecrown quests are tracked once with verified gates")