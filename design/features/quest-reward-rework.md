# Feature: Quest Reward Rework

- **Tier:** 🟢 Data
- **Status:** 🧭 Planned (design solid; needs bulk data pass)
- **Depends on:** Profession crates (this feature hands them out)

## Goal
Quests stop rewarding gear/potions/consumables. Instead they reward **money + materials**, and let the
player **choose which material type** they want (Cloth, Ore, Leather, Herbs, Wood, …). Higher-level
quests reward higher-tier mats. This makes professions — not quest turn-ins — the source of gear.

## Design
- Every **non-exempt** quest's item rewards are replaced with:
  - A **money** reward (kept or rebalanced), and
  - A **choice** between profession **crates** appropriate to the quest's level band — and, on **some**
    quests, a **recipe** offered as an alternative choice.
- The player picks the crate matching the profession they're leveling (opening it yields ~3 gathering
  nodes of that tier — see crates feature), or takes the recipe when one is offered.
- Quest **XP** is unchanged (leveling still works); only the item payout changes.
- **Exempt quests keep their original rewards** (see Exempt list) — we don't break the game.

### Level → material tier mapping (draft)
| Quest level band | Crate tier granted | Example mats inside |
|---|---|---|
| 1–15 | Tier 1 | Copper, Linen, Light Leather, low herbs, soft wood |
| 15–30 | Tier 2 | Tin/Silver, Wool, Medium Leather, … |
| 30–40 | Tier 3 | Iron/Gold, Silk, Heavy Leather, … |
| 40–50 | Tier 4 | Mithril, Mageweave, Thick Leather, … |
| 50–60 | Tier 5 | Thorium, Runecloth, Rugged Leather, … |
| 60–70 | Tier 6 (TBC) | Fel Iron/Adamantite, Netherweave, Knothide, … |
| 70–80 | Tier 7 (WotLK) | Cobalt/Saronite, Frostweave, Borean/Arctic, … |

### Exempt list (keep original rewards)
The bulk transform **must not break the game.** These quest categories are **exempt** and keep their
existing rewards:
- **Class quests** — class-defining items/abilities.
- **Quests that already reward a recipe** — already on-theme.
- **Attunement quests** — raid/dungeon access chains.
- **Delivery / talk-only quests** — no real action beyond walking and talking to another NPC.
- Any quest granting a **progression-required item** (keys, quest-chain items, etc.).

**Reversibility is mandatory:** some quests hand out important items, so the transform must be
**revertible per-quest** — preserve the original reward data (snapshot or paired revert SQL) so a
mistaken change can be rolled back.

## Data / tables touched 🟢
- `quest_template`: for non-exempt quests, zero out `RewardItem1..4` and set `RewardChoiceItemID1..6`
  to the tier's crates (+ a **recipe** item on quests flagged for it) so the player picks. Adjust
  `RewardMoney`.
- Crates & recipe items: `item_template` + `item_loot_template` (see crates feature doc).
- **Exempt list** drives a skip-set the transform respects (class / recipe / attunement / delivery /
  progression-item quests — see above).
- Scope: this is a **bulk pass** over thousands of quests → script the transform by quest level band,
  skipping the exempt set. Generate as `pending_db_world` migrations.
- **Reversibility:** keep a snapshot of the original reward columns (or generate paired revert SQL) so
  any quest can be restored if a change breaks something.

## Tuning knobs
- Money curve per level band.
- How many crate choices to offer (2–4 professions per quest? all? by zone theme?).
- Which quests offer a **recipe** choice, and which recipe (theme-matched to the zone/quest).

## Anti-abuse / balance
- Crates must not out-pace gathering so hard that gathering becomes pointless — crates ≈ a few nodes,
  not a stack. Gathering stays the primary firehose; crates are a supplement.
- Watch for low-level quests that are trivially spammable for high-tier mats (gate by quest level, not
  player level).

## Acceptance criteria
- [ ] A representative non-exempt quest at each level band rewards money + a crate choice, no gear.
- [ ] Opening the granted crate yields tier-appropriate mats (~3 nodes' worth).
- [ ] Some quests offer a **recipe** as an alternative choice.
- [ ] **Exempt quests** (class / recipe / attunement / delivery / progression-item) keep original rewards.
- [ ] The transform is **revertible per-quest**.
- [ ] Quest XP and completion flow unchanged.

## Open questions
- ~~Keep quest-reward recipes?~~ **Decided: yes** — some quests offer a recipe as an alternative choice.
- ~~Exempt-list management?~~ **Decided** — see Exempt list (class, recipe-granting, attunement,
  delivery/talk-only, progression-item quests), with mandatory per-quest reversibility.
- Remaining: curate *which* specific quests carry a recipe choice, and the exact recipe per quest.
