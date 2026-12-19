-- Starter bags: each starting zone's first "go to town" delivery quest rewards a 6-slot bag
-- (Small Brown Pouch, 4496) instead of its 5x food / 5x water choice. Playtest: the auto-trained
-- gathering profession and quest crates fill the 16-slot backpack within the first levels.
-- See design/DECISIONS.md (2026-12-18, starter bags). The quests are pinned in
-- custom_quest_reward_exempt so the quest reward rework never transforms them.
--   2158 Rest and Relaxation      Human            Goldshire, Innkeeper Farley
--   2160 Supplies to Tannok       Dwarf / Gnome    Kharanos, Tannok Frosthammer
--   2159 Dolanaar Delivery        Night Elf        Dolanaar, Innkeeper Keldamyr
--   9314 Word from Azure Watch    Draenei          Azure Watch, Caregiver Chellan
--   2161 A Peon's Burden          Orc / Troll      Razor Hill, Innkeeper Grosk
--   1656 A Task Unfinished        Tauren           Bloodhoof Village, Innkeeper Kauth
--      8 A Rogue's Deal           Undead           Brill, Innkeeper Renee
--   8350 Completing the Delivery  Blood Elf        Falconwing Square, Innkeeper Delaniel
UPDATE `quest_template` SET
    `RewardItem1` = 4496, `RewardAmount1` = 1,
    `RewardChoiceItemID1` = 0, `RewardChoiceItemQuantity1` = 0,
    `RewardChoiceItemID2` = 0, `RewardChoiceItemQuantity2` = 0
WHERE `ID` IN (8, 1656, 2158, 2159, 2160, 2161, 8350, 9314);

DELETE FROM `custom_quest_reward_exempt` WHERE `QuestID` IN (8, 1656, 2158, 2159, 2160, 2161, 8350, 9314);
INSERT INTO `custom_quest_reward_exempt` (`QuestID`, `Reason`) VALUES
(8,    'starter bag reward (Small Brown Pouch)'),
(1656, 'starter bag reward (Small Brown Pouch)'),
(2158, 'starter bag reward (Small Brown Pouch)'),
(2159, 'starter bag reward (Small Brown Pouch)'),
(2160, 'starter bag reward (Small Brown Pouch)'),
(2161, 'starter bag reward (Small Brown Pouch)'),
(8350, 'starter bag reward (Small Brown Pouch)'),
(9314, 'starter bag reward (Small Brown Pouch)');
