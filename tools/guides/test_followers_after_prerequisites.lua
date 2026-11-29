-- A quest listed before the step that holds its prerequisite kept that step open until the later one was
-- done, and the guide went back for it: The Story Thus Far... sat in Icecrown's step 29, after 12806 in
-- step 30. FinalizeGuides moves such a quest, and its own followers, to its prerequisite's step, but only
-- into a step for all of its races, and not past the step a return split gave its prerequisite.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
state.db = nil

-- Quest ids without a real quest level, so raiseTaskLevels leaves them at level 10.
local function task(questId, extra)
	local result = {questId = questId, minLevel = 10, text = "Quest " .. questId}
	for key, value in pairs(extra or {}) do result[key] = value end
	return result
end
local function stepOf(steps, questId)
	for index, step in ipairs(steps) do
		for _, entry in ipairs(step.tasks or {}) do
			if type(entry) == "table" and entry.questId == questId then
				return index
			end
		end
	end
end

local alliance = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local follower = task(990002, {prerequisiteQuestIds = {990001}})
local nextFollower = task(990003, {prerequisiteQuestIds = {990002}})
local eitherFollower = task(990005, {prerequisiteQuestAnyIds = {990001, 990004}})
local everyone = task(990007, {prerequisiteQuestIds = {990006}})
addon:RegisterGuide({id = "test_followers", steps = {
	{zone = "First", minLevel = 10, maxLevel = 12, questIds = {990002, 990003, 990005, 990007}, tasks = {follower, nextFollower, eitherFollower, everyone}},
	{zone = "Second", minLevel = 10, maxLevel = 12, questIds = {990001}, tasks = {task(990001)}},
	{zone = "Third", minLevel = 10, maxLevel = 12, questIds = {990004}, tasks = {task(990004)}},
	{zone = "Alliance only", minLevel = 10, maxLevel = 12, races = alliance, questIds = {990006}, tasks = {task(990006)}},
}})
addon:FinalizeGuides()
local steps = addon.guides.test_followers.steps

assert(stepOf(steps, 990002) == 2, "a quest moves to its prerequisite's step")
assert(stepOf(steps, 990003) == 2, "and its own follower moves with it")
assert(stepOf(steps, 990005) == 2, "any of several prerequisites: the earliest step that has one")
assert(stepOf(steps, 990007) == 1, "a step for fewer races does not take a quest for every race")
local listed = {}
for _, questId in ipairs(steps[2].questIds) do listed[questId] = true end
assert(listed[990002] and listed[990003] and listed[990005], "the moved quests count for their new step")
for _, questId in ipairs(steps[1].questIds) do
	assert(questId == 990007, "the first step no longer waits for the quests that left it")
end

print("PASS: quests move after the step of their prerequisite")
