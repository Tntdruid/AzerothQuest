-- At 46 in the Badlands the step only had Tremors of the Earth left (level 50, above the lead), and the arrow went
-- there, to Garek, while Badlands Reagent Run II (level 44, Uldaman's guide) could be done now in the same zone.
-- A quest that can be done now in this zone comes before a quest above the lead; that comes before other zones.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 3, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
addon:FinalizeGuides()
addon.state.activeGuide = addon.guides.eastern_kingdoms
addon.state.activeGuideId = "eastern_kingdoms"
UnitLevel = function() return 46 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Badlands" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.6185, 0.5409 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Badlands" end
GetNumQuestLeaderBoards = function() return 1 end

local log
local function setLog(entries)
	log = entries
	GetNumQuestLogEntries = function() return #log end
	GetQuestLogTitle = function(i) return log[i][1], 50, nil, 0, nil, nil, nil, nil, log[i][2] end
	GetQuestLogLeaderBoard = function(_, i) return log[i][3], "item", false end
	addon.QuestState.invalidateFrameCache()
end
-- The Badlands' other quests are done, as the player's were.
for _, guide in pairs(addon.guides) do
	for _, guideStep in ipairs(guide.steps) do
		for _, task in ipairs(guideStep.tasks or {}) do
			if type(task) == "table" and task.questId and task.questId ~= 717 and task.questId ~= 2501 and task.questId ~= 779 then
				for _, key in ipairs({"pickupWaypoint", "objectiveWaypoint", "turninWaypoint"}) do
					if task[key] and task[key].mapZone == "Badlands" then
						addon.state.db.completedQuests[task.questId] = true
					end
				end
			end
		end
	end
end
local tremors
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 717 then tremors = task end
	end
end
assert(tremors and tremors.objectiveWaypoints, "Tremors of the Earth points at Blacklash and Hematus")
local step = {zone = "Badlands", tasks = {tremors}}

setLog({{"Tremors of the Earth", 717, "Blacklash's Bindings: 0/1"},
	{"Badlands Reagent Run II", 2501, "Vessel of Dragon's Blood: 0/3"}})
local entries = addon.Waypoints.collectActionableWaypoints(step)
assert(#entries >= 1, "somewhere to go")
for _, entry in ipairs(entries) do
	assert(entry.waypoint.text == "Scalding Whelp", "the whelps first, not " .. tostring(entry.waypoint.text))
end
-- Without a quest to do in this zone: the step's quest above the lead, at the Seal of the Earth, not Garek, once
-- Seal of the Earth is done (its runestones free Blacklash and Hematus); before that, its objectives pull no arrow.
setLog({{"Tremors of the Earth", 717, "Blacklash's Bindings: 0/1"}})
entries = addon.Waypoints.collectActionableWaypoints(step)
for _, entry in ipairs(entries) do
	assert(not entry.waypoint.text:find("Blacklash", 1, true), "Blacklash before Seal of the Earth is done")
end
-- Before it: the nearest pillar whose runestone is missing (at 61.9, 54.1 the Pillar of Opal, 72.3, 66.9), then
-- with all three runestones the seal.
local bags = {}
GetItemCount = function(itemId) return bags[itemId] or 0 end
GetTime = function() return 60 end
GetPlayerMapPosition = function() return 0.6185, 0.5409 end
entries = addon.Waypoints.collectActionableWaypoints(step)
assert(entries[1] and entries[1].waypoint.text:find("Pillar of Opal", 1, true), tostring(entries[1] and entries[1].waypoint.text))
bags[4844] = 1
entries = addon.Waypoints.collectActionableWaypoints(step)
assert(entries[1] and entries[1].waypoint.text:find("Pillar of", 1, true)
	and not entries[1].waypoint.text:find("Opal", 1, true), "Opal found: the next pillar")
bags[4843], bags[4845] = 1, 1
entries = addon.Waypoints.collectActionableWaypoints(step)
assert(entries[1] and entries[1].waypoint.text:find("place the runestones", 1, true), tostring(entries[1] and entries[1].waypoint.text))
GetItemCount = nil
addon.state.db.completedQuests[779] = true
entries = addon.Waypoints.collectActionableWaypoints(step)
assert(#entries >= 1 and entries[1].waypoint.text:find("Seal of the Earth", 1, true),
	"Tremors' summoning place: " .. tostring(entries[1] and entries[1].waypoint.text))
addon.state.db.completedQuests[779] = nil
-- The tracker shows the arrow's quest from Uldaman's guide as a quest of its own, first and with its waypoint, not
-- among the quests "not in the guide"; The Star, the Hand and the Heart, left out (Kalimdor), says so.
setLog({{"The Star, the Hand and the Heart", 735, "Hand of Dagun: 0/1"},
	{"Badlands Reagent Run II", 2501, "Vessel of Dragon's Blood: 0/3"}})
local realDestination = addon.Waypoints.getAutoDestination
addon.Waypoints.getAutoDestination = function() return {questId = 2501} end
local others = addon.Tracker.collectOtherQuestItems(addon.QuestState.scanQuestLog(), {}, true)
addon.Waypoints.getAutoDestination = realDestination
local byTitle = {}
for _, item in ipairs(others) do byTitle[item.detailTitle] = item end
local run = assert(byTitle["Badlands Reagent Run II"], "the reagent run is listed")
assert(run.arrowTarget and run.waypoint and run.waypoint.text == "Scalding Whelp", "with its waypoint, the arrow's quest")
assert(run.text:find("Empty Thaumaturgy Vessel", 1, true), "says how the vessels are filled: " .. run.text)
assert(run.text:find("From Dungeon: Uldaman", 1, true) and run.text:find("Vessel of Dragon's Blood", 1, true), run.text)
local star = assert(byTitle["The Star, the Hand and the Heart"], "the left-out quest is listed")
assert(not star.waypoint and table.concat(star.detailLines or {}, " "):find("Kalimdor", 1, true), "says it is left out")
-- The whelps live north and south of Lethlor Ravine; in the south at 81, 57 the arrow stays south.
GetPlayerMapPosition = function() return 0.813, 0.566 end
GetTime = function() return 50 end
setLog({{"Badlands Reagent Run II", 2501, "Vessel of Dragon's Blood: 2/3"}})
entries = addon.Waypoints.collectActionableWaypoints(step)
assert(entries[1] and entries[1].waypoint.y > 50, "the southern whelps: " .. tostring(entries[1] and entries[1].waypoint.y))
print("PASS: quests to do now in this zone come before quests above the level lead")
