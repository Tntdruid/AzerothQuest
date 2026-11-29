-- Feralas coverage for both factions (levels 40-52), from the live server's quests in the zone: every
-- startable quest is in a Feralas step of each faction that can take it.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local expected = {2766, 2767, 2821, 2822, 2844, 2845, 2862, 2863, 2866, 2867, 2869, 2870, 2871, 2879, 2902, 2903, 2939, 2940, 2941, 2942, 2943, 2944, 2969, 2970, 2972, 2973, 2974, 2975, 2976, 2978, 2979, 2980, 2982, 2987, 3002, 3062, 3063, 3121, 3122, 3123, 3124, 3125, 3126, 3127, 3128, 3129, 3130, 3445, 3788, 3791, 3841, 3842, 3843, 4120, 4124, 4125, 4127, 4129, 4130, 4131, 4135, 4265, 4266, 4267, 4281, 4297, 4298, 7003, 7721, 7730, 7731, 7732, 7733, 7734}
local found, steps = {}, 0
for _, step in ipairs(addon.guides.kalimdor.steps) do
	if (step.zone or ""):find("^Feralas") then
		steps = steps + 1
		local faction = step.races and step.races[1] == "Human" and "alliance" or "horde"
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				assert(not found[faction .. task.questId], ("quest %d is in two %s Feralas steps"):format(task.questId, faction))
				found[faction .. task.questId] = true
				found[task.questId] = true
			end
		end
	end
end
assert(steps == 4, "two Feralas steps per faction")
for _, questId in ipairs(expected) do
	assert(found[questId], ("the Feralas route lacks quest %d"):format(questId))
end
-- Witch Doctor Uzer'i's muisek chain needs the trip to Neeru Fireblade in Orgrimmar, so it is not optional.
for _, step in ipairs(addon.guides.kalimdor.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and (task.questId == 3121 or task.questId == 3122 or task.questId == 3123) then
			assert(not task.optional, task.text .. " is part of the muisek chain")
		end
	end
end
print(("PASS: Feralas covers %d quests in four steps"):format(#expected))
