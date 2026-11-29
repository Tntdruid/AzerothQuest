local addon = AzerothQuest
if not addon then return end

-- Quests that follow a dungeon's quests and that build_dungeon_guide.py does not pick up (it takes the dungeon's
-- own quests and their lead-ins, not what comes after them). Out in the world the arrow goes to them from the log
-- (Waypoints.lua, dungeon quests whose objective is outside).

local function waypoint(continent, mapZone, text, x, y)
	return {continent = continent, mapZone = mapZone, text = text, x = x, y = y}
end

local alliance = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}

addon:AddTasksToStep("dungeon_uldaman", "Uldaman", nil, {
	{
		-- After Uldaman Reagent Run: Ghak Healtouch's Thaumaturgy Vessel is used on living Scalding Whelps in
		-- Lethlor Ravine, with a 30 second cooldown.
		questId = 2501,
		text = "Badlands Reagent Run II (2501)",
		minLevel = 40,
		prerequisiteQuestIds = {17},
		pickupWaypoint = waypoint(2, "Loch Modan", "Ghak Healtouch", 37.07, 49.38),
		-- The whelps live in two groups, north and south of Lethlor Ravine: the arrow goes to the nearer.
		objectiveWaypoints = {
			{objectiveText = "Vessel of Dragon's Blood", waypoint = waypoint(2, "Badlands", "Scalding Whelp", 82.4, 33.7)},
			{objectiveText = "Vessel of Dragon's Blood", waypoint = waypoint(2, "Badlands", "Scalding Whelp", 74.2, 60.5)},
		},
		useItemId = 7866,
		useItemName = "Empty Thaumaturgy Vessel",
		notice = "Open the Thaumaturgy Vessel Lockbox Ghak gives you, then use an Empty Thaumaturgy Vessel on a living Scalding Whelp. The vessel has a 30 second cooldown, so fill one, then kill the whelp and wait before the next.",
		turninWaypoint = waypoint(2, "Loch Modan", "Ghak Healtouch", 37.07, 49.38),
		races = alliance,
		optional = true,
	},
})
