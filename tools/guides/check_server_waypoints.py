"""Check guide pickup and turn-in waypoints against the AzerothCore server's quest givers.

Usage (from the AzerothQuest root):
    lua tools/guides/dump_guide_waypoints.lua > waypoints.tsv
    python -I tools/guides/check_server_waypoints.py <azerothcore root> <dbc dir> waypoints.tsv [max distance]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

server = ServerData(sys.argv[1], sys.argv[2])
MAX_DISTANCE = float(sys.argv[4]) if len(sys.argv) > 4 else 3.0

tasks = [line.rstrip("\n").split("\t") for line in open(sys.argv[3], encoding="utf-8-sig") if line.strip()]
givers = server.quest_givers({int(task[3]) for task in tasks})
wanted = {source for role in givers.values() for sources in role.values() for source in sources}
spawns = server.spawns(wanted)
names = server.names(wanted)

questie_zones = server.questie_zones()
# Questie's zone is wrong for these: they stand inside a city whose map lies over the region's.
CITY_NPCS = {"Regnus Thundergranite": "Ironforge"}  # Hall of Arms; Questie says Dun Morogh
findings, checked, no_giver, wrong_map, no_giver_labels = [], 0, [], [], []
for guide, step, step_zone, quest_id, text, kind, zone, x, y, label, item_start in tasks:
    if kind == "pickup" and item_start:
        continue
    quest_id, x, y = int(quest_id), float(x), float(y)
    candidates = [(names.get(source, "?"), map_id, sx, sy)
                  for source in givers[kind].get(quest_id, []) for map_id, sx, sy in spawns.get(source, [])]
    if not candidates:
        no_giver.append("%s step %s %s %s (%s)" % (guide, step, kind, text, label))
        no_giver_labels.append((no_giver[-1], label))
        continue
    checked += 1
    best = None
    for name, map_id, sx, sy in candidates:
        point = server.to_map(zone, map_id, sx, sy)
        # Inside an instance (Udalo in the Arcatraz): the waypoint belongs at its entrance.
        entrances = [server.to_map(zone, e[1], e[2], e[3]) for e in server.instance_entrances().get(map_id, [])]
        entrances = [e for e in entrances if e]
        if entrances:
            point = min(entrances, key=lambda e: math.hypot(e[0] - x, e[1] - y))
        if point and -5 <= point[0] <= 105 and -5 <= point[1] <= 105:
            distance = math.hypot(point[0] - x, point[1] - y)
            if best is None or distance < best[0]:
                best = (distance, name, map_id, sx, sy)
    if best and best[0] <= MAX_DISTANCE:
        # Right spot, but on a neighbour's map? At a map edge (Kargath on Badlands) the arrow and the
        # zone matching need the zone the game reports there, which is Questie's zone for the giver.
        sources = givers[kind].get(quest_id, [])
        known = next((questie_zones[s] for s in sources if s in questie_zones), None)
        if known and known != zone and CITY_NPCS.get(best[1]) != zone                 and server.located_in(known, best[2], best[3], best[4]):
            point = server.located_in(known, best[2], best[3], best[4])[1]
            wrong_map.append("%s step %s (%s): %s\n      %-7s %s %.2f, %.2f [%s]; the game puts %s in %s %.2f, %.2f"
                             % (guide, step, step_zone, text, kind, zone, x, y, label, best[1], known, point[0], point[1]))
        continue
    # Givers inside an instance have no zone map; the dungeon guide points to the entrance instead.
    if not best and label.endswith(" entrance") and all(not server.zone_of(m, sx, sy, zone)
                                                         for _, m, sx, sy in candidates):
        continue
    name, map_id, sx, sy = best[1:] if best else candidates[0]
    located = server.zone_of(map_id, sx, sy, zone)
    actual = "%s in %s %.2f, %.2f" % (name, located[0], located[1][0], located[1][1]) \
        if located else "%s on map %d (no zone map)" % (name, map_id)
    actual += " (%.1f away)" % best[0] if best else " (other zone)"
    findings.append("%s step %s (%s): %s\n      %-7s %s %.2f, %.2f [%s]; server: %s"
                    % (guide, step, step_zone, text, kind, zone, x, y, label, actual))

print("Checked %d pickup/turn-in waypoints against server spawns (max distance %.1f)" % (checked, MAX_DISTANCE))
# Without a spawn is often on purpose, and the waypoint says how the NPC appears: "(use Archmage Vargoth's
# Staff)", "(with you)", "(where Kirith the Damned falls)", a hub for a phased NPC, a dungeon entrance. Those
# without such a note are listed apart for review: On the Offensive had no giver at all.
unexplained = [entry for entry, label in no_giver_labels if "(" not in label and not label.endswith(" entrance")]
print("Waypoints without a server quest giver/finisher spawn: %d" % len(no_giver))
for entry in no_giver:
    print("  - " + entry)
print("Of those, without a note on how the NPC appears (review): %d" % len(unexplained))
for entry in unexplained:
    print("  - " + entry)
print("Waypoints on another zone's map than the game reports for their NPC: %d" % len(wrong_map))
for entry in wrong_map:
    print("  - " + entry)
print("Waypoints away from their server quest giver or finisher: %d" % len(findings))
for finding in findings:
    print("  - " + finding)
sys.exit(1 if findings or wrong_map else 0)
