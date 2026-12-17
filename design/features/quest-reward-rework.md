# Feature: Quest Reward Rework

- **Tier:** 🟢 Data
- **Status:** 🛠️ Implemented (data pass), pending in-game check. Migration:
  `data/sql/updates/pending_db_world/rev_1797529611557936551.sql`
- **Depends on:** Profession crates (this feature hands them out). Crate items `100000 + family*10 + tier`
  are referenced by ID. The world DB has no FK, so the migration runs before the crates exist. Until
  they exist, the worldserver logs a missing `RewardChoiceItemId` for each transformed quest and leaves
  that slot empty.

## Goal
Quests stop rewarding gear, potions and other consumables. They reward **money and materials**
instead, and the player **chooses which material type** they want (cloth, ore, leather, herbs, fish,
cooking ingredients). Higher-level quests reward higher-tier materials. Gear comes from professions,
not from quest turn-ins.

## Design (as implemented)
- Every **transformed** quest gets:
  - **No fixed item rewards.** `RewardItem1..4` are set to 0.
  - **6 choice slots**, one for each playable crate family, at the quest's tier. The player picks the
    crate for the profession they are leveling.
  - **Money:** the original `RewardMoney` plus a modest top-up for the vendor value the player loses
    (see Money curve).
- Quest XP, reputation, spells, titles and flow are unchanged. Only the reward-item and money columns
  change.
- **Exempt quests keep their original rewards** (see Exempt rules).

### Which crate families are offered (6 slots, 7 families)
- **Now:** Woodworking isn't playable, so **Woodcutter's Crate (family 4) is withheld**. That leaves
  exactly **six** families for six slots: **slots 1-6 = Miner, Skinner, Tailor, Herbalist, Fisher,
  Cook** (families 0, 1, 2, 3, 5, 6). Every quest offers the full playable set. Each choice is real
  because the player takes the crate for the profession they are leveling, and no profession is
  ever locked out of a quest.
- **Recipe quests:** a quest listed in `custom_quest_recipe_choice` puts its recipe in **slot 6** and
  drops **one** family from slots 1-5. The dropped family is `playable_families[QuestID mod 6]`, so it
  rotates by quest ID and no family is always the one that loses out.
- **When Woodworking launches (future rule):** add family 4 to the list, giving 7 families for 6 slots.
  Drop one family per quest by `QuestID mod 7`, or two families on recipe quests. The rotation keeps
  every family equally available over a zone's quests. Only the family list and the `ELT(...)` slot
  formula in step 9 of the migration change. Re-running the migration then recomputes every quest
  from its snapshot.

### Level → crate tier (by `QuestLevel`, not player level)
| QuestLevel | Tier | Crate IDs (Miner..Cook) | Quests transformed |
|---|---|---|---|
| 1–15  | T1 | 1000x1 | 161 |
| 16–30 | T2 | 1000x2 | 141 |
| 31–40 | T3 | 1000x3 | 88 |
| 41–50 | T4 | 1000x4 | 90 |
| 51–60 | T5 | 1000x5 | 87 |
| 61–70 | T6 | 1000x6 | 280 |
| 71–80 | T7 | 1000x7 | 399 |

Band edges are upper-inclusive: a level 15 quest is T1 and a level 30 quest is T2.

### Money curve
`new RewardMoney = original RewardMoney + min(50% of removed vendor value, tier cap)`. The removed
vendor value is the sum of the fixed reward items' `SellPrice × amount`, plus the **average** `SellPrice`
of the choice items, because the player only ever got one of them.

| Tier | Cap | Avg top-up (measured) | Avg original money |
|---|---|---|---|
| T1 | 1s | 43c | 1s 35c |
| T2 | 5s | 3s 85c | 6s 74c |
| T3 | 15s | 13s 26c | 17s 50c |
| T4 | 30s | 24s 96c | 23s 78c |
| T5 | 60s | 52s 34c | 87s 74c |
| T6 | 1g 50s | 1g 21s | 4g 07s |
| T7 | 3g | 2g 12s | 8g 15s |

Why it stays modest: the player also gets a crate, about 3 nodes of materials. Paying 50% of the
vendor value, capped at roughly the tier's typical quest money, keeps gold income near stock levels.
Money never goes down: 0 quests lost money.

### Exempt rules (keep original rewards)
The migration applies these rules in order and records the first one that matches. A quest that is
not exempt and has no item rewards is left as it is (`no_item_rewards`). It does **not** get crates.
This keeps crate volume tied to Blizzard's original gear-reward pacing (anti-abuse: crates supplement
gathering).

| Rule | Test | Quests |
|---|---|---|
| `manual` | in `custom_quest_reward_exempt` (curation and per-quest revert pin) | 0 |
| `no_item_rewards` | no reward items at all: untouched, not counted as exempt | 5686 |
| `level` | `QuestLevel <= 0` (scales to player, mostly holidays) or `> 80` | 708 |
| `class` | `quest_template_addon.AllowableClasses <> 0` | 415 |
| `special_sort` | `QuestSortID < 0` (class, profession, holiday, misc sorts) or `RequiredSkillID <> 0` | 304 |
| `repeatable` | daily / weekly (`Flags & 0x9000`), repeatable / monthly (`SpecialFlags & 0x11`) | 408 |
| `special_type` | `QuestType <> 2` (autocomplete), tracking / unavailable flags, Dungeon Finder quests, PvP / raid / world-event / legendary / raid10 / raid25 `QuestInfoID`, negative `RewardMoney` | 251 |
| `attunement` | quests in `dungeon_access_requirements`, quests rewarding a key (class 13) or a dungeon-access item, **plus every quest leading into them** (recursive over `PrevQuestID`, `NextQuestID`, `RewardNextQuest`) | 21 |
| `recipe_reward` | any reward item is a recipe (class 9) | 24 |
| `protected_item` | any reward item is not plain gear/consumable (see below) | 221 |
| `delivery` | no objectives: no `RequiredNpcOrGo`, no `RequiredItemId` other than the quest's own `StartItem`, no player kills, no reputation objective, no exploration/event flag | 180 |
| **transformed** | everything else that rewarded only gear/consumables | **1246** |

Total quests in the DB: 9464, so 2532 are exempt.

**Removable reward item** (all of these must hold, otherwise the whole quest is exempt):
- class 0 consumable (except subclass 8 "other"), class 2 weapon, class 4 armor (except shirts and
  tabards), class 6 projectile or class 11 quiver;
- quality below epic (`Quality < 4`);
- doesn't start a quest (`startquest = 0`) and doesn't teach a spell (no `spelltrigger = 6`);
- not referenced as progression: not any quest's `RequiredItemId`, `ItemDrop` or `StartItem`, not in
  `dungeon_access_requirements`, and not a condition item (`conditions` types 2 and 3).

Decisions on the edge cases: **bags (class 1)**, gems, trade goods, quest items, keys and **misc class
15** items (reward satchels, tokens, pets, mounts) are all *protected*, so quests that reward them stay
as they are. Repeatable and daily quests are exempt so crates can't be farmed. When unsure, the rule
exempts.

### Recipe choice
`custom_quest_recipe_choice (QuestID, RecipeItemID, Comment)` is the curation hook. A recipe only shows
up if the item exists in `item_template` with class 9 and the quest is transformed. The initial seed
has one real vendor-sold recipe per tier:

| Quest | Tier | Recipe |
|---|---|---|
| 21 Skirmish at Echo Ridge | T1 | 2889 Recipe: Beer Basted Boar Ribs (Cooking 10) |
| 226 Wolves at Our Heels | T2 | 2701 Recipe: Seasoned Wolf Kabob (Cooking 100) |
| 55 Morbent Fel | T3 | 7089 Pattern: Azure Silk Cloak (Tailoring 175) |
| 1168 Army of the Black Dragon | T4 | 7995 Plans: Mithril Scale Bracers (Blacksmithing 215) |
| 4132 Operation: Death to Angerforge | T5 | 15741 Pattern: Stormshroud Pants (Leatherworking 275) |
| 9382 The Fate of the Clefthoof | T6 | 27691 Recipe: Roasted Clefthoof (Cooking 325) |
| 11182 Root Causes | T7 | 43030 Recipe: Hearty Rhino (Cooking 400) |

To add more, write a later `pending_db_world` migration that inserts rows into the table (DELETE then
INSERT) and repeats steps 1-9 of this migration, or simply re-runs the file. The transform is
declarative and recomputes from the snapshots.

## Data / tables touched 🟢
- `quest_template`: `RewardItem1..4`, `RewardAmount1..4`, `RewardChoiceItemID1..6`,
  `RewardChoiceItemQuantity1..6` and `RewardMoney`, for transformed quests only.
- `custom_quest_reward_backup`: a snapshot of those 21 columns per transformed quest. It is written
  once with `INSERT IGNORE` and never overwritten.
- `custom_quest_recipe_choice`: recipe curation (see above).
- `custom_quest_reward_exempt`: manual exempt list, also used as the per-quest revert pin.

### How the migration works (re-runnable)
1. Original rewards per quest = the snapshot if one exists, otherwise the current `quest_template` row.
   Classification and new values are always computed from these originals, so the result is the same
   every time.
2. Unpivot the reward items, collect the progression-referenced items, and classify each item.
3. Build the attunement chain with a recursive CTE, then classify each quest (table above).
4. **Restore** any snapshotted quest that now classifies as exempt. This is why adding a quest to
   `custom_quest_reward_exempt` keeps a revert in place when the file runs again.
5. Snapshot the quests about to be transformed, then transform them.

## Revert
**Per quest.** This restores the original rewards exactly and pins the quest, so re-running the
migration won't transform it again:
```sql
SET @QUEST := 9; -- quest ID to restore
DELETE FROM `custom_quest_reward_exempt` WHERE `QuestID` = @QUEST;
INSERT INTO `custom_quest_reward_exempt` (`QuestID`, `Reason`) VALUES (@QUEST, 'reverted: <why>');
UPDATE `quest_template` `q`
JOIN `custom_quest_reward_backup` `b` ON `b`.`QuestID` = `q`.`ID` SET
    `q`.`RewardItem1` = `b`.`RewardItem1`, `q`.`RewardAmount1` = `b`.`RewardAmount1`,
    `q`.`RewardItem2` = `b`.`RewardItem2`, `q`.`RewardAmount2` = `b`.`RewardAmount2`,
    `q`.`RewardItem3` = `b`.`RewardItem3`, `q`.`RewardAmount3` = `b`.`RewardAmount3`,
    `q`.`RewardItem4` = `b`.`RewardItem4`, `q`.`RewardAmount4` = `b`.`RewardAmount4`,
    `q`.`RewardChoiceItemID1` = `b`.`RewardChoiceItemID1`, `q`.`RewardChoiceItemQuantity1` = `b`.`RewardChoiceItemQuantity1`,
    `q`.`RewardChoiceItemID2` = `b`.`RewardChoiceItemID2`, `q`.`RewardChoiceItemQuantity2` = `b`.`RewardChoiceItemQuantity2`,
    `q`.`RewardChoiceItemID3` = `b`.`RewardChoiceItemID3`, `q`.`RewardChoiceItemQuantity3` = `b`.`RewardChoiceItemQuantity3`,
    `q`.`RewardChoiceItemID4` = `b`.`RewardChoiceItemID4`, `q`.`RewardChoiceItemQuantity4` = `b`.`RewardChoiceItemQuantity4`,
    `q`.`RewardChoiceItemID5` = `b`.`RewardChoiceItemID5`, `q`.`RewardChoiceItemQuantity5` = `b`.`RewardChoiceItemQuantity5`,
    `q`.`RewardChoiceItemID6` = `b`.`RewardChoiceItemID6`, `q`.`RewardChoiceItemQuantity6` = `b`.`RewardChoiceItemQuantity6`,
    `q`.`RewardMoney` = `b`.`RewardMoney`
WHERE `q`.`ID` = @QUEST;
```
To transform a reverted quest again, delete its row from `custom_quest_reward_exempt` and re-run the
migration.

**Everything.** Run the same `UPDATE` without the `WHERE`, so every snapshotted quest gets its
original rewards back. Then either pin all of them
(`INSERT IGNORE INTO custom_quest_reward_exempt SELECT QuestID, 'full revert' FROM custom_quest_reward_backup`)
or drop the three `custom_quest_*` tables to retire the feature. Keep the backup table until the
reverted state is confirmed.

## Verification (2026-12-17, local acore_world)
- Safety dump taken first (`quest_template` + `quest_template_addon`).
- 1246 rows changed. The changed IDs are exactly the 1246 backup rows, and every backup row matches
  the pre-migration values byte for byte. Other `quest_template` columns are unchanged (checksum).
- Running the file twice gives an identical `quest_template`.
- Every transformed quest: `RewardItem1..4 = 0`, 6 choice slots with quantity 1, no Woodcutter crate
  offered, money never lower. Each tier has exactly one recipe quest.
- Exempt samples are unchanged: class (1503, 1667), recipe (93, 296), attunement (10277, 10285,
  Karazhan chain 9824-9837, Onyxia chain 6402/6403/6501/6502, 7761), key/progression (10212).
- Revert: the per-quest snippet restored quest 9 exactly, and it stayed restored after re-running the
  migration. Un-pinning it and re-running returned it to the transformed state. The full revert
  restored all 9464 rows to the pre-migration dump exactly. The DB was left with the migration
  applied.

## Tuning knobs
- Tier caps and the 50% factor in step 9 (money).
- Family list and rotation (step 9), for example adding Woodcutter.
- Contents of `custom_quest_recipe_choice`.
- `custom_quest_reward_exempt` for one-off exclusions.

## Anti-abuse / balance
- Crates only replace rewards that already existed. Quests that gave no items still give none, so crate
  volume follows the original gear pacing and gathering stays the main source of materials.
- The tier comes from quest level, crates are BoP, and repeatable/daily quests are exempt, so
  low-level crate farming isn't worth it.

## Acceptance criteria
- [x] A representative non-exempt quest at each level band rewards money and a crate choice, with no
  gear (data verified: quests 9, 245, 505, 608, 4263, 9370, 11236). In-game check still pending.
- [ ] Opening the granted crate yields tier-appropriate materials, about 3 nodes' worth (depends on the
  crates feature).
- [x] Some quests offer a **recipe** as an alternative choice (7 seeded, one per tier).
- [x] **Exempt quests** (class, recipe, attunement, delivery, progression item) keep their original
  rewards.
- [x] The transform is **revertible per quest** (snippet verified exact).
- [ ] Quest XP and completion flow unchanged. Only reward columns are touched (verified by checksum).
  Needs an in-game smoke test.

## Open questions
- ~~Keep quest-reward recipes?~~ **Decided: yes.** Some quests offer a recipe as an alternative choice.
- ~~Exempt-list management?~~ **Decided:** the rule set above, plus the `custom_quest_reward_exempt`
  table.
- ~~How many crate choices to offer?~~ **Decided:** all six playable families, with a rotating drop on
  recipe quests.
- 708 item-rewarding quests with `QuestLevel <= 0` are exempt. Most are holidays, but some could be
  tiered from `MinLevel` later.
- 221 `protected_item` quests are mostly misc-class reward satchels (class 15). Satchels that hold gear
  could be curated in a later pass.
- 180 delivery quests that hand out gear keep it, because the brief says to exempt talk-only quests.
  Revisit if too much gear stays in the leveling flow.
- Expand the recipe seed from 7 quests by theme-matched curation.
