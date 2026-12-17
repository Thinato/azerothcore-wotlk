# Feature: Profession Crates

- **Tier:** 🟢 Data
- **Status:** ✅ Implemented (data) — `data/sql/updates/pending_db_world/rev_1797529767024521684.sql`.
  Applied to `acore_world` and checked. Quest-reward wiring is owned by
  [quest-reward-rework.md](quest-reward-rework.md).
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

## Implementation

### Crate items (`item_template` 100001–100067)
- Entry = `100000 + family*10 + tier`. Families: 0 Miner, 1 Skinner, 2 Tailor, 3 Herbalist,
  4 Woodcutter, 5 Fisher, 6 Cook. Entries ending in 0, 8 and 9 are unused.
- Name: `<Family>'s Crate (Tier N)`, for example `Herbalist's Crate (Tier 3)` = `100033`.
- `class` 15 (Misc), `Flags` 4 (`ITEM_FLAG_HAS_LOOT`): right-click opens the loot window, the same way
  Blizzard lockboxes and `Heavy Crate` (13874) work. No spell or script needed.
- `bonding` 1 (BoP), `stackable` 1, `SellPrice` 0 (cannot be sold to a vendor, so no gold farming).
- `displayid` 8928: the Blizzard `Heavy Crate` / `Sealed Crate` model.
- One short flavour line per family in `description`.

| Tier | Quality | ItemLevel | RequiredLevel |
|---|---|---|---|
| T1 | Common (1) | 10 | 1 |
| T2 | Common (1) | 20 | 10 |
| T3 | Uncommon (2) | 35 | 25 |
| T4 | Uncommon (2) | 45 | 35 |
| T5 | Uncommon (2) | 55 | 45 |
| T6 | Rare (3) | 65 | 58 |
| T7 | Rare (3) | 75 | 68 |

RequiredLevel sits about 5 levels below each band's start (58 and 68 for the expansions), so a
player who turns in a slightly high quest can still open the crate.

### Loot model (`item_loot_template`)
- **Base mats:** `GroupId` 0, `Chance` 100. They always drop. Their `MinCount` adds up to 6, and their
  `MaxCount` adds up to 10 or 11.
- **Rare roll:** `GroupId` 1 with explicit chances. At most **one** rare per crate, with a count of 1–2.
  The largest possible crate is base max + 2, so no more than **12**.
- Every crate gives **6–12 mats**, about **8.0–8.6 on average** (the per-crate figures are in the tables).
- The chance of a rare per crate is about the **chance on a single world node**, not three times it.
  Gems are 0.25–3% each. Lotus-class herbs are 2–3%. "Next-tier" secondary mats (Silver, Gold,
  Truesilver, Khorium, Titanium, the next cloth or wood) are 10–15%.

### Woodcutting materials (`item_template` 100100–100130, new)
Woodcutting does not exist in stock 3.3.5a, so its mats were created here from the canonical table in
[woodcutting.md](../professions/woodcutting.md): **11 logs** (100100–100110) and **11 saps/resins**
(100120–100130). The full list is in [id-ranges.md](../id-ranges.md).
- `class` 7 (Trade Goods), `subclass` 11 (Other), stack 20. Logs are Common, saps/resins Uncommon.
- Display IDs are taken from existing Blizzard wood/sap items (Simple Wood, Bundle of Wood, Star Wood,
  Heartswood, Salvaged Wood, Crystalline Heartwood, Crystallized Bark, Stonetalon Sap, Webwood Ichor).
- ⚠️ **They are server-side only.** They have no `Item.dbc` row in the client. The client learns about
  them through the item query packet, so name, icon and tooltip show up (sometimes only after a moment
  or a re-log, while the cache fills). A client patch is needed only if that becomes a problem. Nothing
  uses them yet except the Woodcutter's Crates; Woodworking recipes will.

## Final per-tier contents
Item IDs were checked against `acore_world.item_template`. "Yield" counts mats per crate.

### Miner's Crate — `100001`–`100007`
| Tier | Entry | Base (always) | Rare (one roll, GroupId 1) | Yield min–max | Avg |
|---|---|---|---|---|---|
| T1 | `100001` | Copper Ore `2770` ×4–7, Rough Stone `2835` ×2–3 | Malachite `774` 3%, Tigerseye `818` 3% (Σ 6%) | 6–11 | 8.1 |
| T2 | `100002` | Tin Ore `2771` ×4–7, Coarse Stone `2836` ×2–3 | Silver Ore `2775` 15% ×1–2, Shadowgem `1210` 3%, Moss Agate `1206` 3% (Σ 21%) | 6–12 | 8.3 |
| T3 | `100003` | Iron Ore `2772` ×4–7, Heavy Stone `2838` ×2–3 | Gold Ore `2776` 15% ×1–2, Jade `1529` 3%, Citrine `3864` 3% (Σ 21%) | 6–12 | 8.3 |
| T4 | `100004` | Mithril Ore `3858` ×4–7, Solid Stone `7912` ×2–3 | Truesilver Ore `7911` 15% ×1–2, Star Ruby `7910` 2%, Blue Sapphire `12361` 2% (Σ 19%) | 6–12 | 8.3 |
| T5 | `100005` | Thorium Ore `10620` ×4–7, Dense Stone `12365` ×2–3 | Truesilver Ore `7911` 15% ×1–2, Azerothian Diamond `12800` 2%, Arcane Crystal `12363` 2% (Σ 19%) | 6–12 | 8.3 |
| T6 | `100006` | Fel Iron Ore `23424` ×3–5, Adamantite Ore `23425` ×3–5 | Khorium Ore `23426` 10% ×1–2; Mote of Earth `22573` 15% ×1–2; 6 gems 1% each (`23077`, `21929`, `23112`, `23079`, `23117`, `23107`); 6 gems 0.5% each (`23436`, `23439`, `23440`, `23437`, `23438`, `23441`) (Σ 34%) | 6–12 | 8.5 |
| T7 | `100007` | Cobalt Ore `36909` ×3–5, Saronite Ore `36912` ×3–5 | Titanium Ore `36910` 10% ×1–2; Crystallized Earth `37701` 15% ×1–2; 6 gems 1% each (`36917`, `36923`, `36920`, `36929`, `36926`, `36932`); 6 gems 0.5% each (`36918`, `36921`, `36924`, `36933`, `36930`, `36927`); 6 gems 0.25% each (`36919`, `36922`, `36925`, `36934`, `36931`, `36928`) (Σ 35.5%) | 6–12 | 8.5 |

### Skinner's Crate — `100011`–`100017`
| Tier | Entry | Base (always) | Rare (one roll, GroupId 1) | Yield min–max | Avg |
|---|---|---|---|---|---|
| T1 | `100011` | Light Leather `2318` ×4–7, Ruined Leather Scraps `2934` ×2–3 | Light Hide `783` 6% (Σ 6%) | 6–11 | 8.1 |
| T2 | `100012` | Medium Leather `2319` ×4–7, Light Leather `2318` ×2–3 | Medium Hide `4232` 6% (Σ 6%) | 6–11 | 8.1 |
| T3 | `100013` | Heavy Leather `4234` ×4–7, Medium Leather `2319` ×2–3 | Heavy Hide `4235` 6% (Σ 6%) | 6–11 | 8.1 |
| T4 | `100014` | Thick Leather `4304` ×4–7, Heavy Leather `4234` ×2–3 | Thick Hide `8169` 6%, Turtle Scale `8167` 10% ×1–2 (Σ 16%) | 6–12 | 8.2 |
| T5 | `100015` | Rugged Leather `8170` ×4–7, Thick Leather `4304` ×2–3 | Rugged Hide `8171` 6%, Heavy Scorpid Scale `15408` 5% ×1–2 (Σ 11%) | 6–12 | 8.1 |
| T6 | `100016` | Knothide Leather `21887` ×3–5, Knothide Leather Scraps `25649` ×3–5 | Fel Scales `25700` 5% ×1–2, Wind Scales `29547` 4% ×1–2, Thick Clefthoof Leather `25708` 4%, Cobra Scales `29539` 2%, Nether Dragonscales `29548` 2% (Σ 17%) | 6–12 | 8.2 |
| T7 | `100017` | Borean Leather `33568` ×3–5, Borean Leather Scraps `33567` ×3–5 | Nerubian Chitin `38558` 6% ×1–2, Jormungar Scale `38561` 4%, Icy Dragonscale `38557` 3%, Arctic Fur `44128` 2% (Σ 15%) | 6–12 | 8.2 |

### Tailor's Crate — `100021`–`100027`
| Tier | Entry | Base (always) | Rare (one roll, GroupId 1) | Yield min–max | Avg |
|---|---|---|---|---|---|
| T1 | `100021` | Linen Cloth `2589` ×6–10 | Wool Cloth `2592` 10% ×1–2 (Σ 10%) | 6–12 | 8.2 |
| T2 | `100022` | Wool Cloth `2592` ×4–7, Linen Cloth `2589` ×2–3 | Silk Cloth `4306` 10% ×1–2 (Σ 10%) | 6–12 | 8.2 |
| T3 | `100023` | Silk Cloth `4306` ×4–7, Wool Cloth `2592` ×2–3 | Mageweave Cloth `4338` 10% ×1–2, Thick Spider's Silk `4337` 3% (Σ 13%) | 6–12 | 8.2 |
| T4 | `100024` | Mageweave Cloth `4338` ×4–7, Silk Cloth `4306` ×2–3 | Runecloth `14047` 10% ×1–2, Shadow Silk `10285` 3% (Σ 13%) | 6–12 | 8.2 |
| T5 | `100025` | Runecloth `14047` ×4–7, Mageweave Cloth `4338` ×2–3 | Felcloth `14256` 3%, Ironweb Spider Silk `14227` 3% (Σ 6%) | 6–11 | 8.1 |
| T6 | `100026` | Netherweave Cloth `21877` ×6–10 | Netherweb Spider Silk `21881` 5% (Σ 5%) | 6–11 | 8.1 |
| T7 | `100027` | Frostweave Cloth `33470` ×6–10 | Crystallized Shadow `37703` 3% ×1–2, Crystallized Life `37704` 3% ×1–2, Crystallized Fire `37702` 3% ×1–2 (Σ 9%) | 6–12 | 8.1 |

### Herbalist's Crate — `100031`–`100037`
| Tier | Entry | Base (always) | Rare (one roll, GroupId 1) | Yield min–max | Avg |
|---|---|---|---|---|---|
| T1 | `100031` | Peacebloom `2447` ×2–4, Silverleaf `765` ×2–4, Earthroot `2449` ×2–3 | — (Σ 0%) | 6–11 | 8.5 |
| T2 | `100032` | Mageroyal `785` ×2–3, Briarthorn `2450` ×2–3, Bruiseweed `2453` ×1–2, Stranglekelp `3820` ×1–2 | Swiftthistle `2452` 10% (Σ 10%) | 6–11 | 8.1 |
| T3 | `100033` | Kingsblood `3356` ×2–4, Liferoot `3357` ×2–3, Wild Steelbloom `3355` ×2–3 | Goldthorn `3821` 10% ×1–2 (Σ 10%) | 6–12 | 8.2 |
| T4 | `100034` | Fadeleaf `3818` ×2–4, Khadgar's Whisker `3358` ×2–3, Sungrass `8838` ×2–3 | Purple Lotus `8831` 8% ×1–2, Wildvine `8153` 3% (Σ 11%) | 6–12 | 8.2 |
| T5 | `100035` | Golden Sansam `13464` ×2–4, Dreamfoil `13463` ×2–3, Mountain Silversage `13465` ×2–3 | Black Lotus `13468` 2% (Σ 2%) | 6–11 | 8.0 |
| T6 | `100036` | Felweed `22785` ×2–4, Dreaming Glory `22786` ×2–3, Terocone `22789` ×2–3 | Mote of Life `22575` 10% ×1–2, Nightmare Vine `22792` 8% ×1–2, Fel Lotus `22794` 2% (Σ 20%) | 6–12 | 8.3 |
| T7 | `100037` | Goldclover `36901` ×2–3, Talandra's Rose `36907` ×2–3, Lichbloom `36905` ×1–2, Icethorn `36906` ×1–2 | Crystallized Life `37704` 10% ×1–2, Frost Lotus `36908` 3% (Σ 13%) | 6–12 | 8.2 |

### Woodcutter's Crate — `100041`–`100047`
| Tier | Entry | Base (always) | Rare (one roll, GroupId 1) | Yield min–max | Avg |
|---|---|---|---|---|---|
| T1 | `100041` | Soft Wood `100100` ×6–10 | Sticky Sap `100120` 5% (Σ 5%) | 6–11 | 8.1 |
| T2 | `100042` | Rough Wood `100101` ×4–7, Soft Wood `100100` ×2–3 | Pine Resin `100121` 5% (Σ 5%) | 6–11 | 8.1 |
| T3 | `100043` | Hard Wood `100102` ×4–7, Rough Wood `100101` ×2–3 | Amber Sap `100122` 5% (Σ 5%) | 6–11 | 8.1 |
| T4 | `100044` | Seasoned Wood `100103` ×4–7, Hard Wood `100102` ×2–3 | Hardened Resin `100123` 5% (Σ 5%) | 6–11 | 8.1 |
| T5 | `100045` | Ironbark Wood `100104` ×4–7, Seasoned Wood `100103` ×2–3 | Heartwood Sap `100124` 4% (Σ 4%) | 6–11 | 8.0 |
| T6 | `100046` | Fel Wood `100105` ×3–5, Terokkar Wood `100106` ×3–5 | Netherwood `100107` 10% ×1–2, Fel Resin `100125` 4%, Bramblesap `100126` 3%, Nether Resin `100127` 2% (Σ 19%) | 6–12 | 8.2 |
| T7 | `100047` | Northern Pine `100108` ×3–5, Crystalsong Wood `100109` ×3–5 | Frostwood `100110` 10% ×1–2, Chilled Sap `100128` 4%, Crystalline Resin `100129` 3%, Frozen Sap `100130` 2% (Σ 19%) | 6–12 | 8.2 |

### Fisher's Crate — `100051`–`100057`
| Tier | Entry | Base (always) | Rare (one roll, GroupId 1) | Yield min–max | Avg |
|---|---|---|---|---|---|
| T1 | `100051` | Raw Longjaw Mud Snapper `6289` ×3–5, Raw Brilliant Smallfish `6291` ×3–5 | Raw Loch Frenzy `6317` 8% ×1–2 (Σ 8%) | 6–12 | 8.1 |
| T2 | `100052` | Raw Bristle Whisker Catfish `6308` ×3–5, Raw Rainbow Fin Albacore `6361` ×3–5 | Deviate Fish `6522` 8% ×1–2, Raw Sagefish `21071` 5% (Σ 13%) | 6–12 | 8.2 |
| T3 | `100053` | Raw Rockscale Cod `6362` ×3–5, Oily Blackmouth `6358` ×3–5 | Raw Mithril Head Trout `8365` 8% ×1–2, Raw Greater Sagefish `21153` 5% (Σ 13%) | 6–12 | 8.2 |
| T4 | `100054` | Firefin Snapper `6359` ×3–5, Raw Nightfin Snapper `13759` ×3–5 | Raw Glossy Mightfish `13754` 8% ×1–2, Raw Spotted Yellowtail `4603` 5% ×1–2 (Σ 13%) | 6–12 | 8.2 |
| T5 | `100055` | Stonescale Eel `13422` ×3–5, Raw Whitescale Salmon `13889` ×3–5 | Winter Squid `13755` 8% ×1–2, Lightning Eel `13757` 3% (Σ 11%) | 6–12 | 8.2 |
| T6 | `100056` | Golden Darter `27438` ×2–4, Zangarian Sporefish `27429` ×2–4, Figluster's Mudfish `27435` ×2–3 | Mote of Water `22578` 8%, Furious Crawdad `27439` 5% (Σ 13%) | 6–12 | 8.6 |
| T7 | `100057` | Musselback Sculpin `41806` ×2–4, Dragonfin Angelfish `41807` ×2–3, Glacial Salmon `41809` ×2–3 | Fangtooth Herring `41810` 8% ×1–2, Crystallized Water `37705` 5% ×1–2, Nettlefish `41813` 5% ×1–2 (Σ 18%) | 6–12 | 8.3 |

### Cook's Crate — `100061`–`100067`
| Tier | Entry | Base (always) | Rare (one roll, GroupId 1) | Yield min–max | Avg |
|---|---|---|---|---|---|
| T1 | `100061` | Stringy Wolf Meat `2672` ×2–4, Small Egg `6889` ×2–3, Chunk of Boar Meat `769` ×2–4 | Goretusk Liver `723` 8% (Σ 8%) | 6–12 | 8.6 |
| T2 | `100062` | Coyote Meat `2673` ×2–3, Crawler Meat `2674` ×2–3, Boar Ribs `2677` ×1–2, Clam Meat `5503` ×1–2 | Raptor Egg `3685` 8% (Σ 8%) | 6–11 | 8.1 |
| T3 | `100063` | Big Bear Meat `3730` ×2–3, Giant Clam Meat `4655` ×2–3, Heavy Kodo Meat `12204` ×2–3 | Soothing Spices `3713` 10% ×1–2 (Σ 10%) | 6–11 | 7.7 |
| T4 | `100064` | Red Wolf Meat `12203` ×2–4, Turtle Meat `3712` ×2–3, Raptor Flesh `12184` ×2–3 | Zesty Clam Meat `7974` 8% ×1–2 (Σ 8%) | 6–12 | 8.1 |
| T5 | `100065` | Tender Crab Meat `12206` ×2–4, Tiger Meat `12202` ×2–3, Giant Egg `12207` ×2–3 | Hot Spices `2692` 10% ×1–2, Chimaerok Tenderloin `21024` 5% (Σ 15%) | 6–12 | 8.2 |
| T6 | `100066` | Clefthoof Meat `27678` ×2–4, Buzzard Meat `27671` ×2–3, Warped Flesh `27681` ×2–3 | Serpent Flesh `31671` 8% ×1–2, Talbuk Venison `27682` 5% ×1–2 (Σ 13%) | 6–12 | 8.2 |
| T7 | `100067` | Chunk o' Mammoth `34736` ×2–4, Shoveltusk Flank `43009` ×2–3, Worm Meat `43010` ×2–3 | Northern Spices `43007` 10% ×1–2, Rhino Meat `43012` 8% ×1–2 (Σ 18%) | 6–12 | 8.3 |

### Changes from the draft list (and why)
- **Miner T5:** Truesilver became a 15% secondary, and **Dense Stone** was added as the stone (Thorium
  veins give it, and Blacksmithing and Engineering need it). Small/Rich Thorium are not separate
  items; both give `Thorium Ore` 10620.
- **Miner T6 "TBC epic gems":** TBC epic gems never dropped from veins, so the vein drops are used
  instead: the 6 uncommon gems at 1% each and the 6 rare (blue) gems at 0.5% each.
- **Miner T7:** Cobalt + Saronite are the base and Titanium is a 10% bonus. Northrend epic gems roll at
  0.25% each, the way Titanium veins drop them.
- **Skinner T6/T7:** base is real leather + scraps (3–5 each), because Outland/Northrend skinning gives
  both. Extra scale/leather rares were added (Cobra, Nether Dragonscale, Thick Clefthoof; Jormungar,
  Icy Dragonscale).
- **Tailor:** classic tiers get the next cloth as a 10% bonus plus a spider silk or Felcloth at 3%.
  For T7, "motes for Ebonweave/Moonshroud/Spellcloth" became **Crystallized Shadow/Life/Fire**,
  because 3.3.5 makes those cloths from Eternal Shadow/Life/Fire.
- **Herbalist:** rares are the real node secondaries: Swiftthistle (T2), Goldthorn (T3),
  Purple Lotus/Wildvine (T4), Black Lotus (T5), Mote of Life + Fel Lotus (T6), Crystallized Life +
  Frost Lotus (T7). **Nightmare Vine** stays a T6 rare at 8%, as drafted. T1 has no rare, because
  Peacebloom/Silverleaf/Earthroot nodes have none.
- **Woodcutter T6/T7:** the crate follows Mining's pattern from the woodcutting doc's open question.
  T6 = Fel Wood + Terokkar Wood, with Netherwood as a 10% bonus. T7 = Northern Pine + Crystalsong
  Wood, with **Frostwood** as a 10% bonus. Each tier's saps are 2–4% rares.
- **Fisher T5:** **Deviate Fish** is a level-15 Barrens fish, so it moved to a T2 rare. T5 is
  Stonescale Eel + Raw Whitescale Salmon. Each classic tier gets a pool-style rare (Loch Frenzy,
  Sagefish, Mithril Head Trout, Glossy Mightfish, Winter Squid, Lightning Eel).
- **Cook:** "Mutton" and "Meaty Slab" are not real items. The doc's T3 items (Boar Ribs, Bear Meat,
  Clam Meat) are level-15-ish. The lists were remapped to items of the right level:
  - T2: Coyote, Crawler, Boar Ribs, Clam.
  - T3: Big Bear Meat, Giant Clam Meat, Heavy Kodo Meat.
  - T4: Red Wolf, Turtle, Raptor Flesh.

  T5 "spices" = Hot Spices plus Chimaerok Tenderloin (Dirge's Chops).

## Rare procs
- Rare mats **do appear in crates**, at the **same rarity as world nodes** (a gem/mote isn't more
  common just because it came from a crate). This is implemented as one rare roll per crate at
  single-node rates.
- No new rare items (100200–100399) were needed. Every non-Mining rare is an existing Blizzard item.

## Balance check
- A world node of the matching tier gives about 3–4 mats (ore + stone, or 1–3 herbs, or a skin's
  leather + scraps). Three nodes ≈ 9–12 mats. The average crate gives **~8.2**, about 70–90% of three
  nodes, and one rare roll instead of three. Crates **top up** gathering and never beat it. With node
  respawn also halved ([DECISIONS.md](../DECISIONS.md)), world nodes stay the main source.
- High-value tiers are the riskiest: T6/T7 base ore/leather is 6–10 per crate, and epic/blue gems are
  ≤ 0.5% each. A quest crate cannot be turned into a gem farm.
- Base mats always drop, so a crate never feels empty. There is no "1 Copper Ore" outcome.

## Data / tables touched 🟢
- `item_template`: 49 crates (100001–100067) and 22 Woodcutting mats (100100–100130).
- `item_loot_template`: 236 rows. Entries 100001–100067 are base mats (`GroupId` 0) plus the rare roll
  (`GroupId` 1).
- Referenced by `quest_template.RewardChoiceItemID*` (quest rework) and optionally mob/event loot.

## Tuning knobs
- Exact yield: **6–12 mats/crate** (~3 nodes). Tune it with the base `MinCount`/`MaxCount`.
- Rare-proc rates **match world-node rates**: the `Chance` of the `GroupId` 1 rows.
- To regenerate, edit the counts in the migration. The DELETE-then-INSERT on entry ranges
  100000–100069 and 100100–100130 makes it re-runnable.

## Anti-abuse / balance
- **Bind-on-pickup** — decided. Stops high-level players farming low-level quests just to harvest their
  crates; you get the crate for the quests you actually do at-level.
- Crates **supplement, not replace** gathering — 6–12 mats keeps world nodes the primary firehose.
- `SellPrice` 0: crates cannot be sold to vendors.

## Acceptance criteria
- [x] All **seven** crate families exist across **tiers 1–7** and open to tier-appropriate mats (6–12).
- [x] Rare procs appear at node rarity; base mats dominate.
- [x] Crates are **BoP** and **non-stacking** (max stack 1).
- [ ] Wired into quest rewards as choosable options. (Owned by the quest reward rework.)
- [ ] In-game smoke test: open one crate per family on a running worldserver.

## Open questions
- `codestyle-sql.py` flags `DELETE FROM item_template` (an upstream rule that protects Blizzard items).
  Here the DELETE is intended: it only touches the custom ranges and makes the migration re-runnable.
- Should Woodcutting mats get client `Item.dbc` rows (better icons/tooltips before caching) once the
  Woodcutting client patch exists?
- Crate display: all families share the Heavy Crate model. Per-family icons need a client patch.
