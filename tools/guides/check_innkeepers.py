"""Check Innkeepers.lua against the server's innkeepers (creature npcflag 65536, UNIT_NPC_FLAG_INNKEEPER).

Each entry's innkeeper must be an innkeeper on the server, standing within MAX_DISTANCE of the entry on
the zone map the game reports for it (Questie's zone wins at map edges, as for Kargath in Badlands).
Also lists, for reference, the server's innkeepers in zones the guides route through that Innkeepers.lua
lacks. An entry is only needed when a guide's "Set your hearthstone" note names its town
(test_step_reminders.lua checks every note); the town is matched in any case, and binding next to the
innkeeper teaches the addon the inn's own subzone name.

Usage (from the AzerothQuest root):
    python -I tools/guides/check_innkeepers.py <azerothcore root> <dbc dir>
"""
import math
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

INNKEEPER_FLAG = 65536
MAX_DISTANCE = 1.5

server = ServerData(sys.argv[1], sys.argv[2])
templates = {int(r["entry"]): r["name"].strip("'").replace("\\'", "'").replace('\\"', '"')
             for r in server.rows("creature_template") if int(r["npcflag"]) & INNKEEPER_FLAG}
spawns = server.spawns({("creature", entry) for entry in templates})
questie_zones = server.questie_zones()
located = {}
for (kind, entry), points in spawns.items():
    known = questie_zones.get((kind, entry))
    for map_id, x, y in points:
        place = server.located_in(known, map_id, x, y) or server.zone_of(map_id, x, y)
        if place:
            located.setdefault(templates[entry], []).append((place[0], place[1][0], place[1][1]))

text = open("Innkeepers.lua", encoding="utf-8").read()
entries = re.findall(r'\{town = "((?:[^"\\]|\\.)*)", innkeeper = "((?:[^"\\]|\\.)*)", continent = \d+, '
                     r'mapZone = "([^"]+)", x = ([\d.]+), y = ([\d.]+)', text)
findings = []
for town, innkeeper, zone, x, y in entries:
    innkeeper = innkeeper.replace('\\"', '"')
    places = located.get(innkeeper)
    if not places:
        findings.append("%s: %s is not an innkeeper on the server" % (town, innkeeper))
        continue
    best = min((math.hypot(px - float(x), py - float(y)), pz, px, py) for pz, px, py in places if pz == zone) \
        if any(pz == zone for pz, _, _ in places) else None
    if not best or best[0] > MAX_DISTANCE:
        where = ", ".join("%s %.2f, %.2f" % place for place in places)
        findings.append("%s: %s at %s %s, %s; server: %s" % (town, innkeeper, zone, x, y, where))

guide_zones = set(subprocess.run(["lua", "-e", r'''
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
				if type(task) == "table" then
					for _, w in ipairs({task.pickupWaypoint, task.turninWaypoint}) do
						if w and w.mapZone then print(w.mapZone) end
					end
				end
			end
		end
	end
end'''], capture_output=True, text=True, check=True).stdout.splitlines())
listed = {innkeeper.replace('\\"', '"') for _, innkeeper, _, _, _ in entries}
missing = sorted("%s - %s %.2f, %.2f" % (name, zone, x, y) for name, places in located.items() if name not in listed
                 for zone, x, y in places if zone in guide_zones)

print("Checked %d Innkeepers.lua entries against %d server innkeepers" % (len(entries), len(templates)))
print("Server innkeepers in routed zones that Innkeepers.lua lacks (for reference): %d" % len(missing))
for entry in missing:
    print("  - " + entry)
print("Innkeepers.lua entries that do not match the server: %d" % len(findings))
for finding in findings:
    print("  - " + finding)
sys.exit(1 if findings else 0)
