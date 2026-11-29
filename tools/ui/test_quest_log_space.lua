-- The quest log stood at 25/25 all the time. From 23 the tracker says which quests to abandon (a dungeon's quests,
-- red ones, quests not in the guide, long waits), and with it full the arrow and tracker stop offering pickups.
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
UnitLevel = function() return 26 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetRealZoneText = function() return "Duskwood" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.08, 0.34 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Duskwood" end

-- From the report at level 26 in Duskwood, then filled up with quests the guide has, ready to hand in.
local log = {
	{"Seeking Wisdom", 269, true}, {"Worgen in the Woods", 221}, {"Look To The Stars", 181}, {"Ogre Thieves", 134},
	{"The Night Watch", 58, true}, {"The Legend of Stalvan", 98}, {"Southshore", 538}, {"The Defias Brotherhood", 166},
	{"What Comes Around...", 386}, {"Crime and Punishment", 377}, {"The Glowing Shard", 6981, true},
	{"Lifting the Curse", 290}, {"The Dark Iron War", 303}, {"Nek'rosh's Gambit", 465, true},
}
for questId = 1, 9 do log[#log + 1] = {"Filler " .. questId, 50000 + questId, true} end
local function setLog()
	GetNumQuestLogEntries = function() return #log end
	GetQuestLogTitle = function(i) return log[i][1], 30, nil, 0, nil, nil, log[i][3] and 1 or nil, nil, log[i][2] end
	addon.QuestState.invalidateFrameCache()
end
GetNumQuestLeaderBoards = function() return 0 end
setLog()

-- Taking a quest for later must not bring the log to where the tracker asks to abandon quests: Zanzil's Secret was
-- offered for later at 22, and once taken named as the quest to abandon.
assert(not addon.QuestState.hasRoomForLater(), "23 quests: nothing for later")
local saved = table.remove(log)
setLog()
assert(not addon.QuestState.hasRoomForLater(), "22 quests: taking one would reach 23")
local savedToo = table.remove(log)
setLog()
assert(addon.QuestState.hasRoomForLater(), "21 quests: room for one for later")
log[#log + 1] = savedToo
log[#log + 1] = saved
setLog()

local candidates = addon.Steps.getAbandonCandidates()
local order = {}
for _, candidate in ipairs(candidates) do order[#order + 1] = candidate.questId end
assert(candidates[1].reason:find("The Deadmines", 1, true) or candidates[1].reason:find("The Stockade", 1, true),
	"a dungeon's quests first: " .. candidates[1].title .. " (" .. candidates[1].reason .. ")")
for _, candidate in ipairs(candidates) do
	assert(candidate.questId ~= 269 and candidate.questId ~= 58, "never a quest ready to hand in")
end
local function reminderTexts()
	local texts = {}
	for _, reminder in ipairs(addon.Steps.getStepReminders({tasks = {}})) do
		if reminder.kind == "logFull" then texts[#texts + 1] = reminder.text end
	end
	return texts
end
assert(#reminderTexts() == 2 and reminderTexts()[1]:find("^Quest log 23/25: abandon"), table.concat(reminderTexts(), " | "))

-- Full: no pickups for the arrow.
log[#log + 1] = {"Filler 10", 50010, true}
log[#log + 1] = {"Filler 11", 50011, true}
setLog()
assert(addon.QuestState.isQuestLogFull(), "25 quests: full")
local sven = {questId = 323, minLevel = 20, text = "Proving Your Worth (323)",
	pickupWaypoint = {continent = 2, mapZone = "Duskwood", text = "Sven Yorgen", x = 7.78, y = 34.07}}
local function pickups()
	local found = 0
	for _, entry in ipairs(addon.Waypoints.collectActionableWaypoints({tasks = {sven}})) do
		if entry.status == "pickup" then found = found + 1 end
	end
	return found
end
assert(pickups() == 0, "a full log takes no new quest")
log[#log] = nil
setLog()
assert(pickups() >= 1, "with room, pickups are back")
print("PASS: a full quest log names quests to abandon and stops sending the player to new quests")
