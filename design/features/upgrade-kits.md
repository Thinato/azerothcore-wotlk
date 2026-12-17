# Feature: Upgrade Kits (catalog)

- **Tier:** 🟢 Data (kit items + recipes) — mechanics/validation live in the enhancement module
  ([item-enhancements.md](item-enhancements.md)) 🟡
- **Status:** 🚧 First slice built — module validation done, Classic kits T1–T5 of all 8 lines + 35 recipes
  (server side); catalysts, T6–T11 and the client recipe patch pending
- **Depends on:** [item-enhancements.md](item-enhancements.md) (ladder, storage);
  [content-scaling.md](content-scaling.md) (boss mats); [../balance.md](../balance.md) (cost model)

## Implementation status (first slice)
Built in `modules/mod-item-enhancements` +
`data/sql/updates/pending_db_world/rev_1797531391669389029.sql`:
- **Kits T1–T5 of every line** (40 items: `100400 + line*12 + (tier-1)`, tiers 1–5). Class 0 / subclass 6,
  uncommon, BoE, stack 20, `SellPrice` = half the reagents' vendor value (no vendor arbitrage). Each kit
  has one charge of spell **47101**, which the module turns into "apply this kit" (see
  [item-enhancements.md](item-enhancements.md), "Implementation").
- **`custom_upgrade_kit`** (world) is live: `item_entry, line, tier, kind`. Godly / Mythical catalysts
  only need rows with kind 1 / 2 and tier 5 / 8 / 11 (their expansion's top tier); the module already
  enforces steps 5–8, Masterful+ first, and expansion-endgame eligibility.
- **35 recipes** (`101000 + line*12 + (tier-1)`), auto-learned at the tier's recipe skill (30 / 100 / 175 /
  240 / 300), yellow +25 / gray +50, server side only. **The client `Spell.dbc` / `SkillLineAbility.dbc`
  patch is still needed** for them to show in the trade window (pipeline: project memory
  `custom-recipe-pipeline`).
- **Validation** follows "Targeting rules" (next section), with the deviations below.

Deviations from the catalog (logged in [../DECISIONS.md](../DECISIONS.md)):
- **Joinery (line 4):** kit items exist, **no recipes** yet — the Woodworking skill line (901) and the
  refined-wood reagents do not exist. Recipe spells 101048–101052 stay reserved.
- **Honing T2–T5:** the refined-wood secondary is replaced for now by the band's sharpening stone
  (Coarse / Heavy / Solid / Dense Sharpening Stone, 1 each). Switch to refined wood when Woodworking ships.
- **Setting T1–T5:** "gem A or gem B" became the first gem listed (Malachite, Shadowgem, Jade, Aquamarine,
  Star Ruby); a recipe can only name one reagent.
- **Tinker:** accepts guns and **any** weapon/armor with `RequiredSkill = 202`, not only head-slot goggles —
  otherwise Engineering-only trinkets and other gear would have no kit at all (rule 2 bars every other line).
  Consumable (bomb/dummy) kits are not in v1, as rule 7 allows.
- **Kits per step:** steps 3–4 need two kits **of the same item entry** in the bags; mixing a T3 and a T5
  kit of the same line is not counted together.
- Real item spread checked against the tier ceilings: almost every weapon/armor item falls into the
  tier its RequiredLevel suggests (of 20,150 items, only 11 with RequiredLevel ≤ 50 are pushed up a tier by
  ItemLevel), so the ceilings stay.

## Purpose
The **catalog** of upgrade-kit items: which profession crafts them, their reagents, which items they
can target, and what each enhancement step costs. The *how it works* (labels, stacking, storage) is in
[item-enhancements.md](item-enhancements.md).

## Kit lines (who crafts, what they enhance)
Eight lines. Each line validates targets by **item class / subclass / InventoryType** (3.3.5 values).

| # | Line | Profession | Kit name pattern | Valid targets |
|---|---|---|---|---|
| 0 | Plating | Blacksmithing | *<Metal> Plating Kit* | Armor (class 4) subclass **3 Mail, 4 Plate**, not shields |
| 1 | Honing | Blacksmithing | *<Metal> Honing Kit* | Weapon (class 2) subclass **0/1 Axe, 4/5 Mace, 6 Polearm, 7/8 Sword, 13 Fist, 15 Dagger** |
| 2 | Stitching | Tailoring | *<Cloth> Stitching Kit* | Armor subclass **1 Cloth** (includes every cloak, InventoryType 16) |
| 3 | Tanning | Leatherworking | *<Leather> Tanning Kit* | Armor subclass **2 Leather, 3 Mail** |
| 4 | Joinery | Woodworking | *<Wood> Joinery Kit* | Weapon subclass **2 Bow, 10 Staff, 16 Thrown, 18 Crossbow, 19 Wand**; Armor subclass **6 Shield** (shields + bucklers) |
| 5 | Tinker | Engineering | *<Metal> Tinker Kit* | Weapon subclass **3 Gun**; any armor with `RequiredSkill = 202` in the head slot (**goggles**); whitelisted **bombs/grenades + target dummies** (see consumable rule) |
| 6 | Setting | Jewelcrafting | *<Metal> Setting Kit* | Armor subclass **0** with InventoryType **2 Neck, 11 Finger, 12 Trinket** |
| 7 | Binding | Inscription | *<Ink> Binding Kit* | Armor subclass 0 InventoryType **23 Held-in-off-hand**; relics (subclass **7 Libram, 8 Idol, 9 Totem, 10 Sigil**) |

### Targeting rules (module validation, in order)
1. **Global exclusions:** shirts (InventoryType 4), tabards (19), bags/quivers (class 1/11), **ammo
   (class 6)**, fishing poles (2/20), misc weapons (2/14), heirlooms (quality 7), items with no stats.
2. **Engineering first:** an item with `RequiredSkill = 202` accepts **only** Tinker kits (so goggles
   never take Plating/Tanning/Stitching kits even though they are mail/leather/cloth).
3. **Mail is shared:** both Plating (BS) and Tanning (LW) kits are valid on mail — either crafter's
   kit works, because both professions craft mail.
4. **Woodworking "not ammo" rule:** Joinery kits reject class 6 **and any item with `stackable > 1`**.
   Thrown weapons are durable, non-stacking ranged-slot items in 3.3.5, so they stay valid.
5. **Wands** are "wooden weapons" for kits — every wand (also Enchanting-made wands) takes Joinery kits.
6. **Tier ceiling:** the kit's tier must be **≥ the item's tier** (table below). A higher kit works on a
   lower item; a lower kit is refused on a higher item.
7. **Consumable rule (Engineering only):** bombs/grenades/dummies are stackable, so the module stores
   the tier on the stack; splitting copies the tier, merging is only allowed between equal tiers.
   Consumables stop at **Masterful+** (no Godly/Mythical). If the stack hook proves costly in the
   module spike, v1 ships Tinker kits for guns + goggles only.

## Kit tiers (shared by all lines)
Eleven tiers. T1–T5 match the crate/quest level bands; TBC and WotLK each get three.

| Tier | Item ceiling (RequiredLevel ≤ / ItemLevel ≤) | Recipe skill | Base mat count |
|---|---|---|---|
| T1 | 15 / 25 | 30 | 12 |
| T2 | 30 / 40 | 100 | 12 |
| T3 | 40 / 50 | 175 | 12 |
| T4 | 50 / 60 | 240 | 12 |
| T5 | 60 / 92 (Classic endgame) | 300 | 12 |
| T6 | 65 / 115 | 400 | 10 |
| T7 | 70 / 128 | 525 | 10 |
| T8 | 70 / 164 (TBC endgame) | 650 | 8–10 |
| T9 | 75 / 187 | 740 | 8 |
| T10 | 80 / 219 | 850 | 8 |
| T11 | 80 / 284 (all) | 950 | 8 |

**Rule: regular kits never use rare mats.** Rares (lotus, Arcane Crystal, Titanium, Arctic Fur, saps,
epic gems) are reserved for the Godly/Mythical catalysts below. Secondaries are cheap cross-profession
or vendor reagents. T1 is always a single reagent (keeps the illustrative costs exact).

## Regular kit catalog (Superior → Masterful+)
Item ID = `100400 + line*12 + (tier-1)`; recipe spell = `101000 + line*12 + (tier-1)`.

### 0 · Blacksmithing — Plating (Mail/Plate)
| T | Kit | Reagents |
|---|---|---|
| 1 | Copper Plating Kit *(was "Copper Upgrade Kit")* | 12 Copper Bar |
| 2 | Bronze Plating Kit | 12 Bronze Bar, 2 Coarse Stone |
| 3 | Iron Plating Kit | 12 Iron Bar, 2 Heavy Stone |
| 4 | Mithril Plating Kit | 12 Mithril Bar, 2 Solid Stone |
| 5 | Thorium Plating Kit | 12 Thorium Bar, 2 Dense Stone |
| 6 | Fel Iron Plating Kit | 10 Fel Iron Bar, 1 Mote of Earth |
| 7 | Adamantite Plating Kit | 10 Adamantite Bar, 2 Mote of Earth |
| 8 | Khorium Plating Kit | 6 Adamantite Bar, 4 Khorium Bar, 1 Primal Earth |
| 9 | Cobalt Plating Kit | 8 Cobalt Bar, 1 Crystallized Earth |
| 10 | Saronite Plating Kit | 8 Saronite Bar, 2 Crystallized Earth |
| 11 | Titansteel Plating Kit | 8 Saronite Bar, 1 Titanium Bar, 1 Eternal Earth |

### 1 · Blacksmithing — Honing (metal melee weapons)
Same metal as Plating; the secondary is the band's **refined wood** from Woodworking (grip/haft).

| T | Kit | Reagents |
|---|---|---|
| 1 | Copper Honing Kit | 12 Copper Bar |
| 2 | Bronze Honing Kit | 12 Bronze Bar, 1 Refined Rough Wood |
| 3 | Iron Honing Kit | 12 Iron Bar, 1 Refined Hard Wood |
| 4 | Mithril Honing Kit | 12 Mithril Bar, 1 Refined Seasoned Wood |
| 5 | Thorium Honing Kit | 12 Thorium Bar, 1 Refined Ironbark |
| 6 | Fel Iron Honing Kit | 10 Fel Iron Bar, 1 Refined Fel Wood |
| 7 | Adamantite Honing Kit | 10 Adamantite Bar, 1 Refined Terokkar |
| 8 | Khorium Honing Kit | 6 Adamantite Bar, 4 Khorium Bar, 1 Refined Netherwood |
| 9 | Cobalt Honing Kit | 8 Cobalt Bar, 1 Refined Pine |
| 10 | Saronite Honing Kit | 8 Saronite Bar, 1 Refined Crystalsong |
| 11 | Titansteel Honing Kit | 8 Saronite Bar, 1 Titanium Bar, 1 Refined Frostwood |

### 2 · Tailoring — Stitching (Cloth)
| T | Kit | Reagents |
|---|---|---|
| 1 | Linen Stitching Kit *(was "Linen Upgrade Kit")* | 12 Bolt of Linen Cloth |
| 2 | Wool Stitching Kit | 12 Bolt of Woolen Cloth, 1 Fine Thread |
| 3 | Silk Stitching Kit | 12 Bolt of Silk Cloth, 1 Silken Thread |
| 4 | Mageweave Stitching Kit | 12 Bolt of Mageweave, 1 Heavy Silken Thread |
| 5 | Runecloth Stitching Kit | 12 Bolt of Runecloth, 1 Rune Thread |
| 6 | Netherweave Stitching Kit | 10 Bolt of Netherweave, 1 Rune Thread |
| 7 | Imbued Stitching Kit | 8 Bolt of Netherweave, 2 Bolt of Imbued Netherweave |
| 8 | Greater Imbued Stitching Kit | 8 Bolt of Imbued Netherweave, 1 Mote of Mana |
| 9 | Frostweave Stitching Kit | 8 Bolt of Frostweave, 1 Eternium Thread |
| 10 | Imbued Frostweave Stitching Kit | 6 Bolt of Frostweave, 2 Bolt of Imbued Frostweave |
| 11 | Greater Frostweave Stitching Kit | 8 Bolt of Imbued Frostweave, 1 Eternium Thread |

### 3 · Leatherworking — Tanning (Leather/Mail)
| T | Kit | Reagents |
|---|---|---|
| 1 | Light Tanning Kit *(was "Light Upgrade Kit")* | 12 Light Leather |
| 2 | Medium Tanning Kit | 12 Medium Leather, 1 Fine Thread |
| 3 | Heavy Tanning Kit | 12 Heavy Leather, 1 Silken Thread |
| 4 | Thick Tanning Kit | 12 Thick Leather, 1 Heavy Silken Thread |
| 5 | Rugged Tanning Kit | 12 Rugged Leather, 1 Rune Thread |
| 6 | Knothide Tanning Kit | 10 Knothide Leather, 1 Rune Thread |
| 7 | Heavy Knothide Tanning Kit | 6 Knothide Leather, 2 Heavy Knothide Leather |
| 8 | Greater Knothide Tanning Kit | 8 Heavy Knothide Leather, 1 Mote of Air |
| 9 | Borean Tanning Kit | 8 Borean Leather, 1 Eternium Thread |
| 10 | Heavy Borean Tanning Kit | 6 Borean Leather, 2 Heavy Borean Leather |
| 11 | Nerubian Tanning Kit | 6 Heavy Borean Leather, 2 Nerubian Chitin |

### 4 · Woodworking — Joinery (staves, bows, crossbows, wands, thrown, shields)
Secondary is a strip of the band's leather (grip wrap) — a Skinning tie.

| T | Kit | Reagents |
|---|---|---|
| 1 | Softwood Joinery Kit | 12 Refined Soft Wood |
| 2 | Roughwood Joinery Kit | 12 Refined Rough Wood, 1 Medium Leather |
| 3 | Hardwood Joinery Kit | 12 Refined Hard Wood, 1 Heavy Leather |
| 4 | Seasoned Joinery Kit | 12 Refined Seasoned Wood, 1 Thick Leather |
| 5 | Ironbark Joinery Kit | 12 Refined Ironbark, 1 Rugged Leather |
| 6 | Felwood Joinery Kit | 10 Refined Fel Wood, 1 Knothide Leather |
| 7 | Terokkar Joinery Kit | 10 Refined Terokkar, 2 Knothide Leather |
| 8 | Netherwood Joinery Kit | 8 Refined Netherwood, 1 Heavy Knothide Leather |
| 9 | Pine Joinery Kit | 8 Refined Pine, 1 Borean Leather |
| 10 | Crystalsong Joinery Kit | 8 Refined Crystalsong, 2 Borean Leather |
| 11 | Frostwood Joinery Kit | 8 Refined Frostwood, 1 Heavy Borean Leather |

### 5 · Engineering — Tinker (guns, goggles, bombs, dummies)
| T | Kit | Reagents |
|---|---|---|
| 1 | Copper Tinker Kit | 8 Copper Bar, 2 Rough Blasting Powder |
| 2 | Bronze Tinker Kit | 8 Bronze Bar, 2 Coarse Blasting Powder |
| 3 | Iron Tinker Kit | 8 Iron Bar, 2 Heavy Blasting Powder |
| 4 | Mithril Tinker Kit | 8 Mithril Bar, 2 Solid Blasting Powder |
| 5 | Thorium Tinker Kit | 8 Thorium Bar, 2 Dense Blasting Powder |
| 6 | Fel Iron Tinker Kit | 8 Fel Iron Bar, 2 Elemental Blasting Powder |
| 7 | Adamantite Tinker Kit | 8 Adamantite Bar, 1 Mote of Fire |
| 8 | Khorium Tinker Kit | 6 Adamantite Bar, 1 Khorium Power Core |
| 9 | Cobalt Tinker Kit | 8 Cobalt Bar, 1 Crystallized Fire |
| 10 | Saronite Tinker Kit | 8 Saronite Bar, 2 Crystallized Fire |
| 11 | Titanium Tinker Kit | 6 Saronite Bar, 2 Titanium Bar, 1 Eternal Fire |

### 6 · Jewelcrafting — Setting (neck, rings, trinkets)
| T | Kit | Reagents |
|---|---|---|
| 1 | Copper Setting Kit | 8 Copper Bar, 2 Malachite or Tigerseye |
| 2 | Silver Setting Kit | 8 Silver Bar, 2 Shadowgem or Moss Agate |
| 3 | Gold Setting Kit | 8 Gold Bar, 2 Jade or Citrine |
| 4 | Truesilver Setting Kit | 8 Truesilver Bar, 2 Aquamarine or Citrine |
| 5 | Thorium Setting Kit | 8 Thorium Bar, 2 Star Ruby or Blue Sapphire |
| 6 | Fel Iron Setting Kit | 8 Fel Iron Bar, 2 TBC uncommon gems (any) |
| 7 | Adamantite Setting Kit | 8 Adamantite Bar, 3 TBC uncommon gems (any) |
| 8 | Khorium Setting Kit | 4 Khorium Bar, 2 TBC rare (blue) gems (any) |
| 9 | Cobalt Setting Kit | 8 Cobalt Bar, 2 Northrend uncommon gems (any) |
| 10 | Saronite Setting Kit | 6 Saronite Bar, 3 Northrend uncommon gems (any) |
| 11 | Titanium Setting Kit | 6 Saronite Bar, 2 Northrend rare (blue) gems (any) |

### 7 · Inscription — Binding (off-hand tomes, relics)
| T | Kit | Reagents |
|---|---|---|
| 1 | Moonglow Binding Kit | 8 Moonglow Ink |
| 2 | Midnight Binding Kit | 6 Midnight Ink, 2 Light Parchment |
| 3 | Lion's Binding Kit | 6 Lion's Ink, 2 Common Parchment |
| 4 | Jadefire Binding Kit | 6 Jadefire Ink, 2 Common Parchment |
| 5 | Celestial Binding Kit | 6 Celestial Ink, 2 Heavy Parchment |
| 6 | Ethereal Binding Kit | 6 Ethereal Ink, 2 Heavy Parchment |
| 7 | Greater Ethereal Binding Kit | 8 Ethereal Ink, 2 Heavy Parchment |
| 8 | Nether Binding Kit | 8 Ethereal Ink, 1 Mote of Mana |
| 9 | Sea Binding Kit | 6 Ink of the Sea, 2 Resilient Parchment |
| 10 | Greater Sea Binding Kit | 8 Ink of the Sea, 2 Resilient Parchment |
| 11 | Northern Binding Kit | 8 Ink of the Sea, 1 Crystallized Life |

## Cost curve along the ladder
Each application advances **one** step and consumes kits of a valid tier:

| Step → label | Consumes | Cumulative (per item) |
|---|---|---|
| 1 → Superior | 1 kit | 1 kit |
| 2 → Superior+ | 1 kit | 2 kits |
| 3 → Masterful | 2 kits | 4 kits |
| 4 → Masterful+ | 2 kits | **6 kits** |
| 5 → Godly | 1 Godly Catalyst | 6 kits + 1 G |
| 6 → Godly+ | 1 Godly Catalyst | 6 kits + 2 G |
| 7 → Mythical | 1 Mythical Catalyst | 6 kits + 2 G + 1 M |
| 8 → Mythical+ | 1 Mythical Catalyst | **6 kits + 2 G + 2 M** |

- **Masterful+ on one item** ≈ 6 kits ≈ **48–72 base mats** of that tier. A full plate set (8 armor
  slots) at T11 ≈ 48 kits ≈ 384 Saronite Bars + 48 Titanium Bars — about 5–6 h of mining for a
  self-supplied crafter (see [../balance.md](../balance.md)).
- Leveling gear is usually taken to Superior/Superior+ only (1–2 kits); full Masterful+ is for the
  piece you will wear for a while. Replacing an item loses its enhancement — that loss is a deliberate
  mat sink (no transfer in v1).

## Godly / Mythical track (rare materials)
Godly/Mythical steps need a **catalyst**, crafted by the same kit line from its top regular kit +
**dungeon/raid boss mats** ([content-scaling.md](content-scaling.md)) + the line's **profession rare**.

### Eligibility
- The item must already be **Masterful+** (step 4).
- The item must be an **expansion-endgame item**: Classic catalysts → RequiredLevel 60 items (T5 band,
  ItemLevel ≤ 92); TBC → RequiredLevel 70 items with ItemLevel 100–164 (T7–T8); WotLK → RequiredLevel 80
  items (T10–T11). Northrend leveling gear (RequiredLevel 70–79 above ItemLevel 164) is not eligible.
  A later-expansion catalyst also works on an earlier item (wasteful, allowed).

### Catalyst recipes
| Catalyst | Reagents | Recipe skill (Classic / TBC / WotLK) |
|---|---|---|
| **Godly Catalyst** | 2 top kits of the line (T5 / T8 / T11) + 2 **Relic Shards** of the expansion + 1 line rare | 325 / 675 / 975 |
| **Mythical Catalyst** | 1 Godly Catalyst + 1 **raid Essence** of the expansion + 1 line rare | 345 / 695 / 995 |

### Line rare per expansion
| Line | Classic | TBC | WotLK |
|---|---|---|---|
| Plating / Honing (BS) | 1 Arcanite Bar | 2 Khorium Bar | 2 Titanium Bar |
| Stitching (Tailoring) | 1 Mooncloth | 2 Netherweb Spider Silk | 1 Ebonweave / Moonshroud / Spellweave (any) |
| Tanning (LW) | 1 Cured Rugged Hide | 2 Nether Dragonscales | 1 Arctic Fur |
| Joinery (WW) | 1 Heartwood Sap | 1 Nether Resin | 1 Frozen Sap |
| Tinker (Engi) | 1 Arcanite Bar | 1 Primal Air | 2 Titanium Bar |
| Setting (JC) | 1 Azerothian Diamond | 1 TBC rare (blue) gem | 1 Dragon's Eye |
| Binding (Inscription) | 2 Ink of the Sky | 2 Darkflame Ink | 2 Snowfall Ink |

### Boss mats (defined here, dropped per [content-scaling.md](content-scaling.md))
| ID | Item | Source |
|---|---|---|
| 100600 | Azerothian Relic Shard | every Classic dungeon boss |
| 100601 | Primordial Essence | Classic raid bosses |
| 100602 | Outland Relic Shard | every TBC dungeon boss |
| 100603 | Fel-Touched Essence | TBC raid bosses |
| 100604 | Northrend Relic Shard | every WotLK dungeon boss |
| 100605 | Titanic Essence | WotLK raid bosses |

Drop model and the **6 shards → 1 essence** exchange (so dungeon-only players can still reach
Mythical) are in [content-scaling.md](content-scaling.md) and [../balance.md](../balance.md).

**Per item, Masterful+ → Mythical+** (4 Godly-equivalents, 2 inside the Mythicals): **8 top kits,
8 Relic Shards, 2 Essences, 6 line rares.** A full 17-slot WotLK set ≈ 136 shards + 34 essences —
a months-long endgame chase, roughly 11 h of solo dungeons + 6 five-player raid clears.

## ID allocation
| Range | Use |
|---|---|
| Items 100400–100495 | Regular kits: `100400 + line*12 + (tier-1)` (slot 11 of each line reserved) |
| Items 100496–100499 | Reserved |
| Items 100500–100547 | Catalysts: `100500 + line*6 + exp*2 + kind` (exp 0 Classic/1 TBC/2 WotLK; kind 0 Godly/1 Mythical) |
| Items 100548–100599 | Reserved (consumable-kit variants, future lines) |
| Items 100600–100605 | Boss mats (table above) |
| Items 100606–100699 | Reserved (more boss mats / token catalogue) |
| Spells 101000–101095 | Regular kit recipes, same offset as the item |
| Spells 101100–101147 | Catalyst recipes: `101100 + line*6 + exp*2 + kind` |
| Spells 101148–101999 | Reserved |

Example: Saronite Plating Kit (line 0, T10) = item **100409**, recipe **101009**. TBC Mythical
Catalyst (Joinery, line 4) = item 100500 + 24 + 2 + 1 = **100527**, recipe **101127**.

## Data / tables touched 🟢
- `item_template`: 88 kits + 48 catalysts + 6 boss mats. Kits/catalysts: class 0 consumable, BoE
  (tradeable — kits are a market good), stack 20; catalysts stack 5; boss mats stack 100, BoE.
- `spell_dbc` + `skilllineability_dbc` + client patch: 136 recipes (pipeline in project memory).
- Target validation (class/subclass/InventoryType, tier ceiling, step count) lives in the **module**,
  keyed by a `custom_upgrade_kit` table: `item_entry, line, tier, kind (regular/godly/mythical)`.

## Tuning knobs
- Base mat counts per tier (12 / 10 / 8) and the 1-1-2-2 step curve.
- Catalyst inputs (shards, essence, rare counts).
- Tier ceilings (RequiredLevel / ItemLevel) — check against the real item spread before building.

## Anti-abuse / balance
- Kits are BoE (market good) but the **enhancement** follows the item's bind state (unchanged).
- No regular kit uses a rare mat, so leveling never stalls on RNG.
- Catalysts are gated by boss mats that drop at a fixed rate under the 4h global reset.

## Acceptance criteria
- [ ] Every kit line has 11 tiers with recipes at the listed skills.
- [ ] Each line refuses items outside its subclass list; Joinery refuses ammo and stackables. *(implemented, untested in game)*
- [ ] A kit refuses an item above its tier ceiling and accepts items below it. *(implemented, untested in game)*
- [ ] Steps 1–4 consume 1/1/2/2 kits; steps 5–8 require the right catalyst on an eligible item. *(implemented; catalysts not built)*

## Open questions
- ~~Full kit list per tier per profession~~ **Decided:** 8 lines × 11 tiers above.
- ~~Reagent cost curve per tier~~ **Decided:** 12/10/8 base mats per kit, steps cost 1/1/2/2 kits.
- ~~Rare-material recipes for Godly/Mythical~~ **Decided:** catalysts (top kits + Relic Shards / raid
  Essence + line rare).
- ~~Item-subclass targeting rules~~ **Decided:** table + rules above.
- ~~Woodworking "not ammo" exclusion~~ **Decided:** reject class 6 and any `stackable > 1` item.
- Enhancement transfer when replacing gear (e.g. pay 1 kit to move the step count) — **recommend no**
  for v1 (it is a useful sink); revisit if players skip upgrading leveling gear entirely.
