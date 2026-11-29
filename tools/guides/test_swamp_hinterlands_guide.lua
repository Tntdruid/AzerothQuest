-- Swamp of Sorrows and The Hinterlands coverage for both factions, from the live server's quests in both
-- zones. Every startable quest is in one step per faction; the excluded ones are listed with their reason.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local expected = {
	alliance = {1389, 1421, 1396, 9609, 1393, 9448, 1392, 1423, 1398, 1425, 9610,
		9470, 77, 485, 836, 4787, 1450, 1451, 1452, 1469, 9471, 2880, 2988, 2989, 2990, 2992, 2993, 2994, 9469, 9476,
		9475, 2877},
	horde = {1389, 1418, 1393, 9440, 1392, 698, 699, 1424, 1426, 1427, 1429, 1430, 1422, 1428, 2622, 2623,
		77, 485, 836, 4787, 2933, 2934, 2935, 1444, 2742, 2782, 8273, 7816, 7828, 7829, 7830, 7839, 7841, 7842,
		7843, 7844, 7840, 7815, 7849, 7850, 7845, 7846, 7847, 7861, 7862, 2937, 2938},
}
local excluded = {
	[1116] = "Dream Dust in the Swamp continues the Thousand Needles racing chain from Stranglethorn",
	[3374] = "Sunken Temple dungeon chain", [3512] = "Sunken Temple dungeon chain",
	[2932] = "Grim Message is given by Nimboya in Stranglethorn Vale",
}

local found = {}
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	local zone = step.zone or ""
	if zone:find("^Swamp of Sorrows") or zone:find("^The Hinterlands") then
		local faction = step.races and step.races[1] == "Human" and "alliance" or "horde"
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				assert(not found[faction .. task.questId], "quest in two steps: " .. task.questId)
				found[faction .. task.questId] = true
			end
		end
	end
end
for faction, list in pairs(expected) do
	for _, questId in ipairs(list) do
		assert(found[faction .. questId], ("%s route lacks quest %d"):format(faction, questId))
	end
end
for questId, reason in pairs(excluded) do
	assert(not found["alliance" .. questId] and not found["horde" .. questId], ("quest %d should stay out (%s)"):format(questId, reason))
end
print("PASS: Swamp of Sorrows and The Hinterlands cover every startable quest for both factions")
