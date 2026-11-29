-- /aq report gives the text a bug report needs: character, guide step, position, the arrow's reasoning (as
-- /aq arrow) and the quest log with each objective's progress. /aq arrow still prints the same lines.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.4397, 0.3963 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Westfall" end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitFactionGroup = function() return "Alliance" end
UnitLevel = function() return 11 end
GetRealZoneText = function() return "Westfall" end
GetSubZoneText = function() return "Saldean's Farm" end
GetBindLocation = function() return "Thelsamar" end
GetAddOnMetadata = function() return "1.0" end
local log = {{"Westfall Stew", 38, nil}}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(index) return log[index][1], 13, nil, 0, nil, nil, log[index][3], nil, log[index][2] end
local objectives = {{"Stringy Vulture Meat: 3/3", "item", true}, {"Murloc Eye: 0/3", "item", false}}
GetNumQuestLeaderBoards = function() return #objectives end
local unpack = unpack or table.unpack
GetQuestLogLeaderBoard = function(objective) return unpack(objectives[objective]) end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}, autoWaypoint = true}

local function place(text, x, y) return {continent = 2, mapZone = "Westfall", text = text, x = x, y = y} end
state.activeGuideId, state.activeGuide = "eastern_kingdoms", {steps = {
	{zone = "Westfall: Saldean's and Furlbrow's Farms", minLevel = 10, maxLevel = 16, questIds = {38}, tasks = {
		{questId = 38, text = "Westfall Stew (38)", minLevel = 9, pickupWaypoint = place("Salma Saldean", 56.42, 30.52),
			objectiveWaypoints = {{objectiveText = "Murloc Eye", waypoint = place("Murlocs", 47.38, 9.94)}},
			turninWaypoint = place("Salma Saldean", 56.42, 30.52)}}},
}}
state.currentStep = 1

local text = table.concat(addon.Report.buildLines(), "\n")
local function has(fragment, message)
	assert(text:find(fragment, 1, true), message .. "\n" .. text)
end
has("Character: Alliance Dwarf HUNTER, level 11", "the character is named")
has("Guide: eastern_kingdoms, step 1 of 1: Westfall: Saldean's and Furlbrow's Farms (levels 10-16)", "the step is named")
has("Position: Westfall / Saldean's Farm, 43.97, 39.63", "the position has zone, subzone and map coordinates")
has("Hearthstone: Thelsamar", "the bind location is there")
has("Arrow: step 1", "the arrow's reasoning follows")
has("  > Murlocs", "with the destination it picks, without chat colours")
has("  Westfall Stew (38), level 13", "the quest log lists the quest with its id")
has("    - Stringy Vulture Meat: 3/3 (done)", "and each objective, done or not")
has("    - Murloc Eye: 0/3", "and each objective, done or not")

-- /aq arrow prints the same reasoning to the chat.
local printed = {}
addon.Print = function(_, line) printed[#printed + 1] = line end
addon:ExplainArrow()
assert(printed[1] and printed[1]:find("Arrow: step 1", 1, true), "/aq arrow still starts with the step")
assert(printed[2]:find("|cff67d391>|r", 1, true) and text:find(printed[2]:gsub("|c%x+(.-)|r", "%1"), 1, true),
	"and its lines are the report's, coloured in the chat")

print("PASS: /aq report has the character, step, position, arrow and quest log")
