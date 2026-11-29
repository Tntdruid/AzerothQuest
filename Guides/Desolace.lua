local addon = AzerothQuest
if not addon then return end

-- Desolace (levels 30-40). Quest givers, objectives and chains follow the AzerothCore server data
-- (tools/guides/server_quest_info.py, generate_zone_tasks.py); coordinates are 3.3.5 map percentages.
-- Summoned objectives without a server spawn use their summoning object instead (Serpent Statue,
-- Ghost Magnet focus, Hand of Iruxos Crystal, Demon Portals).
local allianceRaces = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local hordeRaces = {"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}
local continentByZone = {
	Desolace = 1,
	Orgrimmar = 1,
	["The Barrens"] = 1,
	["Thousand Needles"] = 1,
	["Hillsbrad Foothills"] = 2,
	Ironforge = 2,
	["Stormwind City"] = 2,
	["Stranglethorn Vale"] = 2,
	["Swamp of Sorrows"] = 2,
}

local function waypoint(zone, text, x, y)
	return {continent = continentByZone[zone], mapZone = zone, text = text, x = x, y = y}
end

local function desolace(text, x, y)
	return waypoint("Desolace", text, x, y)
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

local function section(minLevel, maxLevel, zone, text, tasks, races, flightPath)
	local questIds = {}
	for _, questTask in ipairs(tasks) do
		if type(questTask) == "table" and questTask.questId then
			questIds[#questIds + 1] = questTask.questId
		end
	end
	local step = {
		minLevel = minLevel,
		maxLevel = maxLevel,
		questIds = questIds,
		races = races,
		tasks = tasks,
		text = text,
		zone = zone,
	}
	if flightPath then
		step.flightPaths = {{id = flightPath.waypoint.flightPathId, text = flightPath.reminder}}
		step.waypoints = {flightPath.waypoint}
	end
	return step
end

local function flightMaster(text, x, y, id, reminder)
	local result = desolace(text, x, y)
	result.flightPathId = id
	return {waypoint = result, reminder = reminder}
end

-- Shared places
local warug = desolace("Warug", 74.97, 68.16)
local uthek = desolace("Uthek the Wise", 36.22, 79.25)
local smeed = desolace("Smeed Scrabblescrew", 60.86, 61.86)
local cork = desolace("Cork Gizelton", 66.78, 58.13)
local hornizz = desolace("Hornizz Brimbuzzle", 47.83, 61.83)
local azore = desolace("Azore Aldamort", 38.88, 27.16)
local bibbly = desolace("Bibbly F'utzbuckle", 62.33, 38.99)
local kodoGraveyard = desolace("Kodo Graveyard", 51.14, 60.02)
local thunderAxe = desolace("Thunder Axe Fortress", 54.44, 33.21)

-- The centaur clans: Magram (Warug) and Gelkis (Uthek). Killing one clan raises standing with the
-- other, so most players follow one. Both are optional; Khan Hratha has no verified spawn and the
-- Gelkis Ongeku leg needs a Draenethyst Shard from Swamp of Sorrows.
local function clanTasks()
	return {
		task(1369, "Broken Tears", 30, warug, desolace("Tear of Theradras", 39.31, 93.98), warug,
			{optional = true, waypointPriority = true}),
		task(1371, "Gizmo for Warug", 30, warug, nil, warug,
			{optional = true, prerequisiteQuestIds = {1369},
			notice = "Needs an Advanced Target Dummy (Engineering, or the Auction House)."}),
		task(1375, "Khan Shaka", 30, warug, desolace("Khan Shaka", 40.49, 95.49), warug,
			{optional = true, prerequisiteQuestIds = {1371}, waypointPriority = true}),
		task(1381, "Khan Hratha", 30, warug, nil, warug,
			{optional = true, prerequisiteQuestIds = {1375},
			notice = "Khan Hratha drops the Maraudine Key Fragment; his location is not in the server data."}),
		task(1370, "Stealing Supplies", 30, uthek, desolace("Sack of Meat (Magram Village)", 70.9, 75.44), uthek,
			{optional = true, waypointPriority = true}),
		task(1373, "Ongeku", 30, uthek, waypoint("Swamp of Sorrows", "Ongeku (Draenethyst Shard)", 65.07, 21.97), uthek,
			{optional = true, prerequisiteQuestIds = {1370},
			notice = "Ongeku is in Swamp of Sorrows; take this when your route goes there."}),
		task(1374, "Khan Jehn", 30, uthek, desolace("Khan Jehn", 65.95, 80.41), uthek,
			{optional = true, prerequisiteQuestIds = {1373}}),
		task(1380, "Khan Hratha", 30, uthek, nil, uthek,
			{optional = true, prerequisiteQuestIds = {1374},
			notice = "Khan Hratha drops the Maraudine Key Fragment; his location is not in the server data."}),
	}
end

-- Neutral goblin and caravan quests around Kormek's Hut and the Kodo Graveyard.
local function southernTasks()
	return {
		task(5501, "Bone Collector", 29, bibbly, desolace("Kodo Bones", 51.14, 60.02), bibbly),
		task(5561, "Kodo Roundup", 30, smeed, kodoGraveyard, smeed,
			{useItemId = 13892, useItemName = "Kodo Kombobulator",
			notice = "Use the Kodo Kombobulator on Aged, Dying or Ancient Kodos, then lead them to Smeed."}),
		task(6132, "Get Me Out of Here!", 34, desolace("Melizza Brimbuzzle", 33.95, 53.5), nil, hornizz,
			{navigateToTurnin = true, notice = "Escort Melizza out of the Magram camp to Hornizz."}),
		task(6134, "Ghost-o-plasm Round Up", 34, hornizz, desolace("Magram graveyard (Ghost Magnets)", 63.5, 91.62),
			hornizz, {useItemId = 15848, useItemName = "Crate of Ghost Magnets"}),
		task(5821, "Bodyguard for Hire", 30, cork, nil, smeed,
			{optional = true, navigateToTurnin = true,
			notice = "Escort the Gizelton Caravan past the Kolkar village; it leaves Kormek's Hut on a timer."}),
		task(5943, "Gizelton Caravan", 32, desolace("Rigger Gizelton (caravan)", 66.72, 58.62), nil, smeed,
			{optional = true, navigateToTurnin = true,
			notice = "Rigger travels with the caravan; escort it through Mannoroc Coven."}),
	}
end

-- Ethel Rethor and Ranazjar Isle on the west coast.
local function westCoastTasks()
	return {
		task(5741, "Sceptre of Light", 30, azore, desolace("Burning Blade Seer (Sceptre of Light)", 55.17, 30.15), azore),
		task(6027, "Book of the Ancients", 30, azore, desolace("Serpent Statue (summons Lord Kragaru)", 28.24, 6.66), azore,
			{prerequisiteQuestIds = {5741}}),
		task(6161, "Claim Rackmore's Treasure!", 30, desolace("Rackmore's Log", 36.07, 30.41), nil,
			desolace("Rackmore's Chest", 30.0, 8.71), {objectiveWaypoints = {
				{objectiveText = "Rackmore's Silver Key", waypoint = desolace("Drysnap crabs (Silver Key)", 20.41, 69.94)},
				{objectiveText = "Rackmore's Golden Key", waypoint = desolace("Slitherblade naga (Golden Key)", 33.04, 15.03)},
			}}),
	}
end

-- Alliance
local pentigast = desolace("Captain Pentigast", 66.66, 10.93)
local melkins = desolace("Corporal Melkins", 66.74, 10.87)
local vahlarriel = desolace("Vahlarriel Demonslayer", 66.44, 11.82)
local malemChest = desolace("Malem Chest", 56.52, 17.84)
local dalinda = desolace("Dalinda Malem", 54.86, 26.13)
local kreldig = desolace("Kreldig Ungor", 66.2, 9.63)
local karnitolChest = desolace("Karnitol's Chest", 36.11, 30.45)
local anton = desolace("Brother Anton", 66.52, 7.91)
local roetten = waypoint("Ironforge", "Roetten Stonehammer", 69.95, 21.26)
local nijelsPoint = flightMaster("Baritanas Skyriver (flight master)", 64.66, 10.54, "Nijel's Point",
	"If you have not learned the Nijel's Point flight path, speak with Baritanas Skyriver.")

local allianceNorth = {
	"Set your hearthstone at Innkeeper Lyshaerya in Nijel's Point (66.3, 6.6).",
	task(1453, "Reclaimers' Business in Desolace", 30, roetten, nil, kreldig,
		{optional = true, navigateToTurnin = true,
		notice = "Starts in Ironforge; take it before you travel. It unlocks Kreldig's Reclaimers and Karnitol quests."}),
	task(1437, "Vahlarriel's Search", 30, vahlarriel, nil, malemChest, {navigateToTurnin = true, waypointPriority = true}),
	task(1465, "Vahlarriel's Search", 30, malemChest, nil, vahlarriel,
		{prerequisiteQuestIds = {1437}, navigateToTurnin = true, waypointPriority = true}),
	task(1438, "Vahlarriel's Search", 30, vahlarriel, nil, dalinda,
		{prerequisiteQuestIds = {1465}, navigateToTurnin = true, waypointPriority = true}),
	task(1439, "Search for Tyranis", 30, dalinda, desolace("Tyranis Malem (Thunder Axe Fortress)", 53.01, 29.08), dalinda,
		{prerequisiteQuestIds = {1438}, waypointPriority = true}),
	task(1440, "Return to Vahlarriel", 30, dalinda, nil, vahlarriel,
		{prerequisiteQuestIds = {1439}, navigateToTurnin = true, waypointPriority = true,
		notice = "Escort Dalinda out of Thunder Axe Fortress."}),
	task(1387, "Centaur Bounty", 30, melkins, desolace("Kolkar and Magram centaurs (Centaur Ears)", 65.59, 70.3), melkins),
	task(1458, "Reagents for Reclaimers Inc.", 30, kreldig, nil, kreldig, {optional = true, prerequisiteQuestIds = {1453},
		objectiveWaypoints = {
			{objectiveText = "Hatefury Claw", waypoint = desolace("Hatefury satyrs (Sargeron)", 75.29, 19.28)},
			{objectiveText = "Hatefury Horn", waypoint = desolace("Hatefury satyrs (Sargeron)", 75.29, 19.28)},
		}}),
	task(1459, "Reagents for Reclaimers Inc.", 30, kreldig, nil, kreldig, {optional = true, prerequisiteQuestIds = {1458},
		objectiveWaypoints = {
			{objectiveText = "Scorpashi Venom", waypoint = desolace("Scorpashi scorpids", 63.6, 37.61)},
			{objectiveText = "Aged Kodo Hide", waypoint = desolace("Aged Kodos", 51.95, 56.1)},
		}}),
	task(1454, "The Karnitol Shipwreck", 30, kreldig, nil, karnitolChest,
		{optional = true, prerequisiteQuestIds = {1453}, navigateToTurnin = true}),
	task(1455, "The Karnitol Shipwreck", 30, karnitolChest, nil, kreldig,
		{optional = true, prerequisiteQuestIds = {1454}, navigateToTurnin = true}),
	task(1456, "The Karnitol Shipwreck", 30, kreldig, desolace("Karnitol's Satchel (Ranazjar Isle)", 30.7, 10.98), kreldig,
		{optional = true, prerequisiteQuestIds = {1455}}),
	task(1457, "The Karnitol Shipwreck", 30, kreldig, nil, roetten,
		{optional = true, prerequisiteQuestIds = {1456}, navigateToTurnin = true}),
}
for _, westTask in ipairs(westCoastTasks()) do
	allianceNorth[#allianceNorth + 1] = westTask
end

local allianceSouth = {
	task(1382, "Strange Alliance", 30, pentigast, nil, uthek,
		{optional = true, manualChoice = true, navigateToTurnin = true,
		notice = "Gelkis route: siding with Uthek's clan. Brutal Politics is the Magram route."}),
	task(1384, "Raid on the Kolkar", 30, uthek, desolace("Kolkar centaurs (Crude Charms)", 71.54, 45.46), uthek,
		{optional = true, prerequisiteQuestIds = {1382}, supersededByQuestIds = {1370}}),
	task(1385, "Brutal Politics", 30, pentigast, nil, warug,
		{optional = true, manualChoice = true, navigateToTurnin = true,
		notice = "Magram route: siding with Warug's clan. Strange Alliance is the Gelkis route."}),
	task(1386, "Assault on the Kolkar", 30, warug, nil, warug, {optional = true, prerequisiteQuestIds = {1385},
		supersededByQuestIds = {1369}, objectiveWaypoints = {
			{objectiveText = "Kolkar Centaur", waypoint = desolace("Kolkar Centaur", 69.35, 46.87)},
			{objectiveText = "Kolkar Scout", waypoint = desolace("Kolkar Scout", 69.39, 44.42)},
			{objectiveText = "Kolkar Mauler", waypoint = desolace("Kolkar Mauler", 72.26, 44.71)},
		}}),
	task(1466, "Reagents for Reclaimers Inc.", 30, kreldig, nil, kreldig, {optional = true, prerequisiteQuestIds = {1459},
		objectiveWaypoints = {
			{objectiveText = "Felhound Brain", waypoint = desolace("Felhounds (Mannoroc Coven)", 58.26, 75.54)},
			{objectiveText = "Nether Wing", waypoint = desolace("Nether Sisters (Mannoroc Coven)", 50.6, 76.93)},
			{objectiveText = "Doomwarder Blood", waypoint = desolace("Doomwarders (Mannoroc Coven)", 51.79, 83.52)},
		}}),
	task(1467, "Reagents for Reclaimers Inc.", 30, kreldig, nil, roetten,
		{optional = true, prerequisiteQuestIds = {1466}, navigateToTurnin = true}),
	task(6141, "Brother Anton", 34, waypoint("Stormwind City", "Brother Crowley", 52.58, 43.35), nil, anton,
		{optional = true, navigateToTurnin = true, supersededByQuestIds = {261}}),
	task(261, "Down the Scarlet Path", 34, anton, desolace("Undead Ravagers", 63.86, 88.83), anton),
	task(1052, "Down the Scarlet Path", 34, anton, nil,
		waypoint("Hillsbrad Foothills", "Raleigh the Devout", 51.47, 58.35),
		{optional = true, prerequisiteQuestIds = {261}, navigateToTurnin = true}),
}
for _, list in ipairs({clanTasks(), southernTasks()}) do
	for _, sharedTask in ipairs(list) do
		allianceSouth[#allianceSouth + 1] = sharedTask
	end
end
-- Each faction reaches the clan chains through its own lead-in quests.
for _, clanTask in ipairs(allianceSouth) do
	if clanTask.questId == 1369 then clanTask.prerequisiteQuestIds = {1386} end
	if clanTask.questId == 1370 then clanTask.prerequisiteQuestIds = {1384} end
end
allianceSouth[#allianceSouth + 1] = "Hearth back to Nijel's Point or fly out when Desolace is done."

-- Horde
local takata = desolace("Takata Steelblade", 52.57, 54.39)
local maurin = desolace("Maurin Bonesplitter", 52.25, 53.44)
local felgur = desolace("Felgur Twocuts", 56.19, 59.57)
local gurda = desolace("Gurda Wildmane", 56.29, 59.68)
local nataka = desolace("Nataka Longhorn", 55.41, 55.81)
local jinar = desolace("Jinar'Zillen", 22.45, 73.12)
local taiga = desolace("Taiga Wisemane", 25.82, 68.21)
local keldran = waypoint("Orgrimmar", "Keldran", 22.56, 52.63)
local regthar = waypoint("The Barrens", "Regthar Deathgate", 45.34, 28.41)
local shadowprey = flightMaster("Thalon (flight master)", 21.6, 74.13, "Shadowprey Village",
	"If you have not learned the Shadowprey Village flight path, speak with Thalon.")

local hordeGhostWalker = {
	task(1431, "Alliance Relations", 30, waypoint("Orgrimmar", "Craven Drok", 51.3, 45.9), nil, keldran,
		{optional = true, navigateToTurnin = true,
		notice = "Starts in Orgrimmar; take it before you travel. It unlocks Maurin's Burning of Spirits."}),
	task(1432, "Alliance Relations", 30, keldran, nil, takata,
		{optional = true, prerequisiteQuestIds = {1431}, navigateToTurnin = true}),
	task(1433, "Alliance Relations", 30, takata, nil, maurin,
		{optional = true, prerequisiteQuestIds = {1432}, navigateToTurnin = true, waypointPriority = true}),
	task(1434, "Befouled by Satyr", 25, takata, nil, takata, {objectiveWaypoints = {
		{objectiveText = "Hatefury Rogue", waypoint = desolace("Hatefury Rogue", 73.81, 16.77)},
		{objectiveText = "Hatefury Felsworn", waypoint = desolace("Hatefury Felsworn", 75.29, 19.28)},
		{objectiveText = "Hatefury Betrayer", waypoint = desolace("Hatefury Betrayer", 77.63, 17.94)},
		{objectiveText = "Hatefury Hellcaller", waypoint = desolace("Hatefury Hellcaller", 76.02, 19.85)},
	}}),
	task(1435, "The Burning of Spirits", 25, maurin, thunderAxe, maurin,
		{optional = true, prerequisiteQuestIds = {1433}, waypointPriority = true, useItemId = 6436,
		useItemName = "Burning Gem",
		notice = "Use the Burning Gem on Burning Blade cultists when they are nearly dead."}),
	task(1436, "Alliance Relations", 30, takata, nil, keldran,
		{optional = true, prerequisiteQuestIds = {1435}, navigateToTurnin = true}),
	task(1361, "Regthar Deathgate", 30, waypoint("Hillsbrad Foothills", "Krusk", 63.24, 20.66), nil, regthar,
		{optional = true, navigateToTurnin = true,
		notice = "Also offered by Belgrom Rockmaul and Vol'jin in Orgrimmar."}),
	task(1362, "The Kolkar of Desolace", 30, regthar, nil, felgur, {optional = true, navigateToTurnin = true}),
	task(1365, "Khan Dez'hepah", 30, felgur, desolace("Khan Dez'hepah", 73.38, 41.62), felgur),
	task(1366, "Centaur Bounty", 30, felgur, desolace("Kolkar and Magram centaurs (Centaur Ears)", 65.59, 70.3), felgur,
		{prerequisiteQuestIds = {1365}}),
	task(1480, "The Corrupter", 25, thunderAxe, nil, maurin, {waypointPriority = true,
		startItem = "Flayed Demon Skin", startItemId = 20310,
		pickupHint = "Loot the Flayed Demon Skin from Burning Blade cultists in Thunder Axe Fortress, then use it."}),
	task(1481, "The Corrupter", 25, maurin, desolace("Hatefury Shadowstalkers (Scalp)", 75.33, 21.26), maurin,
		{prerequisiteQuestIds = {1480}, waypointPriority = true}),
	task(1482, "The Corrupter", 25, maurin, desolace("Slitherblade naga (Oracle Crystal)", 31.57, 15.6), maurin,
		{prerequisiteQuestIds = {1481}, waypointPriority = true}),
	task(1484, "The Corrupter", 25, maurin, nil, takata,
		{prerequisiteQuestIds = {1482}, navigateToTurnin = true, waypointPriority = true}),
	task(1488, "The Corrupter", 25, takata, nil, takata, {prerequisiteQuestIds = {1484}, waypointPriority = true,
		objectiveWaypoints = {
			{objectiveText = "Lord Azrethoc", waypoint = desolace("Lord Azrethoc", 56.95, 75.74)},
			{objectiveText = "Jugkar Grim'rod", waypoint = desolace("Jugkar Grim'rod", 55.91, 77.76)},
		}}),
	task(5361, "Family Tree", 32, waypoint("Thousand Needles", "Cliffwatcher Longhorn", 45.67, 50.74), nil, nataka,
		{optional = true, navigateToTurnin = true}),
	task(5386, "Catch of the Day", 32, nataka, jinar, nataka,
		{notice = "Jinar'Zillen in Shadowprey Village gives you the fish bucket."}),
	task(5421, "Fish in a Bucket", 25, jinar, desolace("Drysnap crabs and Shellfish Traps", 20.41, 69.94), jinar,
		{optional = true, activeParentQuestIds = {5386}}),
	task(1367, "Magram Alliance", 30, gurda, nil, warug,
		{optional = true, manualChoice = true, navigateToTurnin = true, supersededByQuestIds = {1369},
		notice = "Magram route: siding with Warug's clan. Gelkis Alliance is the Gelkis route."}),
	task(1368, "Gelkis Alliance", 30, gurda, nil, uthek,
		{optional = true, manualChoice = true, navigateToTurnin = true, supersededByQuestIds = {1370},
		notice = "Gelkis route: siding with Uthek's clan. Magram Alliance is the Magram route."}),
}
for _, westTask in ipairs(westCoastTasks()) do
	hordeGhostWalker[#hordeGhostWalker + 1] = westTask
end

local hordeShadowprey = {
	"Set your hearthstone at Innkeeper Sikewa in Shadowprey Village (24.1, 68.2).",
	task(6142, "Clam Bait", 31, desolace("Mai'Lahii", 22.64, 71.97),
		desolace("Coastal crawlers (Soft-shelled Clam Meat)", 30.96, 35.75), desolace("Mai'Lahii", 22.64, 71.97)),
	task(6143, "Other Fish to Fry", 32, desolace("Drulzegar Skraghook", 23.32, 72.87), nil,
		desolace("Drulzegar Skraghook", 23.32, 72.87), {objectiveWaypoints = {
			{objectiveText = "Slitherblade Myrmidon", waypoint = desolace("Slitherblade Myrmidon", 32.74, 14.68)},
			{objectiveText = "Slitherblade Naga", waypoint = desolace("Slitherblade Naga", 36.25, 23.14)},
			{objectiveText = "Slitherblade Sorceress", waypoint = desolace("Slitherblade Sorceress", 31.42, 22.13)},
		}}),
	task(5381, "Hand of Iruxos", 32, taiga, desolace("Hand of Iruxos Crystal (Thunder Axe Fortress)", 54.95, 26.66), taiga,
		{waypointPriority = true, useItemId = 14523, useItemName = "Demon Pick",
		notice = "Use the Demon Pick on the red crystal, then take the Demon Box from the Demon Spirit."}),
	task(5581, "Portals of the Legion", 32, taiga, desolace("Demon Portals (Mannoroc Coven)", 52.65, 79.5), taiga,
		{prerequisiteQuestIds = {5381}, waypointPriority = true, useItemId = 14547, useItemName = "Hand of Iruxos",
		notice = "Use the Hand of Iruxos at a portal and defeat its guardian to banish it."}),
	task(5763, "Hunting in Stranglethorn", 28, desolace("Roon Wildmane", 25.05, 72.27), nil,
		waypoint("Stranglethorn Vale", "Hemet Nesingwary Jr.", 35.66, 10.81), {optional = true, navigateToTurnin = true}),
}
for _, list in ipairs({clanTasks(), southernTasks()}) do
	for _, sharedTask in ipairs(list) do
		hordeShadowprey[#hordeShadowprey + 1] = sharedTask
	end
end
for _, clanTask in ipairs(hordeShadowprey) do
	if clanTask.questId == 1369 then clanTask.prerequisiteQuestIds = {1367} end
	if clanTask.questId == 1370 then clanTask.prerequisiteQuestIds = {1368} end
end
hordeShadowprey[#hordeShadowprey + 1] = "Hearth back to Shadowprey Village or fly out when Desolace is done."

addon:RegisterGuideSection("kalimdor", {
	section(30, 36, "Desolace: Nijel's Point",
		"Set up in Nijel's Point. Find Tyranis and Dalinda Malem in Thunder Axe Fortress, follow Kreldig's "
		.. "Reclaimers to the Karnitol shipwreck, and help Azore Aldamort at Ethel Rethor.",
		allianceNorth, allianceRaces, nijelsPoint),
	section(32, 40, "Desolace: Centaur clans and the south",
		"Pick a centaur clan, Gelkis or Magram, then work the Kodo Graveyard, the goblins at Kormek's Hut and "
		.. "the demons of Mannoroc Coven.",
		allianceSouth, allianceRaces),
	section(30, 36, "Desolace: Ghost Walker Post",
		"Start at Ghost Walker Post: follow Takata and Maurin through Thunder Axe Fortress and the Corrupter "
		.. "chain, and help Azore Aldamort at Ethel Rethor.",
		hordeGhostWalker, hordeRaces),
	section(32, 40, "Desolace: Shadowprey Village and the south",
		"Settle in at Shadowprey Village, close the Mannoroc Coven portals, pick a centaur clan, and finish the "
		.. "Kodo Graveyard and Kormek's Hut quests.",
		hordeShadowprey, hordeRaces, shadowprey),
})
