-- Chasing A-Me 01's escort (4245) starts in U'cha's cave in Un'Goro Crater: with The Mighty U'cha (4301) in the
-- log, the guide offered the escort first and the player left the cave with U'cha still alive. A task done after
-- other quests at the same place (afterQuestIds) waits while one of them is in the log and not complete.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 3, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}}
addon:FinalizeGuides()
UnitLevel = function() return 54 end

local escorts = {}
for _, step in ipairs(addon.guides.kalimdor.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and (task.questId == 4243 or task.questId == 4244 or task.questId == 4245) then
			escorts[#escorts + 1] = task
		end
	end
end
assert(#escorts == 6, "both factions' Un'Goro steps have the three parts of the chain: " .. #escorts)

local log = {}
GetNumQuestLogEntries = function() return #log, #log end
GetQuestLogTitle = function(index)
	local entry = log[index]
	if not entry then return nil end
	return entry[1], 55, nil, 0, nil, nil, entry[3] and 1 or nil, nil, entry[2]
end
GetNumQuestLeaderBoards = function() return 0 end
local function refresh(entries)
	log = entries
	if addon.QuestState.invalidateQuestLog then addon.QuestState.invalidateQuestLog() end
end
local QuestState = addon.QuestState
for _, escort in ipairs(escorts) do
	assert(escort.afterQuestIds and escort.afterQuestIds[1] == 4301, "the escort waits for The Mighty U'cha")
	refresh({{"The Mighty U'cha", 4301, false}})
	assert(QuestState.isWaitingForOtherQuest(escort), "U'cha alive: the escort waits")
	refresh({{"The Mighty U'cha", 4301, true}})
	assert(not QuestState.isWaitingForOtherQuest(escort), "U'cha dead: the escort is next")
	refresh({})
	assert(not QuestState.isWaitingForOtherQuest(escort), "without U'cha in the log nothing holds it back")
end
-- The arrow: in U'cha's cave with Chasing A-Me 01 ready to hand in and U'cha alive, A-Me 01's hand-in (counted at
-- half its distance) beat U'cha's Pelt. It waits now.
UnitRace = function() return "Dwarf", "Dwarf" end
GetRealZoneText = function() return "Un'Goro Crater" end
GetNumQuestLeaderBoards = function(index) return log[index] and log[index][2] == 4301 and 1 or 0 end
GetQuestLogLeaderBoard = function() return "U'cha's Pelt: 0/1", "item", nil end
local step
for _, candidate in ipairs(addon.guides.kalimdor.steps) do
	if candidate.zone == "Un'Goro Crater: Marshal's Refuge" and candidate.races and candidate.races[1] == "Human" then
		step = candidate
	end
end
addon.state.activeGuideId, addon.state.activeGuide = "kalimdor", addon.guides.kalimdor
local function destinations()
	local found = {}
	for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints(step)) do
		found[#found + 1] = (entry.waypoint and (entry.waypoint.title or entry.waypoint.text)) or ""
	end
	return table.concat(found, "\n")
end
refresh({{"Chasing A-Me 01", 4243, true}, {"The Mighty U'cha", 4301, false}})
local text = destinations()
assert(text:find("U'cha", 1, true), "U'cha's Pelt is a destination:\n" .. text)
assert(not text:find("A-Me 01", 1, true), "A-Me 01 waits for U'cha:\n" .. text)
refresh({{"Chasing A-Me 01", 4243, true}, {"The Mighty U'cha", 4301, true}})
assert(destinations():find("A-Me 01", 1, true), "U'cha dead: A-Me 01 is next")
print("PASS: a quest at the same place as another in the log waits for it (A-Me 01 after U'cha)")
