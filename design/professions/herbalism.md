# Profession: Herbalism

- **Type:** Gathering
- **Skill line ID:** 182
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** herb node gameobjects in the world
- **Feeds into:** Alchemy (potions/elixirs/flasks/transmutes) and Inscription (milling → pigments → inks)
- **Fed by:** n/a (world nodes) — supplemented by Herbalist's Crates
- **Status:** 🧭 Planned — gathering profession, templated from Mining

## Fantasy / role
The green supply line. On a crafting-first server Herbalism feeds **two** high-demand crafters at once —
Alchemy (every potion, elixir, flask, transmute, and cauldron) and Inscription (every glyph, scroll,
and shoulder enchant via milling). That dual demand makes it the busiest gathering node type on the map.
Now **costs a primary slot** (see [02-progression-and-slots.md](../02-progression-and-slots.md)), so
taking Herbalism is weighed against a crafting slot like any other gathering skill.

## Unique perk / incentive
- **Lifeblood** — herbalist-only self-cast: a short **heal-over-time + haste** burst on a cooldown,
  scaling with skill. Free survivability/utility only gatherers get.
- **Find rare herbs** — high-skill herbalists have a chance to surface node-rare herbs (**Black Lotus**,
  **Frost Lotus**) at world-node rarity, plus a passive "find extra herb" proc at the cap (incentive to
  master even after everything else is done).

## Branching / specializations 🟡🔴
Herbalism historically has **no specializations**, and we keep it that way — a gatherer stays a clean
supply skill. Its "branching" is really the two downstream crafts it can feed (Alchemy vs Inscription),
chosen by which crafting slot the player pairs with it, not by a gating spell here.

## Gathering loop
- Herb nodes are harvest gameobjects tuned for **increased respawn** (a core pillar — see the
  node-respawn feature), exactly like Mining's veins. Tiered nodes by zone level.
- Each successful gather yields base herb(s) + a chance at a node-rare herb; skill-up on
  orange/yellow nodes.
- **Herbalist's Crate** (quest reward) ≈ ~3 nodes of the matching tier — supplements, doesn't replace,
  the world firehose. Its per-tier contents are the canonical herb list (see
  [profession-crates.md](../features/profession-crates.md)).

### Herb tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** — bands align with the Herbalist's Crate
contents and drive both Alchemy's reagents and Inscription's milling inputs.

| Skill band | Node | Yields (base · *rare*) |
|---|---|---|
| 1–70 | Peacebloom / Silverleaf | Peacebloom, Silverleaf, Earthroot |
| 70–140 | Mageroyal / Briarthorn | Mageroyal, Briarthorn, Bruiseweed, Stranglekelp |
| 140–210 | Kingsblood / Liferoot | Kingsblood, Liferoot, Wild Steelbloom |
| 210–290 | Fadeleaf / Sungrass | Fadeleaf, Khadgar's Whisker, Sungrass |
| 290–350 | Dreamfoil / Silversage | Golden Sansam, Dreamfoil, Mountain Silversage · *Black Lotus* |
| 350–475 | Felweed (TBC) | Felweed |
| 475–600 | Dreaming Glory (TBC) | Dreaming Glory |
| 600–700 | Terocone (TBC) | Terocone · *Nightmare Vine* |
| 700–820 | Goldclover (WotLK) | Goldclover, Talandra's Rose |
| 820–920 | Lichbloom (WotLK) | Lichbloom |
| 920–1000 | Icethorn (WotLK) | Icethorn · *Frost Lotus* |

## Respawn / tuning 🟢
- **Implemented:** node respawn (`spawntimesecs`) halved, floor 60s (e.g. Copper Vein 300s -> 150s; Peacebloom 120s -> 60s).
  Originals in `custom_gameobject_respawn_backup`. See [DECISIONS.md](../DECISIONS.md).
- Herb demand is doubled (Alchemy **and** Inscription), so watch density even more than Mining — herb
  nodes should be a touch denser than ore to keep both crafts fed.

## Cross-profession / interactions
- **Alchemy** (crafting): herbs + vials → potions/elixirs/flasks/transmutes/cauldrons. Herbalism is its
  lifeline. (See [alchemy.md](alchemy.md).)
- **Inscription** (crafting): herbs are **milled** into pigments → inks → glyphs/scrolls/shoulder
  enchants. The same herb tiers are the milling inputs. (See [inscription.md](inscription.md).)
- **Black Lotus / Frost Lotus** are the shared chase mats: top-tier flasks (Alchemy) and select
  high-end inks/decks (Inscription) want them, so the rare-herb proc is doubly valuable.

## UI category tabs 🔴
Gathering has no craft list, but the custom AddOn can surface the herbalist's own actions as tabs:
**Gather Log | Lifeblood** (a simple panel showing known herbs by tier and the Lifeblood cooldown).
Milling lives under Inscription's tabs, not here.

## Open questions
- ~~Lifeblood tuning?~~ **Decided (launch values):** HoT of 5% max HP over 5 s at skill 1, scaling to
  15% at 1000, plus 3% haste for 10 s; 2-min cooldown. Below a healing potion, so it never replaces
  healers or Alchemy.
- ~~"Find extra herb" passive?~~ **Decided:** same as Mining — +1 herb 10% from 500, 20% at Mastery,
  Lotus chance ×1.25 at Mastery.
- ~~Lotus procs only or dedicated nodes?~~ **Decided:** procs only — Black Lotus 2% on every 290–350
  herb node, Frost Lotus 3% on every 820–1000 herb node — with the Artisan's Seal exchange as the
  floor (see [../balance.md](../balance.md)).
- ~~Talandra's Rose / Goldclover split?~~ **Decided:** separate zone nodes (as in retail), both inside
  the 700–820 band.
