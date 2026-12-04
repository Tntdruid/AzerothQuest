"""Read quest givers and spawn positions from an AzerothCore source tree and 3.3.5 DBC files.

Map coordinates are computed with the client's WorldMapArea.dbc and AreaTable.dbc, so they
match what the 3.3.5 client and its GetMapZones names show.

The user's server runs modules (mod-individual-progression restores vanilla quest levels, objectives
and spawns) whose SQL is not in data/sql. A mysqldump of the live acore_world database, at
LIVE_DUMP (or the AQ_LIVE_DB environment variable), replaces the source tree's tables when present:
see sql/README.md for the export command. Each table found in the dump is read from it alone.
"""
import math
import os
import re
import subprocess
import struct


LIVE_DUMP = "D:/azerothcore-live-dump/acore_world.sql"


class ServerData:
    def __init__(self, core_root, dbc_dir):
        self.sql = os.path.join(core_root, "data", "sql")
        self.dbc = dbc_dir
        self.live_tables = self._split_live_dump(os.environ.get("AQ_LIVE_DB") or LIVE_DUMP)
        self._load_zone_maps()

    @staticmethod
    def _split_live_dump(dump):
        """{table: path} of the tables in an SQL export (mysqldump or HeidiSQL), split once into a folder
        beside it. A new table starts at its CREATE TABLE or first INSERT INTO."""
        if not os.path.isfile(dump):
            return {}
        folder = os.path.join(os.path.dirname(dump), "tables")
        stamp = os.path.join(folder, ".source")
        mtime = str(os.path.getmtime(dump))
        if not (os.path.isfile(stamp) and open(stamp).read() == mtime):
            os.makedirs(folder, exist_ok=True)
            for name in os.listdir(folder):
                if name.endswith(".sql"):
                    os.remove(os.path.join(folder, name))
            out, current = None, None
            with open(dump, encoding="utf-8", errors="replace") as source:
                for line in source:
                    m = re.match(r"\s*(?:CREATE TABLE(?: IF NOT EXISTS)?|INSERT INTO|REPLACE INTO) `(\w+)`", line)
                    if m and m.group(1) != current:
                        if out:
                            out.close()
                        current = m.group(1)
                        out = open(os.path.join(folder, current + ".sql"), "a", encoding="utf-8")
                    if out:
                        out.write(line)
            if out:
                out.close()
            with open(stamp, "w") as handle:
                handle.write(mtime)
        return {name[:-4]: os.path.join(folder, name) for name in os.listdir(folder) if name.endswith(".sql")}

    # --- DBC -------------------------------------------------------------------------------
    def _read_dbc(self, name):
        with open(os.path.join(self.dbc, name), "rb") as f:
            data = f.read()
        _, records, _, size, _ = struct.unpack_from("<4s4I", data, 0)
        strings = data[20 + records * size:]

        def string(offset):
            return strings[offset:strings.index(b"\0", offset)].decode("utf-8")

        return [data[20 + i * size:20 + (i + 1) * size] for i in range(records)], string

    def _load_zone_maps(self):
        area_rows, area_string = self._read_dbc("AreaTable.dbc")
        area_names = {}
        for row in area_rows:
            area_id, = struct.unpack_from("<I", row, 0)
            name_offset, = struct.unpack_from("<I", row, 11 * 4)
            area_names[area_id] = area_string(name_offset)
        map_rows, _ = self._read_dbc("WorldMapArea.dbc")
        self.zone_maps = {}
        for row in map_rows:
            _, map_id, area_id = struct.unpack_from("<3I", row, 0)
            left, right, top, bottom = struct.unpack_from("<4f", row, 4 * 4)
            if area_id in area_names and left != right and top != bottom:
                self.zone_maps.setdefault(area_names[area_id], []).append((map_id, left, right, top, bottom))

    def to_map(self, zone, map_id, x, y):
        for zone_map, left, right, top, bottom in self.zone_maps.get(zone, []):
            if zone_map == map_id:
                return (left - y) / (left - right) * 100, (top - x) / (top - bottom) * 100
        if map_id not in self.CONTINENTS:  # aboard a transport: where it flies on the zone map
            ship = self.transports().get(map_id)
            if ship and ship[0] == zone:
                return ship[1], ship[2]
        return None

    def _zone_area(self, zone, map_id):
        return next((abs(e[1] - e[2]) * abs(e[3] - e[4]) for e in self.zone_maps.get(zone, []) if e[0] == map_id), 0)

    CONTINENTS = (0, 1, 530, 571)
    CITIES = ("Stormwind City", "Ironforge", "Darnassus", "The Exodar", "Orgrimmar", "Thunder Bluff",
              "Undercity", "Silvermoon City", "Dalaran", "Shattrath City")

    def transports(self):
        """{transport map id: (zone, x, y, name)}: where a transport's own map (the Icecrown gunships, 622 and
        623) lies on the continent. NPCs aboard spawn on that map, which has no zone map of its own; the
        position is the centre of the transport's TaxiPathNode route (it flies a loop around it)."""
        if hasattr(self, "_transports"):
            return self._transports
        self._transports = {}
        gameobjects = {int(r["entry"]): r for r in self.rows("gameobject_template") if int(r["type"]) == 15}
        rows, _ = self._read_dbc("TaxiPathNode.dbc")
        paths = {}
        for row in rows:
            _, path, _, continent = struct.unpack_from("<4I", row, 0)
            x, y = struct.unpack_from("<2f", row, 16)
            paths.setdefault(path, []).append((continent, x, y))
        for row in self.rows("transports"):
            template = gameobjects.get(int(row["entry"]))
            if not template or not int(template.get("Data6", 0) or 0):
                continue
            nodes = paths.get(int(template["Data0"]), [])
            if not nodes:
                continue
            continent = max({n[0] for n in nodes}, key=lambda c: sum(1 for n in nodes if n[0] == c))
            points = [(x, y) for c, x, y in nodes if c == continent]
            cx, cy = sum(p[0] for p in points) / len(points), sum(p[1] for p in points) / len(points)
            located = self.zone_of(continent, cx, cy)
            if located:
                name = template["name"].strip("'").replace("\\'", "'")
                ship = re.search(r'\("(.+?)"\)', name)
                self._transports[int(template["Data6"])] = (located[0], located[1][0], located[1][1],
                                                            ship.group(1) if ship else name)
        return self._transports

    def zone_of(self, map_id, x, y, preferred=None):
        """Zone map containing the point: a city map first, otherwise the map where it lies most centrally.

        Neighbouring zone maps overlap only near their edges, so the real zone is the one that has the
        point furthest from its border. `preferred` wins when the point is near both borders. A point on a
        transport's map (an Icecrown gunship) is placed where the transport flies."""
        if map_id not in self.CONTINENTS:
            ship = self.transports().get(map_id)
            if ship:
                return ship[0], (ship[1], ship[2])
        containing = []
        for zone in self.zone_maps:
            point = self.to_map(zone, map_id, x, y)
            if point and 0 <= point[0] <= 100 and 0 <= point[1] <= 100:
                edge = max(abs(point[0] - 50), abs(point[1] - 50))
                containing.append((edge - (15 if zone == preferred else 0), zone, point))
        if not containing:
            return None
        for _, zone, point in containing:
            if zone in self.CITIES:
                return zone, point
        containing.sort()
        return containing[0][1], containing[0][2]

    def questie_zones(self, questie_root=None):
        """{(kind, entry): zone name} from Questie's NPC/object zone IDs, used to pick the right map
        where neighbouring zone maps overlap. Empty when Questie is not available."""
        if hasattr(self, "_questie_zones"):
            return self._questie_zones
        root = questie_root or os.environ.get(
            "QUESTIE_ROOT", r"C:\Games\World of Warcraft Min Server\Interface\AddOns\QuestieAzeroth")
        self._questie_zones = {}
        if not os.path.isdir(root):
            return self._questie_zones
        script = r'''
local root = ...
local db = {}
QuestieLoader = {ImportModule = function() return db end}
assert(loadfile(root .. "/Database/Wotlk/wotlkNpcDB.lua"))()
assert(loadfile(root .. "/Database/Wotlk/wotlkObjectDB.lua"))()
for id, npc in pairs(assert(load(db.npcData))()) do
	if npc[9] and npc[9] > 0 then print("creature\t" .. id .. "\t" .. npc[9]) end
end
for id, object in pairs(assert(load(db.objectData))()) do
	if object[5] and object[5] > 0 then print("gameobject\t" .. id .. "\t" .. object[5]) end
end'''
        output = subprocess.run(["lua", "-e", script.replace("local root = ...", "local root = %r" % root)],
                                capture_output=True, text=True).stdout
        area_rows, area_string = self._read_dbc("AreaTable.dbc")
        area_names = {}
        for row in area_rows:
            area_id, = struct.unpack_from("<I", row, 0)
            area_names[area_id] = area_string(struct.unpack_from("<I", row, 11 * 4)[0])
        for line in output.splitlines():
            kind, entry, area = line.split("\t")
            name = area_names.get(int(area))
            if name in self.zone_maps:
                self._questie_zones[(kind, int(entry))] = name
        return self._questie_zones

    def exploration_points(self, quest_ids):
        """{quest: [(map, x, y)]} of the area triggers that complete exploration objectives."""
        triggers = {}
        for row in self.rows("areatrigger_involvedrelation"):
            if int(row["quest"]) in quest_ids:
                triggers.setdefault(int(row["id"]), []).append(int(row["quest"]))
        result = {}
        rows, _ = self._read_dbc("AreaTrigger.dbc")
        for row in rows:
            trigger, map_id = struct.unpack_from("<2I", row, 0)
            x, y = struct.unpack_from("<2f", row, 8)
            for quest in triggers.get(trigger, ()):
                result.setdefault(quest, []).append((map_id, x, y))
        return result

    def instance_entrances(self):
        """{instance map id: [(name, continent map, x, y)]}: each AreaTrigger from a continent into an instance
        (areatrigger_teleport); Scarlet Monastery's wings are several. 3.3.5 shows no waypoint inside an
        instance, so an NPC standing only there (Udalo in the Arcatraz) is reached through its entrance. The
        name is the instance's own (Map.dbc), as the trigger names vary. Positions stay on the continent: at a
        zone border (Uldaman by Loch Modan) read them on the zone wanted, with located_in or zone_of."""
        if hasattr(self, "_entrances"):
            return self._entrances
        map_rows, map_string = self._read_dbc("Map.dbc")
        map_names = {}
        for row in map_rows:
            map_id, name_offset = struct.unpack_from("<I", row, 0)[0], struct.unpack_from("<I", row, 5 * 4)[0]
            map_names[map_id] = map_string(name_offset)
        targets = {int(row["ID"]): int(row["target_map"]) for row in self.rows("areatrigger_teleport")
                   if int(row["target_map"]) not in self.CONTINENTS}
        self._entrances = {}
        rows, _ = self._read_dbc("AreaTrigger.dbc")
        for row in rows:
            trigger, map_id = struct.unpack_from("<2I", row, 0)
            x, y = struct.unpack_from("<2f", row, 8)
            if trigger in targets and map_id in self.CONTINENTS:
                instance = targets[trigger]
                self._entrances.setdefault(instance, []).append((map_names.get(instance, "the instance"), map_id, x, y))
        return self._entrances

    @staticmethod
    def quest_prerequisites(links, quest):
        """(required, any, active parent) following Player::SatisfyQuestPreviousQuest; `links` is
        {quest: quest_template_addon row}.

        The positive previous quests are PrevQuestID plus every quest whose NextQuestID points here.
        Any one of them unlocks the quest; only a negative ExclusiveGroup needs its whole group.
        """
        active = []
        previous = int(links.get(quest, {}).get("PrevQuestID", 0) or 0)
        positives = [previous] if previous > 0 else []
        if previous < 0:
            active.append(-previous)
        for other, row in sorted(links.items()):
            if int(row["NextQuestID"] or 0) == quest and other not in positives:
                positives.append(other)
        groups = {int(links.get(other, {}).get("ExclusiveGroup", 0) or 0) for other in positives}
        if len(positives) <= 1 or (len(groups) == 1 and next(iter(groups)) < 0):
            # A previous quest in a negative group counts only with its whole group rewarded: Liquid Stone follows
            # Gyro... What?, whose group -734 also holds Study of the Elements: Rock, so it needs both.
            group = next(iter(groups), 0)
            if group < 0:
                positives = sorted(set(positives) | {other for other, row in links.items()
                                                     if int(row.get("ExclusiveGroup", 0) or 0) == group})
            return positives, [], active
        return [], sorted(positives), active

    def quest_conditions(self):
        """{quest: [set of quests]}: the conditions table's extra gates on taking a quest (source type 19,
        quest rewarded). Each set is one ElseGroup, all of whose quests are needed; any one group will do.
        Seeds of Chaos needs one of three Icecrown quests rewarded this way, not via PrevQuestID. Type 28 (the
        quest complete but still in the log, as Guarded Thunderbrew Barrel needs 310) is left out: handing that
        quest in closes the gate, so it is no prerequisite."""
        if hasattr(self, "_quest_conditions"):
            return self._quest_conditions
        groups = {}
        for row in self.rows("conditions"):
            if int(row["SourceTypeOrReferenceId"]) == 19 and int(row["ConditionTypeOrReference"]) == 8 \
                    and not int(row["NegativeCondition"]):
                key = (int(row["SourceEntry"]), int(row["ElseGroup"]))
                groups.setdefault(key, set()).add(int(row["ConditionValue1"]))
        self._quest_conditions = {}
        for (quest, _), needed in sorted(groups.items()):
            self._quest_conditions.setdefault(quest, []).append(needed)
        return self._quest_conditions

    # --- SQL -------------------------------------------------------------------------------
    def _base(self, table):
        if table in self.live_tables:
            return self.live_tables[table]
        return os.path.join(self.sql, "base", "db_world", table + ".sql")

    def rows(self, table):
        path = self._base(table)
        text = open(path, encoding="utf-8", errors="replace").read()
        names = [m.group(1) for m in re.finditer(r"^\s*`(\w+)`", text, re.M)]
        if not names:  # an export without CREATE TABLE names the columns in its INSERT
            listed = re.search(r"INSERT INTO `\w+` \(([^)]*)\)", text)
            names = re.findall(r"`(\w+)`", listed.group(1)) if listed else []
        # HeidiSQL writes ", " between values; the base files and mysqldump write ",".
        pattern = re.compile(r"\((-?[\d.]+(?:, ?(?:-?[\d.e+\-]+|'(?:[^'\\]|\\.)*'|NULL))*)\)")
        for line in open(path, encoding="utf-8", errors="replace"):
            # Base files and HeidiSQL put one row per line; mysqldump many after "INSERT INTO ... VALUES".
            line = line.lstrip()
            if line.startswith("(") or line.startswith("INSERT INTO") or line.startswith("REPLACE INTO"):
                for m in pattern.finditer(line):
                    values = [value.strip() for value in re.findall(r"\s*'(?:[^'\\]|\\.)*'|[^,]+", m.group(1))]
                    yield dict(zip(names, values))

    def _update_pairs(self, table):
        """(id, quest) pairs inserted into `table` by the SQL update files (none for a live table)."""
        if table in self.live_tables:
            return
        pair = re.compile(r"\((\d+),\s*(\d+)\)")
        for root, _, files in os.walk(self.sql):
            if os.sep + "base" + os.sep in root + os.sep:
                continue
            for file in files:
                if file.endswith(".sql"):
                    text = open(os.path.join(root, file), encoding="utf-8", errors="replace").read()
                    for statement in re.findall(r"INSERT INTO `%s`[^;]*;" % table, text, re.S):
                        for m in pair.finditer(statement):
                            yield int(m.group(1)), int(m.group(2))

    def quest_givers(self, quest_ids):
        """{"pickup"|"turnin": {quest: [(kind, entry)]}} from base and update SQL."""
        givers = {"pickup": {}, "turnin": {}}
        for table, role, kind in (("creature_queststarter", "pickup", "creature"),
                                  ("creature_questender", "turnin", "creature"),
                                  ("gameobject_queststarter", "pickup", "gameobject"),
                                  ("gameobject_questender", "turnin", "gameobject")):
            pairs = [(int(r["id"]), int(r["quest"])) for r in self.rows(table)] + list(self._update_pairs(table))
            for entry, quest in pairs:
                if quest in quest_ids and (kind, entry) not in givers[role].setdefault(quest, []):
                    givers[role][quest].append((kind, entry))
        return givers

    def spawns(self, wanted):
        """{(kind, entry): [(map, x, y)]} for the requested creatures and gameobjects."""
        result = {}
        for row in self.rows("creature"):
            for key in ("id1", "id2", "id3", "id"):  # the live server still has a single `id`
                entry = int(row.get(key, 0) or 0)
                if ("creature", entry) in wanted:
                    result.setdefault(("creature", entry), []).append(
                        (int(row["map"]), float(row["position_x"]), float(row["position_y"])))
        for row in self.rows("gameobject"):
            entry = int(row["id"])
            if ("gameobject", entry) in wanted:
                result.setdefault(("gameobject", entry), []).append(
                    (int(row["map"]), float(row["position_x"]), float(row["position_y"])))
        return result

    def names(self, wanted):
        result = {}
        for table, kind in (("creature_template", "creature"), ("gameobject_template", "gameobject"),
                            ("item_template", "item")):
            for row in self.rows(table):
                entry = int(row["entry"])
                if (kind, entry) in wanted:
                    result[(kind, entry)] = row["name"].strip("'").replace("\\'", "'").replace('\\"', '"')
        return result

    def quest_details(self, quest_ids):
        """Title, levels, races and objectives (kill/use targets and required items) per quest."""
        details = {}
        for row in self.rows("quest_template"):
            quest = int(row["ID"])
            if quest not in quest_ids:
                continue
            targets = []
            for index in range(1, 5):
                entry, count = int(row["RequiredNpcOrGo%d" % index]), int(row["RequiredNpcOrGoCount%d" % index])
                if entry:
                    targets.append(("creature" if entry > 0 else "gameobject", abs(entry), count))
            items = []
            for index in range(1, 7):
                entry, count = int(row["RequiredItemId%d" % index]), int(row["RequiredItemCount%d" % index])
                if entry:
                    items.append((entry, count))
            details[quest] = {
                "title": row["LogTitle"].strip("'").replace("\\'", "'").replace('\\"', '"'),
                "level": int(row["QuestLevel"]), "minLevel": int(row["MinLevel"]),
                "races": int(row["AllowableRaces"]), "targets": targets, "items": items,
                "startItem": int(row["StartItem"]),
            }
        return details

    # Inventory types that cannot be a quest tool: none, shirt-like slots aside, bags, ammo and quivers.
    NOT_TOOL_INVENTORY_TYPES = {0, 18, 24, 27}

    def quest_tools(self, quest_ids):
        """{quest: (item, name)} for quests whose giver hands over an equippable item with a Use effect
        that is used on the quest's other objectives (kill/use targets, other items or an exploration
        point), such as Morbent's Bane for Morbent Fel. A pure delivery of that item is not a tool."""
        details = self.quest_details(quest_ids)
        exploration = self.exploration_points(quest_ids)
        starts = {info["startItem"] for info in details.values() if info["startItem"]}
        tools = {}
        for row in self.rows("item_template"):
            item = int(row["entry"])
            if item not in starts or int(row["InventoryType"]) in self.NOT_TOOL_INVENTORY_TYPES:
                continue
            if any(int(row["spellid_%d" % i] or 0) and row["spelltrigger_%d" % i] == "0" for i in range(1, 6)):
                tools[item] = row["name"].strip("'").replace("\\'", "'")
        result = {}
        for quest, info in details.items():
            item = info["startItem"]
            others = info["targets"] or [i for i, _ in info["items"] if i != item] or quest in exploration
            if item in tools and others:
                result[quest] = (item, tools[item])
        return result

    def item_sources(self, item_ids):
        """{item: set((kind, entry))} of creatures and gameobjects whose loot contains the item."""
        loot_items = {}
        for table, kind in (("creature_loot_template", "creature"), ("gameobject_loot_template", "gameobject")):
            for row in self.rows(table):
                item = int(row["Item"])
                if item in item_ids and int(row.get("Reference", 0) or 0) == 0:
                    loot_items.setdefault((kind, int(row["Entry"])), set()).add(item)
        sources = {}
        for row in self.rows("creature_template"):
            for item in loot_items.get(("creature", int(row["lootid"] or 0)), ()):
                sources.setdefault(item, set()).add(("creature", int(row["entry"])))
        for row in self.rows("gameobject_template"):
            if int(row["type"]) == 3:  # chest: Data1 is the loot id
                for item in loot_items.get(("gameobject", int(row["Data1"])), ()):
                    sources.setdefault(item, set()).add(("gameobject", int(row["entry"])))
        return sources

    def made_item_sources(self, item_ids):
        """{item: set((kind, entry))} for items nothing drops but another item makes: where to get that one, and the
        creatures its spell must target. Good Luck Charm (Two Halves Become One) is made by using the Good Luck
        Other-Half-Charm, which Jabbering Ghouls drop; a Filled Cursed Ooze Jar by an empty jar on a Cursed Ooze.
        Spell.dbc effect 24 (create item) with its item; conditions type 31 for the spell's target."""
        makers = self.item_makers(item_ids)
        ingredient_sources = self.item_sources({i for made in makers.values() for i in made[0]})
        result = {}
        for item, (ingredients, spell_targets) in makers.items():
            found = set(spell_targets)
            for ingredient in ingredients:
                found |= ingredient_sources.get(ingredient, set())
            if found:
                result[item] = found
        return result

    def item_makers(self, item_ids):
        """{item: (items whose use makes it, (kind, entry) its spell must target)} for `item_ids`."""
        rows, _ = self._read_dbc("Spell.dbc")
        creating = {}
        for row in rows:
            fields = struct.unpack_from("<%dI" % (len(row) // 4), row)
            made = {fields[107 + i] for i in range(3) if fields[71 + i] == 24 and fields[107 + i] in item_ids}
            if made:
                creating[fields[0]] = made
        targets = {}
        for row in self.rows("conditions"):
            if int(row["SourceTypeOrReferenceId"]) in (13, 17) and int(row["ConditionTypeOrReference"]) == 31                     and int(row["ConditionValue1"]) in (3, 5) and int(row["ConditionValue2"]):
                kind = "creature" if int(row["ConditionValue1"]) == 3 else "gameobject"
                targets.setdefault(int(row["SourceEntry"]), set()).add((kind, int(row["ConditionValue2"])))
        makers = {}  # item made: (ingredient items, targets)
        for row in self.rows("item_template"):
            for i in range(1, 6):
                spell = int(row["spellid_%d" % i] or 0)
                for item in creating.get(spell, ()):
                    entry = makers.setdefault(item, (set(), set()))
                    entry[0].add(int(row["entry"]))
                    entry[1].update(targets.get(spell, ()))
        return makers

    def friendly_to(self, creature_entry):
        """The factions ('Alliance', 'Horde') a creature is friendly to, from its faction's FactionTemplate.dbc row
        against the players' templates (1 human, 2 orc): such a creature cannot be killed for a quest. The Laughing
        Sisters of Ashenvale are Darnassus' (friendly to the Alliance)."""
        if not hasattr(self, "_faction_templates"):
            rows, _ = self._read_dbc("FactionTemplate.dbc")
            self._faction_templates = {}
            for row in rows:
                fields = struct.unpack_from("<14I", row)
                self._faction_templates[fields[0]] = fields
            self._creature_factions = {int(r["entry"]): int(r["faction"]) for r in self.rows("creature_template")}
        creature = self._faction_templates.get(self._creature_factions.get(creature_entry, 0))
        friendly = set()
        for name, template_id in (("Alliance", 1), ("Horde", 2)):
            player = self._faction_templates.get(template_id)
            if not creature or not player:
                continue
            # id, faction, flags, ourMask, friendlyMask, hostileMask, enemies[4], friends[4]
            hostile = (player[1] and player[1] in creature[6:10]) or creature[5] & player[3]
            if not hostile and ((player[1] and player[1] in creature[10:14]) or creature[4] & player[3]):
                friendly.add(name)
        return friendly

    def learned_spells(self, spell_ids):
        """{spell: (spells it teaches)} for `spell_ids` with Spell.dbc effect 36 (learn spell): Taming the Beast's
        reward 1579 teaches Tame Beast, Call Pet and Dismiss Pet."""
        rows, _ = self._read_dbc("Spell.dbc")
        taught = {}
        for row in rows:
            fields = struct.unpack_from("<%dI" % (len(row) // 4), row)
            if fields[0] in spell_ids:
                spells = tuple(fields[116 + i] for i in range(3) if fields[71 + i] == 36 and fields[116 + i])
                if spells:
                    taught[fields[0]] = spells
        return taught

    def profession_made(self, item_ids):
        """{item: profession name} for `item_ids` a profession recipe makes (Spell.dbc effect 24, taught through
        SkillLineAbility.dbc on a SkillLine of category 11 primary or 9 secondary): Mithril Casing, Engineering."""
        rows, _ = self._read_dbc("Spell.dbc")
        creating = {}
        for row in rows:
            fields = struct.unpack_from("<%dI" % (len(row) // 4), row)
            for i in range(3):
                if fields[71 + i] == 24 and fields[107 + i] in item_ids:
                    creating.setdefault(fields[0], set()).add(fields[107 + i])
        line_rows, line_string = self._read_dbc("SkillLine.dbc")
        professions = {}
        for row in line_rows:
            fields = struct.unpack_from("<4I", row)
            if fields[1] in (9, 11):
                professions[fields[0]] = line_string(fields[3])
        made = {}
        ability_rows, _ = self._read_dbc("SkillLineAbility.dbc")
        for row in ability_rows:
            _, line, spell = struct.unpack_from("<3I", row)
            if line in professions:
                for item in creating.get(spell, ()):
                    made.setdefault(item, professions[line])
        return made

    def creature_drop_chances(self, item_ids):
        """{item: highest Chance (percent) in any creature loot table}: a quest starter that drops this
        rarely is a random drop, not something to farm."""
        chances = {}
        for row in self.rows("creature_loot_template"):
            item = int(row["Item"])
            if item in item_ids and int(row.get("Reference", 0) or 0) == 0:
                chances[item] = max(chances.get(item, 0.0), float(row["Chance"]))
        return chances

    def located_in(self, zone, map_id, x, y):
        """(zone, (x, y)) when the point lies on `zone`'s map, else None."""
        point = self.to_map(zone, map_id, x, y) if zone else None
        if point and 0 <= point[0] <= 100 and 0 <= point[1] <= 100:
            return zone, point
        return None

    def center(self, points, preferred=None, target=None, known=None, near=None):
        """(zone, x, y, count): the most central spawn among `points` (map, x, y).

        `known` is the zone the NPC or object really is in (Questie's zone ID): a spawn on that map is
        placed there even at its very edge, as Kargath is on the Badlands map (2.8, 45.9), where the
        centrality rule picked Searing Gorge. Other spawns are placed with `preferred` as the
        tie-breaking zone; the result uses the `known` zone when some spawns are there, then `target`,
        then `preferred`, then the zone holding most spawns. Within the zone it picks a dense group of
        spawns (`dense_cluster`), the one nearest `near` (x, y) when that is given."""
        by_zone = {}
        for map_id, x, y in points:
            located = self.located_in(known, map_id, x, y) or self.zone_of(map_id, x, y, preferred)
            if located:
                by_zone.setdefault(located[0], []).append(located[1])
        if not by_zone:
            return None
        zone = next((name for name in (known, target, preferred) if name in by_zone), None) \
            or max(by_zone, key=lambda name: len(by_zone[name]))
        spots = by_zone[zone]
        cluster = self.dense_cluster(spots, near)
        best = min(cluster, key=lambda p: sum((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 for q in cluster))
        return zone, best[0], best[1], len(spots)

    CLUSTER_RADIUS = 6.0

    def dense_cluster(self, spots, near=None):
        """The spawns of one dense group: the largest, or with `near` (x, y) the group nearest it among
        those at least half the size of the largest. The medoid of all spawns fell between groups:
        Elder Crag Boars at 45.4, 42.9 in Dun Morogh, where 4 of 75 stand."""
        groups, left = [], list(spots)
        while left:
            def around(p):
                return [q for q in left if math.hypot(p[0] - q[0], p[1] - q[1]) <= self.CLUSTER_RADIUS]
            members = max((around(p) for p in left), key=len)
            groups.append(members)
            left = [q for q in left if q not in members]
        largest = max(len(group) for group in groups)
        if near is None or largest < 4:
            return groups[0]

        def distance(group):
            cx, cy = sum(p[0] for p in group) / len(group), sum(p[1] for p in group) / len(group)
            return math.hypot(cx - near[0], cy - near[1])
        return min((group for group in groups if 2 * len(group) >= largest), key=distance)
