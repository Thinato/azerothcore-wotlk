--
-- mod-item-enhancements: per-item enhancement step (design/features/item-enhancements.md).
-- One row per enhanced item instance; the module caches the table at world init, sweeps rows whose
-- item no longer exists, and writes through on every change. Stats are derived from `step` at equip time.
--
CREATE TABLE IF NOT EXISTS `custom_item_enhancement` (
  `item_guid` INT UNSIGNED NOT NULL COMMENT 'item_instance.guid',
  `step` TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT '1-8: Superior .. Mythical+',
  `kit_line` TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'line of the last kit applied (0 Plating .. 7 Binding)',
  `kit_tier` TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'tier of the last kit applied (1-11)',
  `applied_by` INT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'characters.guid that applied the last step',
  PRIMARY KEY (`item_guid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='mod-item-enhancements: item enhancement steps';
