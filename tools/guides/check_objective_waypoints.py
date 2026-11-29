"""Check objective waypoints whose quest has a single named target against its server spawn.

When a quest's only objective source (a kill target, or the one creature/object that drops the quest
item) has exactly one spawn on the server, the guide's objectiveWaypoint should be at that spawn.
Waypoints taken from older Questie data drift (for example Zzarc' Vul in Duskwood). Exits with status
1 when a waypoint is further away than the limit and is not a reviewed exception.

Usage (from the AzerothQuest root):
    python -I tools/guides/check_objective_waypoints.py <azerothcore root> <dbc dir> [max distance]
"""
import math
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

MAX_DISTANCE = float(sys.argv[3]) if len(sys.argv) > 3 else 3.0
# Reviewed: the waypoint deliberately points somewhere else than the single source spawn.
EXCEPTIONS = {
    465: "the Dragonmaw catapults are the objective; Nek'rosh only drops the gift",
    5321: "escort of Kerlonian; the chest spawn is not on the Ashenvale map",
    9531: "the naga flag meeting point, not the engineer who starts the event",
    9666: "the Wrathscale Lair camp, which Lord Xiz guards",
    9667: "High Chief Bristlelimb drops the key; the princess is the turn-in point",
    9756: "the agent is an invisible trigger; the waypoint is the interrogation camp",
}

server = ServerData(sys.argv[1], sys.argv[2])
dump = subprocess.run(["lua", "-e", r'''
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
for guideId, guide in pairs(AzerothQuest.guides) do
	for index, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			local w = type(task) == "table" and task.questId and task.objectiveWaypoint
			if w and w.x then
				print(table.concat({guideId, index, task.questId, w.mapZone, w.x, w.y, w.text}, "\t"))
			end
		end
	end
end'''], capture_output=True, text=True, check=True).stdout
rows = [line.split("\t") for line in dump.splitlines() if line.strip()]
details = server.quest_details({int(row[2]) for row in rows})
item_sources = server.item_sources({item for info in details.values() for item, _ in info["items"]})
sources = {}
for quest, info in details.items():
    sources[quest] = [(kind, entry) for kind, entry, _ in info["targets"]] + \
        [source for item, _ in info["items"] for source in sorted(item_sources.get(item, ()))]
wanted = {source for found in sources.values() for source in found}
spawns, names = server.spawns(wanted), server.names(wanted)

checked, findings = 0, []
for guide, step, quest, zone, x, y, text in rows:
    quest, x, y = int(quest), float(x), float(y)
    found = sources.get(quest, [])
    if len(found) != 1 or len(spawns.get(found[0], [])) != 1:
        continue
    map_id, sx, sy = spawns[found[0]][0]
    point = server.to_map(zone, map_id, sx, sy)
    if not point:
        continue
    checked += 1
    distance = math.hypot(point[0] - x, point[1] - y)
    if distance > MAX_DISTANCE and quest not in EXCEPTIONS:
        findings.append("%s step %s quest %d [%s] at %.2f, %.2f; server %s at %.2f, %.2f in %s (%.1f away)"
                        % (guide, step, quest, text, x, y, names.get(found[0], "?"), point[0], point[1], zone, distance))
print("Checked %d single-source objective waypoints (max distance %.1f)" % (checked, MAX_DISTANCE))
print("Objective waypoints away from their server spawn: %d" % len(findings))
for finding in findings:
    print("  - " + finding)
sys.exit(1 if findings else 0)
