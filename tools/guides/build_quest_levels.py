"""Build QuestLevels.lua: the server QuestLevel of every guide quest, and which guide quests are breadcrumbs.

The guides store when a quest can be taken (minLevel), not its level, which decides whether the quest
is grey (trivial) for the player. QuestState.isQuestTrivial uses this table. QUEST_BREADCRUMBS maps each
guide quest that is a breadcrumb (quest_template_addon.BreadcrumbForQuestId) to the quest it leads to;
FinalizeGuides uses it for optional breadcrumbs given outside their step's zone. QUEST_TIME_LIMITS holds the
seconds a timed guide quest allows (quest_template.TimeAllowed). QUEST_ELITES names the elite a guide quest
needs out in the world (a kill objective, or the only source of an objective item), with its level, so the
guide can say to bring a group (Colonel Kurzen, level 40). QUEST_REPUTATION holds a quest's reputation
requirements (quest_template_addon RequiredMinRep / RequiredMaxRep): {faction name, at least, faction name,
below}; Traitor to the Bloodsail needs Booty Bay below Neutral. QUEST_DELIVERIES lists the guide quests with no kill,
item or exploration objective (speak to someone, Mountaineer Stormpike's Task): the level lead does not hold them
back, as they hold no fight, unless the giver or the finisher stands among creatures well above the quest's minimum
level (The Hermit, at Abercrombie in Duskwood). QUEST_WAIT_TO_HAND_IN lists those, and the quests carrying an item
their giver hands over: ready at once, they wait in the log for their level. Rebuild after adding quests;
tools/guides/test_quest_levels_data.lua fails when a guide quest is missing.

Usage (from the AzerothQuest root):
    python -I tools/guides/build_quest_levels.py <azerothcore root> <dbc dir> [quest pack spec.py ...]
"""
import os
import runpy
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402
import objective_spots  # noqa: E402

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
				for _, questId in ipairs(task.questIds or {task.questId}) do print(questId) end
			end
		end
	end
end'''], capture_output=True, text=True, check=True).stdout
quests = {int(value) for value in dump.split()}
levels = {int(row["ID"]): int(row["QuestLevel"]) for row in server.rows("quest_template") if int(row["ID"]) in quests}
# Quest pack specs after the dbc dir (tools/questpack/*.py): quests the export does not have yet scale with the
# player (QuestLevel -1), as every pack quest does.
for spec_path in sys.argv[3:]:
    for quest in runpy.run_path(spec_path)["QUESTS"]:
        if quest["id"] in quests:
            levels.setdefault(quest["id"], -1)
time_limits = {int(row["ID"]): int(row["TimeAllowed"]) for row in server.rows("quest_template")
               if int(row["ID"]) in quests and int(row.get("TimeAllowed") or 0) > 0}
breadcrumbs = {int(row["ID"]): int(row["BreadcrumbForQuestId"]) for row in server.rows("quest_template_addon")
               if int(row["ID"]) in quests and int(row.get("BreadcrumbForQuestId") or 0)}

# Elites a quest needs: rank 1 (elite), 2 (rare elite) or 3 (boss), spawned on a continent map (instances
# are elite throughout and are covered by the dungeon guides).
ELITE_RANKS = {1, 2, 3}
creatures = {int(row["entry"]): row for row in server.rows("creature_template")}
needs = {}
for row in server.rows("quest_template"):
    quest = int(row["ID"])
    if quest in quests:
        targets = [int(row["RequiredNpcOrGo%d" % i]) for i in range(1, 5) if int(row["RequiredNpcOrGo%d" % i]) > 0]
        items = [int(row["RequiredItemId%d" % i]) for i in range(1, 7) if int(row["RequiredItemId%d" % i]) > 0]
        needs[quest] = (targets, items)
item_sources = server.item_sources({item for _, items in needs.values() for item in items})
wanted = {("creature", entry) for targets, _ in needs.values() for entry in targets}
wanted |= {source for sources in item_sources.values() for source in sources if source[0] == "creature"}
wanted_places = server.spawns(wanted)
on_continent = {key for key, places in wanted_places.items()
                if any(place[0] in ServerData.CONTINENTS for place in places)}


def elite(entry):
    # An elite with no spawn at all is summoned out in the world (Blacklash and Hematus at the Seal of the Earth,
    # Negolash at the Ruined Lifeboat): it counts as well. Only those spawned in instances alone are left out.
    # Kill-credit triggers ("Ursoc Credit"), friendly NPCs (Brann Bronzebeard) and unattackable helpers have no
    # spawn either and are no fight.
    row = creatures.get(entry)
    key = ("creature", entry)
    if row is None or int(row["rank"]) not in ELITE_RANKS:
        return False
    if key in on_continent:
        return True
    if key in wanted_places:
        return False
    name = row["name"]
    return ("Credit" not in name and "(1)" not in name and int(row["npcflag"]) == 0
            and not int(row["flags_extra"]) & 0x80 and not int(row["unit_flags"]) & (0x2 | 0x100 | 0x200 | 0x2000000))


import struct
faction_rows, faction_string = server._read_dbc("Faction.dbc")
faction_names = {struct.unpack_from("<i", row, 0)[0]: faction_string(struct.unpack_from("<I", row, 23 * 4)[0])
                 for row in faction_rows}
reputation = {}
for row in server.rows("quest_template_addon"):
    quest = int(row["ID"])
    low, high = int(row.get("RequiredMinRepFaction") or 0), int(row.get("RequiredMaxRepFaction") or 0)
    if quest in quests and (low or high):
        reputation[quest] = (faction_names.get(low) if low else None, int(row.get("RequiredMinRepValue") or 0),
                             faction_names.get(high) if high else None, int(row.get("RequiredMaxRepValue") or 0))

explored = {int(row["quest"]) for row in server.rows("areatrigger_involvedrelation")}
# Escorts and scripted events have no objective in these columns either: they carry the event flag
# (quest_template_addon.SpecialFlags 2), an objective text of their own, or a time limit.
scripted = {int(row["ID"]) for row in server.rows("quest_template_addon") if int(row.get("SpecialFlags") or 0) & 2}
scripted |= {int(row["ID"]) for row in server.rows("quest_template")
             if any((row.get("ObjectiveText%d" % i) or "").strip("'") for i in range(1, 5))}
deliveries = sorted(quest for quest, (targets, items) in needs.items()
                    if not targets and not items and quest not in explored and quest not in scripted
                    and quest not in time_limits and levels.get(quest, 0) > 0)

# A delivery is no fight only where it starts and ends among creatures of about its minimum level. The Hermit
# (level 25, from level 17) is handed in to Abercrombie among level 28 Duskwood mobs: the level lead holds it
# back like any other quest. Counted are the hostile, attackable, non-elite creatures within 80 yards of the
# giver and of the finisher (guards, critters and invisible triggers left out); a median more than 3 levels
# above the quest's MinLevel, at either end, means danger.
DANGER_RADIUS, DANGER_MARGIN = 80, 3
template_rows, _ = server._read_dbc("FactionTemplate.dbc")
hostile_factions = set()
for row in template_rows:
    fields = struct.unpack_from("<14I", row, 0)
    if fields[3] & 8 or fields[5] & 1:  # a monster's group, or an enemy of every player
        hostile_factions.add(fields[0])
UNATTACKABLE = 0x2 | 0x100 | 0x200 | 0x2000000  # non-attackable, immune to players or NPCs, not selectable
danger_grid = {}
for row in server.rows("creature"):
    template = creatures.get(int(row.get("id1") or row.get("id") or 0))
    if (template and int(template["faction"]) in hostile_factions and int(template["npcflag"]) == 0
            and int(template["type"]) != 8 and int(template["rank"]) == 0
            and not int(template["unit_flags"]) & UNATTACKABLE and not int(template["flags_extra"]) & 0x80):
        x, y = float(row["position_x"]), float(row["position_y"])
        cell = (int(row["map"]), int(x // 100), int(y // 100))
        danger_grid.setdefault(cell, []).append((x, y, int(template["maxlevel"])))


def danger_level(place, radius=DANGER_RADIUS):
    map_id, x, y = place
    reach = int(radius // 100) + 1
    found = sorted(level for dx in range(-reach, reach + 1) for dy in range(-reach, reach + 1)
                   for mx, my, level in danger_grid.get((map_id, int(x // 100) + dx, int(y // 100) + dy), [])
                   if (mx - x) ** 2 + (my - y) ** 2 <= radius ** 2)
    return found[len(found) // 2] if len(found) >= 3 else None


# Where a quest fights creatures above its own level, those set when it can be done: Gor'tesh the Brute Lord is level
# 53, but Gor'tesh (54) stands among level 55-57 Blackrock orcs, and the guide sent a level 49 there. Per objective
# (a kill target, or the creatures dropping a required item), the median danger_level around its spawns; the quest's
# fight level is the highest of its objectives', listed when FIGHT_MARGIN or more above the quest's level. Only
# creatures with a few spawns count, fought among what stands around them (danger_level).
FIGHT_MARGIN, FIGHT_CAMP_SPAWNS = 2, 3
fight_levels = {}
for quest, (targets, items) in needs.items():
    if levels.get(quest, 0) <= 0:
        continue
    objectives = [[("creature", entry)] for entry in targets]
    objectives += [[source for source in item_sources.get(item, ()) if source[0] == "creature"] for item in items]
    highest = None
    for keys in objectives:
        spawned = [(key, place) for key in keys for place in wanted_places.get(key, ()) if place[0] in ServerData.CONTINENTS]
        # A named creature in a camp (Gor'tesh): fought among the camp, so the camp's level counts. Creatures spawned
        # all over are left alone: the player picks which to fight, and their loot spreads over zones of every level.
        found = []
        if 0 < len(spawned) <= FIGHT_CAMP_SPAWNS:
            found = sorted(level for level in (danger_level(place) for _, place in spawned) if level)
        if found:
            median = found[len(found) // 2]
            highest = median if highest is None else max(highest, median)
    if highest and highest >= levels[quest] + FIGHT_MARGIN:
        fight_levels[quest] = highest
min_levels = {int(row["ID"]): int(row["MinLevel"]) for row in server.rows("quest_template") if int(row["ID"]) in quests}
givers = server.quest_givers(set(deliveries))
giver_places = server.spawns({key for role in givers.values() for keys in role.values() for key in keys})
dangerous = set()
for quest in deliveries:
    for role in ("pickup", "turnin"):
        for key in givers[role].get(quest, []):
            for place in giver_places.get(key, [])[:1]:
                level = danger_level(place)
                if level and level > min_levels.get(quest, 0) + DANGER_MARGIN:
                    dangerous.add(quest)
# A delivery started by an item has no giver: where the item is found counts instead. Cortello's Riddle is a
# scroll on Stranglethorn's south-west shore among level 40 nagas, from level 35.
delivery_start_items = {int(row["ID"]): int(row.get("StartItem") or 0) for row in server.rows("quest_template")
                        if int(row["ID"]) in deliveries and int(row.get("StartItem") or 0)}
# Or by an item that begins the quest when used (item_template.startquest), looted from an object.
for row in server.rows("item_template"):
    begins = int(row.get("startquest") or 0)
    if begins in deliveries and begins not in delivery_start_items:
        delivery_start_items[begins] = int(row["entry"])
start_item_sources = server.item_sources(set(delivery_start_items.values()))
start_item_places = server.spawns({source for sources in start_item_sources.values() for source in sources
                                   if source[0] == "gameobject"})
for quest, item in delivery_start_items.items():
    # Dropped by creatures, it is found wherever they are; only an object the item lies in stands somewhere.
    for source in start_item_sources.get(item, ()):
        for place in start_item_places.get(source, [])[:1]:
            level = danger_level(place)
            if level and level > min_levels.get(quest, 0) + DANGER_MARGIN:
                dangerous.add(quest)
deliveries = [quest for quest in deliveries if quest not in dangerous]

# A quest whose only item is the one its giver hands over (Supplies for Sven, to Sven Yorgen on the Duskwood
# coast) is ready to hand in as soon as it is taken: handed in among hostile creatures of at least its minimum
# level (within 120 yards of the finisher; where it is taken the player already stands), like a dangerous
# delivery, it waits in the log for its level. One handed in in a town (The Legend of Stalvan, to Clerk Daltry in
# Darkshire) or among weaker creatures (to Marshal Haggard among Elwynn's wolves) does not.
start_items = {int(row["ID"]): int(row.get("StartItem") or 0) for row in server.rows("quest_template")
               if int(row["ID"]) in quests}
carried = {quest for quest, (targets, items) in needs.items()
           if not targets and items and all(item == start_items.get(quest) for item in items)
           and quest not in explored and quest not in scripted and quest not in time_limits and levels.get(quest, 0) > 0}
carried_givers = server.quest_givers(carried)
carried_places = server.spawns({key for role in carried_givers.values() for keys in role.values() for key in keys})
carried = {quest for quest in carried
           if any((danger_level(place, 120) or 0) >= min_levels.get(quest, 0)
                  for key in carried_givers["turnin"].get(quest, []) for place in carried_places.get(key, [])[:1])}
hand_in_waits = dangerous | carried

elites = {}
for quest, (targets, items) in needs.items():
    found = [entry for entry in targets if elite(entry)]
    for item in items:
        sources = item_sources.get(item, set())
        if sources and all(kind == "creature" and elite(entry) for kind, entry in sources):
            found += [entry for _, entry in sources]
    if found:
        strongest = max(found, key=lambda entry: int(creatures[entry]["maxlevel"]))
        name = creatures[strongest]["name"].strip("'").replace("\\'", "'")
        elites[quest] = (name, int(creatures[strongest]["maxlevel"]))

lines = ["-- Generated by tools/guides/build_quest_levels.py from the AzerothCore quest_template; rebuild after",
         "-- adding guide quests. Server QuestLevel per guide quest (-1 = scales with the player), used to tell",
         "-- grey (trivial) quests apart.",
         "local addon = AzerothQuest", "if not addon then return end", "", "addon.QUEST_LEVELS = {"]
ids = sorted(levels)
for start in range(0, len(ids), 8):
    lines.append("\t" + " ".join("[%d] = %d," % (quest, levels[quest]) for quest in ids[start:start + 8]))
lines += ["}", "", "-- Guide quest = the quest it is a breadcrumb for.", "addon.QUEST_BREADCRUMBS = {"]
ids = sorted(breadcrumbs)
for start in range(0, len(ids), 8):
    lines.append("	" + " ".join("[%d] = %d," % (quest, breadcrumbs[quest]) for quest in ids[start:start + 8]))
lines += ["}", "", "-- Timed guide quest = the seconds it allows.", "addon.QUEST_TIME_LIMITS = {"]
ids = sorted(time_limits)
for start in range(0, len(ids), 8):
    lines.append("	" + " ".join("[%d] = %d," % (quest, time_limits[quest]) for quest in ids[start:start + 8]))
lines += ["}", "", "-- Guide quest = {elite it needs, its level}.", "addon.QUEST_ELITES = {"]
for quest in sorted(elites):
    name, level = elites[quest]
    lines.append('	[%d] = {"%s", %d},' % (quest, name.replace('"', '\\"'), level))
lines += ["}", "", "-- Guide quest = {faction it needs at least `value` with, value, faction it needs to be below `value` with,",
          "-- value} (nil for no such requirement).", "addon.QUEST_REPUTATION = {"]
def lua_name(name):
    return "nil" if name is None else '"%s"' % name.replace('"', '\\"')
for quest in sorted(reputation):
    low, low_value, high, high_value = reputation[quest]
    lines.append("	[%d] = {%s, %d, %s, %d}," % (quest, lua_name(low), low_value, lua_name(high), high_value))
lines += ["}", "", "-- Guide quests with no kill, item or exploration objective.", "addon.QUEST_DELIVERIES = {"]
for start in range(0, len(deliveries), 12):
    lines.append("	" + " ".join("[%d] = true," % quest for quest in deliveries[start:start + 12]))
lines += ["}", "", "-- Quests ready to hand in as soon as they are taken that wait for their level in the log: deliveries taken or",
          "-- handed in among creatures well above their minimum level, and quests carrying an item their giver hands over.",
          "addon.QUEST_WAIT_TO_HAND_IN = {"]
ids = sorted(hand_in_waits)
for start in range(0, len(ids), 12):
    lines.append("	" + " ".join("[%d] = true," % quest for quest in ids[start:start + 12]))

# Guide quests that need a profession or skill: Liquid Stone (Alchemy) sent a hunter without it to Lucien
# Tosselwrench. The names are the client's skill names (SkillLine.dbc).
skill_rows, skill_string = server._read_dbc("SkillLine.dbc")
skill_names = {struct.unpack_from("<I", row, 0)[0]: skill_string(struct.unpack_from("<I", row, 3 * 4)[0])
               for row in skill_rows}
quest_skills = {int(row["ID"]): (skill_names[int(row["RequiredSkillID"])], int(row.get("RequiredSkillPoints") or 0))
                for row in server.rows("quest_template_addon")
                if int(row["ID"]) in quests and int(row.get("RequiredSkillID") or 0) in skill_names}
lines += ["}", "", "-- Guide quest = {skill it needs, at least this rank}.", "addon.QUEST_SKILLS = {"]
for quest in sorted(quest_skills):
    lines.append('	[%d] = {"%s", %d},' % (quest, quest_skills[quest][0], quest_skills[quest][1]))

# What the server needs before it offers a guide quest (ServerData.quest_prerequisites, plus the conditions
# table): FinalizeGuides adds what a task leaves out, so the guide does not offer A Cold Front Approaches
# before Into The Wild Green Yonder. One condition group is required; several one-quest groups are "any of".
# Other condition shapes are left out rather than guessed.
links = {int(row["ID"]): row for row in server.rows("quest_template_addon")}
conditions = server.quest_conditions()
prerequisites = {}
for quest in sorted(quests):
    required, any_of, active = (list(group) for group in server.quest_prerequisites(links, quest))
    groups = conditions.get(quest, [])
    if len(groups) == 1:
        required += sorted(groups[0] - set(required))
    elif groups and all(len(group) == 1 for group in groups) and not any_of:
        any_of = sorted({next(iter(group)) for group in groups})
        if len(any_of) == 1:
            required, any_of = required + [q for q in any_of if q not in required], []
    if required or any_of or active:
        prerequisites[quest] = (required, any_of, active)


def lua_list(values):
    return "{%s}" % ", ".join(map(str, values))


lines += ["}", "", "-- Guide quest = {required, any of, active parent} quests the server needs before offering it.",
          "addon.QUEST_PREREQUISITES = {"]
for quest, (required, any_of, active) in prerequisites.items():
    lines.append("	[%d] = {%s, %s, %s}," % (quest, lua_list(required), lua_list(any_of), lua_list(active)))

# The XP a guide quest gives at its own level: QuestXP.dbc's Exp[RewardXPDifficulty] for the quest's level. The
# server (Quest::XPValue) scales it by how far the quest is below the player and rounds it; QuestState.getQuestXP
# does the same. Quests scaling with the player (level -1) are left out.
xp_rows, _ = server._read_dbc("QuestXP.dbc")
xp_table = {}
for row in xp_rows:
    fields = struct.unpack_from("<11I", row, 0)
    xp_table[fields[0]] = fields[1:]
quest_xp, group_sizes = {}, {}
for row in server.rows("quest_template"):
    quest = int(row["ID"])
    if quest not in quests:
        continue
    level, difficulty = int(row["QuestLevel"]), int(row.get("RewardXPDifficulty") or 0)
    if level > 0 and 0 < difficulty < 10 and level in xp_table and xp_table[level][difficulty]:
        quest_xp[quest] = xp_table[level][difficulty]
    if int(row.get("SuggestedGroupNum") or 0) > 1:
        group_sizes[quest] = int(row["SuggestedGroupNum"])
lines += ["}", "", "-- Guide quest = the XP it gives at its own level (before the server scales it for the player).",
          "addon.QUEST_XP = {"]
ids = sorted(quest_xp)
for start in range(0, len(ids), 8):
    lines.append("	" + " ".join("[%d] = %d," % (quest, quest_xp[quest]) for quest in ids[start:start + 8]))
# Repeatable quests (quest_template_addon.SpecialFlags 1) never reach the server's list of completed quests, so the
# guide counts them done once handed in (task.completeOnce, set by FinalizeGuides): Rage of Ages, Blasted Lands.
repeatable = sorted(int(row["ID"]) for row in server.rows("quest_template_addon")
                    if int(row["ID"]) in quests and int(row.get("SpecialFlags") or 0) & 1)
lines += ["}", "", "-- Guide quests the server lets the player repeat.", "addon.QUEST_REPEATABLE = {"]
for start in range(0, len(repeatable), 12):
    lines.append("	" + " ".join("[%d] = true," % quest for quest in repeatable[start:start + 12]))
# The highest level a guide quest can be taken at (quest_template_addon.MaxLevel): the quest pack's Witherbark Cruelty
# stops at 49, and the arrow sent a level 51 to its giver for a grey "!" that would not open.
max_levels = {int(row["ID"]): int(row["MaxLevel"]) for row in server.rows("quest_template_addon")
              if int(row["ID"]) in quests and int(row.get("MaxLevel") or 0) > 0}
for spec_path in sys.argv[3:]:
    for quest in runpy.run_path(spec_path)["QUESTS"]:
        if quest["id"] in quests:
            max_levels.setdefault(quest["id"], quest["max"])
# The same quest from several givers: one title and one reward item (Argent Dawn Commission is 5401 at Chillwind
# Camp, 5405 at The Bulwark and 5503 at Light's Hope, all for the commission). Done one, the others are not wanted:
# with 5401 done, the arrow went 4000 yards to Light's Hope for 5503.
same_quest = {}
for row in server.rows("quest_template"):
    if int(row["ID"]) in quests and int(row.get("RewardItem1") or 0):
        same_quest.setdefault((row["LogTitle"], int(row["RewardItem1"])), []).append(int(row["ID"]))
# Not a chain of the same name: Signal for Pickup 3483 needs 3451 done first.
def chained(first, second):
    return any(other in sum((list(part) for part in prerequisites.get(quest, ((), (), ()))), [])
               for quest, other in ((first, second), (second, first)))
alternatives = {}
for group in same_quest.values():
    for quest in group:
        others = sorted(other for other in group if other != quest and not chained(quest, other))
        if others:
            alternatives[quest] = others
# NPCs mod-individual-progression shows only in some progression stages (creature ScriptName npc_ipp_*, from
# IndividualProgressionAwareness.cpp): name = {first stage it is seen in, first stage it is gone again}. Jessica
# Chambers, Light's Hope Chapel's innkeeper, is npc_ipp_naxx40: seen from stage 6 (after Ahn'Qiraj).
IPP_STAGES = {"npc_ipp_preaq": (3, 99), "npc_ipp_we": (3, 4), "npc_ipp_aq": (5, 99), "npc_ipp_aqwewar": (3, 5),
              "npc_ipp_aqwar": (4, 5), "npc_ipp_si": (6, 7), "npc_ipp_pre_naxx40": (0, 6), "npc_ipp_naxx40": (6, 99),
              "npc_ipp_pre_tbc": (0, 8), "npc_ipp_tbc": (8, 99), "npc_ipp_tbc_pre_t3": (0, 10), "npc_ipp_tbc_t3": (10, 99),
              "npc_ipp_tbc_t4": (12, 99), "npc_ipp_pre_wotlk": (0, 13), "npc_ipp_wotlk": (13, 99),
              "npc_ipp_wotlk_ulduar": (14, 99), "npc_ipp_wotlk_totc": (15, 99), "npc_ipp_wotlk_icc": (16, 99),
              "npc_ipp_ds2": (3, 99), "npc_ipp_zg": (3, 99)}
creature_names = {int(row["entry"]): row["name"].strip("'").replace("\'", "'") for row in server.rows("creature_template")}
progression_npcs = {}
for row in server.rows("creature_template"):
    window = IPP_STAGES.get(row.get("ScriptName", "").strip("'"))
    if window:
        progression_npcs[creature_names[int(row["entry"])]] = window
for row in server.rows("creature"):
    window = IPP_STAGES.get((row.get("ScriptName") or "").strip("'"))
    entry = int(row.get("id1") or row.get("id") or 0)
    if window and entry in creature_names:
        progression_npcs.setdefault(creature_names[entry], window)
# A name some spawn shows to everyone (another entry of the same NPC, or a spawn without the script) is not hidden.
template_scripts = {int(row["entry"]): row.get("ScriptName", "").strip("'") for row in server.rows("creature_template")}
for row in server.rows("creature"):
    entry = int(row.get("id1") or row.get("id") or 0)
    scripted = IPP_STAGES.get((row.get("ScriptName") or "").strip("'")) or IPP_STAGES.get(template_scripts.get(entry, ""))
    if not scripted and creature_names.get(entry) in progression_npcs:
        del progression_npcs[creature_names[entry]]
lines += ["}", "", "-- NPC name = {first progression stage it is seen in, first stage it is gone} (mod-individual-progression).",
          "addon.PROGRESSION_NPCS = {"]
for name in sorted(progression_npcs):
    lines.append('	["%s"] = {%d, %d},' % (name.replace('"', '\\"'), *progression_npcs[name]))
lines += ["}", "", "-- Guide quest = the other guide quests that are the same quest (title and reward item).",
          "addon.QUEST_ALTERNATIVES = {"]
for quest in sorted(alternatives):
    lines.append("	[%d] = {%s}," % (quest, ", ".join(map(str, alternatives[quest]))))
lines += ["}", "", "-- Guide quest = the highest level it can be taken at (quest_template_addon.MaxLevel).",
          "addon.QUEST_MAX_LEVELS = {"]
ids = sorted(max_levels)
for start in range(0, len(ids), 12):
    lines.append("	" + " ".join("[%d] = %d," % (quest, max_levels[quest]) for quest in ids[start:start + 12]))
lines += ["}", "", "-- Guide quest = the players it suggests (quest_template.SuggestedGroupNum, above 1).",
          "addon.QUEST_GROUP_SIZE = {"]
ids = sorted(group_sizes)
for start in range(0, len(ids), 12):
    lines.append("	" + " ".join("[%d] = %d," % (quest, group_sizes[quest]) for quest in ids[start:start + 12]))
# The continent a guide quest's objectives are on, when it is not the giver's: A Little Slime Goes a Long Way is
# given in Ironforge, but its jars are filled on oozes in Felwood, and the Eastern Kingdoms guide sent a hunter to it.
# Objectives are the kill and use targets, the creatures and chests that drop or sell a required item, and the creatures an
# item's spell must target to make a required item (Spell.dbc effect 24, conditions type 31: Filling Empty Jar on a
# Cursed Ooze). Only quests with every objective found, all on one continent, are listed.
spell_rows, _ = server._read_dbc("Spell.dbc")
creating_spells = {}  # spell: items it creates
for row in spell_rows:
    fields = struct.unpack_from("<%dI" % (len(row) // 4), row)
    made = {fields[107 + i] for i in range(3) if fields[71 + i] == 24 and fields[107 + i]}
    if made:
        creating_spells[fields[0]] = made
spell_targets = {}  # spell: (kind, entry) it must target
for row in server.rows("conditions"):
    if int(row["SourceTypeOrReferenceId"]) in (13, 17) and int(row["ConditionTypeOrReference"]) == 31 \
            and int(row["ConditionValue1"]) in (3, 5) and int(row["ConditionValue2"]):
        kind = "creature" if int(row["ConditionValue1"]) == 3 else "gameobject"
        spell_targets.setdefault(int(row["SourceEntry"]), set()).add((kind, int(row["ConditionValue2"])))
made_by_targets = {}  # item: what is targeted to make it, or the vendors that sell it (The Third Fleet's mead)
for row in server.rows("npc_vendor"):
    made_by_targets.setdefault(int(row["item"]), set()).add(("creature", int(row["entry"])))
for row in server.rows("item_template"):
    for i in range(1, 6):
        spell = int(row["spellid_%d" % i] or 0)
        for item in creating_spells.get(spell, ()):
            made_by_targets.setdefault(item, set()).update(spell_targets.get(spell, ()))
quest_objectives = {}
for row in server.rows("quest_template"):
    quest = int(row["ID"])
    if quest not in quests:
        continue
    found = []
    for i in range(1, 5):
        entry = int(row["RequiredNpcOrGo%d" % i])
        if entry:
            found.append({("creature" if entry > 0 else "gameobject", abs(entry))})
    for i in range(1, 7):
        item = int(row["RequiredItemId%d" % i])
        if item and item != int(row["StartItem"]):
            found.append(set(item_sources.get(item, ())) | made_by_targets.get(item, set()))
    if found:
        quest_objectives[quest] = found
objective_keys = {key for found in quest_objectives.values() for keys in found for key in keys}
objective_givers = server.quest_givers(set(quest_objectives))
objective_keys |= {key for key in (found[0] for found in objective_givers["pickup"].values() if found)}
objective_spawns = server.spawns(objective_keys)
CONTINENT_INDEXES = {0: 2, 1: 1}  # map id: the guide's continent number (Eastern Kingdoms 2, Kalimdor 1)


def spawn_continents(keys):
    return {CONTINENT_INDEXES[place[0]] for key in keys for place in objective_spawns.get(key, ())
            if place[0] in CONTINENT_INDEXES}


objective_continents = {}
for quest, found in quest_objectives.items():
    per_objective = [spawn_continents(keys) for keys in found]
    if not all(per_objective):
        continue
    continents = set.union(*per_objective)
    giver = (objective_givers["pickup"].get(quest) or [None])[0]
    if len(continents) == 1 and giver and spawn_continents([giver]) and continents != spawn_continents([giver]):
        objective_continents[quest] = next(iter(continents))
lines += ["}", "", "-- Guide quest = the level of the creatures it fights, where well above the quest's own level.",
          "addon.QUEST_FIGHT_LEVELS = {"]
ids = sorted(fight_levels)
for start in range(0, len(ids), 12):
    lines.append("	" + " ".join("[%d] = %d," % (quest, fight_levels[quest]) for quest in ids[start:start + 12]))
print("fight levels: %d quests" % len(fight_levels), file=sys.stderr)
lines += ["}", "", "-- Guide quest = the continent its objectives are on (1 Kalimdor, 2 Eastern Kingdoms), when its giver is on",
          "-- the other one.", "addon.QUEST_OBJECTIVE_CONTINENTS = {"]
ids = sorted(objective_continents)
for start in range(0, len(ids), 12):
    lines.append("	" + " ".join("[%d] = %d," % (quest, objective_continents[quest]) for quest in ids[start:start + 12]))
# Items a quest asks for that a profession makes and nothing else gives well: no vendor, no object, and no creature
# but rares and one-off spawns (Mithril Casing for Chasing A-Me 01: Engineering, else 7:XT or Clunk at 4%). The guide
# says to buy or make one instead of sending the arrow after the rare.
quest_items = {}
for row in server.rows("quest_template"):
    quest = int(row["ID"])
    if quest in quests:
        for i in range(1, 7):
            item = int(row["RequiredItemId%d" % i] or 0)
            if item:
                quest_items.setdefault(item, set()).add(quest)
made_by = server.profession_made(set(quest_items))
sold = {int(row["item"]) for row in server.rows("npc_vendor")}
made_sources = server.item_sources(set(made_by))
creature_ranks = {int(row["entry"]): int(row["rank"]) for row in server.rows("creature_template")}
made_spawns = server.spawns({source for found in made_sources.values() for source in found if source[0] == "creature"})
item_names = {int(row["entry"]): row["name"].strip("'").replace("\\'", "'") for row in server.rows("item_template")
              if int(row["entry"]) in made_by}


def reliable_source(source):
    if source[0] != "creature":
        return True
    places = [p for p in made_spawns.get(source, ()) if p[0] in (0, 1, 530, 571)]
    return creature_ranks.get(source[1], 0) not in (2, 4) and len(places) >= 3


crafted = {}
for item, profession in made_by.items():
    if item not in sold and not any(reliable_source(s) for s in made_sources.get(item, ())):
        for quest in quest_items[item]:
            crafted.setdefault(quest, []).append((item, item_names.get(item, "?"), profession))
lines += ["}", "", "-- Guide quest = {{item, its name, the profession making it}} for items only a profession gives well.",
          "addon.QUEST_CRAFTED_ITEMS = {"]
for quest in sorted(crafted):
    lines.append("	[%d] = {%s}," % (quest, ", ".join('{%d, "%s", "%s"}' % (item, name.replace('"', '\\"'), profession)
                                                    for item, name, profession in sorted(crafted[quest]))))
print("crafted quest items: %d quests" % len(crafted), file=sys.stderr)
# Quests whose reward teaches spells (RewardSpell with Spell.dbc effect 36), and the quests of the chain before them:
# a character that knows those spells already has no use for the chain. A level 24 hunter from playerbots, with a
# pet and Tame Beast, was told to take Taming the Beast from Dazalar.
# Class quests only: there the spell is the point. Badlands Reagent Run teaches a recipe too, but is done for its XP.
class_quests = {int(row["ID"]) for row in server.rows("quest_template_addon") if int(row["AllowableClasses"] or 0)}
reward_spells = {int(row["ID"]): int(row["RewardSpell"] or 0) for row in server.rows("quest_template")
                 if int(row["ID"]) in quests and int(row["ID"]) in class_quests and int(row["RewardSpell"] or 0)}
taught = server.learned_spells(set(reward_spells.values()))
previous_quest = {int(row["ID"]): int(row["PrevQuestID"] or 0) for row in server.rows("quest_template_addon")}
learned = {quest: taught[spell] for quest, spell in reward_spells.items() if spell in taught}
for quest in sorted(learned):
    step = previous_quest.get(quest, 0)
    while step and step in quests and step not in learned:
        learned[step] = learned[quest]
        step = previous_quest.get(step, 0)
# Questie's nextQuestInChain (field 22): "if this quest is active or finished, the current quest is not available
# anymore". Ziz Fizziks (1483) leads to Super Reaper 6000 (1093), which the server lets anyone take without it: with
# the chain done the arrow still sent the player to Ratchet for Ziz Fizziks. Deliveries only (no objectives): a quest
# to kill or collect something is worth doing on its own, while a walk to the next giver has no point once the
# chain is past it.
delivery_set = set(deliveries)
questie_root = os.environ.get("QUESTIE_ROOT", r"C:\Games\World of Warcraft Min Server\Interface\AddOns\QuestieAzeroth")
next_in_chain = {}
questie_db = os.path.join(questie_root, "Database", "Wotlk", "wotlkQuestDB.lua")
if os.path.isfile(questie_db):
    dumped = subprocess.run(["lua", "-e", r'''
local db = {}
QuestieLoader = {ImportModule = function() return db end}
assert(loadfile(os.getenv("AQ_QUESTIE_DB")))()
for id, quest in pairs(assert((loadstring or load)(db.questData))()) do
	if type(quest[22]) == "number" and quest[22] > 0 then print(id, quest[22]) end
end'''], capture_output=True, text=True, check=True,
                            env=dict(os.environ, AQ_QUESTIE_DB=questie_db)).stdout
    for line in dumped.split("\n"):
        if line.strip():
            quest, following = map(int, line.split())
            if quest in delivery_set and following in quests and following != quest:
                next_in_chain[quest] = following
else:
    print("Questie not found at %s: no QUEST_NEXT_IN_CHAIN" % questie_root, file=sys.stderr)
lines += ["}", "", "-- Guide delivery = the guide quest after it in Questie's chain (nextQuestInChain): taken or done, it closes this one.",
          "addon.QUEST_NEXT_IN_CHAIN = {"]
ids = sorted(next_in_chain)
for start in range(0, len(ids), 12):
    lines.append("	" + " ".join("[%d] = %d," % (quest, next_in_chain[quest]) for quest in ids[start:start + 12]))
print("next quest in chain: %d quests" % len(next_in_chain), file=sys.stderr)
lines += ["}", "", "-- Guide quest = the spells it or a later quest of its chain teaches (all known: nothing left to learn).",
          "addon.QUEST_LEARNED_SPELLS = {"]
for quest in sorted(learned):
    lines.append("	[%d] = {%s}," % (quest, ", ".join(map(str, learned[quest]))))
print("quests teaching spells: %d" % len(learned), file=sys.stderr)
objective_places, route_notes, preparations = objective_spots.generate(server)
lines += objective_spots.lua_lines(objective_places)
lines += objective_spots.route_lua_lines(route_notes)
lines += objective_spots.preparation_lua_lines(preparations)
lines += ["}", ""]
with open("QuestLevels.lua", "w", encoding="utf-8", newline="\n") as handle:
    handle.write("\n".join(lines))
print("Wrote QuestLevels.lua: %d quests (%d guide quests not on the server)" % (len(levels), len(quests - set(levels))),
      file=sys.stderr)
