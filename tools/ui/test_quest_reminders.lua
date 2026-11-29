-- A dwarf hunter reaching level 10 in Loch Modan heard nothing of the class quests: they sit in one step at the
-- end of the guide. They are now reminded of from anywhere. And at Mountaineer Stormpike, with the quest level
-- setting at +2, Filthy Paws (level 15) waits for level 13 although the server offers it at 10: the tracker
-- says to take it now for later instead of walking back.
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

UnitLevel = function() return 10 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
GetNumQuestLogEntries = function() return 0 end
local zone, x, y = "Loch Modan", 34.8, 49.3
GetRealZoneText = function() return zone end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return x / 100, y / 100 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return zone end
addon.state.activeGuide = addon.guides.eastern_kingdoms
addon.state.activeGuideId = "eastern_kingdoms"

local function reminders(kind)
	local found = {}
	for _, reminder in ipairs(addon.Steps.getStepReminders(addon.guides.eastern_kingdoms.steps[15])) do
		if reminder.kind == kind then found[#found + 1] = reminder.text end
	end
	return found
end

local class = reminders("classQuest")
assert(#class >= 1 and #class <= 2, "a level 10 hunter is reminded of a class quest in Loch Modan: " .. #class)
local all = table.concat(class, " | ")
assert(all:find("Taming the Beast", 1, true), "a hunter quest: " .. all)
assert(not all:find("Warrior", 1, true) and not all:find("Mage", 1, true), "no other class's quests: " .. all)

-- Taming the Beast is a chain of three quests of that name: with the first done, the second is still offered.
addon.state.db.completedQuests[6064] = true
local chain = table.concat(reminders("classQuest"), " | ")
assert(chain:find("Taming the Beast", 1, true), "the next Taming the Beast is still offered: " .. chain)
addon.state.db.completedQuests[6064] = nil

assert(#reminders("forLater") == 0, "away from Mountaineer Stormpike nothing is offered for later")
x, y = 24.76, 18.4
local later = table.concat(reminders("forLater"), " | ")
assert(later:find("Filthy Paws", 1, true) and later:find("level 13", 1, true),
	"at Mountaineer Stormpike, Filthy Paws is worth taking for later: " .. later)
-- Auto-accept takes a quest held back for later too.
addon.state.db.autoAcceptQuests = true
local accepted = false
GetTitleText = function() return "Filthy Paws" end
QuestDetailAcceptButton_OnClick = function() accepted = true end
addon.Print = function() end
addon:OnQuestDetail()
assert(accepted, "auto-accept takes Filthy Paws for later")
print("PASS: class quests and quests to take for later are reminded of")
