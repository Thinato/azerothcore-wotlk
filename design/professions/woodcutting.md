# Profession: Woodcutting

- **Type:** Gathering
- **Skill line ID:** custom/TBD (new skill line — reserve alongside the 100000+ spell/ability block)
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** tree gameobjects in the world (new node type, modeled like Herbalism/Mining)
- **Feeds into:** Woodworking (staves/bows/wands/ammo); Blacksmithing (hafts & shields); Engineering (gun stocks)
- **Fed by:** n/a (world nodes) — supplemented by Woodcutter's Crates
- **Status:** 🧭 Planned — **new** gathering skill; source of truth for wood tiers + rare saps/resins

## Fantasy / role
The lumberjack. On a crafting-first server Woodcutting is a **brand-new third gathering line** feeding
ranged/caster weapon crafting (staves, bows, wands, ammo via Woodworking) *and* propping up two metal
crafts (Blacksmithing hafts/shields, Engineering gun stocks). Like every gatherer it now **costs a
primary slot** (see [02-progression-and-slots.md](../02-progression-and-slots.md)), weighed against a
crafting slot. Unlike ore and herbs, its nodes and skill line do not exist in stock 3.3.5a — this is
the ambitious "third hard rock" gatherer.

## Unique perk / incentive
- **Find rare saps/resins** — high-skill woodcutters surface node-rare saps and resins (Heartwood Sap,
  Fel Resin, Frozen Sap) at world-node rarity, plus a passive "extra log" proc at the cap (incentive to
  master even after everything else is done). These rares are the chase mats for top Woodworking recipes.
- **Kindling / campfire** — woodcutter-only self-cast that plants a short-lived **campfire** (Cooking
  fire + minor out-of-combat rest buff) from gathered kindling. Free utility only this gatherer gets;
  self-only, no combat power.

## Branching / specializations
None. Like Herbalism, a gatherer stays a clean supply skill — its "branching" is really the downstream
crafts it feeds (Woodworking primarily, plus Blacksmithing/Engineering), chosen by the crafting slot the
player pairs with it, not by a gating spell here.

## Gathering loop
- Tree nodes are harvest gameobjects tuned for **increased respawn** (a core pillar — see the
  node-respawn feature), modeled on Herbalism's herbs / Mining's veins but under a **new skill line**.
  Tiered stands by zone level.
- Each successful chop yields base wood log(s) + a chance at a node-rare sap/resin; skill-up on
  orange/yellow nodes. Occasional **kindling** drops feed the campfire perk.
- **Woodcutter's Crate** (quest reward) ≈ ~3 nodes of the matching tier — supplements, doesn't replace,
  the world firehose. Its per-tier contents mirror this table (see
  [profession-crates.md](../features/profession-crates.md)); the crate doc **defers the final wood tiers
  and rares to this file**, so the table below is canonical.

### Wood tiers (skill 1–1000) — **canonical**
Classic **1–350** · TBC **350–700** · WotLK **700–1000** — contiguous, caps landing exactly on
350/700/1000. Classic's five woods mirror Mining's five bands; TBC/WotLK split into expansion woods to
fill their ranges. The Woodcutter's Crate anchors T6 on **Fel Wood** and T7 on **Frostwood** (the lead
wood of each expansion); the intermediate TBC/WotLK woods below fill the contiguous skill curve.

| Skill band | Stand | Yields (base · *rare*) |
|---|---|---|
| 1–70 | Soft Wood | Soft Wood · *Sticky Sap* |
| 70–140 | Rough Wood | Rough Wood · *Pine Resin* |
| 140–210 | Hard Wood | Hard Wood · *Amber Sap* |
| 210–290 | Seasoned Wood | Seasoned Wood · *Hardened Resin* |
| 290–350 | Ironbark Wood | Ironbark Wood · *Heartwood Sap* |
| 350–475 | Fel Wood (TBC) | Fel Wood · *Fel Resin* |
| 475–600 | Terokkar Wood (TBC) | Terokkar Wood · *Bramblesap* |
| 600–700 | Netherwood (TBC) | Netherwood · *Nether Resin* |
| 700–820 | Northern Pine (WotLK) | Northern Pine · *Chilled Sap* |
| 820–920 | Crystalsong Wood (WotLK) | Crystalsong Wood · *Crystalline Resin* |
| 920–1000 | Frostwood (WotLK) | Frostwood · *Frozen Sap* |

## Respawn / tuning 🟢
- Node respawn timers cut significantly (exact values in the node-respawn feature doc).
- Watch stand density vs population so trees aren't perpetually stripped or perpetually idle — as with
  ore/herbs, but here the whole node type is new, so density is a fresh tuning surface.

## Feasibility note 🟡🔴
- A **new gathering skill that interacts with world nodes** is the hardest gatherer to build — the
  "third hard rock" ([01-feasibility.md](../01-feasibility.md)). Herbalism/Mining gathering is
  **hardcoded** in core, so tree nodes under a new skill line likely need **core/module support** (🟡)
  plus a **client patch** (🔴) for the new skill line, node models, and tooltips.
- Realistic path: model "trees" as **Herbalism-style harvest gameobjects** bound to the new skill, but
  a **spike is required** to confirm the core can drive gathering for a non-stock skill line.
- New custom **skill-line ID** and gather-spell IDs must be reserved (100000+ / reserved item range) to
  avoid upstream collisions.

## Cross-profession / interactions
- **Woodworking** (crafting): logs → **refined wood** → staves, bows, crossbows, wands, ammo, thrown.
  Woodcutting is its lifeline. (See [woodworking.md](woodworking.md).)
- **Blacksmithing** (crafting): consumes Woodworking's **refined wood / handles** for weapon
  hafts (axes, maces, polearms) and **shield backing** — so Woodcutting feeds BS *through* Woodworking,
  exactly as specced in [blacksmithing.md](blacksmithing.md) (BS owns shields/hafts; Woodworking owns
  staves/bows/wands/arrows).
- **Engineering** (crafting): refined wood for **gun stocks**.
- **Cooking**: the campfire perk provides a cooking fire on demand.

## UI category tabs 🔴
Gathering has no craft list, but the custom AddOn can surface the woodcutter's own actions as tabs:
**Gather Log | Campfire** (a panel showing known woods by tier and the campfire cooldown). Refining
logs into refined wood lives under Woodworking's tabs, not here.

## Open questions
- ~~Campfire tuning?~~ **Decided (launch values):** lasts 2 min, 5-min cooldown, counts as a cooking
  fire, +10% out-of-combat regen while near it.
- ~~"Extra log" passive?~~ **Decided:** same gatherer pattern (+1 log 10% from 500, 20% at Mastery,
  sap chance ×1.25 at Mastery). Trees also proc motes/crystallized elements (see
  [../balance.md](../balance.md)).
- ~~Intermediate woods: own stands? Crate T6/T7 list all woods?~~ **Decided:** each wood gets its own
  zone stands (Terokkar Forest; Netherstorm/Blade's Edge; Borean/Howling Fjord/Grizzly Hills;
  Crystalsong; Storm Peaks/Icecrown). The crate side was settled in [DECISIONS.md](../DECISIONS.md)
  (two base woods + the top wood as a 10% bonus).
- ~~Saps procs only?~~ **Decided:** procs only (5% Classic, 4% TBC/WotLK) + 4→1 upward conversion
  inside an expansion + the Artisan's Seal floor. Refined Frostwood needs no sap.
- Confirm the core/module path for a new gathering skill during the feasibility spike (🟡🔴).
