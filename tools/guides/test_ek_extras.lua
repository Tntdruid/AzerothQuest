-- Eastern Kingdoms quests a full audit found missing after the zones were built go into the steps they
-- belong to (Guides/EasternKingdomsExtras.lua, addon:AddTasksToStep).
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local function stepOf(questId)
	for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId == questId then
				return step, task
			end
		end
	end
end
local expected = {
	[5261] = "Northshire Valley", [3361] = "Dun Morogh: Coldridge Valley", [3365] = "Dun Morogh: Coldridge Valley",
	[590] = "Tirisfal Glades: Brill and the Scarlet camps", [10068] = "Eversong Woods: Sunstrider Isle",
	[8345] = "Eversong Woods: Sunstrider Isle", [8350] = "Eversong Woods: Falconwing and Fairbreeze",
	[9627] = "Ghostlands: Tranquillien", [1116] = "Stranglethorn Vale: Booty Bay",
	-- Kravel Koalbeard's errands go from Booty Bay to the Mirage Raceway and back.
	[1117] = "Stranglethorn Vale: Booty Bay", [1118] = "Stranglethorn Vale: Booty Bay",
	[1119] = "Stranglethorn Vale: Booty Bay", [1120] = "Stranglethorn Vale: Booty Bay",
	[1121] = "Stranglethorn Vale: Booty Bay", [1122] = "Stranglethorn Vale: Booty Bay",
	[3721] = "Stranglethorn Vale: Bloodsail Buccaneers", [2932] = "Stranglethorn Vale: Bloodsail Buccaneers",
}
for questId, zone in pairs(expected) do
	local step = stepOf(questId)
	assert(step and step.zone == zone, ("quest %d belongs in %s"):format(questId, zone))
	local listed = false
	for _, id in ipairs(step.questIds) do listed = listed or id == questId end
	assert(listed, ("quest %d is in its step's questIds"):format(questId))
end
local _, solanian = stepOf(10068)
assert(solanian.classes and solanian.classes[1] == "MAGE", "Well Watcher Solanian's breadcrumbs are one per class")
-- Dungeon chains stay out (Scholomance in Western Plaguelands, Uldaman's reagent runs).
for _, questId in ipairs({5533, 838, 2501, 2203}) do
	assert(not stepOf(questId), ("quest %d is a dungeon chain and stays out"):format(questId))
end
assert(not pcall(addon.AddTasksToStep, addon, "eastern_kingdoms", "No Such Zone", "Horde", {}),
	"a step that is not there fails loudly")
print("PASS: Eastern Kingdoms stragglers are in their steps")
