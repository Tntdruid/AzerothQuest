-- Target database: acore_world
--
-- In Dreams (5944, Western Plaguelands) completes when Grand Inquisitor Isillien dies, also without Tirion Fordring.
--
-- At the end of Taelan Fordring's escort Isillien (1840) kills Taelan, fights the players, and only 25 seconds later
-- summons Lord Tirion Fordring (12126, timed action list 184000, id 27). Tirion fights Isillien and, once he is dead,
-- gives the quest credit (timed action list 1212601, id 10). A group that kills Isillien within those 25 seconds,
-- as a player with playerbots does, ends the action list with him: Tirion never comes and the quest never
-- completes. Isillien now gives the same credit (players within 50 yards) when he dies. With Tirion there the
-- credit comes twice, which does no harm. The quest is handed in to Tirion Fordring at his hut in Eastern
-- Plaguelands as before.
--
-- Safe to run twice. Restart the worldserver afterwards (or .reload smart_scripts).

DELETE FROM `smart_scripts` WHERE `entryorguid` = 1840 AND `source_type` = 0 AND `id` = 5;
INSERT INTO `smart_scripts` (`entryorguid`, `source_type`, `id`, `link`, `event_type`, `event_phase_mask`,
    `event_chance`, `event_flags`, `event_param1`, `event_param2`, `event_param3`, `event_param4`, `event_param5`,
    `event_param6`, `action_type`, `action_param1`, `action_param2`, `action_param3`, `action_param4`,
    `action_param5`, `action_param6`, `target_type`, `target_param1`, `target_param2`, `target_param3`,
    `target_param4`, `target_x`, `target_y`, `target_z`, `target_o`, `comment`) VALUES
(1840, 0, 5, 0, 6, 0, 100, 0, 0, 0, 0, 0, 0, 0, 15, 5944, 0, 0, 0, 0, 0, 18, 50, 0, 0, 0, 0, 0, 0, 0,
 'Grand Inquisitor Isillien - On death - Players in 50 yards: Call quest In Dreams (5944) group event happened');

-- Revert:
-- DELETE FROM `smart_scripts` WHERE `entryorguid` = 1840 AND `source_type` = 0 AND `id` = 5;
