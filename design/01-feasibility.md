# Feasibility & Technical Approach

Honest classification of every feature by **how hard it is to build** and **where the work lives**.
This is the reality check that keeps the roadmap grounded. Tiers:

- 🟢 **Data** — DB edits + our DBC/MPQ recipe pipeline. No engine changes. Ship these first.
- 🟡 **Server** — C++ core change or a module (`modules/`).
- 🔴 **Client** — client-side patch (DBC) and/or a custom AddOn.

Most features are a *mix* — the table splits each into its parts.

## Feature-by-feature

| Feature | Tier(s) | Approach / notes |
|---|---|---|
| Increased node respawn (ore/herb/fish) | 🟢 | Tune spawn/pool timers. `pool_template`, `spawn` timers, or config. Pure data. |
| Quest rewards → money/mats + player choice | 🟢 | Edit `quest_template` reward fields; use `RewardChoiceItemID` slots for "pick your mat". |
| Profession crates ("Miner's Crate" = 3 nodes) | 🟢 | New items + `item_loot_template` yielding tiered mats. Data only. |
| All items craftable | 🟢 | Recipe pipeline at scale (spell_dbc + skilllineability + client patch). Volume, not difficulty. |
| All reagents gatherable | 🟢🔴 | Existing gathering: data. **New** node types (wood) need a new skill (client). |
| Crafting grants XP (scaled by recipe color) | 🟡 | Hook craft/skill-up to award XP. No stock support — needs a **module** or core hook. |
| **Profession-UI overhaul (tabs)** | 🔴 | Native trade-skill window is hardcoded in the client. Realistic path = **custom AddOn** replacing the frame (addons can list recipes + trigger `DoTradeSkill`/`CastSpellByID`). NOT a DBC edit. |
| Tiered item enhancements (Superior→Mythical, +) | 🟡🔴 | **Module + side table** applies stats & tracks count (deterministic, no RNG); coexists with enchant/gem/temp slots. Client: colored **tag under item name** (like "Heroic"). See `item-enhancements.md`. |
| Upgrade kits (crafted, per-profession, not cheap) | 🟢 | Kit items + recipes; costs scale per tier. Godly/Mythical need rare mats. See `upgrade-kits.md`. |
| **Woodcutting** (new gathering skill) | 🟡🔴 | New skill line (DBC, client) + harvestable tree gameobjects + loot. Gathering logic for a brand-new skill likely needs core/module support (Herbalism/Mining are hardcoded). |
| Woodworking (bows/arrows/staves/wands) | 🟢 | Once wood exists as a reagent: standard recipes. Data. |
| More profession branching/specializations | 🟡🔴 | Specialization = learn a spell that gates recipes. Data for recipe gating; 🟡 if we enforce "one branch only"; 🔴 for new branch names in UI. |
| Profession slots: 1 start, +1 at L5/L20/… | 🟡 | WoW hardcodes **2 primary professions**. Raising/removing that cap + gating unlocks by level = **core change or module**. |
| Raised skill cap (Classic 350 / TBC 700 / WotLK 1000) | 🟢🔴 | Skill max is data (`SkillTiers`/skill-line max ranks) + client patch so the UI shows the higher cap. |
| Fixed-tuned dungeons (1 player) / raids (5 players) | 🟡 | **Static** retune or **constant-multiplier** module — no dynamic per-player scaling. Raid cap → 5. See `content-scaling.md`. |
| Mob tier system (Bronze/Silver/Elite) | 🔴🟢🟡 | Gameplay classification/placement = data; new portrait-border art = client work. See `mob-tiers.md`. |
| Timed instance reset (global 4h cron) | 🟡 | Scheduled reset for all instances + disable manual reset. |
| Endgame gear crafted from raid/dungeon mats | 🟢 | Boss loot tables drop **mats**, not finished gear; recipes consume them. Pure data. |
| Reduced mob XP / craft-first leveling | 🟢🟡 | Mob XP = config (`Rate.XP.Kill`); gathering/crafting XP = the XP module. |
| Milestone gates (skill 100/200/300/…) | 🟢🟡 | Gate quests/commissions are data; skill-max steps of 100 + the level-based expansion clamp are a **module**. See `milestone-gates.md`. |

## The three hard rocks (call them out early)

1. **Profession-slot system** 🟡 — the whole "everyone masters all professions" pillar depends on
   lifting the 2-primary cap. This is core/module work and should be prototyped early since so much
   design hangs off it. See [02-progression-and-slots.md](02-progression-and-slots.md).
2. **Profession UI** 🔴 — highest visible impact, hardest surface. **Decided: custom AddOn** (shipped
   in the client patch / MPQ) is the UI layer. This unlocks tabs, search, and categories — none of
   which the native window supports. All profession docs define their recipes' tab layout accordingly.
3. **Woodcutting as a new gathering profession** 🟡🔴 — new skills that interact with the world
   (nodes) are much harder than new *crafting* skills. May be simplable by modeling "trees" as
   Herbalism-style nodes under a new skill, but needs a spike to confirm.

## Recommended build order

1. 🟢 **Data slice** — respawn tuning, quest-reward rework, crates, first wave of recipes + gatherable
   mats. Proves the loop, no engine risk.
2. 🟡 **Slot-system spike** — prototype lifting the 2-profession cap + level-gated unlocks (module).
3. 🟡 **Crafting-XP module** — small, high-value, mostly independent.
4. 🔴 **UI AddOn** — start once recipe volume makes the native UI painful (it already will).
5. 🟡🔴 **Enhancements, Woodcutting, Branching** — the ambitious systems, once the base loop is proven.

## Cross-cutting tech notes

- Custom content IDs: spells/skill-abilities and items in **100000+** (registry: [id-ranges.md](id-ranges.md)),
  to avoid upstream collisions and keep rebases clean.
- Anything the **player sees** (names, icons, tooltips, new professions, new recipes) needs the
  **client patch**; anything about **behavior** is server/DB. (See project memory on spell data split.)
- Prefer **modules** over core edits where possible — they survive upstream rebases far better.
