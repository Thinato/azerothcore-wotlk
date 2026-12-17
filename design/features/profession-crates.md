# Feature: Profession Crates

- **Tier:** 🟢 Data
- **Status:** 🧭 Planned
- **Depends on:** none (but powers Quest Reward Rework and can drop from mobs/events)

## Goal
Tiered container items — **"Miner's Crate"**, **"Fisher's Crate"**, etc. — that, when opened, yield the
material equivalent of **~3 gathering nodes** (**6–12 mats**) of that profession and tier, including
rare procs at node rarity. They're the currency of the reworked quest rewards and a clean way to hand
out mats anywhere.

## Design
- **One crate per gathering/supply profession** — seven families:
  **Miner's** (ore), **Skinner's** (leather), **Tailor's** (cloth), **Herbalist's** (herbs),
  **Woodcutter's** (wood), **Fisher's** (fish), **Cook's** (cooking ingredients).
- Each family has **tiers 1–7** matching the level bands in
  [quest-reward-rework.md](quest-reward-rework.md): T1–T5 Classic, T6 TBC, T7 WotLK
  (T1 ≈ 1–15, T2 ≈ 15–30, T3 ≈ 30–40, T4 ≈ 40–50, T5 ≈ 50–60, T6 ≈ 60–70, T7 ≈ 70–80).
- Opening a crate rolls **6–12 mats** (~3 nodes' worth) with variety, **including rare procs at the
  same rarity as world nodes** — so it feels like real gathering, not a flat payout.
- **Bind-on-pickup** (see anti-abuse).
- **Do not stack** (max stack 1) — inventory management stays part of the gameplay.
- Players naturally pick **different crates across different quests** to balance the mats they need.

## Crate families & per-tier contents
Base mats listed; **rare procs** roll at node rarity. (Rare mats beyond Mining are still being designed
per-profession — see note below.)

### ⛏️ Miner's Crate (ore + stone; rare: gems / motes)
- **T1** (1–15): Copper Ore, Rough Stone · *rare:* Malachite, Tigerseye
- **T2** (15–30): Tin & Silver Ore, Coarse Stone · *rare:* Shadowgem, Moss Agate
- **T3** (30–40): Iron & Gold Ore, Heavy Stone · *rare:* Jade, Citrine
- **T4** (40–50): Mithril & Truesilver Ore, Solid Stone · *rare:* Star Ruby, Blue Sapphire
- **T5** (50–60): Truesilver & Thorium Ore · *rare:* Azerothian Diamond, Arcane Crystal
- **T6** (60–70): Fel Iron, Adamantite, Khorium · *rare:* TBC epic gems, Mote of Earth
- **T7** (70–80): Cobalt, Saronite, Titanium · *rare:* Northrend epic gems

### 🐾 Skinner's Crate (leather; rare: hides / special leather)
- **T1**: Light Leather · *rare:* Light Hide
- **T2**: Medium Leather · *rare:* Medium Hide
- **T3**: Heavy Leather · *rare:* Heavy Hide
- **T4**: Thick Leather · *rare:* Thick Hide
- **T5**: Rugged Leather · *rare:* Rugged Hide
- **T6**: Knothide Leather · *rare:* Fel Scales, Wind Scales
- **T7**: Borean Leather · *rare:* Arctic Fur, Nerubian Chitin

### 🧵 Tailor's Crate (cloth)
- **T1**: Linen Cloth
- **T2**: Wool Cloth
- **T3**: Silk Cloth
- **T4**: Mageweave Cloth
- **T5**: Runecloth
- **T6**: Netherweave Cloth · *rare:* Netherweb Spider Silk
- **T7**: Frostweave Cloth · *rare:* motes for Ebonweave / Moonshroud / Spellcloth

### 🌿 Herbalist's Crate (herbs)
- **T1** (1–15): Peacebloom, Silverleaf, Earthroot
- **T2** (15–30): Mageroyal, Briarthorn, Bruiseweed, Stranglekelp
- **T3** (30–40): Kingsblood, Liferoot, Wild Steelbloom
- **T4** (40–50): Fadeleaf, Khadgar's Whisker, Sungrass
- **T5** (50–60): Golden Sansam, Dreamfoil, Mountain Silversage · *rare:* Black Lotus
- **T6** (60–70): Felweed, Dreaming Glory, Terocone · *rare:* Nightmare Vine
- **T7** (70–80): Goldclover, Talandra's Rose, Lichbloom, Icethorn · *rare:* Frost Lotus

### 🪓 Woodcutter's Crate (wood — new profession, names draft; rare: saps / resins)
- **T1** (1–15): Soft Wood · *rare:* Sticky Sap
- **T2** (15–30): Rough Wood · *rare:* Pine Resin
- **T3** (30–40): Hard Wood · *rare:* Amber Sap
- **T4** (40–50): Seasoned Wood · *rare:* Hardened Resin
- **T5** (50–60): Ironbark Wood · *rare:* Heartwood Sap
- **T6** (60–70): Fel Wood · *rare:* Fel Resin
- **T7** (70–80): Frostwood · *rare:* Frozen Sap
- *(Final wood tiers + rare saps/resins locked in the Woodcutting profession doc.)*

### 🎣 Fisher's Crate (fish)
- **T1** (1–15): Longjaw Mud Snapper, Brilliant Smallfish
- **T2** (15–30): Bristle Whisker Catfish, Rainbow Fin Albacore
- **T3** (30–40): Rockscale Cod, Oily Blackmouth
- **T4** (40–50): Firefin Snapper, Nightfin Snapper
- **T5** (50–60): Stonescale Eel, Deviate Fish · *rare:* Winter Squid
- **T6** (60–70): Golden Darter, Zangarian Sporefish, Figluster's Mudfish
- **T7** (70–80): Musselback Sculpin, Dragonfin Angelfish, Glacial Salmon · *rare:* Fangtooth Herring

### 🍖 Cook's Crate (cooking ingredients)
- **T1** (1–15): Stringy Wolf Meat, Small Egg, Chunk of Boar Meat
- **T2** (15–30): Coyote Meat, Mutton, Crawler Meat
- **T3** (30–40): Boar Ribs, Bear Meat, Clam Meat
- **T4** (40–50): Red Wolf Meat, Turtle Meat, Meaty Slab
- **T5** (50–60): Tender Crab Meat, Tiger Meat, Giant Egg · *rare:* spices
- **T6** (60–70): Clefthoof Meat, Buzzard Meat, Warped Flesh
- **T7** (70–80): Chunk o' Mammoth, Shoveltusk Flank, Worm Meat · *rare:* Northern Spices

## Rare procs
- Rare mats **do appear in crates**, at the **same rarity as world nodes** (a gem/mote isn't more
  common just because it came from a crate).
- **Only Mining currently has designed rare procs** (gems, motes). Skinning, Tailoring, Herbalism,
  Woodcutting, Fishing, Cooking each need their **own rare mats designed** — TBD per-profession, to be
  detailed in each profession file. (Woodcutting's rare **saps/resins** are drafted above.)

## Data / tables touched 🟢
- `item_template`: one row per crate (class 15 Misc / container-opening via `spellid`/loot ref, or the
  "quest reward container" pattern). Reserve a custom ID block (crates in the 100000+ item range).
  **Set the BoP flag** (`bonding = 1`) and make them **non-stacking** (`stackable = 1`).
- `item_loot_template`: the roll table per crate (base mats + rare procs at node rates).
- Referenced by `quest_template.RewardChoiceItemID*` (quest rework) and optionally mob/event loot.

## Tuning knobs
- Exact yield: **6–12 mats/crate** (~3 nodes) — tune per tier.
- Rare-proc rates **match world-node rates**.
- Per-profession **rare-mat design** (TODO, in each profession file).

## Anti-abuse / balance
- **Bind-on-pickup** — decided. Stops high-level players farming low-level quests just to harvest their
  crates; you get the crate for the quests you actually do at-level.
- Crates **supplement, not replace** gathering — 6–12 mats keeps world nodes the primary firehose.

## Acceptance criteria
- [ ] All **seven** crate families exist across **tiers 1–7** and open to tier-appropriate mats (6–12).
- [ ] Rare procs appear at node rarity; base mats dominate.
- [ ] Crates are **BoP** and **non-stacking** (max stack 1).
- [ ] Wired into quest rewards as choosable options.

## Open questions
- Final per-tier mat lists locked per-profession (esp. the **rare** mats for non-Mining professions).
- Woodcutter's wood tier names/rares (pending the Woodcutting profession doc).
