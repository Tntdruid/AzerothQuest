-- The guides miss many of the server's quest links: Icecrown offered A Cold Front Approaches before Into The
-- Wild Green Yonder. FinalizeGuides adds what the server needs (QUEST_PREREQUISITES in QuestLevels.lua) and a
-- task leaves out, and keeps the task's own waits.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.state.db = nil

-- Quest ids without a real quest level, so raiseTaskLevels leaves them alone.
addon.QUEST_PREREQUISITES = {
	[990101] = {{990100}, {}, {}},
	[990102] = {{990100}, {}, {}},
	[990103] = {{}, {990110, 990111}, {}},
	[990104] = {{}, {990110, 990111}, {}},
	[990105] = {{}, {}, {990100}},
	[990106] = {{990100}, {}, {}},
}
local function task(questId, extra)
	local result = {questId = questId, minLevel = 10, text = "Quest " .. questId}
	for key, value in pairs(extra or {}) do result[key] = value end
	return result
end
local plain = task(990101)
local ownWait = task(990102, {prerequisiteQuestIds = {990120}})
local anyOf = task(990103)
local ownAnyOf = task(990104, {prerequisiteQuestAnyIds = {990130}})
local active = task(990105)
local optedOut = task(990106, {ignoreServerPrerequisites = true})
addon:RegisterGuide({id = "test_server_prerequisites", steps = {
	{zone = "Here", minLevel = 10, maxLevel = 12, questIds = {990100, 990110}, tasks = {task(990100), task(990110)}},
	{zone = "Later", minLevel = 10, maxLevel = 12, questIds = {990101, 990102, 990103, 990104, 990105, 990106},
		tasks = {plain, ownWait, anyOf, ownAnyOf, active, optedOut}},
}})
addon:FinalizeGuides()

local function list(values) return table.concat(values or {}, ",") end
assert(list(plain.prerequisiteQuestIds) == "990100", "a task gets the quest the server requires")
assert(list(ownWait.prerequisiteQuestIds) == "990120,990100", "and keeps its own wait")
assert(list(anyOf.prerequisiteQuestAnyIds) == "990110,990111", "a task without an \"any of\" list gets the server's")
assert(list(ownAnyOf.prerequisiteQuestAnyIds) == "990130", "a task's own \"any of\" list stays")
assert(list(active.activeParentQuestIds) == "990100" and not active.prerequisiteQuestIds,
	"an active parent stays an active parent")
assert(not optedOut.prerequisiteQuestIds, "ignoreServerPrerequisites keeps a task as written")

-- The real data: Guarded Thunderbrew Barrel is taken while Rejold's New Brew (310) is in the log, so 310 is an
-- active parent and never a quest to hand in first, which would close it for good.
dofile(root .. "/tools/load_addon.lua")(root)
addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()
local found = 0
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, entry in ipairs(step.tasks or {}) do
			if type(entry) == "table" and entry.questId == 403 then
				found = found + 1
				for _, questId in ipairs(entry.prerequisiteQuestIds or {}) do
					assert(questId ~= 310, "Guarded Thunderbrew Barrel must not wait for 310 to be handed in")
				end
			elseif type(entry) == "table" and entry.questId == 8320 then
				found = found + 1
				assert(list(entry.prerequisiteQuestIds):find("66003", 1, true),
					"Twilight Geolords waits for the progression stage quest the server requires")
			end
		end
	end
end
assert(found >= 2, "Guarded Thunderbrew Barrel and Twilight Geolords should be in the guides")

print("PASS: guide tasks get the server's prerequisites they leave out")
