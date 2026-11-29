local root = assert(arg[1], "addon root required")

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
assert(loadfile(root .. "/Guides/EasternKingdoms.lua"))()
assert(loadfile(root .. "/Guides/ClassQuests.lua"))()

local toc = assert(io.open(root .. "/AzerothQuest.toc", "r"))
local classQuestsInToc = false
for line in toc:lines() do
	if line:gsub("\\", "/") == "Guides/ClassQuests.lua" then
		classQuestsInToc = true
		break
	end
end
toc:close()
assert(classQuestsInToc, "class quest guide module is missing from the TOC")

local classNames = {HUNTER = true}
local raceNames = {
	Human = true,
	Orc = true,
	Dwarf = true,
	NightElf = true,
	Scourge = true,
	Tauren = true,
	Gnome = true,
	Troll = true,
	BloodElf = true,
	Draenei = true,
}
-- Only the hunters' Taming the Beast quests are in the guides: the other level 10 class quests were left out.
local expectedRacesByClass = {
	HUNTER = {"Dwarf", "NightElf", "Draenei", "BloodElf", "Orc", "Troll", "Tauren"},
}
local classCoverage = {}
local classRaceCoverage = {}
local classStepCount = 0

for _, guide in pairs(AzerothQuest.guides) do
	for _, step in ipairs(guide.steps) do
		if step.text == "Complete the class quests available to your character." then
			classStepCount = classStepCount + 1
			local gatedQuestIds = {}
			for _, questId in ipairs(step.questIds) do
				gatedQuestIds[questId] = true
			end
			for _, task in ipairs(step.tasks) do
				assert(task.questId and gatedQuestIds[task.questId], "class quest task is missing its step quest gate")
				assert(task.classes and #task.classes > 0, "class quest task is missing its class gate: " .. task.text)
				assert(task.text:find("^Taming the Beast"), "only Taming the Beast is kept: " .. task.text)
				for _, class in ipairs(task.classes) do
					assert(classNames[class], "invalid class key: " .. tostring(class))
					classCoverage[class] = true
					classRaceCoverage[class] = classRaceCoverage[class] or {}
					for _, race in ipairs(task.races or {}) do
						classRaceCoverage[class][race] = true
					end
				end
				if task.races then
					for _, race in ipairs(task.races) do
						assert(raceNames[race], "invalid race key: " .. tostring(race))
					end
				end
				for _, key in ipairs({"pickupWaypoint", "objectiveWaypoint", "turninWaypoint"}) do
					local destination = task[key]
					if destination then
						assert(destination.x > 0 and destination.x <= 100, "invalid waypoint x in " .. task.text)
						assert(destination.y > 0 and destination.y <= 100, "invalid waypoint y in " .. task.text)
					end
				end
			end
		end
	end
end

assert(classStepCount == 4, "expected four class quest route steps")
for class in pairs(classNames) do
	assert(classCoverage[class], "missing level-10 class quest coverage for " .. class)
	for _, race in ipairs(expectedRacesByClass[class]) do
		assert(classRaceCoverage[class][race],
			"missing level-10 " .. class .. " quest coverage for " .. race)
	end
end
print("PASS: only Taming the Beast is kept, race-gated with valid waypoints")
