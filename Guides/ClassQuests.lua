local addon = AzerothQuest
if not addon then return end

local function waypoint(continent, zone, text, x, y)
	return {continent = continent, mapZone = zone, text = text, x = x, y = y}
end

-- Only the hunters' Taming the Beast quests, each race at its own trainer near its starting area. The other
-- level 10 class quests are left out: the server offers every race's version (Regnus Thundergranite in Ironforge
-- gives The Hunter's Path to Dazalar in Teldrassil), so they sent players across continents.
local function quest(questId, name, class, races, pickup, objective, turnin, navigateToTurnin, prerequisites)
	return {
		classes = {class},
		minLevel = 10,
		navigateToTurnin = navigateToTurnin or nil,
		objectiveWaypoint = objective,
		pickupWaypoint = pickup,
		prerequisiteQuestIds = prerequisites,
		questId = questId,
		races = races,
		text = name .. " (" .. questId .. ")",
		turninWaypoint = turnin or objective,
	}
end

local function section(zone, races, tasks)
	local questIds = {}
	for _, task in ipairs(tasks) do
		questIds[#questIds + 1] = task.questId
	end
	return {
		maxLevel = 13,
		minLevel = 10,
		questIds = questIds,
		races = races,
		tasks = tasks,
		text = "Complete the class quests available to your character.",
		zone = zone,
	}
end

local razorHillThotar = waypoint(1, "Durotar", "Thotar", 51.85, 43.49)
local bloodhoofYaw = waypoint(1, "Mulgore", "Yaw Sharpmane", 47.82, 55.69)

addon:RegisterGuideSection("eastern_kingdoms", {
	section("Eastern Kingdoms: Alliance class quests", {"Dwarf"}, {
		quest(6064, "Taming the Beast", "HUNTER", {"Dwarf"},
			waypoint(2, "Dun Morogh", "Grif Wildheart", 45.81, 53.04),
			waypoint(2, "Dun Morogh", "Large Crag Boars", 48.1, 47.25),
			waypoint(2, "Dun Morogh", "Grif Wildheart", 45.81, 53.04)),
		quest(6084, "Taming the Beast", "HUNTER", {"Dwarf"},
			waypoint(2, "Dun Morogh", "Grif Wildheart", 45.81, 53.04),
			waypoint(2, "Dun Morogh", "Snow Leopards", 47.29, 63.32),
			waypoint(2, "Dun Morogh", "Grif Wildheart", 45.81, 53.04), false, {6064}),
		quest(6085, "Taming the Beast", "HUNTER", {"Dwarf"},
			waypoint(2, "Dun Morogh", "Grif Wildheart", 45.81, 53.04),
			waypoint(2, "Dun Morogh", "Ice Claw Bears", 46.35, 63.35),
			waypoint(2, "Dun Morogh", "Grif Wildheart", 45.81, 53.04), false, {6084}),
	}),
	section("Eastern Kingdoms: Horde class quests", {"BloodElf"}, {
		quest(9484, "Taming the Beast", "HUNTER", {"BloodElf"},
			waypoint(2, "Eversong Woods", "Lieutenant Dawnrunner", 60.32, 62.77),
			waypoint(2, "Eversong Woods", "Crazed Dragonhawks", 37.52, 58.42),
			waypoint(2, "Eversong Woods", "Lieutenant Dawnrunner", 60.32, 62.77)),
		quest(9486, "Taming the Beast", "HUNTER", {"BloodElf"},
			waypoint(2, "Eversong Woods", "Lieutenant Dawnrunner", 60.32, 62.77),
			waypoint(2, "Eversong Woods", "Elder Springpaws", 65.44, 59.85),
			waypoint(2, "Eversong Woods", "Lieutenant Dawnrunner", 60.32, 62.77), false, {9484}),
		quest(9485, "Taming the Beast", "HUNTER", {"BloodElf"},
			waypoint(2, "Eversong Woods", "Lieutenant Dawnrunner", 60.32, 62.77),
			waypoint(2, "Ghostlands", "Mistbats", 49.31, 16.87),
			waypoint(2, "Eversong Woods", "Lieutenant Dawnrunner", 60.32, 62.77), false, {9486}),
	}),
})

addon:RegisterGuideSection("kalimdor", {
	section("Kalimdor: Alliance class quests", {"NightElf", "Draenei"}, {
		quest(6063, "Taming the Beast", "HUNTER", {"NightElf"},
			waypoint(1, "Teldrassil", "Dazalar", 56.68, 59.49),
			waypoint(1, "Teldrassil", "Webwood Lurkers", 60.86, 54.53),
			waypoint(1, "Teldrassil", "Dazalar", 56.68, 59.49)),
		quest(6101, "Taming the Beast", "HUNTER", {"NightElf"},
			waypoint(1, "Teldrassil", "Dazalar", 56.68, 59.49),
			waypoint(1, "Teldrassil", "Nightsaber Stalkers", 40.44, 69.86),
			waypoint(1, "Teldrassil", "Dazalar", 56.68, 59.49), false, {6063}),
		quest(6102, "Taming the Beast", "HUNTER", {"NightElf"},
			waypoint(1, "Teldrassil", "Dazalar", 56.68, 59.49),
			waypoint(1, "Teldrassil", "Strigid Screechers", 41.86, 71.53),
			waypoint(1, "Teldrassil", "Dazalar", 56.68, 59.49), false, {6101}),
		quest(9591, "Taming the Beast", "HUNTER", {"Draenei"},
			waypoint(1, "Azuremyst Isle", "Huntress Kella Nightbow", 24.18, 54.35),
			waypoint(1, "Azuremyst Isle", "Barbed Crawlers", 22.47, 73.31),
			waypoint(1, "Azuremyst Isle", "Huntress Kella Nightbow", 24.18, 54.35)),
		quest(9592, "Taming the Beast", "HUNTER", {"Draenei"},
			waypoint(1, "Azuremyst Isle", "Huntress Kella Nightbow", 24.18, 54.35),
			waypoint(1, "Azuremyst Isle", "Greater Timberstriders", 34.79, 30.45),
			waypoint(1, "Azuremyst Isle", "Huntress Kella Nightbow", 24.18, 54.35), false, {9591}),
		quest(9593, "Taming the Beast", "HUNTER", {"Draenei"},
			waypoint(1, "Azuremyst Isle", "Huntress Kella Nightbow", 24.18, 54.35),
			waypoint(1, "Azuremyst Isle", "Nightstalkers", 44.17, 10.0),
			waypoint(1, "Azuremyst Isle", "Huntress Kella Nightbow", 24.18, 54.35), false, {9592}),
	}),
	section("Kalimdor: Horde class quests", {"Orc", "Troll", "Tauren"}, {
		quest(6061, "Taming the Beast", "HUNTER", {"Tauren"}, bloodhoofYaw,
			waypoint(1, "Mulgore", "Adult Plainstriders", 42.07, 59.62), bloodhoofYaw),
		quest(6087, "Taming the Beast", "HUNTER", {"Tauren"}, bloodhoofYaw,
			waypoint(1, "Mulgore", "Prairie Stalkers", 37.14, 35.86), bloodhoofYaw, false, {6061}),
		quest(6088, "Taming the Beast", "HUNTER", {"Tauren"}, bloodhoofYaw,
			waypoint(1, "Mulgore", "Swoops", 43.32, 49.21), bloodhoofYaw, false, {6087}),
		quest(6062, "Taming the Beast", "HUNTER", {"Orc", "Troll"}, razorHillThotar,
			waypoint(1, "Durotar", "Dire Mottled Boars", 53.91, 62.59), razorHillThotar),
		quest(6083, "Taming the Beast", "HUNTER", {"Orc", "Troll"}, razorHillThotar,
			waypoint(1, "Durotar", "Surf Crawlers", 59.63, 81.31), razorHillThotar, false, {6062}),
		quest(6082, "Taming the Beast", "HUNTER", {"Orc", "Troll"}, razorHillThotar,
			waypoint(1, "Durotar", "Armored Scorpids", 48.34, 38.62), razorHillThotar, false, {6083}),
	}),
})
