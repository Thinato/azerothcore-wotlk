# Profession: Woodworking

- **Type:** Crafting
- **Skill line ID:** custom/TBD (new skill line — reserve alongside the 100000+ spell/ability block)
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** n/a (consumes wood logs → refined wood)
- **Feeds into:** bows/staves/wands, ammo, kits; **refined wood + hafts/backing → Blacksmithing**; stocks → Engineering
- **Fed by:** Woodcutting (logs → refined wood); rare saps/resins from Woodcutting nodes
- **Status:** 🧭 Planned — **new** crafting skill, paired with Woodcutting

## Fantasy / role
The bowyer/fletcher/staffcrafter. Woodworking is the **primary source of wood weapons** — staves, bows,
crossbows, wands — and of the **ammo** (arrows, bullets stocks, thrown) that ranged classes burn through.
It also runs the **refined-wood supply line**: like Blacksmithing turns ore into bars, Woodworking turns
logs into **refined wood**, the bar-equivalent intermediate that *other* crafts (Blacksmithing shields &
hafts, Engineering gun stocks) depend on. Deeply tied to Woodcutting.

## Unique perk / incentive
- Can craft **self-only fletching tools** and **thrown-weapon returns** (flavor utility).
- Runs the **refined-wood intermediate**: Woodworking is the only source of refined wood, so BS shields
  & hafts and Engineering gun stocks route through it — cross-profession leverage that keeps Woodworking
  worth a slot even after the bow catalog is mastered.

## Branching / specializations 🟡🔴
Optional split, **proposed, open**. Specialization = learning a gating spell; recipes check it. Mirrors
Blacksmithing's Weaponsmith sub-branches but is **not decided** — Woodworking may ship flat.

| Branch | Unlocked at | Focus | Exclusive? |
|---|---|---|---|
| Bowyer | skill 400 | Bows, crossbows, ammo/thrown | pick one of Bowyer/Staffcrafter |
| Staffcrafter | skill 400 | Staves, wands, refined-wood goods | " |

- Exclusivity (can't learn both) is the identity mechanic if adopted — same 🟡 enforcement cost as BS
  (server check or paid respec). **Decision deferred**: propose Bowyer vs Staffcrafter, confirm during
  the branching spike; default is **no specialization** if enforcement proves costly.

## Progression tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** — bands are **contiguous** and match the wood
tiers locked in [woodcutting.md](woodcutting.md). Each band's refined wood is milled from that band's logs.

| Skill band | Theme | Key inputs | Key outputs |
|---|---|---|---|
| 1–70 | Soft Wood | Soft Wood → Refined Soft Wood | crude shortbows, training staves, coarse arrows |
| 70–140 | Rough Wood | Rough Wood → Refined Rough Wood | leveling bows/staves, wooden wands |
| 140–210 | Hard Wood | Hard Wood → Refined Hard Wood | recurve bows, hardwood staves, shield backing |
| 210–290 | Seasoned Wood | Seasoned Wood → Refined Seasoned Wood | crossbows, weapon hafts (BS), gun stocks (Engi) |
| 290–350 | Ironbark Wood | Ironbark Wood → Refined Ironbark | rare Classic bows/staves, sharp arrows |
| 350–475 | Fel Wood (TBC) | Fel Wood → Refined Fel Wood | TBC leveling bows/staves, fel-tipped ammo |
| 475–600 | Terokkar Wood (TBC) | Terokkar Wood → Refined Terokkar | TBC crossbows/wands, stronger hafts |
| 600–700 | Netherwood (TBC) | Netherwood → Refined Netherwood | rare TBC ranged weapons, charged wands |
| 700–820 | Northern Pine (WotLK) | Northern Pine → Refined Pine | WotLK leveling bows/staves |
| 820–920 | Crystalsong Wood (WotLK) | Crystalsong Wood → Refined Crystalsong | WotLK gear, enhancement kits |
| 920–1000 | Frostwood (WotLK) | Frostwood → Refined Frostwood (*Frozen Sap* in top items only) | endgame bows/staves/wands, top kits |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| Refined Soft Wood | 1 | Soft Wood logs | intermediate mat | **no cooldown**; the "bar" of Woodworking |
| Coarse Arrows | 1 | Refined Soft Wood | stack of ammo | fletcher tutorial recipe |
| Hardwood Shield Backing | 160 | Refined Hard Wood | **shield backing → Blacksmithing** | cross-profession hook |
| Seasoned Weapon Haft | 230 | Refined Seasoned Wood | **haft → Blacksmithing** (axe/mace) | cross-profession hook |
| Refined Frostwood | 940 | 2 Frostwood | intermediate mat | **no cooldown**; endgame input (no sap — see balance.md) |

## Cross-profession: metal & engineering
- **Weapon handles/hafts** for BS axes/maces/polearms and **shield backing** for BS shields are crafted
  here from **refined wood** and handed to Blacksmithing — matching [blacksmithing.md](blacksmithing.md)
  exactly: **BS makes the shields and hafts the weapons; Woodworking supplies the wood component**.
- **Woodworking keeps staves, bows, crossbows, wands, arrows/ammo, thrown** as its own domain (BS does
  not craft these).
- **Engineering** buys **gun stocks** (refined wood) for firearms.
- **Fed by Woodcutting**: every log and rare sap/resin comes from [woodcutting.md](woodcutting.md).

## Enhancement kits
Woodworking crafts **upgrade kits** that enhance the gear it makes: **staves, shields, bucklers, and
wooden weapons — NOT ammo/arrows** (per [item-enhancements.md](../features/item-enhancements.md), which
lists Woodworking as enhancing "Staves, Shields, Bucklers, wooden weapons — not ammo/arrows"). Godly/
Mythical kits need **rare saps/resins**; full catalog/costs in [upgrade-kits.md](../features/upgrade-kits.md).

## Feasibility note
- The **crafting** side is 🟢 once wood exists as a reagent: standard recipes
  ([01-feasibility.md](../01-feasibility.md)). The hard dependency is upstream — Woodworking is only as
  real as Woodcutting, which is the 🟡🔴 new-gathering "third hard rock" (new skill line + node logic +
  client patch). Woodworking itself adds a **new crafting skill line** (custom ID, client patch for the
  UI/recipes) but no new world-interaction logic.
- Reserve the new **skill-line ID** and recipe-spell IDs in the 100000+ / reserved item range.

## UI category tabs 🔴
Proposed tabs in the custom UI: **Bows & Crossbows | Staves | Wands | Ammo & Thrown | Shields &
Bucklers | Handles & Backing (to BS) | Kits | Materials**. (This is exactly why the native list UI
fails — dozens of items per tab.)

## Open questions
- **Specialization**: adopt Bowyer vs Staffcrafter (400 draft, exclusive) or ship flat? Decide during
  the branching spike. *Recommendation:* **ship flat**; Woodworking's identity is the refined-wood
  supply line, and a flat profession is less work for the newest skill line.
- ~~Do wands take Woodworking kits?~~ **Decided:** yes (all wands); thrown too; ammo and any stackable
  item never ([upgrade-kits.md](../features/upgrade-kits.md)).
- ~~Ammo economy?~~ **Decided:** consumable stacks as in 3.3.5, cheap (1 refined wood → 200 arrows).
- ~~Refined-wood ratios?~~ **Decided (launch values):** 2 logs → 1 refined wood; haft = 2 refined,
  shield backing = 3, gun stock = 2.
- ~~Skill-line/ID reservations?~~ **Decided:** skill lines 900 (Woodcutting) / 901 (Woodworking) in
  [id-ranges.md](../id-ranges.md).
