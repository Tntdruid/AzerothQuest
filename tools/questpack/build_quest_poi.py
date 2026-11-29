"""Build the quest pack's map areas (quest_poi, quest_poi_points) from the live AzerothCore export.

The 3.3.5 client draws a quest's objective areas and its turn-in on the world map from quest_poi and
quest_poi_points (the quest_template POI columns are not used for that). The pack's quests have none, so
this writes them: for every kill objective (ObjectiveIndex 0-1) and the quest item (ObjectiveIndex 4) the
spawn groups of the creatures in the quest's zone, each as the convex hull of its spawns in world
coordinates; for the turn-in (ObjectiveIndex -1) the finisher's spawn. Run after the packs are applied and the
live database exported again; the user applies the SQL and restarts the worldserver.

Usage (from the AzerothQuest root):
    python -I tools/questpack/build_quest_poi.py <azerothcore root> <dbc dir> sql/<date>_quest_pack_poi.sql [spec.py ...]
Specs after the output (tools/questpack/*.py) add quests the export does not have yet.
"""
import math
import os
import runpy
import struct
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "guides"))
from azerothcore_data import ServerData  # noqa: E402

FIRST, LAST = 900001, 900999
GROUP_DISTANCE = 120.0  # yards: spawns closer than this belong to one area
MIN_RADIUS = 35.0  # yards: an area of one or two spawns, or a thin one, is drawn at least this wide
MAX_AREAS = 3  # per objective, the largest spawn groups


def ids_clause(column, ids):
    ids = sorted(ids)
    if ids == list(range(ids[0], ids[-1] + 1)):
        return "`%s` BETWEEN %d AND %d" % (column, ids[0], ids[-1])
    return "`%s` IN (%s)" % (column, ", ".join(map(str, ids)))


def groups(points):
    """Spawn groups: single-linkage clusters of (x, y) within GROUP_DISTANCE, largest first."""
    left, found = list(points), []
    while left:
        group, frontier = [left.pop()], None
        frontier = list(group)
        while frontier:
            p = frontier.pop()
            near = [q for q in left if math.hypot(p[0] - q[0], p[1] - q[1]) <= GROUP_DISTANCE]
            for q in near:
                left.remove(q)
            group += near
            frontier += near
        found.append(group)
    return sorted(found, key=len, reverse=True)


def hull(points):
    """Convex hull (monotone chain), counter-clockwise."""
    points = sorted(set(points))
    if len(points) < 3:
        return points

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in points:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(points):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def area_polygon(points):
    """The group's outline, widened to at least MIN_RADIUS around its centre."""
    cx = sum(p[0] for p in points) / len(points)
    cy = sum(p[1] for p in points) / len(points)
    outline = hull(points)
    if len(outline) >= 3 and min(max(abs(p[0] - cx) for p in outline), max(abs(p[1] - cy) for p in outline)) >= MIN_RADIUS:
        return [(round(x), round(y)) for x, y in outline]
    radius = max([MIN_RADIUS] + [math.hypot(p[0] - cx, p[1] - cy) for p in points])
    return [(round(cx + radius * math.cos(i * math.pi / 4)), round(cy + radius * math.sin(i * math.pi / 4)))
            for i in range(8)]


def main():
    server = ServerData(sys.argv[1], sys.argv[2])
    area_rows, area_string = server._read_dbc("AreaTable.dbc")
    area_names = {struct.unpack_from("<I", row, 0)[0]: area_string(struct.unpack_from("<I", row, 11 * 4)[0])
                  for row in area_rows}
    map_rows, _ = server._read_dbc("WorldMapArea.dbc")
    world_map_areas = {}  # (zone name, map id): WorldMapArea ID
    for row in map_rows:
        wma_id, map_id, area_id = struct.unpack_from("<3I", row, 0)
        if area_id in area_names:
            world_map_areas.setdefault((area_names[area_id], map_id), wma_id)

    quests = {int(row["ID"]): row for row in server.rows("quest_template") if FIRST <= int(row["ID"]) <= LAST}
    givers = server.quest_givers(set(quests))
    wanted_items = {int(row["RequiredItemId1"]) for row in quests.values() if int(row["RequiredItemId1"])}
    item_sources = server.item_sources(wanted_items)
    # Pack specs given after the output file fill in quests the export does not have yet: the Western Plaguelands'
    # new quests had no map areas until the next export. Giver and finisher, kill targets and item drops come from
    # the spec; the spawns still come from the export.
    for spec_path in sys.argv[4:]:
        spec = runpy.run_path(spec_path)
        for entry, _, _, _, sources in spec.get("ITEMS", []):
            item_sources.setdefault(entry, {("creature", creature) for creature, _, _ in sources})
        for quest in spec["QUESTS"]:
            if quest["id"] in quests:
                continue
            kills = list(quest.get("kill", [])) + [(0, 0)] * 2
            item, _ = quest.get("item", (0, 0))
            quests[quest["id"]] = {"ID": str(quest["id"]), "QuestSortID": str(quest["sort"]),
                                   "RequiredNpcOrGo1": str(kills[0][0]), "RequiredNpcOrGo2": str(kills[1][0]),
                                   "RequiredItemId1": str(item)}
            givers["turnin"][quest["id"]] = [("creature", quest["giver"])]
    keys = {key for found in givers["turnin"].values() for key in found}
    for row in quests.values():
        keys |= {("creature", int(row["RequiredNpcOrGo%d" % i])) for i in (1, 2) if int(row["RequiredNpcOrGo%d" % i]) > 0}
    for sources in item_sources.values():
        keys |= {source for source in sources if source[0] == "creature"}
    places = server.spawns(keys)

    def in_zone(spawn_keys, zone):
        """{(map, zone): [(x, y)]} of the spawns, the quest's zone first when it has any."""
        by_zone = {}
        for key in spawn_keys:
            for map_id, x, y in places.get(key, ()):
                located = server.located_in(zone, map_id, x, y) or server.zone_of(map_id, x, y, zone)
                if located:
                    by_zone.setdefault((map_id, located[0]), []).append((x, y))
        if not by_zone:
            return None
        best = max(by_zone, key=lambda k: (k[1] == zone, len(by_zone[k])))
        return best[0], best[1], by_zone[best]

    poi_rows, point_rows, skipped = [], [], []
    for quest_id, row in sorted(quests.items()):
        zone = area_names.get(int(row["QuestSortID"]))
        objectives = [(i - 1, [("creature", int(row["RequiredNpcOrGo%d" % i]))]) for i in (1, 2)
                      if int(row["RequiredNpcOrGo%d" % i]) > 0]
        item = int(row["RequiredItemId1"])
        if item:
            objectives.append((4, sorted(s for s in item_sources.get(item, ()) if s[0] == "creature")))
        finisher = (givers["turnin"].get(quest_id) or [None])[0]
        if finisher:
            objectives.append((-1, [finisher]))
        poi_id = 0
        for objective_index, spawn_keys in objectives:
            found = in_zone(spawn_keys, zone)
            wma = found and world_map_areas.get((found[1], found[0]))
            if not wma:
                skipped.append("%d objective %d" % (quest_id, objective_index))
                continue
            map_id, _, points = found
            areas = [points[:1]] if objective_index == -1 else groups(points)[:MAX_AREAS]
            for group in areas:
                poi_rows.append("(%d, %d, %d, %d, %d, 0, 0, 1, 0)" % (quest_id, poi_id, objective_index, map_id, wma))
                outline = [(round(group[0][0]), round(group[0][1]))] if objective_index == -1 else area_polygon(group)
                point_rows += ["(%d, %d, %d, %d, %d, 0)" % (quest_id, poi_id, i, x, y) for i, (x, y) in enumerate(outline)]
                poi_id += 1

    ids = sorted(quests)
    out = ["-- Target database: acore_world", "--",
           "-- AzerothQuest quest pack: map areas for quests %d-%d." % (ids[0], ids[-1]),
           "-- The world map's objective areas and turn-in markers (quest_poi, quest_poi_points), built by",
           "-- tools/questpack/build_quest_poi.py from the creatures' spawns: one area per spawn group, the convex hull",
           "-- of its spawns; ObjectiveIndex 0-1 kill objectives, 4 the quest item, -1 the turn-in.",
           "--", "-- Safe to run twice. Restart the worldserver afterwards.", "",
           "DELETE FROM `quest_poi` WHERE %s;" % ids_clause("QuestID", ids),
           "INSERT INTO `quest_poi` (`QuestID`, `id`, `ObjectiveIndex`, `MapID`, `WorldMapAreaId`, `Floor`, `Priority`, "
           "`Flags`, `VerifiedBuild`) VALUES",
           ",\n".join(poi_rows) + ";", "",
           "DELETE FROM `quest_poi_points` WHERE %s;" % ids_clause("QuestID", ids),
           "INSERT INTO `quest_poi_points` (`QuestID`, `Idx1`, `Idx2`, `X`, `Y`, `VerifiedBuild`) VALUES",
           ",\n".join(point_rows) + ";", "",
           "-- Revert:",
           "-- DELETE FROM `quest_poi_points` WHERE %s;" % ids_clause("QuestID", ids),
           "-- DELETE FROM `quest_poi` WHERE %s;" % ids_clause("QuestID", ids)]
    with open(sys.argv[3], "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(out) + "\n")
    print("Wrote %s: %d areas, %d points for %d quests" % (sys.argv[3], len(poi_rows), len(point_rows), len(quests)),
          file=sys.stderr)
    for line in skipped:
        print("no area: " + line, file=sys.stderr)


if __name__ == "__main__":
    main()
