"""Build Guides/QuestPack.lua: the quest pack's quests (900001+, sql/*_quest_pack_*.sql) as guide tasks.

Run after the packs are applied and the live database exported again: every quest's giver, finisher and objectives
come from the export (ServerData), placed on the zone maps the guide uses. Each quest goes into the step of its zone
for each faction that may take it (STEPS; a zone without a step of its own goes to a neighbouring one), as an
optional task: it gets the arrow like any other, but does not hold a step. Quests with no step for their faction
(the Barrens for the Alliance) are left to Questie. Rebuild QuestTargets.lua afterwards
(tools/guides/build_quest_targets.py), so the tracker's target button knows the mobs that drop the pack's items.

Usage (from the AzerothQuest root):
    python -I tools/questpack/build_guide_tasks.py <azerothcore root> <dbc dir> [spec.py ...]
Specs after the dbc dir (tools/questpack/*.py) add quests the export does not have yet.
"""
import os
import runpy
import struct
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "guides"))
from azerothcore_data import ServerData  # noqa: E402

FIRST, LAST = 900001, 900999
ALLIANCE_MASK, HORDE_MASK = 1101, 690
CONTINENT_INDEX = {0: 2, 1: 1}  # map id: GetMapContinents index

# zone: (guide, Alliance step, Horde step); None where the faction has no step.
STEPS = {
    "Badlands": ("eastern_kingdoms", "Badlands", "Badlands: Kargath"),
    "Searing Gorge": ("eastern_kingdoms", "Searing Gorge: Thorium Point", "Searing Gorge: Thorium Point"),
    "Blasted Lands": ("eastern_kingdoms", "Blasted Lands", "Blasted Lands"),
    "Deadwind Pass": ("eastern_kingdoms", "Blasted Lands", "Blasted Lands"),
    "Swamp of Sorrows": ("eastern_kingdoms", "Swamp of Sorrows", "Swamp of Sorrows: Stonard"),
    "Burning Steppes": ("eastern_kingdoms", "Burning Steppes: Morgan's Vigil", "Burning Steppes: Flame Crest"),
    "Alterac Mountains": ("eastern_kingdoms", "Hillsbrad Foothills: Southshore", "Hillsbrad Foothills: Tarren Mill"),
    "The Hinterlands": ("eastern_kingdoms", "The Hinterlands: Aerie Peak", "The Hinterlands: Revantusk Village"),
    "Arathi Highlands": ("eastern_kingdoms", "Arathi Highlands: Refuge Pointe", "Arathi Highlands: Hammerfall"),
    "Western Plaguelands": ("eastern_kingdoms", "Western Plaguelands: Chillwind Camp", "Western Plaguelands: The Bulwark"),
    "Eastern Plaguelands": ("eastern_kingdoms", "Eastern Plaguelands: Light's Hope Chapel", "Eastern Plaguelands: Light's Hope Chapel"),
    "Felwood": ("kalimdor", "Felwood: The Emerald Sanctuary", "Felwood: The Emerald Sanctuary"),
    "Azshara": ("kalimdor", "Azshara", "Azshara"),
    "Desolace": ("kalimdor", "Desolace: Centaur clans and the south", "Desolace: Shadowprey Village and the south"),
    "Thousand Needles": ("kalimdor", "Thousand Needles: The Shimmering Flats", "Thousand Needles: The Shimmering Flats"),
    "Stonetalon Mountains": ("kalimdor", "Stonetalon Mountains", "Stonetalon Mountains"),
    "Tanaris": ("kalimdor", "Tanaris: Gadgetzan and Steamwheedle Port", "Tanaris: Gadgetzan and Steamwheedle Port"),
    "The Barrens": ("kalimdor", None, "The Barrens: Camp Taurajo"),
    "Darkshore": ("kalimdor", "Darkshore: Auberdine to Ashenvale", None),
    "Ashenvale": ("kalimdor", "Ashenvale: Raene's Cleansing", "Ashenvale: Horde at Splintertree Post"),
}
# (first quest, last quest, a quest item of the pack): the guide offers a pack's quests only when the server knows
# that item (QuestState.isPackInstalled), so a server without the pack is not sent to quests it does not have.
PACKS = [
    (900001, 900009, 900001),  # Badlands, Searing Gorge, Blasted Lands
    (900010, 900014, 900005),  # Swamp of Sorrows
    (900015, 900020, 900007),  # Burning Steppes
    (900021, 900026, 900009),  # Alterac Mountains
    (900027, 900050, 900010),  # Kalimdor
    (900051, 900072, 900017),  # Hinterlands, Tanaris, Deadwind Pass, Arathi Highlands, the Barrens
    (900073, 900078, 900023),  # Darkshore
    (900079, 900092, 900025),  # Western Plaguelands
    (900093, 900100, 900029),  # Eastern Plaguelands
    (900101, 900105, 900031),  # Searing Gorge and Blasted Lands, levels 46-55
    (900106, 900110, 900033),  # Ashenvale for the Alliance, levels 21-27
]


def pack_item(quest_id):
    for first, last, item in PACKS:
        if first <= quest_id <= last:
            return item
    raise SystemExit("quest %d is in no pack: add it to PACKS" % quest_id)


# Quests whose giver stands at another hub than the zone's usual step.
STEP_OVERRIDES = {900050: "Ashenvale: Horde at Zoram'gar", 900072: "The Barrens: Ratchet and the north"}


def lua(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def clean(name):
    return name.strip("'").replace("\\'", "'")


def main():
    server = ServerData(sys.argv[1], sys.argv[2])
    area_rows, area_string = server._read_dbc("AreaTable.dbc")
    zone_names = {struct.unpack_from("<I", row, 0)[0]: area_string(struct.unpack_from("<I", row, 11 * 4)[0])
                  for row in area_rows}
    quests = {int(row["ID"]): row for row in server.rows("quest_template") if FIRST <= int(row["ID"]) <= LAST}
    creatures = {int(row["entry"]): clean(row["name"]) for row in server.rows("creature_template")}
    items = {int(row["entry"]): clean(row["name"]) for row in server.rows("item_template")}
    givers = server.quest_givers(set(quests))
    wanted_items = {int(row["RequiredItemId1"]) for row in quests.values() if int(row["RequiredItemId1"])}
    item_sources = server.item_sources(wanted_items)
    # Pack specs given after the dbc dir fill in quests the export does not have yet, so the guide gets a pack's
    # quests before the next export: the Western Plaguelands' new quests. Spawns still come from the export.
    for spec_path in sys.argv[3:]:
        spec = runpy.run_path(spec_path)
        for entry, name, _, _, sources in spec.get("ITEMS", []):
            items.setdefault(entry, name)
            item_sources.setdefault(entry, {("creature", creature) for creature, _, _ in sources})
        for quest in spec["QUESTS"]:
            if quest["id"] in quests:
                continue
            kills = list(quest.get("kill", [])) + [(0, 0)] * 2
            item, _ = quest.get("item", (0, 0))
            quests[quest["id"]] = {"ID": str(quest["id"]), "QuestSortID": str(quest["sort"]),
                                   "AllowableRaces": str(quest.get("races", 0)), "MinLevel": str(quest["min"]),
                                   "LogTitle": quest["title"], "RequiredNpcOrGo1": str(kills[0][0]),
                                   "RequiredNpcOrGo2": str(kills[1][0]), "RequiredItemId1": str(item)}
            givers["pickup"][quest["id"]] = [("creature", quest["giver"])]
            givers["turnin"][quest["id"]] = [("creature", quest["giver"])]
    keys = {key for role in givers.values() for found in role.values() for key in found}
    for row in quests.values():
        keys |= {("creature", int(row["RequiredNpcOrGo%d" % i])) for i in (1, 2) if int(row["RequiredNpcOrGo%d" % i]) > 0}
    for sources in item_sources.values():
        keys |= {source for source in sources if source[0] == "creature"}
    places = server.spawns(keys)

    def waypoint(key, zone, text):
        points = places.get(key)
        if not points:
            return None
        found = server.center(points, preferred=zone, known=zone)
        if not found:
            return None
        map_id = points[0][0]
        return "waypoint(%d, %s, %s, %.2f, %.2f)" % (CONTINENT_INDEX.get(map_id, 2), lua(found[0]), lua(text),
                                                     found[1], found[2])

    # A quest's mobs must be hostile to every faction it is for: The Laughing Sisters (900108) asked the Alliance to
    # kill Darnassus' own dryads. Stops the build with the quests to fix.
    friendly_targets = []
    for quest_id, row in sorted(quests.items()):
        races = int(row["AllowableRaces"])
        factions = {name for name, mask in (("Alliance", ALLIANCE_MASK), ("Horde", HORDE_MASK)) if not races or races & mask}
        targets = {int(row["RequiredNpcOrGo%d" % i]) for i in (1, 2) if int(row["RequiredNpcOrGo%d" % i]) > 0}
        item = int(row["RequiredItemId1"])
        targets |= {source[1] for source in item_sources.get(item, ()) if source[0] == "creature"} if item else set()
        for target in sorted(targets):
            clash = server.friendly_to(target) & factions
            if clash:
                friendly_targets.append("%d %s: %s %d is friendly to the %s" % (
                    quest_id, clean(row["LogTitle"]), creatures.get(target, "?"), target, ", ".join(sorted(clash))))
    if friendly_targets:
        raise SystemExit("quests whose mobs cannot be killed:\n  " + "\n  ".join(friendly_targets))

    blocks = {}
    for quest_id, row in sorted(quests.items()):
        zone = zone_names.get(int(row["QuestSortID"]))
        if zone not in STEPS:
            print("no step for %d %s (%s)" % (quest_id, clean(row["LogTitle"]), zone), file=sys.stderr)
            continue
        guide, alliance_step, horde_step = STEPS[zone]
        races = int(row["AllowableRaces"])
        giver = (givers["pickup"].get(quest_id) or [None])[0]
        finisher = (givers["turnin"].get(quest_id) or [None])[0]
        pickup = giver and waypoint(giver, zone, creatures.get(giver[1], "?"))
        turnin = finisher and waypoint(finisher, zone, creatures.get(finisher[1], "?"))
        objectives = []
        for i in (1, 2):
            target = int(row["RequiredNpcOrGo%d" % i])
            if target > 0:
                spot = waypoint(("creature", target), zone, creatures.get(target, "?"))
                if spot:
                    objectives.append((creatures.get(target, "?"), spot))
        item = int(row["RequiredItemId1"])
        if item:
            for source in sorted(item_sources.get(item, ())):
                spot = source[0] == "creature" and waypoint(source, zone, creatures.get(source[1], "?"))
                if spot:
                    objectives.append((items.get(item, "?"), spot))
        lines = ["\t{", "\t\tquestId = %d," % quest_id,
                 "\t\ttext = %s," % lua("%s (%d)" % (clean(row["LogTitle"]), quest_id)),
                 "\t\tminLevel = %d," % int(row["MinLevel"]),
                 "\t\tpackItem = %d," % pack_item(quest_id)]
        if pickup:
            lines.append("\t\tpickupWaypoint = %s," % pickup)
        if objectives:
            lines.append("\t\tobjectiveWaypoints = {")
            lines += ["\t\t\t{objectiveText = %s, waypoint = %s}," % (lua(text), spot) for text, spot in objectives]
            lines.append("\t\t},")
        if turnin:
            lines.append("\t\tturninWaypoint = %s," % turnin)
        lines += ["\t\toptional = true,", "\t},"]
        for faction, step, mask in (("Alliance", alliance_step, ALLIANCE_MASK), ("Horde", horde_step, HORDE_MASK)):
            if races and not races & mask:
                continue
            step = STEP_OVERRIDES.get(quest_id, step) if step else None
            if not step:
                print("no %s step for %d %s (%s): Questie only" % (faction, quest_id, clean(row["LogTitle"]), zone),
                      file=sys.stderr)
                continue
            blocks.setdefault((guide, step, faction), []).append("\n".join(lines))

    out = ["-- Generated by tools/questpack/build_guide_tasks.py from the live AzerothCore export; rebuild after adding",
           "-- quest packs (sql/*_quest_pack_*.sql). The quest pack's scaling quests (900001+) in the steps of their zones,",
           "-- optional: they get the arrow but do not hold a step.",
           "local addon = AzerothQuest", "if not addon then return end", "",
           "local function waypoint(continent, mapZone, text, x, y)",
           "\treturn {continent = continent, mapZone = mapZone, text = text, x = x, y = y}", "end", ""]
    count = 0
    for (guide, step, faction), tasks in sorted(blocks.items()):
        out.append("addon:AddTasksToStep(%s, %s, %s, {" % (lua(guide), lua(step), lua(faction)))
        out += tasks
        out += ["})", ""]
        count += len(tasks)
    with open("Guides/QuestPack.lua", "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(out))
    print("Wrote Guides/QuestPack.lua: %d tasks in %d steps from %d quests" % (count, len(blocks), len(quests)),
          file=sys.stderr)


if __name__ == "__main__":
    main()
