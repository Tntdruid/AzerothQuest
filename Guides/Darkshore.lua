local addon = AzerothQuest
if not addon then return end

local allianceRaces = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}

local function waypoint(continent, zone, text, x, y)
	return {continent = continent, mapZone = zone, text = text, x = x, y = y}
end

local function darkshore(text, x, y)
	return waypoint(1, "Darkshore", text, x, y)
end

local function flightPathWaypoint(value, flightPathId)
	value.flightPathId = flightPathId
	return value
end

local function ashenvale(text, x, y)
	return waypoint(1, "Ashenvale", text, x, y)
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

local function section(minLevel, maxLevel, zone, text, requiredQuestIds, tasks, flightPaths, waypoints,
	prerequisiteQuestIds)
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
		flightPaths = flightPaths,
		maxLevel = maxLevel,
		minLevel = minLevel,
		prerequisiteQuestIds = prerequisiteQuestIds,
		questIds = questIds,
		races = allianceRaces,
		waypoints = waypoints,
		tasks = tasks,
		text = text,
		zone = zone,
	}
end

local auberdine = darkshore("Auberdine", 37.4, 43.5)
local glynda = darkshore("Sentinel Glynda Nal'Shea", 37.71, 43.39)
local tharnariun = darkshore("Tharnariun Treetender", 38.84, 43.42)
local terenthis = darkshore("Terenthis", 39.37, 43.48)
local thundris = darkshore("Thundris Windweaver", 37.4, 40.13)
local gwennyth = darkshore("Gwennyth Bly'Leggonde", 36.62, 45.59)
local auberdineFlightMaster = flightPathWaypoint(
	darkshore("Caylais Moonfeather (flight master)", 36.34, 45.58), "Auberdine")
local innkeeper = darkshore("Innkeeper Shaussiy", 37.04, 44.13)
local onu = darkshore("Onu", 43.55, 76.29)
local barithras = darkshore("Barithras Moonshade", 37.32, 43.64)
local asterion = darkshore("Asterion", 44.17, 36.29)
local hollee = darkshore("Archaeologist Hollee", 37.44, 41.84)
local balthule = darkshore("Balthule Shadowstrike", 54.97, 24.89)
local delgren = ashenvale("Delgren the Purifier", 26.2, 38.7)
local gerrig = waypoint(2, "Ironforge", "Gerrig Bonegrip", 50.83, 5.62)
local flagongut = waypoint(2, "Wetlands", "Archaeologist Flagongut", 10.84, 60.43)
local greywhisker = waypoint(1, "Darnassus", "Chief Archaeologist Greywhisker", 31.24, 84.51)
local therysil = ashenvale("Therysil", 22.64, 51.92)
local liladris = ashenvale("Liladris Moonriver", 27.26, 35.58)
local onaeya = ashenvale("Sentinel Onaeya", 26.6, 36.73)

addon:RegisterGuideSection("kalimdor", {
	section(10, 15, "Darkshore: Auberdine and the coast",
		"Set up at Auberdine, pick up Washed Ashore from Gwennyth, and search the shore just south of town. Then follow the Red Crystal, Tharnariun, and Blackwood quests while collecting nearby coastal quests.",
		{2118, 2138, 2139, 4811, 4812, 4813, 984, 985, 4761, 4762, 4763}, {
			task(2118, "Plagued Lands", 10, tharnariun,
				darkshore("Rabid Thistle Bears", 48.4, 30.7), tharnariun,
				{waypointPriority = true, turninPriority = true,
					notice = "Use Tharnariun's Hope on a Rabid Thistle Bear to capture it."}),
			task(2138, "Cleansing of the Infected", 10, tharnariun,
				darkshore("Rabid Thistle Bears", 48.4, 30.7), tharnariun,
				{prerequisiteQuestIds = {2118}, waypointPriority = true, turninPriority = true}),
			task(2139, "Tharnariun's Hope", 10, tharnariun,
				darkshore("Den Mother", 51.5, 38.2), tharnariun,
				{prerequisiteQuestIds = {2138}, waypointPriority = true, turninPriority = true}),
			task(4811, "The Red Crystal", 12, glynda,
				darkshore("Mysterious Red Crystal", 47.24, 48.68), glynda,
				{waypointPriority = true, turninPriority = true}),
			task(4812, "As Water Cascades", 12, glynda,
				darkshore("Auberdine Moonwell", 37.78, 44.03), darkshore("Mysterious Red Crystal", 47.32, 48.68),
				{prerequisiteQuestIds = {4811}, waypointPriority = true, turninPriority = true,
					notice = "Fill the Empty Water Tube at the Auberdine moonwell before using it at the crystal."}),
			task(4813, "The Fragments Within", 12, darkshore("Mysterious Red Crystal", 47.32, 48.68), nil, glynda,
				{prerequisiteQuestIds = {4812}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
			task(984, "How Big a Threat? (1)", 10, terenthis,
				darkshore("Blackwood furbolg camps", 40.3, 53.0), terenthis,
				{waypointPriority = true, turninPriority = true}),
			task(985, "How Big a Threat? (2)", 10, terenthis,
				darkshore("Blackwood Pathfinders and Windtalkers", 40.3, 53.0), terenthis,
				{prerequisiteQuestIds = {984}, waypointPriority = true, turninPriority = true}),
			task(986, "A Lost Master (1)", 10, terenthis,
				darkshore("Southern Moonstalker Sires and Matriarchs", 43.03, 90.77), terenthis,
				{prerequisiteQuestIds = {985}, objectiveWaypoints = {
					{objectiveText = "Fine Moonstalker Pelts", waypoint = darkshore("Southern Moonstalker Sires and Matriarchs", 43.03, 90.77)},
					{objectiveText = "Fine Moonstalker Pelts", waypoint = darkshore("Northern Moonstalker Sires and Matriarchs", 60.92, 13.41)},
				}, waypointPriority = true, turninPriority = true}),
			task(993, "A Lost Master (2)", 10, terenthis,
				darkshore("Volcor", 45.01, 85.3), darkshore("Volcor", 45.01, 85.3),
				{prerequisiteQuestIds = {986}, navigateToTurnin = true,
					waypointPriority = true, turninPriority = true}),
			task(994, "Escape Through Force", 10, darkshore("Volcor", 45.01, 85.3),
				darkshore("Volcor's escape route", 45.01, 85.3), terenthis,
				{prerequisiteQuestIds = {993}, manualChoice = true, supersededByQuestIds = {995},
					waypointPriority = true, turninPriority = true,
					notice = "Escort Volcor to the road, then report to Terenthis."}),
			task(995, "Escape Through Stealth", 10, darkshore("Volcor", 45.01, 85.3),
				darkshore("Furbolg cave exit", 45.01, 85.3), terenthis,
				{prerequisiteQuestIds = {993}, manualChoice = true, supersededByQuestIds = {994},
					waypointPriority = true, turninPriority = true,
					notice = "Escape the cave and meet Terenthis in Auberdine."}),
			task(4761, "Thundris Windweaver", 11, terenthis, nil, thundris,
				{prerequisiteQuestIds = {984}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
			task(4762, "The Cliffspring River", 11, thundris,
				darkshore("Cliffspring waterfall pool", 50.9, 25.7), thundris,
				{prerequisiteQuestIds = {4761}, waypointPriority = true, turninPriority = true}),
			task(4763, "The Blackwood Corrupted", 15, thundris,
				darkshore("Blackwood Furbolg North Bonfire", 52.39, 33.41), thundris,
				{prerequisiteQuestIds = {4762}, objectiveWaypoints = {
					{objectiveText = "Blackwood Fruit", waypoint = darkshore("Blackwood Fruit Stores", 52.86, 33.42)},
					{objectiveText = "Blackwood Nut", waypoint = darkshore("Blackwood Nut Stores", 51.83, 33.5)},
					{objectiveText = "Blackwood Grain", waypoint = darkshore("Blackwood Grain Stores", 50.66, 34.94)},
				}, useItemId = 12347, useItemName = "Filled Cleansing Bowl",
					notice = "Fill the bowl at Auberdine's moonwell, collect the Blackwood samples, then use it at the northern camp."}),
			task(982, "Deep Ocean, Vast Sea", 13, darkshore("Gorbold Steelhand", 38.11, 41.17), nil,
				darkshore("Gorbold Steelhand", 38.11, 41.17),
				{objectiveWaypoints = {
					{objectiveText = "Mist Veil's Lockbox", waypoint = darkshore("Mist Veil wreck", 39.6, 27.5)},
					{objectiveText = "Silver Dawning's Lockbox", waypoint = darkshore("Silver Dawning wreck", 38.2, 28.8)},
				}}),
			task(983, "Buzzbox 827", 7, darkshore("Wizbang Cranktoggle", 36.97, 44.13),
				darkshore("Crawler camps", 39.0, 51.0), darkshore("Buzzbox 827", 36.64, 46.26),
				{trackerAlwaysShow = true, waypointPriority = true, turninPriority = true}),
			task(1001, "Buzzbox 411", 7, darkshore("Buzzbox 827", 36.64, 46.26),
				darkshore("Darkshore Threshers", 31.9, 59.9), darkshore("Buzzbox 411", 41.96, 28.62),
				{prerequisiteQuestIds = {983}, waypointPriority = true, turninPriority = true}),
			task(1002, "Buzzbox 323", 7, darkshore("Buzzbox 411", 41.96, 28.62),
				darkshore("Moonstalkers", 48.4, 30.7), darkshore("Buzzbox 323", 51.29, 24.57),
				{prerequisiteQuestIds = {1001}, waypointPriority = true, turninPriority = true}),
			task(1003, "Buzzbox 525", 7, darkshore("Buzzbox 323", 51.29, 24.57),
				darkshore("Grizzled Thistle Bears", 41.39, 80.56), darkshore("Buzzbox 525", 41.39, 80.56),
				{prerequisiteQuestIds = {1002}, waypointPriority = true, turninPriority = true}),
			task(3524, "Washed Ashore", 11, gwennyth,
				darkshore("Beached Sea Creature", 36.37, 50.92), gwennyth,
				{notice = "Search the Beached Sea Creature on the shore north of Auberdine for its bones."}),
			task(4681, "Washed Ashore (2)", 11, gwennyth, darkshore("Skeletal Sea Turtle", 31.82, 46.31), gwennyth,
				{prerequisiteQuestIds = {3524}, notice = "Search the skeletal sea turtle in the water west of Auberdine for the Sea Turtle Remains."}),
			task(4722, "Beached Sea Turtle", 11, darkshore("Beached sea turtle", 37.09, 62.18), nil, gwennyth,
				{prerequisiteQuestIds = {4681}, navigateToTurnin = true}),
			task(4723, "Beached Sea Creature", 11, darkshore("Beached sea creature", 41.93, 31.53), nil, gwennyth,
				{prerequisiteQuestIds = {4681}, navigateToTurnin = true}),
			task(4725, "Beached Sea Turtle", 12, darkshore("Beached sea turtle", 44.19, 20.6), nil, gwennyth,
				{prerequisiteQuestIds = {4681}, navigateToTurnin = true}),
			task(4727, "Beached Sea Turtle", 12, darkshore("Beached sea turtle", 53.11, 18.08), nil, gwennyth,
				{prerequisiteQuestIds = {4681}, navigateToTurnin = true}),
			task(4728, "Beached Sea Creature", 12, darkshore("Beached sea creature", 36.01, 70.88), nil, gwennyth,
				{prerequisiteQuestIds = {4681}, navigateToTurnin = true}),
			task(4730, "Beached Sea Creature", 12, darkshore("Beached sea creature", 32.69, 80.79), nil, gwennyth,
				{prerequisiteQuestIds = {4681}, navigateToTurnin = true}),
			task(4731, "Beached Sea Turtle", 13, darkshore("Beached sea turtle", 31.67, 83.68), nil, gwennyth,
				{prerequisiteQuestIds = {4681}, navigateToTurnin = true}),
			task(4732, "Beached Sea Turtle", 13, darkshore("Beached sea turtle", 31.23, 85.6), nil, gwennyth,
				{prerequisiteQuestIds = {4681}, navigateToTurnin = true}),
			task(4733, "Beached Sea Creature", 13, darkshore("Beached sea creature", 31.26, 87.44), nil, gwennyth,
				{prerequisiteQuestIds = {4681}, navigateToTurnin = true}),
			task(1138, "Fruit of the Sea", 15, darkshore("Gubber Blump", 36.1, 44.93),
				nil, darkshore("Gubber Blump", 36.1, 44.93), {objectiveWaypoints = {
					{objectiveText = "Fine Crab Chunks", waypoint = darkshore("Northern Reef Crawlers", 35.7, 74.5)},
					{objectiveText = "Fine Crab Chunks", waypoint = darkshore("Northern Encrusted Tide Crawlers", 32.3, 82.0)},
					{objectiveText = "Fine Crab Chunks", waypoint = darkshore("Southern crab coast", 50.0, 21.0)},
				}}),
			task(1141, "The Family and the Fishing Pole", 10, darkshore("Gubber Blump", 36.1, 44.93),
				darkshore("Darkshore coast", 35.8, 48.0), darkshore("Gubber Blump", 36.1, 44.93)),
			"Set your hearthstone at Auberdine's inn before leaving Darkshore.",
		}, {
			{id = "Auberdine", text = "If you have not learned the Auberdine flight path, speak with Caylais Moonfeather."},
		}, {auberdineFlightMaster}),
	section(11, 17, "Darkshore: Ameth'Aran, Bashal'Aran, and the Grove",
		"Work the southern ruins, then follow the mushroom and Onu quests north toward the Grove of the Ancients.",
		{953, 954, 955, 956, 957}, {
			task(953, "The Fall of Ameth'Aran", 9, darkshore("Sentinel Tysha Moonblade", 40.3, 59.73),
				nil, darkshore("Sentinel Tysha Moonblade", 40.3, 59.73),
				{objectiveWaypoints = {
					{objectiveText = "Read the Lay of Ameth'Aran", waypoint = darkshore("Lay of Ameth'Aran", 43.3, 58.7)},
					{objectiveText = "Read the Fall of Ameth'Aran", waypoint = darkshore("Fall of Ameth'Aran tablet", 42.6, 63.1)},
				}}),
			task(954, "Bashal'Aran (1)", 7, thundris,
				darkshore("Bashal'Aran ruins", 44.28, 36.37), darkshore("Asterion", 44.17, 36.29),
				{waypointPriority = true, turninPriority = true}),
			task(955, "Bashal'Aran (2)", 7, asterion,
				darkshore("Grell at Bashal'Aran", 44.2, 36.3), asterion,
				{prerequisiteQuestIds = {954}, waypointPriority = true, turninPriority = true}),
			task(956, "Bashal'Aran (3)", 7, asterion,
				darkshore("Deth'ryll", 47.4, 36.8), asterion,
				{prerequisiteQuestIds = {955}, waypointPriority = true, turninPriority = true}),
			task(957, "Bashal'Aran (4)", 7, asterion,
				darkshore("Ancient flame at Ameth'Aran", 42.4, 61.8), asterion,
				{prerequisiteQuestIds = {956}, waypointPriority = true, turninPriority = true}),
			task(958, "Tools of the Highborne", 9, thundris,
				darkshore("Cursed Highborne", 41.5, 59.1), thundris),
			task(963, "For Love Eternal", 11, darkshore("Cerellean Whiteclaw", 35.74, 43.71),
				darkshore("Anaya Dawnrunner's patrol", 42.2, 61.7), darkshore("Cerellean Whiteclaw", 35.74, 43.71)),
			task(947, "Cave Mushrooms", 12, barithras,
				darkshore("Cave mushrooms", 55.1, 33.6), barithras,
				{waypointPriority = true, turninPriority = true}),
			task(948, "Onu", 12, barithras, nil, onu,
				{prerequisiteQuestIds = {947}, navigateToTurnin = true,
					waypointPriority = true, turninPriority = true}),
			-- Handed in at the Scrying Bowl that the Phial of Scrying makes at the glaive, not to Onu.
			task(944, "The Master's Glaive", 12, onu,
				darkshore("The Master's Glaive", 38.48, 86.45),
				darkshore("Scrying Bowl (use the Phial of Scrying at the Master's Glaive)", 38.48, 86.45),
				{prerequisiteQuestIds = {948}, navigateToTurnin = true,
					waypointPriority = true, turninPriority = true}),
			task(949, "The Twilight Camp", 12, darkshore("The Master's Glaive", 38.48, 86.45),
				darkshore("Twilight's Hammer camp", 38.5, 86.5), darkshore("Twilight's Hammer camp", 38.5, 86.5),
				{prerequisiteQuestIds = {944}, waypointPriority = true, turninPriority = true}),
			task(950, "Return to Onu", 12, darkshore("Twilight's Hammer camp", 38.5, 86.5), nil, onu,
				{prerequisiteQuestIds = {949}, navigateToTurnin = true,
					waypointPriority = true, turninPriority = true}),
			task(951, "Mathystra Relics", 12, onu,
				darkshore("Mathystra ruins", 59.0, 22.0), onu,
				{prerequisiteQuestIds = {950}, waypointPriority = true, turninPriority = true}),
			task(2078, "Gyromast's Revenge", 14, darkshore("Gelkak Gyromast", 56.66, 13.48),
				darkshore("Threshwackonator 4100", 55.81, 18.29), darkshore("Gelkak Gyromast", 56.66, 13.48),
				{prerequisiteQuestIds = {2098}, waypointPriority = true, turninPriority = true}),
			task(2098, "Gyromast's Retrieval", 14, darkshore("Gelkak Gyromast", 56.66, 13.48),
				darkshore("Darkshore coast", 52.0, 15.0), darkshore("Gelkak Gyromast", 56.66, 13.48),
				{waypointPriority = true, turninPriority = true}),
			task(945, "Therylune's Escape", 10, darkshore("Therylune", 38.64, 87.33),
				darkshore("Therylune's escape route", 40.89, 88.56), therysil,
				{notice = "Escort Therylune to safety; report to Therysil at the Shrine of Aessina in Ashenvale."}),
			task(730, "Trouble In Darkshore?", 14, greywhisker, nil, hollee,
				{navigateToTurnin = true, waypointPriority = true, turninPriority = true,
				notice = "Complete this optional breadcrumb for 490 XP before The Absent Minded Prospector."}),
			task(729, "The Absent Minded Prospector (1)", 15, hollee,
				darkshore("Prospector Remtravel", 35.73, 83.7), darkshore("Prospector Remtravel", 35.73, 83.7),
				{navigateToTurnin = true, waypointPriority = true, turninPriority = true,
					notice = "Complete Trouble In Darkshore? (730) first for its 490 XP before accepting this quest."}),
			task(731, "The Absent Minded Prospector (2)", 15, darkshore("Prospector Remtravel", 35.73, 83.7),
				darkshore("Prospector Remtravel's route", 35.73, 83.7), hollee,
				{prerequisiteQuestIds = {729}, waypointPriority = true, turninPriority = true,
					notice = "Protect Remtravel during his escort and return to Archaeologist Hollee."}),
			task(741, "The Absent Minded Prospector (3)", 15, hollee, nil, greywhisker,
				{prerequisiteQuestIds = {731}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
			task(942, "The Absent Minded Prospector (4)", 15, greywhisker, nil, flagongut,
				{prerequisiteQuestIds = {741}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
			task(943, "The Absent Minded Prospector (5)", 15, flagongut, nil, flagongut,
				{prerequisiteQuestIds = {942}, waypointPriority = true, turninPriority = true,
					notice = "The Stone of Relu and fossil objectives lead into Uldaman; instance navigation is not supported."}),
			task(4740, "WANTED: Murkdeep!", 15, darkshore("WANTED: Murkdeep!", 37.22, 44.22),
				darkshore("Murkdeep (Greymist camp on the southern shore)", 36.44, 76.51), glynda,
				{notice = "Murkdeep comes out of the sea at the Greymist murloc camp on the southern shore once its murlocs are killed."}),
			task(968, "The Powers Below", 10,
				nil, nil, gerrig,
				{startItem = "Book: The Powers Below", startItemId = 5352, randomDrop = true, pickupHint = "Random drop from Twilight Disciples and Twilight Thugs: use it if you loot it.",
					navigateToTurnin = true}),
		}),
	section(13, 20, "Darkshore: Auberdine to Ashenvale",
		"Finish the Tower of Althalaxx chain and the northern escorts, then follow the available report quests into Ashenvale.",
		{965, 966, 967, 970, 973, 1140, 1167, 1143, 981}, {
			task(965, "The Tower of Althalaxx (1)", 13, darkshore("Sentinel Elissa Starbreeze", 39.05, 43.55), nil, balthule,
				{navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
			task(966, "The Tower of Althalaxx (2)", 13, balthule,
				darkshore("Twilight's Hammer camp", 55.0, 24.9), balthule,
				{prerequisiteQuestIds = {965}, waypointPriority = true, turninPriority = true}),
			task(967, "The Tower of Althalaxx (3)", 13, balthule, nil, delgren,
				{prerequisiteQuestIds = {966}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
			task(970, "The Tower of Althalaxx (4)", 13, delgren,
				ashenvale("Dark Strand cultists at Night Run", 31.46, 30.14), delgren,
				{prerequisiteQuestIds = {967}, waypointPriority = true, turninPriority = true}),
			task(973, "The Tower of Althalaxx (5)", 13, delgren,
				ashenvale("Ilkrud Magthrull at Fire Scar Shrine", 25.28, 60.69), delgren,
				{prerequisiteQuestIds = {970}, waypointPriority = true, turninPriority = true}),
			task(1140, "The Tower of Althalaxx (6)", 13, delgren,
				ashenvale("Night Run", 66.62, 57), delgren,
				{prerequisiteQuestIds = {973}, objectiveWaypoints = {
					{objectiveText = "Free the Highborne soul in Night Run", waypoint = ashenvale("Night Run Circle of Imprisonment", 66.62, 57.0)},
					{objectiveText = "Free the Highborne soul in Satyrnaar", waypoint = ashenvale("Satyrnaar Circle of Imprisonment", 81.6, 48.57)},
				}, waypointPriority = true, turninPriority = true}),
			task(1167, "The Tower of Althalaxx (7)", 13, delgren, nil, balthule,
				{prerequisiteQuestIds = {1140}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
			task(1143, "The Tower of Althalaxx (8)", 13, balthule,
				darkshore("Athrikus Narassin", 55.0, 24.9), balthule,
				{prerequisiteQuestIds = {1167}, waypointPriority = true, turninPriority = true}),
			task(981, "The Tower of Althalaxx (9)", 13, balthule, nil, delgren,
				{prerequisiteQuestIds = {1143}, navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
			task(5321, "The Sleeper Has Awakened", 17, darkshore("Kerlonian Evershade", 44.4, 76.43),
				liladris, liladris,
				{useItemId = 13536, useItemName = "Horn of Awakening",
					notice = "Use the Horn of Awakening to wake Kerlonian, then protect him during the escort to Maestra's Post."}),
			task(5713, "One Shot. One Kill.", 10, darkshore("Sentinel Aynasha", 45.94, 90.29), nil, onaeya,
				{notice = "Protect Sentinel Aynasha, then report to Onaeya at Maestra's Post in Ashenvale."}),
			task(6344, "Nessa Shadowsong", 10,
				waypoint(1, "Darnassus", "Mydrannul", 70.68, 45.38), nil,
				waypoint(1, "Teldrassil", "Nessa Shadowsong", 56.26, 92.44),
				{races = {"NightElf"}, navigateToTurnin = true}),
			task(6341, "The Bounty of Teldrassil", 10,
				waypoint(1, "Teldrassil", "Nessa Shadowsong", 56.26, 92.44), nil,
				waypoint(1, "Teldrassil", "Vesprystus", 58.4, 94.02),
				{races = {"NightElf"}, prerequisiteQuestIds = {6344}, navigateToTurnin = true,
					notice = "Complete Nessa Shadowsong before taking the flight to Auberdine."}),
			task(6342, "Flight to Auberdine", 10,
				waypoint(1, "Teldrassil", "Vesprystus", 58.4, 94.02), nil,
				darkshore("Laird", 36.77, 44.28),
				{races = {"NightElf"}, prerequisiteQuestIds = {6341}, navigateToTurnin = true}),
			task(6343, "Return to Nessa", 10, darkshore("Laird", 36.77, 44.28), nil,
				waypoint(1, "Teldrassil", "Nessa Shadowsong", 56.3, 92.4),
				{races = {"NightElf"}, prerequisiteQuestIds = {6342}, navigateToTurnin = true}),
			task(990, "Trek to Ashenvale", 15, darkshore("Sentinel Selarin", 39.28, 43.46), nil,
				ashenvale("Raene Wolfrunner", 36.62, 49.58),
				{prerequisiteQuestAnyIds = {994, 995}, navigateToTurnin = true,
					waypointPriority = true, turninPriority = true}),
			task(10752, "Onward to Ashenvale", 18, darkshore("Thundris Windweaver", 37.4, 40.13), nil,
				ashenvale("Raene Wolfrunner", 36.62, 49.58),
				{navigateToTurnin = true, waypointPriority = true, turninPriority = true}),
		}),
	section(19, 24, "Ashenvale: Supplies to Auberdine",
		"Escort Feero Ironhand safely from Ashenvale to Auberdine, then report to Delgren.",
		{976}, {
			task(976, "Supplies to Auberdine", 19, ashenvale("Feero Ironhand", 26.21, 38.88),
				darkshore("Feero's escort destination", 43.54, 94.39), delgren,
				{prerequisiteQuestIds = {973}, waypointPriority = true, turninPriority = true,
					notice = "Escort Feero safely through Ashenvale, then report to Delgren."}),
		}, nil, nil, {973})
})