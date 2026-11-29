"""Print each quest's levels, starters, finishers and objective locations from the server data.

Usage: python -I tools/guides/server_quest_info.py <azerothcore root> <dbc dir> [--zone "Zone Name"] <quest id> [...]
--zone prefers that zone's map when a spawn lies inside several overlapping zone maps.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

RACES = [(1, "Human"), (2, "Orc"), (4, "Dwarf"), (8, "NightElf"), (16, "Scourge"), (32, "Tauren"),
         (64, "Gnome"), (128, "Troll"), (512, "BloodElf"), (1024, "Draenei")]

args = sys.argv[3:]
zone = None
if args[:1] == ["--zone"]:
    zone, args = args[1], args[2:]
server = ServerData(sys.argv[1], sys.argv[2])
quest_ids = {int(value) for value in args}

details = server.quest_details(quest_ids)
givers = server.quest_givers(quest_ids)
items = {item for quest in details.values() for item, _ in quest["items"]}
item_sources = server.item_sources(items)
wanted = {source for role in givers.values() for sources in role.values() for source in sources}
wanted |= {(kind, entry) for quest in details.values() for kind, entry, _ in quest["targets"]}
wanted |= {source for sources in item_sources.values() for source in sources}
spawns = server.spawns(wanted)
questie_zones = server.questie_zones()
names = server.names(wanted | {("item", item) for item in items})


def place(sources):
    points = [point for source in sources for point in spawns.get(source, [])]
    # Questie's zone for the NPC/object settles overlapping zone maps; otherwise prefer the guide zone.
    known = [questie_zones[source] for source in sources if source in questie_zones]
    center = server.center(points, known[0] if known else zone, zone, known[0] if known else None)
    return "%s %.2f, %.2f (%d spawns)" % center if center else "no spawns"


for quest in sorted(quest_ids):
    info = details.get(quest)
    if not info:
        print("%d: not in quest_template" % quest)
        continue
    races = [name for bit, name in RACES if info["races"] & bit]
    print("%d %s  level %d, min %d, races %s%s" % (quest, info["title"], info["level"], info["minLevel"],
                                                     ",".join(races) or "all",
                                                     ", start item %d" % info["startItem"] if info["startItem"] else ""))
    for role in ("pickup", "turnin"):
        sources = givers[role].get(quest, [])
        if not sources:
            print("    %-6s (none)" % role)
        for source in sources:
            print("    %-6s %s: %s" % (role, names.get(source, "?"), place([source])))
    for kind, entry, count in info["targets"]:
        print("    target %s x%d: %s" % (names.get((kind, entry), "?"), count, place([(kind, entry)])))
    for item, count in info["items"]:
        sources = sorted(item_sources.get(item, ()))
        droppers = ", ".join(names.get(source, "?") for source in sources[:4])
        print("    item   %s x%d from %s: %s" % (names.get(("item", item), "?"), count, droppers or "?", place(sources)))
