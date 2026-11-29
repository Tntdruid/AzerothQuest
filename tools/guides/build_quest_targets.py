"""Build QuestTargets.lua: for each guide quest, the creatures that drop its collected items.

The quest log tells the tracker's kill button which mob a "slain" objective needs, but not which mobs
drop an item such as Murloc Head for Farren's Proof. This table gives the button those mobs, most
common in the quest's own zones first (the zones of the guide task's waypoints), at most four to keep
the targeting macro short; droppers without a spawn there are only used when none has one. Start
items and items only found in gameobjects are left out. Rebuild after adding guide quests.

Usage (from the AzerothQuest root):
    python -I tools/guides/build_quest_targets.py <azerothcore root> <dbc dir> [quest pack spec.py ...]
"""
import os
import runpy
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

MAX_TARGETS = 4

server = ServerData(sys.argv[1], sys.argv[2])
dump = subprocess.run(["lua", "-e", r'''
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
for _, guide in pairs(AzerothQuest.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				local zones = {}
				for _, w in ipairs({task.pickupWaypoint, task.objectiveWaypoint, task.turninWaypoint}) do
					if w and w.mapZone then zones[#zones + 1] = w.mapZone end
				end
				for _, d in ipairs(task.objectiveWaypoints or {}) do
					if d.waypoint and d.waypoint.mapZone then zones[#zones + 1] = d.waypoint.mapZone end
				end
				for _, questId in ipairs(task.questIds or {task.questId}) do print(questId .. "	" .. table.concat(zones, "|")) end
			end
		end
	end
end'''], capture_output=True, text=True, check=True).stdout
quest_zones = {}
for line in dump.splitlines():
    quest, _, zones = line.partition("	")
    quest_zones.setdefault(int(quest), set()).update(zone for zone in zones.split("|") if zone)
quests = set(quest_zones)
details = server.quest_details(quests)
items = {item for info in details.values() for item, _ in info["items"] if item != info["startItem"]}
sources = server.item_sources(items)
# Quest pack specs after the dbc dir add quests the export does not have yet (tools/questpack/*.py).
spec_item_names = {}
for spec_path in sys.argv[3:]:
    spec = runpy.run_path(spec_path)
    for entry, name, _, _, drops in spec.get("ITEMS", []):
        spec_item_names[entry] = name
        sources.setdefault(entry, {("creature", creature) for creature, _, _ in drops})
    for quest in spec["QUESTS"]:
        if quest["id"] in quests and quest["id"] not in details and quest.get("item"):
            details[quest["id"]] = {"items": [quest["item"]], "startItem": 0}
            items.add(quest["item"][0])
creatures = {source for found in sources.values() for source in found if source[0] == "creature"}
spawns = server.spawns(creatures)
names = server.names(creatures | {("item", item) for item in items})
names.update({("item", entry): name for entry, name in spec_item_names.items()})

# Every creature name spawned in each zone, to tell whether a shared name prefix is safe to target.
all_names = {int(r["entry"]): r["name"].strip("'").replace("\\'", "'") for r in server.rows("creature_template")}
all_spawns = []
for row in server.rows("creature"):
    entry = int(row.get("id1", 0) or row.get("id", 0) or 0)
    if entry in all_names:
        all_spawns.append((all_names[entry], int(row["map"]), float(row["position_x"]), float(row["position_y"])))
zone_names = {}


def names_in_zone(zone):
    if zone not in zone_names:
        found = set()
        for name, map_id, x, y in all_spawns:
            point = server.to_map(zone, map_id, x, y)
            if point and 0 <= point[0] <= 100 and 0 <= point[1] <= 100:
                found.add(name)
        zone_names[zone] = found
    return zone_names[zone]


def shared_prefix(mob_names, quest):
    """The name start most droppers share ("Torn Fin"; at least two of them, longest on a tie), when
    no other creature in the quest's zones starts with it: one /target then picks the nearest of
    those droppers. Droppers outside it (a rare such as Scargil) stay in the list after it."""
    best, best_count = None, 1
    for name in mob_names:
        words = name.split(" ")
        for length in range(1, len(words)):
            prefix = " ".join(words[:length])
            count = sum(1 for other in mob_names if other.startswith(prefix + " "))
            if count > best_count or (count == best_count and best and len(prefix) > len(best)):
                best, best_count = prefix, count
    if not best:
        return None
    for zone in quest_zones.get(quest, ()):
        for name in names_in_zone(zone):
            if name not in mob_names and (name == best or name.startswith(best + " ")):
                return None
    return best


entries = {}
for quest, info in details.items():
    for item, _ in info["items"]:
        if item == info["startItem"]:
            continue
        def local_spawns(source):
            return sum(1 for map_id, x, y in spawns[source]
                       if any(point and 0 <= point[0] <= 100 and 0 <= point[1] <= 100
                              for point in (server.to_map(zone, map_id, x, y) for zone in quest_zones.get(quest, ()))))
        droppers = [source for source in sources.get(item, ()) if source[0] == "creature" and spawns.get(source)]
        local = {source: local_spawns(source) for source in droppers}
        if any(local.values()):
            droppers = [source for source in droppers if local[source]]
        droppers.sort(key=lambda source: (-local[source], -len(spawns[source]), names.get(source, "")))
        mob_names = []
        for source in droppers:
            name = names.get(source)
            if name and name not in mob_names:
                mob_names.append(name)
        if mob_names and names.get(("item", item)):
            entries.setdefault(quest, []).append((names[("item", item)], mob_names[:MAX_TARGETS],
                                                  shared_prefix(mob_names, quest)))


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


lines = ["-- Generated by tools/guides/build_quest_targets.py from the server's loot tables; rebuild after adding",
         "-- guide quests. Per quest: collected item (as the quest log names it) -> creatures that drop it, most",
         "-- common first; prefix, when set, is a name start only those droppers share in the quest's zones.",
         "local addon = AzerothQuest", "if not addon then return end", "", "addon.QUEST_ITEM_DROPS = {"]
for quest in sorted(entries):
    parts = ", ".join("[%s] = {%s%s}" % (lua_string(item), ", ".join(lua_string(mob) for mob in mobs),
                                         (", prefix = %s" % lua_string(prefix)) if prefix else "")
                      for item, mobs, prefix in sorted(entries[quest]))
    lines.append("\t[%d] = {%s}," % (quest, parts))
lines += ["}", ""]
with open("QuestTargets.lua", "w", encoding="utf-8", newline="\n") as handle:
    handle.write("\n".join(lines))
print("Wrote QuestTargets.lua: %d quests with drop targets" % len(entries), file=sys.stderr)
