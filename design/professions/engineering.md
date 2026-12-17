# Profession: Engineering

- **Type:** Crafting
- **Skill line ID:** 202
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** n/a (consumes bars/parts + wood stocks)
- **Feeds into:** guns/crossbows, **head-slot goggles**, bombs/grenades, gadgets, pets, mounts, tinker enhancements
- **Fed by:** Mining (bars + parts); Woodworking (gun **stocks/handles** — refined wood)
- **Status:** 🧭 Planned — gadget/tinker crafter (Mining + Woodworking fed, mirrors Blacksmithing)

## Fantasy / role
The tinkerer. Engineering is the toy-box profession — it builds **ranged weapons** (guns, crossbows),
**head-slot goggles** (real gear), explosives, gadgets, pets, mounts, and self-only **tinkers** bolted
onto cloaks, gloves, and boots. On a crafting-first server it's the source of ranged gear and a pile of
utility no one else can make. Fed by Mining for metal and Woodworking for weapon stocks.

## Unique perk / incentive
- **Engineering-exclusive gadgets, mounts, and pets** — bind-on-pickup toys only an engineer can use.
- **Self-only tinker enhancements** on **cloak / glove / boot** slots (rocket boots, gun-glove, parachute
  cloak, etc.) — engineer-only power that non-engineers can never equip.
- **Teleports / portable utility** (repair bots, portable mailbox/bank style gadgets, teleporters).
- These self-only perks are the reason to master the profession, in place of a stat gear list.

## Branching / specializations 🟡🔴
Classic Engineering split, kept. Specialization = learning a **gating spell**; recipes check it.
(Unlock rescaled to the 1000 cap — draft, tune after testing.)

| Branch | Unlocked at | Focus | Exclusive? |
|---|---|---|---|
| Gnomish Engineering | skill 600 | Utility/teleports, quirky gadgets & pets (Gnomish-only mounts) | pick one |
| Goblin Engineering | skill 600 | Explosives/damage, bombs & rockets (Goblin-only mounts) | " |

- Exclusivity is the identity mechanic. Enforcing "one branch only" is 🟡 (server check / unlearn cost),
  and the branch names in the UI are 🔴. Decision: **exclusive**, with a **paid respec** to switch —
  same model as Blacksmithing's specializations.

## Progression tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** (matches the expansion-gated cap). Inputs are
**parts** built from Mining bars (tubes, gears, bolts) plus Woodworking stocks. Tables are contiguous;
caps land on 350 / 700 / 1000.

| Skill band | Theme | Key inputs | Key outputs |
|---|---|---|---|
| 1–90 | Copper parts | Copper Bars → tubes/bolts | rough boomstick, first bombs |
| 90–175 | Bronze/Iron parts | Bronze/Iron Bars, gears | leveling guns, gnomish devices |
| 175–260 | Mithril parts | Mithril Bars, wood stocks | mithril guns, goggles, pets |
| 260–350 | Thorium parts | Thorium Bars, delicate wiring | thorium rifles, rare gadgets/mounts |
| 350–475 | Fel Iron (TBC) | Fel Iron Bars, fel gadgets | TBC guns/goggles, grenades |
| 475–600 | Adamantite (TBC) | Adamantite Bars, TBC parts | strong gadgets, tinkers, pets |
| 600–700 | Khorium (TBC) | Khorium Bars, rare parts | rare TBC guns, mounts |
| 700–820 | Cobalt (WotLK) | Cobalt Bars, WotLK parts | WotLK leveling guns/goggles |
| 820–920 | Saronite (WotLK) | Saronite Bars, devices | strong gadgets, self-only tinkers |
| 920–1000 | Titanium (WotLK) | Saronite Bars + parts (Titanium in top items only) | endgame guns/goggles, mounts, teleports |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| Rough Blasting Powder | 1 | Rough Stone | bomb reagent | classic tutorial recipe |
| Handful of Copper Bolts | 30 | Copper Bars | intermediate part | feeds gadgets |
| Mithril Sighted Goggles | 200 | Mithril Bars + wood stock | head-slot gear | goggles = real gear hook |
| Titanium Boomstick | 900 | Titanium Bars + refined stock | endgame gun | Woodworking stock required |
| Rocket Boots (self-only) | 850 | saronite + parts | boot tinker | engineer-only perk |

## Cross-profession: metal & wood
- **Mining** is the metal lifeline: ore → bars → **parts** (tubes, gears, bolts) that most recipes need.
- **Woodworking** supplies **gun stocks / handles** (refined wood) for guns and crossbows — the same
  refined-wood pattern Blacksmithing uses for weapon hafts (see [blacksmithing.md](blacksmithing.md)).
  Woodworking still owns bows/crossbows-as-wood-weapons, staves, arrows, etc.; Engineering's ranged
  weapons are the **metal/mechanical** guns.

## Enhancement kits
Per [item-enhancements.md](../features/item-enhancements.md), Engineering enhancement kits apply **only**
to the gear Engineering crafts: **Guns, Engineering Goggles, Grenades/Bombs, and Target Dummies** —
**not** other slots or other professions' gear. Kits are crafted, deterministic (no RNG), and advance
the visible enhancement tag; catalog & costs live in the upgrade-kits doc.

## UI category tabs 🔴
Proposed tabs in the custom UI: **Guns & Crossbows | Goggles | Bombs & Grenades | Gadgets & Devices |
Pets & Mounts | Tinkers (self-only) | Parts & Materials**. (Engineering's gadget sprawl is a textbook
case for the tabbed AddOn — the native window can't categorize this many one-off items.)

## Open questions
- ~~Gadget/device daily cooldowns (e.g. saltpeter/Titansteel-style)?~~ **Decided: removed** — no daily
  cooldowns, crafting-first; gate high-tier devices on skill + rare mats instead.
- ~~Unlock skill and respec cost?~~ **Decided:** 600 (launch value). Branch respec (all professions):
  25g below 350, 150g at 350–699, 500g at 700+; known branch recipes stay known but locked.
- ~~Engineer-only vs BoE?~~ **Decided:** mounts, teleports and tinkers are engineer-only (BoP);
  pets and toys are BoE market goods.
- ~~Tinkers vs enchants?~~ **Decided:** tinkers occupy the **permanent enchant slot** (retail
  behaviour, no new slot) — a real choice against an enchant; they still stack with kit enhancements.
- ~~Consumable kit effects?~~ **Decided:** same % ladder on damage/health, capped at Masterful+;
  stack rule in [upgrade-kits.md](../features/upgrade-kits.md).
