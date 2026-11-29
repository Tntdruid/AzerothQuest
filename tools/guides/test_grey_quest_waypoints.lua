-- Passing through a zone, the arrow must not send the player to pick up grey quests from other steps
-- (a level 29 in Westfall was sent 1000 yards to Captain Sanders' level 16 footlocker). Quests on the
-- current step and quests already in the log keep their waypoints. QuestLevels.lua must know every
-- guide quest for this.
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
local state = addon.state

-- Every guide quest has a level.
for guideId, guide in pairs(addon.guides) do
	for index, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId then
				assert(addon.QUEST_LEVELS[task.questId], ("%s step %d: %s has no level in QuestLevels.lua; rebuild it"):format(
					guideId, index, task.text))
			end
		end
	end
end
assert(addon.QUEST_LEVELS[138] == 16, "Captain Sanders' Hidden Treasure is level 16")

-- Grey as the quest log colours it: more than GetQuestGreenRange() below the player.
local playerLevel = 29
UnitLevel = function() return playerLevel end
GetQuestGreenRange = function() return 8 end
assert(addon.QuestState.isQuestTrivial(138), "a level 16 quest is grey at 29")
playerLevel = 24
assert(not addon.QuestState.isQuestTrivial(138), "a level 16 quest is still green at 24")
addon.QUEST_LEVELS[999999] = -1
playerLevel = 80
assert(not addon.QuestState.isQuestTrivial(999999), "a quest that scales with the player is never grey")
addon.QUEST_LEVELS[999999] = nil

-- The arrow: a Wetlands step is current while the player passes through Westfall.
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
GetRealZoneText = function() return "Westfall" end
local questLog = {}
GetNumQuestLogEntries = function() return #questLog end
GetQuestLogTitle = function(index)
	local entry = questLog[index]
	return entry.title, 16, nil, 0, nil, nil, nil, nil, entry.questId
end
state.db = {completedQuests = {[136] = true}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {},
	guideSteps = {}, knownFlightPaths = {}}
local footlocker = {continent = 2, mapZone = "Westfall", text = "Captain's Footlocker", x = 25.91, y = 47.75}
local barrel = {continent = 2, mapZone = "Westfall", text = "Broken Barrel", x = 40.52, y = 47.79}
local westfallStep = {zone = "Westfall", minLevel = 10, maxLevel = 20, questIds = {138}, tasks = {
	{questId = 138, text = "Captain Sanders' Hidden Treasure: barrel (138)", prerequisiteQuestIds = {136},
		pickupWaypoint = footlocker, turninWaypoint = barrel},
}}
local wetlandsStep = {zone = "Wetlands", minLevel = 25, maxLevel = 30, questIds = {}, tasks = {}}
state.activeGuide = {steps = {wetlandsStep, westfallStep}}
state.activeGuideId = "test"
local collect = addon.Waypoints.collectActionableWaypoints

playerLevel = 29
assert(#collect(wetlandsStep) == 0, "a grey pickup from another step should not get the arrow")
playerLevel = 18
assert(#collect(wetlandsStep) == 1, "the same pickup is worth the detour while it is not grey")
playerLevel = 29
questLog = {{title = "Captain Sanders' Hidden Treasure", questId = 138}}
assert(#collect(wetlandsStep) == 1, "a grey quest already in the log keeps its waypoint")
questLog = {}
assert(#collect(westfallStep) == 1, "a grey pickup on the current step keeps its waypoint")

print("PASS: grey quests from other steps do not pull the arrow while passing through")
