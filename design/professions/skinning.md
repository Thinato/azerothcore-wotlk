# Profession: Skinning

- **Type:** Gathering
- **Skill line ID:** 393
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** skinnable **creature corpses** (beasts, dragonkin) — not world gameobject nodes
- **Feeds into:** Leatherworking (leather, hides, scales)
- **Fed by:** n/a (mob corpses) — supplemented by Skinner's Crates
- **Status:** 🧭 Planned — corpse-harvest gatherer (the key variant of the Mining/Herbalism template)

## Fantasy / role
The hide supply line. On a crafting-first server Skinning is the lifeblood of Leatherworking — every
leather chestpiece and mail girdle traces back to a skinned beast. Like Mining it now **costs a primary
slot** (see [02-progression-and-slots.md](02-progression-and-slots.md)), a real commitment weighed
against a crafting slot.

## Unique perk / incentive
- **Find extra leather / rare hides** proc at node rarity — a skinner-only "double pelt" passive at high
  skill (incentive to master).
- Potential to **skin higher-level creatures earlier** than the vanilla skill formula allowed — softens
  the level wall so leather supply keeps pace with the crafting economy.

## Gathering loop
- Skinning harvests **creature corpses**, not harvest gameobjects — this is the key difference from
  Mining/Herbalism. There is **no node timer**: a skinner's "respawn" is **mob spawn density**, so the
  tuning lever is population/respawn of skinnable beasts in a zone, not a `pool_template` node timer.
- Each successful skin yields base leather + a chance at hides/scales; skill-up on the creatures whose
  level still gives orange/yellow skill points.
- **Skinner's Crate** (quest reward) ≈ ~3 corpses of the matching tier — supplements, doesn't replace,
  the world firehose of killable beasts.

### Leather tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** — bands align with Leatherworking's leather
inputs and the Skinner's Crate contents.

| Skill band | Creatures / theme | Yields (base · *rare*) |
|---|---|---|
| 1–70 | Low-level beasts | Light Leather · *Light Hide* |
| 70–140 | Plains/forest beasts | Medium Leather · *Medium Hide* |
| 140–210 | Larger beasts | Heavy Leather · *Heavy Hide* |
| 210–290 | Tough beasts/reptiles | Thick Leather · *Thick Hide* |
| 290–350 | Endgame Classic beasts | Rugged Leather · *Rugged Hide* |
| 350–475 | Outland beasts (TBC) | Knothide Leather · *Fel Scales* |
| 475–600 | Outland dragonkin (TBC) | Knothide Leather · *Wind Scales, Cobra Scales* |
| 600–700 | Elite Outland beasts (TBC) | Heavy Knothide Leather · *Nether Dragonscales* |
| 700–820 | Northrend beasts (WotLK) | Borean Leather · *Jormungar Scale* |
| 820–920 | Nerubians/dragonkin (WotLK) | Borean Leather, Nerubian Chitin · *Icy Dragonscale* |
| 920–1000 | Endgame Northrend beasts (WotLK) | Heavy Borean Leather · *Arctic Fur* |

## Respawn / tuning 🟢
- No node timers — the supply lever is **skinnable-mob spawn density and respawn** per zone.
- Watch beast density vs server population so leather supply matches Leatherworking demand without
  zones being stripped of killable beasts.

## Rare mats (skinning) 🟡
- Rare procs are **hides** (Light→Rugged Hide) in Classic and **scales** (Fel/Wind/Cobra/Nether,
  Jormungar/Icy Dragonscale) plus **Arctic Fur** / **Nerubian Chitin** in TBC/WotLK — matching the
  Skinner's Crate rare list. They roll at **node rarity** (a scale isn't more common from a crate).

## UI category tabs 🔴
Gathering has no craft list, but the custom AddOn can surface the skinner's derived actions as tabs:
**Skinning | Salvage** (a possible skinner-only "break down hides" action shares the leather theme).

## Interactions
- **Leatherworking** (see its doc): leather/hides/scales → leather **and** mail gear, kits, drums.
  Skinning is its lifeline — Skinning's leather tiers **are** Leatherworking's inputs.
- **Tailoring:** Leatherworking also draws thread/cloth from Tailoring; Skinning supplies the leather half.

## Open questions
- ~~Skinner passive strength?~~ **Decided:** same gatherer pattern — +1 leather 10% from 500, 20% at
  Mastery, rare chance ×1.25 at Mastery.
- ~~Skin above the level requirement?~~ **Decided:** a skinner can skin creatures up to **one band
  above** their current band (always orange); higher than that is refused.
- ~~Salvage tab?~~ **Decided:** no — Skinning stays a pure gatherer; hide curing belongs to LW.
- ~~Rare split hides vs scales?~~ **Decided:** as in the band table; hides ~5%, scales ~6–8%; Nerubian
  Chitin 30% base yield on nerubian/insect corpses; Arctic Fur 4% on 920+ beasts (see
  [../balance.md](../balance.md)).
