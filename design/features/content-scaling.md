# Feature: Content Scaling & Endgame Mats

- **Tier:** 🟡 Server (fixed retune / constant multiplier) + 🟢 Data (loot/recipes)
- **Status:** 🧭 Planned
- **Depends on:** enhancement + crafting systems; [mob-tiers.md](mob-tiers.md)

## Goal
Small-population PvE that is the **material pipeline for endgame gear**:
- **Dungeons tuned for 1 strong player.**
- **Raids tuned for 5 strong players** (3 DPS, 1 tank, 1 healer).
- Bosses drop **crafting materials** — no finished gear (for now). Players craft/upgrade endgame gear
  from those mats, so dungeons/raids are where you gear *faster*.

## Difficulty: FIXED, not dynamic
> **Hard rule: no dynamic scaling.** Retail/Ascension-style dynamic mob leveling and per-player
> health/damage math are what cause "weird number popping" — explicitly avoided.

- Mobs have **well-defined, static** health/damage.
  - **Dungeons** balanced around **1 strong player**.
  - **Raids** balanced around a **5-player trinity** (3 DPS / 1 tank / 1 healer).
- If we use a scaling **module**, it must apply **constant multipliers only** (one fixed factor per
  content type), with correct, verifiable math — never per-player dynamic scaling. A one-time **static
  retune** of creature stats is preferred where feasible.

## Group caps
- **Dungeons: hard cap 5** (unchanged).
- **Raids: hard cap 5** (down from 10/25).

## Loot: FIXED, not scaled
- Loot amount is **constant regardless of group size**. A dungeon drops **one player's worth** of loot;
  if 5 players run it, they **split** it. That's intentional — a weaker player can bring friends along
  for fun/learning, not only for loot.
- **No dynamic loot scaling.**
- **No direct item/gear drops for now** — bosses drop mats (+ tokens, below). Revisit gear drops after
  playtesting.

## Boss drops = mats (+ tokens)
- Boss loot tables drop **tiered endgame crafting mats** (`creature_loot_template` /
  `reference_loot_template`).
- **Tokens/trophies are kept** and are **exchangeable for specific mats or recipes** — a deterministic
  way to reduce RNG when farming (you can *target* what you need instead of praying to the drop table).
  Exact exchange rates/catalog TBD.

## Instance reset: global 4-hour cron
- **Remove player-initiated instance resets.** A **cron resets all dungeons/raids every 4 hours.**
- Forces players to do other things (gather/craft) between runs instead of chain-resetting for mats.
- This *is* the instance "lockout" policy: how often you can re-run a boss for loot = every 4h, global.

## Server work 🟡
- **Difficulty:** static creature retune **or** a constant-multiplier module. Compare autobalance vs
  solocraft vs custom (see open questions) — but whatever we pick must be **constant, correct, no
  dynamic popping**.
- **Raid cap → 5.**
- **Instance-reset scheduler** (4h cron) + **disable manual reset.**

## Data / loot 🟢
- Rework boss loot to **mats (+ tokens)**; remove gear drops.
- Map which mats each **mob tier** drops → the top recipe/enhancement tiers (see
  [mob-tiers.md](mob-tiers.md)).

## Tuning knobs
- Exact mob health/damage per dungeon/raid — **TBD via playtest** (I'll tune up/down on your call).
- Mat quantity per boss vs gathering yield (faster, not trivializing).
- Token → mat/recipe exchange rates.
- Reset interval (starting **4h**).

## Anti-abuse / balance
- 4-hour reset + fixed loot bound farming so it can't crash the economy.
- Fixed tuning keeps difficulty predictable — the entire point of rejecting dynamic scaling.

## Acceptance criteria
- [ ] A dungeon is clearable by **1 strong player**; a raid by a **5-player trinity comp**.
- [ ] Mob stats are **static**; no dynamic scaling anywhere in the pipeline.
- [ ] Loot is **fixed**; a 5-player dungeon splits one player's worth.
- [ ] Bosses drop **mats (+ tokens)**, no gear.
- [ ] Dungeons/raids reset on a **4h cron**; manual reset disabled.

## Open questions
- Which difficulty approach — static retune vs constant-multiplier module? **Compare before building.**
  *Recommendation:* constant-multiplier module with **one fixed HP/damage factor per map + per mob
  tier** (a small table), plus a static retune only for outlier bosses. Retuning thousands of creatures
  by hand is the bigger risk.
- ~~Token exchange design?~~ **Decided:** the token *is* the boss mat. Dungeon bosses drop **Relic
  Shards** (1 per boss, 2 on the final boss, +1 heroic), raid bosses drop **Essences** (2 per boss, 4 on
  final bosses, split by the group) — IDs 100600–100605 in [upgrade-kits.md](upgrade-kits.md).
  Exchange quests: **6 shards → 1 Essence**, shards also buy boss-themed recipes. Bosses also keep the
  **disenchant-equivalent mats** of the gear they used to drop (Enchanting supply). Rates in
  [../balance.md](../balance.md).
- ~~4h global reset vs players mid-run?~~ **Decided:** an instance with players inside is not reset at
  the cron tick; it is flagged and resets once empty, with a hard cap of +60 min (10-min warning).
  Empty instances reset on the tick.
