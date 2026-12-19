-- Starter bags: A Peon's Burden (2161, Razor Hill delivery to Innkeeper Grosk) rewards a 6-slot bag
-- (Small Brown Pouch, 4496) instead of the bread/water choice. Playtest: profession mats fill the
-- 16-slot backpack within the first levels. See design/DECISIONS.md (2026-12-18, starter bags).
-- Pinned in custom_quest_reward_exempt so the quest reward rework never transforms it.
UPDATE `quest_template` SET
    `RewardItem1` = 4496, `RewardAmount1` = 1,
    `RewardChoiceItemID1` = 0, `RewardChoiceItemQuantity1` = 0,
    `RewardChoiceItemID2` = 0, `RewardChoiceItemQuantity2` = 0
WHERE `ID` = 2161;

DELETE FROM `custom_quest_reward_exempt` WHERE `QuestID` = 2161;
INSERT INTO `custom_quest_reward_exempt` (`QuestID`, `Reason`) VALUES
(2161, 'starter bag reward (Small Brown Pouch)');
