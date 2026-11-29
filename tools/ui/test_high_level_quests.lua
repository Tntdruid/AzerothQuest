-- The server lets a level 30 character take Baron's Demise (level 40) and Crushridge Bounty (level 36),
-- both red in the quest log. Guide tasks now unlock at their quest level less addon.QUEST_LEVEL_LEAD.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides() -- no saved setting yet: the default lead of 5

local found = {}
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and (task.questId == 523 or task.questId == 500) then
				found[task.questId] = task.minLevel
			end
			-- A task's fightLevel (Suntara Stones' escort meets level 44 mobs, the quest is 48) stands for its level.
			local questLevel = type(task) == "table"
				and (task.fightLevel or addon.QUEST_LEVELS[task.questId or (task.questIds or {})[1]])
			-- A quest with no fight in it (Mountaineer Stormpike's Task) keeps the server's minimum level.
			local delivery = type(task) == "table" and (task.noFight
				or addon.QUEST_DELIVERIES[task.questId or (task.questIds or {})[1]])
			if questLevel and questLevel > 0 and not delivery then
				assert((task.minLevel or 1) >= questLevel - addon.QUEST_LEVEL_LEAD,
					("%s unlocks too early: level %s for a level %d quest"):format(task.text or "?", tostring(task.minLevel), questLevel))
			end
		end
	end
end
local stormpike
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 1339 then stormpike = task end
	end
end
-- The Hermit has no fight in it either, but Abercrombie stands among level 28 mobs in Duskwood: the lead holds it
-- back like any other quest (level 25, so 20 with the default lead), not at the server's 17.
local hermit
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 165 then hermit = task end
	end
end
assert(not addon.QUEST_DELIVERIES[165] and hermit.minLevel == 20,
	"The Hermit waits for level 20, got " .. tostring(hermit.minLevel))
assert(stormpike.minLevel == 9, "Mountaineer Stormpike's Task, a delivery, opens at the server's level 9, got "
	.. tostring(stormpike.minLevel))
-- But a delivery above the lead does not choose a step: Encroaching Gnolls (level 16) took a level 11 to Redridge.
local gnolls
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 244 then gnolls = task end
	end
end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
addon.state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
GetNumQuestLogEntries = function() return 0 end
UnitLevel = function() return 10 end
assert(not addon.Steps.stepHasActionableQuest({tasks = {gnolls}}), "below the lead it is no reason to go to Redridge")
UnitLevel = function() return 11 end
assert(addon.Steps.stepHasActionableQuest({tasks = {gnolls}}), "within the lead it is")
assert(found[523] == 35, "Baron's Demise (level 40) should unlock at 35, got " .. tostring(found[523]))
assert(found[500] == 31, "Crushridge Bounty (level 36) should unlock at 31, got " .. tostring(found[500]))

UnitLevel = function() return 30 end
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
addon.state.db = {completedQuests = {[522] = true}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
GetNumQuestLogEntries = function() return 0 end
assert(addon.QuestState.getQuestTaskState({questId = 523, minLevel = found[523], prerequisiteQuestIds = {522}}) == "locked",
	"a level 30 character should not be sent to pick up Baron's Demise")

-- Already in the log (taken before this rule): the arrow skips it while it is red, the tracker lists it last.
local warmongers = {questId = 504, minLevel = found[500] + 4, text = "Crushridge Warmongers (504)",
	objectiveWaypoint = {continent = 2, mapZone = "Alterac Mountains", text = "Crushridge Warmonger", x = 36, y = 54}}
local menace = {questId = 564, minLevel = 30, text = "Costly Menace (564)",
	objectiveWaypoint = {continent = 2, mapZone = "Alterac Mountains", text = "Mountain Lion", x = 31.7, y = 81.1}}
local log = {{"Crushridge Warmongers", 504}, {"Costly Menace", 564}}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(i) return log[i][1], 40, nil, 0, nil, nil, nil, nil, log[i][2] end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return "Something slain: 0/8", "monster", nil end
GetRealZoneText = function() return "Alterac Mountains" end
local candidates = addon.Waypoints.collectActionableWaypoints({tasks = {warmongers, menace}})
assert(#candidates == 1 and candidates[1].waypoint.text:find("Mountain Lion", 1, true),
	"the arrow should skip a red quest in the log and go to Costly Menace")
local before = addon.Tracker.trackerEntryComesBefore
assert(before({task = menace}, {task = warmongers, tooHigh = 36}) and not before({task = warmongers, tooHigh = 36}, {task = menace}),
	"a red quest is listed after the quests the player can do")
-- The compact tracker folds them into one line, the lowest level first in its tooltip.
local later = addon.Tracker.buildLaterQuestsItem({
	{task = warmongers, tooHigh = 36, order = 2, waypoint = warmongers.objectiveWaypoint},
	{task = menace, tooHigh = 32, order = 1},
})
assert(later.text:find("2 quests for later", 1, true) and later.text:find("level 32+", 1, true),
	"one line counts the quests for later from the lowest level: " .. later.text)
assert(#later.detailLines == 2 and later.detailLines[1]:find("Costly Menace", 1, true)
	and later.detailLines[2]:find("Alterac Mountains", 1, true), "the tooltip lists each, lowest level first")
assert(addon.Tracker.buildLaterQuestsItem({}) == nil, "no line when nothing waits")

-- A red quest alone still gives no arrow.
assert(#addon.Waypoints.collectActionableWaypoints({tasks = {warmongers}}) == 0, "a red quest alone gives no arrow")
-- But an orange one taken above the level lead does, when nothing else is left: at 17 with the lead at +2, A
-- Baying of Gnolls (level 20) waits for 18, Solomon's Law (level 23) is red, and the arrow pointed nowhere.
UnitLevel = function() return 17 end
GetRealZoneText = function() return "Redridge Mountains" end
local gnollsTask = {questId = 124, minLevel = 18, text = "A Baying of Gnolls (124)",
	objectiveWaypoint = {continent = 2, mapZone = "Redridge Mountains", text = "Redridge gnolls", x = 60, y = 50}}
local solomon = {questId = 91, minLevel = 21, text = "Solomon's Law (91)",
	objectiveWaypoint = {continent = 2, mapZone = "Redridge Mountains", text = "Shadowhide gnolls", x = 70, y = 70}}
log = {{"A Baying of Gnolls", 124}, {"Solomon's Law", 91}}
local waiting = addon.Waypoints.collectActionableWaypoints({tasks = {gnollsTask, solomon}})
assert(#waiting == 1 and waiting[1].waypoint.text:find("Redridge gnolls", 1, true) and waiting[1].waitingFallback,
	"with nothing else to do, the arrow goes to the orange quest in the log, not the red one")
-- With a quest within the lead, that one comes first and the waiting one is left out.
local fish = {questId = 127, minLevel = 17, text = "Selling Fish (127)",
	objectiveWaypoint = {continent = 2, mapZone = "Redridge Mountains", text = "Spotted Sunfish", x = 40, y = 40}}
log = {{"A Baying of Gnolls", 124}, {"Selling Fish", 127}}
local both = addon.Waypoints.collectActionableWaypoints({tasks = {gnollsTask, fish}})
assert(#both == 1 and both[1].waypoint.text:find("Spotted Sunfish", 1, true), "a quest within the lead comes first")

-- In the log it is ready to hand in at once, but the arrow does not send a level 19 to Abercrombie.
UnitLevel = function() return 19 end
GetRealZoneText = function() return "Duskwood" end
log = {{"The Hermit", 165}}
GetNumQuestLeaderBoards = function() return 0 end
IsQuestComplete = function() return true end
local hermitWaits = {questId = 165, minLevel = 20, text = "The Hermit (165)",
	turninWaypoint = {continent = 2, mapZone = "Duskwood", text = "Abercrombie", x = 28.11, y = 31.46}}
assert(addon.QuestState.getWaitLevel(hermitWaits, "turnin") == 20, "The Hermit waits for level 20 in the log too")
UnitLevel = function() return 20 end
assert(not addon.QuestState.getWaitLevel(hermitWaits, "turnin"), "at 20 it is handed in")
-- Deliveries to Sven (level 23) carries the supplies Elaine Carevin hands over: ready at once, it waits too.
UnitLevel = function() return 19 end
assert(addon.QuestState.getWaitLevel({questId = 164, minLevel = 21}, "turnin") == 21,
	"Deliveries to Sven waits in the log for its level")
assert(not addon.QuestState.getWaitLevel({questId = 1339, minLevel = 9}, "turnin"), "a turn-in at its level goes ahead")
-- The Legend of Stalvan (3) carries the letter from the footlocker too, but to Clerk Daltry in Darkshire: no wait.
assert(not addon.QuestState.getWaitLevel({questId = 68, minLevel = 26}, "turnin"), "a hand-in in a town goes ahead")
-- The Legend of Stalvan (7) goes to Marshal Haggard among Elwynn's wolves, far below its level 22: no wait.
assert(not addon.QuestState.getWaitLevel({questId = 74, minLevel = 26}, "turnin"), "weaker creatures do not hold it")

-- Summoned elites have no spawn but are a fight all the same: Blacklash (Tremors of the Earth), Negolash.
assert(addon.QUEST_ELITES[717] and addon.QUEST_ELITES[717][1] == "Blacklash", "Tremors of the Earth: Blacklash, elite")
assert(addon.QUEST_ELITES[8554] and addon.QUEST_ELITES[8554][2] == 52, "Facing Negolash: level 52 elite")
print("PASS: guide quests far above the player's level wait until they are orange")
