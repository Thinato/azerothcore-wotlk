# Profession: Mining

- **Type:** Gathering
- **Skill line ID:** 186
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** ore vein gameobjects in the world
- **Feeds into:** Blacksmithing (bars), Engineering, Jewelcrafting (prospecting)
- **Fed by:** n/a (world nodes) — supplemented by Miner's Crates
- **Status:** 🧭 Planned — reference **gathering** profession (template the other gatherers from this)

## Fantasy / role
The primary metal supply line. On a crafting-first server Mining is high-demand — plate/mail gear,
tools, engineering, and gems all trace back to ore. Now **costs a primary slot**
(see [02-progression-and-slots.md](02-progression-and-slots.md)), so taking Mining is a real commitment
weighed against a crafting slot.

## Unique perk / incentive
- **Prospecting** feeds Jewelcrafting (gems from ore) — cross-profession value.
- Smelting rare procs; potential miner-only "find extra ore" passive at high skill (incentive to master).

## Gathering loop
- Ore veins are Herbalism-style harvest gameobjects tuned for **increased respawn** (a core pillar —
  see the node-respawn feature). Tiered veins by zone level.
- Each successful mine yields base ore + chance at stone/gems; skill-up on orange/yellow veins.
- **Miner's Crate** (quest reward) ≈ ~3 veins of the matching tier — supplements, doesn't replace, the
  world firehose.

### Ore tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** — bands align with Blacksmithing's bar tiers
and the Miner's Crate contents.

| Skill band | Vein | Yields (base · *rare*) |
|---|---|---|
| 1–70 | Copper | Copper Ore, Rough Stone · *Malachite, Tigerseye* |
| 70–140 | Tin/Silver | Tin & Silver Ore, Coarse Stone · *Shadowgem, Moss Agate* |
| 140–210 | Iron/Gold | Iron & Gold Ore, Heavy Stone · *Jade, Citrine* |
| 210–290 | Mithril/Truesilver | Mithril & Truesilver Ore, Solid Stone · *Star Ruby, Blue Sapphire* |
| 290–350 | Thorium | Small/Rich Thorium Ore · *Azerothian Diamond, Arcane Crystal* |
| 350–475 | Fel Iron (TBC) | Fel Iron Ore · *Mote of Earth* |
| 475–600 | Adamantite (TBC) | Adamantite Ore · *TBC epic gems* |
| 600–700 | Khorium (TBC) | Khorium Ore · *rare TBC gems* |
| 700–820 | Cobalt (WotLK) | Cobalt Ore |
| 820–920 | Saronite (WotLK) | Saronite Ore |
| 920–1000 | Titanium (WotLK) | Titanium Ore · *Northrend epic gems* |

## Respawn / tuning 🟢
- **Implemented:** node respawn (`spawntimesecs`) halved, floor 60s (e.g. Copper Vein 300s -> 150s; Peacebloom 120s -> 60s).
  Originals in `custom_gameobject_respawn_backup`. See [DECISIONS.md](../DECISIONS.md).
- Watch density vs server population so nodes aren't perpetually stripped or perpetually idle.

## UI category tabs 🔴
Gathering has no craft list, but the custom AddOn can surface **Smelting** recipes as tabs:
**Smelting | Prospecting** (prospecting is a JC action but shares the ore theme).

## Interactions
- **Blacksmithing** (already specced): ore → bars → gear. Mining is its lifeline.
- **Jewelcrafting:** prospecting ore → gems.
- **Engineering:** bars + parts.

## Open questions
- ~~Pure gatherer or light crafting?~~ **Decided:** **Smelting** is Mining's craft tab (bars/alloys,
  grants crafting XP); no other recipes.
- ~~High-skill miner passive strength?~~ **Decided:** +1 ore on 10% of veins from skill 500, 20% at
  Mastery (gate 1000), and rare-proc chance ×1.25 at Mastery. Same pattern for every gatherer.
