"""Generate AzerothQuest task tables for quests from the AzerothCore server data.

Prints Lua task tables (using the guide module's `waypoint(continent, zone, text, x, y)` helper)
ordered by quest chain and level. Review the output before adding it to a guide.

Usage:
    python -I tools/guides/generate_zone_tasks.py <azerothcore root> <dbc dir> --zone "Zone"
        [--races Human,Dwarf] [--home "Zone,Other Zone"] [--entrance "Zone,x,y,Label"] [--keep-away]
        <quest id> [...]

--zone   preferred zone map when spawns lie inside overlapping maps
--races  the guide step's races; quests limited to fewer of them get a task `races` list
--home   zones the step covers; a quest whose pickup or turn-in is elsewhere and that has no
         objectives here becomes optional, as do server breadcrumbs
--entrance  a dungeon entrance: objectives with no spawn on a continent map (inside the instance)
            point here, since 3.3.5 cannot show waypoints inside an instance
--keep-away  do not make a quest optional just because its giver is outside --home
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

RACES = [("Human", 1), ("Orc", 2), ("Dwarf", 4), ("NightElf", 8), ("Scourge", 16), ("Tauren", 32),
         ("Gnome", 64), ("Troll", 128), ("BloodElf", 512), ("Draenei", 1024)]
KALIMDOR = {"Ashenvale", "Azshara", "Azuremyst Isle", "Bloodmyst Isle", "Darkshore", "Darnassus", "Desolace",
            "Durotar", "Dustwallow Marsh", "Felwood", "Feralas", "Moonglade", "Mulgore", "Orgrimmar", "Silithus",
            "Stonetalon Mountains", "Tanaris", "Teldrassil", "The Barrens", "The Exodar", "Thousand Needles",
            "Thunder Bluff", "Un'Goro Crater", "Winterspring"}

args = sys.argv[3:]
options = {"--zone": None, "--races": "", "--home": "", "--entrance": "", "--keep-away": False}
while args and args[0] in options:
    if args[0] == "--keep-away":
        options["--keep-away"], args = True, args[1:]
        continue
    options[args[0]], args = args[1], args[2:]
entrance = None
if options["--entrance"]:
    entrance_zone, entrance_x, entrance_y, entrance_label = options["--entrance"].split(",", 3)
    entrance = (entrance_label, entrance_zone, float(entrance_x), float(entrance_y))
zone = options["--zone"]
step_races = [name for name in options["--races"].split(",") if name]
home = {name for name in options["--home"].split(",") if name} or {zone}
quest_ids = [int(value) for value in args]

server = ServerData(sys.argv[1], sys.argv[2])
details = server.quest_details(set(quest_ids))
links = {int(r["ID"]): r for r in server.rows("quest_template_addon")}
givers = server.quest_givers(set(quest_ids))
poi = {int(r["ID"]): (int(r["POIContinent"]), float(r["POIx"]), float(r["POIy"]))
       for r in server.rows("quest_template") if int(r["ID"]) in details}

start_items = {}
for row in server.rows("item_template"):
    quest = int(row.get("startquest", 0) or 0)
    if quest in details:
        start_items[quest] = int(row["entry"])
items = {item for info in details.values() for item, _ in info["items"]} | set(start_items.values())
item_sources = server.item_sources(items)
start_item_chances = server.creature_drop_chances(set(start_items.values()))
# A quest starter that drops this rarely (Pendant of Myzrael, 5% from hundreds of creatures) is a
# random drop: the addon gives it no arrow and does not wait for it until the item is in the bags.
RANDOM_DROP_CHANCE = 15
wanted = {source for role in givers.values() for sources in role.values() for source in sources}
wanted |= {(kind, entry) for info in details.values() for kind, entry, _ in info["targets"]}
wanted |= {source for sources in item_sources.values() for source in sources}
spawns = server.spawns(wanted)
questie_zones = server.questie_zones()
names = server.names(wanted | {("item", item) for item in items})
exploration = server.exploration_points(set(quest_ids))
# Equippable items the giver hands over to use on the objectives: they get a Use button and the
# gear advisor keeps them on while the quest is active.
quest_tools = server.quest_tools(set(quest_ids))


NORTHREND = {"Borean Tundra", "Crystalsong Forest", "Dalaran", "Dragonblight", "Grizzly Hills", "Howling Fjord",
             "Hrothgar's Landing", "Icecrown", "Sholazar Basin", "The Storm Peaks", "Wintergrasp", "Zul'Drak"}
OUTLAND = {"Blade's Edge Mountains", "Hellfire Peninsula", "Nagrand", "Netherstorm", "Shadowmoon Valley",
           "Shattrath City", "Terokkar Forest", "Zangarmarsh"}


def continent(zone_name):
    """The 3.3.5 GetMapContinents index: 1 Kalimdor, 2 Eastern Kingdoms, 3 Outland, 4 Northrend."""
    if zone_name in NORTHREND:
        return 4
    if zone_name in OUTLAND:
        return 3
    return 1 if zone_name in KALIMDOR else 2


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def waypoint(label, zone_name, x, y):
    return "waypoint(%d, %s, %s, %s, %s)" % (continent(zone_name), lua_string(zone_name), lua_string(label),
                                             round(x, 2), round(y, 2))


def place(sources, label=None, near=None):
    # An item dropped in several zones (boar meat) is collected in the guide zone when it drops there.
    local = [source for source in sources if questie_zones.get(source) == zone]
    if near and local:
        sources = local
    points = [point for source in sources for point in spawns.get(source, [])]
    # Questie's zone for the NPC/object settles overlapping zone maps; otherwise prefer the guide zone.
    known = [questie_zones[source] for source in sources if source in questie_zones]
    center = server.center(points, known[0] if known else zone, zone, known[0] if known else None, near)
    name = label or names.get(sources[0], "?")
    if not center:
        # Only inside an instance (Udalo in the Arcatraz): 3.3.5 shows no waypoint there, so the entrance.
        inside = [server.instance_entrances()[m][0] for m, _, _ in points if m in server.instance_entrances()]
        located = inside and server.zone_of(inside[0][1], inside[0][2], inside[0][3], zone)
        if not located:
            return None
        return "%s (inside %s)" % (name, inside[0][0]), located[0], located[1][0], located[1][1]
    # NPCs aboard a transport (the Icecrown gunships) stand where it flies; say which one it is.
    ships = {server.transports()[m][3] for m, _, _ in points if m in server.transports()}
    if ships and not label:
        name = "%s (%s)" % (name, sorted(ships)[0])
    return name, center[0], center[1], center[2]


def prerequisites(quest):
    return server.quest_prerequisites(links, quest)


# quest_template_addon.AllowableClasses bits, as UnitClass tokens (Well Watcher Solanian has one quest per class).
CLASSES = [("WARRIOR", 1), ("PALADIN", 2), ("HUNTER", 4), ("ROGUE", 8), ("PRIEST", 16), ("DEATHKNIGHT", 32),
           ("SHAMAN", 64), ("MAGE", 128), ("WARLOCK", 256), ("DRUID", 1024)]
allowed_classes = {int(row["ID"]): int(row.get("AllowableClasses") or 0) for row in server.rows("quest_template_addon")
                   if int(row["ID"]) in set(quest_ids)}


def class_list(mask):
    return [name for name, bit in CLASSES if mask & bit] if mask else None


def race_list(mask):
    if not mask:
        return None
    allowed = [name for name, bit in RACES if mask & bit]
    narrowed = [name for name in step_races if name in allowed]
    return narrowed if step_races and len(narrowed) < len(step_races) else None


tasks = {}
for quest in quest_ids:
    info = details.get(quest)
    if not info:
        print("-- %d: not in quest_template" % quest)
        continue
    fields = [("questId", str(quest)), ("text", lua_string("%s (%d)" % (info["title"], quest))),
              ("minLevel", str(max(info["minLevel"], 1)))]
    required, alternatives, active = prerequisites(quest)
    if required:
        fields.append(("prerequisiteQuestIds", "{%s}" % ", ".join(map(str, required))))
    if alternatives:
        fields.append(("prerequisiteQuestAnyIds", "{%s}" % ", ".join(map(str, alternatives))))
    if active:
        fields.append(("activeParentQuestIds", "{%s}" % ", ".join(map(str, active))))
    races = race_list(info["races"])
    if races:
        fields.append(("races", "{%s}" % ", ".join(lua_string(name) for name in races)))
    classes = class_list(allowed_classes.get(quest, 0))
    if classes:
        fields.append(("classes", "{%s}" % ", ".join(lua_string(name) for name in classes)))

    pickup = place(givers["pickup"].get(quest, [])) if givers["pickup"].get(quest) else None
    if pickup:
        fields.append(("pickupWaypoint", waypoint(pickup[0], pickup[1], pickup[2], pickup[3])))
    elif quest in start_items:
        item = start_items[quest]
        item_name = names.get(("item", item), "item %d" % item)
        fields += [("startItem", lua_string(item_name)), ("startItemId", str(item))]
        source = place(sorted(item_sources.get(item, ())), item_name)
        droppers = sorted({names.get(s, "?") for s in item_sources.get(item, ())})
        random_drop = 0 < start_item_chances.get(item, 100) < RANDOM_DROP_CHANCE
        if random_drop:
            hint = "Random drop from %s%s: use it if you loot it." % (
                ", ".join(droppers[:3]), " and other creatures" if len(droppers) > 3 else "")
        elif droppers:
            hint = "Loot %s from %s, then use it." % (item_name, ", ".join(droppers[:3]))
        else:
            hint = "Use %s to start this quest." % item_name
        fields.append(("pickupHint", lua_string(hint)))
        if random_drop:
            fields.append(("randomDrop", "true"))
        if source:
            fields.append(("pickupWaypoint", waypoint(source[0], source[1], source[2], source[3])))

    # Objectives go to the group of spawns nearest the quest giver (when it is in the guide zone).
    near = (pickup[2], pickup[3]) if pickup and pickup[1] == zone else None
    objectives = []
    for kind, entry, _ in info["targets"]:
        spot = place([(kind, entry)], near=near)
        if spot:
            objectives.append((names.get((kind, entry), "?"), spot))
    for item, _ in info["items"]:
        # Items the quest hands out (StartItem) or that start it are delivered, not collected.
        if item == info["startItem"] or (quest in start_items and item == start_items[quest]):
            continue
        sources = sorted(item_sources.get(item, ()))
        spot = place(sources, names.get(("item", item)), near) if sources else None
        if spot:
            objectives.append((names.get(("item", item), "?"), spot))
    turnin = place(givers["turnin"].get(quest, [])) if givers["turnin"].get(quest) else None
    if quest in exploration:
        center = server.center(exploration[quest], zone)
        if center:
            objectives.append((info["title"], (info["title"],) + center))

    # Objectives inside an instance have no continent spawn; send the player to the entrance.
    if not objectives and entrance and (info["targets"] or [item for item, _ in info["items"]
                                                            if item != info["startItem"]]):
        objectives.append((entrance[0], entrance))
    if len(objectives) == 1:
        text, spot = objectives[0]
        fields.append(("objectiveWaypoint", waypoint(spot[0], spot[1], spot[2], spot[3])))
    elif objectives:
        entries = ["\t\t{objectiveText = %s, waypoint = %s}," % (lua_string(text), waypoint(text, s[1], s[2], s[3]))
                   for text, s in objectives]
        fields.append(("objectiveWaypoints", "{\n" + "\n".join("\t" + e for e in entries) + "\n\t\t}"))
    elif pickup and turnin and pickup[0] != turnin[0]:
        fields.append(("navigateToTurnin", "true"))
    elif quest in poi and poi[quest][1]:
        map_id, poi_x, poi_y = poi[quest]
        located = server.zone_of(map_id, poi_x, poi_y, zone)
        if located:
            fields.append(("objectiveWaypoint", waypoint(info["title"], located[0], located[1][0], located[1][1])))
    if turnin:
        fields.append(("turninWaypoint", waypoint(turnin[0], turnin[1], turnin[2], turnin[3])))

    if quest in quest_tools:
        fields.append(("useItemId", str(quest_tools[quest][0])))
        fields.append(("useItemName", lua_string(quest_tools[quest][1])))
    breadcrumb = int(links.get(quest, {}).get("BreadcrumbForQuestId", 0) or 0)
    # A positive exclusive group means only one quest of the group can be done.
    exclusive = int(links.get(quest, {}).get("ExclusiveGroup", 0) or 0) > 0
    away = [spot[1] for spot in (pickup, turnin) if spot and spot[1] not in home]
    if breadcrumb and pickup and pickup[1] in home and not exclusive:
        # Taken for its XP; the step only needs it picked up, the turn-in waits for the next area.
        fields.append(("breadcrumb", "true"))
    elif breadcrumb or exclusive or (away and not objectives and not options["--keep-away"]):
        fields.append(("optional", "true"))
    # Once the follow-up is taken or done, this quest no longer matters (the server may skip it).
    following = []
    for key in ("NextQuestID", "BreadcrumbForQuestId"):
        value = int(links.get(quest, {}).get(key, 0) or 0)
        if value > 0 and value != quest and value not in following:
            following.append(value)
    if following:
        fields.append(("supersededByQuestIds", "{%s}" % ", ".join(map(str, following))))
    tasks[quest] = {"level": info["level"], "required": required + alternatives + active, "fields": fields}

# Order: chain predecessors first, then by quest level.
ordered, placed = [], set()


def visit(quest, trail=()):
    if quest in placed or quest in trail:
        return
    for previous in tasks[quest]["required"]:
        if previous in tasks:
            visit(previous, trail + (quest,))
    placed.add(quest)
    ordered.append(quest)


for quest in sorted(tasks, key=lambda q: (tasks[q]["level"], q)):
    visit(quest)
for quest in ordered:
    print("\t{")
    for key, value in tasks[quest]["fields"]:
        print("\t\t%s = %s," % (key, value))
    print("\t},")
