# Vision

A **profession-focused** WotLK server where crafting and gathering *are* the game, not a side activity.

## Pillars

1. **Crafting-centered economy.** Every item is craftable and every reagent is gatherable — the world
   *feeds* crafting rather than bypassing it. Dungeons and raids drop **materials** (and some items)
   that go *into* crafting and upgrading endgame gear, instead of handing out finished best-in-slot
   loot. Players make and upgrade their own power; the economy stays player-driven end to end.
2. **Professions are the progression spine.** Quests hand out money and materials, not gear. Players
   *make* their power. Leveling a profession is the reward loop.
3. **Everyone can master everything, over time.** Class no longer gates professions to two. You start
   with one and unlock additional primary slots as you level, so a dedicated player can eventually
   master them all — with incentives to do so (each profession grants unique items/perks).
4. **Meaningful specialization.** Professions branch (e.g. Blacksmithing → Armorsmith/Weaponsmith),
   creating build identity and interdependence between players.
5. **Quality of life first.** The stock trade-skill UI can't handle hundreds of recipes — it gets a
   tabbed overhaul. Crafting grants XP so leveling and profession progress reinforce each other.
6. **Accessible endgame (built for a small server).** We expect a small population, so content scales
   down: **dungeons are soloable and raids are clearable by 5 players.** Endgame gear is *crafted* from
   materials dropped by dungeon/raid bosses, so PvE is the material pipeline for the best gear and small
   groups can actually run it. Craftable, upgradable endgame gear makes players strong — and pulls them
   into dungeons to upgrade faster.

## Core gameplay loop

```
        gather nodes ┐
      dungeon / raid ├──► materials ──► craft & upgrade gear (grants XP)
       quest rewards ┘                              │
             ▲                                      ▼
             └──────── run more content ◄──── stronger player
```

## Design principles

- **Additive, not destructive.** Prefer new items/recipes/skills over breaking Blizzard data, so
  rebases onto upstream AzerothCore stay clean. Custom content lives in the 100000+ ID ranges.
- **Data before code.** If a feature can ship as DB + our recipe pipeline, do that first. Reserve
  C++/module and client work for features that genuinely need it (see [01-feasibility.md](01-feasibility.md)).
- **Tier by feasibility, ship in slices.** A profession's *data* (recipes, gathering) can ship before
  its *polish* (custom UI, XP hooks). Don't block the whole vision on the hardest piece.
- **Every reagent has a source; every recipe has a use.** No dead-end mats, no unreachable ingredients.

## Non-goals

- Retail/Blizzlike parity — we deliberately diverge.
- PvP/raid balance as a primary driver (secondary at best).
- Preserving the two-profession limit or the stock quest-reward model.

## Decisions & open questions

- ~~Do gathering professions count against primary-profession slots?~~ **Decided: yes, gathering costs a slot.**
- ~~Prestige layer or raise the cap?~~ **Decided: raise the cap.** Skill max **1000**, gated by
  expansion content: **Classic → 350, TBC → 700, WotLK → 1000.** A prestige/mastery layer is a liked
  idea, deferred for later.
- ~~Preventing a "one mega-crafter" economy~~ **Decided: milestone gates.** Every 100 skill ends at a
  gate quest (proof crafts, another profession's product, a rare, dungeon Relic Shards, commission
  seals); the 350/700/1000 caps follow character level. See
  [features/milestone-gates.md](features/milestone-gates.md).
