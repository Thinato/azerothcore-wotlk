# Profession: Enchanting

- **Type:** Crafting
- **Skill line ID:** 333
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** **Disenchanting** looted/crafted gear → dusts / essences / shards
- **Feeds into:** permanent weapon/gear enchants; enchanting rods; wands; scroll-of-enchant (sellable)
- **Fed by:** **disenchant materials** (its own supply loop) + gear/output from other crafters
- **Status:** 🧭 Planned — reference **crafting** profession for the enchant line

## Fantasy / role
The arcane augmenter. Enchanting doesn't build gear — it makes *everyone else's* gear better with
**permanent enchantments**. Its supply loop is self-contained: **disenchant** looted and crafted gear
into **dusts, essences, and shards**, then spend those on enchants. On a crafting-first server that
makes enchanters the natural sink for the surplus gear the other crafters produce.

## Unique perk / incentive
- **Ring enchants** — an enchanter can enchant their **own rings** (self-only), a perk no one else
  gets.
- **Highest-value weapon enchants** in the game are enchanter-exclusive — the marquee draw.
- **Disenchant** is a profession-defining action: turns unwanted gear into mats, feeding the whole
  enchant economy and giving enchanters a supply line no gatherer competes for.
- **Scroll of Enchant** — bind an enchant to a scroll to **sell it on the market**, so enchanters
  earn without the buyer standing next to them.
- **Wands** (classic-style) remain an enchanter craft.

## Coexisting with the other enhancement systems
Enchanting is **one of the four coexisting item systems** (see
[item-enhancements.md](../features/item-enhancements.md)). They occupy **different slots and all
stack** — an item can carry every one at once:

1. **Enchantments** — this profession (permanent enchant slot).
2. **Item enhancements** — the Superior→Mythical kit ladder (module side-table; does **not** touch the
   enchant slot).
3. **Temporary enhancements** — poisons, sharpening stones, oils (temp slot).
4. **Enchant enhancements** — deferred; boosts an existing enchant's values (own slot).

Because each lives in its own slot, an enchant **never collides** with a kit tier, a temp buff, or a
gem — stacking them is intended (solo-heroic power fantasy).

## Progression tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** (matches the expansion-gated cap). Mat bands
are **contiguous** and follow the disenchant-material families; caps land exactly on 350/700/1000.

| Skill band | Theme | Key inputs | Key outputs |
|---|---|---|---|
| 1–100 | Strange Dust / lesser essences | Strange Dust, Lesser Magic/Astral Essence | starter enchants, Copper Rod |
| 100–175 | Soul Dust / Greater essences | Soul Dust, Greater Astral/Mystic Essence | leveling enchants, wands |
| 175–250 | Vision Dust / Small shards | Vision Dust, Small Glowing/Radiant Shard | stronger enchants, Golden Rod |
| 250–315 | Dream Dust / Large shards | Dream Dust, Large Radiant/Brilliant Shard | rare enchants, Truesilver Rod |
| 315–350 | Illusion Dust / Nexus shards | Illusion Dust, Large Brilliant/Nexus Shard | Classic endgame, Arcanite Rod |
| 350–475 | Arcane Dust (TBC) | Arcane Dust, Lesser Planar Essence | TBC leveling enchants, Fel Iron Rod |
| 475–600 | Arcane Dust / Planar (TBC) | Arcane Dust, Greater Planar Essence, Prismatic | TBC gear, Adamantite Rod |
| 600–700 | Prismatic shards (TBC) | Large Prismatic Shard, Void Crystal | rare TBC enchants, Eternium Rod |
| 700–820 | Infinite Dust (WotLK) | Infinite Dust, Lesser Cosmic Essence | WotLK leveling enchants, Titanium Rod |
| 820–920 | Dream Shard (WotLK) | Infinite Dust, Greater Cosmic Essence, Dream Shard | WotLK gear, ring enchants |
| 920–1000 | Abyss Crystal (WotLK) | Dream Shard, Abyss Crystal | endgame weapon/gear enchants, scrolls |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| Runed Copper Rod | 1 | Copper Rod + Strange Dust + Lesser Magic Essence | enchanting rod | tutorial tool recipe |
| Enchant Bracer — Minor Health | 1 | Strange Dust | +HP bracer enchant | first real enchant |
| Enchant Ring — (self-only) | 820 | Dream Shard + Infinite Dust | ring enchant | **enchanter-exclusive perk** |
| Scroll of Enchant — Weapon | 700+ | any weapon enchant + shard | sellable scroll | market perk hook |

## Cross-profession / interactions
- **Every crafter feeds Enchanting:** surplus BS / Tailoring / Leatherworking / Woodworking gear gets
  **disenchanted** into dusts/essences/shards — the enchant supply loop is fed by the whole economy.
- **Tailoring:** spellthreads are a **leg-slot** enchant tailors own; enchanters cover **weapon and
  other gear** enchants. Different slots, no overlap (see [tailoring.md](tailoring.md)).
- **Item-enhancement kits** are a *separate* system from enchants (module side-table) — an enchanter's
  enchant and a crafter's kit stack on the same item (see
  [item-enhancements.md](../features/item-enhancements.md)).
- **Jewelcrafting:** gems fill socket slots, again distinct from the enchant slot.

## UI category tabs 🔴
Proposed tabs in the custom UI: **Weapon | Chest | Bracer | Gloves | Boots | Ring | Rods & Wands |
Scrolls | Disenchant / Materials**. (Per-slot enchant lists are long — the native window can't tab
them; the custom AddOn can.)

## Open questions
- ~~Disenchant yields?~~ **Decided:** retail DE tables, topped up another way: bosses keep the
  **DE-equivalent mats** of the gear they used to drop, and green skill-up crafts are DE fodder. An
  Arcanist's Crate is recommended to the crate owner (see [../balance.md](../balance.md)).
- ~~Ring-enchant scrolls?~~ **Decided:** strictly self-cast, no scroll.
- ~~Enchant power curve vs kit ladder?~~ **Decided:** enchants keep retail values; the enhancement
  ladder is the knob that gets tuned for the solo-heroic target.
- ~~Wands: Enchanting or Woodworking?~~ **Decided:** both — Enchanting keeps its magic wands,
  Woodworking adds wooden wands; every wand takes Woodworking Joinery kits.
