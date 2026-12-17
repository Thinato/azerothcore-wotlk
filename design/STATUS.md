# Implementation Status

Snapshot of what is built vs designed. Update when a feature changes state.
Tracking lives in beads (`bd list` — epic `ac-3bf`); decisions in [DECISIONS.md](DECISIONS.md).

## Built (milestone 1)

| Feature | Where | State |
|---|---|---|
| Profession crates (49 = 7 families × 7 tiers) + wood mats | `pending_db_world/rev_1797529767024521684.sql` | ✅ applied to local DB, verified by query |
| Quest reward rework (1246 quests → money + crate choice) | `pending_db_world/rev_1797529611557936551.sql` | ✅ applied, backup + per-quest revert verified |
| Faster gathering-node respawn (½, floor 60s) | `pending_db_world/rev_1786467768969355001.sql` | ✅ applied, backup verified |
| Profession slots (1→6 by level, starting gatherer) | `modules/mod-profession-slots` | ✅ compiles, reviewed (approved) |
| Crafting/gathering XP, kill XP ×0.5 | `modules/mod-profession-xp` | ✅ compiles, reviewed, exploit fixed |
| Fixed instance scaling, raid cap 5, 4h reset | `modules/mod-content-scaling` | ✅ compiles, reviewed, review fixes in progress |
| Milestone gates (mechanism + gate 100/200 quests) | `modules/mod-milestone-gates` + `rev_1797531016982452401.sql` | ✅ compiles, not reviewed yet |
| Item enhancements + first kit slice | `modules/mod-item-enhancements` | ✅ compiles, not reviewed yet |
| Design: balance model, upgrade-kit catalog, milestone gates | `balance.md`, `features/*` | ✅ |

**Server smoke test passed (2026-12-17):** worldserver boots with all 5 modules, the DB updater applies
every pending migration, no DB errors for custom IDs. **Not yet playtested in a client.**

## Required runtime config
See [server-config.md](server-config.md). Applied to `~/azeroth-server/etc/worldserver.conf`
(backup: `worldserver.conf.bak-20261217`): `EnablePlayerSettings = 1`, `MaxPrimaryTradeSkill = 6`,
`CharacterCreating.Disabled.ClassMask = 32`, `Instance.IgnoreRaid = 1`. Module confs must be copied
from `etc/modules/*.conf.dist` after `ninja install`.

## Not built yet (design exists)
- Profession UI AddOn (🔴 client) · Woodcutting/Woodworking skill lines (🔴 client DBC)
- Raised skill cap 1000 client display · mob tier portrait borders (🔴)
- Milestone gates 300–1000, commissions / Artisan's Seals
- Boss loot → crafting mats (content-scaling loot pass)
- 2× skill gain above 350 (balance.md, awaiting sign-off)
- Bulk recipe pipeline ("every item craftable")

## Owner decisions pending
See `bd show ac-3bf.10` and balance.md: secondary professions costing slots, expansion-cap trigger,
post-Mastery slots, 2-point skill gain, Darkmoon card model, tinkers in enchant slot.
