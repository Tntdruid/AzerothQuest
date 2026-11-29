"""List server quests in the guides' zones that no guide tracks.

Only zones the guides have steps for are checked, and a quest belongs to the zone in its
QuestSortID (starter positions cannot decide this: neighbouring zone maps overlap). Quests more
than five levels above the zone's guide steps are left for a later zone. Only quests the server can
start are listed (a quest giver or a starting item); daily, weekly, repeatable, holiday, dungeon,
raid and PvP quests are skipped. Quests left out on purpose (EXCLUDED_REASONS) are listed apart
with their reason.

Usage (from the AzerothQuest root):
    python -I tools/guides/check_zone_coverage.py <azerothcore root> <dbc dir>
"""
import os
import re
import struct
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

ALLIANCE = 1 | 4 | 8 | 64 | 1024
HORDE = 2 | 16 | 32 | 128 | 512
RACE_KEYS = {"Human": 1, "Orc": 2, "Dwarf": 4, "NightElf": 8, "Scourge": 16, "Tauren": 32,
             "Gnome": 64, "Troll": 128, "BloodElf": 512, "Draenei": 1024}
SKIP_FLAGS = 0x1000 | 0x8000 | 0x40  # daily, weekly, raid
SKIP_SPECIAL = 0x1  # quest_template_addon SpecialFlags: repeatable
SKIP_INFO = {41, 62, 81, 85, 88, 89}  # QuestInfoID: PvP, raid, dungeon, heroic, raid 10/25

server = ServerData(sys.argv[1], sys.argv[2])

# Guide quests, and which factions each routed zone serves.
dump = subprocess.run(["lua", "-e", r'''
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
for _, guide in pairs(AzerothQuest.guides) do
	for _, step in ipairs(guide.steps) do
		local races = table.concat(step.races or {}, ",")
		if step.zone then
			print(("Z\t%d\t%s\t%s"):format(step.maxLevel or step.minLevel or 80, step.zone:match("^([^:]+)"), races))
		end
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId then
				local zone = task.pickupWaypoint and task.pickupWaypoint.mapZone or ""
				print(("Q\t%d\t%s\t%s"):format(task.questId, zone, table.concat(task.races or {}, ",") ~= "" and table.concat(task.races, ",") or races))
				for _, waypoint in ipairs({task.objectiveWaypoint, task.turninWaypoint}) do
					if waypoint and waypoint.mapZone then print(("Q\t0\t%s\t%s"):format(waypoint.mapZone, races)) end
				end
			end
		end
	end
end'''], capture_output=True, text=True, check=True).stdout
# Step zones that name a subzone instead of the zone.
ZONE_ALIASES = {"Northshire Valley": "Elwynn Forest"}

# Quests left out on purpose, with the reason (the zone tests assert most of them stay out). They are
# counted apart from the untracked ones.
EXCLUDED_REASONS = {
    "dungeon or raid chain": [
        7486,  # A Hero's Reward: Molten Core
        2203,  # Badlands Reagent Run II: Uldaman's reagent runs
        3370,  # In Nightmares: follows Wailing Caverns' Glowing Shard; Alliance, the Barrens route is Horde only
        5264, 5265,  # Lord Maxwell Tyrosus, The Argent Hold: follow Stratholme's Above and Beyond (5263)
        5464,  # Menethil's Gift: Ras Frostwhisper, Scholomance
        8929, 8930, 8946, 8947,  # In Search of Anthion: dungeon set 0.5
        8921, 8922, 8923, 8924, 8925, 8928,  # The Ectoplasmic Distiller and its chain: dungeon set 0.5
        8747, 8752, 8757,  # The Path of the Protector/Conqueror/Invoker: Temple of Ahn'Qiraj
        8745,  # Treasure of the Timeless One: Temple of Ahn'Qiraj
        838, 5533, 964, 5514, 5537, 5538, 5342, 5344, 5461, 5462, 5465, 5505, 5511, 5803, 5804,  # Scholomance
        5162, 5161,  # Wrath of the Blue Flight: Blackrock Spire
        5164, 5166, 5167,  # Catalogue of the Wayward: dungeon materials
        5063, 5067, 5068,  # Malyfous's Catalogue: Scholomance and Stratholme materials
        5124,  # Fiery Plate Gauntlets: follows the blacksmiths' Hot Fiery Death (5103)
        5942,  # Hidden Treasures: follows the raid-flagged Battle of Darrowshire
        9631,  # A Colleague's Aid: Karazhan attunement
        13343, 13372, 13375,  # Chromie's Culling of Stratholme quest, the Eye of Eternity keys
    ],
    "reputation or token reward": [5504, 5507, 5513, 5517, 5521, 5524],  # Mantles of the Dawn (Valor Tokens)
    "profession quest": [5126, 8798],  # Lorax's Tale (Leatherworking 285), A Yeti of Your Own (Engineering)
    "PvP": [7863, 7866],  # Warsong Gulch care packages
    "no XP on the server (seen in game)": [624, 625, 626],
    "not worth the trip (seen in game)": [3377, 3378],  # Prayer to Elune: 675 XP among level 50 elites; then Darnassus  # Cortello's Riddle; goes on in Dustwallow Marsh
    "Ahn'Qiraj war effort task (needs a Task Briefing)": [8498, 8536, 8804, 8806, 8829],
    "level 70 reputation chain (Netherwing, Ogri'la, Sha'tari Skyguard) or flying": [
        10837, 10854, 10858, 10866, 10870, 10871, 11012, 11013, 11014, 11019, 11041, 11049, 11053, 11054,
        11063, 11064, 11067, 11068, 11069, 11070, 11071, 11075, 11081, 11082, 11083, 11084, 11089, 11090,
        11092, 11094, 11095, 11099, 11100, 11107, 11108, 11497, 11498,
        10983, 10989, 10995, 10996, 10998, 11000, 11009, 11010, 11022, 11025, 11026, 11030, 11057, 11058,
        11059, 11060, 11061, 11062, 11065, 11078, 11079, 11091, 11102, 11119,
    ],
    "level 70 Netherstorm or Isle of Quel'Danas chain": [10974, 10976, 10982, 11513, 11544, 11520],
    "no usable starter (NYI, internal, or unreachable)": [
        1155,  # <NYI> bug crystal side quest
        961,  # Onu is meditating: internal
        1133,  # Journey to Astranaar: flagged unavailable (0x4000), like Fiora Longears 1132
        9344,  # A Hasty Departure: MinLevel 255
        11189,  # One Last Time: no quest giver
        618,  # Facing Negolash: follows 615, which cannot be taken
    ],
    "event quest": [25199, 25212, 25283, 25500],  # Operation: Gnomeregan
    "belongs to a later zone": [10180],  # Can't Stay Away (Terokkar test)
}
EXCLUDED = {quest: reason for reason, quests in EXCLUDED_REASONS.items() for quest in quests}

guide_quests, zone_races, routed, zone_max = set(), {}, set(), {}
for line in dump.splitlines():
    kind, quest, zone, races = line.split("\t")
    zone = ZONE_ALIASES.get(zone, zone)
    if kind == "Z":
        routed.add(zone)
        zone_max[zone] = max(zone_max.get(zone, 0), int(quest))
        continue
    if int(quest):
        guide_quests.add(int(quest))
    if zone:
        mask = zone_races.setdefault(zone, 0)
        for race in races.split(","):
            mask |= RACE_KEYS.get(race, 0)
        zone_races[zone] = mask or ALLIANCE | HORDE

# Zone area IDs from AreaTable.dbc.
area_rows, area_string = server._read_dbc("AreaTable.dbc")
zone_ids = {}
for row in area_rows:
    area_id, _, parent = struct.unpack_from("<3I", row, 0)
    name = area_string(struct.unpack_from("<I", row, 11 * 4)[0])
    if parent == 0 and name in routed and name in zone_races:
        zone_ids[area_id] = name

special = {int(r["ID"]): int(r["SpecialFlags"]) for r in server.rows("quest_template_addon")}
events = {int(r["questId"]) for r in server.rows("game_event_seasonal_questrelation")}
events |= {int(r["quest"]) for t in ("game_event_creature_quest", "game_event_gameobject_quest") for r in server.rows(t)}
candidates = {}
for row in server.rows("quest_template"):
    quest = int(row["ID"])
    if (90000 <= quest < 100000 or quest in guide_quests or quest in events or int(row["Flags"]) & SKIP_FLAGS
            or special.get(quest, 0) & SKIP_SPECIAL or int(row["QuestInfoID"]) in SKIP_INFO
            or int(row["QuestSortID"]) <= 0):
        continue
    candidates[quest] = {
        "title": row["LogTitle"].strip("'").replace("\\'", "'"), "level": int(row["QuestLevel"]),
        "min": int(row["MinLevel"]), "races": int(row["AllowableRaces"]) or ALLIANCE | HORDE,
        "sort": int(row["QuestSortID"]),
    }

starters = server.quest_givers(set(candidates))["pickup"]
item_started = set()
for row in server.rows("item_template"):
    quest = int(row.get("startquest", 0) or 0)
    if quest in candidates:
        item_started.add(quest)
wanted = {source for sources in starters.values() for source in sources}
spawns = server.spawns(wanted)
names = server.names(wanted)

missing, excluded = {}, {}
for quest, info in candidates.items():
    sources = starters.get(quest, [])
    if not sources and quest not in item_started:
        continue
    zone = zone_ids.get(info["sort"])
    if not zone or info["level"] > zone_max.get(zone, 80) + 5:
        continue
    giver = None
    for source in sources:
        for map_id, x, y in spawns.get(source, []):
            located = server.zone_of(map_id, x, y, zone)
            if located and not giver:
                giver = "%s (%s %.1f, %.1f)" % (names.get(source, "?"), located[0], located[1][0], located[1][1])
    if zone and info["races"] & zone_races[zone]:
        if quest in EXCLUDED:
            excluded.setdefault(EXCLUDED[quest], []).append(quest)
        else:
            missing.setdefault(zone, []).append((info["level"], quest, info, giver or "item start"))

total = 0
for zone in sorted(missing):
    entries = sorted(missing[zone])
    total += len(entries)
    print("%s: %d" % (zone, len(entries)))
    for level, quest, info, giver in entries:
        faction = "Both" if info["races"] & ALLIANCE and info["races"] & HORDE else "Alliance" if info["races"] & ALLIANCE else "Horde"
        print("  %5d  [%d] %s  (min %d, %s) - %s" % (quest, level, info["title"], info["min"], faction, giver))
for reason in sorted(excluded):
    print("Excluded (%s): %s" % (reason, ", ".join(str(q) for q in sorted(excluded[reason]))))
print("Excluded on purpose: %d" % sum(len(quests) for quests in excluded.values()))
print("Untracked startable quests in routed zones: %d" % total)
