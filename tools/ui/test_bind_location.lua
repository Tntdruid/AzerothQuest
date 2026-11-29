-- Bound at the inn in Kharanos ("Thunderbrew Distillery is now your home.") the tracker still said "Set your
-- hearthstone: Innkeeper Belm (Kharanos)": GetBindLocation() names the inn's subzone, not the town. Known inn
-- subzones are listed in Innkeepers.lua, and others are learned from the bind message at the innkeeper.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest

UnitRace = function() return "Dwarf", "Dwarf" end
addon.state.db = {knownFlightPaths = {}}
local step = {tasks = {"Set your hearthstone at the inn in Goldshire or Kharanos."}}
local zone, x, y = "Dun Morogh", 47.38, 52.52
GetRealZoneText = function() return zone end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return x / 100, y / 100 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
local bound
GetBindLocation = function() return bound end

local function hearthReminder()
	for _, reminder in ipairs(addon.Steps.getStepReminders(step)) do
		if reminder.kind == "hearthstone" then return reminder end
	end
end

bound = "Ironforge"
assert(hearthReminder(), "not bound in Kharanos yet: the reminder shows")
bound = "Thunderbrew Distillery"
assert(not hearthReminder(), "bound at the Thunderbrew Distillery is bound in Kharanos")

-- In Ironforge, "Goldshire or Kharanos" meant Goldshire's Innkeeper Farley, the first inn listed, for a dwarf
-- whose quests are in Dun Morogh. The inn in the zone of the step's quests for the player wins now.
zone, bound = "Ironforge", "Ironforge"
step.tasks[2] = {questId = 287, text = "Frostmane Hold (287)",
	pickupWaypoint = {continent = 2, mapZone = "Dun Morogh", text = "Senir Whitebeard", x = 46.73, y = 53.83}}
local reminder = hearthReminder()
assert(reminder and reminder.text:find("Innkeeper Belm", 1, true), "a dwarf is sent to Kharanos, not Goldshire: "
	.. tostring(reminder and reminder.text))
bound = "Thunderbrew Distillery"
assert(not hearthReminder(), "bound at either inn the note names, there is no reminder")
step.tasks[2] = nil

-- A step of notes only ("Stormwind or Ironforge") has no quests to weigh the inns by: a dwarf in Dun Morogh
-- was sent to Stormwind's Innkeeper Allison. The inn of the race's capital wins.
zone, bound = "Dun Morogh", "Coldridge Valley"
local notes = {tasks = {"Set your hearthstone at the inn in Stormwind or Ironforge before leaving your capital."}}
local notesReminder
for _, entry in ipairs(addon.Steps.getStepReminders(notes)) do
	if entry.kind == "hearthstone" then notesReminder = entry end
end
assert(notesReminder and notesReminder.text:find("Innkeeper Firebrew", 1, true),
	"a dwarf is sent to Ironforge: " .. tostring(notesReminder and notesReminder.text))

-- An inn subzone Innkeepers.lua does not list is learned at the innkeeper.
zone, x, y, bound = "Elwynn Forest", 43.9, 65.7, "Lion's Pride Inn"
step.tasks[1] = "Set your hearthstone at the inn in Goldshire."
assert(hearthReminder(), "an unknown bind location does not count yet")
assert(addon.Steps.learnBindLocation("Lion's Pride Inn is now your home.") == "Goldshire",
	"the bind message at Innkeeper Farley is learned as Goldshire")
assert(not hearthReminder(), "once learned the reminder is gone")
assert(addon.Steps.learnBindLocation("You feel rested.") == nil, "other system messages are ignored")
print("PASS: an inn's subzone as bind location counts as its town")
