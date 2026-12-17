--
-- Quest Reward Rework (design/features/quest-reward-rework.md)
-- Replaces gear/consumable quest rewards with a choice of profession crates (by quest level band)
-- plus a modest money top-up. Exempt quests keep their original rewards.
--
-- Properties:
--   * Declarative + re-runnable: classification and new values are always computed from the ORIGINAL
--     rewards (custom_quest_reward_backup when a snapshot exists, quest_template otherwise), so running
--     this file twice produces the same result.
--   * Revert-safe: originals are snapshotted once (INSERT IGNORE never overwrites a snapshot).
--   * Per-quest revert: add the quest to custom_quest_reward_exempt (see the design doc snippet); any
--     backed-up quest that classifies as exempt is restored from its snapshot on every run.
--   * Crates: item 100000 + family*10 + tier. Families offered now: 0 Miner, 1 Skinner, 2 Tailor,
--     3 Herbalist, 5 Fisher, 6 Cook (4 Woodcutter withheld until Woodworking is playable).
--

-- Snapshot of original reward columns (one row per transformed quest, never overwritten)
CREATE TABLE IF NOT EXISTS `custom_quest_reward_backup` (
    `QuestID` INT UNSIGNED NOT NULL,
    `RewardItem1` INT UNSIGNED NOT NULL DEFAULT 0,
    `RewardAmount1` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    `RewardItem2` INT UNSIGNED NOT NULL DEFAULT 0,
    `RewardAmount2` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    `RewardItem3` INT UNSIGNED NOT NULL DEFAULT 0,
    `RewardAmount3` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    `RewardItem4` INT UNSIGNED NOT NULL DEFAULT 0,
    `RewardAmount4` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemID1` INT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemQuantity1` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemID2` INT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemQuantity2` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemID3` INT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemQuantity3` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemID4` INT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemQuantity4` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemID5` INT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemQuantity5` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemID6` INT UNSIGNED NOT NULL DEFAULT 0,
    `RewardChoiceItemQuantity6` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    `RewardMoney` INT NOT NULL DEFAULT 0,
    `BackupDate` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`QuestID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Quest Reward Rework: original reward columns for per-quest revert';

-- Curated recipe choices: a transformed quest listed here offers the recipe in choice slot 6
CREATE TABLE IF NOT EXISTS `custom_quest_recipe_choice` (
    `QuestID` INT UNSIGNED NOT NULL,
    `RecipeItemID` INT UNSIGNED NOT NULL,
    `Comment` VARCHAR(255) NOT NULL DEFAULT '',
    PRIMARY KEY (`QuestID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Quest Reward Rework: recipe offered as an alternative crate choice';

-- Manual exempt / revert pin: quests listed here keep (or get restored to) their original rewards
CREATE TABLE IF NOT EXISTS `custom_quest_reward_exempt` (
    `QuestID` INT UNSIGNED NOT NULL,
    `Reason` VARCHAR(255) NOT NULL DEFAULT '',
    PRIMARY KEY (`QuestID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Quest Reward Rework: quests excluded from the transform';

-- Initial recipe seed: one vendor-sold recipe per level band (real items, curated)
DELETE FROM `custom_quest_recipe_choice` WHERE `QuestID` IN (21, 226, 55, 1168, 4132, 9382, 11182);
INSERT INTO `custom_quest_recipe_choice` (`QuestID`, `RecipeItemID`, `Comment`) VALUES
(21, 2889, 'T1 Skirmish at Echo Ridge: Recipe: Beer Basted Boar Ribs (Cooking 10)'),
(226, 2701, 'T2 Wolves at Our Heels: Recipe: Seasoned Wolf Kabob (Cooking 100)'),
(55, 7089, 'T3 Morbent Fel: Pattern: Azure Silk Cloak (Tailoring 175)'),
(1168, 7995, 'T4 Army of the Black Dragon: Plans: Mithril Scale Bracers (Blacksmithing 215)'),
(4132, 15741, 'T5 Operation: Death to Angerforge: Pattern: Stormshroud Pants (Leatherworking 275)'),
(9382, 27691, 'T6 The Fate of the Clefthoof: Recipe: Roasted Clefthoof (Cooking 325)'),
(11182, 43030, 'T7 Root Causes: Recipe: Hearty Rhino (Cooking 400)');

DROP TEMPORARY TABLE IF EXISTS `qrr_orig`, `qrr_reward`, `qrr_ref_item`, `qrr_item`, `qrr_attune`, `qrr_class`;

-- 1) Original rewards per quest (snapshot wins over current values)
CREATE TEMPORARY TABLE `qrr_orig` AS
SELECT `q`.`ID`, `q`.`QuestLevel`, `q`.`QuestType`, `q`.`QuestSortID`, `q`.`QuestInfoID`, `q`.`Flags`, `q`.`StartItem`,
    COALESCE(`b`.`RewardItem1`, `q`.`RewardItem1`) AS `RewardItem1`,
    COALESCE(`b`.`RewardAmount1`, `q`.`RewardAmount1`) AS `RewardAmount1`,
    COALESCE(`b`.`RewardItem2`, `q`.`RewardItem2`) AS `RewardItem2`,
    COALESCE(`b`.`RewardAmount2`, `q`.`RewardAmount2`) AS `RewardAmount2`,
    COALESCE(`b`.`RewardItem3`, `q`.`RewardItem3`) AS `RewardItem3`,
    COALESCE(`b`.`RewardAmount3`, `q`.`RewardAmount3`) AS `RewardAmount3`,
    COALESCE(`b`.`RewardItem4`, `q`.`RewardItem4`) AS `RewardItem4`,
    COALESCE(`b`.`RewardAmount4`, `q`.`RewardAmount4`) AS `RewardAmount4`,
    COALESCE(`b`.`RewardChoiceItemID1`, `q`.`RewardChoiceItemID1`) AS `RewardChoiceItemID1`,
    COALESCE(`b`.`RewardChoiceItemQuantity1`, `q`.`RewardChoiceItemQuantity1`) AS `RewardChoiceItemQuantity1`,
    COALESCE(`b`.`RewardChoiceItemID2`, `q`.`RewardChoiceItemID2`) AS `RewardChoiceItemID2`,
    COALESCE(`b`.`RewardChoiceItemQuantity2`, `q`.`RewardChoiceItemQuantity2`) AS `RewardChoiceItemQuantity2`,
    COALESCE(`b`.`RewardChoiceItemID3`, `q`.`RewardChoiceItemID3`) AS `RewardChoiceItemID3`,
    COALESCE(`b`.`RewardChoiceItemQuantity3`, `q`.`RewardChoiceItemQuantity3`) AS `RewardChoiceItemQuantity3`,
    COALESCE(`b`.`RewardChoiceItemID4`, `q`.`RewardChoiceItemID4`) AS `RewardChoiceItemID4`,
    COALESCE(`b`.`RewardChoiceItemQuantity4`, `q`.`RewardChoiceItemQuantity4`) AS `RewardChoiceItemQuantity4`,
    COALESCE(`b`.`RewardChoiceItemID5`, `q`.`RewardChoiceItemID5`) AS `RewardChoiceItemID5`,
    COALESCE(`b`.`RewardChoiceItemQuantity5`, `q`.`RewardChoiceItemQuantity5`) AS `RewardChoiceItemQuantity5`,
    COALESCE(`b`.`RewardChoiceItemID6`, `q`.`RewardChoiceItemID6`) AS `RewardChoiceItemID6`,
    COALESCE(`b`.`RewardChoiceItemQuantity6`, `q`.`RewardChoiceItemQuantity6`) AS `RewardChoiceItemQuantity6`,
    COALESCE(`b`.`RewardMoney`, `q`.`RewardMoney`) AS `RewardMoney`,
    (`q`.`RequiredNpcOrGo1` <> 0 OR `q`.`RequiredNpcOrGo2` <> 0 OR `q`.`RequiredNpcOrGo3` <> 0 OR `q`.`RequiredNpcOrGo4` <> 0
        OR (`q`.`RequiredItemId1` > 0 AND `q`.`RequiredItemId1` <> `q`.`StartItem`)
        OR (`q`.`RequiredItemId2` > 0 AND `q`.`RequiredItemId2` <> `q`.`StartItem`)
        OR (`q`.`RequiredItemId3` > 0 AND `q`.`RequiredItemId3` <> `q`.`StartItem`)
        OR (`q`.`RequiredItemId4` > 0 AND `q`.`RequiredItemId4` <> `q`.`StartItem`)
        OR (`q`.`RequiredItemId5` > 0 AND `q`.`RequiredItemId5` <> `q`.`StartItem`)
        OR (`q`.`RequiredItemId6` > 0 AND `q`.`RequiredItemId6` <> `q`.`StartItem`)
        OR `q`.`RequiredPlayerKills` > 0 OR `q`.`RequiredFactionId1` > 0 OR `q`.`RequiredFactionId2` > 0
        OR (COALESCE(`a`.`SpecialFlags`, 0) & 2) <> 0) AS `HasObjective`,
    COALESCE(`a`.`AllowableClasses`, 0) AS `AllowableClasses`,
    COALESCE(`a`.`RequiredSkillID`, 0) AS `RequiredSkillID`,
    COALESCE(`a`.`SpecialFlags`, 0) AS `SpecialFlags`
FROM `quest_template` `q`
LEFT JOIN `quest_template_addon` `a` ON `a`.`ID` = `q`.`ID`
LEFT JOIN `custom_quest_reward_backup` `b` ON `b`.`QuestID` = `q`.`ID`;

-- 2) Unpivoted original rewards (IsChoice: 0 = fixed RewardItem, 1 = RewardChoiceItem)
CREATE TEMPORARY TABLE `qrr_reward` AS
SELECT `o`.`ID` AS `QuestID`, `k`.`n` AS `Slot`, `k`.`n` > 4 AS `IsChoice`,
    CAST(ELT(`k`.`n`, `o`.`RewardItem1`, `o`.`RewardItem2`, `o`.`RewardItem3`, `o`.`RewardItem4`,
        `o`.`RewardChoiceItemID1`, `o`.`RewardChoiceItemID2`, `o`.`RewardChoiceItemID3`,
        `o`.`RewardChoiceItemID4`, `o`.`RewardChoiceItemID5`, `o`.`RewardChoiceItemID6`) AS UNSIGNED) AS `ItemID`,
    CAST(ELT(`k`.`n`, `o`.`RewardAmount1`, `o`.`RewardAmount2`, `o`.`RewardAmount3`, `o`.`RewardAmount4`,
        `o`.`RewardChoiceItemQuantity1`, `o`.`RewardChoiceItemQuantity2`, `o`.`RewardChoiceItemQuantity3`,
        `o`.`RewardChoiceItemQuantity4`, `o`.`RewardChoiceItemQuantity5`, `o`.`RewardChoiceItemQuantity6`) AS UNSIGNED) AS `Amount`
FROM `qrr_orig` `o`
CROSS JOIN (SELECT 1 AS `n` UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL SELECT 5
    UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9 UNION ALL SELECT 10) `k`;
DELETE FROM `qrr_reward` WHERE `ItemID` = 0;

-- 3) Items that progression depends on: quest objectives/source/start items, dungeon access, conditions
CREATE TEMPORARY TABLE `qrr_ref_item` (PRIMARY KEY (`ItemID`)) AS
SELECT DISTINCT `x`.`ItemID` FROM (
    SELECT `RequiredItemId1` AS `ItemID` FROM `quest_template` UNION SELECT `RequiredItemId2` FROM `quest_template`
    UNION SELECT `RequiredItemId3` FROM `quest_template` UNION SELECT `RequiredItemId4` FROM `quest_template`
    UNION SELECT `RequiredItemId5` FROM `quest_template` UNION SELECT `RequiredItemId6` FROM `quest_template`
    UNION SELECT `ItemDrop1` FROM `quest_template` UNION SELECT `ItemDrop2` FROM `quest_template`
    UNION SELECT `ItemDrop3` FROM `quest_template` UNION SELECT `ItemDrop4` FROM `quest_template`
    UNION SELECT `StartItem` FROM `quest_template`
    UNION SELECT `requirement_id` FROM `dungeon_access_requirements` WHERE `requirement_type` = 2
    UNION SELECT `ConditionValue1` FROM `conditions` WHERE `ConditionTypeOrReference` IN (2, 3)
) `x`
WHERE `x`.`ItemID` > 0;

-- 4) Per reward item: Removable (gear/consumable we may replace), Recipe, Key / attunement item
CREATE TEMPORARY TABLE `qrr_item` (PRIMARY KEY (`ItemID`)) AS
SELECT `r`.`ItemID`,
    MAX(`i`.`entry` IS NOT NULL AND `ref`.`ItemID` IS NULL AND `i`.`Quality` < 4 AND `i`.`startquest` = 0
        AND 6 NOT IN (`i`.`spelltrigger_1`, `i`.`spelltrigger_2`, `i`.`spelltrigger_3`, `i`.`spelltrigger_4`, `i`.`spelltrigger_5`)
        AND ((`i`.`class` = 0 AND `i`.`subclass` <> 8) OR `i`.`class` IN (2, 6, 11)
            OR (`i`.`class` = 4 AND `i`.`InventoryType` NOT IN (4, 19)))) AS `Removable`,
    MAX(COALESCE(`i`.`class`, 0) = 9) AS `Recipe`,
    MAX(COALESCE(`i`.`class`, 0) = 13 OR `d`.`requirement_id` IS NOT NULL) AS `Key`
FROM (SELECT DISTINCT `ItemID` FROM `qrr_reward`) `r`
LEFT JOIN `item_template` `i` ON `i`.`entry` = `r`.`ItemID`
LEFT JOIN `qrr_ref_item` `ref` ON `ref`.`ItemID` = `r`.`ItemID`
LEFT JOIN `dungeon_access_requirements` `d` ON `d`.`requirement_type` = 2 AND `d`.`requirement_id` = `r`.`ItemID`
GROUP BY `r`.`ItemID`;

-- 5) Attunement chains: dungeon-access quests and quests rewarding keys, plus every quest leading into them
CREATE TEMPORARY TABLE `qrr_attune` (PRIMARY KEY (`ID`)) AS
WITH RECURSIVE `chain` (`ID`) AS (
    SELECT `x`.`ID` FROM (
        SELECT `requirement_id` AS `ID` FROM `dungeon_access_requirements` WHERE `requirement_type` = 1
        UNION
        SELECT `rw`.`QuestID` FROM `qrr_reward` `rw` JOIN `qrr_item` `it` ON `it`.`ItemID` = `rw`.`ItemID` WHERE `it`.`Key` = 1
    ) `x`
    UNION
    SELECT `p`.`ID` FROM `chain` `c`
    JOIN `quest_template_addon` `ca` ON `ca`.`ID` = `c`.`ID`
    JOIN `quest_template` `p` ON
        `p`.`ID` = ABS(`ca`.`PrevQuestID`)
    UNION
    SELECT `pa`.`ID` FROM `chain` `c`
    JOIN `quest_template_addon` `pa` ON `pa`.`NextQuestID` = `c`.`ID`
    UNION
    SELECT `pq`.`ID` FROM `chain` `c`
    JOIN `quest_template` `pq` ON `pq`.`RewardNextQuest` = `c`.`ID`
)
SELECT DISTINCT `ID` FROM `chain`;

-- 6) Classification (Reason NULL = transform). First matching rule wins.
CREATE TEMPORARY TABLE `qrr_class` (PRIMARY KEY (`ID`)) AS
SELECT `o`.`ID`,
    CASE WHEN `o`.`QuestLevel` <= 15 THEN 1 WHEN `o`.`QuestLevel` <= 30 THEN 2 WHEN `o`.`QuestLevel` <= 40 THEN 3
        WHEN `o`.`QuestLevel` <= 50 THEN 4 WHEN `o`.`QuestLevel` <= 60 THEN 5 WHEN `o`.`QuestLevel` <= 70 THEN 6
        ELSE 7 END AS `Tier`,
    CASE
        WHEN `m`.`QuestID` IS NOT NULL THEN 'manual'
        WHEN `rs`.`QuestID` IS NULL THEN 'no_item_rewards'
        WHEN `o`.`QuestLevel` <= 0 OR `o`.`QuestLevel` > 80 THEN 'level'
        WHEN `o`.`AllowableClasses` <> 0 THEN 'class'
        WHEN `o`.`QuestSortID` < 0 OR `o`.`RequiredSkillID` <> 0 THEN 'special_sort'
        WHEN (`o`.`Flags` & 0x9000) <> 0 OR (`o`.`SpecialFlags` & 0x11) <> 0 THEN 'repeatable'
        WHEN `o`.`QuestType` <> 2 OR (`o`.`Flags` & 0x4400) <> 0 OR (`o`.`SpecialFlags` & 0x08) <> 0
            OR `o`.`QuestInfoID` IN (41, 62, 82, 83, 88, 89) OR `o`.`RewardMoney` < 0 THEN 'special_type'
        WHEN `at`.`ID` IS NOT NULL THEN 'attunement'
        WHEN `rs`.`AnyRecipe` = 1 THEN 'recipe_reward'
        WHEN `rs`.`AllRemovable` = 0 THEN 'protected_item'
        WHEN `o`.`HasObjective` = 0 THEN 'delivery'
        ELSE NULL END AS `Reason`,
    COALESCE(`rs`.`RemovedValue`, 0) AS `RemovedValue`
FROM `qrr_orig` `o`
LEFT JOIN `custom_quest_reward_exempt` `m` ON `m`.`QuestID` = `o`.`ID`
LEFT JOIN `qrr_attune` `at` ON `at`.`ID` = `o`.`ID`
LEFT JOIN (
    SELECT `rw`.`QuestID`,
        MIN(`it`.`Removable`) AS `AllRemovable`, MAX(`it`.`Recipe`) AS `AnyRecipe`,
        COALESCE(SUM(CASE WHEN `rw`.`IsChoice` = 0 THEN `i`.`SellPrice` * GREATEST(`rw`.`Amount`, 1) END), 0)
        + COALESCE(AVG(CASE WHEN `rw`.`IsChoice` = 1 THEN `i`.`SellPrice` * GREATEST(`rw`.`Amount`, 1) END), 0) AS `RemovedValue`
    FROM `qrr_reward` `rw`
    JOIN `qrr_item` `it` ON `it`.`ItemID` = `rw`.`ItemID`
    LEFT JOIN `item_template` `i` ON `i`.`entry` = `rw`.`ItemID`
    GROUP BY `rw`.`QuestID`
) `rs` ON `rs`.`QuestID` = `o`.`ID`;

-- 7) Restore any previously transformed quest that now classifies as exempt (makes manual exempts stick)
UPDATE `quest_template` `q`
JOIN `custom_quest_reward_backup` `b` ON `b`.`QuestID` = `q`.`ID`
JOIN `qrr_class` `c` ON `c`.`ID` = `q`.`ID` SET
    `q`.`RewardItem1` = `b`.`RewardItem1`, `q`.`RewardAmount1` = `b`.`RewardAmount1`,
    `q`.`RewardItem2` = `b`.`RewardItem2`, `q`.`RewardAmount2` = `b`.`RewardAmount2`,
    `q`.`RewardItem3` = `b`.`RewardItem3`, `q`.`RewardAmount3` = `b`.`RewardAmount3`,
    `q`.`RewardItem4` = `b`.`RewardItem4`, `q`.`RewardAmount4` = `b`.`RewardAmount4`,
    `q`.`RewardChoiceItemID1` = `b`.`RewardChoiceItemID1`, `q`.`RewardChoiceItemQuantity1` = `b`.`RewardChoiceItemQuantity1`,
    `q`.`RewardChoiceItemID2` = `b`.`RewardChoiceItemID2`, `q`.`RewardChoiceItemQuantity2` = `b`.`RewardChoiceItemQuantity2`,
    `q`.`RewardChoiceItemID3` = `b`.`RewardChoiceItemID3`, `q`.`RewardChoiceItemQuantity3` = `b`.`RewardChoiceItemQuantity3`,
    `q`.`RewardChoiceItemID4` = `b`.`RewardChoiceItemID4`, `q`.`RewardChoiceItemQuantity4` = `b`.`RewardChoiceItemQuantity4`,
    `q`.`RewardChoiceItemID5` = `b`.`RewardChoiceItemID5`, `q`.`RewardChoiceItemQuantity5` = `b`.`RewardChoiceItemQuantity5`,
    `q`.`RewardChoiceItemID6` = `b`.`RewardChoiceItemID6`, `q`.`RewardChoiceItemQuantity6` = `b`.`RewardChoiceItemQuantity6`,
    `q`.`RewardMoney` = `b`.`RewardMoney`
WHERE `c`.`Reason` IS NOT NULL;

-- 8) Snapshot originals of quests about to be transformed (existing snapshots are kept as-is)
DELETE FROM `custom_quest_reward_backup` WHERE `QuestID` NOT IN (SELECT `ID` FROM `quest_template`);
INSERT IGNORE INTO `custom_quest_reward_backup` (`QuestID`, `RewardItem1`, `RewardAmount1`, `RewardItem2`, `RewardAmount2`,
    `RewardItem3`, `RewardAmount3`, `RewardItem4`, `RewardAmount4`,
    `RewardChoiceItemID1`, `RewardChoiceItemQuantity1`, `RewardChoiceItemID2`, `RewardChoiceItemQuantity2`,
    `RewardChoiceItemID3`, `RewardChoiceItemQuantity3`, `RewardChoiceItemID4`, `RewardChoiceItemQuantity4`,
    `RewardChoiceItemID5`, `RewardChoiceItemQuantity5`, `RewardChoiceItemID6`, `RewardChoiceItemQuantity6`, `RewardMoney`)
SELECT `q`.`ID`, `q`.`RewardItem1`, `q`.`RewardAmount1`, `q`.`RewardItem2`, `q`.`RewardAmount2`,
    `q`.`RewardItem3`, `q`.`RewardAmount3`, `q`.`RewardItem4`, `q`.`RewardAmount4`,
    `q`.`RewardChoiceItemID1`, `q`.`RewardChoiceItemQuantity1`, `q`.`RewardChoiceItemID2`, `q`.`RewardChoiceItemQuantity2`,
    `q`.`RewardChoiceItemID3`, `q`.`RewardChoiceItemQuantity3`, `q`.`RewardChoiceItemID4`, `q`.`RewardChoiceItemQuantity4`,
    `q`.`RewardChoiceItemID5`, `q`.`RewardChoiceItemQuantity5`, `q`.`RewardChoiceItemID6`, `q`.`RewardChoiceItemQuantity6`, `q`.`RewardMoney`
FROM `quest_template` `q`
JOIN `qrr_class` `c` ON `c`.`ID` = `q`.`ID`
WHERE `c`.`Reason` IS NULL;

-- 9) Transform. Choice slots 1-6 = Miner, Skinner, Tailor, Herbalist, Fisher, Cook crates of the quest's tier.
--    Quests with a curated recipe: slot 6 = recipe, and one family (ID mod 6) is dropped from slots 1-5.
--    Money: original + 50% of the removed items' vendor value (avg over choices), capped per tier.
UPDATE `quest_template` `q`
JOIN `qrr_class` `c` ON `c`.`ID` = `q`.`ID`
JOIN `qrr_orig` `o` ON `o`.`ID` = `q`.`ID`
LEFT JOIN `custom_quest_recipe_choice` `rc` ON `rc`.`QuestID` = `q`.`ID`
LEFT JOIN `item_template` `ri` ON `ri`.`entry` = `rc`.`RecipeItemID` AND `ri`.`class` = 9 SET
    `q`.`RewardItem1` = 0, `q`.`RewardAmount1` = 0, `q`.`RewardItem2` = 0, `q`.`RewardAmount2` = 0,
    `q`.`RewardItem3` = 0, `q`.`RewardAmount3` = 0, `q`.`RewardItem4` = 0, `q`.`RewardAmount4` = 0,
    `q`.`RewardChoiceItemID1` = 100000 + `c`.`Tier` + 10 * ELT(1 + IF(`ri`.`entry` IS NOT NULL AND (`q`.`ID` % 6) <= 0, 1, 0), 0, 1, 2, 3, 5, 6),
    `q`.`RewardChoiceItemID2` = 100000 + `c`.`Tier` + 10 * ELT(2 + IF(`ri`.`entry` IS NOT NULL AND (`q`.`ID` % 6) <= 1, 1, 0), 0, 1, 2, 3, 5, 6),
    `q`.`RewardChoiceItemID3` = 100000 + `c`.`Tier` + 10 * ELT(3 + IF(`ri`.`entry` IS NOT NULL AND (`q`.`ID` % 6) <= 2, 1, 0), 0, 1, 2, 3, 5, 6),
    `q`.`RewardChoiceItemID4` = 100000 + `c`.`Tier` + 10 * ELT(4 + IF(`ri`.`entry` IS NOT NULL AND (`q`.`ID` % 6) <= 3, 1, 0), 0, 1, 2, 3, 5, 6),
    `q`.`RewardChoiceItemID5` = 100000 + `c`.`Tier` + 10 * ELT(5 + IF(`ri`.`entry` IS NOT NULL AND (`q`.`ID` % 6) <= 4, 1, 0), 0, 1, 2, 3, 5, 6),
    `q`.`RewardChoiceItemID6` = IF(`ri`.`entry` IS NOT NULL, `ri`.`entry`, 100000 + `c`.`Tier` + 60),
    `q`.`RewardChoiceItemQuantity1` = 1, `q`.`RewardChoiceItemQuantity2` = 1, `q`.`RewardChoiceItemQuantity3` = 1,
    `q`.`RewardChoiceItemQuantity4` = 1, `q`.`RewardChoiceItemQuantity5` = 1, `q`.`RewardChoiceItemQuantity6` = 1,
    `q`.`RewardMoney` = `o`.`RewardMoney` + LEAST(ROUND(`c`.`RemovedValue` * 0.5),
        CASE `c`.`Tier` WHEN 1 THEN 100 WHEN 2 THEN 500 WHEN 3 THEN 1500 WHEN 4 THEN 3000
            WHEN 5 THEN 6000 WHEN 6 THEN 15000 ELSE 30000 END)
WHERE `c`.`Reason` IS NULL;

DROP TEMPORARY TABLE IF EXISTS `qrr_orig`, `qrr_reward`, `qrr_ref_item`, `qrr_item`, `qrr_attune`, `qrr_class`;
