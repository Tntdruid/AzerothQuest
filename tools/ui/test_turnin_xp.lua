-- The XP of quests ready to hand in, as the server works it out (Quest::XPValue), and whether it reaches the next
-- level; group quests saying how many players they are made for; and, with the step only waiting for the player's
-- level, the zone with the most to do now.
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
addon.state.activeGuide = addon.guides.eastern_kingdoms
addon.state.activeGuideId = "eastern_kingdoms"
local level = 42
UnitLevel = function() return level end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Stranglethorn Vale" end
GetNumQuestLeaderBoards = function() return 0 end

-- Generated from QuestXP.dbc: quest 212, level 40, worth 6550 at its own level.
assert(addon.QUEST_LEVELS[212] == 40 and addon.QUEST_XP[212] == 6550, "QuestLevels.lua has the quest XP")
assert(addon.QuestState.getQuestXP(212, 42) == 6550, "up to 5 levels above the quest it gives all of it")
assert(addon.QuestState.getQuestXP(212, 47) == 3950, "at 47 the factor is 6: 3930 rounded to 3950")
assert(addon.QuestState.getQuestXP(212, 60) == 650, "far above, a tenth: 655 rounded to 650")
assert(addon.QuestState.getQuestXP(999999, 42) == nil, "no data, no XP")

local log = {{"Quest A", 212, true}, {"Quest B", 192, true}, {"Not done", 193}}
local function setLog()
	GetNumQuestLogEntries = function() return #log end
	GetQuestLogTitle = function(i) return log[i][1], 40, nil, 0, nil, nil, log[i][3] and 1 or nil, nil, log[i][2] end
	addon.QuestState.invalidateFrameCache()
end
setLog()
local xp192 = addon.QuestState.getQuestXP(192, 42)
local total, count = addon.QuestState.getReadyTurnInXP()
assert(count == 2 and total == 6550 + xp192, "two quests ready: " .. total)

local xp, maxXP = 0, 100000
UnitXP = function() return xp end
UnitXPMax = function() return maxXP end
local function reminder(kind, step)
	for _, entry in ipairs(addon.Steps.getStepReminders(step or {tasks = {}})) do
		if entry.kind == kind then return entry.text end
	end
end
local text = reminder("turninXP")
assert(text and text:find("2 quests") and text:find("short of level 43", 1, true), tostring(text))
xp = maxXP - 5000
text = reminder("turninXP")
assert(text and text:find("enough for level 43", 1, true), tostring(text))
assert(text:find(("%d,%03d XP"):format(math.floor(total / 1000), total % 1000), 1, true), "thousands with a comma: " .. text)
-- At mod-individual-progression's level cap (60 before the Dark Portal) nothing is "enough for level 61".
level = 60
GetMaxPlayerLevel = function() return 80 end
addon.ProgressionTab.getStage = function() return 0 end
assert(addon.ProgressionTab.getLevelCap() == 60, "60 before stage 8")
assert(not reminder("turninXP"), "a level 60 at stage 0 gets no level-up promise")
addon.ProgressionTab.getStage = function() return 8 end
assert(addon.ProgressionTab.getLevelCap() == 70, "past the Dark Portal the cap is 70")
level = 42
log = {{"Quest A", 212, true}}
setLog()
xp = 0
assert(not reminder("turninXP"), "one quest that does not level: nothing to say")

-- Group quests: the server's SuggestedGroupNum goes in the notice.
local players = addon.QUEST_GROUP_SIZE[208]
assert(players and players > 1, "Big Game Hunter is a group quest")
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 208 then
			assert(task.notice and task.notice:find(("%d players"):format(players), 1, true), tostring(task.notice))
		end
	end
end

-- Most to do now: the step waits for level 45, Badlands has three quests to take and the Hinterlands one.
log = {}
setLog()
local function pickup(questId, zone)
	return {questId = questId, text = "Quest " .. questId,
		pickupWaypoint = {continent = 2, mapZone = zone, x = 50, y = 50, text = "Giver"}}
end
local waiting = {tasks = {{questId = 900001, minLevel = 45, text = "Later",
	pickupWaypoint = {continent = 2, mapZone = "Stranglethorn Vale", x = 50, y = 50, text = "Giver"}}}}
local savedGuide = addon.state.activeGuide
-- With the real guide, a level 42 dwarf is never sent to Eversong Woods (blood elf steps) or Dun Morogh (grey).
-- (A level 42 hunter has done Taming the Beast long since; it scales with the player and is never grey.)
for _, questId in ipairs({6064, 6084, 6085, 6086}) do addon.state.db.completedQuests[questId] = true end
local realZones = addon.Steps.countActionableByZone(savedGuide.steps)
for _, zone in ipairs({"Eversong Woods", "Ghostlands", "Tirisfal Glades", "Dun Morogh", "Elwynn Forest"}) do
	assert(not realZones[zone], zone .. " counted for a level 42 dwarf: " .. tostring(realZones[zone]))
end
addon.state.activeGuide = {steps = {waiting, {tasks = {pickup(900002, "Badlands"), pickup(900003, "Badlands"),
	pickup(900004, "Badlands"), pickup(900005, "The Hinterlands")}}}}
text = reminder("bestZone", waiting)
assert(text == "Most to do now: Badlands (3 quests)", tostring(text))
GetRealZoneText = function() return "Badlands" end
assert(not reminder("bestZone", waiting), "already there")
GetRealZoneText = function() return "Stranglethorn Vale" end
level = 45
assert(not reminder("bestZone", waiting), "the step has something to do")
-- The guide used up: a level 56 dwarf had done Eastern Kingdoms, its last quests at 57, and the tracker said
-- nothing. Another leveling guide's zone is named with that guide; a dungeon guide (with an order) is not.
level = 44
local savedGuides = addon.guides
local usedUp = {steps = {waiting}}
addon.state.activeGuide = usedUp
addon.guides = {
	eastern_kingdoms = usedUp,
	kalimdor = {title = "Kalimdor 1-60", steps = {{tasks = {pickup(900006, "Un'Goro Crater"),
		pickup(900007, "Un'Goro Crater"), pickup(900008, "Un'Goro Crater")}}}},
	dungeon_test = {title = "Dungeon: Test", order = 100, steps = {{tasks = {pickup(900009, "Stratholme"),
		pickup(900010, "Stratholme"), pickup(900011, "Stratholme"), pickup(900012, "Stratholme")}}}},
}
text = reminder("bestZone", waiting)
assert(text == "Most to do now: Un'Goro Crater (3 quests, Kalimdor 1-60 guide)", tostring(text))
-- Not a continent the progression stage has not opened: Hellfire Peninsula was suggested to a level 60 at stage 0.
local function outland(questId)
	local task = pickup(questId, "Hellfire Peninsula")
	task.pickupWaypoint.continent = 3
	return task
end
addon.guides = {eastern_kingdoms = usedUp, outland = {title = "Outland 58-70", steps = {{tasks = {outland(900013),
	outland(900014), outland(900015)}}}}}
addon.ProgressionTab.getStage = function() return 0 end
assert(not reminder("bestZone", waiting), "Outland is closed at stage 0")
addon.ProgressionTab.getStage = function() return 8 end
assert(reminder("bestZone", waiting), "open after the Dark Portal")
addon.guides = savedGuides
addon.state.activeGuide = savedGuide
print("PASS: turn-in XP, group quests and the zone with the most to do now")
