-- Thousand Needles and Dustwallow Marsh coverage, from the live server's quests in both zones. Every
-- startable quest is in one step per faction; the excluded ones are listed with their reason.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local expected = {
	horde = {4542, 4841, 5064, 1149, 1150, 1151, 1152, 1154, 6627, 1159, 6628, 1394, 4821, 4865, 5062, 5088, 4881, 4966,
		9431, 9433, 9434, 4767, 4770, 4904, 5147, 5151, 1147, 1148, 1184,
		1201, 1202, 1238, 1239, 1240, 1261, 1262, 7541, 1251, 1321, 1322, 1323, 1276, 1268, 11124, 11225, 1269, 1273,
		11204, 11200, 11201, 11203, 11205, 11206, 1270, 9437, 11186, 11213, 11215, 1166, 1168, 1169, 1170, 1171, 1172,
		1173, 1205},
	alliance = {1179, 1135, 1219, 1220, 1253, 1319, 1320, 1282, 1284, 11123, 11126, 11128, 11133, 11134, 11136, 11137,
		11138, 11139, 11140, 11141, 11142, 11222, 11223, 11177, 11191, 11192, 11193, 11194, 11209, 11210, 11198, 1222,
		1271, 1204, 1260, 1258, 1252, 1259, 1285, 1286, 1287, 11143, 11144, 11148, 11149, 11150, 11151, 11152, 11145,
		11146, 11147, 11185, 11212, 11214},
	both = {1104, 1105, 1106, 1107, 1108, 1137, 1190, 1194, 1192, 1191, 1110, 5762, 1175, 1111, 1112, 1114, 1115, 1176,
		1178, 1180, 1181, 1182, 1183, 1186, 1187, 1188, 1189,
		1218, 1206, 1203, 1177, 11180, 11181, 11183, 11169, 11173, 11156, 11158, 11160, 11161, 11159, 11162, 11184,
		11207, 11208, 11211, 11172, 11174, 11217},
}
local excluded = {
	[5361] = "Family Tree is in the Desolace step, where its objective is",
	[1100] = "Lonebrow's Journal is a lead-in in the dungeon guides",
	[2769] = "a dungeon quest (QuestInfo 81)",
	[1116] = "continues in Swamp of Sorrows", [1117] = "continues in Stranglethorn Vale",
	[1118] = "continues in Stranglethorn Vale", [1119] = "Stranglethorn Vale", [1120] = "Stranglethorn Vale",
	[1121] = "Stranglethorn Vale", [1122] = "Stranglethorn Vale",
	[6570] = "level 60 Onyxia attunement", [6582] = "level 60 dungeon", [6583] = "level 60 dungeon",
	[6584] = "level 60 dungeon", [6585] = "level 60 dungeon", [6601] = "level 60 Onyxia attunement",
}

local found = {}
for _, step in ipairs(addon.guides.kalimdor.steps) do
	local zone = step.zone or ""
	if zone:find("^Thousand Needles") or zone:find("^Dustwallow Marsh") then
		local faction = step.races and step.races[1] == "Human" and "alliance" or "horde"
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				local key = faction .. task.questId
				assert(not found[key], ("quest %d is in two %s steps"):format(task.questId, faction))
				found[key] = true
			end
		end
	end
end
local function expect(faction, list)
	for _, questId in ipairs(list) do
		assert(found[faction .. questId], ("%s route lacks quest %d"):format(faction, questId))
	end
end
expect("horde", expected.horde)
expect("alliance", expected.alliance)
expect("horde", expected.both)
expect("alliance", expected.both)
for _, questId in ipairs(expected.horde) do
	assert(not found["alliance" .. questId], "Horde quest in the Alliance route: " .. questId)
end
for _, questId in ipairs(expected.alliance) do
	assert(not found["horde" .. questId], "Alliance quest in the Horde route: " .. questId)
end
for questId, reason in pairs(excluded) do
	assert(not found["alliance" .. questId] and not found["horde" .. questId], ("quest %d should stay out (%s)"):format(questId, reason))
end
print("PASS: Thousand Needles and Dustwallow Marsh cover every startable quest for both factions")
