-- Faster respawn for gathering nodes (mining veins, herb nodes, fishing pools).
--
-- Node identification:
--   mining/herbalism: gameobject_template.type = 3 (chest) whose Data0 lock (Lock.dbc) is a skill lock
--                     (Type=LOCK_KEY_SKILL) with Index LOCKTYPE_MINING (3) or LOCKTYPE_HERBALISM (2)
--   fishing:          gameobject_template.type = 25 (fishing hole)
-- Target timer: half of the original respawn, never below 60s; timers already <= 60s are left untouched.
-- Originals are kept in custom_gameobject_respawn_backup (INSERT IGNORE: re-runs never overwrite them).
-- The new value is always derived from the backup, so the script is re-runnable.
-- Revert: copy spawntimesecs from the backup table back onto gameobject, matching on guid.
-- pool_template / pool_gameobject carry no timers (pooled spawns respawn via gameobject.spawntimesecs).

CREATE TABLE IF NOT EXISTS `custom_gameobject_respawn_backup` (
  `guid` int unsigned NOT NULL,
  `spawntimesecs` int NOT NULL,
  PRIMARY KEY (`guid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TEMPORARY TABLE IF EXISTS `tmp_gather_node_entry`;
CREATE TEMPORARY TABLE `tmp_gather_node_entry` (`entry` int unsigned NOT NULL, PRIMARY KEY (`entry`)) ENGINE=InnoDB;

DELETE FROM `tmp_gather_node_entry`;
INSERT INTO `tmp_gather_node_entry`
SELECT `entry` FROM `gameobject_template` WHERE `type` = 25
UNION
SELECT `entry` FROM `gameobject_template` WHERE `type` = 3 AND `Data0` IN (
  -- LOCKTYPE_MINING locks
  18,19,20,21,22,25,38,39,40,41,42,379,380,399,400,719,939,1632,1649,1650,1651,1652,1713,1771,1775,1782,1783,1784,1785,1800,1802,1860,
  -- LOCKTYPE_HERBALISM locks
  8,9,10,11,26,27,29,30,31,32,33,34,35,45,47,48,49,50,51,259,439,440,441,442,443,444,519,521,1119,1120,1121,1122,1123,1124,1639,1641,1642,1643,1644,1645,1646,1702,1714,1786,1787,1788,1789,1790,1791,1792,1793);

INSERT IGNORE INTO `custom_gameobject_respawn_backup` (`guid`, `spawntimesecs`)
SELECT `gameobject`.`guid`, `gameobject`.`spawntimesecs` FROM `gameobject`
JOIN `tmp_gather_node_entry` ON `tmp_gather_node_entry`.`entry` = `gameobject`.`id`;

UPDATE `gameobject`
JOIN `custom_gameobject_respawn_backup` ON `custom_gameobject_respawn_backup`.`guid` = `gameobject`.`guid`
JOIN `tmp_gather_node_entry` ON `tmp_gather_node_entry`.`entry` = `gameobject`.`id`
SET `gameobject`.`spawntimesecs` = LEAST(`custom_gameobject_respawn_backup`.`spawntimesecs`, GREATEST(60, ROUND(`custom_gameobject_respawn_backup`.`spawntimesecs` / 2)));

DROP TEMPORARY TABLE `tmp_gather_node_entry`;
