"""Build Guides/Progression.lua: the selectable guide for mod-individual-progression's stages.

The server runs mod-individual-progression: a character moves through progression stages (0 Molten
Core ... 8 the Dark Portal ... 18 the end of WotLK) by killing raid bosses and, for three stages, by
turning in a quest (Bang a Gong!, Chaos and Destruction, Into the Breach). Each step of this guide is one
stage: the attunement and event quests it needs (every quest of their chains, followed back from the
last one through the server's PrevQuestID/NextQuestID), the boss to kill as a note, and the raid's
entrance as the step waypoint. Tasks come from generate_zone_tasks.py on the live server data; quests
inside a dungeon point to that dungeon's entrance, as 3.3.5 cannot show waypoints inside an instance.
The stages and triggers follow the module's IndividualProgression.cpp/.h; rebuild after updating it.

Usage (from the AzerothQuest root; review the diff afterwards):
    python -I tools/guides/build_progression_guide.py <azerothcore root> <dbc dir>
"""
import os
import re
import struct
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

CORE, DBC = sys.argv[1], sys.argv[2]
ALL_RACES = ["Human", "Orc", "Dwarf", "NightElf", "Scourge", "Tauren", "Gnome", "Troll", "BloodElf", "Draenei"]
CONTINENT = {"Dustwallow Marsh": 1, "Silithus": 1, "Tanaris": 1, "Hellfire Peninsula": 3, "Zangarmarsh": 3,
             "Netherstorm": 3, "Shadowmoon Valley": 3, "Terokkar Forest": 3}

# An entrance is an AreaTrigger into the instance read on a zone map, or a fixed (zone, x, y) spot.
ENTRANCES = {
    "Blackrock Depths": (1466, "Searing Gorge"),
    "Blackrock Spire": (1468, "Burning Steppes"),
    "Molten Core": (3528, "Burning Steppes"),
    "Onyxia's Lair": (2848, "Dustwallow Marsh"),
    "Blackwing Lair": (1468, "Burning Steppes"),  # through Upper Blackrock Spire
    "Ahn'Qiraj Temple": (4010, "Silithus"),
    # mod-individual-progression's Naxxramas 40 teleporter (gameobject 361001) in Eastern Plaguelands.
    "Naxxramas": ("Eastern Plaguelands", 39.24, 21.62),
    "Karazhan": (4131, "Deadwind Pass"),
    "Shadow Labyrinth": (4407, "Terokkar Forest"),
    "Serpentshrine Cavern": (4416, "Zangarmarsh"),
    "Tempest Keep": (4470, "Netherstorm"),
    "Hyjal Summit": (4319, "Tanaris"),
    "Black Temple": (4598, "Shadowmoon Valley"),
    "Sunwell Plateau": (4889, "Isle of Quel'Danas"),
}

# stage reached, title, levels, quest chains (last quests), dungeon their objectives are in, raid, note
STAGES = [
    (1, "Molten Core", 58, 60, [7848], "Blackrock Depths", "Molten Core",
     "Attune to the Core at Lothos Riftwaker, then kill Ragnaros in Molten Core to reach stage 1."),
    (2, "Onyxia's Lair", 58, 60, [6502, 6602], "Blackrock Spire", "Onyxia's Lair",
     "Earn the Drakefire Amulet (Alliance) or the Blood of the Black Dragon Champion (Horde), then kill Onyxia to reach stage 2."),
    (3, "Blackwing Lair", 60, 60, [7761], "Blackrock Spire", "Blackwing Lair",
     "Read Blackhand's Command (Upper Blackrock Spire), then kill Nefarian in Blackwing Lair to reach stage 3."),
    (4, "The Gates of Ahn'Qiraj", 60, 60, [108743, 8743], None, "Ahn'Qiraj Temple",
     "Bang the Scarab Gong in Silithus: Simply Bang a Gong! is the server's shortcut, Bang a Gong! ends the Scarab Lord chain. Either reaches stage 4."),
    (5, "The War for Ahn'Qiraj", 60, 60, [108744], None, "Ahn'Qiraj Temple",
     "Take Chaos and Destruction from Jonathan the Revelator to start the war and reach stage 5."),
    (6, "Temple of Ahn'Qiraj", 60, 60, [], None, "Ahn'Qiraj Temple",
     "Kill C'Thun in the Temple of Ahn'Qiraj to reach stage 6. Naxxramas and the Scourge Invasion follow."),
    (7, "Naxxramas and the Scourge Invasion", 60, 60,
     [9121, 9122, 9123, 9153, 9085, 9154, 9260, 9261, 9262, 9263, 9264, 9265, 9292, 9310, 9301, 9302, 9304],
     None, "Naxxramas",
     "Fight the Scourge Invasion for the Argent Dawn, attune at Archmage Angela Dosantos, and kill Kel'Thuzad in Naxxramas to reach stage 7."),
    (8, "The Dark Portal", 60, 60, [10259], None, None,
     "Turn in Into the Breach to Agent Proudwell at the Dark Portal: it opens the Dark Portal (stage 8)."),
    (9, "Karazhan", 68, 70, [9837], "Shadow Labyrinth", "Karazhan",
     "Earn the Master's Key from Khadgar, then kill Prince Malchezaar in Karazhan to reach stage 9."),
    (10, "Serpentshrine Cavern and Tempest Keep", 70, 70, [10901, 10888], None, "Tempest Keep",
     "Attune to Serpentshrine Cavern and Tempest Keep, then kill Kael'thas Sunstrider in Tempest Keep to reach stage 10."),
    (12, "Hyjal Summit and Black Temple", 70, 70, [10445, 10985], None, "Black Temple",
     "Attune to Hyjal Summit and the Black Temple, then kill Illidan Stormrage to reach stage 12."),
    (13, "Sunwell Plateau", 70, 70, [], None, "Sunwell Plateau",
     "Kill Kil'jaeden in the Sunwell Plateau to reach stage 13 and open the Wrath of the Lich King raids."),
]

# Chains that reach a stage another way too: optional, with a note. Bang a Gong! ends the long Scarab Lord
# chain; the module's Simply Bang a Gong! opens the gates on its own.
OPTIONAL_CHAINS = {8743: "Optional: the Scarab Lord chain. Simply Bang a Gong! opens the gates without it."}

# Objectives the server has no spawn for, so generate_zone_tasks.py cannot place them: the boar digs the
# Shadowmoon Tubers up, and Veneratus the Many is summoned. Used only while the task has no objective.
HAND_OBJECTIVES = {
    10514: ("Shadowmoon Valley", "Shadowmoon Tubers", 51.91, 20.48),
    10540: ("Shadowmoon Valley", "Veneratus the Many", 45.58, 28.33),
}

server = ServerData(CORE, DBC)
trigger_rows, _ = server._read_dbc("AreaTrigger.dbc")
triggers = {}
for row in trigger_rows:
    trigger, map_id = struct.unpack_from("<2I", row, 0)
    triggers[trigger] = (map_id,) + struct.unpack_from("<2f", row, 8)

# Quests 90000-99999 are the server owner's own test quests; the module's own quests are 108743 and up.
quest_rows = {int(r["ID"]): r for r in server.rows("quest_template") if not 90000 <= int(r["ID"]) < 100000}
links = {int(r["ID"]): r for r in server.rows("quest_template_addon")}
start_items = {int(r.get("startquest", 0) or 0) for r in server.rows("item_template")}
givers = server.quest_givers(set(quest_rows))


def entrance(name):
    spot = ENTRANCES[name]
    if isinstance(spot[0], str):
        return spot
    map_id, x, y = triggers[spot[0]]
    point = server.to_map(spot[1], map_id, x, y)
    return spot[1], round(point[0], 2), round(point[1], 2)


def startable(quest):
    row = quest_rows.get(quest)
    return row is not None and (quest in givers["pickup"] or quest in start_items) \
        and "<UNUSED>" not in row["LogTitle"] and not int(links.get(quest, {}).get("SpecialFlags", 0) or 0) & 1


def previous_quests(quest):
    previous = int(links.get(quest, {}).get("PrevQuestID", 0) or 0)
    result = [previous] if previous > 0 else []
    return result + [other for other, row in links.items() if int(row["NextQuestID"] or 0) == quest and other != previous]


def chain(anchors):
    found = []

    def walk(quest):
        if quest in found or not startable(quest):
            return
        found.append(quest)
        for previous in previous_quests(quest):
            walk(previous)

    for quest in anchors:
        walk(quest)
    return sorted(found)


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def waypoint_call(zone, text, x, y):
    return "waypoint(%d, %s, %s, %s, %s)" % (CONTINENT.get(zone, 2), lua_string(zone), lua_string(text), x, y)


tool = os.path.join(os.path.dirname(os.path.abspath(__file__)), "generate_zone_tasks.py")
out = ["-- Generated by tools/guides/build_progression_guide.py from the live server data and mod-individual-",
       "-- progression's stages; rebuild instead of editing. One step per progression stage: its attunement and",
       "-- event quests, the boss that moves you on, and the raid entrance.",
       "local addon = AzerothQuest", "if not addon then return end", "",
       "local function waypoint(continent, mapZone, text, x, y)",
       "\treturn {continent = continent, mapZone = mapZone, text = text, x = x, y = y}", "end", "",
       "local function stage(zone, minLevel, maxLevel, text, note, entrance, tasks)",
       "\tlocal questIds = {}", "\tfor _, task in ipairs(tasks) do",
       "\t\tif type(task) == \"table\" then questIds[#questIds + 1] = task.questId end", "\tend",
       "\ttable.insert(tasks, 1, note)",
       "\t-- A stage reached by a boss kill alone has no quests the guide can see completed: it yields to the",
       "\t-- next stage with quests, and its note stays in the guide window.",
       "\treturn {zone = zone, minLevel = minLevel, maxLevel = maxLevel, text = text, questIds = questIds,",
       "\t\ttasks = tasks, waypoints = entrance and {entrance} or nil, autoAdvance = #questIds == 0 or nil}",
       "end", "",
       "-- Listed after the leveling and dungeon guides (guide.order).",
       "addon:RegisterGuide({id = \"progression\", title = \"Progression (mod-individual-progression)\", order = 200,",
       "\tsteps = {}})", "addon:RegisterGuideSection(\"progression\", {"]
total = 0
for reached, title, min_level, max_level, anchors, dungeon, raid, note in STAGES:
    ids = chain(anchors)
    optional_notes = {}
    for anchor in anchors:
        if anchor in OPTIONAL_CHAINS:
            for quest in chain([anchor]):
                optional_notes[quest] = OPTIONAL_CHAINS[anchor]
    raid_spot = entrance(raid) if raid else None
    entrance_call = waypoint_call(raid_spot[0], raid + " entrance", raid_spot[1], raid_spot[2]) if raid_spot else "nil"
    tasks = []
    if ids:
        hint = (raid_spot or ("Blasted Lands",))[0]
        args = [sys.executable, "-I", tool, CORE, DBC, "--zone", hint, "--races", ",".join(ALL_RACES), "--keep-away"]
        if dungeon:
            spot = entrance(dungeon)
            args += ["--entrance", "%s,%s,%s,%s entrance" % (spot[0], spot[1], spot[2], dungeon)]
        output = subprocess.run(args + [str(q) for q in ids], capture_output=True, text=True, check=True).stdout
        for block in re.findall(r"\t\{\n(.*?)\n\t\},", output, re.S):
            lines = block.split("\n")
            quest = int(re.search(r"questId = (\d+)", block).group(1))
            if quest in optional_notes:
                if "optional = true" not in block:
                    lines.append("\t\toptional = true,")
                if "notice =" not in block:
                    lines.append("\t\tnotice = %s," % lua_string(optional_notes[quest]))
            if quest in HAND_OBJECTIVES and "objectiveWaypoint" not in block:
                lines = [line for line in lines if line.strip() != "navigateToTurnin = true,"]
                lines.append("\t\tobjectiveWaypoint = %s," % waypoint_call(*HAND_OBJECTIVES[quest]))
            if "turninWaypoint" not in block and raid_spot:
                lines.append("\t\tturninWaypoint = %s," % entrance_call)
            tasks.append("\t\t{\n" + "\n".join("\t" + line for line in lines) + "\n\t\t},")
    total += len(tasks)
    stage_title = "Progression %d: %s" % (reached, title)
    out.append("\tstage(%s, %d, %d,\n\t\t%s,\n\t\t%s,\n\t\t%s, {" % (
        lua_string(stage_title), min_level, max_level, lua_string(note), lua_string(note), entrance_call))
    out.extend(tasks)
    out.append("\t}),")
    print("stage %2d %-40s %3d quests" % (reached, title, len(tasks)), file=sys.stderr)
out += ["})", ""]
with open("Guides/Progression.lua", "w", encoding="utf-8", newline="\n") as handle:
    handle.write("\n".join(out))
print("Wrote Guides/Progression.lua: %d stages, %d tasks" % (len(STAGES), total), file=sys.stderr)
