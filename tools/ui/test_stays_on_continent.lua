-- The Eastern Kingdoms guide keeps to its continent: quests sending the player to Kalimdor (Akiris by the Bundle to
-- Theramore, Cortello's Riddle to Dustwallow Marsh) made too much trouble and are left out. Ghostlands, on a map of
-- its own, stays.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()
-- After the Plaguelands the guide continues with Kalimdor's steps from level 47 (continuesInto): a level 56 had
-- done Eastern Kingdoms, its last quests at 57, and the arrow had nothing. Those steps are the Kalimdor guide's own.
local kalimdorSteps, continued = {}, {}
for index = 1, addon.guides.kalimdor.ownStepCount do kalimdorSteps[addon.guides.kalimdor.steps[index]] = true end
-- Quests going to Kalimdor stay where a quest of the guide (in Kalimdor, after the boat) waits for them: Loramus in
-- Azshara waits for The Demon Hunter from the Blasted Lands.
local neededThere = {}
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		for _, questId in ipairs(type(task) == "table" and task.prerequisiteQuestIds or {}) do neededThere[questId] = true end
	end
end
local found = {}
for index, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	if kalimdorSteps[step.sourceStep or step] then
		continued[step.zone] = true
		assert(step.minLevel >= 47, step.zone .. " is from level 47")
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId then
				assert(not addon.guides.eastern_kingdoms.droppedQuestIds[task.questId],
					task.text .. " is in a continued step, not one to abandon")
			end
		end
	else
		assert(not next(continued), "the continued steps come after the guide's own: " .. tostring(step.zone))
	end
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId then
			found[task.questId] = true
			for _, key in ipairs({"pickupWaypoint", "objectiveWaypoint", "turninWaypoint"}) do
				assert(kalimdorSteps[step.sourceStep or step] or neededThere[task.questId]
					or not (task[key] and task[key].continent == 1), task.text .. " goes to Kalimdor")
			end
		end
	end
	for _, questId in ipairs(step.questIds or {}) do
		assert(questId ~= 623 and questId ~= 625, "dropped quests leave the step's quest list too")
	end
end
assert(not found[623] and not found[625] and not found[4787], "Akiris by the Bundle, Cortello's Riddle (625), The Ancient Egg")
assert(found[9170], "Ghostlands quests stay")
assert(not found[1127] and not found[50] and not found[2964], "quests waiting for a dropped one go too")
-- An OOX of Your Own waits for the Kalimdor OOX rescues: the Horde has them all in its continued steps (Rescue OOX-22/FE
-- at Camp Mojache), the Alliance not, so it stays out of the Alliance's steps.
local ooxFor = {}
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 3721 then
			ooxFor[addon.RACE_FACTIONS[step.races[1]]] = true
		end
	end
end
assert(not ooxFor.Alliance and ooxFor.Horde, "An OOX of Your Own only where all three rescues are")
assert(found[836], "Rescue OOX-09/HL! in the Hinterlands stays")
assert(not found[735] and not found[737], "The Star, the Hand and the Heart: Dagun is summoned in Dustwallow Marsh")
assert(found[3385] and not found[3402], "The Undermarket stays; its follow-up to Vizzklick in Tanaris goes")
-- Given in Ironforge with no waypoint for its objectives, but its jars are filled on oozes in Felwood (QUEST_OBJECTIVE_CONTINENTS).
assert(not found[4512] and not found[4513], "A Little Slime Goes a Long Way goes")
assert(addon.guides.eastern_kingdoms.droppedQuestIds[4512], "and counts as dropped, so the tracker says to abandon it")
for _, zone in ipairs({"Un'Goro Crater: Marshal's Refuge", "Felwood: Jaedenar and Timbermaw Hold",
	"Winterspring: Everlook", "Silithus: Cenarion Hold"}) do
	assert(continued[zone], zone .. " continues the guide")
end
assert(not continued["Feralas: Feathermoon Stronghold"], "Feralas, from 40, does not")
-- The Kalimdor guide is not touched.
local kalimdor = 0
for _, step in ipairs(addon.guides.kalimdor.steps) do kalimdor = kalimdor + #(step.tasks or {}) end
assert(kalimdor > 100, "the Kalimdor guide keeps its quests")
print("PASS: the Eastern Kingdoms guide leaves out quests that go to Kalimdor")
