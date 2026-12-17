# Profession: Jewelcrafting

- **Type:** Crafting
- **Skill line ID:** 755
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** n/a (consumes ore via prospecting + cut-gem/jewelry recipes)
- **Feeds into:** gems for **every socketed item** (esp. Blacksmithing extra-socket plate); rings, necklaces, trinkets
- **Fed by:** Mining (**prospecting** ore → raw gems) — supplemented by Jeweler's/Miner's Crates & world gem procs
- **Status:** 🧭 Planned — reference **gem-economy** crafter (paired with Mining, mirrors Blacksmithing)

## Fantasy / role
The gem cutter and jeweler. Jewelcrafting is the socket economy — it turns raw ore-borne gems into cut
stats that **every class** slots into gear, plus its own rings, necklaces, and trinkets. On a
crafting-first server where sockets matter (Blacksmithing hands out extra-socket plate), JC is the
supply side of that power. Deeply tied to Mining, exactly the way Blacksmithing is.

## Unique perk / incentive
- **Prospecting** is JC's signature supply action: destroy a stack of ore to roll raw gems (feeds its
  own cut-gem recipes). This is why **Fed by = Mining** — prospecting, not a JC-only node.
- **JC-only prismatic gems** (the "Dragon's Eye" line): self-only, **stronger than any tradable cut**.
  These are the identity perk. **The Dragon's Eye daily cooldown is removed** (crafting-first) — instead
  they're gated by **high skill + rare mats** (Northrend epic gems / crate rares), so power comes from
  mastery and materials, not a timer.
- Potential JC-only trinkets and a self-only jeweler's toolkit at high skill.

## Branching / specializations
Jewelcrafting had **no historical spec split**, and none is added. The **self-only prismatic / Dragon's
Eye gem line is the identity** in place of a branch — a JC wears stronger gems than they can sell,
which is the whole draw of taking the profession. (If a split is ever wanted, it would gate cut-gem
families the way Blacksmithing gates weapon types — not planned.)

## Progression tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** (matches the expansion-gated cap). Gem inputs
track the **Miner's Crate rare gems** and Mining's rare-proc tiers exactly, so prospecting output feeds
the right band. Tables are contiguous; caps land on 350 / 700 / 1000.

| Skill band | Raw gems (from prospecting) | Key outputs |
|---|---|---|
| 1–90 | Malachite, Tigerseye | cut base gems, copper settings & rings |
| 90–175 | Shadowgem, Moss Agate | simple cut gems, pendants |
| 175–260 | Jade, Citrine | stat rings/necklaces, first trinkets |
| 260–350 | Star Ruby, Blue Sapphire, Azerothian Diamond, Arcane Crystal | fine cut gems, rare trinkets |
| 350–475 | TBC uncommon gems (Fel Iron prospecting) | TBC cut gems, leveling jewelry |
| 475–600 | TBC epic gems (Adamantite prospecting) | strong cut gems, socketed jewelry |
| 600–700 | rare TBC gems (Khorium prospecting) | rare TBC cuts, trinkets |
| 700–820 | Cobalt-borne gems (WotLK uncommon) | WotLK cut gems, leveling jewelry |
| 820–920 | Saronite-borne gems (WotLK rare) | strong WotLK cuts, jewelry |
| 920–1000 | Northrend epic gems, **Dragon's Eye** (Titanium prospecting) | endgame cuts, **JC-only prismatic gems** |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| Delicate Copper Wire | 1 | Copper Bars | intermediate mat | classic tutorial recipe |
| Bright Malachite | 20 | 1 Malachite | cut base gem | first cut, feeds sockets |
| Ring of the Jade Serpent | 200 | Jade + wire | stat ring | JC jewelry hook |
| Runed Northrend Gem | 900 | Northrend epic gem | top tradable cut | slots into BS extra-socket plate |
| Prismatic Dragon's Eye | 950 | Dragon's Eye + rare mats | **JC-only** stronger cut | **no cooldown**, mat-gated |

## Cross-profession: sockets & metal
- **Blacksmithing** is JC's biggest customer: BS crafts **extra-socket plate** (its exclusive perk — see
  [blacksmithing.md](blacksmithing.md)); JC cuts the gems that fill those sockets **and** every other
  class's gear sockets. The two professions are the two halves of the socket economy.
- **Mining** is the lifeline: ore → **prospecting** → raw gems (and JC also buys bars for wire/settings).
- Gem procs also arrive via **Miner's Crates** (rare gems) at world-node rarity — a supplemental supply.

## UI category tabs 🔴
Proposed tabs in the custom UI: **Cut Gems | Prismatic (self-only) | Rings | Necklaces | Trinkets |
Settings & Wire | Materials**. (Cut-gem sprawl alone — dozens of colors × cuts — is why the native
trade-skill window fails and the custom AddOn is required.)

## Open questions
- ~~Dragon's Eye / prismatic gem daily cooldown?~~ **Decided: removed** — gated by skill + rare mats,
  crafting-first (no daily cooldowns).
- Prospecting yield curve: raw gems per ore stack, and rare-gem rates vs Mining world-node rarity —
  tune so prospecting supplements, not floods, the gem market.
- Do JC-only prismatic gems sit in a **meta/prismatic socket** class of their own, or just out-stat
  tradable cuts in normal sockets? (Interacts with the socket/gem-color model.)
- JC jewelry (rings/necklaces/trinkets) enhancement kits — TBD (item-enhancements.md lists JC as "TBD").
- Exact skill thresholds for the Dragon's Eye line (900 / 950 draft) — tune after testing.
