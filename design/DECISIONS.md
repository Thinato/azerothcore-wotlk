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
