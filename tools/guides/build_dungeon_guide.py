"""Build Guides/Dungeons.lua: one selectable guide per classic leveling dungeon, from the server data.

Each dungeon guide (id "dungeon_<name>") has one step whose zone is the dungeon name. The step
holds every startable quest whose QuestSortID is the dungeon, plus the lead-in quests (server
PrevQuestID/NextQuestID) that no other guide tracks; lead-ins are optional. Tasks come from
generate_zone_tasks.py. 3.3.5 cannot show waypoints inside an instance, so objectives, pickups and
turn-ins inside the dungeon point to its entrance (an AreaTrigger into the instance map). Quests open
to both factions are gated to the faction their givers serve (Questie NPC reaction); a dungeon whose
quests all belong to one faction gets guide `races`, so the other faction does not see it.

Usage (from the AzerothQuest root; review the diff afterwards):
    python -I tools/guides/build_dungeon_guide.py <azerothcore root> <dbc dir> [questie root]
"""
import os
import re
import struct
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

CORE, DBC = sys.argv[1], sys.argv[2]
QUESTIE = sys.argv[3] if len(sys.argv) > 3 else \
    r"C:\Games\World of Warcraft Min Server\Interface\AddOns\QuestieAzeroth"
ALLIANCE_RACES = ["Human", "Dwarf", "Gnome", "NightElf", "Draenei"]
HORDE_RACES = ["Orc", "Scourge", "Tauren", "Troll", "BloodElf"]
ALLIANCE_MASK, HORDE_MASK = 1101, 690

# name, entrance AreaTrigger and the zone its map coordinates are read in, level range, step text
DUNGEONS = [
    ("Wailing Caverns", 228, "The Barrens", 15, 25,
     "The Wailing Caverns lie below the oasis south-west of the Crossroads. The Druids of the Fang and Naralex's dream wait inside."),
    ("The Deadmines", 78, "Westfall", 15, 25,
     "The Deadmines are under Moonbrook in southern Westfall. Edwin VanCleef leads the Defias Brotherhood inside."),
    ("Shadowfang Keep", 145, "Silverpine Forest", 18, 28,
     "Shadowfang Keep stands south of the Sepulcher in Silverpine Forest. Archmage Arugal waits at the top."),
    ("Blackfathom Deeps", 257, "Ashenvale", 20, 30,
     "Blackfathom Deeps is reached through the Zoram Strand coast in north-west Ashenvale. Aku'Mai lies at the bottom."),
    ("The Stockade", 101, "Stormwind City", 22, 30,
     "The Stockade is in Stormwind's Mage Quarter. The prisoners have risen under Bazil Thredd."),
    ("Gnomeregan", 324, "Dun Morogh", 24, 34,
     "Gnomeregan is in western Dun Morogh. Mekgineer Thermaplugg holds the irradiated city."),
    ("Razorfen Kraul", 244, "The Barrens", 25, 35,
     "Razorfen Kraul is in the far south of The Barrens. Charlga Razorflank leads the quilboar."),
    ("Scarlet Monastery", 45, "Tirisfal Glades", 28, 45,
     "The Scarlet Monastery is in north-eastern Tirisfal Glades: Graveyard, Library, Armory and Cathedral wings."),
    ("Razorfen Downs", 442, "The Barrens", 33, 43,
     "Razorfen Downs sits on the border of The Barrens and Thousand Needles. Amnennar the Coldbringer rules it."),
    ("Uldaman", 286, "Badlands", 36, 47,
     "Uldaman is in the north of the Badlands. Archaedas guards the titan vault."),
    ("Zul'Farrak", 924, "Tanaris", 42, 50,
     "Zul'Farrak is in north-western Tanaris. Chief Ukorz Sandscalp and Gahz'rilla wait inside."),
    ("Maraudon", 3134, "Desolace", 42, 52,
     "Maraudon is in western Desolace, past the Valley of Spears. Princess Theradras rules its depths."),
    # Levels 45-60: the dungeons of the road to 60 and the progression's pre-raid gear.
    ("Sunken Temple", 446, "Swamp of Sorrows", 45, 55,
     "The Temple of Atal'Hakkar lies sunken in the Pool of Tears in the Swamp of Sorrows. The Avatar of Hakkar and Eranikus wait below."),
    ("Blackrock Depths", 1466, "Searing Gorge", 52, 60,
     "Blackrock Depths is reached through Blackrock Mountain, between Searing Gorge and the Burning Steppes. Emperor Dagran Thaurissan rules the Dark Iron dwarves."),
    ("Blackrock Spire", 1468, "Searing Gorge", 55, 60,
     "Blackrock Spire rises at the top of Blackrock Mountain: Lower Spire with Overlord Wyrmthalak, Upper Spire with General Drakkisath."),
    ("Dire Maul", 3189, "Feralas", 55, 60,
     "Dire Maul is the ruined city of Eldre'Thalas in eastern Feralas: East, West and North wings."),
    ("Scholomance", 2567, "Western Plaguelands", 58, 60,
     "Scholomance is on Caer Darrow, the island in the lake of southern Western Plaguelands. Darkmaster Gandling teaches necromancy there."),
    ("Stratholme", 2214, "Eastern Plaguelands", 58, 60,
     "Stratholme is in the far north of Eastern Plaguelands: the Scarlet half and Baron Rivendare's undead half."),
]
# Verified exclusions beyond the automatic ones (no starter, <UNUSED>, repeatable, event).
EXCLUDED = {
    4601: "alternate Sparklematic 5200 variant (2951 is kept)",
    4602: "alternate Sparklematic 5200 variant (2951 is kept)",
    4605: "alternate Sparklematic 5200 variant (2952 is kept)",
    4606: "alternate Sparklematic 5200 variant (2952 is kept)",
}

server = ServerData(CORE, DBC)
area_rows, area_string = server._read_dbc("AreaTable.dbc")
sort_names = {}
for row in area_rows:
    sort_names[struct.unpack_from("<I", row, 0)[0]] = area_string(struct.unpack_from("<I", row, 11 * 4)[0])
trigger_rows, _ = server._read_dbc("AreaTrigger.dbc")
triggers = {}
for row in trigger_rows:
    trigger, map_id = struct.unpack_from("<2I", row, 0)
    triggers[trigger] = (map_id,) + struct.unpack_from("<2f", row, 8)

# Quests 90000-99999 are the server owner's own test quests; the module's own quests are 108743 and up.
quest_rows = {int(r["ID"]): r for r in server.rows("quest_template") if not 90000 <= int(r["ID"]) < 100000}
links = {int(r["ID"]): r for r in server.rows("quest_template_addon")}
events = {int(r["questId"]) for r in server.rows("game_event_seasonal_questrelation")}
events |= {int(r["quest"]) for t in ("game_event_creature_quest", "game_event_gameobject_quest") for r in server.rows(t)}
start_items = {int(r.get("startquest", 0) or 0) for r in server.rows("item_template")}

# Quests the other guides already track (Dungeons.lua is loaded too: DungeonExtras.lua adds to its guides).
dump = subprocess.run(["lua", "-e", r'''
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
for id, guide in pairs(AzerothQuest.guides) do
	if not id:match("^dungeon_") then
		for _, step in ipairs(guide.steps) do
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and task.questId then print(task.questId) end
			end
		end
	end
end'''], capture_output=True, text=True, check=True).stdout
tracked = {int(line) for line in dump.split()}

all_ids = set(quest_rows)
givers = server.quest_givers(all_ids)


def startable(quest):
    row = quest_rows[quest]
    return (quest in givers["pickup"] or quest in start_items) and "<UNUSED>" not in row["LogTitle"] \
        and "<nyi>" not in row["LogTitle"] and not int(links.get(quest, {}).get("SpecialFlags", 0) or 0) & 1 \
        and quest not in events and quest not in EXCLUDED


def previous_quests(quest):
    previous = int(links.get(quest, {}).get("PrevQuestID", 0) or 0)
    result = [previous] if previous > 0 else []
    result += [other for other, row in links.items() if int(row["NextQuestID"] or 0) == quest and other != previous]
    return result


# Questie NPC reaction ("A", "H", "AH") gates quests whose givers serve one faction.
reactions = {}
with open(os.path.join(QUESTIE, "Database", "Wotlk", "wotlkNpcDB.lua"), encoding="utf-8") as handle:
    for line in handle:
        match = re.match(r"\[(\d+)\] = \{'(?:[^'\\]|\\.)*',(.*)", line)
        if match:
            react = re.search(r",\"(A|H|AH)\",", match.group(2))
            reactions[int(match.group(1))] = react.group(1) if react else "AH"


def giver_factions(quest):
    allowed = {"A", "H"}
    for role in ("pickup", "turnin"):
        sources = givers[role].get(quest, [])
        served = set()
        for kind, entry in sources:
            served |= set(reactions.get(entry, "AH")) if kind == "creature" else {"A", "H"}
        if sources and served:
            allowed &= served
    mask = int(quest_rows[quest]["AllowableRaces"]) or ALLIANCE_MASK | HORDE_MASK
    if not mask & ALLIANCE_MASK:
        allowed.discard("A")
    if not mask & HORDE_MASK:
        allowed.discard("H")
    return allowed


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


KALIMDOR_ZONES = ("The Barrens", "Ashenvale", "Tanaris", "Desolace", "Feralas")
steps = []
assigned = set()
for name, trigger, zone, min_level, max_level, text in DUNGEONS:
    map_id, x, y = triggers[trigger]
    ex, ey = server.to_map(zone, map_id, x, y)
    entrance = (zone, round(ex, 2), round(ey, 2))
    quests = sorted(q for q, row in quest_rows.items()
                    if sort_names.get(int(row["QuestSortID"])) == name and startable(q) and q not in tracked)
    lead_ins = []

    def walk(quest):
        for previous in previous_quests(quest):
            if previous in tracked or previous in quests or previous in lead_ins or previous in assigned:
                continue
            if previous in quest_rows and startable(previous):
                lead_ins.append(previous)
                walk(previous)

    for quest in list(quests):
        walk(quest)
    ids = quests + sorted(lead_ins)
    assigned.update(ids)
    output = subprocess.run(
        [sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "generate_zone_tasks.py"),
         CORE, DBC, "--zone", zone, "--races", ",".join(ALLIANCE_RACES + HORDE_RACES), "--home", zone,
         "--entrance", "%s,%s,%s,%s entrance" % (zone, entrance[1], entrance[2], name), "--keep-away"]
        + [str(q) for q in ids], capture_output=True, text=True, check=True).stdout
    entrance_call = 'waypoint(%d, %s, %s, %s, %s)' % (1 if zone in KALIMDOR_ZONES else 2,
                                                      lua_string(zone), lua_string(name + " entrance"), entrance[1], entrance[2])
    tasks, dungeon_factions = [], set()
    for block in re.findall(r"\t\{\n(.*?)\n\t\},", output, re.S):
        quest = int(re.search(r"questId = (\d+)", block).group(1))
        lines = [line for line in block.split("\n") if not line.strip().startswith("races =")]
        notices = []
        if "pickupWaypoint" not in block:
            lines.append("\t\tpickupWaypoint = %s," % entrance_call)
            notices.append("Starts inside %s." % name)
        if "turninWaypoint" not in block:
            lines.append("\t\tturninWaypoint = %s," % entrance_call)
            notices.append("Turned in inside %s." % name)
        factions = giver_factions(quest)
        if quest not in lead_ins:
            dungeon_factions |= factions
        if factions == {"A"}:
            lines.append("\t\traces = {%s}," % ", ".join(lua_string(r) for r in ALLIANCE_RACES))
        elif factions == {"H"}:
            lines.append("\t\traces = {%s}," % ", ".join(lua_string(r) for r in HORDE_RACES))
        if quest in lead_ins:
            if not any("optional = true" in line for line in lines):
                lines.append("\t\toptional = true,")
            notices.append("Lead-in for the %s quests." % name)
        if notices:
            lines.append("\t\tnotice = %s," % lua_string(" ".join(notices)))
        tasks.append("\t\t\t{\n" + "\n".join("\t\t" + line for line in lines) + "\n\t\t\t},")
    steps.append((name, min_level, max_level, text, entrance_call, tasks, dungeon_factions))
    print("%-18s %3d quests, %2d lead-ins, entrance %s" % (name, len(quests), len(lead_ins), entrance), file=sys.stderr)

out = ["-- Generated by tools/guides/build_dungeon_guide.py from the AzerothCore server data; rebuild instead",
       "-- of editing by hand. Waypoints inside an instance cannot be shown in 3.3.5, so they use the entrance.",
       "local addon = AzerothQuest", "if not addon then return end", "",
       "local function waypoint(continent, mapZone, text, x, y)",
       "\treturn {continent = continent, mapZone = mapZone, text = text, x = x, y = y}", "end", "",
       "-- One guide per dungeon, listed after the leveling guides in level order (guide.order).",
       "local function dungeonGuide(id, order, races, zone, minLevel, maxLevel, text, entrance, tasks)",
       "	local questIds = {}", "	for _, task in ipairs(tasks) do", "		questIds[#questIds + 1] = task.questId", "	end",
       "	addon:RegisterGuide({id = id, title = (\"Dungeon: %s (%d-%d)\"):format(zone, minLevel, maxLevel),",
       "		order = order, races = races, steps = {}})",
       "	addon:RegisterGuideSection(id, {{zone = zone, minLevel = minLevel, maxLevel = maxLevel, text = text,",
       "		questIds = questIds, tasks = tasks, waypoints = {entrance}}})", "end", "",
       "local alliance = {%s}" % ", ".join(lua_string(r) for r in ALLIANCE_RACES),
       "local horde = {%s}" % ", ".join(lua_string(r) for r in HORDE_RACES), ""]
for index, (name, min_level, max_level, text, entrance_call, tasks, factions) in enumerate(steps, 1):
    guide_id = "dungeon_" + re.sub(r"[^a-z]+", "_", name.lower()).strip("_")
    races = "alliance" if factions == {"A"} else "horde" if factions == {"H"} else "nil"
    out.append("dungeonGuide(%s, %d, %s, %s, %d, %d, %s, %s, {" % (lua_string(guide_id), 100 + index, races,
               lua_string(name), min_level, max_level, lua_string(text), entrance_call))
    out.extend("\n".join(line[2:] for line in task.split("\n")) for task in tasks)
    out.append("})")
    out.append("")
with open("Guides/Dungeons.lua", "w", encoding="utf-8", newline="\n") as handle:
    handle.write("\n".join(out))
print("Wrote Guides/Dungeons.lua: %d dungeon guides, %d tasks" % (len(steps), sum(len(s[5]) for s in steps)), file=sys.stderr)
