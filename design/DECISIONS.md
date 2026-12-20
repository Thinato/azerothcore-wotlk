# Decisions Log

Running log of design and balance decisions made during implementation. Newest last.
Format: **date — area — decision.** *Why:* reasoning.

- **2026-12-17 — IDs —** Custom ID ranges fixed in [id-ranges.md](id-ranges.md). Crates use
  `100000 + family*10 + tier`. *Why:* deterministic IDs let quest, loot and docs reference crates without lookup.
- **2026-12-17 — Node respawn —** Gathering nodes (mining veins, herb nodes, fishing holes) get `spawntimesecs` halved with a
  60s floor (never raised), via `rev_1786467768969355001.sql`. Nodes are identified by `gameobject_template` type 3 with a
  Lock.dbc skill lock of index Mining(3)/Herbalism(2), plus type 25 fishing holes. Originals live in
  `custom_gameobject_respawn_backup` for revert. *Why:* small population needs noticeably faster respawn; halving keeps
  relative rarity (rare nodes stay rarer than common ones) and a floor avoids instant-respawn farming. Pool tables have no
  timers, so they were not touched.
- **2026-12-17 — Config —** Death Knight disabled through `CharacterCreating.Disabled.ClassMask = 32`; all config
  overrides are collected in [server-config.md](server-config.md). *Why:* one place to check when deploying.
- **2026-12-17 — Profession slots —** The slot system is the module `mod-profession-slots`. It takes
  over the core's free-primary-profession counter (`PLAYER_CHARACTER_POINTS2`): free = slots for the
  character's level minus primary skill lines known. It recalculates on login, on level change, and
  when a primary skill line is added or removed. No core edit. *Why:* the trainer (server) and the
  trainer window (client) both read only this counter, so owning it lifts the 2-cap cleanly and
  survives upstream rebases.
- **2026-12-17 — Profession slots —** `MaxPrimaryTradeSkill` is recommended at `6` (the schedule's
  highest slot count) but not required, because the module overwrites the counter after every core
  change. *Why:* keeps the counter sensible before `OnPlayerLogin` runs and if the module is disabled.
- **2026-12-17 — Fishing —** For now Fishing **stays secondary and does not use a slot** (stock
  SkillLine category 9). Making it use a slot needs data only: `skillline_dbc` and the client
  `SkillLine.dbc` category 9→11 for skill 356; the module counts it automatically. *Why:* the user has
  not yet answered the open question in `professions/fishing.md`, and keeping stock is the reversible
  default.
- **2026-12-17 — Starting profession —** Druids start with **Herbalism (2366)** until Woodcutting
  exists (`ProfessionSlots.StartingSpell.Druid`). Starting professions are taught on first login with
  `learnSpell` on the rank-1 skill spell (Mining 2575, Herb Gathering 2366, Skinning 8613). *Why:*
  Herbalism fits the nature theme, and `learnSpell` gives the same result as buying Apprentice from a
  trainer.
- **2026-12-17 — Death Knight —** Disabled through the core setting
  `CharacterCreating.Disabled.ClassMask = 32`, not module code. *Why:* the setting already exists, so
  there is nothing to maintain.
- **2026-12-17 — Profession crates —** The 49 crates are `class` 15 with `ITEM_FLAG_HAS_LOOT` (right-click
  to open, like Blizzard lockboxes), BoP, stack 1, `SellPrice` 0, and display 8928 (Heavy Crate). Names follow
  `<Family>'s Crate (Tier N)`. RequiredLevel is about 5 levels below each band's start (1/10/25/35/45/58/68).
  *Why:* no script or spell is needed. An unsellable BoP crate cannot be turned into gold. The level
  slack covers quests turned in slightly early.
- **2026-12-17 — Profession crates —** Loot model: base mats are ungrouped at 100% (counts add up to 6 min,
  10–11 max), plus **one** rare roll (`GroupId` 1) of 1–2 items, so every crate gives 6–12 mats (avg
  ~8.2). The rare chance per crate equals the chance on a single node (gems 0.25–3%, lotus 2–3%,
  next-tier ore/cloth/wood 10–15%), not 3×. *Why:* the average is about 70–90% of three nodes and there
  is one rare roll instead of three, so crates top up gathering and never beat it, as decided. A
  guaranteed base avoids "empty" crates.
- **2026-12-17 — Profession crates —** Crate rares use only existing Blizzard items. No item in
  100200–100399 was created. Draft entries were remapped where an item does not exist or has the wrong
  level: Mutton/Meaty Slab → real meats, Cook T3/T4 lists → level-matched meats, Deviate Fish T5 → T2
  rare, "TBC epic gems" → vein uncommon/blue gems, Frostweave motes → Crystallized Shadow/Life/Fire.
  *Why:* real items need no client patch and fit existing recipes. Details are in
  [features/profession-crates.md](features/profession-crates.md).
- **2026-12-17 — Woodcutting items —** 22 server-side items were created: logs 100100–100110 and
  saps/resins 100120–100130, in the order of the canonical table in `professions/woodcutting.md`
  (class 7/11, stack 20). There is no client `Item.dbc` row yet; the client shows them through the item
  query. Woodcutter's Crate T6/T7 follow the Mining pattern: two base woods (Fel + Terokkar;
  Northern Pine + Crystalsong) with the top wood (Netherwood; Frostwood) as a 10% bonus. *Why:* this
  answers the woodcutting doc's open question the same way the Miner's Crate spreads ores across an
  expansion.
- **2026-12-17 — Quest rewards — crate slots —** Every transformed quest offers all six *playable* crate
  families (Miner, Skinner, Tailor, Herbalist, Fisher, Cook) in choice slots 1-6, at the quest's tier.
  Woodcutter's Crate is withheld until Woodworking is playable. After that, 7 families rotate into 6
  slots by `QuestID mod 7`. *Why:* the player picks the profession they are leveling, so every slot is
  a real choice and no profession is locked out of any quest.
- **2026-12-17 — Quest rewards — recipe choice —** Curated in `custom_quest_recipe_choice`. A recipe
  takes slot 6 and drops one family, chosen by `QuestID mod 6` so the dropped family rotates. The
  seed is 7 quests, one real vendor recipe per tier. *Why:* there are no invented items, and
  curation stays a data task.
- **2026-12-17 — Quest rewards — who gets crates —** Only quests whose original rewards were entirely
  gear or consumables (weapon, armor except shirts/tabards, consumable except "other",
  ammo/quiver; below epic; not quest-referenced) are transformed. That is 1246 of 9464 quests. Quests
  with no item rewards stay unchanged. *Why:* crate volume follows Blizzard's original gear pacing, so
  crates supplement gathering instead of replacing it.
- **2026-12-17 — Quest rewards — exemptions —** Exempt: class, profession/holiday sorts, repeatable,
  daily, weekly and monthly quests, autocomplete/PvP/raid/world-event/legendary/Dungeon Finder quests,
  `QuestLevel <= 0`, attunement chains (recursive to their first quest), recipe rewards, delivery-only
  quests, and any quest with a protected reward (bags, class 15 misc/satchels, gems, trade goods,
  keys, quest-start items, epics). *Why:* the brief said to exempt when unsure. Bags and satchels can be
  curated later.
- **2026-12-17 — Quest rewards — money —** `RewardMoney += min(50% of removed vendor value, tier cap)`.
  Caps by tier: 1s / 5s / 15s / 30s / 60s / 1g50s / 3g. Measured average top-up runs from 43c (T1) to
  2g12s (T7). Money never decreases. *Why:* this replaces part of the lost vendor value, and the
  crate already pays the rest in materials.
- **2026-12-17 — Quest rewards — reversibility —** `custom_quest_reward_backup` is written once and
  never overwritten. The migration is declarative: it always recomputes from the snapshots and restores
  any snapshotted quest that classifies as exempt. Reverting one quest means restoring it from the
  snapshot and pinning it in `custom_quest_reward_exempt` (snippet in quest-reward-rework.md). *Why:*
  re-running is safe and a revert stays in place.
- **2026-12-17 — Crafting XP —** XP per action = `Fraction × XPForLevel(Leff) × LevelsPerSkillPoint(refSkill)
  × ColorMult`, with refSkill = recipe/node yellow threshold and Leff = min(recipe level, player level).
  *Why:* expressing XP as a share of the level the skill maps to keeps the same share in every band
  (absorbs the 60→70 / 70→80 XP jumps) and makes low recipes pay low-level amounts.
- **2026-12-17 — Crafting XP —** Color multipliers = stock skill-up chances (1 / 0.75 / 0.25 / 0).
  *Why:* expected XP per skill point is then color-independent, so green farming is never better than
  leveling and a profession's total XP is bounded by its skill points.
- **2026-12-17 — Crafting XP —** No XP when the skill is at its current max (rank cap or absolute cap),
  `CappedSkillMultiplier = 0`. *Why:* orange recipes frozen at a rank cap were the only unbounded
  repeatable XP source; closing it keeps "no per-player throttles" safe.
- **2026-12-17 — Crafting XP —** Defaults: crafting 15 % per profession leveled in band, gathering half
  of that (7.5 %), kill XP × 0.5 in the module (`Rate.XP.Kill` stays 1). *Why:* with 2 crafting + 1
  gathering this gives ≈ quests 50 / crafting 25 / kills 15 / gathering 6 / explore 4 %.
- **2026-12-17 — Crafting XP —** Fishing XP implemented but off by default. *Why:* no node respawn and
  easily automated; gathering-style bands are kept for when we want it.
- **2026-12-17 — Crafting XP —** Skill→level map is a conf string (`1:1,300:60,375:70,450:80`).
  *Why:* the planned cap raise (350/700/1000) only needs a conf change, not code.
- **2026-12-17 — Upgrade kits —** 8 kit lines (BS Plating + Honing, Tailoring, LW, WW, Engi, JC, Inscription) × 11 tiers;
  every gear slot except shirt/tabard has a kit. Mail takes BS or LW kits. *Why:* no gear slot without an upgrade path, less single-crafter dependency.
- **2026-12-17 — Upgrade kits —** Kit tier must be ≥ item tier (RequiredLevel/ItemLevel ceilings); steps 1–4 cost 1/1/2/2 kits; kits use 12/10/8 base mats (Classic/TBC/WotLK) and **never rare mats**. *Why:* leveling never stalls on RNG; Masterful+ ≈ 50–70 mats per item.
- **2026-12-17 — Upgrade kits —** Godly/Mythical need catalysts: Godly = 2 top kits + 2 Relic Shards + 1 line rare; Mythical = Godly + 1 raid Essence + 1 line rare; endgame items only. *Why:* ties the chase to dungeons/raids without raid-only gating.
- **2026-12-17 — Upgrade kits —** Joinery (WW) rejects ammo (class 6) and any stackable item; all wands and thrown count as wooden weapons. Engi consumable kits stop at Masterful+. *Why:* the "not ammo" rule as one checkable condition.
- **2026-12-17 — Enhancements —** Launch stat curve +5/10/16/22/30/38/48/60% of the item's own stats; tag colors green/blue/purple/orange; tag via AddOn tooltip hook. *Why:* concrete numbers to playtest; AddOn ships anyway.
- **2026-12-17 — Boss mats —** Relic Shards (dungeon bosses: 1/boss, 2 final, +1 heroic) and Essences (raid bosses: 2/boss, 4 final, split), IDs 100600–100605. 6 shards → 1 Essence by exchange quest. *Why:* deterministic tokens; dungeon-only players can still reach Mythical.
- **2026-12-17 — Boss loot —** Bosses keep the disenchant-equivalent mats of the gear they used to drop. *Why:* removing gear drops would otherwise starve Enchanting.
- **2026-12-17 — Milestone gates —** Gate every 100 skill; skill max = min(100 × (gates+1), expansion cap by level: <58 → 350, 58–67 → 700, ≥68 → 1000). Gate 1000 = Mastery (tabard + perk). Module for the max, data for quests. *Why:* enforces 350/700/1000 with no extra quest chain.
- **2026-12-17 — Milestone gates —** Per primary profession totals: 916g, 23 Relic Shards, 30 Artisan's Seals, 15 rares, cross-profession items; secondaries get a light gate. No gate needs raid mats. *Why:* ~3–4 h extra per profession, varied effort, soloable.
- **2026-12-17 — Commissions —** Repeatable trainer commissions (craft for another profession's trainer) give 2 Artisan's Seals, no daily cap; seals buy rares at ~farming parity. *Why:* cross-profession task that works on an empty server; bad-luck floor for every rare.
- **2026-12-17 — Skill gain —** 1 point per skill-up in 1–349, 2 points in 350–1000 (crafting + gathering), via module hook; global SkillGain stays 1. *Why:* TBC/WotLK bands are 4–5× retail length; this halves that to ~2×.
- **2026-12-17 — Balance —** Recipe rule: leveling-path recipes average 3/4/5 base mats per craft (Classic/TBC/WotLK), ~3,250 mats per crafter 1→1000. *Why:* a gatherer leveled alongside (~2,600 mats) + crates covers it.
- **2026-12-17 — Balance —** No rare mat in a required leveling recipe; every rare has ≥2 sources + the seal floor; 4→1 upward conversion for proc mats inside an expansion. *Why:* small population can't rely on a market.
- **2026-12-17 — Grind fixes —** Band reagents moved off rares: Alchemy/Inscription 920–1000 (Frost Lotus), BS/Engi 920–1000 (Titansteel/Titanium), LW 920–1000 (Arctic Fur), Refined Frostwood (Frozen Sap); Netherweb ≤1 per recipe in ≤⅓ of Tailoring 475–600. *Why:* rares in leveling bands are the worst grind on a small server.
- **2026-12-17 — Grind fixes —** Rates: Arcane Crystal 4% all Thorium veins; Black Lotus 2% all 290–350 herbs; Frost Lotus 3% all 820–1000 herbs; Titanium ≈25% of high-zone Saronite pool slots + 3% from Saronite; Khorium ≈20% of Adamantite slots; Arctic Fur 4%; Dragon's Eye 2% per Northrend prospect; saps 5%/4%. *Why:* grind audit in balance.md.
- **2026-12-17 — Grind fixes —** Woodcutting trees also proc TBC motes (Air, Shadow, Mana) and WotLK crystallized (Air, Shadow, Water); Blizzard primal/eternal-shift transmutes kept with no cooldown. *Why:* mob-only elements get a gathering source.
- **2026-12-17 — Gatherer perks —** Every gatherer: +1 yield 10% from skill 500, 20% at Mastery, rare chance ×1.25 at Mastery. Skinners can skin one band above their own. *Why:* one consistent, modest slot incentive.
- **2026-12-17 — Branch respecs —** All profession branch respecs cost 25g / 150g / 500g (<350 / 350–699 / ≥700); branch recipes stay known but locked. Launch unlock skills kept as drafted. *Why:* one rule for every profession.
- **2026-12-17 — Profession calls —** Engi tinkers use the enchant slot; Darkmoon cards deterministic per-card recipes; glyphs flat-learnable; cauldrons with charges; Alchemist's Stones in trinket slot; ring enchants self-only; wands take WW kits; 2 logs → 1 refined wood. *Why:* data-only, retail-faithful where it costs nothing.
- **2026-12-17 — Instance reset —** An occupied instance skips the 4h cron tick, resets once empty, hard cap +60 min with a 10-min warning. *Why:* reset never boots an active group.
- **2026-12-17 — Mob tiers —** Reuse 3 existing borders; 3 tiers at launch; tiers carry fixed stat multipliers + loot bands (Bronze 2% shard, Silver shards, Elite essences). *Why:* data-only now, art later.

- **2026-12-17 — Profession XP: one payout per skill point —** `mod-profession-xp` keeps a per-character,
  per-skill high-water mark and pays crafting/gathering/fishing XP only while skill ≥ mark, closing
  unlearn/relearn XP farming. Stored in the core Player settings store (`character_settings`, source
  `mod-profession-xp`) rather than a module table: it loads synchronously with the character (no async
  login window), saves in the same transaction as the skills (no crash desync), is deleted with the
  character, and needs no migration. Cost: requires `EnablePlayerSettings = 1`; with it off the module
  fails closed (no profession XP, startup error). Also: Cooking/First Aid crafting XP × 0.35
  (`ProfessionXP.Secondary.Ratio`) since they cost no slot; RaF 3× on profession XP accepted.
- **2026-12-17 — Content scaling —** Difficulty uses a custom constant-multiplier module,
  `mod-content-scaling`, not autobalance, solocraft or a static per-creature retune. It sets fixed
  health, melee and spell multipliers per content category (5N, 5H, 10N, 10H, 20, 25N, 25H, 40), with
  per-map overrides in config. *Why:* autobalance and solocraft scale by player count or level (the
  dynamic scaling we reject). A hand retune of thousands of creatures is the bigger risk. Constants in
  one config are verifiable and tunable.
- **2026-12-17 — Content scaling —** Starting multipliers (health / melee / spell):
  5N 0.35/0.50/0.50, 5H 0.30/0.40/0.40, 10N 0.50/0.45/0.45, 10H 0.45/0.40/0.40, 20 0.30/0.40/0.40,
  25N 0.20/0.30/0.30, 25H 0.18/0.27/0.27, 40 0.15/0.25/0.25. *Why:* health = our output / stock output in
  "DPS equivalents", with 1 strong solo player = 1.25 and a 5-player raid = 3.75. Damage is limited by
  tank healing: one healer against the stock 1.5–3 tank healers. The full math is in
  `features/content-scaling.md`. These are playtest starting points.
- **2026-12-17 — Content scaling —** Health is scaled in `OnCreatureSelectLevel` (spawn and every
  respawn, recomputed from the template, so it never compounds). Damage is scaled in the UnitScript
  melee, spell and periodic hooks. NPC → NPC damage and NPC heals use the health multiplier. *Why:*
  creature spells have fixed base points, so only a damage hook covers melee and spells alike. Using the
  health multiplier for NPC vs NPC keeps escort and defend events (for example Medivh) at stock
  proportions.
- **2026-12-17 — Raid cap —** Raids are capped at 5 by refusing raid entry when the group has more
  than 5 members (`OnPlayerCanEnterMap`, `ContentScaling.RaidSizeCap`). The core setting
  `Instance.IgnoreRaid = 1` lets plain parties enter. *Why:* `MapDifficulty.dbc` `maxPlayers` is client
  data (it would need a client patch). Only group members can be in a group-bound instance, so the group
  check caps the instance.
- **2026-12-17 — Instance reset —** The 4h reset is a module timer, not core config. It runs on a
  wall-clock grid (00/04/08/12/16/20 UTC) and resets with the core's own calls:
  `InstanceMap::Reset(INSTANCE_RESET_GLOBAL)`, `DeleteInstanceSavedData` and `UnbindAllFor`.
  `CMSG_RESET_INSTANCES` is dropped. Normal 5-man boss kills now bind permanently, as heroic and raid
  already do. A reset missed while the server was down runs at startup (`worldstates` row 100001).
  *Why:* `InstanceSaveMgr` rounds reset periods to whole days, skips normal 5-mans and keeps its reset
  functions private. Without normal-mode binds, a group change would give a fresh instance and bypass
  the timer.
- **2026-12-17 — Milestone gates — enforcement —** `mod-milestone-gates` enforces gates by rewriting the skill's
  **max** (after every `SetSkill`, on login, level change and gate-quest turn-in), not by zeroing skill-up gains.
  *Why:* `UpdateSkillPro` never passes max, so every skill-up source stops; the client shows the gate; and it leaves
  the gain hooks to `mod-profession-xp`, which already pays 0 XP at max.
- **2026-12-17 — Milestone gates — state —** Gate progress is the rewarded gate quest (`GetQuestRewardStatus`); no
  characters-DB table and no gate spells (103000+ kept for mastery perks). *Why:* the quest log is already saved per
  character; nothing to keep in sync.
- **2026-12-17 — Milestone gates — mode —** Default `OwnMax = 0`: `max = min(stock rank max, gate, expansion cap)`;
  stock rank max read from known rank spells. `OwnMax = 1` (designed 100-steps to 1000) waits until trainers stop
  selling rank spells. Max never drops below the current value. *Why:* rank spells are still on trainers and no recipe
  exists past 450, so clamping is the safe, reversible step.
- **2026-12-17 — Milestone gates — scope —** Only gates 100 and 200 are enforced (`MilestoneGates.Gates`), matching
  the quests that exist; secondaries (Fishing/Cooking/First Aid) have no gates yet but follow the level cap. *Why:* an
  enforced gate without a quest would block the skill forever.
- **2026-12-17 — Milestone gates — content —** Gate 100/200 quests for the 11 stock primaries on capital trainers
  (SW, IF, Org, UC; JC in Exodar/Silvermoon). Fixed item lists (quests cannot express "any 5 of 25"). Gear-piece and
  wand proofs lowered to 3; BS/Engi use their TBC partner (JC/Alchemy) for the cross-profession item until
  Woodworking exists. *Why:* small-server balance; a missing profession cannot be a requirement.
- **2026-12-17 — Enhancements — mechanism —** Kits cast Blizzard test spell 47101 (4 s cast, any-item
  target, its enchant 3288 has no effects, no item uses it); `spell_item_enhancement_kit` validates in
  CheckCast and replaces the enchant effect with "step + 1". *Why:* the client already has the spell, so
  item targeting, the cast bar and error text work with no client patch; the spell flow consumes the
  kit natively.
- **2026-12-17 — Enhancements — stats —** Bonus applied through `PlayerScript` hooks while the core applies
  item mods (stats, weapon damage, armor/block), with the per-slot amount recorded on the player and
  removed exactly; steps in `characters.custom_item_enhancement`, cached at world init after an orphan
  sweep. No enchant slot is used. *Why:* a spare enchant slot holds 3 effects, needs a DBC row per
  stat/amount, collides with random-property items and shows on the client tooltip; recorded removal
  keeps stats exact across relog, swaps, step changes and config reloads.
- **2026-12-17 — Enhancements — rounding —** Every positive stat (and armor/block) gains at least +1 per
  enhanced step (`ItemEnhancements.MinGainPerStat = 1`). *Why:* +5 % of a +2 stat rounds to 0, so
  Superior on leveling gear would do nothing; +1 matches a Blizzard minor enchant and is irrelevant at
  higher levels.
- **2026-12-17 — Enhancements — not scaled in v1 —** Resistances, druid feral AP from weapon DPS, item
  spells and heirlooms (heirlooms are excluded as targets). *Why:* each needs extra hooks with
  recompute-on-remove risk; small share of item power.
- **2026-12-17 — Upgrade kits — first slice —** Built kits T1–T5 for all 8 lines (40 items) and 35
  recipes (all but Joinery), auto-learned at the tier skill. Joinery recipes wait for the Woodworking
  skill line; Honing T2–T5 use the band's sharpening stone instead of refined wood until Woodworking
  ships; Setting uses the first gem of each "A or B" pair. *Why:* the missing skill line and reagents do
  not exist yet; everything else follows the catalog.
- **2026-12-17 — Upgrade kits — Tinker targets —** Tinker kits accept guns and every weapon/armor with
  `RequiredSkill = 202`, not only head-slot goggles. *Why:* rule 2 bars all other lines from Engineering
  gear, so Engineering-only trinkets and similar would otherwise have no upgrade path.
- **2026-12-17 — Upgrade kits — kit counting —** Steps 3–4 need two kits of the same item entry; kits of
  different tiers are not mixed. Kit `SellPrice` = half the reagents' vendor value. *Why:* simple, and no
  vendor arbitrage from crafting kits.
- **2026-12-17 — Content scaling — review fixes —** Percent-of-max-health damage/heals (periodic %
  damage, HEAL_PCT, HEAL_MAX_HEALTH, OBS_MOD_HEALTH, leech heals) and `ContentScaling.NeverScaleSpells`
  are never multiplied; the first player-side kill in any dungeon/raid perm-binds everyone inside
  (`Reset.BindOnFirstKill`, replaces `BindNormalDungeons`); NPC guardians are re-scaled once on
  add-to-world; player-summoned vehicles are unscaled. *Why:* the core already derives % amounts from
  the scaled pool (double scaling); a perm bind sets `CanReset()` false and survives group changes, which
  closes the difficulty-change and join/leave resets before the first boss, while binding on entry would
  lock players out of mistaken copies for 4 h. Accepted side effect: normal-mode perm binds can make an
  LFG match unenterable until the next global reset.
- **2026-12-17 — Milestone gates — review fixes —** `Enable = 0` restores each profession's stock rank
  max on login (only raises); gate quests missing from the world DB are logged at startup/reload and
  their gates skipped; without a rank spell the max follows the cap; `OwnMax = 1` leaves excluded skills
  at `min(stock, expansion cap)`; below the schedule's lowest level there is no expansion cap; the
  gossip-less Skinning/Inscription trainers get npcflag `| 3`. *Why:* the core only raises a max to a
  new rank's (higher) max and the next rank needs more skill than the gated max, so a disabled module
  left maxes stuck; a missing quest would block a profession forever; a trainer without gossip shows
  only the quest window once a quest is available. Accepted: rank achievements still award at purchase
  while gated, GM `.setskill` maxes are rewritten, racial bonuses allow slightly early gate quests.
- **2026-12-17 — Client patch — generator —** The client MPQ (`patch-enUS-4.MPQ`) is generated, never
  hand-edited: `apps/client-patch/build_client_patch.py` merges world-DB rows with ID >= 100000
  (`spell_dbc`, `skilllineability_dbc`, `item_template` → `Item.dbc`) into pristine extracted DBCs,
  replacing existing IDs and appending new ones (sorted files stay sorted), and renames kit spell 47101
  to "Apply Upgrade Kit" and enchant 3288 to "Upgrade Kit (current enchant is kept)". Upstream
  serverside spells 100001/100099-100102 are excluded. *Why:* the DB is the single source of truth, so
  the client can be rebuilt deterministically after every content change; base records stay
  byte-identical. The "replace enchant?" prompt has no DBC switch (client raises it for effect 53 on an
  enchanted item), so the enchant name is made to say the enchant is kept instead.
- **2026-12-17 — Item enhancements — review fixes —** A step change is committed in one character-DB
  transaction with `SaveInventoryAndGoldToDB` (kits: in `AfterCast`, after the core took the cast item's
  charge; spell 47101 has no travel time). `DestroyItem` only drops the cache entry and leaves the row to
  the startup orphan sweep. *Why:* the kit stack change lived only in memory while the step was written
  at once (crash = kept kits); the destroy hook runs before the item is marked removed, so deleting the
  row there could lose a step if the item's deletion was never saved. Catalyst eligibility follows the
  spec exactly (TBC = RequiredLevel 70 and ItemLevel 100–164; WotLK = RequiredLevel 80), so Northrend
  leveling gear is no longer "TBC endgame". Random property / suffix stat effects are scaled
  (`OnPlayerApplyEnchantmentItemModsBefore`, recorded per equipment slot, enchant slot and stat) and such
  items count as scalable. `.enhance set` records the GM in `applied_by`; `.enhance info` also lists bags.
  Kits are BoE (`bonding = 2`), matching the catalog.
- **2026-12-17 — Item enhancements — balance —** Target is solo heroics at Masterful+, not solo raids at
  Mythical+. Stats +5/10/16/22/26/32/40/48% (top flattened from 30/38/48/60); weapon damage
  +3/5/8/11/15/19/24/30% and armor/block +3/5/8/11/13/16/20/24% (about half the stat curve, own config
  keys); the per-stat floor grows with the step (`MinGain × 1,1,2,2,3,3,4,4`, capped at the stat's own
  value). Enhancements apply in PvP — **owner decision for now**. Accepted quirk: disarm removes the
  enhancement armor/block of the disarmed weapon/shield until it ends. Spell 47101 and enchant 3288 are
  reserved for kits. *Why:* damage multiplies every stat bonus and armor must stay clear of the 75% cap;
  a flat floor made steps 2+ no-ops on low-level gear.
- **2026-12-17 — Fork SQL convention — custom IDs —** Fork SQL that inserts custom rows into
  `item_template` / `quest_template` (and other world tables) uses an explicit `DELETE ... WHERE entry IN
  (...)` for exactly the custom IDs before the `INSERT`, never `REPLACE` or a range delete, and the lint
  accepts this as the re-runnable form. *Why:* pending updates must be re-runnable, and listing the IDs
  keeps a typo from wiping stock rows.
- **2026-12-17 — Slots / playtest —** New characters also receive their starting profession's tool (Mining Pick /
  Skinning Knife) on first login. *Why:* playtest found no tool vendor in starting zones, so the auto-trained
  gathering profession was unusable.
- **2026-12-17 — Playtest feedback — grey drops stay —** Mob loot keeps its grey / vendor-trash drops; the
  quest reward rework only removes gear from quest rewards. *Why:* owner playtest found they give a good
  early-game money boost that pays for training and tools while quests pay crates.
- **2026-12-18 — Starter bags —** Every starting zone's first "go to town" delivery quest (8, 1656, 2158, 2159,
  2160, 2161, 8350, 9314 — e.g. A Peon's Burden to Innkeeper Grosk) rewards a Small Brown Pouch (6 slots)
  instead of its 5x food / 5x water choice, pinned in `custom_quest_reward_exempt`. *Why:* owner
  playtest — the auto-trained gathering profession plus crates fill the 16-slot backpack within the first
  levels; an early bag tied to the first "go to town" quest fixes it without a vendor trip.
- **2026-12-18 — Enhancement tooltip tags (interim) —** The enhancement step shows in the item tooltip as a
  colored line (now "Masterful: +16% stats, +8% damage" — owner asked for the bonus instead of "x/8"; weapon / armor / other record sets 100000–100023) from text-only SpellItemEnchantment records 100000–100007 (server
  table + client patch) that `mod-item-enhancements` writes into enchant slot 11 (`PROP_ENCHANTMENT_SLOT_4`)
  on each step change and at login. *Why:* owner playtest — after a kit only the chat said what happened. An
  AddOn can't tell item instances apart in 3.3.5 (links carry no GUID), while an enchant field travels with
  the item, shows wherever the client draws the tooltip, and needs no AddOn. Slot 11 is unused by all 2012
  random properties and by 94 of 95 random suffixes (those items simply get no tag); permanent, temporary and
  gem enchants never touch it. The design's "under the name" tag stays the long-term goal.
- **2026-12-19 — Dungeon loot rework, phase 1 —** Built in `rev_1797650962606462106.sql`.
  (1) **Themed trash mats:** 5-player dungeon trash (spawned only in 5-man maps, rank 0/1, attackable,
  no npcflag, not a boss) of two families drops its crate tier's base mats: **Miner** = trogg/kobold models, earth/fire elementals (elemental type
  with an earth/fire/stone/golem model or name), all giants and all mechanicals; **Herbalist** = plant
  models (lasher, treant/ancient, bog beast, fungal giant/monster). Humanoids, undead, beasts and dragonkin
  get nothing extra. Elites roll 35% for 1–2 base mats + 2% for one crate rare; **non-elite swarm adds 12% +
  1%** (Whip Lashers, Crystalline Frayers, ...). Tier = crate band of the mob level (Classic), T6 for TBC
  maps, T7 for WotLK maps. (2) **Relic Shards** 100600 / 100602 / 100604 (rare, BoP, stack 100, no vendor
  value, enchanting-shard icons) drop from every boss of their expansion: 1, 2 from the final boss
  (`lastEncounterDungeon`), +1 on heroic, plus one profession crate (random of the 6 playable families) at
  100%. Bosses = `instance_encounters` kill credits of 5-man maps + a hand list (spell-credit kills, all 6
  Violet Hold portal bosses, Commander Kolurg); chest-loot encounters get the same rows in their chests. Boss
  gear drops stay (**open owner decision**). (3) **Relic Exchange** quests 100401–100407 (repeatable, 1 shard →
  choice of 6 crates of one tier) at the eight capital cloth quartermasters (T1–T5), Nakodu in Shattrath (T6)
  and Archmage Alvareaux in Dalaran (T7); pinned in `custom_quest_reward_exempt`. *Why:* owner playtest —
  Ragefire Chasm trash gave nothing worth fighting for; the owner chose themed mats plus Relic Shards, and the
  exchange makes shards useful from the first run, before gates and catalysts exist. The non-elite rate
  keeps add-heavy wings (Dire Maul East: 134 Whip Lashers) near the other dungeons.
- **2026-12-19 — Boss-themed recipes —** Owner (third playtest) asked for boss-themed recipes paid with a
  dungeon-named, flavoured token. Pilot: Ragefire Chasm (`rev_1797728009172667932.sql`). Token **Ragefire
  Ember** 100606 (uncommon, BoP, stack 100, no vendor value) drops from every RFC boss like the Relic Shards
  (1 each, 2 from Taragaman). Six recipes 104000–104005 craft the RFC boss items themselves (Chanting Blade,
  Cursed Felblade: Blacksmithing; Cavedweller Bracers: Leatherworking; Robe of Evocation, Crystalline Cuffs,
  Subterranean Cape: Tailoring) for 3 Embers + 1 Azerothian Relic Shard + base mats a little above a stock
  green of skill 90–110. Skill 90, yellow 110, green 125, grey 140 (learnable and leveling under the 100
  gate). Taught by BoE recipe items 101000–101005 only (no trainer, no auto-learn) from one drop group
  9101000: Taragaman 100%, Jergosh 25%. The boss items are stock BoP, so the crafted copy is soulbound to the
  crafter; Cavedweller Bracers are mail, made by Leatherworking anyway. *Why:* every dungeon gets its own
  farm target (its token), Relic Shards get a crafting use beyond the Relic Exchange, and because the craft
  is the boss item itself players can target a drop instead of waiting on the 20–40% gear roll.
- **2026-12-19 — Salvage —** Each crafting profession gets a Salvage spell, auto-learned with it and cast on a bag
  item like Disenchant (`modules/mod-salvage`, spells 105000–105003, [features/salvage.md](features/salvage.md)):
  Blacksmithing (metal weapons, mail, plate, shields → bars), Leatherworking (leather, mail → leather), Tailoring
  (cloth, cloaks → cloth), Engineering (guns, crossbows, Engineering gear → bars + parts). White and better,
  soulbound included; tier from the item's level band (crate bands), 1–4 base mats by quality (+1 for 2H, chest,
  legs) plus a 3/6/10% roll on the tier's crate rare pool; the profession skill must reach the tier's band
  (1/75/150/200/250/300/350, base skill); items without a level requirement are tiered by ItemLevel per
  expansion (<= 65 by the bands, 66–115 T6, above T7). Refused: items any vendor sells (for money always, for
  tokens by default), rewards of repeatable / daily / weekly quests (default), stacks, quest items. Crafted items
  (signed, or the product of any profession recipe) return at most 25% of the recipe's main reagent (largest count
  among reagents no vendor sells), rounded down, never a rare, and are refused when that is 0; salvage gives no
  skill-ups and no crafting XP. All checks, including bag space for the worst-case roll, run before the roll, and
  a rolled salvage always completes (overflow is mailed in the same transaction), so recasting cannot fish for a
  better roll. Built as a custom dummy spell with an item target (no core effect logic, no enchant prompt, no
  Disenchant/Prospecting item checks). *Why:* owner
  playtest — crafting is central, so gear churn should feed back into crafting; salvage is profession-gated like
  Disenchant; white and up incl. soulbound so leveling drops are worth keeping; vendor items are excluded to
  block gold → mats (token gear and repeatable-quest rewards likewise); the 25% cap and no skill-ups block
  craft → salvage leveling loops; Disenchant stays the source of enchanting mats and the player chooses which
  one an item goes to.
- **2026-12-19 — Craft conversion —** Gear stops dropping and becomes craftable
  (`apps/craft-conversion`, `rev_1797736111634163044.sql`,
  [features/content-scaling.md](features/content-scaling.md) "Craft conversion").
  - **What converts.** All boss gear, green to epic (dungeon and raid bosses and their chests), and blue and
    epic gear from every other loot source. Each loot row now drops that item's recipe, with the same
    chance, group and reference. Greens and whites from trash, the world, chests and containers stay.
  - **Recipes.** One recipe per item (8,683 new, ids 110000+). The profession follows armor or weapon type.
    Bows go to Leatherworking and staves to Inscription until Woodworking has a skill line. Recipes are BoE.
    Loot conditions (faction, class, event, instance data; 248 rows) move with their row to the recipe.
    Spell loot (craft outputs such as Rituals of the New Moon) and skinning loot (Loque'Nahak's Pelt) are
    left alone.
  - **Instance tokens.** One per dungeon or raid (100607–100679, pinned in `ids.json`). Dungeon bosses drop
    them like the Relic Shards. Raid boss loot drops 3 tokens (final 5) and 2 essences (final 4), more on
    25-man or heroic. Yogg-Saron and Algalon count as final bosses.
  - **Tier tokens** stay boss drops but become reagents. Their vendor exchanges are removed (2,016 rows)
    and the same vendors sell the tier recipes for ilvl ÷ 2 gold.
  - **Binding.** Dungeon-only gear becomes BoE. Raid and tier gear stays BoP, and raid wins if an item has
    both sources. Tokens, essences, Relic Shards, the Ragefire Ember and tier tokens are tradeable.
  - **Balance choices.**
    - Base mats are green 3, blue 5, epic 7 (+2 for large slots) from the Salvage tier tables, about
      1.5–2× what Salvage returns, plus one secondary mat.
    - Dungeon tokens are green 2, blue 3, epic 4 (+1 final boss, +2 heroic), plus 1 Relic Shard for blue
      and epic.
    - Raid tokens are green 3, blue 4, epic 5 (+1 25-man / 10H, +2 25H), plus 1 essence (2 for 25-man /
      heroic epics).
    - World-drop recipes cost no token. Epics add the tier's rare mat. An item that also drops outside
      boss loot is costed as a world recipe, even if a raid boss drops it too.
    - A tier piece costs the full old exchange cost + 2 essences + epic base mats.
    - Skill: Classic 5 × ilvl (cap 300); TBC 300–375; WotLK 350–450; yellow +20, grey +50.
  - **Interpretations.**
    - "One item's worth of tokens for the group" is read as about one craft per player per clear at the
      5-player raid cap. Molten Core gives about 32 tokens, which is about 6 epics.
    - World-drop references that bosses also use (210) count as world drops, so their greens stay in boss
      loot.
    - The Merciless Gladiator pieces some token vendors sold are included as tier crafts. The Exotic
      Gear Purveyors (26090–26092) exchanged T4 tokens for Gladiator pieces in the stock data, so they now
      sell those Gladiator recipes. This is kept as the stock data has it.
    - The RFC pilot recipe group 9101000 is retired. The six RFC recipes drop in place of their items.
    - Trinkets go to Alchemy when they are caster trinkets (spell power, healing, mana, intellect, spirit,
      caster on-use or proc spells), otherwise Engineering. Engineering crafts copy a goggles craft (no
      anvil); guns and crossbows copy a stock gun craft, which needs the anvil.
  - **Open.**
    - Legendaries (10 loot rows) stay drops.
    - Badge and emblem vendor gear is not converted (follow-up bead).
    - Classic world-drop epics now need an epic-tier rare mat but no token, so they may be cheap compared
      with dungeon blues.
  - *Why:* crafting is the game's center. Every piece of gear now goes through a crafter, bosses still
    decide which recipe drops, tokens make each instance its own farm, and BoE dungeon gear gives crafters
    something to sell.
- **2026-12-20 — Content scaling —** Players who come back to life inside a dungeon or raid more than 40 yards
  from their corpse get **Spirit's Haste** (spell 100103): +150% run speed (2.5×) for 60 s. It is removed on
  entering combat and on leaving the instance. Done in `mod-content-scaling` (`OnPlayerResurrect`), not by
  moving the resurrection point. *Why:* in the owner's Ragefire Chasm playtest, retrying the dungeon was fun but
  the slow run back through the already cleared instance after every death was tedious. 60 s at 2.5× covers a
  typical 5-man run-back. Breaking on combat means it only shortens empty corridors and cannot be used to run
  past or skip fights. Corpse reclaims (within 39 yards) get nothing, so it is not a reward for dying near the
  body.
