# Profession: Fishing

- **Type:** Gathering
- **Skill line ID:** 356
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** open water + fishing pools (schools) in the world
- **Feeds into:** Cooking (fish); Alchemy (fish oils)
- **Fed by:** n/a (world water) — supplemented by **Fisher's Crate**
- **Status:** 🧭 Planned — gathering profession; **slot classification is open** (see below)

## Fantasy / role
The patient supply line for Cooking. Fishing is a relaxed, always-available gather — any water, any
time, no competing for finite nodes. On a cooking-heavy server it's the main firehose feeding
**well-fed** buffs and feasts, plus fish oils for Alchemy.

## Unique perk / incentive
- **Rare catches** — Old Ironjaw-style trophy fish and rare-quality pulls at low odds, a collector /
  prestige hook (mounts, titles, or vanity rewards TBD).
- **Lures & poles** — consumable lures and crafted poles boost skill/catch rate (fisher-only utility).
- **Water-walking utility** — high-skill fishing perk (buff or trinket) for crossing/working water,
  a genuinely useful non-combat power.

## Gathering loop
- Cast into **open water** anywhere for base fish, or work a **fishing pool (school)** for a richer,
  themed haul. Pools are **tuned for good respawn** so a worked spot keeps producing (a core pillar —
  see the node-respawn feature).
- Each successful catch yields base fish + a chance at a **rare catch**; skill-up on lower-skill water
  slows as you out-level a zone, pushing you to higher-tier water.
- **Fisher's Crate** (quest reward) ≈ ~3 pools of the matching tier — supplements, doesn't replace,
  the open-water firehose.

### Fish tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** — bands align with Cooking's food tiers and
the Fisher's Crate contents. Contiguous; caps land exactly on 350/700/1000.

| Skill band | Water / theme | Yields (base · *rare*) |
|---|---|---|
| 1–70 | Starter ponds | Longjaw Mud Snapper, Brilliant Smallfish |
| 70–140 | Rivers & lakes | Bristle Whisker Catfish, Rainbow Fin Albacore |
| 140–210 | Coastal | Rockscale Cod, Oily Blackmouth |
| 210–290 | Deep water | Firefin Snapper, Nightfin Snapper |
| 290–350 | Elite Classic pools | Stonescale Eel, Deviate Fish · *Winter Squid, Old Ironjaw* |
| 350–475 | Zangarmarsh (TBC) | Golden Darter, Zangarian Sporefish |
| 475–600 | Outland pools (TBC) | Figluster's Mudfish |
| 600–700 | Elite TBC pools | rare TBC fish · *trophy catches* |
| 700–820 | Borean coast (WotLK) | Musselback Sculpin |
| 820–920 | Northrend rivers (WotLK) | Dragonfin Angelfish |
| 920–1000 | Icy depths (WotLK) | Glacial Salmon · *Fangtooth Herring* |

## Respawn / tuning 🟢
- Pool (school) respawn timers tuned generous so worked spots stay productive on a small population.
- **Implemented:** fishing hole respawn halved, floor 60s (e.g. Lesser Sagefish School 3600s -> 1800s). Originals in
  `custom_gameobject_respawn_backup`. See [DECISIONS.md](../DECISIONS.md).
- Open water always yields something — Fishing should never feel node-starved like ore/herb can.

## Cross-profession / interactions
- **Cooking** is the primary consumer — nearly every high-tier dish wants fish; a fisher-cook is fully
  self-sufficient.
- **Alchemy** takes **fish oils** (e.g. Oily Blackmouth, Fangtooth Herring) for certain flasks/oils.
- **Inscription:** no — Fishing does not feed Inscription on this server.

## UI category tabs 🔴
Gathering has no craft list, but the custom AddOn can surface fishing aids as tabs:
**Catch Log | Lures & Poles | Rare Catches**. (Catch Log = per-zone fish tracking; the native UI has
no such surface.)

## Open questions
- **Secondary-slot question (shared across Cooking / Fishing / First Aid):** do these historically
  *secondary* professions cost a **primary slot**, or stay **free/secondary** as in retail?
  **Presumption for Fishing is different from its siblings:** Fishing is a genuine gathering
  **firehose** (it directly feeds Cooking the way Mining feeds Blacksmithing), so it's the one
  secondary that may deserve **reclassification as a primary gathering profession that costs a slot**.
  **Recommendation: reclassify Fishing as primary gathering (costs a slot)** to keep parity with
  Mining/Herbalism/Skinning; Cooking and First Aid stay free. **Flagged for the user to decide** — if
  Fishing stays free, a free profession out-produces the slotted gatherers, which unbalances the loop.
  **Interim (see [DECISIONS.md](../DECISIONS.md)):** stays secondary for now. *Balance view:* keep it
  free — fish feed Cooking (itself free) rather than gear, so a slot cost would make Fishing a dead
  pick; its mote/crystallized-water output is small. Owner decides.
- ~~Rare-catch payload?~~ **Decided:** vanity trophies + retail rare catches (e.g. Sea Turtle mount)
  at retail rates; pools also roll Mote of Water / Crystallized Water.
- ~~Lures/poles source?~~ **Decided:** basic lures from vendors, advanced lures and poles from
  Engineering (cross-profession tie).
- ~~Water-walking form?~~ **Decided:** out-of-combat passive granted by the Fishing Mastery perk.
