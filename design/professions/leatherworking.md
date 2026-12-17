# Profession: Leatherworking

- **Type:** Crafting
- **Skill line ID:** 165
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** n/a (consumes leather/hides/scales)
- **Feeds into:** gear for leather/mail classes; armor kits (leg armors, armor patches); drums; leather enhancement kits
- **Fed by:** Skinning (leather/hides/scales); Tailoring (thread / some cloth)
- **Status:** 🧭 Planned — leather/mail crafter (parallels Blacksmithing for plate/mail)

## Fantasy / role
The leatherworker/armorer for the light side of the armor chart. On this server Leatherworking is a
*primary gear source* for **leather AND mail** wearers — the best leather chest or mail girdle was
crafted, not looted. The mirror of Blacksmithing (plate/mail), deeply tied to Skinning.

## Unique perk / incentive
- Crafts **self-only leg armors and drums** — a leatherworker's own legs get the best armor, and only a
  leatherworker can pop the WotLK raid-buff **drums** for their group.
- **Leatherworker-exclusive armor kits** (leg armors, armor patches) that non-crafters can't apply at
  full value — a core LW power draw that keeps the profession worth having after mastery.

## Branching / specializations 🟡🔴
Classic LW split, kept and extended. Specialization = learning a gating spell; recipes check it.
(Unlock skills rescaled to the 1000 cap — draft, tune after testing.)

| Branch | Unlocked at | Focus | Exclusive? |
|---|---|---|---|
| Dragonscale LW | skill 400 | Mail armor from dragon/beast scales | pick one branch |
| Elemental LW | skill 400 | Elemental-imbued leather & mail | " |
| Tribal LW | skill 400 | Leather armor, drums, armor kits | " |

- Exclusivity is the identity mechanic. Enforcing "one branch only" (can't learn all) is 🟡 (server
  check or unlearn-cost design). Decision: **exclusive**, with a **paid respec** to switch branches
  (same rule as Blacksmithing's branches).

## Progression tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** (matches the expansion-gated cap). Bands align
one-to-one with Skinning's leather tiers, so a skinner's output always feeds the next LW band.

| Skill band | Theme | Key inputs | Key outputs |
|---|---|---|---|
| 1–90 | Light | Light Leather | crude leather armor, armor kits |
| 90–175 | Medium/Heavy | Medium/Heavy Leather | leather/mail leveling gear |
| 175–260 | Heavy/Thick | Heavy/Thick Leather, thread | stronger gear, armor patches |
| 260–350 | Rugged | Rugged Leather, Rugged Hide | rare Classic leather/mail |
| 350–475 | Knothide (TBC) | Knothide Leather | TBC leveling leather/mail |
| 475–600 | Knothide + scales (TBC) | Knothide Leather, Fel/Wind Scales | dragonscale/elemental gear, kits |
| 600–700 | Heavy Knothide (TBC) | Heavy Knothide Leather | rare TBC gear |
| 700–820 | Borean (WotLK) | Borean Leather | WotLK leveling leather/mail |
| 820–920 | Borean + chitin (WotLK) | Borean Leather, Nerubian Chitin | leg armors, leather enhancement kits |
| 920–1000 | Heavy Borean (WotLK) | Heavy Borean Leather (*Arctic Fur* in top items only) | endgame gear, drums, top kits |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| Handstitched Leather Vest | 1 | Light Leather | leveling leather | classic tutorial recipe |
| Cured Heavy Hide | 150 | Heavy Hide + salt | intermediate mat | **no cooldown** |
| Nerubian Leg Armor | 850 | Borean Leather + Nerubian Chitin | self-only leg armor | LW-exclusive perk hook |
| Drums of the Wild | 900 | Heavy Borean Leather + Arctic Fur | raid-buff drums | leatherworker-only use |

## Cross-profession: thread & cloth
- **Thread / some cloth** are required for many LW pieces (stitching, linings) — sourced from
  **Tailoring** (bolts/thread). Skinning supplies the leather half; Tailoring the binding half.
- **Blacksmithing** owns plate (and shares mail as a heavy-metal alternative); Leatherworking owns
  leather and the **scale-mail** path — the two together cover every armor class.

## Enhancement kits
- **Leather & mail gear enhancement kits are Leatherworking's domain** — the LW parallel to
  Blacksmithing's metal kits (cross-ref [../features/item-enhancements.md](../features/item-enhancements.md)).
- **Kit costs scale by leather tier**: illustrative low tier *Light Upgrade Kit* = 12 Light Leather;
  higher tiers consume Borean/Heavy Borean Leather, and Godly/Mythical kits require **rare mats**
  (Arctic Fur, Nerubian Chitin, raid hides).
- Kits are **always-successful, no-RNG** applications (see the enhancements doc); the cost is the
  deliberately non-cheap kit, not risk.

## UI category tabs 🔴
Proposed tabs in the custom UI: **Leather Armor | Mail Armor | Armor Kits | Leg Armors | Drums |
Enhancement Kits | Materials**. (Dozens of items per tab — exactly why the native list UI fails.)

## Open questions
- ~~Drum use restricted to leatherworkers?~~ **Decided: yes** — self/party drums are an LW-only perk.
- ~~Leg armors self-only or tradeable?~~ **Decided: self-only** (the LW power draw), matching BS's
  self-only smithing perks.
- ~~Spec unlock and branch split?~~ **Decided:** 400 (launch value). Dragonscale = mail; Elemental =
  agility/melee leather; Tribal = caster/healer leather + drums + armor kits.
- ~~How much Tailoring thread/cloth?~~ **Decided:** thread stays a vendor item; Tailoring bolts appear
  in ~25% of LW recipes, 1–2 bolts each, and never in the cheapest leveling recipe of a band.
- ~~Godly/Mythical leather rare sourcing?~~ **Decided:** catalysts use Cured Rugged Hide / Nether
  Dragonscales / Arctic Fur + Relic Shards / raid Essences; no raid-only hides (see
  [upgrade-kits.md](../features/upgrade-kits.md)).
