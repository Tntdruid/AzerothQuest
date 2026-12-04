-- Target database: acore_world
--
-- AzerothQuest quest pack: Ashenvale for the Alliance, levels 21-27.
--
-- 5 quests for the Alliance from Astranaar, for the gap at levels 22-24: the Thistlefur furbolgs, Ghostpaw
-- Howlers, Felslayers, Shadethicket Wood Shapers and Wildthorn Venomspitters.
--
-- Built by tools/questpack/build_quest_pack.py: QuestLevel -1 with XP and money by the player's level,
-- MinLevel and MaxLevel within the zone's levels, quest-required multi-drop quest items copied from
-- Blasted Boar Lung with an existing display ID. Quests 900106-900110, items 900033-900034.
--
-- Safe to run twice. Restart the worldserver afterwards and delete the client's Cache folder.

-- ---------------------------------------------------------------- items
DELETE FROM `item_template` WHERE `entry` BETWEEN 900033 AND 900034;
DROP TEMPORARY TABLE IF EXISTS `aq_item`;
CREATE TEMPORARY TABLE `aq_item` SELECT * FROM `item_template` WHERE `entry` = 8392;  -- Blasted Boar Lung
UPDATE `aq_item` SET `entry` = 900033, `name` = 'Ghostpaw Claw', `displayid` = 6669, `description` = 'Pale, and cold to the touch.' WHERE `entry` = 8392;
INSERT INTO `item_template` SELECT * FROM `aq_item`;
UPDATE `aq_item` SET `entry` = 900034, `name` = 'Venomspitter Gland', `displayid` = 6693, `description` = 'Handle with gloves. Thick gloves.' WHERE `entry` = 900033;
INSERT INTO `item_template` SELECT * FROM `aq_item`;
DROP TEMPORARY TABLE `aq_item`;
UPDATE `item_template` SET `class` = 12, `subclass` = 0, `Quality` = 1, `bonding` = 4, `stackable` = 20,
	`maxcount` = 0, `Flags` = 0x800, `BuyPrice` = 0, `SellPrice` = 0, `startquest` = 0
WHERE `entry` BETWEEN 900033 AND 900034;

-- ---------------------------------------------------------------- loot (quest required)
DELETE FROM `creature_loot_template` WHERE `Item` BETWEEN 900033 AND 900034;
INSERT INTO `creature_loot_template` (`Entry`, `Item`, `Reference`, `Chance`, `QuestRequired`, `LootMode`, `GroupId`, `MinCount`, `MaxCount`, `Comment`) VALUES
(3824, 900033, 0, 55, 1, 1, 0, 1, 1, 'Ghostpaw Howler - Ghostpaw Claw (AzerothQuest pack)'),
(3820, 900034, 0, 50, 1, 1, 0, 1, 1, 'Wildthorn Venomspitter - Venomspitter Gland (AzerothQuest pack)');

-- ---------------------------------------------------------------- quests
DELETE FROM `quest_template` WHERE `ID` BETWEEN 900106 AND 900110;
INSERT INTO `quest_template` (`ID`, `QuestType`, `QuestLevel`, `MinLevel`, `QuestSortID`, `QuestInfoID`, `SuggestedGroupNum`,
	`RewardXPDifficulty`, `RewardMoney`, `RewardMoneyDifficulty`, `Flags`, `AllowableRaces`,
	`LogTitle`, `LogDescription`, `QuestDescription`, `AreaDescription`, `QuestCompletionLog`,
	`RequiredNpcOrGo1`, `RequiredNpcOrGo2`, `RequiredNpcOrGoCount1`, `RequiredNpcOrGoCount2`,
	`RequiredItemId1`, `RequiredItemCount1`, `VerifiedBuild`) VALUES
(900106, 2, -1, 21, 331, 0, 0, 5, 0, 5, 8, 1101, 'Thistlefur Shamans',
	'Kill 8 Thistlefur Shamans and 6 Thistlefur Avengers at Thistlefur Village in northern Ashenvale, then return to Sentinel Thenysil in Astranaar.',
	'The Thistlefur furbolgs grow bolder by the day, $N. Their shamans stir the tribe to madness, and their avengers carry it into our forest.$B$BThistlefur Village lies to the north-west, past the river. Silence eight of the shamans and six of the avengers, and the tribe will think twice before it raids our roads again.',
	'', 'Return to Sentinel Thenysil in Astranaar.',
	3924, 3925, 8, 6, 0, 0, 0),
(900107, 2, -1, 21, 331, 0, 0, 5, 0, 5, 8, 1101, 'Howlers in the Night',
	'Bring 8 Ghostpaw Claws from the Ghostpaw Howlers of south-eastern Ashenvale to Shindrell Swiftfire in Astranaar.',
	'Hear that howling at night, $C? The Ghostpaw packs in the south-east have grown, and their howlers lead them closer to our roads every week.$B$BA hunter learns from the claws of what she hunts. Bring me eight claws from the howlers, and our patrols will sleep easier.',
	'', 'Return to Shindrell Swiftfire in Astranaar.',
	0, 0, 0, 0, 900033, 8, 0),
(900108, 2, -1, 22, 331, 0, 0, 5, 0, 5, 8, 1101, 'Felslayers of Ashenvale',
	'Kill 8 Felslayers in Ashenvale, then return to Pelturas Whitemoon in Astranaar.',
	'Demons walk in Ashenvale again, $N. The felslayers that prowl the western woods hunt anything touched by magic, and our druids are not safe from them.$B$BWe cannot let them grow in number. Slay eight of them.',
	'', 'Return to Pelturas Whitemoon in Astranaar.',
	3774, 0, 8, 0, 0, 0, 0),
(900109, 2, -1, 22, 331, 0, 0, 5, 0, 5, 8, 1101, 'Shapers of Shadethicket',
	'Kill 6 Shadethicket Wood Shapers in southern Ashenvale, then return to Raene Wolfrunner in Astranaar.',
	'The elementals of Shadethicket twist the living wood into shapes it was never meant to take, $N. The wood shapers are the worst of them.$B$BThey gather south of Astranaar, near the road to Stonetalon. Six of them, and the trees there can grow straight again.',
	'', 'Return to Raene Wolfrunner in Astranaar.',
	3781, 0, 6, 0, 0, 0, 0),
(900110, 2, -1, 22, 331, 0, 0, 5, 0, 5, 8, 1101, 'Venomspitter Glands',
	'Bring 6 Venomspitter Glands from the Wildthorn Venomspitters of eastern Ashenvale to Faldreas Goeth''Shael in Astranaar.',
	'The venomspitters'' poison eats through leather and bark alike, $N, and I mean to learn its secret before it eats through our sentinels.$B$BThe Wildthorn Venomspitters nest in eastern Ashenvale. Bring me six of their glands, carefully.',
	'', 'Return to Faldreas Goeth''Shael in Astranaar.',
	0, 0, 0, 0, 900034, 6, 0);

DELETE FROM `quest_template_addon` WHERE `ID` BETWEEN 900106 AND 900110;
INSERT INTO `quest_template_addon` (`ID`, `MaxLevel`) VALUES
(900106, 27),
(900107, 27),
(900108, 27),
(900109, 27),
(900110, 28);

DELETE FROM `quest_request_items` WHERE `ID` BETWEEN 900106 AND 900110;
INSERT INTO `quest_request_items` (`ID`, `EmoteOnComplete`, `EmoteOnIncomplete`, `CompletionText`, `VerifiedBuild`) VALUES
(900106, 1, 1, 'Have you been to Thistlefur Village?', 0),
(900107, 1, 1, 'Do you have the claws?', 0),
(900108, 1, 1, 'Are the felslayers dealt with?', 0),
(900109, 1, 1, 'Are the wood shapers gone?', 0),
(900110, 1, 1, 'Have you the glands?', 0);

DELETE FROM `quest_offer_reward` WHERE `ID` BETWEEN 900106 AND 900110;
INSERT INTO `quest_offer_reward` (`ID`, `Emote1`, `RewardText`, `VerifiedBuild`) VALUES
(900106, 1, 'The forest is quieter already. Elune watches over you, $N.', 0),
(900107, 1, 'Fine claws, and fewer howlers. Good hunting, $N.', 0),
(900108, 1, 'Eight fewer demons in our forest. Elune be thanked, and you, $N.', 0),
(900109, 1, 'I can almost hear the trees sigh with relief. Well done.', 0),
(900110, 1, 'Careful now... yes, these will do nicely. My thanks.', 0);

-- ---------------------------------------------------------------- givers
DELETE FROM `creature_queststarter` WHERE `quest` BETWEEN 900106 AND 900110;
INSERT INTO `creature_queststarter` (`id`, `quest`) VALUES
(4079, 900106),
(3845, 900107),
(3894, 900108),
(3691, 900109),
(3996, 900110);
DELETE FROM `creature_questender` WHERE `quest` BETWEEN 900106 AND 900110;
INSERT INTO `creature_questender` (`id`, `quest`) VALUES
(4079, 900106),
(3845, 900107),
(3894, 900108),
(3691, 900109),
(3996, 900110);

-- Revert:
-- DELETE FROM `creature_queststarter` WHERE `quest` BETWEEN 900106 AND 900110;
-- DELETE FROM `creature_questender` WHERE `quest` BETWEEN 900106 AND 900110;
-- DELETE FROM `quest_offer_reward` WHERE `ID` BETWEEN 900106 AND 900110;
-- DELETE FROM `quest_request_items` WHERE `ID` BETWEEN 900106 AND 900110;
-- DELETE FROM `quest_template_addon` WHERE `ID` BETWEEN 900106 AND 900110;
-- DELETE FROM `quest_template` WHERE `ID` BETWEEN 900106 AND 900110;
-- DELETE FROM `creature_loot_template` WHERE `Item` BETWEEN 900033 AND 900034;
-- DELETE FROM `item_template` WHERE `entry` BETWEEN 900033 AND 900034;
