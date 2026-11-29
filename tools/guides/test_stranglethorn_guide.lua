-- Stranglethorn Vale coverage for both factions, from the server's QuestSortID 33 quests. Every startable
-- quest is in one Stranglethorn step per faction; the excluded ones are listed with their reason.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local shared = {583, 185, 186, 187, 188, 190, 191, 192, 193, 194, 195, 196, 197, 208, 338, 339, 340, 341, 342, 201, 189,
	213, 575, 577, 628, 605, 600, 606, 607, 609, 613, 595, 597, 599, 604, 608, 587, 576, 209, 617, 8553, 8554, 594, 630,
	348, 349, 580, 621, 1127, 9259, 619, 8552}
local alliance = {198, 215, 200, 328, 329, 330, 331, 203, 204, 574, 207, 202, 205, 206, 616, 578, 601, 602, 603, 610,
	611, 210, 627, 622, 614, 623}
local horde = {581, 582, 584, 585, 586, 588, 589, 591, 592, 593, 596, 598, 9436, 9457, 568, 569, 570, 571, 572, 573, 629,
	8551}
local excluded = {
	[796] = "UNUSED", [797] = "UNUSED", [798] = "UNUSED", [799] = "UNUSED", [612] = "UNUSED",
	[615] = "no quest starter on the server", [620] = "no quest starter on the server",
	[618] = "follows 615, which cannot be taken; Alliance gets 8553/8554 instead",
	[7810] = "Gurubashi Arena event item", [7908] = "no quest starter on the server",
	[9266] = "Making Amends is given and finished in Winterspring",
	[638] = "Trollbane is in the Hammerfall step with the Sigil chain it leads to",
	[3625] = "level 58 Blasted Lands chain", [3626] = "level 58 Blasted Lands chain",
	[9272] = "level 55 Bloodsail reputation quest", [1036] = "level 60 Bloodsail reputation quest",
	[4621] = "level 60 Bloodsail reputation quest",
	[624] = "Cortello's Riddle gives no XP on the server; the chain goes on in Dustwallow Marsh",
	[625] = "Cortello's Riddle chain, in Dustwallow Marsh", [626] = "Cortello's Riddle chain, in Dustwallow Marsh",
}

local stepsByQuest = {}
for index, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	if step.zone and step.zone:find("^Stranglethorn Vale") then
		local faction = step.races and step.races[1] == "Human" and "alliance" or "horde"
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				local key = faction .. task.questId
				assert(not stepsByQuest[key], ("quest %d is in two %s Stranglethorn steps"):format(task.questId, faction))
				stepsByQuest[key] = index
			end
		end
	end
end
local function expect(faction, list)
	for _, questId in ipairs(list) do
		assert(stepsByQuest[faction .. questId], ("%s Stranglethorn route lacks quest %d"):format(faction, questId))
	end
end
expect("alliance", shared)
expect("horde", shared)
expect("alliance", alliance)
expect("horde", horde)
for questId, reason in pairs(excluded) do
	assert(not stepsByQuest["alliance" .. questId] and not stepsByQuest["horde" .. questId],
		("quest %d should stay out (%s)"):format(questId, reason))
end
for _, questId in ipairs(horde) do
	assert(not stepsByQuest["alliance" .. questId], "Horde quest in the Alliance route: " .. questId)
end
for _, questId in ipairs(alliance) do
	assert(not stepsByQuest["horde" .. questId], "Alliance quest in the Horde route: " .. questId)
end
print("PASS: Stranglethorn Vale covers every startable quest for both factions")
