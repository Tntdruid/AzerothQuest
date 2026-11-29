-- Dun Morogh, Westfall and Loch Modan coverage, from the live server's startable quests in each zone.
-- Every quest is tracked by some guide step; the excluded ones are listed with their reason.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local zones = {
	["Dun Morogh"] = {287, 291, 310, 311, 312, 313, 314, 315, 317, 318, 319, 320, 400, 403, 412, 413, 414, 415, 417, 419,
		432, 433, 466, 467, 2160, 5541},
	Westfall = {9, 12, 13, 14, 22, 36, 38, 48, 49, 50, 51, 53, 64, 65, 102, 103, 104, 132, 135, 136, 138, 139, 140, 141,
		142, 151, 152, 153, 155, 184, 6181, 6261, 6281, 6285},
	["Loch Modan"] = {161, 199, 217, 224, 237, 250, 255, 256, 257, 258, 263, 267, 271, 273, 274, 278, 280, 283, 297, 298,
		301, 302, 307, 309, 385, 416, 418, 436, 454, 531, 1338, 1339, 2038, 2500, 3182, 6387, 6388, 6391, 6392},
}
-- Found missing in a later Eastern Kingdoms audit: Hogger, Redridge's wanted posters and Morganth,
-- Wetlands' leads to Kalimdor, Valik, Supplies for Nethergarde and the Horde termite barrel quest.
zones.others = {176, 169, 180, 249, 1302, 535, 1395, 5902}
local excluded = {
	[14083] = "riding lesson from an item, not a leveling quest", [14084] = "riding lesson from an item",
	[25199] = "Operation: Gnomeregan (3.3 event)", [25212] = "Operation: Gnomeregan (3.3 event)",
	[25283] = "Operation: Gnomeregan (3.3 event)", [25286] = "level 75 Operation: Gnomeregan",
	[25500] = "Operation: Gnomeregan (3.3 event)",
	[2501] = "follows the Uldaman dungeon quest Badlands Reagent Run",
	[1132] = "Fiora Longears: a lead to Theramore on another continent, removed on request",
}

local tracked = {}
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				for _, questId in ipairs(task.questIds or {task.questId}) do tracked[questId] = task end
			end
		end
	end
end
for zone, questIds in pairs(zones) do
	for _, questId in ipairs(questIds) do
		assert(tracked[questId], ("%s quest %d is not in any guide"):format(zone, questId))
	end
end
-- Out of the leveling routes; a dungeon guide may hold them (Badlands Reagent Run II in Uldaman's).
local leveling = {}
for guideId, guide in pairs(addon.guides) do
	if not guideId:find("^dungeon_") then
		for _, step in ipairs(guide.steps) do
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" then
					for _, questId in ipairs(task.questIds or {task.questId}) do leveling[questId] = true end
				end
			end
		end
	end
end
for questId, reason in pairs(excluded) do
	assert(not leveling[questId], ("quest %d should stay out (%s)"):format(questId, reason))
end
-- The Kharanos quests added from the server stay with the Dwarf and Gnome route, not the Humans in Elwynn.
for _, questId in ipairs({417, 433, 312, 314}) do
	local races = table.concat(tracked[questId].races or {}, ",")
	assert(races == "Dwarf,Gnome", ("quest %d should be for Dwarves and Gnomes, got %s"):format(questId, races))
end
-- Sweet Amber sends a level 40 character across seven zones: optional, not part of the Westfall route.
for _, questId in ipairs({48, 49, 50, 51, 53}) do
	assert(tracked[questId].optional, ("Sweet Amber %d should be optional"):format(questId))
end
print("PASS: Dun Morogh, Westfall and Loch Modan cover every startable quest, and the later finds are tracked")
