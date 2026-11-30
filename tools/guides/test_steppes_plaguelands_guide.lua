-- Burning Steppes, Western and Eastern Plaguelands coverage for both factions, from the live server's quests.
-- Repeatable turn-ins, dungeon and raid chains (Scholomance, Stratholme, Blackrock Depths, Naxxramas) and
-- reputation rewards are left out; everything else is in one step per faction.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local both = {4296, 4726, 4808, 4022, 4023,
	5021, 5050, 5051, 4984, 4985, 5058, 5060, 4971, 4972, 5154, 6004, 6023, 6025, 5861, 5862, 5944,
	5142, 5149, 5211, 5503, 5601, 6021, 6164, 5152, 5153, 5168, 5210, 5241, 5542, 5543, 5544, 5742, 5181, 5781, 5845,
	5846, 6026, 6041, 5206, 5941, 6024, 5065}
local expected = {
	alliance = {3823, 3824, 3825, 4182, 4183, 4184, 4185, 4186, 4223, 4224, 4283, 5022, 5092, 5215, 5216, 5217, 5219,
		5220, 5222, 5223, 5225, 5226, 5237, 5097, 211, 5401, 4986, 5904, 6389, 9474, 9446, 6184, 5903, 5246, 5247, 5248,
		6185, 9664,
		-- The Scholomance key from Araj the Summoner in Andorhal, after Fire Plume Forged.
		5803, 5505},
	horde = {3821, 3822, 4061, 4062, 5023, 5096, 5228, 5229, 5230, 5231, 5232, 5233, 5234, 5235, 5236, 5238, 5098, 105,
		5405, 4987, 6390, 9443, 9444, 5093, 5094, 5095, 10374, 5901, 5902, 6042, 6136, 6145, 14350, 6146, 6147, 6148, 9665,
		-- Nathanos Blightcaller is friendly to the Horde alone.
		6022, 6133, 6135, 6144, 14349, 5804, 5511},
}
for _, list in pairs(expected) do
	for _, questId in ipairs(both) do table.insert(list, questId) end
end
local excluded = {
	[5218] = "repeatable cauldron", [5221] = "repeatable cauldron", [5224] = "repeatable cauldron",
	[5227] = "repeatable cauldron", [4973] = "repeatable",
	[5533] = "Scholomance", [5537] = "Scholomance", [5538] = "Scholomance", [838] = "Scholomance",
	[964] = "Scholomance", [5514] = "Scholomance", [5342] = "Scholomance", [5461] = "Scholomance",
	[5162] = "Blackrock Spire chain", [4463] = "repeatable libram", [5522] = "dungeon (QuestInfo 81)",
	[5721] = "raid-flagged Battle of Darrowshire (QuestInfo 62)", [5942] = "follows the Battle of Darrowshire",
	[6187] = "raid-flagged (QuestInfo 62)", [8929] = "Stratholme (Anthion)", [9121] = "Naxxramas",
	[5504] = "reputation reward", [5281] = "dungeon (QuestInfo 81)",
}

local found = {}
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	local zone = step.zone or ""
	if zone:find("^Burning Steppes") or zone:find("Plaguelands") then
		local faction = step.races and step.races[1] == "Human" and "alliance" or "horde"
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				assert(not found[faction .. task.questId], "quest in two steps: " .. task.questId)
				found[faction .. task.questId] = task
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
-- Locked Away comes in two parts, neither taken (QuestType 0: the outhouse and the cabinet only ask for a key): the
-- outhouse (5059) with the Wandering Skeleton's key brings out Farmer Dalson, whose key opens the cabinet (5060).
-- The guide had only the cabinet, with no word of its key, then waited for 5060 in the log, which never happens.
assert(found.alliance5059 and found.horde5059 and found.alliance5059.preparation.items[1].itemId == 12738,
	"the outhouse part, with the skeleton's key")
assert(found.alliance5060.prerequisiteQuestIds[1] == 5059 and found.alliance5060.preparation.items[1].itemId == 12739,
	"the cabinet after the outhouse, its key from Farmer Dalson")
-- Until the key is in the bags the arrow goes to Farmer Dalson, then to the cabinet.
local bags = 0
GetItemCount = function(item) return item == 12739 and bags or 0 end
assert(addon.Waypoints.getTaskWaypoint(found.alliance5060, "pickup").text:find("Farmer Dalson", 1, true), "to Farmer Dalson first")
bags = 1
assert(addon.Waypoints.getTaskWaypoint(found.alliance5060, "pickup").text == "Locked Cabinet", "then the cabinet")
GetItemCount = nil
-- The termite barrel goes on the Northridge Lumber Mill crate, which the server spawns.
assert(found.alliance5904.turninWaypoint.x == 48.35, "A Plague Upon Thee ends at the Northridge Lumber Mill crate")
print("PASS: Burning Steppes and the Plaguelands cover every startable leveling quest for both factions")
