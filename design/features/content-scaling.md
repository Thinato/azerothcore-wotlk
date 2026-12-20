# Feature: Content Scaling & Endgame Mats

- **Tier:** 🟡 Server (fixed retune / constant multiplier) + 🟢 Data (loot/recipes)
- **Status:** 🟡 Difficulty, raid cap and 4h reset built in `modules/mod-content-scaling` (not yet
  built/playtested). Loot rework **phase 1** (trash mats, Relic Shards, boss crates, Relic Exchange)
  ✅ built in `data/sql/updates/pending_db_world/rev_1797650962606462106.sql`; phase 2 (DE mats, gear
  removal, Essences) 🧭 Planned.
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
- **Difficulty:** ✅ custom constant-multiplier module (`mod-content-scaling`). Not autobalance or
  solocraft: both scale per player count or level, which is the dynamic scaling we reject.
- **Raid cap → 5:** ✅ in the module (entry refused for groups of more than 5).
- **Instance-reset scheduler** (4h cron) + **disable manual reset:** ✅ in the module, with the decided
  mid-run grace.

## Implementation: `modules/mod-content-scaling`
Config: `modules/mod-content-scaling/conf/mod_content_scaling.conf.dist` (every option documented).
How it works, hook by hook: `modules/mod-content-scaling/README.md`.

### Approach
- **Health:** `OnCreatureSelectLevel` (end of `Creature::SelectLevel()`, which runs on spawn and on
  every respawn). The module multiplies create health, the `UNIT_MOD_HEALTH` base value, max health and
  current health. Creatures spawn at full scaled health, and evade and respawn restore the scaled
  value. The core recomputes from the template each time, so the factor never compounds.
  `OnCreatureAddWorld` was not used for this: it does not fire on respawn. `OnAllCreatureUpdate` was not
  used: it fires every tick. Exception: NPC-summoned guardians, whose `Guardian::InitStats` →
  `InitStatsForLevel` runs after `SelectLevel` and resets create health. They are re-scaled once in
  `OnCreatureAddWorld`, only when create health is no longer the value the module set (kept in the
  creature's `CustomData`), so the factor never compounds.
- **Damage:** UnitScript hooks `ModifyMeleeDamage`, `ModifySpellDamageTaken` and
  `ModifyPeriodicDamageAurasTick`. Creature spells use fixed spell base points, so scaling base weapon
  damage at spawn would only cover melee. NPC → player side uses the melee or spell multiplier.
  NPC → NPC (escorts, Medivh's shield, NPC heals) uses the health multiplier, so those fights keep stock
  proportions. A DoT whose NPC caster has despawned (no attacker) on a player-side target uses the
  map's spell multiplier.
- **Percent effects are never multiplied.** The core turns percent-of-max-health damage and heals into
  absolute numbers from the target's own (already scaled) pool before the hooks run, so multiplying
  them again would scale twice. Detected from the spell's effects: periodic percent damage, percent
  heals (`HEAL_PCT`, `HEAL_MAX_HEALTH`, `OBS_MOD_HEALTH`) and leech heals (the leech damage is already
  scaled). Scripted percent spells go in `ContentScaling.NeverScaleSpells`. Multipliers are limited to
  health (0, 10] and damage [0, 10]; damage 0 deals no damage.
- **Category:** from `Map.dbc` (dungeon or raid, normal or heroic) plus `MapDifficulty.dbc` max players.
  Classic 40-man and 20-man raids use difficulty 0, so the max-player count is what tells them apart from
  10-man raids. Per-map overrides: `ContentScaling.MapOverrides = "map:diff|*:hp:melee:spell,..."`.
  - This covers the "one factor per map" part of the recommendation below.
  - **Per-mob-tier factors are not built yet.** They wait for the mob-tier classification in
    [mob-tiers.md](mob-tiers.md).
- **Excluded:** player pets, guardians, totems and minions; charmed units; player-ridden vehicles
  (spell-click vehicles and vehicles a player summoned, such as the Oculus and Eye of Eternity drakes);
  and a config list of entries, which lists those drakes by default.

### Starting numbers and the math
Model: a stock encounter is tuned for a total group output, counted in "DPS equivalents". A DPS counts
1.0, a tank about 0.35 (its damage) and a healer about 0.1. Kill time is unchanged when
`health multiplier = our output / stock output`. Our players are "strong": crafted and upgraded gear,
about 1.25× a typical at-level dungeon DPS and about 1.1× a typical raid DPS, since stock raid tuning
already assumes raid gear.

| Content | Stock group | Stock DPS-eq | Ours | Ratio | **Health** |
|---|---|---|---|---|---|
| 5-man | 1T/1H/3D | 3 + 0.35 + 0.1 = 3.45 | 1 solo × 1.25 = 1.25 | 0.36 | **0.35** |
| 10-man | 2T/2.5H/5.5D | 5.5 + 0.7 + 0.25 = 6.45 | 3×1.1 + 0.35 + 0.1 = 3.75 | 0.58 | **0.50** |
| 20-man | 2T/5H/13D | 13 + 0.7 + 0.5 = 14.2 | 3.75 | 0.26 | **0.30** |
| 25-man | 3T/6H/16.5D | 16.5 + 1.05 + 0.6 = 18.15 | 3.75 | 0.21 | **0.20** |
| 40-man | 4T/8H/28D | 28 + 1.4 + 0.8 = 30.2 | 3.75 | 0.12 | **0.15** |

- **Kill times match stock,** so a solo 5-man takes about as long as a stock group run. That fits the
  ~25-minute solo dungeon assumed in [../balance.md](../balance.md).
- **10-man is set below its ratio (0.50, not 0.58)** because mechanics built for 10 players (tank swaps,
  split phases) still have to be handled by 5.
- **20-man and 40-man are set slightly above their ratios.** These are classic raids with looser stock
  tuning, and players mostly arrive over-levelled.

**Damage** is set by the healing budget, and the tank is the binding constraint:
- **5-man (0.50):** the solo player is tank and healer at once. A plate or hybrid class (warrior,
  paladin, feral, enhancement or shadow with self-healing) self-sustains about 40–50% of a dedicated
  healer, with armor near tank level. Spell damage is not reduced by armor, so the same 0.50 keeps cloth
  classes even with plate against casters. Cloth classes rely on pets, kiting and crowd control. 0.50
  is the upper starting point; lower it if cloth classes cannot survive.
- **10-man (0.45):**
  - Tank healing: 1 healer against about 1.5 healers on the tank in stock, so 0.67.
  - Raid-wide damage: 5 players per healer against 4 in stock, so 0.8.
  - The single tank cannot swap, so debuffs stack on one tank. Blended: 0.45.
- **25-man (0.30):**
  - Tank healing: 1 healer against about 3 tank healers in stock, so 0.33.
  - Raid-wide damage: about 0.84 (5 against 4.2 players per healer).
  - Tank healing is the binding constraint, so 0.30.
  - Check: 25N bosses hit about 1.3× harder than 10N, and 0.30 × 1.3 = 0.39, close to the 10N value of
    0.45. The two sizes stay consistent.
- **20-man (0.40) and 40-man (0.25):** same logic. 40-man has about 8 healers in stock, 3–4 of them on
  the main tank.

**Heroic** (stock heroic has about 2× normal health and about 1.6× normal damage in 5-mans, and about
1.3–1.4× in raids). Heroic stays a clear step above normal but remains doable with one more gear tier:

| Content | Health | Damage | Effective vs scaled normal |
|---|---|---|---|
| 5-man heroic | 0.30 | 0.40 | health 0.30×2 = 0.60 (1.7× the normal 0.35); damage 0.40×1.6 = 0.64 (1.3× the normal 0.50) |
| 10-man heroic | 0.45 | 0.40 | 0.9× the 10N multiplier, about 1.2–1.25× harder than scaled 10N |
| 25-man heroic | 0.18 | 0.27 | 0.9× the 25N multiplier, about 1.2–1.25× harder than scaled 25N |

All of these are **starting constants for playtest**. Change them in the conf, never in code.

### Raid size cap
- **Data was rejected.** `MapDifficulty.dbc` `maxPlayers` is client DBC: changing it needs a client patch
  and would also change the client UI. The server cap would be the same number anyway.
- **The module refuses entry instead.** `OnPlayerCanEnterMap` refuses raid entry when the group has more
  than `ContentScaling.RaidSizeCap` (5) members. Only group members can be inside a group-bound instance,
  so this caps the instance at 5.
- **Required core setting:** `Instance.IgnoreRaid = 1`, so a normal 5-player party (not a raid group)
  can enter raids.

### Global 4-hour reset
- **The core cannot do it with config or data alone.**
  - `InstanceSaveMgr` rounds every reset period down to whole days, with a minimum of 1 day:
    `period = resetTime * Rate.InstanceResetTime / DAY * DAY`.
  - It skips maps whose `MapDifficulty.resetTime` is 0, which means all normal 5-mans.
  - Its reset functions are private.
  - Driving its queue through the public `ScheduleReset` would leave extra day-based events in the queue
    after every reset. Those events would fire unscheduled resets later.
- **The module runs its own wall-clock timer instead,** at 00/04/08/12/16/20 UTC plus an offset.
  - **Warnings** at 15, 5 and 1 minutes, as a server message.
  - **Empty instances reset at the tick.** The module calls the same public core functions as
    `Player::ResetInstances`: `InstanceMap::Reset(INSTANCE_RESET_GLOBAL)`, then
    `DeleteInstanceSavedData` and `UnbindAllFor`. The save list comes from the `instance` table.
  - **Occupied instances reset later,** following the decided grace rule: as soon as they are empty, or
    at tick + 60 minutes at most. Players still inside get the client's "instance will reset" warning
    10 minutes before that deadline. GMs inside do not count. If players are still inside after the
    reset, the module keeps tracking the map and repeats the teleport out every 30 seconds.
  - The save list comes from a raw `SELECT id FROM instance`: `CharacterDatabase` has no prepared
    statement for it and a module cannot add one without a core change.
  - **Missed resets:** the last reset time is stored in `worldstates` row 100001, so a reset that fell
    while the server was down runs at startup.
- **Manual reset off:** the module drops `CMSG_RESET_INSTANCES`.
- **No fresh instances through difficulty or group changes:** before the first boss kill the core still
  resets an instance on a difficulty change (`INSTANCE_RESET_CHANGE_DIFFICULTY`, needs
  `InstanceSave::CanReset()`) and drops temporary binds on group join/leave. The **first player-side
  kill of any creature** in a dungeon or raid now binds everyone inside permanently
  (`PermBindAllPlayers`), which also sets `CanReset()` to false. Later kills bind anyone who entered
  since. Binding on entry was rejected: a player who zones into the wrong copy or difficulty would be
  locked out of it for up to 4 hours.

### Revival haste (Spirit's Haste)
- **Problem (owner playtest, Ragefire Chasm):** after a death, the run from the entrance back through the
  cleared part of the instance is slow and tedious, and it repeats on every retry.
- **Buff:** spell **100103 Spirit's Haste**, +150% run speed (2.5×) for 60 s. Cloned from Sprint (aura
  `SPELL_AURA_MOD_INCREASE_SPEED`), no cooldown, no cost, positive and cancellable. Row in
  `rev_1797806113644073826.sql`; the client patch ships it in `Spell.dbc` for the icon and tooltip.
- **When:** `OnPlayerResurrect` (end of `Player::ResurrectPlayer`), if the player is in a dungeon or raid
  (`Map::IsDungeon()`, never a battleground or arena), the released corpse is on this map and the player is
  more than `ContentScaling.RevivalHaste.MinDistance` (40) yards from it. This is the ghost run: the core
  resurrects a ghost that enters the instance of its corpse at the entrance (`HandleMoveWorldportAck`).
  Reclaiming the corpse (39-yard radius) gives nothing, nor do resurrections without a released corpse
  (resurrect spells before release, soulstone, reincarnation). The areatrigger revive in `MiscHandler`
  happens outside the instance (the player cannot enter), so it gives nothing either.
- **Ends:** on entering combat (`ContentScaling.RevivalHaste.BreakOnCombat`, default on), so it cannot be
  used to run past pulls, and when the player arrives on another map or instance. A relog inside the same
  instance keeps it.
- Resurrection sickness is cast after the hook and does not touch speed. The buff does not stack with
  other run-speed buffs (the core uses the highest `MOD_INCREASE_SPEED`); mounts are not allowed indoors.
- Code: `modules/mod-content-scaling/src/mod_content_scaling_revival_haste.cpp`, its own `PlayerScript`.

### What remains
- Build and playtest. Tune the multipliers per category, then add per-map overrides for outliers.
- Per-mob-tier multipliers, once mob tiers are classified.
- Find scripted encounters that set health themselves or need 10/25 players (tank swaps, soaks,
  shared-health bosses). Add each to `ContentScaling.ExcludeEntries`, give it a map override, or fix it
  with a per-encounter script.
- Loot rework phase 2 (Essences, disenchant-equivalent mats, boss gear removal): see "Loot rework phase 1".
- Cosmetic: the client lockout panel shows the core's reset times (3 days for normal, daily or weekly for
  heroic and raid), not the 4-hour cycle.
- A wipe during the grace window counts as empty: once everyone releases, the instance resets before
  they run back. A minimum-empty delay would fix it if playtests complain.
- **Extended raid lockouts are wiped** by the 4-hour reset (`UnbindAllFor` removes extended binds too).
- **First boot with the module resets every existing lockout** (the stored last-reset time starts at 0,
  so the startup catch-up reset covers all instances).
- **Normal-mode permanent binds affect the dungeon finder:** LFG does not treat a normal 5-man bind as a
  lock, so a bound player can be matched into another copy of the same dungeon and then cannot enter it
  until the next global reset.
- **The raid cap counts offline members** (`Group::GetMembersCount()` is the whole roster).
- Server config: add `Instance.IgnoreRaid = 1` to `design/server-config.md`.

## Data / loot 🟢
- Rework boss loot to **mats (+ tokens)**; remove gear drops. Phase 1 built (below); gear drops became
  recipe drops in the craft conversion (below).

### Loot rework phase 1 (built)
Owner playtest: Ragefire Chasm trash gave nothing worth fighting for. Built as one generated migration,
`data/sql/updates/pending_db_world/rev_1797650962606462106.sql` (data only; existing loot rows
untouched, every DELETE names custom ids).

**Themed trash mats.** Trash = spawned only in 5-player dungeon maps (Map.dbc instance type 1), rank 0/1,
not a boss or a boss's heroic template, attackable (no non-attackable / immune-to-PC / not-selectable unit
flag), no npcflag, no trigger/civilian flag, not a vehicle. Templates whose lootid is shared with anything
that does not qualify the same way are skipped. Families (deliberately narrow, no double dipping):

| Family | Creatures |
|---|---|
| Miner (ore + stone, crate gems) | trogg / kobold models; earth / fire / stone / golem elementals; giants; mechanicals |
| Herbalist (herbs, crate rares) | plant models: lasher, treant / ancient, bog beast, fungal giant (checked first) |

- **Contents:** reference `9100000 + family*10 + tier` = one of the crate tier's base mats (weighted like
  the crate's base counts), 1–2; reference `9100100 + family*10 + tier` = one item from the crate's rare
  pool (same relative odds), 1. Herbalist T1 has no rare pool, so no rare roll.
- **Rates:** elites 35% base + 2% rare (≈ 0.55 mats per kill); non-elite swarm adds 12% + 1%.
- **Tier:** Classic = crate band of the mob's max level (≤15 T1, ≤30 T2, ≤40 T3, ≤50 T4, else T5);
  TBC maps T6; WotLK maps T7. Heroic templates copy their normal template's rows.
- **Expected per full clear** (themed mats / gem-rares): Ragefire Chasm 29 / 1.1 (3 trash entries);
  Wailing Caverns 22 / 1.0; Uldaman 52 / 2.0; Gnomeregan 89 / 3.4; Maraudon 70 / 2.7; BRD 53 / 2.0;
  Dire Maul (all wings) 92 / 3.9; Underbog 15; Botanica 10; Nexus 17; Halls of Stone 16; Halls of
  Lightning 12. Humanoid/undead dungeons get none (they drop cloth). Native cloth is far above the
  balance.md "~40 trash mats" already (RFC ≈ 110 Linen on a full clear), so the cap on trash mats is the
  4-hour reset, not the drop table.

**Relic Shards and boss crates.** Items 100600 Azerothian / 100602 Outland / 100604 Northrend Relic Shard:
class 7/11 (Trade Goods, Other), rare, BoP at first; the craft conversion made them tradeable. Stack
100, no vendor value, enchanting-shard icons (Large Brilliant / Large Prismatic / Dream Shard displays).
- Every dungeon boss drops **1 shard of its map's expansion, 2 from the final boss, +1 on heroic**, and
  **one profession crate** at 100% (reference `9100200 + tier`: one of the 6 playable families, equal
  odds, Woodcutter withheld). Crate tier = Classic band of the boss level; T6 TBC, T7 WotLK.
- **Bosses:** `instance_encounters` kill credits (`DungeonEncounter.dbc` maps them to 5-man maps; heroic
  credits are folded to the normal template). **Final boss** = `lastEncounterDungeon` ≠ 0 (the LFG
  wing end, so Scarlet Monastery, Dire Maul, Maraudon, BRD and BRS have one per wing). Heroic-only bosses
  (Anzu, Yor, Porung, Eck, Amanitar, Stoutbeard/Kolurg) get the heroic count.
- **Added by hand:** spell-credit kills The Prophet Tharon'ja and The Black Knight; all 6 Violet Hold
  portal bosses (DBC credits only Erekem and Moragg); Commander Kolurg. **Chests** get the rows instead:
  Reinforced Fel Iron Chest (Vazruden, whose normal/heroic share one lootid), Dark Runed Chest
  (Mal'Ganis), Tribunal Chest, Champion's / Eadric's / Confessor's Cache, The Captain's Chest (HoR).
- **Skipped:** Ring of Law (credit is the announcer Grimstone; the arena boss is random); rank-3 or
  instance-bind creatures that are not encounters (event NPCs: Medivh, Lich King, Sylvanas, the Pinnacle
  kings, Nefarius, holiday Apothecary Hummel); Drakkari Colossus is neither trash nor boss (its encounter
  credit is the Elemental).
- **Shards per normal run:** RFC 5, Deadmines 8, Uldaman 8, Ramparts 4 (2 + chest), Utgarde Keep 4 (heroic 7) —
  balance.md wants 10–12 per hour at ~25-minute runs.
- Boss gear drops: replaced by recipe drops, see "Craft conversion" below.

**Relic Exchange** (early use for shards): repeatable quests 100401–100407 = tier 1–7, turn in 1 shard
for a choice of the 6 playable crates of that tier. T1–T5 cost an Azerothian shard (levels 1–15, 10–30,
25–40, 35–50, 45+) at the eight capital cloth quartermasters; T6 an Outland shard (58+) at Nakodu, Lower City
Quartermaster, Shattrath; T7 a Northrend shard (68+) at Archmage Alvareaux, Kirin Tor Quartermaster,
Dalaran (both got the quest-giver flag). No XP or money. Pinned in `custom_quest_reward_exempt`.
- Map which mats each **mob tier** drops → the top recipe/enhancement tiers (see
  [mob-tiers.md](mob-tiers.md)).

### Boss-themed recipes (pilot: Ragefire Chasm)
Owner request (third playtest): each dungeon gets a flavoured token, and its bosses' gear becomes craftable.
Built in `data/sql/updates/pending_db_world/rev_1797728009172667932.sql` (data only; DELETEs name only
custom ids).

- **Token:** **Ragefire Ember** 100606, "A coal from the fires beneath Orgrimmar. It is still warm."
  Trade Goods / Other, uncommon, BoP (tradeable since the craft conversion), stack 100, no vendor value,
  fire-mote icon. Drops at 100% from every RFC boss with the same counts as the shards: Oggleflint,
  Jergosh, Bazzalan 1, Taragaman 2 (5 per run).
- **Crafts** (spell = recipe item + 3000, `skilllineability_dbc` id = spell id): each makes 1 of the stock
  boss item. Skill 90 to learn; yellow 110, green 125, grey 140 (skill-ups up to the 100 gate and past it).
  Cost = 3 Embers + 1 Azerothian Relic Shard + base mats a bit above a stock green of skill 90–110.

  | Spell | Recipe item | Profession | Makes | Base mats |
  |---|---|---|---|---|
  | 104000 | 101000 Plans: Chanting Blade | Blacksmithing (anvil, hammer) | 14151 Chanting Blade | Bronze Bar ×8, Weak Flux ×4, Shadowgem, Medium Leather ×2 |
  | 104001 | 101001 Plans: Cursed Felblade | Blacksmithing (anvil, hammer) | 14145 Cursed Felblade | Bronze Bar ×10, Weak Flux ×4, Moss Agate, Medium Leather ×2 |
  | 104002 | 101002 Pattern: Cavedweller Bracers | Leatherworking | 14147 Cavedweller Bracers (mail) | Medium Leather ×8, Bronze Bar ×2, Fine Thread ×2 |
  | 104003 | 101003 Pattern: Robe of Evocation | Tailoring | 14150 Robe of Evocation | Bolt of Woolen Cloth ×6, Fine Thread ×3, Shadowgem |
  | 104004 | 101004 Pattern: Crystalline Cuffs | Tailoring | 14148 Crystalline Cuffs | Bolt of Woolen Cloth ×4, Fine Thread ×2, Tigerseye |
  | 104005 | 101005 Pattern: Subterranean Cape | Tailoring | 14149 Subterranean Cape | Bolt of Woolen Cloth ×5, Fine Thread ×2, Gray Dye |

- **Recipe items:** class 9 like stock plans/patterns (spell 483 consumes the item and teaches the craft),
  **BoE**, uncommon, requires the profession at 90. AcquireMethod 0: no trainer, no auto-learn. The pilot
  drop group 9101000 (Taragaman 100%, Jergosh 25%) was retired by the craft conversion. Each recipe now
  drops in place of its item, at that item's stock chance (Jergosh 20/40/40%, Taragaman 20/40/40%).
- **Binding:** all six boss items were stock BoP. The craft conversion makes them BoE (dungeon gear) and
  turns their boss drops into these recipes. The Ember became tradeable.
- **Client:** the spells, skill line rows and items flow into `patch-enUS-4.MPQ` through
  `apps/client-patch/build_client_patch.py` (ids ≥ 100000); the worldserver needs a restart for the DBC rows.

**Roll-out pattern for the next dungeons** (replaced by the craft conversion below, which did every dungeon
and raid at once with its own id scheme):
1. Token = next free item id from 100607, named after the dungeon with flavour text; drops from every boss
   with the boss's Relic Shard count (1, final boss 2, +1 heroic).
2. One craft per boss gear item (or a curated subset for gear-heavy dungeons), assigned to the profession
   that makes that armor/weapon type; recipe items take the next block in 101000+, spells = item + 3000.
3. Skill: required ≈ the dungeon's item level band in skill (RFC ilvl 18 → 90), yellow +20, green +35,
   grey +50; keep it under the next milestone gate where possible.
4. Cost: 3 tokens + 1 Relic Shard of the expansion + base mats a bit above a stock green of that skill.
5. One reference group per dungeon in 9101000+: final boss 100%, one mid boss 25%.

### Craft conversion (built)
Owner decision (2026-12-19): gear stops dropping and becomes craftable. Generated by `apps/craft-conversion`
into `data/sql/updates/pending_db_world/rev_1797736111634163044.sql`. The revert, `apps/craft-conversion/revert.sql`,
is not a pending update. The Ragefire Chasm pilot above is the template for every dungeon and raid.

**What converts.** Weapons and armor (class 2/4) of quality green to epic that can be equipped. Shirts,
tabards, misc weapons, fishing poles and quest items are skipped. Legendaries stay (open question).
- **Boss loot** (dungeon and raid bosses, boss chests, references only bosses use): green, blue and epic.
- **Everything else** (world mobs, trash, chests, containers, pickpocketing, world-drop references): blue
  and epic only. Greens and whites stay as drops.
- **Left alone:** spell loot holds craft outputs (64051 Rituals of the New Moon creates 45854 through it), and
  skinning loot has a single gear row, Loque'Nahak's Pelt.
- The loot row keeps its chance, group, reference and counts. Only the item changes to the recipe, and the
  comment becomes `<source> - <recipe>` (for example `Edwin VanCleef - Plans: Cruel Barb`, `World drop -
  Plans: Aegis of Stormwind`). 12,065 rows convert: reference 6,481, creature 3,928, gameobject 1,535,
  item 121. Kept: 20,047 non-boss green rows, plus 10 legendary, 294 quest-item, 5 shirt/tabard,
  5 non-equippable and 2 misc rows.
- **Conditions follow the row.** 248 `conditions` rows gate converted loot rows (creature loot type 1: 18,
  reference loot type 10: 230). Examples are the Trial of the Crusader faction splits, the Zul'Aman hostage
  loot and Winter Veil items. Their `SourceEntry` moves to the recipe item, and `SourceGroup` stays the same.
  The stock rows are kept in `custom_craft_condition_backup`. No loot condition (types 1–12) points at a
  missing loot row afterwards.
- **Mixed references** (210 world-drop references that bosses also use, for example 30171 under
  Ragnaros) count as world drops. Their 3,841 green rows stay, so boss loot still rolls world greens
  through them. Every reference only bosses use has no green+ gear left.
- Boss detection is the same as phase 1, extended to raids: encounter kill credits on dungeon and raid maps,
  the manual list, summoned raid bosses (Ahn'Qiraj, Karazhan event bosses, Hyjal), and rank 3 /
  instance-bind families spawned only in instance maps. Boss chests are listed by hand (unspawned or
  transport chests such as the Gunship Armory, Ulduar caches, Trial of the Crusader caches and tributes) or
  found as chests spawned only in instance maps where at least half the gear is BoP blue+.

**Recipes.** One recipe per converted gear item: 8,689 items. 8,683 are new, and the six RFC items reuse
101000–101005. Recipe item = craft spell = `skilllineability_dbc` id, 110000+, pinned in
`apps/craft-conversion/ids.json`.
- **Profession:** cloth and cloaks: Tailoring. Leather and mail: Leatherworking. Plate, shields and melee
  weapons (including daggers, fist weapons, polearms, thrown): Blacksmithing. Guns and crossbows:
  Engineering. Bows: Leatherworking. Staves, off-hands, relics, idols, totems and librams: Inscription.
  Woodworking has no client skill line, so bows and staves wait for it. Wands: Enchanting. Rings and necks:
  Jewelcrafting. Trinkets: Alchemy for caster trinkets, Engineering for the rest. Caster means intellect,
  spirit, spell power, healing, mana regeneration, spell hit/crit/haste, or an on-use or proc spell that
  heals, restores mana or raises those stats. A tie is settled by the item's class restriction (priest,
  mage and warlock only means Alchemy), and Engineering otherwise.
  Other held items (flowers, costume pieces): Tailoring.

  | Profession | Recipes | green / blue / epic outputs |
  |---|---|---|
  | Blacksmithing | 2,759 | 61 / 853 / 1,845 |
  | Leatherworking | 2,666 | 70 / 777 / 1,819 |
  | Tailoring | 1,716 | 47 / 535 / 1,134 |
  | Jewelcrafting | 752 | 9 / 257 / 486 |
  | Inscription | 347 | 12 / 142 / 193 |
  | Engineering | 250 | 4 / 77 / 169 |
  | Alchemy | 104 | 0 / 24 / 80 |
  | Enchanting | 89 | 3 / 42 / 44 |

  By expansion: Classic 2,259, TBC 2,042, WotLK 4,382. By source: raid 3,658, dungeon 1,944, tier 1,471,
  world 1,616.
- **Recipe item:** shaped like stock recipes: class 9 with the profession's subclass, spell 483 teaches the
  craft, profession and rank required, **BoE**. Uncommon, or rare when the output is epic. Named Plans,
  Pattern, Schematic, Design, Formula, Recipe or Technique. Item level follows stock recipes: skill ÷ 5 up
  to 300 (60), then 74 at 375 and 82 at 450. Sells for 1/10 of the output's vendor price, but at least
  2 copper × item level² (8s at ilvl 20, 1.28g at ilvl 80).
- **Craft spell:** a copy of a stock craft of the profession, so tools, focus, cast time and visual come with
  it: 3292 BS, 2149 LW, 2386 Tailoring, 3956 Engineering (Green Tinted Goggles: Arclight Spanner, no
  anvil), 25280 JC, 14293 Enchanting, 11459 Alchemy, 59475 Inscription. Guns and crossbows copy 3936 Deadly
  Blunderbuss instead (anvil, hammer and spanner), as every stock gun craft needs the anvil. It creates 1 of
  the stock item. AcquireMethod 0, so recipes are the only way to learn it.
- **Skill** from item level. Classic: 5 × ilvl, capped at 300 (RFC ilvl 18 → 90). TBC: 300–375 over
  ilvl 66–115. WotLK: 350–450 over ilvl 130–200. Yellow at +20, grey at +50.

**Costs.** An item that also drops outside boss loot (world mobs, trash, chests, world-drop references)
is costed as **world**, so 13066 Wyrmslayer Spaulders cost Mithril and a grinding stone rather than
Blackwing Scales. Otherwise the source is the item's raid if it has one, then its dungeon (most common boss
source, lowest map on a tie). Base mats come from the profession's tier table: bars for
BS/Engineering/JC, leather, cloth bolts, dusts, herbs, inks. Tiers follow the Salvage bands; TBC is T6 and
WotLK is T7. Counts are green 3, blue 5, epic 7, +2 for 2H, chest, legs and robes. That is about 1.5–2×
what Salvage returns. A secondary mat is added: grinding stone, parts, gem, thread, lesser essence, vial
or parchment.

| Source | Extra cost (on top of base + secondary mats) |
|---|---|
| Dungeon | instance tokens: green 2, blue 3, epic 4 (+1 epic from a final boss, +2 heroic); blue and epic also 1 Relic Shard of the expansion |
| Raid | instance tokens: green 3, blue 4, epic 5 (+1 on 25-man or 10-heroic, +2 on 25-heroic); 1 essence (2 for epics from 25-man or heroic) |
| World | no token; epics add the tier's rare mat (Shadowgem … Arcane Crystal, Living Ruby, Scarlet Ruby) |
| Tier | the vendor exchange's full cost (tier token; for T10 heroic also the base piece; Trophy of the Crusade pieces also the emblems) + 2 essences + epic base mats |

Examples (from `apps/craft-conversion/report.json`):

| Item | Recipe | Cost |
|---|---|---|
| Cruel Barb (VanCleef, blue) | 110153 Plans, BS 120 | Bronze Bar ×5, Coarse Grinding Stone ×2, Defias Doubloon ×3, Azerothian Relic Shard |
| Drake-Mounted Crossbow (Ingvar heroic, epic) | 114442 Schematic, Eng 450 | Saronite Bar ×7, Handful of Cobalt Bolts ×2, Utgarde Rune ×7, Northrend Relic Shard |
| The Decapitator (Malchezaar, epic) | 112825 Plans, BS 375 | Adamantite Bar ×7, Mote of Earth ×3, Karazhan Tome Page ×5, Fel-Touched Essence |
| Glorenzelg (Lich King 25H, epic 2H) | 118006 Plans, BS 450 | Saronite Bar ×9, Crystallized Earth ×3, Frozen Throne Shard ×7, Titanic Essence ×2 |
| Heroes' Dreadnaught Helmet (T7) | Plans, BS 450 | Saronite Bar ×7, Crystallized Earth ×3, Helm of the Lost Protector, Titanic Essence ×2 |

**Instance tokens.** 100607–100679, one per dungeon or raid, first assigned in map-id order and now pinned in
`ids.json`, so a later instance takes the next free id and never shifts the others. Heroic, 10 and 25 share
one token. RFC keeps the Ragefire Ember 100606. Dungeon tokens are uncommon and raid tokens rare. All are
Trade Goods, stack 200, unbound, and have no vendor price. Each has a name and a one-line flavour in the
Ember's style, for example Defias Doubloon, Scarlet Insignia, Molten Core Fragment, Karazhan Tome Page,
Utgarde Rune and Frozen Throne Shard. Full list: `apps/craft-conversion/tokens.py`.
- **Dungeon bosses** drop their token next to the Relic Shard, with the same count: 1, 2 from a final boss,
  +1 heroic. Boss chests that had no shard row get the same count: BRD Relic Coffer, Chest of the Seven and
  Secret Safe, Gordok Tribute, Sothos and Jarien's Heirlooms, Lord Valthalak, Cache of the Legion, Cache of
  Eregos, Ice Chest.
- **Final bosses:** the encounter data's last boss per wing or raid, the phase-1 hand list, and Yogg-Saron
  and Algalon (Ulduar has no last-encounter flag; Algalon's Gift of the Observer is a final chest). Onyxia,
  Malygos, Sartharion and Toravon are already final in the data.
- **Raid boss loot** (every creature or chest whose loot now drops recipes): 3 tokens (final 5), +1 on
  25-man or 10-heroic, +2 on 25-heroic. Plus 2 essences of the expansion (final 4), +1 on 25-man or heroic.
  A Molten Core clear gives about 32 tokens and 22 essences, which is about 6 epic crafts in tokens.
  With the raid cap of 5 that is about one item per player per clear, as the owner asked ("one item's worth
  for the group").
- **Raid essences:** 100601 Primordial (Classic), 100603 Fel-Touched (TBC), 100605 Titanic (WotLK). Epic,
  unbound, stack 200.
- 967 token and essence loot rows are added, all at 100%.

**Tier tokens.** The 124 class-15 tier tokens (T4–T10 Fallen/Vanquished/Forgotten/Lost/Wayward/Grand,
Marks of Sanctification, Trophy of the Crusade) still drop from bosses. They are now unbound reagents.
- Each of the 1,471 pieces they bought becomes a craft. The profession follows armor type: plate is
  Blacksmithing, leather and mail are Leatherworking, cloth is Tailoring. This includes the Merciless
  Gladiator pieces some token vendors sold.
- The 2,016 token-exchange vendor rows are removed (backed up). Instead, the same 39 vendors sell the
  recipes in the same slots for gold: ilvl ÷ 2 gold, at least 20 (T4 60g, T10 125–135g).
- The stock data has the Exotic Gear Purveyor exchanging T4 tokens for Gladiator pieces, so it now sells
  those Gladiator recipes. This is left as the stock data has it.
- Classic T1/T2 drop directly from bosses and convert like any boss gear.

**Binding.** Converted items that drop only in dungeons (no raid source) become **BoE**, so the crafted copy
can be sold. Raid and tier gear stays BoP. If an item drops in both, raid wins.
- Recipes are BoE. Instance tokens, essences, Relic Shards 100600/100602/100604, the Ragefire Ember and the
  tier tokens are unbound and tradeable.
- 2,219 `item_template.bonding` changes, all backed up in `custom_craft_item_backup`.

**Backup and revert.**

| Table | Holds |
|---|---|
| `custom_craft_loot_backup` | Every stock loot row that changed (12 tables; `TableName` + key) with its replacement `NewItem` |
| `custom_craft_item_backup` | Stock `bonding` of every item whose binding changed |
| `custom_craft_vendor_backup` | Every removed token-exchange row |
| `custom_craft_condition_backup` | Every stock loot condition moved to a recipe (`NewEntry` = recipe item) |
| `custom_craft_added_loot` | Token and essence rows that were added |
| `custom_craft_recipe` | Gear item → recipe item, spell, skill line, source, `Custom` (1 = made by the file) |

The file first restores everything from these tables, then transforms again, so applying it twice gives the
same tables (checked with `CHECKSUM TABLE`). `revert.sql` returns every touched table, including
`conditions`, to its stock checksum and drops the custom tables. A re-apply puts the backup back over any
upstream change to a converted row. The generator warns when a backed-up row no longer matches the DB
(see `apps/craft-conversion/README.md`).

**Notes.**
- mod-salvage needed no change. It finds the new crafts (it scans every spell), so converted items now count
  as crafted. They salvage for at most 25% of the main reagent. That also applies to a world green that
  became a recipe elsewhere.
- The RFC pilot drop group 9101000 is retired. Its rows are gone from the DB, and the pilot file only
  deletes them now. The six RFC recipes drop in place of their items (Jergosh: Chanting Blade 20%,
  Cavedweller Bracers 40%, Robe of Evocation 40%; Taragaman: Cursed Felblade 20%, Crystalline Cuffs 40%,
  Subterranean Cape 40%).
- Badge and emblem vendor gear is out of scope (follow-up bead).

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
- ~~Which difficulty approach — static retune vs constant-multiplier module?~~ **Decided:**
  constant-multiplier module `mod-content-scaling` (per category + per-map overrides), see
  DECISIONS.md.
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
