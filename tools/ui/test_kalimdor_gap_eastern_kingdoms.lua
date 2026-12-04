-- A level 23 night elf hunter in Astranaar had nothing to do: Ashenvale's and Stonetalon's quests left waited for
-- 24 and up, and Thousand Needles starts at 25. The Kalimdor guide goes on with Eastern Kingdoms' steps from 18
-- (continuesInto), so the guide moves on to one with quests for now, and comes back when the level is there.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
for line in io.lines(root .. "/AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(root .. "/" .. f))() end
end
state.db = {questLevelLead = 3}
addon:FinalizeGuides()
local guide = addon.guides.kalimdor
local ekSteps = {}
for index = 1, addon.guides.eastern_kingdoms.ownStepCount do ekSteps[addon.guides.eastern_kingdoms.steps[index]] = true end
UnitRace = function() return "NightElf", "NightElf" end
UnitClass = function() return "Hunter", "HUNTER" end
local level, zone = 23, "Ashenvale"
UnitLevel = function() return level end
GetRealZoneText = function() return zone end
-- The quest log of the report.
-- Retrieval for Mauren is ready to hand in, to Collin Mauren in Stormwind: a hand-in on the other continent held the
-- Stonetalon step, and the guide never went on.
local log = {{"Raene's Cleansing", 1026, 27}, {"Fallen Sky Lake", 1035, 30}, {"The Tower of Althalaxx", 1140, 28},
	{"Gerenzo Wrenchwhistle", 1096, 27}, {"Wounded Ancients", 1084, 28}, {"Retrieval for Mauren", 1078, 26, true},
	{"Reclaiming the Charred Vale", 1059, 27}}
local inLog = {}
for _, e in ipairs(log) do inLog[e[2]] = true end
GetNumQuestLogEntries = function() return #log, #log end
GetQuestLogTitle = function(i) local e = log[i] if not e then return nil end return e[1], e[3], nil, 0, nil, nil, e[4] and 1 or nil, nil, e[2] end
GetCurrentMapContinent = function() return 1 end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return "Something: 0/1", "monster", nil end
-- Kalimdor's own quests a 23 can take are done, and nothing of Eastern Kingdoms.
local done, stonetalon = {}, nil
for index = 1, guide.ownStepCount do
	local step = guide.steps[index]
	if step.zone == "Stonetalon Mountains" and step.returnStep and step.races and step.races[1] == "Human" then
		stonetalon = index
	end
	for _, t in ipairs(step.tasks or {}) do
		if type(t) == "table" and t.questId and not t.packItem and (t.minLevel or 0) <= 23 and not inLog[t.questId] then
			done[t.questId] = true
		end
	end
end
assert(stonetalon, "the Alliance's Stonetalon return step")
state.db = {questLevelLead = 3, completedQuests = done, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}}
state.activeGuideId, state.activeGuide = "kalimdor", guide
local function current()
	state.currentStep = stonetalon
	return addon.Steps.findCurrentStep()
end
local step = current()
assert(step and ekSteps[step], "at 23 with Kalimdor waiting, an Eastern Kingdoms step: " .. tostring(step and step.zone))
assert(step.minLevel >= 18 and step.minLevel <= 23, step.zone .. " suits a level 23")
-- And it stays there: with Redridge saved, the next look in Ashenvale went back to the Stonetalon step for the quests
-- held for later (the Mauren and Falfindel hand-ins), and the one after forward again.
for _ = 1, 3 do
	local again = addon.Steps.findCurrentStep()
	assert(again == step, "the step stays, not back to Stonetalon: " .. tostring(again and again.zone))
end
-- With the quest pack on the server, its Astranaar quests for 21-27 come first: the guide stays in Ashenvale.
GetItemInfo = function(item) return item == 900033 and "Ghostpaw Claw" or nil end
local packStep = current()
assert(packStep and packStep.zone == "Ashenvale: Raene's Cleansing",
	"the pack's Ashenvale quests hold the guide there: " .. tostring(packStep and packStep.zone))
GetItemInfo = nil
print("PASS: the Kalimdor guide fills its level 22-24 gap with Eastern Kingdoms' steps (" .. step.zone .. ")")
