"""Objective spots from the server's spawns, for build_quest_levels.py (addon.QUEST_OBJECTIVE_SPOTS).

Four kinds of quests get their spots from here, at load (FinalizeGuides adds them to the guide's task):

- a rare that spawns at one of several places (a spawn pool with fewer active than places): Bhag'thera stands at
  one of three, and the guide knew one. Every place becomes a spot for that objective;
- a quest whose objectives stand in different places while the guide has one spot for all: The Night Watch's
  Skeletal Fiends are at Raven Hill and its Skeletal Horrors at Tranquil Gardens. Each objective gets its own
  spot, at its densest group of spawns, or the group nearest to where players found it (QuestSpotsData.lua);
- an objective players found, again and again, far from the guide's spot, where the server has it too: The Coast
  Isn't Clear's Murloc Oracles on Westfall's south coast;
- creatures spread over several groups in the zone, where the guide has one spot for them: every group, so the
  arrow takes the nearest (Demon Dogs' Frenzied Plaguehounds).

Spots are {objective text, continent, zone, x, y}; the objective text is matched against the quest log's.
"""
import math
import subprocess

CONTINENTS = {0: 2, 1: 1, 530: 3, 571: 4}
MAX_POOL_PLACES = 8
FOUND_LEAST, FOUND_OFF = 5, 8
APART = 6.0  # map units between two objectives' groups before they get spots of their own


def pooled_places(server, creatures):
    """{creature entry: [(map, x, y)]} for creatures whose every spawn is in a pool that keeps fewer of them
    active than it has places, with 2 to MAX_POOL_PLACES places."""
    limits = {int(row["entry"]): int(row["max_limit"]) for row in server.rows("pool_template")}
    pool_of = {int(row["guid"]): int(row["pool_entry"]) for row in server.rows("pool_creature")}
    places, pooled = {}, {}
    for row in server.rows("creature"):
        entry = int(row.get("id1") or row.get("id") or 0)
        if entry in creatures:
            point = (int(row["map"]), float(row["position_x"]), float(row["position_y"]))
            places.setdefault(entry, []).append(point)
            pooled.setdefault(entry, []).append(pool_of.get(int(row["guid"])))
    result = {}
    for entry, points in places.items():
        pools = set(pooled[entry])
        if None in pools or not 2 <= len(points) <= MAX_POOL_PLACES:
            continue
        if all(0 < limits.get(pool, 0) < sum(1 for p in pooled[entry] if p == pool) for pool in pools):
            result[entry] = points
    return result


def located(server, point, preferred):
    found = server.located_in(preferred, *point) or server.zone_of(*point)
    if not found:
        return None
    zone, (x, y) = found
    return CONTINENTS.get(point[0]), zone, round(x, 2), round(y, 2)


def learned_group(learned, quest, name, zone):
    """(x, y, count) of the densest group of spots players found an objective at in `zone`, as LearnedSpots.lua
    groups them (within 5 units across and down), or None."""
    points = [(x, y) for c, z, x, y in learned.get(quest, {}).get(name, []) if z == zone]
    if not points:
        return None
    best = max(points, key=lambda p: sum(1 for q in points if abs(p[0] - q[0]) <= 5 and abs(p[1] - q[1]) <= 5))
    group = [q for q in points if abs(best[0] - q[0]) <= 5 and abs(best[1] - q[1]) <= 5]
    return sum(p[0] for p in group) / len(group), sum(p[1] for p in group) / len(group), len(group)


def learned_center(learned, quest, name, zone, least=3):
    group = learned_group(learned, quest, name, zone) or learned_group(learned, quest, name + " slain", zone)
    return group[:2] if group and group[2] >= least else None


def build(server, tasks, details, item_sources, names, learned):
    """tasks: {quest: {"zone": guide spot zone or None, "spots": number of objective spots, "texts": the guide's
    objective spot texts, one per spot, "guide": {objective text ("" for the single spot): (x, y)}}}.
    Returns {quest: [(text, continent, zone, x, y)]}."""
    objectives = {}  # quest -> [(text, [sources])]
    creatures = set()
    for quest, info in details.items():
        if quest not in tasks:
            continue
        rows = []
        for kind, entry, _ in info["targets"]:
            rows.append((names.get((kind, entry), ""), [(kind, entry)]))
        for item, _ in info["items"]:
            rows.append((names.get(("item", item), ""), sorted(item_sources.get(item, ()))))
        rows = [(text, sources) for text, sources in rows if text and sources]
        objectives[quest] = rows
        creatures |= {entry for _, sources in rows for kind, entry in sources if kind == "creature"}
    pools = pooled_places(server, creatures)
    spawns = server.spawns({source for rows in objectives.values() for _, sources in rows for source in sources})

    result = {}
    for quest, rows in objectives.items():
        task = tasks[quest]
        spots = []
        # Rares at one of several places: every place, unless the guide already lists that many.
        for text, sources in rows:
            entries = [entry for kind, entry in sources if kind == "creature"]
            if len(sources) == 1 and entries and entries[0] in pools:
                if sum(1 for t in task["texts"] if t and (t in text or text in t)) >= len(pools[entries[0]]):
                    continue
                for point in pools[entries[0]]:
                    spot = located(server, point, task["zone"])
                    # Places a step apart (Khazgorm's Journal three times at 48.3, 86.2) are one spot.
                    if spot and not any(other[2] == spot[1] and math.hypot(other[3] - spot[2], other[4] - spot[3]) < 1.5
                                        for other in spots):
                        spots.append((text,) + spot)
        if len({spot[0] for spot in spots}) == len(spots):
            spots = []  # one place left for each rare: the guide's spot will do
        if spots:
            result[quest] = spots
            continue
        # Objectives in different places, where the guide has one spot (or none) for all of them.
        centers = []
        for text, sources in (rows if task["spots"] <= 1 and len(rows) >= 2 else []):
            points = [p for source in sources for p in spawns.get(source, [])]
            if not points:
                centers = []
                break
            near = learned_center(learned, quest, text, task["zone"])
            center = server.center(points, task["zone"], task["zone"], None, near)
            if not center or center[0] != (task["zone"] or center[0]):
                centers = []
                break
            continent = next((CONTINENTS.get(p[0]) for p in points), None)
            centers.append((text, continent, center[0], round(center[1], 2), round(center[2], 2)))
        if len(centers) >= 2 and any(math.hypot((a[3] - b[3]) * 1.5, a[4] - b[4]) > APART
                                     for a in centers for b in centers):
            result[quest] = centers
        # Where players found an objective, FOUND_LEAST times in one group, while the guide's spot is more than
        # FOUND_OFF units away, and the server has that objective's spawns there too: the arrow goes there even with
        # /aq learn off. The Coast Isn't Clear's Murloc Oracles were on Westfall's south coast.
        for text, sources in rows:
            zone = task["zone"]
            group = learned_group(learned, quest, text, zone) or learned_group(learned, quest, text + " slain", zone)
            generated = [other for other in result.get(quest, []) if other[0] == text]
            guide_spot = (generated[0][3], generated[0][4]) if len(generated) == 1 else next(
                (spot for name, spot in task["guide"].items() if name and (name in text or text in name)),
                task["guide"].get(""))
            if len(generated) > 1:
                continue  # a rare's places: all of them stay
            if not group or group[2] < FOUND_LEAST or not guide_spot:
                continue
            x, y = group[0], group[1]
            if math.hypot((x - guide_spot[0]) * 1.5, y - guide_spot[1]) <= FOUND_OFF:
                continue
            points = [p for source in sources for p in spawns.get(source, [])]
            on_map = [server.located_in(zone, *p) for p in points]
            if not any(found and math.hypot((found[1][0] - x) * 1.5, found[1][1] - y) <= APART for found in on_map):
                continue
            continent = next((CONTINENTS.get(p[0]) for p in points), None)
            spot = (text, continent, zone, round(x, 2), round(y, 2))
            spots = [other for other in result.get(quest, []) if other[0] != text]
            result[quest] = spots + [spot]
        # Creatures spread over several groups in the zone, where the guide has one spot for them: every group.
        # Demon Dogs' Frenzied Plaguehounds stand in the north-east and by the termite farms, and the guide sent the
        # player across the zone past the nearer ones.
        for text, sources in rows:
            if any(other[0] == text for other in result.get(quest, [])):
                continue
            if sum(1 for t in task["texts"] if t and (t in text or text in t)) > 1:
                continue  # the guide lists several places already
            groups = spawn_groups(server, [p for source in sources for p in spawns.get(source, [])], task["zone"])
            if len(groups) >= 2:
                result[quest] = result.get(quest, []) + [(text,) + group for group in groups]
    return result


GROUP_LINK = 6.0  # map units: spawns closer than this are one group
GROUP_LEAST, GROUP_SHARE, MAX_GROUPS = 4, 0.15, 6


def spawn_groups(server, points, zone):
    """[(continent, zone, x, y)] of the separate groups of `points` in `zone`, each its medoid: groups of at least
    GROUP_LEAST spawns and GROUP_SHARE of them all, largest first, at most MAX_GROUPS; one group or none gives []."""
    if not zone:
        return []
    placed = [(p[0], server.located_in(zone, *p)) for p in points]
    placed = [(map_id, found[1]) for map_id, found in placed if found]
    if len(placed) < 2 * GROUP_LEAST:
        return []
    left, groups = list(placed), []
    while left:
        group, frontier = [left.pop()], None
        frontier = list(group)
        while frontier:
            _, (x, y) = frontier.pop()
            near = [q for q in left if math.hypot((q[1][0] - x) * 1.5, q[1][1] - y) <= GROUP_LINK]
            for q in near:
                left.remove(q)
            group += near
            frontier += near
        groups.append(group)
    least = max(GROUP_LEAST, GROUP_SHARE * len(placed))
    groups = sorted((g for g in groups if len(g) >= least), key=len, reverse=True)[:MAX_GROUPS]
    if len(groups) < 2:
        return []
    result = []
    for group in groups:
        best = min(group, key=lambda p: sum(math.hypot((p[1][0] - q[1][0]) * 1.5, p[1][1] - q[1][1]) for q in group))
        result.append((CONTINENTS.get(best[0]), zone, round(best[1][0], 2), round(best[1][1], 2)))
    return result


ROUTE_LEAST = 10.0  # map units between a route's two ends before it is worth a note
MAX_ROUTE_SPAWNS = 3


def route_notes(server, quests, details, item_sources, names):
    """{quest: (name, note)} for a quest giver, finisher or single target that walks a long route instead of
    standing at its spawn: the Forsaken Courier walks Arathi's road west to Thoradin's Wall and back."""
    givers = server.quest_givers(quests)
    wanted = {}
    for role in ("pickup", "turnin"):
        for quest, sources in givers[role].items():
            for kind, entry in sources:
                if kind == "creature":
                    wanted.setdefault(entry, set()).add(quest)
    for quest, info in details.items():
        if quest in quests:
            for kind, entry, _ in info["targets"]:
                if kind == "creature":
                    wanted.setdefault(entry, set()).add(quest)
            for item, _ in info["items"]:
                sources = item_sources.get(item, ())
                if len(sources) == 1 and next(iter(sources))[0] == "creature":
                    wanted.setdefault(next(iter(sources))[1], set()).add(quest)
    spawns = {}
    for row in server.rows("creature"):
        entry = int(row.get("id1") or row.get("id") or 0)
        if entry in wanted:
            spawns.setdefault(entry, []).append(row)
    paths = {int(row["guid"]): int(row["path_id"]) for row in server.rows("creature_addon") if int(row["path_id"] or 0)}
    walking = {}  # path id -> (entry, map)
    for entry, rows in spawns.items():
        if len(rows) > MAX_ROUTE_SPAWNS:
            continue
        for row in rows:
            if int(row["MovementType"]) == 2:
                path = paths.get(int(row["guid"])) or int(row["guid"]) * 10
                home = server.zone_of(int(row["map"]), float(row["position_x"]), float(row["position_y"]))
                walking[path] = (entry, int(row["map"]), home and home[0])
    points = {}
    for row in server.rows("waypoint_data"):
        path = int(row["id"])
        if path in walking:
            points.setdefault(path, []).append((float(row["position_x"]), float(row["position_y"])))
    notes = {}
    for path, (entry, map_id, home) in walking.items():
        # On the map of the zone it spawns in while the route is on it (Darnassus' edge read 99, 36 otherwise).
        placed = [server.located_in(home, map_id, x, y) or server.zone_of(map_id, x, y) for x, y in points.get(path, [])]
        placed = [p for p in placed if p]
        if len(placed) < 2:
            continue
        first, second = max(((a, b) for a in placed for b in placed),
                            key=lambda pair: math.hypot(pair[0][1][0] - pair[1][1][0], pair[0][1][1] - pair[1][1][1])
                            if pair[0][0] == pair[1][0] else 1000)
        if first[0] == second[0] and math.hypot(first[1][0] - second[1][0], first[1][1] - second[1][1]) < ROUTE_LEAST:
            continue
        name = names.get(("creature", entry)) or ""
        where = lambda p: "%s %.0f, %.0f" % (p[0], p[1][0], p[1][1])
        note = "%s walks a route between %s and %s: look along the way." % (name, where(first), where(second))
        for quest in wanted[entry]:
            notes.setdefault(quest, (name, note))
    return notes


def route_lua_lines(notes):
    lines = ["}", "", "-- Guide quest = {name, note} for a quest NPC walking a long route (objective_spots.route_notes).",
             "addon.QUEST_ROUTE_NOTES = {"]
    for quest in sorted(notes):
        name, note = notes[quest]
        lines.append('	[%d] = {"%s", "%s"},' % (quest, lua_text(name), lua_text(note)))
    return lines


def lua_text(text):
    return text.replace("\\", "\\\\").replace('"', '\\"')


def lua_lines(spots):
    lines = ["}", "", "-- Guide quest = objective spots from the server's spawns (tools/guides/objective_spots.py):",
             "-- {objective text, continent, zone, x, y}.", "addon.QUEST_OBJECTIVE_SPOTS = {"]
    for quest in sorted(spots):
        entries = ", ".join('{"%s", %d, "%s", %s, %s}' % (lua_text(text), continent, lua_text(zone), x, y)
                            for text, continent, zone, x, y in spots[quest])
        lines.append("\t[%d] = {%s}," % (quest, entries))
    return lines


GUIDE_DUMP = r'''
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
for _, g in pairs(AzerothQuest.guides) do
	for _, st in ipairs(g.steps) do
		for _, t in ipairs(st.tasks or {}) do
			if type(t) == "table" and t.questId and not t.randomDrop then
				local w = t.objectiveWaypoint or (t.objectiveWaypoints and t.objectiveWaypoints[1]
					and t.objectiveWaypoints[1].waypoint) or t.pickupWaypoint
				local texts, spots = {}, {}
				for _, d in ipairs(t.objectiveWaypoints or {}) do
					texts[#texts + 1] = d.objectiveText
					spots[#spots + 1] = ("%s=%s,%s"):format(d.objectiveText or "", d.waypoint.x, d.waypoint.y)
				end
				if t.objectiveWaypoint then
					spots[#spots + 1] = ("=%s,%s"):format(t.objectiveWaypoint.x, t.objectiveWaypoint.y)
				end
				print(table.concat({t.questId, w and w.mapZone or "", t.objectiveWaypoints and #t.objectiveWaypoints
					or (t.objectiveWaypoint and 1 or 0), table.concat(texts, "|"), table.concat(spots, "|")}, "	"))
			end
		end
	end
end
AzerothQuest.SHIPPED_SPOTS = nil
if loadfile("QuestSpotsData.lua") then assert(loadfile("QuestSpotsData.lua"))() end
for q, o in pairs(AzerothQuest.SHIPPED_SPOTS or {}) do
	for n, l in pairs(o) do
		for _, s in ipairs(l) do print(table.concat({"spot", q, n, s[1], s[2], s[3], s[4]}, "	")) end
	end
end'''


def generate(server):
    """Reads the guides and the shipped learned spots, and returns build()'s spots and route_notes()."""
    dump = subprocess.run(["lua", "-e", GUIDE_DUMP], capture_output=True, text=True, encoding="utf-8",
                          check=True).stdout
    tasks, learned = {}, {}
    for line in dump.splitlines():
        fields = line.split("	")
        if fields[0] == "spot":
            _, quest, name, continent, zone, x, y = fields
            learned.setdefault(int(quest), {}).setdefault(name, []).append((int(continent), zone, float(x), float(y)))
            continue
        quest, zone, count, texts, spots = fields
        guide = {}
        for entry in filter(None, spots.split("|")):
            name, xy = entry.rsplit("=", 1)
            x, y = xy.split(",")
            guide.setdefault(name, (float(x), float(y)))
        tasks.setdefault(int(quest), {"zone": zone or None, "spots": int(count), "guide": guide,
                                      "texts": [text for text in texts.split("|") if text]})
    details = server.quest_details(set(tasks))
    items = {item for info in details.values() for item, _ in info["items"]}
    item_sources = server.item_sources(items)
    # An item nothing drops but another item makes: where that one comes from (Two Halves Become One's charm).
    for item, sources in server.made_item_sources(items - set(item_sources)).items():
        item_sources[item] = sources
    wanted = {(kind, entry) for info in details.values() for kind, entry, _ in info["targets"]}
    wanted |= {source for sources in item_sources.values() for source in sources} | {("item", i) for i in items}
    names = server.names(wanted | {("creature", entry) for role in server.quest_givers(set(tasks)).values()
                                    for sources in role.values() for kind, entry in sources if kind == "creature"})
    return (build(server, tasks, details, item_sources, names, learned),
            route_notes(server, set(tasks), details, item_sources, names),
            preparations(server, tasks, details))


MAX_PREPARATION_PLACES = 3


def preparations(server, tasks, details):
    """{quest: (hand_in_only, [(item, [(continent, zone, x, y, text)])])}: where to get what a quest asks for, for
    the arrow to go there first (FinalizeGuides makes it the task's preparation).

    - A quest that is never in the log (QuestType 0, the giver only asks for items: Locked Away's cabinet): each
      required item and where it is found; the hand-in comes after.
    - A quest in the log whose required item is made from another (Two Halves Become One's charm from the
      Other-Half-Charm): that item and where it is found.
    Places are the item's sources' spawn groups in the quest's zone (at most MAX_PREPARATION_PLACES)."""
    quest_types = {int(row["ID"]): int(row.get("QuestType") or 0) for row in server.rows("quest_template")
                   if int(row["ID"]) in details}
    wanted = {}
    for quest, info in details.items():
        if quest not in tasks or not tasks[quest]["zone"]:
            continue
        items = [item for item, _ in info["items"] if item != info["startItem"]]
        if items:
            wanted[quest] = items
    all_items = {item for items in wanted.values() for item in items}
    # Only quest items (class 12): cloth, ore or herbs a quest asks for (Traitor to the Bloodsail's Silk Cloth) are
    # found anywhere, and the arrow went to random mobs instead of the giver.
    quest_items = {int(row["entry"]) for row in server.rows("item_template")
                   if int(row["entry"]) in all_items and int(row["class"]) == 12}
    wanted = {quest: [item for item in items if item in quest_items] for quest, items in wanted.items()}
    all_items &= quest_items
    makers = server.item_makers(all_items)
    fetched = all_items | {ingredient for made in makers.values() for ingredient in made[0]}
    sources = server.item_sources(fetched)
    spawns = server.spawns({source for found in sources.values() for source in found})
    names = server.names({source for found in sources.values() for source in found})

    def places(item, zone):
        found = []
        for source in sorted(sources.get(item, ())):
            points = spawns.get(source, [])
            groups = spawn_groups(server, points, zone) or []
            if not groups:
                center = server.center(points, zone, zone, zone) if points else None
                if center and center[0] == zone:
                    groups = [(CONTINENTS.get(points[0][0]), zone, round(center[1], 2), round(center[2], 2))]
            found += [group + (names.get(source, ""),) for group in groups]
        return found[:MAX_PREPARATION_PLACES]

    result = {}
    for quest, items in wanted.items():
        zone = tasks[quest]["zone"]
        hand_in_only = quest_types.get(quest) == 0
        entries = []
        for item in items:
            if hand_in_only and sources.get(item):
                entries.append((item, places(item, zone)))
            elif not sources.get(item) and item in makers:
                for ingredient in sorted(makers[item][0]):
                    entries.append((ingredient, places(ingredient, zone)))
        entries = [(item, found) for item, found in entries if found]
        if entries:
            result[quest] = (hand_in_only, entries)
    return result


def preparation_lua_lines(preps):
    lines = ["}", "", "-- Guide quest = {hand in only, {item, {continent, zone, x, y, where}...}...}: what to fetch first",
             "-- (objective_spots.preparations).", "addon.QUEST_PREPARATIONS = {"]
    for quest in sorted(preps):
        hand_in_only, entries = preps[quest]
        parts = []
        for item, found in entries:
            spots = ", ".join('{%d, "%s", %s, %s, "%s"}' % (c, lua_text(z), x, y, lua_text(t)) for c, z, x, y, t in found)
            parts.append("{%d, {%s}}" % (item, spots))
        lines.append("	[%d] = {%s, {%s}}," % (quest, "true" if hand_in_only else "false", ", ".join(parts)))
    return lines
