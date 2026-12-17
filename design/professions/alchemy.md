# Profession: Alchemy

- **Type:** Crafting
- **Skill line ID:** 171
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** n/a (consumes herbs + vials; some Mining mats for transmutes)
- **Feeds into:** the server's entire consumable supply — potions, elixirs, flasks, cauldrons, transmutes
- **Fed by:** Herbalism (herbs → reagents); Mining (metals/ore for transmutes, e.g. Arcanite/Titansteel)
- **Status:** 🧭 Planned — crafting profession, templated from Blacksmithing

## Fantasy / role
The consumable engine. On a crafting-first server Alchemy is the *primary source* of every combat
consumable — if a raid is chugging flasks or a party is topping off with potions, an alchemist made
them. Deeply tied to Herbalism (herbs) with a Mining side-channel for transmutes. Where Blacksmithing
supplies durable gear, Alchemy supplies the throughput layer that keeps everyone in the fight.

## Unique perk / incentive
- **Mixology** — alchemist-only bonus **effect and duration** on flasks/elixirs the alchemist uses
  themselves. A permanent personal upgrade only mastered alchemists get.
- **Transmute procs** — transmutes have a chance to yield **extra output** (an extra bar/gem/essence),
  scaling with skill — the profession's "free value" draw.
- **Alchemist's Stone line** — self-only trinkets (Alchemist's Stone → higher-tier stones) that boost
  the alchemist's own potion/elixir effect. A gear perk no one else can wear the benefit of.

## Branching / specializations 🟡🔴
Classic Alchemy split, kept. Specialization = learning a gating spell; recipes and proc chances check
it. Same exclusivity model as Blacksmithing. (Unlock skills rescaled to the 1000 cap — draft.)

| Branch | Unlocked at | Focus | Exclusive? |
|---|---|---|---|
| Potion Master | skill 400 | Extra-potion procs (healing/mana/combat potions) | pick one |
| Elixir Master | skill 400 | Extra-elixir/flask procs | " |
| Transmutation Master | skill 400 | Extra-transmute procs (bars/gems/essences) | " |

- Exclusivity is the identity mechanic — you can't master all three procs at once. Enforcing "one branch
  only" is 🟡 (server check / unlearn-cost). Decision: **exclusive**, with a **paid respec** to switch
  (same as Blacksmithing's branch respec).

## Progression tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** (matches the expansion-gated cap). Bands align
one-to-one with Herbalism's herb tiers — the reagent for each band is that band's herbs (+ a vial, +
Mining mats on transmutes).

| Skill band | Reagent herbs | Key outputs |
|---|---|---|
| 1–70 | Peacebloom / Silverleaf | Minor Healing & Rejuvenation potions |
| 70–140 | Briarthorn / Bruiseweed | Lesser potions, first stat elixirs |
| 140–210 | Kingsblood / Liferoot | Healing & Mana potions, Greater elixirs |
| 210–290 | Sungrass / Khadgar's Whisker | Superior potions, Greater stat elixirs |
| 290–350 | Dreamfoil / Mountain Silversage · *Black Lotus* | Major potions, **Classic flasks**, Arcanite transmute |
| 350–475 | Felweed | TBC potions & elixirs |
| 475–600 | Dreaming Glory | Super Healing/Mana, TBC elixirs |
| 600–700 | Terocone · *Nightmare Vine* | **TBC flasks**, Alchemist's Stone line, primal transmutes |
| 700–820 | Goldclover / Talandra's Rose | WotLK potions, Northrend elixirs |
| 820–920 | Lichbloom / Icethorn | **WotLK flasks**, Titansteel transmute (Mining mats) |
| 920–1000 | Icethorn / Lichbloom (*Frost Lotus* in flasks/cauldrons only) | Endgame flasks, **cauldrons**, Mighty/epic-gem transmutes |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| Minor Healing Potion | 1 | Peacebloom, Silverleaf, vial | heal potion | tutorial recipe |
| Elixir of the Mongoose | 240 | Sungrass + vial | Agi/crit elixir | staple combat elixir |
| Transmute: Arcanite | 300 | Arcanite-tier mats (Mining) | Arcanite Bar | **no cooldown** — proc-boosted |
| Flask of the Frost Wyrm | 950 | Frost Lotus + Northrend herbs | endgame flask | Mixology-boosted for self |
| Northrend Cauldron | 970 | flasks + Frost Lotus | raid-wide flask supply | endgame consumable payout |

## Cross-profession / interactions
- **Herbalism** is the lifeline — every band's reagent is that band's herbs. Pairing Herbalism +
  Alchemy is the natural self-sufficient combo.
- **Mining** feeds **transmutes** — metal/ore transmutes (Arcanite, Titansteel, epic-gem transmutes)
  consume Mining mats, giving miners a reason to sell to alchemists.
- **No item-enhancement ladder** — Alchemy makes **consumables**, so the Superior→Mythical upgrade-kit
  ladder (see [../features/](../features/)) does **not** apply. Alchemy's endgame is instead the
  **flask/cauldron supply** every raider burns through, plus transmute throughput.

## No daily cooldowns (crafting-first)
- **All transmute and flask/cloth-style daily cooldowns are removed** (server-wide crafting-first rule).
  Transmutes are gated by **mats + skill + proc RNG**, not a once-per-day timer.
- This makes Transmutation Master a *throughput* spec (proc for extra output at volume) rather than a
  "log in, click once" spec — intentional.

## UI category tabs 🔴
Proposed tabs in the custom UI: **Potions | Elixirs | Flasks | Cauldrons | Transmutes | Trinkets
(Stones) | Materials**. (Native list can't tab these — dozens of consumables per category.)

## Open questions
- ~~Daily transmute cooldowns?~~ **Decided: removed** — crafting-first, gated by mats/skill/proc.
- ~~Spec unlock and proc rates?~~ **Decided (launch values):** 400; 15% chance to make +1 extra (rarely
  up to +4), the retail master rate.
- ~~Mixology magnitude?~~ **Decided:** retail values (about +30% effect, double duration) on self-used
  flasks/elixirs.
- ~~Cauldrons?~~ **Decided:** placed object with charges (bigger mat sink).
- ~~Alchemist's Stone slot?~~ **Decided:** normal trinket slot (a new slot would be client work).
