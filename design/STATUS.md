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
| Fixed instance scaling, raid cap 5, 4h reset | `modules/mod-content-scaling` | ✅ compiles, reviewed, fixes applied |
| Milestone gates (mechanism + gate 100/200 quests) | `modules/mod-milestone-gates` + `rev_1797531016982452401.sql` | ✅ compiles, reviewed, fixes applied |
| Item enhancements + first kit slice | `modules/mod-item-enhancements` | ✅ compiles, reviewed, fixes + rebalance applied |
| Dungeon loot rework phase 1 (themed trash mats, Relic Shards + crate from every boss, Relic Exchange quests) | `pending_db_world/rev_1797650962606462106.sql` | ✅ applied twice (idempotent), stock loot checksum unchanged; not playtested |
| Boss-themed recipes, pilot Ragefire Chasm (Ragefire Ember token, 6 boss-item crafts, BoE recipe drops) | `pending_db_world/rev_1797728009172667932.sql` | ✅ applied twice (idempotent), client patch validated; needs worldserver restart + client patch install; not playtested |
| Salvage (Salvage Metal / Leather / Cloth / Parts for BS, LW, Tailoring, Engineering; spells 105000–105003) | `modules/mod-salvage` + `pending_db_world/rev_1797730027976021173.sql` | ✅ compiles clean, SQL applied twice (idempotent), client patch validated; needs worldserver restart + module conf + client patch install; not playtested (client item cursor for the dummy spell unconfirmed) |
| Craft conversion (gear loot → 8,683 recipe drops, loot conditions moved with them, 73 instance tokens + 3 raid essences, tier tokens → reagents, dungeon gear BoE; RFC pilot drop group retired; generator `apps/craft-conversion`) | `pending_db_world/rev_1797736111634163044.sql` + `apps/craft-conversion/revert.sql` (pilot file `rev_1797728009172667932.sql` edited) | ✅ deployed 2026-12-19 (restart clean, client patch installed); independent review fixes applied; first playtest in RFC (playtest 5) |
| Design: balance model, upgrade-kit catalog, milestone gates | `balance.md`, `features/*` | ✅ |

**Server smoke test passed (2026-12-17):** worldserver boots with all 5 modules, the DB updater applies
every pending migration, no DB errors for custom IDs.

**Playtest 1 (2026-12-17, warrior "Rish", short session):** character creation, Death Knight lock and the
auto-trained Mining all worked. Found: no Mining Pick vendor in starting zones (fixed: starting tool on
first login). Liked: grey/vendor-trash drops from mobs kept as the early-game money source. Continue the
playtest next session and log findings here.

**Playtest 2 (2026-12-18, Rish):** bag space ran out early from gathering plus crates (fixed: a 6-slot starter
bag from each starting zone's first delivery quest). Played to about level 12, then GM-boosted to 13 and given
blacksmithing materials (140 Copper Bar, 60 Coarse Stone, ...) to test Ragefire Chasm, so crafting progression
from Blacksmithing 36 to 100 was **not** tested by hand.

**Playtest 3 (2026-12-18/19, Rish 13):** upgrade stage was invisible on items (fixed: tooltip tag with the
bonus percentages; tooltip base numbers can't change client-side, the character sheet shows totals). Ragefire
Chasm at 13: first room and corridor fine, trogg packs were a wall; trash gave nothing meaningful (fixed: loot
rework phase 1). Difficulty unchanged by decision: retry at 15-16 before tuning. Themed trogg drops confirmed
in game. RFC not completed yet.

**Playtest 4 (2026-12-19, Rish 15):** Relic Exchange understood; asked for boss-themed recipes (built: RFC
pilot, Ragefire Ember + 6 recipes) and gear recycling (built: mod-salvage). Salvage confirmed in game: the
item cursor works on the dummy-effect spell, a cast returned 2 Copper Bar.

**Playtest 5 (2026-12-20, Rish 15, first session with the craft conversion live):** Ragefire Chasm retried
many times, not finished (the orc packs are still too hard for this warrior). Owner verdict: difficulty
is good, boss damage feels right, boss health could maybe be higher (owner is tanky, so no change yet);
retrying was fun. Pain point: the slow run back through the cleared dungeon after dying (being built:
Spirit's Haste, 2.5× speed for 60 s after resurrecting away from the corpse in an instance, ends in combat).

**Playtest 5b (2026-12-20):** Spirit's Haste confirmed in game. Owner asked for UI AddOns: built ArtisanBags (combined
bags/bank) and ArtisanCraft (unified profession window + by-item-slot planner, RecipeDB generated from the world DB),
first in the sketch style, then reskinned to native 3.3.5 art on owner request; owner loved the native look. Next topic:
dungeon XP balance (owner: players should be incentivized to run dungeons even when the mobs are green to them).

## Client patch
Generated by `apps/client-patch/build_client_patch.py` (see its README): custom `spell_dbc`,
`skilllineability_dbc` and `item_template` rows (IDs >= 100000) plus the kit spell 47101 / enchant 3288
renames, packed as `patch-enUS-4.MPQ`. Install with
`python3 apps/client-patch/build_client_patch.py --install` (backs up the old MPQ, clears `Cache/WDB`);
re-run after any custom spell/recipe/item change. Installed 2026-12-17; not yet checked in a client.

## Required runtime config
See [server-config.md](server-config.md). Applied to `~/azeroth-server/etc/worldserver.conf`
(backup: `worldserver.conf.bak-20261217`): `EnablePlayerSettings = 1`, `MaxPrimaryTradeSkill = 6`,
`CharacterCreating.Disabled.ClassMask = 32`, `Instance.IgnoreRaid = 1`. Module confs must be copied
from `etc/modules/*.conf.dist` after `ninja install`.

## Not built yet (design exists)
- Profession UI AddOn (🔴 client) · Woodcutting/Woodworking skill lines (🔴 client DBC)
- Raised skill cap 1000 client display · mob tier portrait borders (🔴)
- Milestone gates 300–1000, commissions / Artisan's Seals
- Boss loot → crafting mats, phase 2 (DE mats, gear removal, Essences; content-scaling loot pass)
- 2× skill gain above 350 (balance.md, awaiting sign-off)
- Bulk recipe pipeline ("every item craftable")

## Owner decisions pending
See `bd show ac-3bf.10` and balance.md: secondary professions costing slots, expansion-cap trigger,
post-Mastery slots, 2-point skill gain, Darkmoon card model, tinkers in enchant slot.
