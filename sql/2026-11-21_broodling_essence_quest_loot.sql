-- Target database: acore_world
--
-- Broodling Essence (4726, Burning Steppes): Tinkee Steamboil's Draco-Incarcinatrix 900 must hit a living Black,
-- Scalding or Flamescale Broodling, which then leaves one Broodling Essence when it dies (smart_scripts: phase 1 on the spell hit,
-- 'Create Broodling Essence' on death). In a party of five (the player and four playerbots, all on the quest) the
-- bots kill the broodlings before the device is used, and each one gives a single essence for the whole group.
--
-- Broodling Essence becomes a quest drop of the three broodlings as well, like the Blasted Lands reagents
-- (2026-11-17_blasted_lands_reagents_quest_loot.sql):
-- 1. creature_loot_template, QuestRequired = 1, 50 %: it only drops for players whose quest still needs it.
-- 2. ITEM_FLAG_MULTI_DROP (0x800): each group member with the quest loots their own from the same kill.
-- The Draco-Incarcinatrix 900 still works as before. It is a quest item already (class 12, bonding 4).
--
-- Safe to run twice. Restart the worldserver afterwards (item_template is not reloaded by .reload).

DELETE FROM `creature_loot_template` WHERE `Item` = 12283 AND `Entry` IN (7047, 7048, 7049);
INSERT INTO `creature_loot_template` (`Entry`, `Item`, `Reference`, `Chance`, `QuestRequired`, `LootMode`, `GroupId`,
	`MinCount`, `MaxCount`, `Comment`) VALUES
(7047, 12283, 0, 50, 1, 1, 0, 1, 1, 'Black Broodling - Broodling Essence (AzerothQuest)'),
(7048, 12283, 0, 50, 1, 1, 0, 1, 1, 'Scalding Broodling - Broodling Essence (AzerothQuest)'),
(7049, 12283, 0, 50, 1, 1, 0, 1, 1, 'Flamescale Broodling - Broodling Essence (AzerothQuest)');

UPDATE `item_template`
SET `Flags` = `Flags` | 0x800
WHERE `entry` = 12283;

-- Revert:
-- DELETE FROM `creature_loot_template` WHERE `Item` = 12283 AND `Entry` IN (7047, 7048, 7049);
-- UPDATE `item_template` SET `Flags` = `Flags` & ~0x800 WHERE `entry` = 12283;
