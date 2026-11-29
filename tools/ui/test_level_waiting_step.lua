-- A level 32 Human done with Refuge Pointe had only red quests left there (Stones of Binding, Wand over
-- Fist, the Wanted posters, Crushridge Warmongers), and the guide stayed in Arathi. A step whose rest only
-- waits for a level now lets the guide go on to Stranglethorn Vale, and takes the player back later.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
for line in io.lines(root .. "/AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(root .. "/" .. f))() end
end
addon:FinalizeGuides()
local guide = addon.guides.eastern_kingdoms
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
local zone = "Arathi Highlands"
local level = 32
UnitLevel = function() return level end
GetRealZoneText = function() return zone end
local log = {{"Crushridge Warmongers", 504}, {"Stones of Binding", 651}, {"Wand over Fist", 693},
	{"Wanted!  Marez Cowl", 684}, {"Wanted!  Otto and Falconcrest", 685}, {"James Hyal", 1302}}
local inLog = {}
for _, e in ipairs(log) do inLog[e[2]] = true end
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(i) return log[i][1], 36, nil, 0, nil, nil, nil, nil, log[i][2] end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return "Something: 0/1", "monster", nil end
local done = {}
for i = 1, 47 do
	for _, t in ipairs(guide.steps[i].tasks or {}) do
		if type(t) == "table" and t.questId and not inLog[t.questId] and (t.minLevel or 0) <= 32 then done[t.questId] = true end
	end
end
state.db = {completedQuests = done, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {eastern_kingdoms = "Human"},
	guideSteps = {}, knownFlightPaths = {}}
state.activeGuideId, state.activeGuide = "eastern_kingdoms", guide
state.currentStep = 47
local function current()
	state.currentStep = 47
	local step = addon.Steps.findCurrentStep()
	return step and step.zone
end
local stranglethorn = "Stranglethorn Vale: Rebel Camp and Nesingwary's Expedition"
assert(current() == stranglethorn, "in Arathi with only red quests left, the guide moves on to Stranglethorn")
zone = "Stranglethorn Vale"
assert(current() == stranglethorn, "in Stranglethorn the guide stays there")
zone, level = "Arathi Highlands", 35
assert(current() == "Arathi Highlands: Refuge Pointe", "at level 35 in Arathi the red quests are due again")

print("PASS: a step waiting only for a level lets the guide go on")
