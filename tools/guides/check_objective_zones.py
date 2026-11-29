"""List guide objective spots in a zone where the server has none of the quest's targets.

Pearl Diving's Blue Pearl spot was in the Badlands, where Rigglefuzz stands, though the pearls drop from the
Saltscale murlocs on Stranglethorn's coast: there is no water there. For each task with an objective spot, the
server's kill and use targets and the creatures and objects dropping its required items are checked against the
spot's zone map: a spot whose zone map holds none of their spawns is reported, with where the targets are.
Quests whose targets have no spawns (scripted, summoned) or spawn only inside instances are skipped.

Usage (from the AzerothQuest root):
    python -I tools/guides/check_objective_zones.py <azerothcore root> <dbc dir>
"""
import os
import subprocess
import sys
from collections import Counter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

dump = subprocess.run(["lua", "-e", r'''
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
local seen = {}
for id, g in pairs(AzerothQuest.guides) do
	for _, step in ipairs(g.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId and not task.randomDrop then
				local zones = {}
				if task.objectiveWaypoint then zones[#zones + 1] = task.objectiveWaypoint.mapZone end
				for _, d in ipairs(task.objectiveWaypoints or {}) do zones[#zones + 1] = d.waypoint.mapZone end
				local key = task.questId .. table.concat(zones, ",")
				if #zones > 0 and not seen[key] then
					seen[key] = true
					print(table.concat({task.questId, task.text or "", table.concat(zones, "|")}, "\t"))
				end
			end
		end
	end
end'''], capture_output=True, text=True, encoding="utf-8", check=True).stdout

tasks = []
for line in dump.splitlines():
    quest, text, zones = line.split("\t")
    tasks.append((int(quest), text, set(zones.split("|"))))

server = ServerData(sys.argv[1], sys.argv[2])
quest_ids = {quest for quest, _, _ in tasks}
details = server.quest_details(quest_ids)
items = {item for info in details.values() for item, _ in info["items"]}
item_sources = server.item_sources(items)
wanted = {(kind, entry) for info in details.values() for kind, entry, _ in info["targets"]}
wanted |= {source for sources in item_sources.values() for source in sources}
spawns = server.spawns(wanted)

# Reviewed: the spot is right although no target lies in its zone.
REVIEWED = {
    5321: "The Sleeper Has Awakened: an escort to Maestra's Post; the horn's chest is by Kerlonian in Darkshore",
}

findings = []
for quest, text, guide_zones in tasks:
    info = details.get(quest)
    if not info or quest in REVIEWED:
        continue
    sources = [(kind, entry) for kind, entry, _ in info["targets"]]
    for item, _ in info["items"]:
        sources += sorted(item_sources.get(item, ()))
    points = [point for source in sources for point in spawns.get(source, [])]
    # Zone maps overlap at their edges (Hogger in Elwynn lies on Westfall's map too): a spot is fine when any
    # target spawn lies on its zone's map at all.
    if not points or any(server.located_in(zone, *point) for zone in guide_zones for point in points):
        continue
    zones = Counter()
    for map_id, x, y in points:
        located = server.zone_of(map_id, x, y)
        if located:
            zones[located[0]] += 1
    if not zones:  # inside an instance: the dungeon guides place those
        continue
    where = ", ".join("%s (%d)" % item for item in zones.most_common(3))
    findings.append("%s: guide spot in %s; the server's targets are in %s" % (text, ", ".join(sorted(guide_zones)), where))

print("Objective spots in a zone without the quest's targets: %d" % len(findings))
for finding in sorted(findings):
    print("  - " + finding)
