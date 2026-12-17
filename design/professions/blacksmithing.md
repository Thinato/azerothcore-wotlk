# Profession: Blacksmithing

- **Type:** Crafting
- **Skill line ID:** 164
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** n/a (consumes ore/bars)
- **Feeds into:** gear for plate/mail classes; sharpening stones; metal enhancement kits; shields
- **Fed by:** Mining (ore → bars); Woodworking (refined wood / handles for shields & weapon hafts)
- **Status:** 🧭 Planned — reference profession (fill this first, template the rest)

## Fantasy / role
The armorer/weaponsmith. On this server Blacksmithing is a *primary gear source* for plate and mail
wearers — if you want the best sword or breastplate, someone smithed it. Deeply tied to Mining.

## Unique perk / incentive
- Can craft **weapon chains / counterweights** and self-only smithing hammers.
- Exclusive **socket-adding** on certain crafted plate. **Armorsmith extra-sockets stack** with
  Blacksmithing's own glove/bracer sockets (decided) — stacking sockets is a core BS power draw and
  keeps BS worth having even after you've mastered everything.

## Branching / specializations 🟡🔴
Classic BS split, kept and extended. Specialization = learning a gating spell; recipes check it.
(Unlock skills rescaled to the 1000 cap — draft, tune after testing.)

| Branch | Unlocked at | Focus | Exclusive? |
|---|---|---|---|
| Armorsmith | skill 400 | Plate armor, shields, extra-socket pieces | pick one of Armor/Weapon |
| Weaponsmith | skill 400 | Weapons | " |
| ↳ Swordsmith | skill 550 | Swords | pick one sub-branch |
| ↳ Axesmith | skill 550 | Axes | " |
| ↳ Hammersmith | skill 550 | Maces/hammers | " |

- Exclusivity is the identity mechanic. Enforcing "one branch only" (can't learn all) is 🟡 (server
  check or unlearn-cost design). Decision: **exclusive**, with a paid respec to switch branches.

## Progression tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** (matches the expansion-gated cap). Classic's
four themes keep the original ratio; TBC/WotLK are split into bar sub-tiers to fill their ranges.

| Skill band | Theme | Key inputs | Key outputs |
|---|---|---|---|
| 1–90 | Copper | Copper Bars | crude weapons, buckles |
| 90–175 | Bronze/Iron | Bronze/Iron Bars, coal | mail/plate leveling gear |
| 175–260 | Steel/Mithril | Steel/Mithril Bars | stronger weapons, sharpening stones |
| 260–350 | Thorium | Thorium Bars, arcanite | rare weapons, extra-socket plate |
| 350–475 | Fel Iron (TBC) | Fel Iron Bars | TBC leveling plate/mail |
| 475–600 | Adamantite (TBC) | Adamantite Bars | TBC gear, socketed plate |
| 600–700 | Khorium (TBC) | Khorium Bars | rare TBC weapons |
| 700–820 | Cobalt (WotLK) | Cobalt Bars | WotLK leveling plate |
| 820–920 | Saronite (WotLK) | Saronite Bars | WotLK gear, metal enhancement kits |
| 920–1000 | Titansteel (WotLK) | Saronite Bars (Titansteel in top items only) | endgame plate/weapons, top enhancement kits |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| Rough Sharpening Stone | 1 | 1 Rough Stone | +dmg weapon buff | classic tutorial recipe |
| Copper Chestpiece | 40 | Copper Bars | leveling plate | |
| Extra-Socket Breastplate | 320 | Thorium + gems | plate w/ bonus socket | BS-exclusive perk hook |
| Titansteel Bar | 950 | Cobalt/Saronite + flux | intermediate mat | **no cooldown** |

## Cross-profession: wood
- **Weapon handles/hafts are required** for certain BS weapons (axes, maces, polearms) — sourced as
  **refined wood / handles from Woodworking** (which starts from Woodcutting).
- **Shields** are crafted by BS using **refined wood** (backing) + bars.
- Woodworking keeps **staves, bows, arrows, wands, etc.** as its own domain (see Woodworking doc).

## UI category tabs 🔴
Proposed tabs in the custom UI: **Plate Armor | Mail Armor | Shields | Swords | Axes | Maces |
Stones & Kits | Materials**. (This is exactly why the native list UI fails — dozens of items per tab.)

## Open questions
- ~~Titansteel/hardened-bar daily cooldowns?~~ **Decided: removed** — no daily cooldowns, crafting-first.
- ~~Armorsmith extra-sockets stack with BS glove/bracer sockets?~~ **Decided: yes, they stack.**
- ~~Handles from Woodcutting required or optional?~~ **Decided: required** — via Woodworking refined
  wood; shields also use refined wood; Woodworking owns staves/bows/arrows.
- ~~Exact specialization unlock skills?~~ **Decided (launch values):** 400 / 550, right after the
  300 and 500 gates; retune after playtest.
