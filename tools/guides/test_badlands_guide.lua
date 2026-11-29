-- Badlands coverage for both factions, from the live server's Badlands quests. Kargath sits on the edge of
-- the Badlands map, so the tools once placed Jarkal Mossmeld and Gorn in Searing Gorge; the game puts them
-- in Badlands, where their quests are local and required. Dreadmaul Rock (3821) and The Rise of the
-- Machines (4062) are given in Kargath but belong to the Burning Steppes chains, so that step has them.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local both = {705, 710, 711, 712, 713, 714, 715, 716, 734, 777, 778, 703, 737, 692}
local alliance = {2500, 719, 720, 718, 733, 732, 717, 779, 738, 739, 708, 723, 724, 725, 726, 762, 727, 735, 706}
local horde = {2258, 1419, 1420, 9439, 782, 793, 795, 728}
local excluded = {
	[2203] = "follows the Uldaman quest Uldaman Reagent Run (dungeon)",

}

local found, tasks = {}, {}
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	if step.zone and step.zone:find("^Badlands") then
		local faction = step.races and step.races[1] == "Human" and "alliance" or "horde"
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				assert(not found[faction .. task.questId], "quest in two Badlands steps: " .. task.questId)
				found[faction .. task.questId], tasks[task.questId] = true, task
			end
		end
	end
end
for _, list in ipairs({{both, "alliance"}, {both, "horde"}, {alliance, "alliance"}, {horde, "horde"}}) do
	for _, questId in ipairs(list[1]) do
		assert(found[list[2] .. questId], ("%s Badlands route lacks quest %d"):format(list[2], questId))
	end
end
for questId, reason in pairs(excluded) do
	assert(not tasks[questId], ("quest %d should stay out (%s)"):format(questId, reason))
end
for _, questId in ipairs({2258, 782}) do
	assert(tasks[questId].pickupWaypoint.mapZone == "Badlands" and not tasks[questId].optional,
		("quest %d is given in Kargath, Badlands"):format(questId))
end
print("PASS: Badlands covers every startable quest for both factions")
