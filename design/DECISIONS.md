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
