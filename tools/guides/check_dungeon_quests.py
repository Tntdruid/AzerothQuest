"""List guide quests that the server marks as dungeon or raid quests.

A leveling route must not require a dungeon: such a quest is either left out or kept optional with a
notice. The dungeon guides (ids "dungeon_<name>") and the progression guide (raid attunements) are where
dungeon and raid quests belong, so they are not checked. A quest counts as a dungeon quest when its
QuestInfoID is a dungeon/raid/heroic type or its QuestSortID is an instance area. Exits with status 1 when a required guide task is one.

Usage (from the AzerothQuest root):
    python -I tools/guides/check_dungeon_quests.py <azerothcore root> <dbc dir>
"""
import os
import struct
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

DUNGEON_INFO = {62, 81, 85, 88, 89}  # raid, dungeon, heroic, raid 10, raid 25

server = ServerData(sys.argv[1], sys.argv[2])
dump = subprocess.run(["lua", "-e", r'''
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
for guideId, guide in pairs(AzerothQuest.guides) do
	local raidGuide = guideId:match("^dungeon_") or guideId == "progression"
	for index, step in ipairs(not raidGuide and guide.steps or {}) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId then
				print(("%s\t%d\t%d\t%s\t%s"):format(guideId, index, task.questId, task.optional and "optional" or "required",
					task.text))
			end
		end
	end
end'''], capture_output=True, text=True, check=True).stdout

area_rows, area_string = server._read_dbc("AreaTable.dbc")
area_map = {}
for row in area_rows:
    area_id, map_id = struct.unpack_from("<2I", row, 0)
    area_map[area_id] = (map_id, area_string(struct.unpack_from("<I", row, 11 * 4)[0]))
map_rows, _ = server._read_dbc("Map.dbc")
instance_maps = {struct.unpack_from("<I", row, 0)[0] for row in map_rows if struct.unpack_from("<I", row, 8)[0] in (1, 2)}

dungeon = {}
for row in server.rows("quest_template"):
    sort, info = int(row["QuestSortID"]), int(row["QuestInfoID"])
    place = area_map.get(sort)
    if info in DUNGEON_INFO or (sort > 0 and place and place[0] in instance_maps):
        dungeon[int(row["ID"])] = place[1] if place else "dungeon"

required = 0
for line in dump.splitlines():
    guide, step, quest, kind, text = line.split("\t")
    if int(quest) in dungeon:
        required += kind == "required"
        print("%-8s %s step %s: %s [%s]" % (kind, guide, step, text, dungeon[int(quest)]))
print("Required dungeon or raid quests: %d" % required)
sys.exit(1 if required else 0)
