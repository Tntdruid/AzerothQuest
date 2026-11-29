-- One selectable guide per classic leveling dungeon: a single step entered by the instance zone name,
-- entrance waypoints for anything inside, faction gates from the quest givers, and a selector order
-- that lists the leveling guides first and the dungeons after them by level.
local root = arg[1] or "."
LibStub = function(library)
	if library == "AceAddon-3.0" then return {NewAddon = function() return {} end} end
	return {}
end
dofile(root .. "/tools/load_addon.lua")(root)
for line in io.lines(root .. "/AzerothQuest.toc") do
	local guideFile = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if guideFile then assert(loadfile(root .. "/" .. guideFile))() end
end
local addon = AzerothQuest

local order = {
	{"dungeon_wailing_caverns", "Wailing Caverns", "both"}, {"dungeon_the_deadmines", "The Deadmines", "alliance"},
	{"dungeon_shadowfang_keep", "Shadowfang Keep", "horde"}, {"dungeon_blackfathom_deeps", "Blackfathom Deeps", "both"},
	{"dungeon_the_stockade", "The Stockade", "alliance"}, {"dungeon_gnomeregan", "Gnomeregan", "both"},
	{"dungeon_razorfen_kraul", "Razorfen Kraul", "both"}, {"dungeon_scarlet_monastery", "Scarlet Monastery", "both"},
	{"dungeon_razorfen_downs", "Razorfen Downs", "both"}, {"dungeon_uldaman", "Uldaman", "both"},
	{"dungeon_zul_farrak", "Zul'Farrak", "both"}, {"dungeon_maraudon", "Maraudon", "both"},
}
local alliance = {Human = true, Dwarf = true, Gnome = true, NightElf = true, Draenei = true}
local function factionOf(races)
	if not races then return "both" end
	return alliance[races[1]] and "alliance" or "horde"
end

-- Quests tracked by the leveling guides stay there.
local leveling = {}
for guideId, guide in pairs(addon.guides) do
	if not guideId:match("^dungeon_") then
		for _, step in ipairs(guide.steps) do
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and task.questId then leveling[task.questId] = true end
			end
		end
	end
end

local tasks, seen = {}, {}
for index, entry in ipairs(order) do
	local guideId, zone, faction = entry[1], entry[2], entry[3]
	local guide = assert(addon.guides[guideId], guideId .. " should be registered")
	assert(guide.order == 100 + index and guide.title:find("^Dungeon: " .. zone:gsub("%p", "%%%0") .. " %(%d+%-%d+%)$"),
		guideId .. " should be titled by dungeon and level range and ordered by level")
	assert(factionOf(guide.races) == faction, ("%s should be shown to %s"):format(zone, faction))
	assert(#guide.steps == 1, guideId .. " should have a single step")
	local step = guide.steps[1]
	assert(step.zone == zone and not step.races, zone .. ": the step is entered by the instance zone name")
	local entrance = step.waypoints[1]
	assert(entrance.text == zone .. " entrance" and entrance.mapZone ~= zone, zone .. " should mark its outdoor entrance")
	local gated = {}
	for _, questId in ipairs(step.questIds) do gated[questId] = true end
	for _, task in ipairs(step.tasks) do
		assert(type(task) == "table" and gated[task.questId], zone .. ": quest missing from questIds")
		assert(not seen[task.questId], ("quest %d appears in two dungeon guides"):format(task.questId))
		assert(not leveling[task.questId], ("quest %d is already tracked by a leveling guide"):format(task.questId))
		assert(task.pickupWaypoint and task.turninWaypoint, ("quest %d needs pickup and turn-in waypoints"):format(task.questId))
		seen[task.questId] = zone
		tasks[task.questId] = task
	end
end

-- Verified exclusions: no starter, <UNUSED>, repeatable, or an alternate Sparklematic variant.
for _, questId in ipairs({999, 1500, 3366, 2971, 1005, 1006, 2953, 4601, 4602, 4603, 4604, 4605, 4606}) do
	assert(not seen[questId], ("excluded quest %d should not be in a dungeon guide"):format(questId))
end
assert(seen[214] == "The Deadmines" and seen[166] == "The Deadmines" and seen[378] == "The Stockade",
	"the dungeon quests removed from the leveling routes live in their dungeon guides")

-- Givers inside the instance point to the entrance.
assert(tasks[1198].turninWaypoint.text == "Blackfathom Deeps entrance" and tasks[1198].notice:find("inside", 1, true),
	"Argent Guard Thaelrid is inside Blackfathom Deeps")
assert(tasks[3523].pickupWaypoint.text == "Razorfen Downs entrance", "Belnistrasz starts Scourge of the Downs inside")
assert(tasks[166].objectiveWaypoint.text == "The Deadmines entrance", "VanCleef is reached through the entrance")

-- Faction gates from the givers.
assert(factionOf(tasks[2283].races) == "horde" and factionOf(tasks[3375].races) == "alliance", "city givers gate their quests")
assert(factionOf(tasks[2947].races) == "alliance" and factionOf(tasks[2949].races) == "horde",
	"each Return of the Ring has its faction")
assert(factionOf(tasks[1486].races) == "both" and factionOf(tasks[2864].races) == "both", "neutral givers serve both factions")

-- Lead-ins that no other guide tracks are included, optional and explained. (Test of Lore 1159 moved to
-- the Thousand Needles route with Dorn Plainstalker's tests, Consult Master Gadrin 2935 to the Hinterlands.)
for _, questId in ipairs({880, 3520}) do
	assert(tasks[questId] and tasks[questId].optional and tasks[questId].notice:find("Lead-in", 1, true),
		("lead-in %d should be an optional task"):format(questId))
end
assert(tasks[1489].prerequisiteQuestIds[1] == 880 and tasks[2936].prerequisiteQuestIds[1] == 2935,
	"dungeon quests keep their server prerequisites")

-- The selector lists the leveling guides first, then the dungeons by level, for the player's faction.
local function listFor(race)
	UnitRace = function() return race, race end
	local ids, positions = addon:GetGuideIds(), {}
	for position, guideId in ipairs(ids) do positions[guideId] = position end
	return ids, positions
end
local ids, positions = listFor("Gnome")
assert(ids[1] == "eastern_kingdoms" or ids[1] == "kalimdor" or ids[1] == "northrend", "leveling guides come first")
assert(positions.dungeon_wailing_caverns < positions.dungeon_gnomeregan
	and positions.dungeon_gnomeregan < positions.dungeon_maraudon, "dungeon guides are listed by level")
assert(positions.dungeon_the_stockade and not positions.dungeon_shadowfang_keep,
	"Alliance sees The Stockade but not the Horde-only Shadowfang Keep")
ids, positions = listFor("Tauren")
assert(positions.dungeon_shadowfang_keep and not positions.dungeon_the_stockade and not positions.dungeon_the_deadmines,
	"Horde sees Shadowfang Keep but not the Alliance-only Stockade and Deadmines")

-- Inside a dungeon its guide selects the dungeon step.
GetNumQuestLogEntries = function() return 0 end
GetQuestLogTitle = function() return nil end
UnitClass = function() return "Warrior", "WARRIOR" end
for _, case in ipairs({{"Gnome", 28, "dungeon_gnomeregan"}, {"Orc", 40, "dungeon_uldaman"}}) do
	UnitRace = function() return case[1], case[1] end
	UnitLevel = function() return case[2] end
	local guide = addon.guides[case[3]]
	GetRealZoneText = function() return guide.steps[1].zone end
	addon.state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {},
		guideSteps = {}, knownFlightPaths = {}}
	addon.state.activeGuideId, addon.state.activeGuide, addon.state.currentStep = case[3], guide, 1
	assert(addon.Steps.findCurrentStep() == guide.steps[1], case[3] .. " should select its dungeon step")
end

print("PASS: one guide per classic leveling dungeon with entrances, faction gates and selector order")
