# Profession: Tailoring

- **Type:** Crafting
- **Skill line ID:** 197
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** n/a (consumes cloth — a **humanoid mob drop**, not a world node)
- **Feeds into:** gear for cloth wearers; bags; spellthreads (leg enchants); shirts; cloth enhancement kits
- **Fed by:** **cloth from humanoid mob drops** (Linen → Frostweave); Tailor's Crate supplements
- **Status:** 🧭 Planned — reference **crafting** profession for the cloth line

## Fantasy / role
The weaver. On this server Tailoring is the *primary gear source* for cloth wearers — casters and
healers dress in what a tailor sewed. It also owns the game's **biggest bags**, leg **spellthreads**,
and the special high-end cloths. Unlike ore or herbs, cloth has **no world node**: it drops from
**humanoid mobs** as you kill them, so a tailor is fed by the leveling firehose everyone already runs
through. The **Tailor's Crate** supplements when a run comes up short.

## Unique perk / incentive
- **Biggest bags in the game** are tailor-exclusive — an always-in-demand power draw that keeps
  Tailoring valuable long after gear is mastered.
- **Spellthreads** — leg enchantments only a tailor can craft (cross-ref
  [item-enhancements.md](../features/item-enhancements.md); occupies the permanent-enchant leg slot).
- **Cloth-to-bolt** refining (cloth → bolts) is a tailor-only intermediate, mirroring smelting for BS.
- **No cloth cooldowns** — the retail daily cooldowns on Ebonweave / Moonshroud / Spellcloth are
  **removed** here (crafting-first). Craft as much special cloth as your mats allow.

## Branching / specializations 🟡🔴
Classic cloth split, kept. Specialization = learning a gating spell; special-cloth recipes check it.
(Unlock skills rescaled to the 1000 cap — draft, tune after testing.)

| Branch | Unlocked at | Focus | Exclusive? |
|---|---|---|---|
| Mooncloth Tailoring | skill 700 | Mooncloth (spirit/healing cloth) | pick one of the three |
| Shadoweave Tailoring | skill 700 | Shadoweave (shadow/spell-dmg cloth) | " |
| Spellfire Tailoring | skill 700 | Spellfire (fire/spell-dmg cloth) | " |

- Exclusivity is the identity mechanic. Enforcing "one branch only" (can't learn all) is 🟡 (server
  check or unlearn-cost design). Decision: **exclusive**, with a **paid respec** to switch branches.
- New branch names in the custom UI are 🔴 (client).

## Progression tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** (matches the expansion-gated cap). Cloth
bands are **contiguous** and align with the Tailor's Crate contents; caps land exactly on 350/700/1000.

| Skill band | Theme | Key inputs | Key outputs |
|---|---|---|---|
| 1–75 | Linen | Linen Cloth / Bolt of Linen | starter robes, small bags, shirts |
| 75–150 | Wool | Wool Cloth / Bolt of Woolen | leveling cloth armor, bags |
| 150–225 | Silk | Silk Cloth / Bolt of Silk | stronger cloth gear, mid bags |
| 225–300 | Mageweave | Mageweave Cloth / Bolt of Mageweave | rare cloth gear, larger bags |
| 300–350 | Runecloth | Runecloth / Bolt of Runecloth | Classic endgame cloth, big bags |
| 350–475 | Netherweave (TBC) | Netherweave Cloth / Bolt of Netherweave | TBC leveling cloth, Netherweave bags |
| 475–600 | Netherweave (TBC) | Netherweave (+ ≤1 Netherweb Spider Silk in ≤⅓ of recipes) | TBC gear, spellthreads (early) |
| 600–700 | Imbued Netherweave (TBC) | Imbued Netherweave | rare TBC cloth, larger bags |
| 700–820 | Frostweave (WotLK) | Frostweave Cloth / Bolt of Frostweave | WotLK leveling cloth, Frostweave bags |
| 820–920 | Frostweave (WotLK) | Frostweave + special-cloth motes | WotLK gear, spellthreads, cloth enhancement kits |
| 920–1000 | Special cloths (WotLK) | Ebonweave / Moonshroud / Spellcloth (motes) | endgame cloth/bags, top kits |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| **Craft Linen Cloth** | 1 | 1 Peacebloom | Linen Cloth | **spell 100200** (skill 197, rank 1) — proof-of-concept |
| Bolt of Linen Cloth | 1 | 2 Linen Cloth | Bolt of Linen | cloth-to-bolt refine (tailor-only) |
| Linen Bag | 5 | Bolt of Linen | small bag | biggest-bags perk hook |
| Ebonweave | 950 | Ebonweave motes + Frostweave | special cloth | **no cooldown** |

## Cross-profession / interactions
- **Enchanting:** spellthreads are Tailoring's leg-slot enchant, but sit **alongside** Enchanting's
  weapon/gear enchants without colliding (see [enchanting.md](enchanting.md) and the four-system note
  in [item-enhancements.md](../features/item-enhancements.md)).
- **Cloth enhancement kits** are Tailoring's domain — they enhance **cloth armor** (cross-ref
  [item-enhancements.md](../features/item-enhancements.md); catalog & costs in
  [upgrade-kits.md](../features/upgrade-kits.md), e.g. *Linen Upgrade Kit* = 12 Bolt of Linen Cloth).
- **Cloth supply is a humanoid mob drop**, not a gatherer's node — so Tailoring competes with no
  gathering slot for its mats; anyone killing humanoids feeds it. Tailor's Crate tops up (see
  [profession-crates.md](../features/profession-crates.md)).

## UI category tabs 🔴
Proposed tabs in the custom UI: **Cloth Armor | Bags | Spellthreads | Shirts | Special Cloths |
Kits | Materials**. (Dozens of items per tab — exactly why the native trade-skill window fails.)

## Open questions
- ~~Ebonweave / Moonshroud / Spellcloth daily cooldowns?~~ **Decided: removed** — no cooldowns,
  crafting-first.
- ~~Spec unlock skill and branch scope?~~ **Decided:** 700 (launch value); each branch gates its
  namesake cloth **and** its branch gear set, as in retail.
- ~~Cloth rare list?~~ **Decided:** Classic: Thick/Ironweb Spider Silk, Shadow Silk, Felcloth; TBC:
  Netherweb Spider Silk; WotLK: Crystallized Shadow/Life/Fire (as built in the crates). Netherweb is
  ≤ 1 per recipe and in ≤ ⅓ of 475–600 recipes (see [../balance.md](../balance.md)).
- ~~Non-humanoid cloth?~~ **Decided:** strictly humanoid (+ Tailor's Crate); spider silks stay on
  spiders.
