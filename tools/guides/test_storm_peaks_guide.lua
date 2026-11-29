local scriptPath = debug.getinfo(1, "S").source:sub(2)
local scriptDirectory = scriptPath:match("^(.*)[/\\]") or "."
local root = arg[1] or (scriptDirectory .. "/../..")

local sections = {}
local guides = {}
AzerothQuest = {
	RegisterGuide = function(_, guide)
		assert(not guides[guide.id], "guide registered more than once: " .. guide.id)
		guides[guide.id] = guide
	end,
	RegisterGuideSection = function(_, guideId, steps)
		sections[#sections + 1] = {guideId = guideId, steps = steps}
		local guide = assert(guides[guideId], "section loaded before guide aggregator: " .. guideId)
		for _, step in ipairs(steps) do
			table.insert(guide.steps, step)
		end
	end,
}

assert(loadfile(root .. "/Guides/Northrend.lua"))()
assert(loadfile(root .. "/Guides/NorthrendWaypoints.lua"))()
assert(loadfile(root .. "/Guides/Icecrown/QuestData.lua"))()
assert(loadfile(root .. "/Guides/Icecrown.lua"))()
assert(loadfile(root .. "/Guides/StormPeaks.lua"))()
assert(#sections == 2 and sections[2].guideId == "northrend", "Storm Peaks must append to Northrend")
local stormPeaksSteps = sections[2].steps
assert(#stormPeaksSteps == 8, "Storm Peaks must retain its eight ordered hub steps")
assert(#guides.northrend.steps == 23 and guides.northrend.steps[16].zone == "The Storm Peaks",
	"Storm Peaks must follow the existing 15 Icecrown steps in the Northrend guide")

local found = {}
local tasksById = {}
local taskCount, optionalDailyCount = 0, 0
for stepIndex, step in ipairs(stormPeaksSteps) do
	assert(step.zone == "The Storm Peaks", "step " .. stepIndex .. " must remain in Storm Peaks")
	assert(step.minLevel == 77 and step.maxLevel == 80, "step level range changed")
	assert(#step.questIds == #step.tasks, "step quest IDs and tasks must stay aligned")
	local stepQuestIds = {}
	for _, questId in ipairs(step.questIds) do
		assert(not stepQuestIds[questId], "duplicate quest ID in step: " .. questId)
		stepQuestIds[questId] = true
	end
	for _, task in ipairs(step.tasks) do
		assert(task.questId and stepQuestIds[task.questId], "task is missing its step quest gate")
		assert(not found[task.questId], "quest appears in multiple steps: " .. task.questId)
		found[task.questId] = true
		tasksById[task.questId] = task
		taskCount = taskCount + 1
		if task.optional then optionalDailyCount = optionalDailyCount + 1 end
	end
	for _, destination in ipairs(step.waypoints) do
		assert(destination.continent == 4 and destination.mapZone == "The Storm Peaks",
			"hub waypoint must resolve in Storm Peaks")
		assert(destination.x >= 0 and destination.x <= 100 and destination.y >= 0 and destination.y <= 100,
			"hub waypoint is outside map bounds")
	end
end

local function assertRaces(actual, expected, message)
	assert(actual and #actual == #expected, message)
	for index, race in ipairs(expected) do
		assert(actual[index] == race, message)
	end
end

assertRaces(stormPeaksSteps[6].races,
	{"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}, "Frosthold must remain Alliance-gated")
assertRaces(stormPeaksSteps[7].races,
	{"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}, "Grom'arsh must remain Horde-gated")
assertRaces(stormPeaksSteps[8].races,
	{"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}, "Camp Tunka'lo must remain Horde-gated")
assertRaces(tasksById[12885].races,
	{"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}, "Alliance Ulduar intro must be race-gated")
assertRaces(tasksById[12929].races,
	{"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}, "Horde Ulduar intro must be race-gated")
assert(found[12885] and found[12929], "both faction variants of the Ulduar intro must remain tracked")
assert(found[12953] and found[12968] and found[12994] == nil,
	"the Storm Peaks route must include available side quests and exclude daily quests")
local missingQuestIds = {
	12862, 12888, 12889, 12973, 12989, 13000, 13001, 13047, 13060, 13420,
}
-- No quest starter on AzerothCore (base or updates) or in Questie, so they cannot be taken.
for _, questId in ipairs({12881, 12890, 13053, 13417, 13843}) do
	assert(not found[questId], "unobtainable quest must stay out of the route: " .. questId)
end
for _, questId in ipairs(missingQuestIds) do
	assert(found[questId], "non-daily Storm Peaks quest is missing: " .. questId)
end
for _, questId in ipairs({12825, 12834, 12835, 12837}) do
	assert(not found[questId], "placeholder quest must remain excluded: " .. questId)
end
assert(taskCount == 140 and optionalDailyCount == 4,
	"Storm Peaks route should track 136 regular quests and four optional Loremaster dailies")
for _, questId in ipairs({12833, 12977, 12981, 13006}) do
	assert(tasksById[questId].optional, "Loremaster daily must remain optional: " .. questId)
end
for _, task in pairs(tasksById) do
	for _, questId in ipairs(task.prerequisiteQuestIds or {}) do
		assert(found[questId], "required quest is not included in the route: " .. questId)
	end
	for _, questId in ipairs(task.prerequisiteQuestAnyIds or {}) do
		assert(found[questId], "alternative prerequisite is not included in the route: " .. questId)
	end
end

print("PASS: Storm Peaks guide has " .. taskCount .. " unique tracked quests across eight hubs")