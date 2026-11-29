-- The Barrens coverage for the Horde (levels 10-30), from the live server's quests in the zone. Every
-- startable Horde or neutral quest is in one Barrens step; In Nightmares (3370) is the Alliance version.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local expected = {860, 886, 6361, 6362, 6363, 6364, 6365, 6384, 6385, 6386, 1492, 844, 871, 845, 869, 855, 5041, 848, 853, 867, 872, 903, 3301, 850, 875, 881, 905, 851, 852, 4021, 887, 890, 892, 894, 900, 901, 902, 3921, 819, 821, 3922, 888, 895, 858, 863, 896, 3923, 3924, 891, 898, 1069, 3261, 882, 907, 6541, 876, 899, 913, 1060, 4921, 6382, 878, 5052, 868, 883, 884, 893, 897, 879, 885, 906, 3513, 3514, 843, 3369, 846, 849, 874, 873, 1153, 857, 1145, 3281}
local found, steps = {}, 0
for _, step in ipairs(addon.guides.kalimdor.steps) do
	if (step.zone or ""):find("^The Barrens") then
		steps = steps + 1
		assert(step.races and step.races[1] == "Orc", "Barrens steps are for the Horde: " .. step.zone)
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				assert(not found[task.questId], ("quest %d is in two Barrens steps"):format(task.questId))
				found[task.questId] = true
			end
		end
	end
end
assert(steps == 4, "four Barrens steps: Crossroads, Ratchet, Camp Taurajo, the south")
for _, questId in ipairs(expected) do
	assert(found[questId], ("the Barrens route lacks quest %d"):format(questId))
end
print(("PASS: The Barrens covers %d Horde quests in four steps"):format(#expected))
