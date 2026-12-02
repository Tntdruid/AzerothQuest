local addon = AzerothQuest
if not addon then return end

-- Quest givers, objectives and chains follow the AzerothCore server data
-- (tools/guides/server_quest_info.py); coordinates are 3.3.5 map percentages.
local allianceRaces = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local hordeRaces = {"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}
local continentByZone = {
	Ashenvale = 1,
	Darnassus = 1,
	Feralas = 1,
	Orgrimmar = 1,
	["Stonetalon Mountains"] = 1,
	["The Barrens"] = 1,
	["Thunder Bluff"] = 1,
	["Hillsbrad Foothills"] = 2,
	Ironforge = 2,
	["Stormwind City"] = 2,
	Westfall = 2,
}

local function waypoint(continent, zone, text, x, y)
	return {
		continent = continentByZone[zone] or continent,
		mapZone = zone,
		text = text,
		x = x,
		y = y,
	}
end

local function stonetalon(text, x, y)
	return waypoint(1, "Stonetalon Mountains", text, x, y)
end

local function task(questId, name, minLevel, pickup, objective, turnin, options)
	local result = {
		minLevel = minLevel,
		questId = questId,
		text = ("%s (%d)"):format(name, questId),
	}
	if pickup then result.pickupWaypoint = pickup end
	if objective then result.objectiveWaypoint = objective end
	if turnin then result.turninWaypoint = turnin end
	for key, value in pairs(options or {}) do
		result[key] = value
	end
	return result
end

-- The Windshear Crag goblin quests are open to both factions, so each route gets its own copy.
local function windshearTasks()
	local ziz = stonetalon("Ziz Fizziks", 58.99, 62.6)
	local piznik = stonetalon("Piznik", 71.87, 60.0)
	local sputtervalve = waypoint(1, "The Barrens", "Sputtervalve", 62.98, 37.22)
	return {
		task(1483, "Ziz Fizziks", 16, sputtervalve, nil, ziz, {optional = true, navigateToTurnin = true}),
		task(1093, "Super Reaper 6000", 16, ziz,
			stonetalon("Venture Co. Operators (Super Reaper 6000 Blueprints)", 67.09, 52.41), ziz),
		task(1094, "Further Instructions", 16, ziz, nil, sputtervalve,
			{prerequisiteQuestIds = {1093}, navigateToTurnin = true}),
		task(1095, "Further Instructions", 16, sputtervalve, nil, ziz,
			{prerequisiteQuestIds = {1094}, navigateToTurnin = true}),
		task(1096, "Gerenzo Wrenchwhistle", 16, ziz, stonetalon("Gerenzo Wrenchwhistle", 64.49, 40.25), ziz,
			{prerequisiteQuestIds = {1095}}),
		task(1090, "Gerenzo's Orders", 17, piznik, piznik, piznik,
			{notice = "Defend Piznik at Windshear Mine while he mines the ore."}),
		task(1092, "Gerenzo's Orders", 17, piznik, nil, ziz,
			{prerequisiteQuestIds = {1090}, navigateToTurnin = true}),
	}
end

local function section(races, tasks, description)
	for _, entry in ipairs(windshearTasks()) do
		tasks[#tasks + 1] = entry
	end
	local questIds = {}
	for _, entry in ipairs(tasks) do
		questIds[#questIds + 1] = entry.questId
	end
	table.insert(tasks, 1, "Take the Talondeep Path tunnel here to enter Stonetalon Mountains.")
	return {
		races = races,
		maxLevel = 25,
		minLevel = 10,
		questIds = questIds,
		tasks = tasks,
		waypoints = {
			waypoint(1, "Ashenvale", "Talondeep Path tunnel to Stonetalon Mountains", 42.3, 71.0),
		},
		zone = "Stonetalon Mountains",
		description = description,
	}
end

-- Shared quest givers.
local thenysil = waypoint(1, "Ashenvale", "Sentinel Thenysil", 34.89, 49.79)
local kaela = stonetalon("Kaela Shadowspear", 59.9, 66.85)
local gaxim = stonetalon("Gaxim Rustfizzle", 59.52, 67.15)
local lomac = waypoint(2, "Ironforge", "Lomac Gearstrip", 72.08, 51.88)
local mauren = waypoint(2, "Stormwind City", "Collin Mauren", 53.02, 86.64)
local albagorm = stonetalon("Keeper Albagorm", 37.1, 8.1)
local makaba = waypoint(1, "The Barrens", "Makaba Flathoof", 35.19, 27.76)
local seereth = waypoint(1, "The Barrens", "Seereth Stonebreak", 35.27, 27.86)
local tammra = stonetalon("Tammra Windfield", 47.46, 58.38)
local morrogal = stonetalon("Mor'rogal", 47.22, 64.04)
local maggran = stonetalon("Maggran Earthbinder", 47.2, 61.16)
local braelyn = stonetalon("Braelyn Firehand", 45.94, 60.42)
local zamah = waypoint(1, "Thunder Bluff", "Apothecary Zamah", 22.81, 20.89)
local lydon = waypoint(2, "Hillsbrad Foothills", "Apothecary Lydon", 61.44, 19.06)
local kadrak = waypoint(1, "The Barrens", "Kadrak", 48.12, 5.42)

-- Bloodfury harpies in the Charred Vale, used by both factions' harpy quests.
local function harpyObjectives()
	return {
		{objectiveText = "Bloodfury Harpy", waypoint = stonetalon("Bloodfury Harpies", 32.57, 60.66)},
		{objectiveText = "Bloodfury Ambusher", waypoint = stonetalon("Bloodfury Ambushers", 30.8, 61.32)},
		{objectiveText = "Bloodfury Roguefeather", waypoint = stonetalon("Bloodfury Roguefeathers", 34.69, 68.03)},
		{objectiveText = "Bloodfury Slayer", waypoint = stonetalon("Bloodfury Slayers", 30.24, 69.58)},
	}
end

local alliance = section(allianceRaces, {
	task(1070, "On Guard in Stonetalon", 17, thenysil, nil, kaela,
		{optional = true, navigateToTurnin = true, supersededByQuestIds = {1085}}),
	task(1085, "On Guard in Stonetalon", 17, kaela, nil, gaxim,
		{navigateToTurnin = true, waypointPriority = true, turninPriority = true, supersededByQuestIds = {1071}}),
	task(1071, "A Gnome's Respite", 17, gaxim, nil, gaxim,
		{prerequisiteQuestIds = {1085}, waypointPriority = true, turninPriority = true, objectiveWaypoints = {
			{objectiveText = "Venture Co. Logger", waypoint = stonetalon("Venture Co. Loggers", 66.84, 51.26)},
			{objectiveText = "Venture Co. Deforester", waypoint = stonetalon("Venture Co. Deforesters", 66.43, 52.32)},
		}}),
	task(1072, "An Old Colleague", 17, gaxim, nil, lomac,
		{prerequisiteQuestIds = {1071}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
	task(1073, "Ineptitude + Chemicals = Fun", 17, lomac, nil, lomac,
		{prerequisiteQuestIds = {1072}, waypointPriority = true, turninPriority = true,
			notice = "Bring four Minor Mana Potions and two Elixirs of Minor Fortitude (Alchemy or Auction House) to Lomac."}),
	task(1074, "Ineptitude + Chemicals = Fun", 17, lomac, nil, gaxim,
		{prerequisiteQuestIds = {1073}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
	task(1075, "A Scroll from Mauren", 17, gaxim, nil, mauren,
		{prerequisiteQuestIds = {1071}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
	task(1076, "Devils in Westfall", 17, mauren, waypoint(2, "Westfall", "Dust Devils", 42.73, 41.73), mauren,
		{prerequisiteQuestIds = {1075}, waypointPriority = true, turninPriority = true}),
	task(1077, "Special Delivery for Gaxim", 17, mauren, nil, gaxim,
		{prerequisiteQuestIds = {1076}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
	-- Alpha and Beta are done in one trip from Gaxim: no turninPriority, so neither hand-in comes before the other's
	-- objective (the arrow went back to Gaxim between the two).
	task(1079, "Covert Ops - Alpha", 17, gaxim, stonetalon("Venture Co. Engineering Plans", 66.09, 51.33), gaxim,
		{prerequisiteQuestIds = {1074, 1077}, waypointPriority = true}),
	task(1080, "Covert Ops - Beta", 17, gaxim, stonetalon("Venture Co. Documents at Windshear Mine", 74.46, 59.3), gaxim,
		{prerequisiteQuestIds = {1077, 1074}, waypointPriority = true}),
	task(1091, "Kaela's Update", 17, gaxim, nil, kaela,
		{prerequisiteQuestIds = {1079, 1080}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
	task(1083, "Enraged Spirits", 20, kaela, stonetalon("Fire spirits in the Charred Vale (Smoldering Embers)", 34.14, 63.66), kaela,
		{prerequisiteQuestIds = {1091}}),
	task(1084, "Wounded Ancients", 22, kaela, stonetalon("Burning ancients in the Charred Vale (Corroded Shrapnel)", 34.15, 67.58), kaela,
		{prerequisiteQuestIds = {1091}}),
	task(1082, "Update for Sentinel Thenysil", 17, kaela, nil, thenysil,
		{prerequisiteQuestIds = {1083, 1084}, navigateToTurnin = true, waypointPriority = true, turninPriority = true,
			supersededByQuestIds = {1081}}),
	task(1081, "Reception from Tyrande", 17, thenysil, nil,
		waypoint(1, "Darnassus", "Tyrande Whisperwind", 39.1, 81.59),
		{prerequisiteQuestIds = {1082}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
	task(1057, "Reclaiming the Charred Vale", 20, albagorm, nil, albagorm, {objectiveWaypoints = harpyObjectives()}),
	task(1059, "Reclaiming the Charred Vale", 20, albagorm, nil,
		waypoint(1, "Feralas", "Falfindel Waywarder", 89.63, 46.56),
		{prerequisiteQuestIds = {1057}, navigateToTurnin = true,
			notice = "Report to Falfindel Waywarder at Thalanaar on the Feralas border."}),
	{
		questId = 1078,
		text = "Retrieval for Mauren (1078)",
		minLevel = 17,
		pickupWaypoint = waypoint(2, "Stormwind City", "Collin Mauren", 53.02, 86.64),
		objectiveWaypoint = waypoint(1, "Stonetalon Mountains", "Crystalized Scales", 33.48, 62.04),
		turninWaypoint = waypoint(2, "Stormwind City", "Collin Mauren", 53.02, 86.64),
		optional = true,
	},
}, "Alliance Stonetalon Mountains route")

local horde = section(hordeRaces, {
	task(6523, "Protect Kaya", 12, stonetalon("Kaya Flathoof", 73.48, 85.59), nil, makaba,
		{notice = "Escort Kaya Flathoof to Camp Aparaje, then report to Makaba Flathoof."}),
	task(6401, "Kaya's Alive", 12, makaba, nil, tammra,
		{prerequisiteQuestIds = {6523}, navigateToTurnin = true}),
	task(6548, "Avenge My Village", 12, makaba, nil, makaba, {objectiveWaypoints = {
		{objectiveText = "Grimtotem Ruffian", waypoint = stonetalon("Grimtotem Ruffians", 81.54, 87.33)},
		{objectiveText = "Grimtotem Mercenary", waypoint = stonetalon("Grimtotem Mercenaries", 82.35, 88.03)},
	}}),
	task(6629, "Kill Grundig Darkcloud", 12, makaba, nil, makaba,
		{prerequisiteQuestIds = {6548}, objectiveWaypoints = {
			{objectiveText = "Grimtotem Brute", waypoint = stonetalon("Grimtotem Brutes", 76.34, 86.67)},
			{objectiveText = "Grundig Darkcloud", waypoint = stonetalon("Grundig Darkcloud", 73.65, 86.12)},
		}}),
	task(1062, "Goblin Invaders", 13, seereth, stonetalon("Venture Co. Loggers", 66.84, 51.26), seereth),
	task(1068, "Shredding Machines", 13, seereth, nil, seereth,
		{prerequisiteQuestIds = {1062}, objectiveWaypoints = {
			{objectiveText = "XT:4", waypoint = stonetalon("XT:4", 64.14, 46.38)},
			{objectiveText = "XT:9", waypoint = stonetalon("XT:9", 62.39, 52.03)},
		}}),
	task(1061, "The Spirits of Stonetalon", 13, waypoint(1, "Orgrimmar", "Zor Lonetree", 38.93, 38.4), nil, seereth,
		{optional = true, navigateToTurnin = true}),
	task(1063, "The Elder Crone", 13, seereth, nil, waypoint(1, "Thunder Bluff", "Magatha Grimtotem", 69.85, 30.91),
		{optional = true, prerequisiteQuestIds = {1062}, navigateToTurnin = true}),
	task(1064, "Forsaken Aid", 13, waypoint(1, "Thunder Bluff", "Magatha Grimtotem", 69.85, 30.91), nil, zamah,
		{optional = true, prerequisiteQuestIds = {1063}, navigateToTurnin = true}),
	task(1065, "Journey to Tarren Mill", 13, zamah, nil, lydon,
		{optional = true, prerequisiteQuestIds = {1064}, navigateToTurnin = true}),
	task(1066, "Blood of Innocents", 13, lydon,
		waypoint(2, "Hillsbrad Foothills", "Syndicate Shadow Mages (Vial of Innocent Blood)", 75.62, 42.73), lydon,
		{optional = true, prerequisiteQuestIds = {1065}}),
	task(1067, "Return to Thunder Bluff", 13, lydon, nil, zamah,
		{optional = true, prerequisiteQuestIds = {1066}, navigateToTurnin = true}),
	task(1086, "The Flying Machine Airport", 13, zamah, nil, zamah,
		{optional = true, prerequisiteQuestIds = {1067},
			notice = "Place the Toxic Fogger at the Venture Co. sky port in Stonetalon, then return to Zamah."}),
	task(6421, "Boulderslide Ravine", 14, morrogal,
		stonetalon("Boulderslide Ravine (Resonite Crystals)", 59.68, 91.38), morrogal),
	task(6481, "Earthen Arise", 14, morrogal, nil, morrogal,
		{prerequisiteQuestIds = {6421},
			notice = "Open the Resonite cask in Boulderslide Ravine with the Enchanted Resonite Crystal, then slay Goggeroc."}),
	task(6301, "Cycle of Rebirth", 17, tammra, stonetalon("Gaea Seeds", 50.96, 41.13), tammra),
	task(6381, "New Life", 17, tammra, stonetalon("Gaea Dirt Mounds", 32.24, 68.15), tammra,
		{prerequisiteQuestIds = {6301}, useItemId = 16208, useItemName = "Enchanted Gaea Seeds"}),
	task(6542, "Report to Kadrak", 17, stonetalon("Darn Talongrip", 73.25, 94.89), nil, kadrak,
		{navigateToTurnin = true}),
	task(6543, "The Warsong Reports", 17, kadrak, nil, kadrak, {objectiveWaypoints = {
		{objectiveText = "Warsong Outrider Update",
			waypoint = waypoint(1, "Ashenvale", "Warsong Outrider", 81.83, 53.51)},
		{objectiveText = "Warsong Scout Update",
			waypoint = waypoint(1, "Ashenvale", "Warsong Scout", 71.05, 68.36)},
		{objectiveText = "Warsong Runner Update",
			waypoint = waypoint(1, "Ashenvale", "Warsong Runner", 12.22, 34.22)},
	}}),
	task(6545, "Warsong Runner Update", 17,
		waypoint(1, "Ashenvale", "Warsong Runner", 12.22, 34.22), nil,
		waypoint(1, "Ashenvale", "Warsong Runner", 12.22, 34.22),
		{activeParentQuestIds = {6543}, navigateToTurnin = true}),
	task(6546, "Warsong Outrider Update", 17,
		waypoint(1, "Ashenvale", "Warsong Outrider", 81.83, 53.51), nil,
		waypoint(1, "Ashenvale", "Warsong Outrider", 81.83, 53.51),
		{activeParentQuestIds = {6543}, navigateToTurnin = true}),
	task(6547, "Warsong Scout Update", 17,
		waypoint(1, "Ashenvale", "Warsong Scout", 71.05, 68.36), nil,
		waypoint(1, "Ashenvale", "Warsong Scout", 71.05, 68.36),
		{activeParentQuestIds = {6543}, navigateToTurnin = true}),
	task(6282, "Harpies Threaten", 18, maggran, nil, maggran, {objectiveWaypoints = harpyObjectives()}),
	task(6283, "Bloodfury Bloodline", 18, maggran, stonetalon("Bloodfury Ripper", 30.75, 61.91), maggran,
		{prerequisiteQuestIds = {6282}}),
	task(1087, "Cenarius' Legacy", 20, braelyn, nil, braelyn, {objectiveWaypoints = {
		{objectiveText = "Son of Cenarius", waypoint = stonetalon("Sons of Cenarius", 35.82, 12.59)},
		{objectiveText = "Daughter of Cenarius", waypoint = stonetalon("Daughters of Cenarius", 36.45, 13.09)},
		{objectiveText = "Cenarion Botanist", waypoint = stonetalon("Cenarion Botanists", 35.96, 14.57)},
	}}),
	task(1088, "Ordanus", 20, braelyn, waypoint(1, "Ashenvale", "Keeper Ordanus", 62.05, 51.37), braelyn,
		{prerequisiteQuestIds = {1087}}),
	task(1089, "The Den", 20, braelyn, nil, stonetalon("Talon Den Hoard", 26.6, 10.87),
		{prerequisiteQuestIds = {1088}, objectiveWaypoints = {
			{objectiveText = "Sleepers' Key", waypoint = stonetalon("Sleepers' Cache", 25.55, 11.36)},
			{objectiveText = "Barrow Key", waypoint = stonetalon("Barrow Cache", 27.96, 13.81)},
			{objectiveText = "Claw Key", waypoint = stonetalon("Druids' Cache", 29.55, 15.84)},
		}}),
	{
		questId = 6461,
		text = "Blood Feeders (6461)",
		minLevel = 13,
		pickupWaypoint = waypoint(1, "Stonetalon Mountains", "Xen'Zilla", 71.25, 95.02),
		objectiveWaypoints = {
			{objectiveText = "Deepmoss Creeper", waypoint = waypoint(1, "Stonetalon Mountains", "Deepmoss Creeper", 59.17, 78.08)},
			{objectiveText = "Deepmoss Venomspitter", waypoint = waypoint(1, "Stonetalon Mountains", "Deepmoss Venomspitter", 53.97, 61.45)},
		},
		turninWaypoint = waypoint(1, "Stonetalon Mountains", "Xen'Zilla", 71.25, 95.02),
	},
	{
		questId = 6284,
		text = "Arachnophobia (6284)",
		minLevel = 15,
		pickupWaypoint = waypoint(1, "Stonetalon Mountains", "Wanted Poster: Besseleth", 59.06, 75.71),
		objectiveWaypoint = waypoint(1, "Stonetalon Mountains", "Besseleth's Fang", 52.51, 71.72),
		turninWaypoint = waypoint(1, "Stonetalon Mountains", "Maggran Earthbinder", 47.2, 61.16),
	},
	{
		questId = 6393,
		text = "Elemental War (6393)",
		minLevel = 19,
		pickupWaypoint = waypoint(1, "Stonetalon Mountains", "Tsunaman", 47.25, 64.36),
		objectiveWaypoint = waypoint(1, "Stonetalon Mountains", "Incendrites", 34.14, 63.66),
		turninWaypoint = waypoint(1, "Stonetalon Mountains", "Tsunaman", 47.25, 64.36),
	},
	{
		questId = 1058,
		text = "Jin'Zil's Forest Magic (1058)",
		minLevel = 19,
		pickupWaypoint = waypoint(1, "Stonetalon Mountains", "Witch Doctor Jin'Zil", 74.54, 97.94),
		objectiveWaypoints = {
			{objectiveText = "Stonetalon Sap", waypoint = waypoint(1, "Stonetalon Mountains", "Stonetalon Sap", 35.71, 18.34)},
			{objectiveText = "Twilight Whisker", waypoint = waypoint(1, "Stonetalon Mountains", "Twilight Whisker", 33.3, 12.27)},
			{objectiveText = "Courser Eye", waypoint = waypoint(1, "Stonetalon Mountains", "Courser Eye", 52.69, 37.42)},
			{objectiveText = "Fey Dragon Scale", waypoint = waypoint(1, "Stonetalon Mountains", "Fey Dragon Scale", 33.13, 13.21)},
		},
		turninWaypoint = waypoint(1, "Stonetalon Mountains", "Witch Doctor Jin'Zil", 74.54, 97.94),
	},
	{
		questId = 5881,
		text = "Calling in the Reserves (5881)",
		minLevel = 22,
		pickupWaypoint = waypoint(1, "Stonetalon Mountains", "Maggran Earthbinder", 47.2, 61.16),
		navigateToTurnin = true,
		turninWaypoint = waypoint(1, "Thousand Needles", "Grish Longrunner", 31.86, 21.66),
		optional = true,
	},
}, "Horde Stonetalon Mountains route")

addon:RegisterGuideSection("kalimdor", {
	alliance,
	horde,
})
