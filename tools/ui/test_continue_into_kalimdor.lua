-- A level 56 dwarf had done Eastern Kingdoms: Eastern Plaguelands' last quests wait for 57 and the arrow had
-- nothing. The guide continues with Kalimdor's steps from 47 (continuesInto), so it goes on to Un'Goro Crater,
-- Felwood or Winterspring, and back to the Plaguelands at 57. Kalimdor goes on in Eastern Kingdoms the same way.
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
local kalimdorSteps = {}
for index = 1, addon.guides.kalimdor.ownStepCount do kalimdorSteps[addon.guides.kalimdor.steps[index]] = true end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
local zone, level = "Eastern Plaguelands", 56
UnitLevel = function() return level end
GetRealZoneText = function() return zone end
-- The quest log of the report: the Plaguelands' level 60 quests (The Battle of Darrowshire, Houses of the Holy)
-- wait for their level, and held the guide in Eastern Plaguelands as if there were something to do.
local log = {{"The Battle of Darrowshire", 5721, 60}, {"The Restless Souls", 5281, 60}, {"Barov Family Fortune", 5343, 60},
	{"Houses of the Holy", 5243, 60}, {"The Active Agent", 5213, 60}, {"The Great Fras Siabi", 5214, 60}}
local inLog = {}
for _, e in ipairs(log) do inLog[e[2]] = true end
GetNumQuestLogEntries = function() return #log, #log end
GetQuestLogTitle = function(i) local e = log[i] if not e then return nil end return e[1], e[3], nil, 0, nil, nil, nil, nil, e[2] end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return "Something: 0/1", "monster", nil end
-- Everything of the guide's own steps done that a 56 can take.
local done, plaguelands = {}, nil
for index, step in ipairs(guide.steps) do
	if not kalimdorSteps[step.sourceStep or step] then
		if step.zone == "Eastern Plaguelands: Light's Hope Chapel" and step.races and step.races[1] == "Human" then
			plaguelands = index
		end
		for _, t in ipairs(step.tasks or {}) do
			if type(t) == "table" and t.questId and (t.minLevel or 0) <= 56 and not inLog[t.questId] then done[t.questId] = true end
		end
	end
end
assert(plaguelands, "the Alliance's Light's Hope Chapel step")
-- Left, as in the report: Hameya's Plea and The Eastern Plagues, waiting for 57.
local waiting = {[6024] = true, [6185] = true}
for _, t in ipairs(guide.steps[plaguelands].tasks) do
	if type(t) == "table" and waiting[t.questId] then
		done[t.questId] = nil
		t.minLevel = 57
	end
end
state.db = {completedQuests = done, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {},
	guideSteps = {}, knownFlightPaths = {}}
state.activeGuideId, state.activeGuide = "eastern_kingdoms", guide
local function current()
	state.currentStep = plaguelands
	return addon.Steps.findCurrentStep()
end
local step = current()
assert(step and kalimdorSteps[step.sourceStep or step], "with Eastern Kingdoms done, a Kalimdor step: " .. tostring(step and step.zone))
-- Away from the step's zone the saved step was kept, waiting for 57: in Ironforge and the Wetlands too.
for _, away in ipairs({"Ironforge", "Wetlands"}) do
	zone = away
	step = current()
	assert(step and kalimdorSteps[step.sourceStep or step], "from " .. away .. " too: " .. tostring(step and step.zone))
end
-- At 57 the Plaguelands' step is due again.
level = 57
step = current()
assert(step and step.zone == "Eastern Plaguelands: Light's Hope Chapel", "at 57 back: " .. tostring(step and step.zone))
level = 56
zone = "Un'Goro Crater"
step = current()
assert(step and step.zone == "Un'Goro Crater: Marshal's Refuge", "in Un'Goro Crater its step: " .. tostring(step and step.zone))
-- And the other way: Kalimdor continues with Eastern Kingdoms' steps from 18 (earlier ones holding quests those need
-- first open from 18 too), its own only, not its steps back.
local kalimdor, ekSteps, ownSteps, plaguelandsThere = addon.guides.kalimdor, {}, {}, false
for index = 1, guide.ownStepCount do ekSteps[guide.steps[index]] = true end
for _, s in ipairs(kalimdor.steps) do
	assert(not ownSteps[s], "a step only once: " .. tostring(s.zone))
	ownSteps[s] = true
	if ekSteps[s.sourceStep or s] then
		assert(s.minLevel >= 18, s.zone .. " is from 18")
		plaguelandsThere = plaguelandsThere or s.zone == "Eastern Plaguelands: Light's Hope Chapel"
	end
end
assert(plaguelandsThere, "the Kalimdor guide goes on to Eastern Plaguelands")
print("PASS: the leveling guides go on on the other continent when their own quests are done")
