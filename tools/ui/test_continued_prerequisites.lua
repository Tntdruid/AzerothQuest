-- A guide that continues into another takes that guide's steps from a level, and the earlier steps with the quests
-- those need first. Kalimdor took Duskwood's level 20 step from 18 but not the level 17 one with Raven Hill and The
-- Hermit, so Jitters' Growling Gut and Supplies from Darkshire never opened and the whole step was left.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)%s*$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
AzerothQuest.state.db = {questLevelLead = 3}
AzerothQuest:FinalizeGuides()

for _, guideId in ipairs({"kalimdor", "eastern_kingdoms"}) do
	local guide = AzerothQuest.guides[guideId]
	local other = AzerothQuest.guides[guide.continuesInto.guide]
	local otherQuests, have = {}, {}
	for index = 1, other.ownStepCount do
		for _, task in ipairs(other.steps[index].tasks or {}) do
			if type(task) == "table" and task.questId then otherQuests[task.questId] = true end
		end
	end
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId then have[task.questId] = true end
		end
	end
	-- Every prerequisite the other guide has is there too, for the quests taken from it.
	for index = guide.ownStepCount + 1, #guide.steps do
		for _, task in ipairs(guide.steps[index].tasks or {}) do
			for _, prerequisite in ipairs(type(task) == "table" and task.prerequisiteQuestIds or {}) do
				assert(have[prerequisite] or not otherQuests[prerequisite], ("%s: %s needs quest %d, which %s has"):format(
					guideId, task.text or "?", prerequisite, other.id or guide.continuesInto.guide))
			end
		end
	end
end
local kalimdor = {}
for _, step in ipairs(AzerothQuest.guides.kalimdor.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId then kalimdor[task.questId] = true end
	end
end
assert(kalimdor[163] and kalimdor[165], "Raven Hill and The Hermit come with Duskwood's quests")
-- Pulled in for its quests, the earlier step opens from the level the guide continues at: a level 16 Night Elf was sent
-- to Redridge for the Elwynn errands.
for index = AzerothQuest.guides.kalimdor.ownStepCount + 1, #AzerothQuest.guides.kalimdor.steps do
	local step = AzerothQuest.guides.kalimdor.steps[index]
	assert(step.minLevel >= 18, step.zone .. " opens from 18 in the Kalimdor guide")
	if step.sourceStep then
		assert(step.sourceStep.minLevel < 18 and step.tasks == step.sourceStep.tasks, "a view of the step, sharing its tasks")
	end
end

-- Quests Eastern Kingdoms leaves out for going to Kalimdor come back where a quest after the boat waits for them, in
-- both guides (they share the step), and only for the faction that has what they wait for.
local function questsOf(guideId, faction)
	local found = {}
	for _, step in ipairs(AzerothQuest.guides[guideId].steps) do
		local stepFaction = step.races and AzerothQuest.RACE_FACTIONS[step.races[1]]
		if not faction or not stepFaction or stepFaction == faction then
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and task.questId then found[task.questId] = true end
			end
		end
	end
	return found
end
local ekAlliance, ekHorde, kalimdorAlliance = questsOf("eastern_kingdoms", "Alliance"), questsOf("eastern_kingdoms", "Horde"),
	questsOf("kalimdor", "Alliance")
assert(ekAlliance[4808] and kalimdorAlliance[4808], "Felnok Steelspring (Burning Steppes) for Chillwind Horns in Winterspring")
assert(not AzerothQuest.guides.eastern_kingdoms.droppedQuestIds[4808], "and no longer one to abandon")
-- Not The Demon Hunter, from the Blasted Lands at 45 to Azshara before the guide crosses at 47, nor the Fragments of
-- the Past chain, from the Plaguelands back to Azshara after the guide has done Winterspring.
assert(not ekAlliance[2744] and not kalimdorAlliance[2744], "The Demon Hunter stays out")
assert(not ekAlliance[5246] and not ekAlliance[5248], "Fragments of the Past stays out")
assert(ekHorde[3721] and not ekAlliance[3721], "An OOX of Your Own only for the Horde, who has all three rescues")
-- Missing links added: Arcane Runes for Return to Tymor, Return to the Blasted Lands for Uniting the Shattered Amulet.
assert(kalimdorAlliance[3449] and kalimdorAlliance[3461] and ekAlliance[3449], "Arcane Runes and Return to Tymor")
assert(kalimdor[3626] and questsOf("eastern_kingdoms")[3626], "Return to the Blasted Lands")
print("PASS: a continued guide brings the earlier steps with the quests its steps need first")
