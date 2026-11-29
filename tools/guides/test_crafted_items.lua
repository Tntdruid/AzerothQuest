-- Chasing A-Me 01 (4244) asks for a Mithril Casing, which Engineers make; otherwise only the rare 7:XT in the
-- Badlands and Clunk in Searing Gorge drop it, at 4-12%. The guide sent the arrow from Un'Goro Crater to Clunk.
-- Items a profession makes and nothing else gives well (QUEST_CRAFTED_ITEMS) now say so, without that waypoint.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 3, completedQuests = {}}
addon:FinalizeGuides()

local crafted = assert(addon.QUEST_CRAFTED_ITEMS and addon.QUEST_CRAFTED_ITEMS[4244], "QuestLevels.lua lists 4244")
assert(crafted[1][1] == 10561 and crafted[1][2] == "Mithril Casing" and crafted[1][3] == "Engineering")
assert(not addon.QUEST_CRAFTED_ITEMS[4243], "the quests around it ask for nothing made")

local found = 0
for _, step in ipairs(addon.guides.kalimdor.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 4244 then
			found = found + 1
			assert(task.notice and task.notice:find("Mithril Casing is made by Engineering: buy it at the Auction House", 1, true),
				tostring(task.notice))
			assert(not task.objectiveWaypoint, "no waypoint to Clunk in Searing Gorge")
			for _, objective in ipairs(task.objectiveWaypoints or {}) do
				assert(objective.objectiveText ~= "Mithril Casing", "no waypoint to a dropper")
			end
			assert(task.turninWaypoint and task.turninWaypoint.text == "A-Me 01", "still handed in at A-Me 01")
		end
	end
end
assert(found >= 2, "both factions' Un'Goro steps have it: " .. found)
print("PASS: items only a profession gives well are bought or made, not hunted on rares")
