"""Build Guides/NorthrendWaypoints.lua: pickup, objective and turn-in waypoints for the Northrend routes.

Icecrown and The Storm Peaks were written from quest lists without positions, so the arrow had nothing
to point at. This runs generate_zone_tasks.py on every quest of those routes and keeps the waypoint
fields (and a quest tool's Use button). The guides merge them into their tasks; a field a guide sets
itself wins. Rebuild after adding Northrend quests or re-exporting the server database.

Usage (from the AzerothQuest root):
    python -I tools/guides/build_northrend_waypoints.py <azerothcore root> <dbc dir>
"""
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

ROUTES = {"Icecrown": "Icecrown", "The Storm Peaks": "The Storm Peaks"}
KEEP = ("pickupWaypoint", "objectiveWaypoint", "objectiveWaypoints", "turninWaypoint", "navigateToTurnin",
        "useItemId", "useItemName")

dump = subprocess.run(["lua", "-e", r'''
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
-- The guides as written, without the generated details this tool replaces.
AzerothQuest.ApplyNorthrendDetails = function() end
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f and f ~= "Guides/NorthrendWaypoints.lua" then assert(loadfile(f))() end
end
for _, step in ipairs(AzerothQuest.guides.northrend.steps) do
	local hub = step.waypoints and step.waypoints[1]
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" then
			print(step.zone .. "\t" .. task.questId .. "\t" .. (hub and (hub.text .. "\t" .. hub.x .. "\t" .. hub.y) or ""))
		end
	end
end'''], capture_output=True, text=True, check=True).stdout
quests, hubs = {}, {}
for line in dump.splitlines():
    zone, quest, *hub = line.split("\t")
    if zone in ROUTES:
        quests.setdefault(ROUTES[zone], []).append(int(quest))
        if len(hub) == 3:
            hubs[int(quest)] = (zone, hub[0], float(hub[1]), float(hub[2]))

server = ServerData(sys.argv[1], sys.argv[2])
all_quests = {q for ids in quests.values() for q in ids}
givers = server.quest_givers(all_quests)
names = server.names({g for role in givers.values() for sources in role.values() for g in sources})
quest_info = server.quest_details(all_quests)
outdoor = {zone for zone, maps in server.zone_maps.items() if any(m[0] in server.CONTINENTS for m in maps)}
exploration = server.exploration_points(all_quests)

tool = os.path.join(os.path.dirname(os.path.abspath(__file__)), "generate_zone_tasks.py")
details = {}
for zone, ids in quests.items():
    output = subprocess.run([sys.executable, "-I", tool, sys.argv[1], sys.argv[2], "--zone", zone, "--home", zone,
                             "--keep-away"] + [str(q) for q in ids], capture_output=True, text=True, check=True).stdout
    for block in re.findall(r"\t\{\n(.*?)\n\t\},", output, re.S):
        quest = int(re.search(r"questId = (\d+)", block).group(1))
        kept, lines, index = [], block.split("\n"), 0
        while index < len(lines):
            line = lines[index]
            field = line.strip().split(" = ")[0]
            zone_named = re.search(r'waypoint\(\d, "([^"]+)"', line)
            if zone_named and zone_named.group(1) not in outdoor:
                # Inside an instance (Halls of Stone): 3.3.5 shows no waypoint there.
                if line.rstrip().endswith("{"):
                    while not lines[index].strip() == "},":
                        index += 1
                index += 1
                continue
            if field in KEEP:
                kept.append(line)
                if line.rstrip().endswith("{"):  # objectiveWaypoints spans until its closing brace
                    while not lines[index].strip() == "},":
                        index += 1
                        kept.append(lines[index])
            index += 1
        # Givers on the gunships or in a phase have no spawn in the server data nor in Questie: point to
        # the step's hub (the gunship's mooring for Orgrim's Hammer and The Skybreaker) with their name.
        for field, role in (("pickupWaypoint", "pickup"), ("turninWaypoint", "turnin")):
            has_field = any(line.strip().startswith(field + " =") for line in kept)
            item_start = role == "pickup" and "startItemId" in block
            sources = [g for g in givers[role].get(quest, []) if g[0] == "creature"]
            if not has_field and not item_start and sources and quest in hubs:
                hub_zone, hub_name, x, y = hubs[quest]
                kept.append('		%s = waypoint(4, "%s", "%s (%s)", %s, %s),'
                            % (field, hub_zone, names.get(sources[0], "?"), hub_name, x, y))
        info = quest_info.get(quest, {})
        has_objective = any(line.strip().startswith(("objectiveWaypoint", "navigateToTurnin")) for line in kept)
        if not has_objective and not info.get("targets") and not [i for i, _ in info.get("items", []) if i != info.get("startItem")]                 and quest not in exploration:
            kept.append("		navigateToTurnin = true,")
        if kept:
            details[quest] = kept

out = ["-- Generated by tools/guides/build_northrend_waypoints.py from the live server data; rebuild instead of",
       "-- editing. Pickup, objective and turn-in waypoints for the Icecrown and Storm Peaks routes, merged into",
       "-- their tasks (a field a guide sets itself wins).",
       "local addon = AzerothQuest", "if not addon then return end", "",
       "local function waypoint(continent, mapZone, text, x, y)",
       "\treturn {continent = continent, mapZone = mapZone, text = text, x = x, y = y}", "end", "",
       "addon.NORTHREND_TASK_DETAILS = {"]
for quest in sorted(details):
    out.append("\t[%d] = {" % quest)
    out += details[quest]
    out.append("\t},")
out += ["}", "",
        "-- Fills in a Northrend task's missing waypoints from the server data. A guide's own field wins, and an",
        "-- objective the guide placed by hand is never turned into a walk to the turn-in (or the other way round).",
        "function addon.ApplyNorthrendDetails(task)",
        "	local details = addon.NORTHREND_TASK_DETAILS[task.questId]",
        "	if not details then",
        "		return",
        "	end",
        "	local handObjective = task.objectiveWaypoint or task.objectiveWaypoints or task.navigateToTurnin",
        "	for key, value in pairs(details) do",
        "		local objectiveField = key == \"objectiveWaypoint\" or key == \"objectiveWaypoints\" or key == \"navigateToTurnin\"",
        "		if task[key] == nil and not (objectiveField and handObjective) then",
        "			task[key] = value",
        "		end",
        "	end",
        "end", ""]
with open("Guides/NorthrendWaypoints.lua", "w", encoding="utf-8", newline="\n") as handle:
    handle.write("\n".join(out))
print("Wrote Guides/NorthrendWaypoints.lua: %d of %d quests" % (len(details), sum(len(v) for v in quests.values())),
      file=sys.stderr)
