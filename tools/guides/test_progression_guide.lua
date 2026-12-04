-- The progression guide follows mod-individual-progression's stages: each step holds the quests that a
-- stage needs, notes the boss that moves the character on, and points to the raid entrance.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local guide = assert(addon.guides.progression, "the progression guide is registered")
assert(guide.order == 200 and guide.title:find("Progression", 1, true), "it is listed after the dungeon guides")
local stages = {}
for index, step in ipairs(guide.steps) do
	local stage = tonumber(step.zone:match("^Progression (%d+):"))
	assert(stage, "step " .. index .. " names its progression stage")
	assert(type(step.tasks[1]) == "string", step.zone .. " starts with what moves you to the stage")
	local tasks = {}
	for _, task in ipairs(step.tasks) do
		if type(task) == "table" then tasks[task.questId] = task end
	end
	stages[stage] = {step = step, tasks = tasks}
end
local function required(stage, questId)
	local task = stages[stage].tasks[questId]
	assert(task and not task.optional, ("stage %d should require quest %d"):format(stage, questId))
	assert(task.turninWaypoint, ("quest %d needs a turn-in waypoint"):format(questId))
	return task
end
required(1, 7848)                  -- Attunement to the Core
required(2, 6502) required(2, 6602) -- Drakefire Amulet (Alliance), Blood of the Black Dragon Champion (Horde)
required(3, 7761)                  -- Blackhand's Command
required(4, 108743)                -- Simply Bang a Gong! (the module's way to open the gates)
assert(stages[4].tasks[8743].optional and stages[4].tasks[8286].optional, "the Scarab Lord chain is optional")
required(5, 108744)                -- Chaos and Destruction
required(7, 9153) required(7, 9260) required(7, 9263) -- the Scourge Invasion
required(8, 10259)                 -- Into the Breach opens the Dark Portal
required(9, 9837)                  -- Return to Khadgar (the Master's Key)
assert(stages[2].tasks[6502].races[1] == "Human" and stages[2].tasks[6602].races[1] == "Orc",
	"each faction sees its own Onyxia chain")
-- The Naxxramas 40 entrance is the module's teleporter in Eastern Plaguelands, not Naxxramas in Northrend.
local naxx = stages[7].step.waypoints[1]
assert(naxx.mapZone == "Eastern Plaguelands" and naxx.continent == 2, "Naxxramas 40 is entered in Eastern Plaguelands")
assert(stages[6].step.autoAdvance and stages[13].step.autoAdvance and not stages[7].step.autoAdvance,
	"the boss-only stages (C'Thun, Kil'jaeden) yield to the next stage with quests")
-- Only the next stage's step is open: a level 60 at stage 0 was sent to stage 7, whose Scourge Invasion quests need
-- nothing before them, among a later stage's mobs.
addon.state.db = {questLevelLead = 3, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 60 end
GetRealZoneText = function() return "Ironforge" end
GetNumQuestLogEntries = function() return 0, 0 end
GetQuestLogTitle = function() return nil end
local stage = 0
addon.ProgressionTab.getStage = function() return stage end
addon.state.activeGuideId, addon.state.activeGuide = "progression", guide
addon.state.currentStep = 1
local current = addon.Steps.findCurrentStep()
assert(current and current.zone:find("^Progression 1:"), "stage 0: Molten Core, not " .. tostring(current and current.zone))
assert(not addon.Steps.stepIsAvailable(stages[7].step), "stage 7 is not open at stage 0")
stage = 6
assert(addon.Steps.stepIsAvailable(stages[7].step), "at stage 6 the Scourge Invasion is next")
assert(not addon.Steps.stepIsAvailable(stages[1].step), "a stage passed is closed")
-- Nor are a closed stage's quests offered from the open one: in Ironforge at stage 0 the arrow went to the Argent
-- Recruiter for Light's Hope Chapel, a stage 7 quest.
stage = 0
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.214, 0.785 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Ironforge" end
local offered = {}
for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints(stages[1].step)) do
	offered[#offered + 1] = entry.waypoint.title or entry.waypoint.text
end
local all = table.concat(offered, "\n")
assert(not all:find("Light's Hope Chapel", 1, true), "no stage 7 quest at stage 0:\n" .. all)
-- Only the boss left: the raid's entrance. With Attunement to the Core done the arrow never went to Molten Core.
addon.state.db.completedQuests[7848] = true
local toRaid = {}
for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints(stages[1].step)) do
	toRaid[#toRaid + 1] = entry.waypoint.title or entry.waypoint.text
end
assert(table.concat(toRaid, "|"):find("Molten Core entrance - Molten Core", 1, true),
	"the entrance to Molten Core: " .. table.concat(toRaid, "|"))
print("PASS: the progression guide follows mod-individual-progression's stages")
