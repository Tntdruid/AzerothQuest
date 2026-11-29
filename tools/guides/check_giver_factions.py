"""Check that no guide task is shown to a faction whose quest givers, or whose finishers, are all hostile to it.

The server opens many quests to every race (AllowableRaces 0 or all), but a player can only take them
from a giver who is not hostile: Henchman Valik (535) has faction template 83, "Horde Generic", so the
Alliance step must not list Valik. Givers come from the server's creature_queststarter, their faction
template from creature_template, and the reaction from the client's FactionTemplate.dbc and Faction.dbc,
the way AzerothCore decides it:
- a faction with reputation (the Horde, Booty Bay, ...) reacts by the race's starting reputation in
  Faction.dbc: Hostile (below -3000) or worse cannot be talked to;
- otherwise the template's enemy list and enemy group mask against the player race's template.
Finishers are checked the same way: Jediga's deliveries to Jes'rimon in Orgrimmar cannot be handed in by
the Alliance. A giver hostile to both factions (the Sons of Hodir before their quests open, ...) is not judged, and
quests that also start from an object or item are skipped.
Exits with status 1 on any task shown to the wrong faction.

Usage (from the AzerothQuest root):
    lua tools/guides/dump_task_factions.lua > task_factions.tsv
    python -I tools/guides/check_giver_factions.py <azerothcore root> <dbc dir> [task_factions.tsv]
Without the file it runs dump_task_factions.lua itself.
"""
import csv
import io
import os
import struct
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

# race id: (player faction template, faction side)
RACES = {1: (1, "Alliance"), 3: (3, "Alliance"), 4: (4, "Alliance"), 7: (115, "Alliance"), 11: (1629, "Alliance"),
         2: (2, "Horde"), 5: (5, "Horde"), 6: (6, "Horde"), 8: (116, "Horde"), 10: (1610, "Horde")}
HOSTILE_REPUTATION = -3000  # Hostile and Hated start below this


def load_factions(server):
    """({template id: (faction, our mask, enemy mask, enemies)}, {faction: (name, reputation index, rules)})"""
    records, _ = server._read_dbc("FactionTemplate.dbc")
    templates = {}
    for record in records:
        fields = struct.unpack_from("<14I", record)
        templates[fields[0]] = (fields[1], fields[3], fields[5], {f for f in fields[6:10] if f})
    records, string = server._read_dbc("Faction.dbc")
    factions = {}
    for record in records:
        ints = struct.unpack_from("<23i", record)
        name = string(struct.unpack_from("<I", record, 23 * 4)[0])
        rules = list(zip(ints[2:6], ints[10:14]))  # (race mask, base reputation)
        factions[ints[0]] = (name, ints[1], rules)
    return templates, factions


def hostile(template_id, race, templates, factions):
    template = templates.get(template_id)
    if not template:
        return False
    faction, _, enemy_mask, enemies = template
    name, reputation_index, rules = factions.get(faction, ("?", -1, []))
    if reputation_index >= 0:
        base = next((value for mask, value in rules if mask & (1 << (race - 1))), 0)
        return base < HOSTILE_REPUTATION
    player_faction, player_mask, _, _ = templates[RACES[race][0]]
    if player_faction in enemies:
        return True
    return bool(enemy_mask & player_mask)


def main():
    server = ServerData(sys.argv[1], sys.argv[2])
    templates, factions = load_factions(server)
    giver_template = {int(row["entry"]): int(row["faction"]) for row in server.rows("creature_template")}
    givers, finishers, other_starts, other_ends = {}, {}, set(), set()
    for row in server.rows("creature_queststarter"):
        givers.setdefault(int(row["quest"]), set()).add(int(row["id"]))
    for row in server.rows("creature_questender"):
        finishers.setdefault(int(row["quest"]), set()).add(int(row["id"]))
    for row in server.rows("gameobject_questender"):
        other_ends.add(int(row["quest"]))
    for row in server.rows("gameobject_queststarter"):
        other_starts.add(int(row["quest"]))
    for row in server.rows("item_template"):
        if int(row.get("startquest") or 0):
            other_starts.add(int(row["startquest"]))

    def can_talk(npcs, side):
        return any(not hostile(giver_template.get(npc, 0), race, templates, factions)
                   for npc in npcs for race, (_, race_side) in RACES.items() if race_side == side)

    def describe(npcs):
        return ", ".join(sorted({"%d %s" % (giver_template.get(npc, 0),
                                            factions.get(templates.get(giver_template.get(npc, 0), (0,))[0], ("?",))[0])
                                 for npc in npcs}))

    problems = set()
    if len(sys.argv) > 3:
        dump = open(sys.argv[3], encoding="utf-8")
    else:
        dump = io.StringIO(subprocess.run(["lua", "tools/guides/dump_task_factions.lua"], capture_output=True,
                                          text=True, encoding="utf-8", check=True).stdout)
    for guide, step, quest, alliance, horde, text in csv.reader(dump, delimiter="\t"):
        quest = int(quest)
        for role, npcs_by_quest, others in (("givers", givers, other_starts), ("finishers", finishers, other_ends)):
            if quest in others or quest not in npcs_by_quest:
                continue
            npcs = npcs_by_quest[quest]
            reach = {side: can_talk(npcs, side) for side in ("Alliance", "Horde")}
            for side, other, shown in (("Alliance", "Horde", alliance), ("Horde", "Alliance", horde)):
                if shown and not reach[side] and reach[other]:
                    problems.add(f"{guide} step {step}: {text} is shown to the {side}, but its {role} "
                                 f"{sorted(npcs)} ({describe(npcs)}) are hostile to the {side}")
    for problem in sorted(problems):
        print("  - " + problem)
    print(f"Tasks shown to a faction their givers or finishers are hostile to: {len(problems)}")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
