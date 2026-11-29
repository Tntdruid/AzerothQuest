-- Teldrassil, played with a night elf: Iverron's chain was missing from Shadowglen, Dolanaar Delivery was taken
-- before the Shadowglen quests were done, the Crown of the Earth phials pointed to Dolanaar's moonwell, Mist (a cub
-- walked home, no fight) waited for the level lead, and Lady Sathrah has two spawn spots.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 2, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
addon:FinalizeGuides()

local function find(questId)
	for index, step in ipairs(addon.guides.kalimdor.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId == questId then return task, step, index end
		end
	end
end

local shadowglen = select(2, find(458))
for _, questId in ipairs({4495, 3519, 3521, 3522, 2159}) do
	assert(select(2, find(questId)) == shadowglen, questId .. " is a Shadowglen quest")
end
local delivery = find(2159)
assert(delivery.prerequisiteQuestIds and delivery.prerequisiteQuestIds[1] == 921,
	"Dolanaar Delivery waits for the last Shadowglen quest")
assert(find(929).objectiveWaypoint.text == "Starbreeze Moonwell", "the Jade Phial at Starbreeze")
assert(find(933).objectiveWaypoint.text == "Pools of Arlithrien Moonwell", "the Tourmaline Phial at Arlithrien")
assert(find(7383).objectiveWaypoint.text == "Oracle Glade Moonwell", "the Amethyst Phial at the Oracle Glade")
assert(find(938).minLevel == 7, "Mist keeps the server's level 7, got " .. tostring(find(938).minLevel))
assert(find(930).notice and find(486).notice, "The Glowing Fruit and Ursal the Mauler say to bring a friend")
local tears = find(2518)
assert(#tears.objectiveWaypoints == 2, "both of Lady Sathrah's spots")
print("PASS: Teldrassil's missing quests, moonwells and Lady Sathrah's spots")
