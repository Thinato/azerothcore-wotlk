# Profession: Cooking

- **Type:** Crafting (secondary)
- **Skill line ID:** 185
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** n/a (consumes meat/fish/eggs/spices)
- **Feeds into:** well-fed stat buffs; raid-wide feasts; self-cooked specialties
- **Fed by:** Fishing (fish); meat/egg drops from mobs; **Cook's Crate**
- **Status:** 🧭 Planned — secondary crafting profession (does **not** cost a primary slot, see below)

## Fantasy / role
The camp cook and feast-master. On a small server where dungeons are soloable, food is the universal
buff everyone can bring — no raid comp required. Cooking turns Fishing hauls and mob-drop meat into
**well-fed** stat buffs, and at the top end into **feasts** that buff a whole group off one craft.

## Unique perk / incentive
- **Feasts** — place a table (Great Feast style); the whole group eats from it, one craft feeds five.
- **Best well-fed stat buffs** in the game come from Cooking — the strongest +stat food is cooked,
  not bought, so every character wants a cook or a cook friend.
- **Self-cooked specialties** — signature dishes only the cook can make/use, a personal power draw.

## Progression tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** (matches the expansion-gated cap and the
Cook's Crate contents). Food tiers are contiguous; caps land exactly on 350/700/1000.

| Skill band | Theme | Key inputs | Key outputs |
|---|---|---|---|
| 1–70 | Basic meats & eggs | Stringy Wolf Meat, Small Egg, Chunk of Boar Meat | first snacks / minor well-fed |
| 70–140 | Ranch & river | Coyote Meat, Mutton, Crawler Meat | Classic leveling food |
| 140–210 | Big game | Boar Ribs, Bear Meat, Clam Meat | stronger well-fed |
| 210–290 | Predator cuts | Red Wolf Meat, Turtle Meat, Meaty Slab | stamina/spirit foods |
| 290–350 | Fine dining | Tender Crab Meat, Tiger Meat, Giant Egg · *spices* | top Classic stat food |
| 350–475 | Clefthoof (TBC) | Clefthoof Meat, Buzzard Meat | TBC well-fed, first feasts |
| 475–600 | Outland game (TBC) | Warped Flesh, TBC fish | TBC stat foods |
| 600–700 | Outland spices (TBC) | TBC spices + rare fish | top TBC well-fed |
| 700–820 | Mammoth (WotLK) | Chunk o' Mammoth | WotLK leveling food |
| 820–920 | Shoveltusk (WotLK) | Shoveltusk Flank, Northern Spices | strong +stat food |
| 920–1000 | Worm & spice (WotLK) | Worm Meat, Northern Spices | **Great Feasts**, best well-fed |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| Spiced Wolf Meat | 1 | 1 Stringy Wolf Meat | minor well-fed | classic tutorial recipe |
| Crab Cake | 290 | Tender Crab Meat + spice | top Classic +stat food | |
| Clefthoof Feast | 375 | Clefthoof Meat ×big | group table, whole party eats | **feast perk hook** |
| Great Mammoth Feast | 950 | Chunk o' Mammoth, Northern Spices | raid-wide table, best well-fed | **no cooldown** |

## Cross-profession / interactions
- **Fishing** is Cooking's biggest supplier — most high-tier dishes want fish, so a fisher-cook is the
  classic self-sufficient pair.
- **Meat/egg drops** from world mobs feed the meat half; **Cook's Crate** (quest reward) hands out a
  tier-appropriate bundle (~3 nodes' worth) for players who don't want to farm every ingredient.
- **Northern Spices** (WotLK) are the top-tier flavor reagent — gate the best dishes behind them.

## UI category tabs 🔴
Proposed tabs in the custom UI: **Well-Fed Food | Feasts | Stat Foods | Fish Dishes | Specialties |
Ingredients**. (Cooking's recipe list is large and buff-oriented — exactly what the native window
can't sort.)

## Open questions
- **Secondary-slot question (shared across Cooking / Fishing / First Aid):** do these historically
  *secondary* professions cost a **primary slot** on this server, or stay **free/secondary** as in
  retail? **Presumption: Cooking stays FREE (secondary) and does not cost a slot** — it's a universal
  buff everyone should be able to bring, not a firehose. Flagged for the user to confirm.
  *Balance recommendation:* keep free — it is already free in the slot module (category 9), and the
  balance model in [../balance.md](../balance.md) assumes it.
- ~~Feast scaling?~~ **Decided:** flat tier value.
- ~~Specialties self-only?~~ **Decided:** self-only (the perk).
- ~~Well-fed magnitudes?~~ **Decided (baseline):** retail values per tier; retune with content-scaling.
