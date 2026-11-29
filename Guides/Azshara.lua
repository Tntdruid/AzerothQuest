local addon = AzerothQuest
if not addon then return end

-- Azshara (levels 47-58) for both factions. Quest givers, objectives
-- and chains follow the live server data (tools/guides/generate_zone_tasks.py); coordinates are 3.3.5 map
-- percentages. Quests needing another zone or continent are optional.
local allianceRaces = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local hordeRaces = {"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}

local function waypoint(continent, mapZone, text, x, y)
	return {continent = continent, mapZone = mapZone, text = text, x = x, y = y}
end

local function flightMaster(mapZone, id, text, x, y, reminder)
	local result = waypoint(1, mapZone, text, x, y)
	result.flightPathId = id
	result.reminder = reminder
	return result
end

local function section(zone, minLevel, maxLevel, text, races, flightPath, tasks)
	local questIds = {}
	for _, task in ipairs(tasks) do
		if type(task) == "table" then questIds[#questIds + 1] = task.questId end
	end
	local step = {zone = zone, minLevel = minLevel, maxLevel = maxLevel, text = text, races = races,
		questIds = questIds, tasks = tasks}
	if flightPath then
		step.flightPaths = {{id = flightPath.flightPathId, text = flightPath.reminder}}
		step.waypoints = {flightPath}
	end
	return step
end

addon:RegisterGuideSection("kalimdor", {
	section("Azshara", 47, 58,
		"Travel to Azshara: calm the spirits of Haldarr for Loh'atu, trade Blue Dragonflight secrets for Jediga, recover Kim'jael's equipment, help Duke Hydraxis against the elementals, and learn the name of the beast with Loramus Thalipedes.",
		allianceRaces, flightMaster("Azshara", "Talrendis Point, Azshara", "Jarrodenus (flight master)", 11.9, 77.59, "If you have not learned the Talrendis Point flight path, speak with Jarrodenus."), {
		{
			questId = 5535,
			text = "Spiritual Unrest (5535)",
			minLevel = 45,
			pickupWaypoint = waypoint(1, "Azshara", "Loh'atu", 11.37, 78.17),
			objectiveWaypoints = {
				{objectiveText = "Highborne Apparition", waypoint = waypoint(1, "Azshara", "Highborne Apparition", 17.27, 70.71)},
				{objectiveText = "Highborne Lichling", waypoint = waypoint(1, "Azshara", "Highborne Lichling", 16.67, 70.78)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Loh'atu", 11.37, 78.17),
		},
		{
			questId = 5536,
			text = "A Land Filled with Hatred (5536)",
			minLevel = 45,
			pickupWaypoint = waypoint(1, "Azshara", "Loh'atu", 11.37, 78.17),
			objectiveWaypoints = {
				{objectiveText = "Haldarr Satyr", waypoint = waypoint(1, "Azshara", "Haldarr Satyr", 19.76, 62.16)},
				{objectiveText = "Haldarr Trickster", waypoint = waypoint(1, "Azshara", "Haldarr Trickster", 20.27, 62.23)},
				{objectiveText = "Haldarr Felsworn", waypoint = waypoint(1, "Azshara", "Haldarr Felsworn", 20.54, 61.2)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Loh'atu", 11.37, 78.17),
		},
		{
			questId = 3601,
			text = "Kim'jael Indeed! (3601)",
			minLevel = 47,
			pickupWaypoint = waypoint(1, "Azshara", "Kim'jael", 53.45, 21.82),
			objectiveWaypoints = {
				{objectiveText = "Kim'Jael's Compass", waypoint = waypoint(1, "Azshara", "Kim'Jael's Compass", 58.02, 28.18)},
				{objectiveText = "Kim'Jael's Scope", waypoint = waypoint(1, "Azshara", "Kim'Jael's Scope", 58.02, 28.18)},
				{objectiveText = "Kim'Jael's Stuffed Chicken", waypoint = waypoint(1, "Azshara", "Kim'Jael's Stuffed Chicken", 58.02, 28.18)},
				{objectiveText = "Kim'Jael's Wizzlegoober", waypoint = waypoint(1, "Azshara", "Kim'Jael's Wizzlegoober", 58.02, 28.18)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Kim'jael", 53.45, 21.82),
		},
		{
			questId = 5534,
			text = "Kim'jael's \"Missing\" Equipment (5534)",
			minLevel = 47,
			prerequisiteQuestIds = {3601},
			pickupWaypoint = waypoint(1, "Azshara", "Kim'jael", 53.45, 21.82),
			objectiveWaypoint = waypoint(1, "Azshara", "Some Rune", 48.76, 58.8),
			turninWaypoint = waypoint(1, "Azshara", "Kim'jael", 53.45, 21.82),
		},
		{
			questId = 6804,
			text = "Poisoned Water (6804)",
			minLevel = 55,
			pickupWaypoint = waypoint(1, "Azshara", "Duke Hydraxis", 79.28, 73.7),
			turninWaypoint = waypoint(1, "Azshara", "Duke Hydraxis", 79.28, 73.7),
			optional = true,
		},
		{
			questId = 3141,
			text = "Loramus (3141)",
			minLevel = 45,
			prerequisiteQuestIds = {2744},
			pickupWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
		},
		{
			questId = 6805,
			text = "Stormers and Rumblers (6805)",
			minLevel = 55,
			pickupWaypoint = waypoint(1, "Azshara", "Duke Hydraxis", 79.28, 73.7),
			objectiveWaypoints = {
				{objectiveText = "Dust Stormer", waypoint = waypoint(1, "Silithus", "Dust Stormer", 28.53, 22.51)},
				{objectiveText = "Desert Rumbler", waypoint = waypoint(1, "Silithus", "Desert Rumbler", 23.45, 15.51)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Duke Hydraxis", 79.28, 73.7),
		},
		{
			questId = 3508,
			text = "Breaking the Ward (3508)",
			minLevel = 45,
			prerequisiteQuestIds = {3141},
			pickupWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
		},
		{
			questId = 3509,
			text = "The Name of the Beast (3509)",
			minLevel = 45,
			prerequisiteQuestIds = {3508},
			pickupWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Lord Arkkoroc", 77.13, 42.79),
		},
		{
			questId = 3510,
			text = "The Name of the Beast (3510)",
			minLevel = 45,
			prerequisiteQuestIds = {3509},
			pickupWaypoint = waypoint(1, "Azshara", "Lord Arkkoroc", 77.13, 42.79),
			objectiveWaypoints = {
				{objectiveText = "Hetaera's Beaten Head", waypoint = waypoint(1, "Azshara", "Hetaera's Beaten Head", 56.73, 44.79)},
				{objectiveText = "Hetaera's Bloodied Head", waypoint = waypoint(1, "Azshara", "Hetaera's Bloodied Head", 56.73, 44.79)},
				{objectiveText = "Hetaera's Bruised Head", waypoint = waypoint(1, "Azshara", "Hetaera's Bruised Head", 56.73, 44.79)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Lord Arkkoroc", 77.13, 42.79),
		},
		{
			questId = 3511,
			text = "The Name of the Beast (3511)",
			minLevel = 45,
			prerequisiteQuestIds = {3510},
			pickupWaypoint = waypoint(1, "Azshara", "Lord Arkkoroc", 77.13, 42.79),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
		},
		{
			questId = 3602,
			text = "Azsharite (3602)",
			minLevel = 45,
			prerequisiteQuestIds = {3511},
			pickupWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
			objectiveWaypoint = waypoint(1, "Azshara", "Crystallized Azsharite", 54.57, 82.02),
			turninWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
		},
		{
			questId = 3621,
			text = "The Formation of Felbane (3621)",
			minLevel = 45,
			prerequisiteQuestIds = {3602},
			pickupWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
			navigateToTurnin = true,
			turninWaypoint = waypoint(2, "Stranglethorn Vale", "Galvan the Ancient", 50.53, 20.32),
			optional = true,
		},
	}),
	section("Azshara", 47, 58,
		"Travel to Azshara: calm the spirits of Haldarr for Loh'atu, trade Blue Dragonflight secrets for Jediga, recover Kim'jael's equipment, help Duke Hydraxis against the elementals, and learn the name of the beast with Loramus Thalipedes.",
		hordeRaces, flightMaster("Azshara", "Valormok, Azshara", "Kroum (flight master)", 21.96, 49.62, "If you have not learned the Valormok flight path, speak with Kroum."), {
		{
			questId = 5535,
			text = "Spiritual Unrest (5535)",
			minLevel = 45,
			pickupWaypoint = waypoint(1, "Azshara", "Loh'atu", 11.37, 78.17),
			objectiveWaypoints = {
				{objectiveText = "Highborne Apparition", waypoint = waypoint(1, "Azshara", "Highborne Apparition", 17.27, 70.71)},
				{objectiveText = "Highborne Lichling", waypoint = waypoint(1, "Azshara", "Highborne Lichling", 16.67, 70.78)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Loh'atu", 11.37, 78.17),
		},
		{
			questId = 5536,
			text = "A Land Filled with Hatred (5536)",
			minLevel = 45,
			pickupWaypoint = waypoint(1, "Azshara", "Loh'atu", 11.37, 78.17),
			objectiveWaypoints = {
				{objectiveText = "Haldarr Satyr", waypoint = waypoint(1, "Azshara", "Haldarr Satyr", 19.76, 62.16)},
				{objectiveText = "Haldarr Trickster", waypoint = waypoint(1, "Azshara", "Haldarr Trickster", 20.27, 62.23)},
				{objectiveText = "Haldarr Felsworn", waypoint = waypoint(1, "Azshara", "Haldarr Felsworn", 20.54, 61.2)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Loh'atu", 11.37, 78.17),
		},
		{
			questId = 3517,
			text = "Stealing Knowledge (3517)",
			minLevel = 45,
			pickupWaypoint = waypoint(1, "Azshara", "Jediga", 22.56, 51.42),
			objectiveWaypoints = {
				{objectiveText = "Tablet of Beth'Amara", waypoint = waypoint(1, "Azshara", "Tablet of Beth'Amara", 44.37, 53.93)},
				{objectiveText = "Tablet of Jin'yael", waypoint = waypoint(1, "Azshara", "Tablet of Jin'yael", 44.37, 53.93)},
				{objectiveText = "Tablet of Markri", waypoint = waypoint(1, "Azshara", "Tablet of Markri", 44.37, 53.93)},
				{objectiveText = "Tablet of Sael'hai", waypoint = waypoint(1, "Azshara", "Tablet of Sael'hai", 44.37, 53.93)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Jediga", 22.56, 51.42),
		},
		{
			questId = 3518,
			text = "Delivery to Magatha (3518)",
			minLevel = 45,
			prerequisiteQuestIds = {3517},
			pickupWaypoint = waypoint(1, "Azshara", "Jediga", 22.56, 51.42),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Thunder Bluff", "Magatha Grimtotem", 69.85, 30.91),
			optional = true,
		},
		{
			questId = 3541,
			text = "Delivery to Jes'rimon (3541)",
			minLevel = 45,
			prerequisiteQuestIds = {3517},
			pickupWaypoint = waypoint(1, "Azshara", "Jediga", 22.56, 51.42),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Orgrimmar", "Jes'rimon", 55.52, 34.08),
			optional = true,
		},
		{
			questId = 3542,
			text = "Delivery to Andron Gant (3542)",
			minLevel = 45,
			prerequisiteQuestIds = {3517},
			pickupWaypoint = waypoint(1, "Azshara", "Jediga", 22.56, 51.42),
			navigateToTurnin = true,
			turninWaypoint = waypoint(2, "Undercity", "Andron Gant", 54.81, 76.33),
			optional = true,
		},
		{
			questId = 3561,
			text = "Delivery to Archmage Xylem (3561)",
			minLevel = 45,
			prerequisiteQuestIds = {3517},
			pickupWaypoint = waypoint(1, "Azshara", "Jediga", 22.56, 51.42),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Archmage Xylem", 29.56, 40.21),
		},
		{
			questId = 3562,
			text = "Magatha's Payment to Jediga (3562)",
			minLevel = 45,
			prerequisiteQuestIds = {3518},
			pickupWaypoint = waypoint(1, "Thunder Bluff", "Magatha Grimtotem", 69.85, 30.91),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Jediga", 22.56, 51.42),
			optional = true,
		},
		{
			questId = 3563,
			text = "Jes'rimon's Payment to Jediga (3563)",
			minLevel = 45,
			prerequisiteQuestIds = {3541},
			pickupWaypoint = waypoint(1, "Orgrimmar", "Jes'rimon", 55.52, 34.08),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Jediga", 22.56, 51.42),
			optional = true,
		},
		{
			questId = 3564,
			text = "Andron's Payment to Jediga (3564)",
			minLevel = 45,
			prerequisiteQuestIds = {3542},
			pickupWaypoint = waypoint(2, "Undercity", "Andron Gant", 54.81, 76.33),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Jediga", 22.56, 51.42),
			optional = true,
		},
		{
			questId = 3565,
			text = "Xylem's Payment to Jediga (3565)",
			minLevel = 45,
			prerequisiteQuestIds = {3561},
			pickupWaypoint = waypoint(1, "Azshara", "Archmage Xylem", 29.56, 40.21),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Jediga", 22.56, 51.42),
		},
		{
			questId = 3601,
			text = "Kim'jael Indeed! (3601)",
			minLevel = 47,
			pickupWaypoint = waypoint(1, "Azshara", "Kim'jael", 53.45, 21.82),
			objectiveWaypoints = {
				{objectiveText = "Kim'Jael's Compass", waypoint = waypoint(1, "Azshara", "Kim'Jael's Compass", 58.02, 28.18)},
				{objectiveText = "Kim'Jael's Scope", waypoint = waypoint(1, "Azshara", "Kim'Jael's Scope", 58.02, 28.18)},
				{objectiveText = "Kim'Jael's Stuffed Chicken", waypoint = waypoint(1, "Azshara", "Kim'Jael's Stuffed Chicken", 58.02, 28.18)},
				{objectiveText = "Kim'Jael's Wizzlegoober", waypoint = waypoint(1, "Azshara", "Kim'Jael's Wizzlegoober", 58.02, 28.18)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Kim'jael", 53.45, 21.82),
		},
		{
			questId = 5534,
			text = "Kim'jael's \"Missing\" Equipment (5534)",
			minLevel = 47,
			prerequisiteQuestIds = {3601},
			pickupWaypoint = waypoint(1, "Azshara", "Kim'jael", 53.45, 21.82),
			objectiveWaypoint = waypoint(1, "Azshara", "Some Rune", 48.76, 58.8),
			turninWaypoint = waypoint(1, "Azshara", "Kim'jael", 53.45, 21.82),
		},
		{
			questId = 6804,
			text = "Poisoned Water (6804)",
			minLevel = 55,
			pickupWaypoint = waypoint(1, "Azshara", "Duke Hydraxis", 79.28, 73.7),
			turninWaypoint = waypoint(1, "Azshara", "Duke Hydraxis", 79.28, 73.7),
			optional = true,
		},
		{
			questId = 3141,
			text = "Loramus (3141)",
			minLevel = 45,
			prerequisiteQuestIds = {2744},
			pickupWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
		},
		{
			questId = 6805,
			text = "Stormers and Rumblers (6805)",
			minLevel = 55,
			pickupWaypoint = waypoint(1, "Azshara", "Duke Hydraxis", 79.28, 73.7),
			objectiveWaypoints = {
				{objectiveText = "Dust Stormer", waypoint = waypoint(1, "Silithus", "Dust Stormer", 28.53, 22.51)},
				{objectiveText = "Desert Rumbler", waypoint = waypoint(1, "Silithus", "Desert Rumbler", 23.45, 15.51)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Duke Hydraxis", 79.28, 73.7),
		},
		{
			questId = 3508,
			text = "Breaking the Ward (3508)",
			minLevel = 45,
			prerequisiteQuestIds = {3141},
			pickupWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
		},
		{
			questId = 3509,
			text = "The Name of the Beast (3509)",
			minLevel = 45,
			prerequisiteQuestIds = {3508},
			pickupWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Lord Arkkoroc", 77.13, 42.79),
		},
		{
			questId = 3510,
			text = "The Name of the Beast (3510)",
			minLevel = 45,
			prerequisiteQuestIds = {3509},
			pickupWaypoint = waypoint(1, "Azshara", "Lord Arkkoroc", 77.13, 42.79),
			objectiveWaypoints = {
				{objectiveText = "Hetaera's Beaten Head", waypoint = waypoint(1, "Azshara", "Hetaera's Beaten Head", 56.73, 44.79)},
				{objectiveText = "Hetaera's Bloodied Head", waypoint = waypoint(1, "Azshara", "Hetaera's Bloodied Head", 56.73, 44.79)},
				{objectiveText = "Hetaera's Bruised Head", waypoint = waypoint(1, "Azshara", "Hetaera's Bruised Head", 56.73, 44.79)},
			},
			turninWaypoint = waypoint(1, "Azshara", "Lord Arkkoroc", 77.13, 42.79),
		},
		{
			questId = 3511,
			text = "The Name of the Beast (3511)",
			minLevel = 45,
			prerequisiteQuestIds = {3510},
			pickupWaypoint = waypoint(1, "Azshara", "Lord Arkkoroc", 77.13, 42.79),
			navigateToTurnin = true,
			turninWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
		},
		{
			questId = 3602,
			text = "Azsharite (3602)",
			minLevel = 45,
			prerequisiteQuestIds = {3511},
			pickupWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
			objectiveWaypoint = waypoint(1, "Azshara", "Crystallized Azsharite", 54.57, 82.02),
			turninWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
		},
		{
			questId = 3621,
			text = "The Formation of Felbane (3621)",
			minLevel = 45,
			prerequisiteQuestIds = {3602},
			pickupWaypoint = waypoint(1, "Azshara", "Loramus Thalipedes", 60.82, 66.35),
			navigateToTurnin = true,
			turninWaypoint = waypoint(2, "Stranglethorn Vale", "Galvan the Ancient", 50.53, 20.32),
			optional = true,
		},
	}),
})
