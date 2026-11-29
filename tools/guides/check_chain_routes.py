"""Check the guide's quest chains for routes a player would rather not walk.

check_quest_chains.lua and check_prerequisites.py check that a chain's prerequisites are right. This tool reads
the chains as the player walks them (the guide after FinalizeGuides, at a quest level lead) and reports:

- back-and-forth: a link that sends the player far away (more than --far yards) to a place they just came from,
  within the last two links: Juice Delivery took Tavernkeep Smitts' Rot Blossoms back to Abercrombie, after
  Zombie Juice had come from him to Darkshire. Often the quest design, but worth grouping other quests around;
- a chain stalling on its level: a link that opens three or more levels after the one before it, so the chain
  waits halfway (Proving Your Worth at 26 after Return to Sven at 23);
- a link in an earlier step than the link before it: the guide sends the player back to a zone it has left;
- a link the server has and the guide does not: the next quest after a guide quest (the server's PrevQuestID and
  NextQuestID, for the same faction, class quests left out), missing from every guide. Dungeon and profession
  quests show up here too: they stay out of the guides on purpose.

Distances come from the zone maps (WorldMapArea.dbc), in yards, straight line; across zones on one continent
too. Only a report: it exits 0.

Usage (from the AzerothQuest root):
    python -I tools/guides/check_chain_routes.py <azerothcore root> <dbc dir> [--lead N] [--far YARDS]
        [--guide ID] [--section back|levels|steps|missing]
"""
import argparse
import math
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

parser = argparse.ArgumentParser()
parser.add_argument("core")
parser.add_argument("dbc")
parser.add_argument("--lead", type=int, default=5, help="quest level lead (the addon's default is 5)")
parser.add_argument("--far", type=int, default=600, help="yards that count as a long trip")
parser.add_argument("--guide", help="only this guide (eastern_kingdoms, kalimdor, outland, northrend)")
parser.add_argument("--section", choices=("back", "levels", "steps", "missing"), help="only this section")
args = parser.parse_args()

dump = subprocess.run(["lua", "-e", r'''
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
AzerothQuest.state.db = {questLevelLead = tonumber(os.getenv("AQ_LEAD"))}
AzerothQuest:FinalizeGuides()
local function place(w)
	if type(w) ~= "table" or not w.mapZone then return "" end
	return ("%s|%s|%s|%s|%s"):format(w.continent or 0, w.mapZone, w.x or 0, w.y or 0, (w.text or ""):gsub("[\t|]", " "))
end
local ids = {}
for id in pairs(AzerothQuest.guides) do ids[#ids + 1] = id end
table.sort(ids)
for _, id in ipairs(ids) do
	for index, step in ipairs(AzerothQuest.guides[id].steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId then
				local pre = {}
				for _, v in ipairs(task.prerequisiteQuestIds or {}) do pre[#pre + 1] = v end
				print(table.concat({id, index, step.zone or "?", table.concat(task.races or step.races or {}, ","),
					task.questId, task.text or "", task.minLevel or 0, table.concat(pre, ","),
					place(task.pickupWaypoint), place(task.objectiveWaypoint), place(task.turninWaypoint),
					task.optional and "optional" or ""}, "\t"))
			end
		end
	end
end'''], capture_output=True, text=True, encoding="utf-8", check=True,
    env=dict(os.environ, AQ_LEAD=str(args.lead))).stdout

server = ServerData(args.core, args.dbc)
CONTINENT_MAPS = {1: 1, 2: 0, 3: 530, 4: 571}
ALLIANCE = {"Human", "Dwarf", "NightElf", "Gnome", "Draenei"}
HORDE = {"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}
RACE_BITS = {"Human": 1, "Orc": 2, "Dwarf": 4, "NightElf": 8, "Scourge": 16, "Tauren": 32, "Gnome": 64,
             "Troll": 128, "BloodElf": 512, "Draenei": 1024}


def world(spot):
    """(map, x, y) in world yards for a guide waypoint, or None."""
    if not spot:
        return None
    continent, zone, x, y, text = spot.split("|", 4)
    map_id = CONTINENT_MAPS.get(int(continent))
    for zone_map, left, right, top, bottom in server.zone_maps.get(zone, []):
        if zone_map == map_id:
            return map_id, top - float(y) / 100 * (top - bottom), left - float(x) / 100 * (left - right)
    return None


def apart(first, second):
    a, b = world(first), world(second)
    if not a or not b or a[0] != b[0]:
        return None
    return math.hypot(a[1] - b[1], a[2] - b[2])


def label(spot):
    if not spot:
        return "?"
    _, zone, x, y, text = spot.split("|", 4)
    return "%s (%s %.0f, %.0f)" % (text, zone, float(x), float(y))


tasks = {}  # (guide, quest) -> task
for line in dump.splitlines():
    guide, step, zone, races, quest, text, level, pre, pickup, objective, turnin, optional = line.split("\t")
    if args.guide and guide != args.guide:
        continue
    key = (guide, int(quest))
    if key in tasks:
        continue
    tasks[key] = {"guide": guide, "step": int(step), "zone": zone, "races": set(filter(None, races.split(","))),
                  "quest": int(quest), "title": text.rsplit(" (", 1)[0], "level": int(level),
                  "pre": [int(v) for v in pre.split(",") if v], "pickup": pickup, "objective": objective,
                  "turnin": turnin, "optional": bool(optional)}

follow_ups = {}
for (guide, quest), task in tasks.items():
    for previous in task["pre"]:
        if (guide, previous) in tasks:
            follow_ups.setdefault((guide, previous), []).append(quest)


def chains():
    """Every chain once: from each quest without a guide prerequisite, along its first follow-up, as lists of tasks;
    branches start chains of their own."""
    started = set()
    for (guide, quest), task in sorted(tasks.items(), key=lambda item: (item[0][0], item[1]["step"], item[0][1])):
        if (guide, quest) in started or any((guide, previous) in tasks for previous in task["pre"]):
            continue
        stack = [[task]]
        while stack:
            chain = stack.pop()
            current = chain[-1]
            started.add((guide, current["quest"]))
            nexts = sorted(follow_ups.get((guide, current["quest"]), []))
            for branch in nexts[1:]:
                if (guide, branch) not in started:
                    stack.append([tasks[(guide, branch)]])
            if nexts and (guide, nexts[0]) not in started:
                chain.append(tasks[(guide, nexts[0])])
                stack.append(chain)
            elif len(chain) > 1:
                yield chain


back, stalls, steps = [], [], []
for chain in chains():
    name = "%s: %s -> %s" % (chain[0]["guide"], chain[0]["title"], chain[-1]["title"])
    # The places the player walks through, in order, with the link that sends them there.
    walk = []
    for task in chain:
        for spot in (task["objective"], task["turnin"]):
            if spot:
                walk.append((spot, task))
    for index in range(2, len(walk)):
        spot, task = walk[index]
        leg = apart(walk[index - 1][0], spot)
        if leg and leg > args.far:
            for earlier in range(max(0, index - 3), index - 1):
                if (apart(walk[earlier][0], spot) or 1e9) < 150:
                    back.append("%s\n      %s goes %.0f yards back to %s" % (name, task["title"], leg, label(spot)))
                    break
    for previous, task in zip(chain, chain[1:]):
        if task["level"] - previous["level"] >= 3:
            stalls.append("%s\n      %s opens at %d, %d levels after %s"
                          % (name, task["title"], task["level"], task["level"] - previous["level"], previous["title"]))
        if task["step"] < previous["step"]:
            steps.append("%s\n      %s is in step %d (%s), before %s in step %d (%s)"
                         % (name, task["title"], task["step"], task["zone"], previous["title"], previous["step"],
                            previous["zone"]))

# Server links the guide does not have.
links = {int(row["ID"]): row for row in server.rows("quest_template_addon")}
templates = {int(row["ID"]): row for row in server.rows("quest_template")}
guide_quests = {quest for _, quest in tasks}
server_follow_ups = {}
for quest in links:
    required, any_of, _ = server.quest_prerequisites(links, quest)
    for previous in list(required) + list(any_of):
        server_follow_ups.setdefault(previous, set()).add(quest)


def faction_allows(quest, races):
    mask = int(templates.get(quest, {}).get("AllowableRaces") or 0)
    return not mask or not races or any(mask & RACE_BITS.get(race, 0) for race in races)


missing = []
for (guide, quest), task in sorted(tasks.items(), key=lambda item: (item[0][0], item[1]["step"])):
    if not 0 < quest < 90000:
        continue
    for follow_up in sorted(server_follow_ups.get(quest, ())):
        # Class quests (the trainers' letters after Kobold Camp Cleanup) are left out of the guides on purpose.
        if follow_up not in guide_quests and follow_up < 90000 and follow_up in templates \
                and faction_allows(follow_up, task["races"]) \
                and not int(links.get(follow_up, {}).get("AllowableClasses") or 0):
            title = templates[follow_up]["LogTitle"].strip("'").replace("\\'", "'")
            line = ("%s step %d (%s): %s is followed by %s (%d), not in any guide"
                    % (guide, task["step"], task["zone"], task["title"], title, follow_up))
            if line not in missing:
                missing.append(line)

sections = [("back", "Back-and-forth trips over %d yards" % args.far, back),
            ("levels", "Chains waiting 3+ levels for their next link (lead %d)" % args.lead, stalls),
            ("steps", "Links in an earlier step than the link before", steps),
            ("missing", "Server follow-ups missing from the guides", missing)]
for key, heading, items in sections:
    if args.section and key != args.section:
        continue
    print("%s: %d" % (heading, len(items)))
    for item in items:
        print("  - " + item)
    print()
