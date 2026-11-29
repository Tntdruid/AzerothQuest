-- Target database: acore_world
--
-- Blasted Lands reagents for Bloodmage Drazial's and Bloodmage Lynnore's quests (Snickerfang Jowls, A Boar's
-- Vitality, The Decisive Striker, The Basilisk's Bite, Vulture's Vigor and their pairs, 2581-2586 and 2601-2604):
-- Snickerfang Jowl, Blasted Boar Lung, Scorpok Pincer, Basilisk Brain and Vulture Gizzard.
--
-- They are quest items already (class 12), but each drop is one item for the whole group: in a party of five
-- (the player and four playerbots, all on the same quests) everyone needs their own, so it took five times the
-- kills. Two hours for one quest; Ashmane Boars gave a lung in 3 of 17 kills.
--
-- 1. QuestRequired = 1: the items only drop for players with a quest that needs them.
-- 2. ITEM_FLAG_MULTI_DROP (0x800): looting one does not take it from the others, so each group member with the
--    quest gets their own from the same kill. This is the change that counts.
-- 3. bonding = 4 (quest item): the tooltip says "Quest Item", as it did not. They can no longer be traded or sold.
--
-- Note: a quest-required item stops dropping once the quests in your log have all they need. Take the quests you
-- want to turn in before farming.
--
-- Safe to run twice. Restart the worldserver afterwards (item_template is not reloaded by .reload).

UPDATE `creature_loot_template`
SET `QuestRequired` = 1
WHERE `Item` IN (8391, 8392, 8393, 8394, 8396) AND `Reference` = 0;

UPDATE `item_template`
SET `Flags` = `Flags` | 0x800, `bonding` = 4
WHERE `entry` IN (8391, 8392, 8393, 8394, 8396);

-- Revert:
-- UPDATE `creature_loot_template` SET `QuestRequired` = 0
-- WHERE `Item` IN (8391, 8392, 8393, 8394, 8396) AND `Reference` = 0;
-- UPDATE `item_template` SET `Flags` = `Flags` & ~0x800, `bonding` = 0 WHERE `entry` IN (8391, 8392, 8393, 8394, 8396);
