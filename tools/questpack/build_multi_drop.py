"""Build the SQL that lets every group member loot their own quest items from a kill.

A quest item dropped by a creature is looted once for the whole group unless it has ITEM_FLAG_MULTI_DROP (0x800):
in a party of five (the player and four playerbots, all on the same quests) it takes five times the kills. Of the
quest items the guide's quests need several of, 296 of 305 dropped once per kill. This sets, for every quest item
(class 12) a quest requires (quest_template.RequiredItemId1-6) and a creature drops:
1. ITEM_FLAG_MULTI_DROP on the item, where it is missing;
2. QuestRequired = 1 on its creature loot rows, so it only drops for players whose quest still needs it; not for an
   item that starts a quest (Margol's Horn), or that a repeatable quest trades in (Minion's Scourgestones), which drop
   before the quest is in the log, nor for one only a quest that is never in the log asks for (QuestType 0).
Other items quests ask for (Runecloth, gems, ore) are left alone: they are loot for everyone.

The SQL lists the items and loot rows it changes, so its revert block puts back exactly what was there. Run after a
fresh export of the live database; the user applies the SQL and restarts the worldserver.

Usage (from the AzerothQuest root):
    python -I tools/questpack/build_multi_drop.py <azerothcore root> <dbc dir> sql/<date>_quest_items_multi_drop.sql
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "guides"))
from azerothcore_data import ServerData  # noqa: E402

MULTI_DROP = 0x800


def chunks(values, size=20):
    values = sorted(values)
    return [values[i:i + size] for i in range(0, len(values), size)]


def in_list(column, values):
    return "`%s` IN (%s)" % (column, ",\n\t".join(", ".join(map(str, chunk)) for chunk in chunks(values)))


def main():
    server = ServerData(sys.argv[1], sys.argv[2])
    # Repeatable quests (quest_template_addon.SpecialFlags 1) trade in what was gathered before taking them
    # (Minion's Scourgestones, Deadwood Headdress Feathers): QuestRequired would stop those items dropping.
    repeatable = {int(row["ID"]) for row in server.rows("quest_template_addon") if int(row.get("SpecialFlags") or 0) & 1}
    required, traded = set(), set()
    for row in server.rows("quest_template"):
        wanted = {int(row["RequiredItemId%d" % i]) for i in range(1, 7) if int(row["RequiredItemId%d" % i])}
        required |= wanted
        # QuestType 0 quests are never in the log: their giver only asks for the items (Locked Away's cabinet and
        # the Dalson Cabinet Key), so QuestRequired would stop those items dropping, as it did for the key.
        if int(row["ID"]) in repeatable or not int(row.get("QuestType") or 0):
            traded |= wanted
    items = {int(row["entry"]): row for row in server.rows("item_template")
             if int(row["entry"]) in required and int(row["class"]) == 12}
    loot = [row for row in server.rows("creature_loot_template")
            if int(row["Item"]) in items and int(row.get("Reference", 0) or 0) == 0]
    dropped = {int(row["Item"]) for row in loot}
    flag_items = {item for item in dropped if not int(items[item]["Flags"]) & MULTI_DROP}
    # An item that starts a quest (Margol's Horn) drops before the quest is in the log: QuestRequired would stop it.
    starters = {item for item in dropped if int(items[item].get("startquest") or 0)} | traded
    loot_rows = {(int(row["Entry"]), int(row["Item"])) for row in loot
                 if not int(row["QuestRequired"]) and int(row["Item"]) not in starters}
    loot_items = {item for _, item in loot_rows}

    out = ["-- Target database: acore_world", "--",
           "-- Quest items for every group member: each one with the quest loots their own from a kill.",
           "--",
           "-- A quest item dropped by a creature was looted once for the whole group: in a party of five (the player and",
           "-- four playerbots, all on the same quests) it took five times the kills. For every quest item (class 12) a",
           "-- quest requires and a creature drops (built by tools/questpack/build_multi_drop.py from the live export):",
           "-- 1. ITEM_FLAG_MULTI_DROP (0x800) on %d items: each group member with the quest loots their own." % len(flag_items),
           "-- 2. QuestRequired = 1 on %d creature loot rows: it only drops for players whose quest still needs it. Not for" % len(loot_rows),
           "--    items that start a quest (Margol's Horn) or that repeatable quests trade in (Minion's Scourgestones):",
           "--    they drop before the quest is in the log.",
           "-- Items quests ask for that are not quest items (Runecloth, gems, ore) are left alone.",
           "--",
           "-- Note: a quest-required item stops dropping once the quests in your log have all they need.",
           "--", "-- Safe to run twice. Restart the worldserver afterwards (item_template is not reloaded by .reload).", ""]
    if flag_items:
        out += ["UPDATE `item_template` SET `Flags` = `Flags` | 0x800", "WHERE " + in_list("entry", flag_items) + ";", ""]
    if loot_rows:
        out += ["UPDATE `creature_loot_template` SET `QuestRequired` = 1", "WHERE `Reference` = 0 AND ("]
        by_item = {}
        for entry, item in loot_rows:
            by_item.setdefault(item, set()).add(entry)
        conditions = ["\t(`Item` = %d AND %s)" % (item, in_list("Entry", entries)) for item, entries in sorted(by_item.items())]
        out += [" OR\n".join(conditions), ");", ""]
    out += ["-- Revert:"]
    if flag_items:
        out += ["-- UPDATE `item_template` SET `Flags` = `Flags` & ~0x800",
                "-- WHERE " + in_list("entry", flag_items).replace("\n", "\n-- ") + ";"]
    if loot_rows:
        out += ["-- UPDATE `creature_loot_template` SET `QuestRequired` = 0", "-- WHERE `Reference` = 0 AND ("]
        out += ["-- " + line for line in " OR\n".join(conditions).split("\n")]
        out += ["-- );"]
    with open(sys.argv[3], "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(out) + "\n")
    print("Wrote %s: %d items get MULTI_DROP, %d loot rows QuestRequired (%d quest items dropped by creatures)"
          % (sys.argv[3], len(flag_items), len(loot_rows), len(dropped)), file=sys.stderr)


if __name__ == "__main__":
    main()
