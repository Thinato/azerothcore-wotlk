-- mod-item-enhancements: tooltip tags. Text-only SpellItemEnchantment records (no effects), one per
-- enhancement step; the module writes the item's tag into enchant slot 11 (PROP_ENCHANTMENT_SLOT_4), which
-- no random property and only one random suffix uses. The client gets the same records from
-- apps/client-patch (patch-enUS-4.MPQ). See design/DECISIONS.md (2026-12-18, enhancement tooltip tags).
DELETE FROM `spellitemenchantment_dbc` WHERE `ID` BETWEEN 100000 AND 100007;
INSERT INTO `spellitemenchantment_dbc` (
    `ID`, `Charges`, `Effect_1`, `Effect_2`, `Effect_3`, `EffectPointsMin_1`, `EffectPointsMin_2`,
    `EffectPointsMin_3`, `EffectPointsMax_1`, `EffectPointsMax_2`, `EffectPointsMax_3`, `EffectArg_1`,
    `EffectArg_2`, `EffectArg_3`, `Name_Lang_enUS`, `Name_Lang_enGB`, `Name_Lang_koKR`, `Name_Lang_frFR`,
    `Name_Lang_deDE`, `Name_Lang_enCN`, `Name_Lang_zhCN`, `Name_Lang_enTW`, `Name_Lang_zhTW`,
    `Name_Lang_esES`, `Name_Lang_esMX`, `Name_Lang_ruRU`, `Name_Lang_ptPT`, `Name_Lang_ptBR`,
    `Name_Lang_itIT`, `Name_Lang_Unk`, `Name_Lang_Mask`, `ItemVisual`, `Flags`, `Src_ItemID`, `Condition_Id`,
    `RequiredSkillID`, `RequiredSkillRank`, `MinLevel`
) VALUES
(100000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff1eff00Superior|r (upgrade 1/8)', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100001, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff1eff00Superior+|r (upgrade 2/8)', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100002, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff0070ddMasterful|r (upgrade 3/8)', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100003, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff0070ddMasterful+|r (upgrade 4/8)', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100004, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffa335eeGodly|r (upgrade 5/8)', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100005, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffa335eeGodly+|r (upgrade 6/8)', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100006, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffff8000Mythical|r (upgrade 7/8)', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100007, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffff8000Mythical+|r (upgrade 8/8)', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0);
