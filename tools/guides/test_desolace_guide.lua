-- Desolace coverage manifest: every startable server quest in Desolace (QuestSortID 405), plus the
-- lead-ins that start elsewhere, is in exactly one step per faction with server-verified chains.
local root = arg[1] or "."
local steps = {}
AzerothQuest = {
	RegisterGuideSection = function(_, guideId, sections)
		assert(guideId == "kalimdor", "Desolace must stay in the shared Kalimdor guide")
		for _, step in ipairs(sections) do
			steps[#steps + 1] = step
		end
	end,
}
assert(loadfile(root .. "/Guides/Desolace.lua"))()
assert(#steps == 4, "Desolace should append two Alliance and two Horde steps")

local alliance = {Human = true, Dwarf = true, Gnome = true, NightElf = true, Draenei = true}
local horde = {Orc = true, Scourge = true, Tauren = true, Troll = true, BloodElf = true}
local shared = {1369, 1371, 1375, 1381, 1370, 1373, 1374, 1380, 5501, 5561, 6132, 6134, 5821, 5943, 5741, 6027, 6161}
local expected = {
	alliance = {1453, 1437, 1465, 1438, 1439, 1440, 1387, 1458, 1459, 1454, 1455, 1456, 1457, 1382, 1384, 1385,
		1386, 1466, 1467, 6141, 261, 1052},
	horde = {1431, 1432, 1433, 1434, 1435, 1436, 1361, 1362, 1365, 1366, 1480, 1481, 1482, 1484, 1488, 5361,
		5386, 5421, 1367, 1368, 6142, 6143, 5381, 5581, 5763},
}
-- Server quests left out, with the verified reason.
local excluded = {
	[1441] = "<UNUSED>, no starter", [1460] = "<UNUSED>, no starter", [1461] = "<UNUSED>, no starter",
	[8458] = "<UNUSED>, no starter", [1277] = "<nyi>, no starter",
	[6568] = "level 60 Horde follow-up of an Orgrimmar chain",
	[6567] = "level 60, starts in Orgrimmar", [6601] = "level 60", [6602] = "level 60",
	[7028] = "Maraudon dungeon", [7029] = "Maraudon dungeon", [7041] = "Maraudon dungeon",
	[7044] = "Maraudon dungeon", [7064] = "Maraudon dungeon", [7065] = "Maraudon dungeon",
	[7067] = "Maraudon dungeon",
}
-- Optional: start or end outside Desolace, need another zone or profession, or are clan choices.
local optional = {
	[1453] = true, [1457] = true, [1467] = true, [6141] = true, [1052] = true, [1382] = true, [1384] = true,
	[1385] = true, [1386] = true, [1431] = true, [1432] = true, [1436] = true, [1361] = true, [1362] = true,
	[5361] = true, [5421] = true, [1367] = true, [1368] = true, [5763] = true,
	[1369] = true, [1371] = true, [1375] = true, [1381] = true, [1370] = true, [1373] = true, [1374] = true,
	[1380] = true, [5821] = true, [5943] = true,
	-- Locked behind a lead-in from Ironforge or Orgrimmar, so they must not hold the step.
	[1458] = true, [1459] = true, [1466] = true, [1454] = true, [1455] = true, [1456] = true,
	[1433] = true, [1435] = true,
}
local allowedZones = {Desolace = 1, Orgrimmar = 1, ["The Barrens"] = 1, ["Thousand Needles"] = 1,
	["Hillsbrad Foothills"] = 2, Ironforge = 2, ["Stormwind City"] = 2, ["Stranglethorn Vale"] = 2,
	["Swamp of Sorrows"] = 2}

local function assertWaypoint(waypoint, questId)
	assert(waypoint and allowedZones[waypoint.mapZone] == waypoint.continent,
		("Desolace quest %d has an unresolved waypoint zone"):format(questId))
	assert(waypoint.x >= 0 and waypoint.x <= 100 and waypoint.y >= 0 and waypoint.y <= 100,
		("Desolace quest %d has invalid waypoint coordinates"):format(questId))
end

local tasksByFaction = {alliance = {}, horde = {}}
for stepIndex, step in ipairs(steps) do
	local faction = stepIndex <= 2 and "alliance" or "horde"
	assert(step.zone:match("^Desolace: "), "every step should name Desolace as its zone")
	for _, race in ipairs(step.races) do
		assert((faction == "alliance" and alliance or horde)[race], ("step %d mixes factions"):format(stepIndex))
	end
	assert(#step.races == 5, ("step %d should cover all five %s races"):format(stepIndex, faction))
	local gated = {}
	for _, questId in ipairs(step.questIds) do gated[questId] = true end
	for _, task in ipairs(step.tasks) do
		if type(task) == "table" then
			local questId = task.questId
			assert(gated[questId], ("quest %d is missing from its step questIds"):format(questId))
			assert(not tasksByFaction[faction][questId], ("quest %d appears twice for the %s"):format(questId, faction))
			assert(not excluded[questId], ("excluded quest %d is in the guide"):format(questId))
			tasksByFaction[faction][questId] = task
			assert(not task.optional == not optional[questId],
				("quest %d should %sbe optional"):format(questId, optional[questId] and "" or "not "))
			assert(task.turninWaypoint, ("quest %d needs a turn-in waypoint"):format(questId))
			for _, waypoint in ipairs({task.pickupWaypoint, task.objectiveWaypoint, task.turninWaypoint}) do
				assertWaypoint(waypoint, questId)
			end
			for _, objective in ipairs(task.objectiveWaypoints or {}) do
				assertWaypoint(objective.waypoint, questId)
			end
		end
	end
end

for faction, ids in pairs(expected) do
	local all = {}
	for _, questId in ipairs(ids) do all[#all + 1] = questId end
	for _, questId in ipairs(shared) do all[#all + 1] = questId end
	local count = 0
	for _ in pairs(tasksByFaction[faction]) do count = count + 1 end
	assert(count == #all, ("%s Desolace should have %d quests, got %d"):format(faction, #all, count))
	for _, questId in ipairs(all) do
		assert(tasksByFaction[faction][questId], ("%s Desolace is missing quest %d"):format(faction, questId))
	end
end

local a, h = tasksByFaction.alliance, tasksByFaction.horde
-- Each faction reaches the shared clan chains through its own lead-in (server NextQuestID).
assert(a[1369].prerequisiteQuestIds[1] == 1386 and h[1369].prerequisiteQuestIds[1] == 1367,
	"Broken Tears follows Assault on the Kolkar (Alliance) or Magram Alliance (Horde)")
assert(a[1370].prerequisiteQuestIds[1] == 1384 and h[1370].prerequisiteQuestIds[1] == 1368,
	"Stealing Supplies follows Raid on the Kolkar (Alliance) or Gelkis Alliance (Horde)")
for _, questId in ipairs({1382, 1385, 1367, 1368}) do
	local task = a[questId] or h[questId]
	assert(task.manualChoice, ("clan choice %d must never be auto-accepted"):format(questId))
end
-- Sequential chains.
local chains = {
	{a, {1437, 1465, 1438, 1439, 1440}}, {a, {1453, 1458, 1459, 1466, 1467}}, {a, {1454, 1455, 1456, 1457}},
	{a, {261, 1052}}, {h, {1431, 1432, 1433, 1435, 1436}}, {h, {1480, 1481, 1482, 1484, 1488}},
	{h, {1365, 1366}}, {h, {5381, 5581}}, {a, {5741, 6027}}, {h, {5741, 6027}},
	{a, {1369, 1371, 1375, 1381}}, {a, {1370, 1373, 1374, 1380}},
}
for _, chain in ipairs(chains) do
	local tasks, ids = chain[1], chain[2]
	for index = 2, #ids do
		local previous = tasks[ids[index]].prerequisiteQuestIds
		assert(previous and previous[1] == ids[index - 1] or (ids[index] == 1454 and previous[1] == 1453),
			("quest %d should follow %d"):format(ids[index], ids[index - 1]))
	end
end
assert(a[1454].prerequisiteQuestIds[1] == 1453, "the Karnitol chain starts after Reclaimers' Business")
-- Breadcrumb, active-parent and item-use details.
assert(a[6141].supersededByQuestIds[1] == 261 and not a[261].prerequisiteQuestIds,
	"Brother Anton is a breadcrumb for Down the Scarlet Path, not its prerequisite")
assert(h[5421].activeParentQuestIds[1] == 5386, "Fish in a Bucket is only offered during Catch of the Day")
local items = {[1435] = 6436, [5381] = 14523, [5581] = 14547, [5561] = 13892, [6134] = 15848}
for questId, itemId in pairs(items) do
	local task = h[questId] or a[questId]
	assert(task.useItemId == itemId and task.objectiveWaypoint, ("quest %d should use item %d at its objective"):format(questId, itemId))
end
assert(h[1480].startItemId == 20310 and h[1480].pickupHint, "The Corrupter starts from the Flayed Demon Skin")
-- Flight paths.
assert(steps[1].flightPaths[1].id == "Nijel's Point" and steps[1].waypoints[1].flightPathId == "Nijel's Point",
	"the Alliance route teaches the Nijel's Point flight path")
assert(steps[4].flightPaths[1].id == "Shadowprey Village" and steps[4].waypoints[1].flightPathId == "Shadowprey Village",
	"the Horde route teaches the Shadowprey Village flight path")

-- A required task must never wait on an optional lead-in, or it would hold its step forever.
for faction, tasks in pairs(tasksByFaction) do
	for questId, task in pairs(tasks) do
		if not task.optional then
			for _, previous in ipairs(task.prerequisiteQuestIds or {}) do
				assert(not tasks[previous].optional,
					("%s quest %d is required but waits on optional quest %d"):format(faction, questId, previous))
			end
		end
	end
end

print("PASS: Desolace coverage, chains, faction steps and waypoints")
