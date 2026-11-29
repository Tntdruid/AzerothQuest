-- Target database: acore_world
--
-- Farmer Dalson drops the Dalson Cabinet Key again (Locked Away, 5060, Western Plaguelands).
--
-- 2026-11-21_quest_items_multi_drop.sql set QuestRequired = 1 on its loot, so the key only dropped for players with
-- a quest that needs it in their log. But Locked Away at the cabinet is never in the log (QuestType 0: the cabinet
-- only asks for the key), so the key never dropped. That file no longer touches it; this puts it back.
--
-- Safe to run twice. Restart the worldserver afterwards.

UPDATE `creature_loot_template` SET `QuestRequired` = 0 WHERE `Item` = 12739 AND `Entry` = 10836 AND `Reference` = 0;

-- Revert:
-- UPDATE `creature_loot_template` SET `QuestRequired` = 1 WHERE `Item` = 12739 AND `Entry` = 10836 AND `Reference` = 0;
