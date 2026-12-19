-- mod-item-enhancements: tooltip tags. Text-only SpellItemEnchantment records (no effects), one per
-- enhancement step and item kind; the module writes the item's tag into enchant slot 11
-- (PROP_ENCHANTMENT_SLOT_4), which no random property and only one random suffix uses. The client gets the
-- same records from apps/client-patch (patch-enUS-4.MPQ). See design/DECISIONS.md (enhancement tooltip tags).
--   100000-100007 weapons (stats + weapon damage), 100008-100015 armor and shields (stats + armor),
--   100016-100023 other (stats only). Percentages are the module's default curves
--   (ItemEnhancements.StepPercents / WeaponDamagePercents / ArmorPercents): change both together.
DELETE FROM `spellitemenchantment_dbc` WHERE `ID` BETWEEN 100000 AND 100023;
INSERT INTO `spellitemenchantment_dbc` (
    `ID`, `Charges`, `Effect_1`, `Effect_2`, `Effect_3`, `EffectPointsMin_1`, `EffectPointsMin_2`,
    `EffectPointsMin_3`, `EffectPointsMax_1`, `EffectPointsMax_2`, `EffectPointsMax_3`, `EffectArg_1`,
    `EffectArg_2`, `EffectArg_3`, `Name_Lang_enUS`, `Name_Lang_enGB`, `Name_Lang_koKR`, `Name_Lang_frFR`,
    `Name_Lang_deDE`, `Name_Lang_enCN`, `Name_Lang_zhCN`, `Name_Lang_enTW`, `Name_Lang_zhTW`,
    `Name_Lang_esES`, `Name_Lang_esMX`, `Name_Lang_ruRU`, `Name_Lang_ptPT`, `Name_Lang_ptBR`,
    `Name_Lang_itIT`, `Name_Lang_Unk`, `Name_Lang_Mask`, `ItemVisual`, `Flags`, `Src_ItemID`, `Condition_Id`,
    `RequiredSkillID`, `RequiredSkillRank`, `MinLevel`
) VALUES
(100000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff1eff00Superior|r: +5% stats, +3% damage', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100001, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff1eff00Superior+|r: +10% stats, +5% damage', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100002, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff0070ddMasterful|r: +16% stats, +8% damage', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100003, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff0070ddMasterful+|r: +22% stats, +11% damage', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100004, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffa335eeGodly|r: +26% stats, +15% damage', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100005, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffa335eeGodly+|r: +32% stats, +19% damage', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100006, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffff8000Mythical|r: +40% stats, +24% damage', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100007, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffff8000Mythical+|r: +48% stats, +30% damage', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100008, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff1eff00Superior|r: +5% stats, +3% armor', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100009, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff1eff00Superior+|r: +10% stats, +5% armor', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100010, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff0070ddMasterful|r: +16% stats, +8% armor', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100011, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff0070ddMasterful+|r: +22% stats, +11% armor', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100012, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffa335eeGodly|r: +26% stats, +13% armor', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100013, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffa335eeGodly+|r: +32% stats, +16% armor', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100014, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffff8000Mythical|r: +40% stats, +20% armor', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100015, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffff8000Mythical+|r: +48% stats, +24% armor', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100016, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff1eff00Superior|r: +5% stats', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100017, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff1eff00Superior+|r: +10% stats', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100018, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff0070ddMasterful|r: +16% stats', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100019, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cff0070ddMasterful+|r: +22% stats', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100020, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffa335eeGodly|r: +26% stats', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100021, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffa335eeGodly+|r: +32% stats', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100022, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffff8000Mythical|r: +40% stats', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0),
(100023, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '|cffff8000Mythical+|r: +48% stats', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 16712190, 0, 0, 0, 0, 0, 0, 0);
