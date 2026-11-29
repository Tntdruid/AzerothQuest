"""Compare guide objective waypoints with the server's kill targets, item sources and exploration triggers.

Usage (from the AzerothQuest root):
    python -I tools/guides/check_server_objectives.py <azerothcore root> <dbc dir> [module name filter] [max distance]
Reports objective waypoints further than `max distance` (default 8 map units) from every server
spawn of the quest's objectives in that zone. Quests whose objectives the server does not place
(escorts, scripted events, used items) are listed separately for manual review.
"""
import math
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

server = ServerData(sys.argv[1], sys.argv[2])
module = sys.argv[3] if len(sys.argv) > 3 else ""
MAX_DISTANCE = float(sys.argv[4]) if len(sys.argv) > 4 else 8.0
# Reviewed: the waypoint deliberately points somewhere else than the server's objective spawns.
EXCEPTIONS = {
    90: "Felicia Gump in Stormwind sells the Stormwind Seasoning Herbs; the wolves have their own waypoint",
    5321: "escort of Kerlonian; the chest spawn is not on the Ashenvale map",
    9531: "the naga flag meeting point, not the engineer who starts the event",
    9663: "Kessel's crossing to Azuremyst Isle is the run itself",
    9756: "the agent is an invisible trigger; the waypoint is the interrogation camp",
}

dump = subprocess.run(["lua", "-e", r'''
local module = ...
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
local current
local register = AzerothQuest.RegisterGuideSection
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then
		AzerothQuest.RegisterGuideSection = function(self, guideId, steps)
			if f:find(module, 1, true) then
				for _, step in pairs(steps) do
					for _, task in ipairs(step.tasks or {}) do
						if type(task) == "table" and task.questId then
							local points = {}
							if task.objectiveWaypoint then points[1] = {"", task.objectiveWaypoint} end
							for _, entry in ipairs(task.objectiveWaypoints or {}) do
								points[#points + 1] = {entry.objectiveText or "", entry.waypoint}
							end
							for _, point in ipairs(points) do
								local w = point[2]
								print(table.concat({task.questId, task.text, point[1], w.mapZone, w.x, w.y, w.text or ""}, "\t"))
							end
						end
					end
				end
			end
			return register(self, guideId, steps)
		end
		assert(loadfile(f))()
	end
end'''.replace("local module = ...", "local module = %r" % module)], capture_output=True, text=True, check=True).stdout
rows = [line.split("\t") for line in dump.splitlines() if line]
quests = {int(row[0]) for row in rows}

details = server.quest_details(quests)
items = {item for info in details.values() for item, _ in info["items"] if item != info["startItem"]}
item_sources = server.item_sources(items)
exploration = server.exploration_points(quests)
wanted = {(kind, entry) for info in details.values() for kind, entry, _ in info["targets"]}
wanted |= {source for sources in item_sources.values() for source in sources}
spawns = server.spawns(wanted)

names = server.names(wanted)
item_names = {entry: name for (kind, entry), name in server.names({("item", item) for item in items}).items()}


def canonical(name):
    return name.lower().rstrip("s")


# Advisory: a waypoint at a few outlying mobs passes the nearest-spawn test. The Boar Hunter pointed at boars
# by Sten Stoutarm, 9 units from where most of them stand around Talin Keeneye.
OFF_CENTER_RADIUS, OFF_CENTER_SHARE, OFF_CENTER_MIN_SPAWNS = 6.0, 0.25, 8
off_center = []
for quest_id, text, objective, zone, x, y, label in rows:
    info = details.get(int(quest_id))
    if not info:
        continue
    targets = [(kind, entry) for kind, entry, _ in info["targets"]]
    collected = [item for item, _ in info["items"] if item != info["startItem"]]
    sources = targets + [source for item in collected for source in item_sources.get(item, ())]
    # Compare with the spawns of the objective this waypoint names when it names one: an objectiveWaypoints
    # entry's item or kill target, else a creature the label names exactly. Westfall Stew's "Murlocs" was read
    # as the creature Murloc, which lives in Elwynn, so the Murloc Eye droppers of Westfall were left out.
    named = [source for item in collected if objective and canonical(item_names.get(item, "")) == canonical(objective)
             for source in item_sources.get(item, ())]
    named = named or [source for source in targets if objective and canonical(names.get(source, "")) == canonical(objective)]
    named = named or [source for source in sources if names.get(source) and names.get(source) == label]
    spots = []
    for source in named or sources:
        for map_id, sx, sy in spawns.get(source, []):
            # Only spawns in the zone itself: Elwynn's murlocs fell inside Westfall's map rectangle.
            located = server.zone_of(map_id, sx, sy, zone)
            if located and located[0] == zone:
                spots.append(located[1])
    if len(spots) < OFF_CENTER_MIN_SPAWNS:
        continue

    def around(px, py):
        return sum(1 for sx, sy in spots if math.hypot(sx - px, sy - py) <= OFF_CENTER_RADIUS)

    # The densest place: the spawn with the most others within the radius. Mobs spread over a whole zone
    # (prairie wolves in Mulgore) have no such place and are not flagged.
    best_count, best = max((around(sx, sy), (sx, sy)) for sx, sy in spots)
    here = around(float(x), float(y))
    if best_count >= OFF_CENTER_MIN_SPAWNS and here < OFF_CENTER_SHARE * best_count \
            and math.hypot(best[0] - float(x), best[1] - float(y)) > OFF_CENTER_RADIUS:
        off_center.append("%s [%s] %s %s, %s -> %d spawns within %.0f there, %d around %.2f, %.2f"
                          % (text, label, zone, x, y, here, OFF_CENTER_RADIUS, best_count, best[0], best[1]))

far, unplaced = [], []
for quest_id, text, objective, zone, x, y, label in rows:
    info = details.get(int(quest_id))
    if not info:
        continue
    points = [p for kind, entry, _ in info["targets"] for p in spawns.get((kind, entry), [])]
    points += [p for item, _ in info["items"] if item != info["startItem"]
               for source in item_sources.get(item, ()) for p in spawns.get(source, [])]
    points += exploration.get(int(quest_id), [])
    if not points:
        unplaced.append("%s [%s] %s %s, %s" % (text, label, zone, x, y))
        continue
    best = None
    for map_id, sx, sy in points:
        spot = server.to_map(zone, map_id, sx, sy)
        # Inside an instance (Magtheridon in his lair): the waypoint belongs at its entrance.
        entrances = [server.to_map(zone, e[1], e[2], e[3]) for e in server.instance_entrances().get(map_id, [])]
        entrances = [e for e in entrances if e]
        if entrances:
            spot = min(entrances, key=lambda e: math.hypot(e[0] - float(x), e[1] - float(y)))
        if spot and -5 <= spot[0] <= 105 and -5 <= spot[1] <= 105:
            distance = math.hypot(spot[0] - float(x), spot[1] - float(y))
            best = distance if best is None else min(best, distance)
    if (best is None or best > MAX_DISTANCE) and int(quest_id) not in EXCEPTIONS:
        center = server.center(points, zone)
        where = "%s %.2f, %.2f" % center[:3] if center else "?"
        far.append("%s [%s] %s %s, %s -> nearest server objective %s; center %s"
                   % (text, label, zone, x, y, "%.1f away" % best if best is not None else "in another zone", where))

print("Objective waypoints far from their server objectives: %d" % len(far))
for line in far:
    print("  - " + line)
print("Objective waypoints away from most of their spawns (review): %d" % len(off_center))
for line in off_center:
    print("  - " + line)
print("Objectives the server does not place (review manually): %d" % len(unplaced))
for line in unplaced:
    print("  - " + line)
sys.exit(1 if far else 0)
