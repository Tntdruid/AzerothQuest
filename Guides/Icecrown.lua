local addon = AzerothQuest
if not addon then return end

local questData = assert(addon.IcecrownQuestData, "Load Icecrown quest data before the guide")

local raceBits = {
	{1, "Human"}, {2, "Orc"}, {4, "Dwarf"}, {8, "NightElf"}, {16, "Scourge"},
	{32, "Tauren"}, {64, "Gnome"}, {128, "Troll"}, {512, "BloodElf"}, {1024, "Draenei"},
}
local classBits = {
	{1, "Warrior"}, {2, "Paladin"}, {4, "Hunter"}, {8, "Rogue"}, {16, "Priest"},
	{32, "DeathKnight"}, {64, "Shaman"}, {128, "Mage"}, {256, "Warlock"}, {1024, "Druid"},
}
local hubNames = {
	"Argent Vanguard and Scourgeholme",
	"Death Rise and Onslaught Harbor",
	"The Shadow Vault",
	"Jotunheim and Njorndar Village",
	"Blackwatch and Fleshwerks",
	"Rise of Suffering and Malykriss",
	"Valhalas",
	"Orgrim's Hammer",
	"The Skybreaker and Broken Front",
	"Ymirheim and the Valley of Lost Hope",
	"Aldur'thar and Corp'rethar",
	"Icecrown Citadel and Mordrethar",
	"Argent Tournament",
	"Battered Hilt and cross-zone chains",
}
local hubWaypoints = {
	{86.2, 75.8}, {19.7, 47.9}, {44.2, 24.7}, {32.5, 42.9},
	{35.4, 66.3}, {54.2, 71.2}, {30.7, 29.0}, {64.8, 28.4},
	{63.6, 52.3}, {53.9, 71.2}, {48.0, 35.0}, {54.0, 85.0},
	{69.6, 22.8}, nil,
}
local startItemNames = {
	[40666] = "Note from the Grand Admiral",
	[42772] = "Dr. Terrible's Building a Better Flesh Giant",
	[43242] = "Jagged Shard",
	[50379] = "Battered Hilt",
	[50380] = "Battered Hilt",
}
-- Server chains (quest_template_addon): PrevQuestID, plus every quest whose NextQuestID points here
-- when its ExclusiveGroup is negative (all of them are required).
local prerequisiteOverrides = {
	[13039] = {prerequisiteQuestAnyIds = {13036}},
	[13040] = {prerequisiteQuestAnyIds = {13036}},
	[13044] = {prerequisiteQuestIds = {13008, 13039, 13040}, prerequisiteQuestAnyIds = false},
	[13125] = {prerequisiteQuestIds = {13122, 13118}, prerequisiteQuestAnyIds = false},
	[13134] = {prerequisiteQuestIds = {13119, 13120}, prerequisiteQuestAnyIds = false},
	[13136] = {prerequisiteQuestIds = false, prerequisiteQuestAnyIds = false},
	[13117] = {prerequisiteQuestAnyIds = false},
	[13144] = {prerequisiteQuestIds = {13152, 13211}, prerequisiteQuestAnyIds = false},
	[13139] = {prerequisiteQuestIds = {13110, 13125, 13130, 13135}, prerequisiteQuestAnyIds = false},
	-- The server's conditions table also needs Into The Frozen Heart Of Northrend rewarded.
	[13068] = {prerequisiteQuestIds = {13139}},
}

local function waypoint(text, x, y)
	return {
		continent = 4,
		mapZone = "Icecrown",
		text = text,
		x = x,
		y = y,
	}
end

local function maskToList(mask, bits)
	if not mask or mask == 0 then
		return nil
	end
	local values = {}
	for _, entry in ipairs(bits) do
		if math.floor(mask / entry[1]) % 2 == 1 then
			table.insert(values, entry[2])
		end
	end
	return #values > 0 and values or nil
end

local detailedTasks = {
	-- Quel'Delar is tempered in the Frozen Halls five-player dungeons, so it never holds a step.
	[24476] = {optional = true, notice = "Dungeon quest (Frozen Halls): bring a group."},
	[24560] = {optional = true, notice = "Dungeon quest (Frozen Halls): bring a group."},
	[13036] = {
		pickupWaypoint = waypoint("Highlord Tirion Fordring", 87.46, 75.83),
		navigateToTurnin = true,
		turninWaypoint = waypoint("Crusade Commander Entari", 87.1, 75.85),
	},
	-- General Lightsbane and Illidan's illusion are summoned by the quest, so the server has no spawn to
	-- generate their waypoints from (NorthrendWaypoints.lua dropped them): placed by hand.
	[12896] = {objectiveWaypoint = waypoint("General Lightsbane at the Shadow Vault", 44.91, 20.15)},
	[12897] = {objectiveWaypoint = waypoint("General Lightsbane at the Shadow Vault", 44.91, 20.15)},
	[13361] = {objectiveWaypoint = waypoint("Illidan Stormrage", 49.71, 73.69)},
	[13400] = {objectiveWaypoint = waypoint("Illidan Stormrage", 49.71, 73.69)},
	[13008] = {
		objectiveWaypoint = waypoint("Freed Crusaders", 83.1, 71.8),
		pickupWaypoint = waypoint("Crusade Commander Entari", 87.1, 75.85),
		turninWaypoint = waypoint("Crusade Commander Entari", 87.1, 75.85),
	},
	[13039] = {
		objectiveWaypoint = waypoint("Forgotten Depths Nerubians", 84.2, 74.2),
		pickupWaypoint = waypoint("Crusader Lord Dalfors", 86.06, 75.77),
		turninWaypoint = waypoint("Crusader Lord Dalfors", 86.06, 75.77),
	},
	[13040] = {
		objectiveWaypoint = waypoint("Forgotten Depths", 84.2, 74.2),
		pickupWaypoint = waypoint("Father Gustav", 86.85, 76.75),
		turninWaypoint = waypoint("Father Gustav", 86.85, 76.75),
	},
	[13044] = {
		pickupWaypoint = waypoint("Crusade Commander Entari", 87.1, 75.85),
		navigateToTurnin = true,
		turninWaypoint = waypoint("Penumbrius", 87.01, 79.02),
	},
	[13045] = {
		objectiveWaypoint = waypoint("Captured Argent Crusaders", 77.49, 66.66),
		pickupWaypoint = waypoint("Penumbrius", 87.01, 79.02),
		turninWaypoint = waypoint("Highlord Tirion Fordring", 87.46, 75.83),
	},
	[13070] = {
		pickupWaypoint = waypoint("Highlord Tirion Fordring", 87.46, 75.83),
		navigateToTurnin = true,
		turninWaypoint = waypoint("Siegemaster Fezzik", 85.62, 76.01),
	},
	[13086] = {
		pickupWaypoint = waypoint("Siegemaster Fezzik", 85.62, 76.01),
		turninWaypoint = waypoint("Siegemaster Fezzik", 85.62, 76.01),
		notice = "Mount an Argent Cannon at the front, destroy 100 Scourge attackers, and kill 3 Frostbrood Destroyers.",
	},
}

local itemPickupHints = {
	[40666] = "Loot and read the Note from the Grand Admiral to start this quest.",
	[42772] = "Loot and use Dr. Terrible's research item to start this quest.",
	[43242] = "Loot a Jagged Shard to start this quest.",
	[50379] = "Loot and use the Battered Hilt to start this quest.",
	[50380] = "Loot and use the Battered Hilt to start this quest.",
}

local questsById = {}
for _, quest in ipairs(questData) do
	questsById[quest[1]] = quest
end

local function buildTask(quest)
	local task = {
		questId = quest[1],
		text = quest[2] .. " (" .. quest[1] .. ")",
		minLevel = quest[3],
	}
	local races = maskToList(quest[4], raceBits)
	local classes = maskToList(quest[5], classBits)
	if races then task.races = races end
	if classes then task.classes = classes end
	if quest[7] then task.prerequisiteQuestIds = quest[7] end
	if quest[8] then task.prerequisiteQuestAnyIds = quest[8] end
	if quest[9] then
		task.startItemId = quest[9]
		task.startItem = startItemNames[quest[9]] or ("item:" .. quest[9])
		task.pickupHint = itemPickupHints[quest[9]] or ("Loot item " .. quest[9] .. " to start this quest.")
	end
	for key, value in pairs(prerequisiteOverrides[quest[1]] or {}) do
		task[key] = value ~= false and value or nil
	end
	for key, value in pairs(detailedTasks[quest[1]] or {}) do
		task[key] = value
	end
	if addon.ApplyNorthrendDetails then
		addon.ApplyNorthrendDetails(task)
	end
	return task
end

local function makeStep(title, quests, text, hubIndex)
	local step = {
		minLevel = 77,
		maxLevel = 80,
		zone = "Icecrown",
		text = text or ("Work through the " .. title .. " quests."),
		questIds = {},
		tasks = {},
	}
	local coords = hubWaypoints[hubIndex]
	if coords then
		step.waypoints = {waypoint(title, coords[1], coords[2])}
	end
	for _, quest in ipairs(quests) do
		table.insert(step.questIds, quest[1])
		table.insert(step.tasks, buildTask(quest))
	end
	return step
end

local steps = {
	makeStep("Argent Vanguard", {
		questsById[13036], questsById[13008], questsById[13039], questsById[13040],
	}, "Report to Highlord Tirion Fordring, then complete the Argent Vanguard assignments before returning to Crusade Commander Entari.", 1),
	makeStep("Scourgeholme", {
		questsById[13044], questsById[13045],
	}, "Complete the Argent Vanguard prerequisites, rescue the captured crusaders, and return to Tirion.", 1),
	makeStep("Argent Vanguard front", {
		questsById[13070], questsById[13086],
	}, "Report to Siegemaster Fezzik, then help hold the Argent Vanguard front against the Scourge.", 1),
}

local usedQuestIds = {}
for _, step in ipairs(steps) do
	for _, questId in ipairs(step.questIds) do
		usedQuestIds[questId] = true
	end
end

for hubIndex, hubName in ipairs(hubNames) do
	local quests = {}
	for _, quest in ipairs(questData) do
		if quest[6] == hubIndex and not usedQuestIds[quest[1]] then
			table.insert(quests, quest)
			usedQuestIds[quest[1]] = true
		end
	end
	if #quests > 0 then
		table.insert(steps, makeStep(hubName, quests, nil, hubIndex))
	end
end

addon:RegisterGuideSection("northrend", steps)