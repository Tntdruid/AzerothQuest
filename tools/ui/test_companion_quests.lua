-- Colonel Kurzen (202) needs Kurzen's Head from a level 40 elite, which the quest level alone did not
-- tell, and The Hidden Key (328) sent the player into the same cave at 32 for a strongbox, a trip wasted
-- because Kurzen opens at 35. Quests needing an elite say so, and doWithQuestId makes a quest wait for
-- the one it is done with.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()
addon:FinalizeGuides() -- a second call changes nothing

local tasks = {}
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId then
			tasks[task.questId] = task
		end
	end
end
local kurzen, key = tasks[202], tasks[328]
assert(addon.QUEST_ELITES[202][1] == "Colonel Kurzen" and addon.QUEST_ELITES[202][2] == 40, "Kurzen is a level 40 elite")
assert(kurzen.notice == "Colonel Kurzen is a level 40 elite: bring a group.", "the guide says so once: " .. tostring(kurzen.notice))
assert(key.minLevel == kurzen.minLevel, "The Hidden Key waits for Colonel Kurzen")
assert(key.notice == "Do it together with Colonel Kurzen: same place.", "and says why: " .. tostring(key.notice))
assert(not addon.QUEST_ELITES[328], "the strongbox is no elite")

-- At 33 with the Small Brass Key, The Hidden Key was ready to hand in and the arrow went to the strongbox,
-- while Colonel Kurzen (in the log, opening at 35) was skipped: two trips into the same cave.
local level = 33
UnitLevel = function() return level end
local QuestState = addon.QuestState
assert(QuestState.getWaitLevel(key, "turnin") == 35, "the key waits for Kurzen even when ready to hand in")
assert(QuestState.getWaitLevel(kurzen, "active") == 35, "Kurzen in the log waits for his level")
level = 35
assert(not QuestState.getWaitLevel(key, "turnin") and not QuestState.getWaitLevel(kurzen, "active"),
	"at 35 both are due on the same trip")

print("PASS: elite quests say so and companion quests wait for each other")
