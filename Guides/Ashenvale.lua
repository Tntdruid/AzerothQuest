local addon = AzerothQuest
if not addon then return end

local allianceRaces = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local hordeRaces = {"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}
-- The Tower of Althalaxx from part 5 (973, 1140, 1167, 1143, 981) opens at 19-26 and goes to Darkshore's
-- return steps, partly played in Ashenvale: waiting for it kept Ashenvale (18-22) closed until level 26.
local darkshoreRequiredQuestIds = {
	2118, 2138, 2139, 4811, 4812, 4813, 984, 985, 4761, 4762, 4763,
	953, 954, 955, 956, 957,
	965, 966, 967, 970,
}

local function waypoint(text, x, y, mapZone)
	return {
		continent = 1,
		mapZone = mapZone or "Ashenvale",
		text = text,
		x = x,
		y = y,
	}
end

-- Server-generated tasks use the explicit continent/zone waypoint form.
local function serverWaypoint(continent, mapZone, text, x, y)
	return {continent = continent, mapZone = mapZone, text = text, x = x, y = y}
end

local function flightPathWaypoint(text, x, y, flightPathId)
	local result = waypoint(text, x, y)
	result.flightPathId = flightPathId
	return result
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

local function section(minLevel, maxLevel, zone, text, requiredQuestIds, tasks, pickupFirst, races,
	prerequisiteQuestIds, flightPaths, flightPathWaypoints)
	local required = {}
	local questIds = {}
	for _, questId in ipairs(requiredQuestIds) do
		required[questId] = true
	end
	for _, questTask in ipairs(tasks) do
		if type(questTask) == "table" and questTask.questId then
			questIds[#questIds + 1] = questTask.questId
			if not required[questTask.questId] and not questTask.breadcrumb then
				questTask.optional = true
			end
		end
	end
	return {
		maxLevel = maxLevel,
		minLevel = minLevel,
		pickupFirst = pickupFirst,
		flightPaths = flightPaths,
		prerequisiteQuestIds = prerequisiteQuestIds,
		questIds = questIds,
		races = races or allianceRaces,
		tasks = tasks,
		text = text,
		waypoints = flightPathWaypoints,
		zone = zone,
	}
end

local shindrell = waypoint("Shindrell Swiftfire", 34.67, 48.84)
local talen = waypoint("Talen", 15.0, 31.6)
local raene = waypoint("Raene Wolfrunner", 36.62, 49.58)
local teronis = waypoint("Teronis' Corpse", 20.31, 42.33)
local orendil = waypoint("Orendil Broadleaf", 26.44, 38.59)
local pelturas = waypoint("Pelturas Whitemoon", 37.37, 51.79)
local shaeldryn = waypoint("Shael'dryn", 53.54, 46.22)
local velene = waypoint("Sentinel Velene Starstrike", 49.8, 67.2)
local hiddenShrine = waypoint("Hidden Shrine", 56.4, 49.2)
local krolg = waypoint("Krolg", 50.8, 75.1)
local marukai = waypoint("Marukai", 11.69, 34.91)
local karang = waypoint("Karang Amakkar", 11.9, 34.54)
local senani = waypoint("Senani Thunderheart", 73.78, 61.46)
local pixel = waypoint("Pixel", 73.06, 61.48)
local kuraybin = waypoint("Kuray'bin", 71.11, 68.12)
local mastok = waypoint("Mastok Wrilehiss", 73.67, 60.0)
local ruul = waypoint("Ruul Snowhoof", 41.53, 34.49)
local yama = waypoint("Yama Snowhoof", 74.11, 60.92)
local torek = waypoint("Torek", 68.34, 75.3)
local ertog = waypoint("Ertog Ragetusk", 73.03, 62.47)
local astranaarFlightMaster = flightPathWaypoint("Daelyshia (flight master)", 34.41, 47.99, "Astranaar")
local zoramgarFlightMaster = flightPathWaypoint("Andruk (flight master)", 12.24, 33.8, "Zoram'gar Outpost")
local splintertreeFlightMaster = flightPathWaypoint("Vhulgra (flight master)", 73.18, 61.59, "Splintertree Post")

addon:RegisterGuideSection("kalimdor", {
	section(18, 22, "Ashenvale: Astranaar and the Zoram Strand",
		"Start in Astranaar, clear the Zoram Strand quests together, then help Shindrell stop the Pridewing venom shipments.",
		{1008, 1007, 1009, 1134}, {
			task(1008, "The Zoram Strand", 14, shindrell,
				waypoint("Wrathtail naga", 12.0, 20.0), shindrell),
			task(1134, "Pridewings of Stonetalon", 18, shindrell,
				waypoint("Pridewings", 53.03, 39.69, "Stonetalon Mountains"), shindrell,
				{prerequisiteQuestIds = {1008}, waypointPriority = true, turninPriority = true}),
			task(1007, "The Ancient Statuette", 19, talen,
				waypoint("Ancient Statuette", 14.2, 20.7), talen,
				{waypointPriority = true, turninPriority = true}),
			task(1009, "Ruuzel", 20, talen,
				waypoint("Ruuzel", 7.01, 12.58), talen,
				{prerequisiteQuestIds = {1007}, waypointPriority = true, turninPriority = true}),
					-- Server quests added from tools/guides/generate_zone_tasks.py.
			{
				questId = 1056,
				text = "Journey to Stonetalon Peak (1056)",
				minLevel = 18,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Faldreas Goeth'Shael", 35.77, 49.1),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "Stonetalon Mountains", "Keeper Albagorm", 37.1, 8.1),
				breadcrumb = true,
				supersededByQuestIds = {1057},
			},
			{
				questId = 9432,
				text = "Travel to Astranaar (9432)",
				minLevel = 18,
				races = {"Draenei"},
				pickupWaypoint = serverWaypoint(1, "Darnassus", "Emissary Valustraa", 38.71, 81.33),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Vindicator Palanaar", 34.89, 49.71),
				optional = true,
			},
			{
				questId = 1054,
				text = "Culling the Threat (1054)",
				minLevel = 18,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Raene Wolfrunner", 36.62, 49.58),
				objectiveWaypoint = serverWaypoint(1, "Ashenvale", "Dal Bloodclaw's Skull", 37.74, 34.73),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Raene Wolfrunner", 36.62, 49.58),
			},
			{
				questId = 9533,
				text = "A Helping Hand (9533)",
				minLevel = 22,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Vindicator Palanaar", 34.89, 49.71),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Architect Nemos", 86.84, 44.81),
				breadcrumb = true,
				supersededByQuestIds = {9517},
			},
			{
				questId = 4581,
				text = "Kayneth Stillwind (4581)",
				minLevel = 24,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Shindrell Swiftfire", 34.67, 48.84),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Kayneth Stillwind", 85.24, 44.71),
				breadcrumb = true,
				supersededByQuestIds = {1011},
			},
		}, true, nil, darkshoreRequiredQuestIds,
			{{id = "Astranaar", text = "If you have not learned the Astranaar flight path, speak with Daelyshia."}},
			{astranaarFlightMaster}),
	section(20, 30, "Ashenvale: Orendil and Pelturas",
		"Collect Bathran's Hair for Orendil, then follow his cure through the lake quests for Pelturas.",
		{1010, 1020, 1033, 1034, 1035}, {
			task(1010, "Bathran's Hair", 20, orendil,
				waypoint("Bathran's Haunt", 31.0, 22.5), orendil,
				{waypointPriority = true, turninPriority = true}),
			task(1020, "Orendil's Cure", 20, orendil, nil, pelturas,
				{prerequisiteQuestIds = {1010}, navigateToTurnin = true,
					waypointPriority = true, turninPriority = true}),
			task(1033, "Elune's Tear", 20, pelturas,
				waypoint("Elune's Tear", 46.34, 45.91), pelturas,
				{prerequisiteQuestIds = {1020}, waypointPriority = true, turninPriority = true}),
			task(1034, "The Ruins of Stardust", 20, pelturas,
				waypoint("Stardust Covered Bushes", 33.55, 67.47), pelturas,
				{prerequisiteQuestIds = {1033}, waypointPriority = true, turninPriority = true}),
			task(1035, "Fallen Sky Lake", 20, pelturas,
				waypoint("Shadethicket Oracles", 66.68, 82.18), pelturas,
				{prerequisiteQuestIds = {1034}, waypointPriority = true, turninPriority = true}),
					-- Server quests added from tools/guides/generate_zone_tasks.py.
			{
				questId = 9519,
				text = "The Lost Chalice (9519)",
				minLevel = 23,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Kayneth Stillwind", 85.24, 44.71),
				objectiveWaypoint = serverWaypoint(1, "Ashenvale", "Chalice of Elune", 81.4, 48.9),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Kayneth Stillwind", 85.24, 44.71),
			},
			{
				questId = 9517,
				text = "A Shameful Waste (9517)",
				minLevel = 24,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Architect Nemos", 86.84, 44.81),
				objectiveWaypoints = {
					{objectiveText = "Warsong Lumber", waypoint = serverWaypoint(1, "Ashenvale", "Warsong Lumber", 88.63, 59.41)},
					{objectiveText = "Satyrnaar Fel Wood", waypoint = serverWaypoint(1, "Ashenvale", "Satyrnaar Fel Wood", 81.23, 49.6)},
				},
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Gnarl", 84.18, 45.63),
			},
			{
				questId = 9518,
				text = "Agents of Destruction (9518)",
				minLevel = 24,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Sentinel Luciel Starwhisper", 86.0, 44.36),
				objectiveWaypoints = {
					{objectiveText = "Overseer Gorthak", waypoint = serverWaypoint(1, "Ashenvale", "Overseer Gorthak", 88.82, 59.55)},
					{objectiveText = "Warsong Shredder", waypoint = serverWaypoint(1, "Ashenvale", "Warsong Shredder", 85.3, 62.22)},
					{objectiveText = "Horde Deforester", waypoint = serverWaypoint(1, "Ashenvale", "Horde Deforester", 84.87, 63.18)},
					{objectiveText = "Horde Scout", waypoint = serverWaypoint(1, "Ashenvale", "Horde Scout", 83.13, 62.06)},
				},
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Sentinel Luciel Starwhisper", 86.0, 44.36),
			},
			{
				questId = 1011,
				text = "Forsaken Diseases (1011)",
				minLevel = 24,
				prerequisiteQuestIds = {4581},
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Kayneth Stillwind", 85.24, 44.71),
				objectiveWaypoint = serverWaypoint(1, "Ashenvale", "Bottle of Disease", 75.31, 71.93),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Kayneth Stillwind", 85.24, 44.71),
			},
			{
				questId = 1022,
				text = "The Howling Vale (1022)",
				minLevel = 25,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Sentinel Melyria Frostshadow", 86.03, 44.12),
				objectiveWaypoint = serverWaypoint(1, "Ashenvale", "Tome of Mel'Thandris", 50.49, 39.13),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Sentinel Melyria Frostshadow", 86.03, 44.12),
			},
			{
				questId = 1037,
				text = "Velinde Starsong (1037)",
				minLevel = 25,
				prerequisiteQuestIds = {1022},
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Sentinel Melyria Frostshadow", 86.03, 44.12),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "Darnassus", "Thyn'tel Bladeweaver", 61.77, 39.18),
				optional = true,
			},
			{
				questId = 1038,
				text = "Velinde's Effects (1038)",
				minLevel = 25,
				prerequisiteQuestIds = {1037},
				pickupWaypoint = serverWaypoint(1, "Darnassus", "Thyn'tel Bladeweaver", 61.77, 39.18),
				objectiveWaypoint = serverWaypoint(1, "Darnassus", "Velinde's Journal", 62.29, 83.29),
				turninWaypoint = serverWaypoint(1, "Darnassus", "Thyn'tel Bladeweaver", 61.77, 39.18),
			},
			{
				questId = 1039,
				text = "The Barrens Port (1039)",
				minLevel = 25,
				prerequisiteQuestIds = {1038},
				pickupWaypoint = serverWaypoint(1, "Darnassus", "Thyn'tel Bladeweaver", 61.77, 39.18),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "The Barrens", "Wharfmaster Dizzywig", 63.35, 38.45),
				optional = true,
			},
			{
				questId = 1040,
				text = "Passage to Booty Bay (1040)",
				minLevel = 25,
				prerequisiteQuestIds = {1039},
				pickupWaypoint = serverWaypoint(1, "The Barrens", "Wharfmaster Dizzywig", 63.35, 38.45),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(2, "Stranglethorn Vale", "Caravaneer Ruzzgot", 27.37, 74.08),
				optional = true,
			},
			{
				questId = 1041,
				text = "The Caravan Road (1041)",
				minLevel = 25,
				prerequisiteQuestIds = {1040},
				pickupWaypoint = serverWaypoint(2, "Stranglethorn Vale", "Caravaneer Ruzzgot", 27.37, 74.08),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(2, "Duskwood", "Clerk Daltry", 72.53, 46.85),
				optional = true,
			},
			{
				questId = 1042,
				text = "The Carevin Family (1042)",
				minLevel = 25,
				prerequisiteQuestIds = {1041},
				pickupWaypoint = serverWaypoint(2, "Duskwood", "Clerk Daltry", 72.53, 46.85),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(2, "Duskwood", "Jonathan Carevin", 75.32, 49.02),
				optional = true,
			},
			{
				questId = 1043,
				text = "The Scythe of Elune (1043)",
				minLevel = 25,
				prerequisiteQuestIds = {1042},
				pickupWaypoint = serverWaypoint(2, "Duskwood", "Jonathan Carevin", 75.32, 49.02),
				objectiveWaypoint = serverWaypoint(2, "Duskwood", "Mound of Dirt", 73.53, 79.14),
				turninWaypoint = serverWaypoint(2, "Duskwood", "Jonathan Carevin", 75.32, 49.02),
			},
			{
				questId = 1044,
				text = "Answered Questions (1044)",
				minLevel = 25,
				prerequisiteQuestIds = {1043},
				pickupWaypoint = serverWaypoint(2, "Duskwood", "Jonathan Carevin", 75.32, 49.02),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "Darnassus", "Thyn'tel Bladeweaver", 61.77, 39.18),
				optional = true,
			},
			{
				questId = 9516,
				text = "Destroy the Legion (9516)",
				minLevel = 27,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Vindicator Vedaar", 86.48, 44.17),
				objectiveWaypoints = {
					{objectiveText = "Mannoroc Lasher", waypoint = serverWaypoint(1, "Ashenvale", "Mannoroc Lasher", 81.31, 79.5)},
					{objectiveText = "Roaming Felguard", waypoint = serverWaypoint(1, "Ashenvale", "Roaming Felguard", 83.52, 77.8)},
					{objectiveText = "Searing Infernal", waypoint = serverWaypoint(1, "Ashenvale", "Searing Infernal", 82.97, 78.57)},
				},
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Vindicator Vedaar", 86.48, 44.17),
			},
			{
				questId = 9520,
				text = "Diabolical Plans (9520)",
				minLevel = 27,
				startItem = "Diabolical Plans",
				startItemId = 23777,
				pickupHint = "Loot Diabolical Plans from Mannoroc Lasher, Roaming Felguard, Searing Infernal, then use it.",
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Diabolical Plans", 82.09, 77.01),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Vindicator Vedaar", 86.48, 44.17),
			},
			{
				questId = 9526,
				text = "Reclaiming Felfire Hill (9526)",
				minLevel = 27,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Gnarl", 84.18, 45.63),
				objectiveWaypoint = serverWaypoint(1, "Ashenvale", "Fertile Dirt Mound", 82.29, 68.05),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Gnarl", 84.18, 45.63),
			},
			{
				questId = 1012,
				text = "Insane Druids (1012)",
				minLevel = 24,
				prerequisiteQuestIds = {1011},
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Kayneth Stillwind", 85.24, 44.71),
				objectiveWaypoints = {
					{objectiveText = "Taneel Darkwood", waypoint = serverWaypoint(1, "Ashenvale", "Taneel Darkwood", 77.18, 73.99)},
					{objectiveText = "Uthil Mooncall", waypoint = serverWaypoint(1, "Ashenvale", "Uthil Mooncall", 77.96, 72.74)},
					{objectiveText = "Mavoris Cloudsbreak", waypoint = serverWaypoint(1, "Ashenvale", "Mavoris Cloudsbreak", 75.05, 74.2)},
				},
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Kayneth Stillwind", 85.24, 44.71),
			},
			{
				questId = 1021,
				text = "Vile Satyr! Dryads in Danger! (1021)",
				minLevel = 26,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Illiyana", 87.1, 43.49),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Anilia", 78.33, 44.82),
			},
			{
				questId = 1031,
				text = "The Branch of Cenarius (1031)",
				minLevel = 26,
				prerequisiteQuestIds = {1021},
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Anilia", 78.33, 44.82),
				objectiveWaypoint = serverWaypoint(1, "Ashenvale", "Branch of Cenarius", 77.99, 42.42),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Illiyana", 87.1, 43.49),
			},
			{
				questId = 1032,
				text = "Satyr Slaying! (1032)",
				minLevel = 26,
				prerequisiteQuestIds = {1031},
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Illiyana", 87.1, 43.49),
				objectiveWaypoint = serverWaypoint(1, "Ashenvale", "Satyr Horns", 78.42, 47.48),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Illiyana", 87.1, 43.49),
			},
			{
				questId = 9522,
				text = "Never Again! (9522)",
				minLevel = 27,
				prerequisiteQuestIds = {9520},
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Vindicator Vedaar", 86.48, 44.17),
				objectiveWaypoints = {
					{objectiveText = "Gorgannon", waypoint = serverWaypoint(1, "Ashenvale", "Gorgannon", 89.79, 76.73)},
					{objectiveText = "Diathorus the Seeker", waypoint = serverWaypoint(1, "Ashenvale", "Diathorus the Seeker", 78.95, 84.67)},
				},
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Vindicator Vedaar", 86.48, 44.17),
			},
		}, true, nil, darkshoreRequiredQuestIds),
	-- Up to 33: its last quests are level 28, still green there, and a Night Elf back from Duskwood at 30 found the step
	-- closed at 31 with Raene's Cleansing (4) to pick up.
	section(18, 33, "Ashenvale: Raene's Cleansing",
		"Follow Raene's search from Teronis' remains through Dartol's Rod and Krolg's furbolg camp; pick up Velene's nearby elemental investigation.",
		{991, 1023, 1024, 1025, 1026, 1027, 1028, 1055, 1029, 1030, 1045, 1046, 1016, 1017}, {
			task(991, "Raene's Cleansing", 18, raene, teronis, teronis,
				{waypointPriority = true, turninPriority = true}),
			task(1023, "Raene's Cleansing", 18, teronis,
				waypoint("Saltspittle murlocs (Glowing Gem)", 20.59, 42.2), raene,
				{prerequisiteQuestIds = {991}, waypointPriority = true, turninPriority = true}),
			task(1024, "Raene's Cleansing", 18, raene, shaeldryn, shaeldryn,
				{prerequisiteQuestIds = {1023}, waypointPriority = true, turninPriority = true}),
			task(1025, "An Aggressive Defense", 18, raene,
				waypoint("Foulweald furbolg camps", 53.0, 62.0), raene,
				{prerequisiteQuestIds = {1023}, waypointPriority = true, turninPriority = true}),
			task(1026, "Raene's Cleansing (4)", 18, shaeldryn,
				waypoint("Crazed Ancients and Worn Chest near Felwood", 54.0, 35.0), shaeldryn,
				{prerequisiteQuestIds = {1024}, useItemId = 5475, useItemName = "Wooden Key",
					waypointPriority = true, turninPriority = true}),
			task(1027, "Raene's Cleansing (5)", 18, shaeldryn,
				waypoint("Rotting Slimes near Dor'Danil", 76.0, 76.0), shaeldryn,
				{prerequisiteQuestIds = {1026}, waypointPriority = true, turninPriority = true}),
			task(1028, "Raene's Cleansing (6)", 18, shaeldryn, hiddenShrine, hiddenShrine,
				{prerequisiteQuestIds = {1027}, useItemId = 5462,
					useItemName = "Dartol's Rod of Transformation", waypointPriority = true, turninPriority = true}),
			task(1055, "Raene's Cleansing (7)", 18, hiddenShrine, nil, shaeldryn,
				{prerequisiteQuestIds = {1028}, navigateToTurnin = true,
					waypointPriority = true, turninPriority = true}),
			task(1029, "Raene's Cleansing (8)", 18, shaeldryn, nil, raene,
				{prerequisiteQuestIds = {1055}, navigateToTurnin = true,
					waypointPriority = true, turninPriority = true}),
			task(1030, "Raene's Cleansing (9)", 18, raene, krolg, krolg,
				{prerequisiteQuestIds = {1029}, useItemId = 5462,
					useItemName = "Dartol's Rod of Transformation", waypointPriority = true, turninPriority = true}),
			task(1045, "Raene's Cleansing (10)", 18, krolg,
				waypoint("Ran Bloodtooth and Bloodtooth Guards", 55.0, 77.0), krolg,
				{prerequisiteQuestIds = {1030}, waypointPriority = true, turninPriority = true}),
			task(1046, "Raene's Cleansing (11)", 18, krolg, nil, raene,
				{prerequisiteQuestIds = {1045}, navigateToTurnin = true,
					waypointPriority = true, turninPriority = true}),
			task(1016, "Elemental Bracers", 20, velene,
				waypoint("Water elementals at Mystral Lake", 48.92, 69.56), velene,
				{useItemId = 5456, useItemName = "Divining Scroll",
					notice = "Collect five Intact Elemental Bracers, then use the Divining Scroll on them.",
					waypointPriority = true, turninPriority = true}),
			task(1017, "Mage Summoner", 20, velene,
				waypoint("Sarilus Foulborne", 48.0, 19.0, "The Barrens"), velene,
				{prerequisiteQuestIds = {1016}, waypointPriority = true, turninPriority = true}),
		}, false, nil, darkshoreRequiredQuestIds),
	section(14, 24, "Ashenvale: Horde at Zoram'gar",
		"Work from Zoram'gar Outpost through the Zoram Strand and nearby Thistlefur village.",
		{6442}, {
			task(6442, "Naga at the Zoram Strand", 14, marukai,
				waypoint("Wrathtail naga", 12.0, 20.0), marukai),
			task(6383, "The Ashenvale Hunt", 20, senani, nil, senani),
			task(2, "Sharptalon's Claw", 20,
				waypoint("Sharptalon", 74.98, 70.06), nil, senani,
				{startItem = "Sharptalon's Claw", startItemId = 16305,
					pickupHint = "Loot Sharptalon's Claw from Sharptalon.",
					prerequisiteQuestIds = {6383}, waypointPriority = true, turninPriority = true}),
			task(23, "Ursangous's Paw", 20,
				waypoint("Ursangous", 42.07, 68.74), nil, senani,
				{startItem = "Ursangous's Paw", startItemId = 16303,
					pickupHint = "Loot Ursangous's Paw from Ursangous.",
					prerequisiteQuestIds = {6383}, waypointPriority = true, turninPriority = true}),
			task(24, "Shadumbra's Head", 20,
				waypoint("Shadumbra", 57.5, 56.05), nil, senani,
				{startItem = "Shadumbra's Head", startItemId = 16304,
					pickupHint = "Loot Shadumbra's Head from Shadumbra.",
					prerequisiteQuestIds = {6383}, waypointPriority = true, turninPriority = true}),
			task(216, "Between a Rock and a Thistlefur", 21, karang,
				waypoint("Thistlefur village", 36.0, 35.0), karang),
					-- Server quests added from tools/guides/generate_zone_tasks.py.
			{
				questId = 6641,
				text = "Vorsha the Lasher (6641)",
				minLevel = 20,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Muglash", 12.06, 34.63),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Warsong Runner", 12.22, 34.22),
			},
			{
				questId = 6462,
				text = "Troll Charm (6462)",
				minLevel = 19,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Mitsuwa", 11.65, 34.85),
				objectiveWaypoint = serverWaypoint(1, "Ashenvale", "Troll Charm", 40.86, 33.64),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Mitsuwa", 11.65, 34.85),
			},
			{
				questId = 6621,
				text = "King of the Foulweald (6621)",
				minLevel = 21,
				prerequisiteQuestIds = {216},
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Karang Amakkar", 11.9, 34.54),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Karang Amakkar", 11.9, 34.54),
			},
		}, true, hordeRaces, nil,
			{{id = "Zoram'gar Outpost", text = "If you have not learned the Zoram'gar Outpost flight path, speak with Andruk."}},
			{zoramgarFlightMaster}),
	section(19, 25, "Ashenvale: Horde at Splintertree Post",
		"Finish the Warsong outpost quests around Splintertree Post, Mystral Lake, and the nearby satyr camps.",
		{6503, 25}, {
			task(6503, "Ashenvale Outrunners", 19, kuraybin,
				waypoint("Ashenvale Outrunners", 73.0, 72.0), kuraybin),
			task(6441, "Satyr Horns", 21, pixel,
				waypoint("Felmusk Satyrs", 67.0, 53.0), pixel),
			task(25, "Stonetalon Standstill", 23, mastok,
				waypoint("Mystral Lake", 48.92, 69.56), mastok,
				{notice = "Defeat the Befouled Water Elementals, then scout the gazebo overlooking the Alliance outpost."}),
			task(6482, "Freedom to Ruul", 19, ruul, yama, yama,
				{notice = "Escort Ruul safely to Yama at Splintertree Post."}),
			task(6544, "Torek's Assault", 20, torek, ertog, ertog,
				{notice = "Protect Torek during the assault, then report to Ertog at Splintertree Post."}),
					-- Server quests added from tools/guides/generate_zone_tasks.py.
			{
				questId = 9428,
				text = "Report to Splintertree Post (9428)",
				minLevel = 18,
				races = {"BloodElf"},
				pickupWaypoint = serverWaypoint(1, "Orgrimmar", "Ambassador Dawnsinger", 31.61, 38.38),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Advisor Sunsworn", 71.33, 67.69),
				optional = true,
			},
			{
				questId = 1918,
				text = "The Befouled Element (1918)",
				minLevel = 23,
				startItem = "Befouled Water Globe",
				startItemId = 16408,
				pickupHint = "Loot Befouled Water Globe from Tideress, then use it.",
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Befouled Water Globe", 45.88, 70.62),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Mastok Wrilehiss", 73.67, 60.0),
			},
			{
				questId = 824,
				text = "Je'neu of the Earthen Ring (824)",
				minLevel = 23,
				prerequisiteQuestIds = {1918},
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Mastok Wrilehiss", 73.67, 60.0),
				navigateToTurnin = true,
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Je'neu Sancrea", 11.56, 34.29),
			},
			{
				questId = 6571,
				text = "Warsong Supplies (6571)",
				minLevel = 22,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Locke Okarr", 71.4, 67.63),
				objectiveWaypoints = {
					{objectiveText = "Warsong Saw Blades", waypoint = pixel},
					{objectiveText = "Warsong Axe Shipment", waypoint = serverWaypoint(2, "Stranglethorn Vale", "Warsong Axe Shipment at Wharfmaster Lozgil, Booty Bay", 26.43, 73.3)},
					{objectiveText = "Warsong Oil", waypoint = serverWaypoint(1, "Ashenvale", "Warsong Oil", 79.47, 50.74)},
					{objectiveText = "Logging Rope", waypoint = serverWaypoint(1, "Ashenvale", "Logging Rope", 38.68, 39.21)},
				},
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Locke Okarr", 71.4, 67.63),
			},
			{
				questId = 247,
				text = "The Hunt Completed (247)",
				minLevel = 20,
				prerequisiteQuestIds = {2, 23, 24},
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Senani Thunderheart", 73.78, 61.46),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Senani Thunderheart", 73.78, 61.46),
			},
			{
				questId = 6504,
				text = "The Lost Pages (6504)",
				minLevel = 23,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Gurda Ragescar", 70.01, 71.16),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Gurda Ragescar", 70.01, 71.16),
			},
			{
				questId = 9534,
				text = "Destroy the Legion (9534)",
				minLevel = 27,
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Valusha", 73.23, 60.39),
				objectiveWaypoints = {
					{objectiveText = "Mannoroc Lasher", waypoint = serverWaypoint(1, "Ashenvale", "Mannoroc Lasher", 81.31, 79.5)},
					{objectiveText = "Roaming Felguard", waypoint = serverWaypoint(1, "Ashenvale", "Roaming Felguard", 83.52, 77.8)},
					{objectiveText = "Searing Infernal", waypoint = serverWaypoint(1, "Ashenvale", "Searing Infernal", 82.97, 78.57)},
				},
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Valusha", 73.23, 60.39),
			},
			{
				questId = 9535,
				text = "Diabolical Plans (9535)",
				minLevel = 27,
				startItem = "Diabolical Plans",
				startItemId = 23797,
				pickupHint = "Loot Diabolical Plans from Mannoroc Lasher, Roaming Felguard, Searing Infernal, then use it.",
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Diabolical Plans", 82.09, 77.01),
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Valusha", 73.23, 60.39),
			},
			{
				questId = 9536,
				text = "Never Again! (9536)",
				minLevel = 27,
				prerequisiteQuestIds = {9535},
				pickupWaypoint = serverWaypoint(1, "Ashenvale", "Valusha", 73.23, 60.39),
				objectiveWaypoints = {
					{objectiveText = "Gorgannon", waypoint = serverWaypoint(1, "Ashenvale", "Gorgannon", 89.79, 76.73)},
					{objectiveText = "Diathorus the Seeker", waypoint = serverWaypoint(1, "Ashenvale", "Diathorus the Seeker", 78.95, 84.67)},
				},
				turninWaypoint = serverWaypoint(1, "Ashenvale", "Valusha", 73.23, 60.39),
			},
		}, false, hordeRaces, nil,
			{{id = "Splintertree Post", text = "If you have not learned the Splintertree Post flight path, speak with Vhulgra."}},
			{splintertreeFlightMaster}),
})