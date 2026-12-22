-- The capital cities' quests (Guides/CapitalCityQuests.lua) go into the levelling steps of their faction, as
-- optional quests shown only while the player is in the city they are picked up in. Cloth donations, raid boss
-- heads, riding lessons and similar turn-ins stay out, and no faction gets a quest from a hostile giver.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local found = {Alliance = {}, Horde = {}}
local count = 0
for _, guideId in ipairs({"eastern_kingdoms", "kalimdor", "outland", "northrend"}) do
	for _, step in ipairs(addon.guides[guideId].steps) do
		local faction = step.races and addon.RACE_FACTIONS[step.races[1]]
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and faction then
				found[faction][task.questId] = task
			end
		end
	end
end

-- Stormwind's Humble Beginnings, Ironforge's King's Tribute, Orgrimmar's Hidden Enemies, Thunder Bluff's Sacred
-- Flame and Undercity's Errand for Apothecary Zinge.
for _, entry in ipairs({{399, "Alliance"}, {686, "Alliance"}, {5726, "Horde"}, {1195, "Horde"}, {232, "Horde"}}) do
	local task = found[entry[2]][entry[1]]
	assert(task, ("%s lacks capital quest %d"):format(entry[2], entry[1]))
	assert(task.optional and task.onlyInPickupZone, task.text .. " is optional and shown only in its city")
	count = count + 1
end
for _, questId in ipairs({7791, 7813, 7495, 7490, 14085, 14086, 8977}) do
	assert(not found.Alliance[questId] and not found.Horde[questId], "quest " .. questId .. " stays out")
end
-- Arcane Runes ends at Pilot Xiggs Fuselighter, who has no spawn on the server (Signal for Pickup calls him to the
-- Bay of Storms): Return to Tymor waits for it, so both are in Azshara with his place from Questie.
local runes = found.Alliance[3449]
assert(runes and runes.turninWaypoint and runes.turninWaypoint.mapZone == "Azshara", "Arcane Runes ends in Azshara")
assert(found.Alliance[3461] and found.Alliance[3461].pickupWaypoint.mapZone == "Azshara", "Return to Tymor starts there")
-- You Have Served Us Well is a Horde quest from Zardeth in Stormwind's Cellar; Grove of the Ancients comes from
-- Arch Druid Fandral Staghelm in Darnassus.
assert(not found.Horde[397] and not found.Horde[952], "no Horde quest from a hostile giver")
-- In Stormwind at level 31 the tracker reminds of a few city quests, never grey ones or the Horde's.
UnitLevel = function() return 31 end
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
GetRealZoneText = function() return "Stormwind City" end
GetNumQuestLogEntries = function() return 0 end
addon.state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}}
addon.state.activeGuide = addon.guides.eastern_kingdoms
local cityReminders = 0
for _, reminder in ipairs(addon.Steps.getStepReminders(addon.guides.eastern_kingdoms.steps[1])) do
	if reminder.kind == "breadcrumb" then
		cityReminders = cityReminders + 1
		assert(not reminder.text:find("Wine Shop Advert", 1, true), "a grey level 2 errand is not offered at 31")
		assert(not reminder.text:find("You Have Served Us Well", 1, true), "no Horde quest is offered")
	end
end
assert(cityReminders >= 1 and cityReminders <= 3, "a few city quests are offered, got " .. cityReminders)
print(("PASS: capital city quests are in the levelling steps (%d checked)"):format(count))
