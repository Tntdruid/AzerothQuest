-- Kalimdor 43-58 coverage for both factions, from the live server's quests in each zone: every startable
-- quest is in that zone's steps, each zone has a step for both factions, and no quest is in two steps of
-- one faction. Jediga (Orgrimmar faction) is hostile to the Alliance, so her quests are Horde only.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local zones = {
	["Tanaris"] = {10, 32, 82, 110, 113, 162, 243, 351, 379, 648, 654, 841, 992, 1560, 1690, 1691, 1707, 2605, 2606, 2641, 2661, 2662, 2741, 2781, 2872, 2873, 2874, 2875, 2876, 2954, 3022, 3161, 3362, 3444, 4496, 4504, 4507, 4508, 4509, 5801, 5802, 5863, 8365, 8366},
	["Un'Goro Crater"] = {974, 980, 3844, 3845, 3881, 3882, 3883, 3884, 3908, 3909, 3912, 3913, 3914, 3941, 3942, 3961, 3962, 4005, 4084, 4141, 4142, 4144, 4145, 4147, 4243, 4244, 4245, 4284, 4285, 4287, 4288, 4289, 4290, 4291, 4292, 4301, 4321, 4491, 4492, 4501, 4502, 4503, 13850, 13887, 13906},
	["Felwood"] = {939, 4101, 4102, 4103, 4104, 4105, 4106, 4107, 4261, 4421, 4441, 4442, 4505, 4506, 4521, 4741, 4906, 5155, 5156, 5157, 5158, 5159, 5165, 5202, 5203, 5204, 5242, 5249, 5385, 5882, 5883, 5884, 5885, 5886, 6031, 6032, 6162, 8460, 8461, 8462, 8464, 8465, 8470, 4721},
	["Azshara"] = {3141, 3508, 3509, 3510, 3511, 3517, 3518, 3541, 3542, 3561, 3562, 3563, 3564, 3565, 3601, 3602, 3621, 5534, 5535, 5536, 6804, 6805},
	["Winterspring"] = {977, 3783, 4809, 4810, 4842, 4902, 5054, 5055, 5082, 5083, 5084, 5085, 5086, 5087, 5163, 5244, 5245, 5252, 5253, 6028, 6029, 6030, 6603, 6605, 8471,
		969, 975, 4861, 4863, 4864, 4882, 4883, 4901, 5056, 5057, 5121, 5123, 5128, 6604, 6606, 3661, 978, 979},
	["Silithus"] = {1125, 1126, 6844, 8277, 8278, 8280, 8281, 8282, 8284, 8279, 8283, 8285, 8287, 8304, 8306, 8308, 8309,
		8310, 8314, 8318, 8320, 8321, 8323, 8331, 8332, 8341, 8343, 8348, 8349, 8361, 8800, 9415, 9416},
}
local total = 0
for zone, expected in pairs(zones) do
	local found, factions = {}, {}
	for _, step in ipairs(addon.guides.kalimdor.steps) do
		if (step.zone or ""):sub(1, #zone) == zone then
			local faction = step.races and step.races[1] == "Human" and "alliance" or "horde"
			factions[faction] = true
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" then
					assert(not found[faction .. task.questId], ("%s: quest %d is in two %s steps"):format(zone, task.questId, faction))
					found[faction .. task.questId] = true
					found[task.questId] = true
				end
			end
		end
	end
	assert(factions.alliance and factions.horde, zone .. " has a step for both factions")
	for _, questId in ipairs(expected) do
		assert(found[questId], ("%s lacks quest %d"):format(zone, questId))
	end
	total = total + #expected
end
for _, questId in ipairs({3517, 3518, 3541, 3542, 3561, 3563, 3564, 3565}) do
	for _, step in ipairs(addon.guides.kalimdor.steps) do
		if step.zone == "Azshara" and step.races[1] == "Human" then
			for _, task in ipairs(step.tasks) do
				assert(type(task) ~= "table" or task.questId ~= questId, "the Alliance cannot hand in Jediga's delivery " .. questId)
			end
		end
	end
end
print(("PASS: Tanaris, Un'Goro, Felwood, Azshara, Winterspring and Silithus cover %d quests"):format(total))
