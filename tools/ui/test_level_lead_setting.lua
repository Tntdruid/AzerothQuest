-- The options slider sets how far above the player's level guide quests open (questLevelLead, 1-10).
-- The guides apply it when they are finalized, after the character's settings are loaded.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local function task(questId)
	for _, guide in pairs(addon.guides) do
		for _, step in ipairs(guide.steps) do
			for _, entry in ipairs(step.tasks or {}) do
				if type(entry) == "table" and entry.questId == questId then
					return entry
				end
			end
		end
	end
end
-- Loading leaves the server's levels alone: the raise waits for the setting.
assert(task(523).minLevel == 30, "Baron's Demise keeps the server's level 30 until the guides are finalized")

addon.state.db = {questLevelLead = 3}
addon:FinalizeGuides()
assert(addon.QUEST_LEVEL_LEAD == 3, "the character's setting is used")
assert(task(523).minLevel == 37, "with 3 levels, Baron's Demise (level 40) opens at 37")
assert(task(500).minLevel == 33, "with 3 levels, Crushridge Bounty (level 36) opens at 33")

print("PASS: the quest level setting decides when guide quests open")
