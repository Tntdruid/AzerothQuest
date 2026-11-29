-- The tracker showed only quests, so "Set your hearthstone" notes and flight path reminders never
-- appeared. Steps.getStepReminders turns them into clickable tracker rows until done.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
local getStepReminders = addon.Steps.getStepReminders

local race, zone, bind = "Human", "Hillsbrad Foothills", "Darkshire"
UnitRace = function() return race, race end
GetRealZoneText = function() return zone end
GetBindLocation = function() return bind end
state.db = {knownFlightPaths = {}}

local southshoreStep = {
	tasks = {"Set your hearthstone at Innkeeper Anderson in Southshore (51.2, 58.9).", "Kill things."},
	flightPaths = {{id = "Southshore", text = "If you have not learned the Southshore flight path, speak with Darla Harris."}},
	waypoints = {{continent = 2, mapZone = "Hillsbrad Foothills", text = "Darla Harris (flight master)", x = 49.34, y = 52.27,
		flightPathId = "Southshore"}},
}
local reminders = getStepReminders(southshoreStep)
assert(#reminders == 2, "an unlearned flight path and an unset hearthstone give two reminders")
assert(reminders[1].text == "Learn the Southshore flight path: Darla Harris" and reminders[1].waypoint.x == 49.34,
	"the flight path reminder names the flight master and points to them")
assert(reminders[2].text == "Set your hearthstone: Innkeeper Anderson (Southshore)"
	and reminders[2].waypoint.mapZone == "Hillsbrad Foothills" and reminders[2].waypoint.x == 51.17,
	"the hearthstone reminder points to the town's innkeeper")

bind = "Southshore"
state.db.knownFlightPaths.Southshore = true
assert(#getStepReminders(southshoreStep) == 0, "both reminders go away once bound there and the path is known")

-- A note naming two towns picks the innkeeper for the player's faction and zone.
local hordeStart = {tasks = {"Set your hearthstone at the local inn in Brill or Falconwing Square."}}
bind = "Orgrimmar"
race, zone = "BloodElf", "Eversong Woods"
assert(getStepReminders(hordeStart)[1].text == "Set your hearthstone: Innkeeper Delaniel (Falconwing Square)",
	"a Blood Elf in Eversong binds at Falconwing Square")
race, zone = "Scourge", "Tirisfal Glades"
assert(getStepReminders(hordeStart)[1].text == "Set your hearthstone: Innkeeper Renee (Brill)",
	"an Undead in Tirisfal binds at Brill")
local booty = {tasks = {"Set your hearthstone at the Booty Bay inn before starting the northern hunting circuits."}}
race = "Orc"
assert(getStepReminders(booty)[1].text == "Set your hearthstone: Innkeeper Skindle (Booty Bay)",
	"neutral inns serve both factions")
assert(#getStepReminders({tasks = {"Hearth back to Shadowprey Village or fly out when Desolace is done."}}) == 0,
	"a note about using the hearthstone is not a reminder to set it")

-- The Crossroads note says "in the Crossroads": towns match in any case.
local crossroads = {tasks = {"Set your hearthstone at Innkeeper Boorand Plainswind in the Crossroads (52.0, 29.9)."}}
race, zone, bind = "Orc", "The Barrens", "Razor Hill"
assert(getStepReminders(crossroads)[1].text == "Set your hearthstone: Innkeeper Boorand Plainswind (The Crossroads)",
	"a town in the note matches in any case")

-- Every hearthstone note in the guides names a known town. The reload makes a new addon table, and the
-- check used the old one, which had no guides: it never looked at a note.
dofile(root .. "/tools/load_addon.lua")(root)
addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local guideFile = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if guideFile then assert(loadfile(root .. "/" .. guideFile))() end
end
local unresolved, checked = {}, 0
race, bind = "Human", nil
for guideId, guide in pairs(addon.guides) do
	for index, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			local lower = type(task) == "string" and task:lower()
			if lower and (lower:find("set your hearthstone", 1, true) or lower:find("as your hearthstone", 1, true)) then
				checked = checked + 1
				local found = false
				for _, entry in ipairs(addon.INNKEEPERS) do
					if lower:find(entry.town:lower(), 1, true) then found = true end
				end
				if not found and not task:find("faction can access", 1, true) then
					unresolved[#unresolved + 1] = ("%s step %d: %s"):format(guideId, index, task)
				end
			end
		end
	end
end
assert(checked >= 30, ("only %d hearthstone notes found in the guides"):format(checked))
assert(#unresolved == 0, "hearthstone notes without a known town:\n  " .. table.concat(unresolved, "\n  "))

print("PASS: flight path and hearthstone reminders show in the tracker until done")
