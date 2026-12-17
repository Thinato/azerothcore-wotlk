# Feature: Milestone Gates

- **Tier:** 🟢 Data (gate quests, commissions, exchange quests, rewards) + 🟡 Server (skill-max steps
  of 100 and the expansion clamp — module)
- **Status:** 🧭 Planned — designed, IDs allocated, not built
- **Depends on:** [../02-progression-and-slots.md](../02-progression-and-slots.md) (slot + XP modules);
  [content-scaling.md](content-scaling.md) (Relic Shards); [upgrade-kits.md](upgrade-kits.md);
  [../balance.md](../balance.md) (time and cost targets)

## Goal
Stop a "one mega-crafter" economy without blocking "everyone can master everything". Each 100 skill
points of every profession ends at a **gate**: a short task that needs **varied** effort (craft proof,
another profession's product, a rare, a dungeon mat, commission seals) instead of more of the same
grind. A player can still master all professions, but each one costs a little of everything, and the
cross-profession requirement pulls players into trading with each other.

## Design

### How the cap works
- **Gate cap:** learning a profession sets skill max to **100**. Each completed gate raises the gate
  cap by 100 (gate at 100 → 200, …, gate at 900 → 1000). The gate at **1000** is **Mastery** (no cap
  raise; title tabard + mastery perk).
- **Expansion clamp:** effective max = `min(gate cap, expansion cap)`, where the expansion cap follows
  **character level**: level < 58 → **350**, 58–67 → **700**, ≥ 68 → **1000** (58/68 = Outland /
  Northrend entry levels). This is how the 350 / 700 / 1000 caps from [00-vision.md](../00-vision.md)
  are enforced.
- **Example:** a level-45 smith completes the 300 gate → gate cap 400, shown max **350**. At level 58
  the max becomes 400 automatically. The 400 gate can only be reached at 58+, so expansion and gate
  progress never conflict.
- Because crafting/gathering grant XP, leveling a profession also pushes the character toward the next
  expansion cap — the two progressions reinforce each other.

### What each gate requires
One **gate quest per profession per gate**, given by that profession's trainer. Common template:

| Gate (at skill) | Cap → | Gold | Proof (own band) | Cross-profession items | Profession rare | Relic Shards | Artisan's Seals |
|---|---|---|---|---|---|---|---|
| 100 | 200 | 1g | 5 crafts / 20 gathered | — | — | — | — |
| 200 | 300 | 5g | 5 / 30 | 1 (Classic partner) | — | — | — |
| 300 | 400 (350 until lvl 58) | 10g | 5 / 40 | 1 (Classic partner) | 1 Classic rare | 1 Azerothian | 1 |
| 400 | 500 | 25g | 5 / 40 | 2 (TBC partner) | 1 TBC rare | 2 Outland | 2 |
| 500 | 600 | 50g | 5 / 40 | 2 (TBC partner) | 1 TBC rare | 2 Outland | 3 |
| 600 | 700 | 75g | 5 / 40 | 2 (TBC partner) | 2 TBC rare | 3 Outland | 4 |
| 700 | 800 (needs lvl 68) | 100g | 5 / 40 | 2 (WotLK partner) | 2 WotLK rare | 3 Northrend | 4 |
| 800 | 900 | 150g | 5 / 40 | 3 (WotLK partner) | 2 WotLK rare | 3 Northrend | 5 |
| 900 | 1000 | 200g | 5 / 40 | 3 (WotLK partner) | 3 WotLK rare | 4 Northrend | 5 |
| 1000 | Mastery | 300g | 1 **Masterwork** (signature item) | 3 (one per expansion partner) | 3 WotLK rare | 5 Northrend | 6 |

- **Proof** = items made in the current band (crafters: any 5 recipes from the band's top 25 skill;
  gatherers: the band's base mats). The quest consumes them — a mat sink, and it reuses work the
  player was doing anyway.
- **Totals per primary profession:** 916g, 23 Relic Shards, 30 Artisan's Seals (= 15 commissions),
  15 rares. Expected time on top of normal leveling: **~3–4 h per profession** (commissions ~3 h, the
  shards mostly drop during leveling dungeons; see [../balance.md](../balance.md)).
- **Secondary professions** (Cooking, First Aid, and Fishing while it stays secondary) use a **light
  gate**: gold + proof + cross-profession item only — no rares, shards or seals. They are free
  utility, not a firehose.
- **Gates never need raid mats.** Everything is soloable (dungeons are tuned for 1 player).

### Cross-profession partners and rares
The cross-profession item is any product of the partner profession from the matching band (the quest
lists 3–5 accepted items). You can make it yourself if you have that profession, or buy it.

| Profession | Partner (Classic / TBC / WotLK) | Rare (Classic / TBC / WotLK) |
|---|---|---|
| Mining | Blacksmithing / Engineering / Jewelcrafting | Arcane Crystal / Primal Earth / Eternal Earth |
| Herbalism | Alchemy / Inscription / Alchemy | Black Lotus / Nightmare Vine / Frost Lotus |
| Skinning | Leatherworking / Cooking / Leatherworking | Rugged Hide / Nether Dragonscales / Arctic Fur |
| Woodcutting | Woodworking / Blacksmithing / Engineering | Heartwood Sap / Nether Resin / Frozen Sap |
| Blacksmithing | Woodworking / Jewelcrafting / Enchanting | Arcanite Bar / Khorium Bar / Titanium Bar |
| Leatherworking | Tailoring / Alchemy / Inscription | Cured Rugged Hide / Nether Dragonscales / Arctic Fur |
| Tailoring | Alchemy / Enchanting / Leatherworking | Mooncloth / Netherweb Spider Silk / Eternal Shadow·Life·Fire |
| Woodworking | Blacksmithing / Enchanting / Jewelcrafting | Heartwood Sap / Nether Resin / Frozen Sap |
| Engineering | Woodworking / Alchemy / Jewelcrafting | Arcanite Bar / Primal Air / Titanium Bar |
| Jewelcrafting | Engineering / Blacksmithing / Enchanting | Azerothian Diamond / TBC blue gem / Dragon's Eye |
| Enchanting | Tailoring / Jewelcrafting / Inscription | Large Brilliant Shard / Void Crystal / Abyss Crystal |
| Alchemy | Jewelcrafting / Engineering / Inscription | Black Lotus / Primal Might / Frost Lotus |
| Inscription | Alchemy / Leatherworking / Enchanting | Ink of the Sky / Darkflame Ink / Snowfall Ink |
| Cooking *(light)* | Fishing / Fishing / Fishing | — |
| First Aid *(light)* | Tailoring / Alchemy / Tailoring | — |
| Fishing *(light while secondary)* | Cooking / Alchemy / Cooking | — |

Every rare above has at least two sources plus a deterministic floor (Artisan's Seal exchange) — see
the grind audit in [../balance.md](../balance.md).

### Commissions and Artisan's Seals
- Each trainer offers **repeatable commissions**: "craft/gather N items of your current band and
  deliver them to *another* profession's trainer" (e.g. the Woodworking trainer asks for 5 Seasoned
  Weapon Hafts for the Blacksmithing trainer). Reward: **2 Artisan's Seals** + normal craft XP for the
  crafts themselves. One commission ≈ 10–15 min and ≈ 30–60 base mats.
- No daily limit (matches the "no per-player throttles" rule) — the mat cost is the brake.
- Seals pay for gates and buy rares at a fixed rate through **exchange quests** at the Artisan
  Quartermaster (table in [../balance.md](../balance.md)). This is the deterministic bad-luck floor for
  every rare mat; counting commission time and the mats it eats, it costs about what farming the rare
  costs — it removes bad luck, not effort.
- Commissions also work on an empty server: the NPC is the customer when no player is.

### Mastery (gate 1000)
- Craft one **Masterwork** (the profession's top signature recipe) and turn it in with the table's
  costs.
- Reward: **Grandmaster's Tabard of <Profession>** (cosmetic, data-only stand-in for a title) and the
  profession's **mastery perk** spell (the "extra ore / extra herb / extra leather", Lifeblood upgrade,
  water-walking, etc. named in each profession doc).
- Recommendation for the slot owner: each Mastery could unlock one extra slot past 6 so that "master
  everything" stays reachable (see [../balance.md](../balance.md)).

## Data / tables touched 🟢
- `quest_template` (+ `quest_template_addon`, `creature_queststarter/questender`):
  - Gate quests **100000–100159**: `100000 + prof*10 + g` (g = 0 for gate 100 … 9 for gate 1000).
  - Commissions **100200–100359**: `100200 + prof*10 + band` (band 0–9 = skill 1–99 … 900–1000),
    repeatable.
  - Exchange quests **100400–100499** (seals → rares, shards → essences), repeatable.
- Gate quests require the previous gate quest (`PrevQuestID`) and the skill value
  (`RequiredSkillID/RequiredSkillPoints`), and reward the gate spell (`RewardSpell`).
- Profession index: 0 Mining, 1 Herbalism, 2 Skinning, 3 Woodcutting, 4 Fishing, 5 Blacksmithing,
  6 Leatherworking, 7 Tailoring, 8 Woodworking, 9 Engineering, 10 Jewelcrafting, 11 Enchanting,
  12 Alchemy, 13 Inscription, 14 Cooking, 15 First Aid.
- Items **100700–100799**:
  - 100700 **Artisan's Seal** — currency, BoP, stack 1000.
  - 100701–100716 **Grandmaster's Tabard of <Profession>** — `100701 + prof`, reuse existing tabard
    displays.
  - 100717–100799 reserved.
- Spells **103000–103159**: gate spell `103000 + prof*10 + g`. g 0–8 raise the gate cap; g 9 is the
  mastery perk (passive).

Example: Blacksmithing (5) gate at 300 (g = 2) = quest **100052**, spell **103052**. Alchemy (12)
Mastery = quest **100129**, spell **103129**, tabard **100713**.

## Server work 🟡
- Stock 3.3.5 raises skill max with profession rank spells in **steps of 75**
  (`SPELL_EFFECT_SKILL`, max = step × 75). Steps of 100 and the level-based clamp need a module. Fits
  in the existing profession module family (e.g. a `mod-profession-gates` next to
  `mod-profession-slots`, or inside it):
  - Store per character per skill: gates completed.
  - On login, level change, gate-spell learn and skill learn: set max = `min(100 × (gates + 1),
    expansionCap(level))`, never below the current value.
  - Gate spells 103000+ are dummy/passive spells the module reads (or the module reads completed gate
    quests directly — simpler, no spell rows needed except the mastery perks).
- Trainers must stop selling stock rank spells (Journeyman…Grand Master) for these skills; the module
  owns the max. Recipes stay on trainers as usual.

## Client work 🔴
- None required: skill value/max come from the server's update fields. The custom UI AddOn can show
  "next gate" progress (nice-to-have).
- Titles would need `CharTitles.dbc` (client patch) — the tabard avoids that for v1.

## Tuning knobs
- Gold, shard, seal and rare counts per gate (table above).
- Expansion clamp levels (58 / 68).
- Seals per commission (2) and the seal → rare exchange prices.

## Anti-abuse / balance
- Commission items must be **crafted/gathered by the player at the band** — use band-specific items
  so a level-80 can't farm seals from trivial low-band crafts (commission rewards scale with band;
  low-band commissions give 1 seal and only while the band is the player's current band).
- Seals are **BoP**: the market can sell rares, but not the floor currency.
- Gate costs are per profession, so a mega-crafter pays them 13 times; a specialist pays them 2–3
  times and has time left to trade.

## Acceptance criteria
- [ ] A new profession caps at 100 until its first gate quest is done.
- [ ] Each gate raises the gate cap by exactly 100; the shown max never exceeds the expansion cap for
      the character's level.
- [ ] Reaching level 58 / 68 lifts the clamp with no extra action.
- [ ] Gate quests consume proof + cross-profession items + rares/shards/seals as listed.
- [ ] Commissions are repeatable, reward seals, and can be done solo.
- [ ] Mastery grants the tabard and the perk spell.

## Open questions
- ~~What does each gate require?~~ **Decided:** table above.
- ~~How do gates interact with the 350/700/1000 caps?~~ **Decided:** level-based clamp
  (`<58 → 350`, `58–67 → 700`, `≥68 → 1000`).
- ~~Data or module?~~ **Decided:** quests/items/rewards are data; the 100-step max and the clamp are a
  module.
- Expansion clamp by **character level** vs by an **attunement quest** ("reach Shattrath/Dalaran").
  **Recommend level** (no extra quest chain, works with crafting XP); owner may prefer attunements.
- Should Mastery unlock an extra profession slot past 6? **Recommend yes** — owner call (slot doc).
