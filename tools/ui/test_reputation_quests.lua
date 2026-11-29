-- Traitor to the Bloodsail (9259) is only given while Booty Bay is below Neutral, yet the arrow sent the
-- player to the Bloodsail Traitor. Quests with a reputation requirement (addon.QUEST_REPUTATION) say so and
-- get no arrow while the player's reputation does not meet it.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()

local function find(questId)
	for _, guide in pairs(addon.guides) do
		for _, step in ipairs(guide.steps) do
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and task.questId == questId then
					return task, step
				end
			end
		end
	end
end
local traitor, bloodsail = find(9259)
local runecloth = find(6031)
assert(traitor.notice:find("Only while below Neutral with Booty Bay.", 1, true), "Traitor says it needs Booty Bay below Neutral")
assert(runecloth.notice:find("Needs Friendly with Timbermaw Hold.", 1, true), "Runecloth says it needs Friendly")

UnitLevel = function() return 40 end
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
GetNumQuestLogEntries = function() return 0 end
GetRealZoneText = function() return "Stranglethorn Vale" end
addon.state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
local factions = {{"Booty Bay", 500}}
GetNumFactions = function() return #factions end
GetFactionInfo = function(index) return factions[index][1], "", 4, 0, 3000, factions[index][2], false, false, false end

local QuestState = addon.QuestState
local function arrowGoesToTraitor()
	for _, candidate in ipairs(addon.Waypoints.collectActionableWaypoints({tasks = {traitor}})) do
		if candidate.waypoint.text:find("Bloodsail Traitor", 1, true) then
			return true
		end
	end
	return false
end
assert(QuestState.isReputationBlocked(traitor) and not arrowGoesToTraitor(),
	"Neutral with Booty Bay: no arrow to the Bloodsail Traitor")
assert(QuestState.isReputationBlocked(runecloth), "Timbermaw not met yet: Runecloth waits")
factions[1][2] = -4000
assert(not QuestState.isReputationBlocked(traitor) and arrowGoesToTraitor(), "below Neutral with Booty Bay: the arrow goes there")

print("PASS: reputation-gated quests say so and wait for the reputation")
