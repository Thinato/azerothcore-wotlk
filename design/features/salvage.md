# Feature: Salvage

- **Tier:** 🟡 Server (`modules/mod-salvage`) + 🟢 Data (`spell_dbc`, `skilllineability_dbc`) + 🔴 Client (Spell.dbc /
  SkillLineAbility.dbc rows in the generated client patch)
- **Status:** ✅ Built — compiles, SQL applied to the local DB twice; needs worldserver restart + client patch install;
  not playtested. SQL: `data/sql/updates/pending_db_world/rev_1797730027976021173.sql`.
- **Depends on:** [profession-crates.md](profession-crates.md) (tier bands and rare pools),
  [upgrade-kits.md](upgrade-kits.md) (gear classification shared with the kit lines)

## Goal
Crafting is the center of the server, so gear churn should feed back into crafting: every crafting profession
can break weapons and armor of its material down into that material, at the item's tier. Disenchant stays the
enchanting path; the player chooses which one an item goes to.

## Design

### Spells
One spell per crafting profession, learned automatically with the profession (skill 1) and removed with it.
They sit in the spellbook like Disenchant (an ability, not a trade-window recipe).

| Spell | Name | Profession | Takes | Gives |
|---|---|---|---|---|
| 105000 | Salvage Metal | Blacksmithing (164) | metal melee weapons (axes, maces, swords, polearms, fist weapons, daggers, 1H and 2H), mail, plate, shields | metal bars |
| 105001 | Salvage Leather | Leatherworking (165) | leather and mail armor | leather |
| 105002 | Salvage Cloth | Tailoring (197) | cloth armor, incl. every cloak | cloth |
| 105003 | Salvage Parts | Engineering (202) | guns, crossbows, any item with RequiredSkill Engineering | bars and engineering parts |

Mail takes either Salvage Metal or Salvage Leather. Engineering-only gear (goggles etc.) takes Salvage Parts
and nothing else (same rule as Tinker kits). Bows, staves, wands, thrown weapons, held-in-off-hand items,
relics, necks, rings and trinkets have no salvage yet (Woodworking, Jewelcrafting and Inscription lines).

Flow: cast the spell (2 s, crafting visual), click an item in the bags. Every check, bag space included, runs
when the cast starts (and again when it ends and on hit, always before anything is rolled). A refusal prints a
chat line and a red error, and the item stays.

### Eligible items
- Weapon or armor, quality **Common (white) to Epic**. Grey stays vendor money; legendary, artifact and
  heirloom are refused. Soulbound is fine.
- In the caster's bags: not equipped, not in the bank, not in the trade window, owned by the caster, a single
  item (stacks are refused).
- Not a quest item (bonding 4 or 5, or starts a quest), not conjured, no duration, not refundable.
- Same global exclusions as the upgrade kits: no shirt, tabard, fishing pole, misc weapon (Mining Pick etc.),
  scaling-stat item, or item with nothing on it.
- **Not sold by any vendor:** every item in `npc_vendor` or `game_event_npc_vendor` with `ExtendedCost` 0 is
  refused (2529 items). Items sold for honor, arena points, emblems or other tokens (`ExtendedCost` > 0, 5120
  items) are refused too while `Salvage.ExcludeTokenVendorItems` = 1 (default).
- **Not a reward of a repeatable, daily, weekly or monthly quest** (406 items: reward and choice-reward items)
  while `Salvage.ExcludeRepeatableQuestRewards` = 1 (default), so repeatable quests cannot be farmed for mats.
- The caster's base profession skill (no racial or item bonus) is at least the tier's minimum (below).
- Vendor, quest, recipe and crate-loot data are cached when the worldserver starts; `.reload` does not refresh
  them, restart after changing them.

### Tier and skill
The tier is the item's level band, the same bands as crates and the quest rework (upper-inclusive), from its
`RequiredLevel`. Items without a level requirement use their `ItemLevel`, which follows character level only up
to the Classic ceiling and then jumps per expansion:

| ItemLevel (RequiredLevel 0) | Tier | Checked items |
|---|---|---|
| 1–65 | by the level bands below, at most T5 | Argent Avenger `13246` (blue sword, ilvl 62) → T5; Warblade of Caer Darrow `13982` (ilvl 63) → T5 |
| 66–115 | T6 | Wrangler's Boots `29804` (green leather, ilvl 111) → T6; Sunfury Blade `30394` (ilvl 114) → T6 |
| 116+ | T7 | Northrend gear without a level requirement |

| Tier | Item level band | Min skill | Expansion |
|---|---|---|---|
| T1 | 1–15 | 1 | Classic |
| T2 | 16–30 | 75 | Classic |
| T3 | 31–40 | 150 | Classic |
| T4 | 41–50 | 200 | Classic |
| T5 | 51–60 | 250 | Classic |
| T6 | 61–70 | 300 | TBC |
| T7 | 71–80 | 350 | WotLK |

Min skill = the stock recipe skill at the band's first level, from `mod-profession-xp`'s SkillToLevel curve
(1:1, 300:60, 375:70) rounded down to the stock thresholds (75 Journeyman, 150 Expert, 300 Outland, 350
Northrend). With the milestone gates, T3+ salvage needs gate 100 passed. Config `Salvage.TierMinSkill`
(retune it if the skill cap moves to 1000 with stretched bands, see [balance.md](../balance.md)).

### Yield
- **Base count by quality:** white 1, green 1–2, blue 2–3, epic 3–4; **+1** for two-handed weapons, chest
  pieces (incl. robes) and legs.
- Each unit is the profession's material of the tier (table below). Where a tier lists two items, each unit
  picks one of them at random (50/50).
- **Rare roll:** green 3%, blue 6%, epic 10%, white 0%: one extra item from the tier's crate rare pool (the
  `GroupId` 1 rows of the crate in `item_loot_template`, weighted by their chances). Blacksmithing and
  Engineering roll the Miner's crate pool (Silver/Gold/Truesilver Ore, gems, Khorium/Titanium, motes),
  Leatherworking the Skinner's (hides, scales), Tailoring the Tailor's (next cloth, spider silk, Felcloth,
  crystallized elements).

| Tier | Salvage Metal | Salvage Leather | Salvage Cloth | Salvage Parts | Rare pool size (Miner / Skinner / Tailor) |
|---|---|---|---|---|---|
| T1 | Copper Bar `2840` | Light Leather `2318` | Linen Cloth `2589` | Copper Bar `2840` / Handful of Copper Bolts `4359` | 2 / 1 / 1 |
| T2 | Bronze Bar `2841` | Medium Leather `2319` | Wool Cloth `2592` | Bronze Bar `2841` / Whirring Bronze Gizmo `4375` | 3 / 1 / 1 |
| T3 | Iron Bar `3575` | Heavy Leather `4234` | Silk Cloth `4306` | Iron Bar `3575` / Iron Strut `4387` | 3 / 1 / 2 |
| T4 | Mithril Bar `3860` | Thick Leather `4304` | Mageweave Cloth `4338` | Mithril Bar `3860` / Unstable Trigger `10560` | 3 / 2 / 2 |
| T5 | Thorium Bar `12359` | Rugged Leather `8170` | Runecloth `14047` | Thorium Bar `12359` / Thorium Widget `15994` | 3 / 2 / 2 |
| T6 | Fel Iron Bar `23445` / Adamantite Bar `23446` | Knothide Leather `21887` | Netherweave Cloth `21877` | Fel Iron Bar `23445` / Handful of Fel Iron Bolts `23783` | 14 / 5 / 1 |
| T7 | Cobalt Bar `36916` / Saronite Bar `36913` | Borean Leather `33568` | Frostweave Cloth `33470` | Cobalt Bar `36916` / Handful of Cobalt Bolts `39681` | 20 / 4 / 3 |

Range per item (before the crafted cap):

| Quality | Normal | 2H / chest / legs | Rare roll |
|---|---|---|---|
| White | 1 | 2 | 0% |
| Green | 1–2 | 2–3 | 3% |
| Blue | 2–3 | 3–4 | 6% |
| Epic | 3–4 | 4–5 | 10% |

Examples (checked against the DB):

| Item | Tier / spell | Result |
|---|---|---|
| Shiver Blade `5182` (green 2H sword, req 15) | T1, Salvage Metal | 2–3 Copper Bar, 3% Miner T1 rare (Malachite / Tigerseye) |
| Scimitar of Atun `1469` (green 1H sword, req 14) | T1, Salvage Metal | 1–2 Copper Bar, 3% rare |
| Robe of Evocation `14150` (blue BoP robe, req 13) | T1, Salvage Cloth | **refused**: recipe 104003 (boss-themed craft) makes it; Bolt of Woolen Cloth ×6 and Fine Thread ×3 are vendor-sold and do not count, so the main reagent is Ragefire Ember ×3 → 25% rounds to 0. With `Salvage.Crafted.MatchRecipeProducts = 0` a boss drop (unsigned) gives 3–4 Linen + 6% rare; a crafted copy stays refused |
| Runed Copper Gauntlets `3472` (green mail, crafted) | T1, Metal or Leather | recipe 3323 = 8 Copper Bar + 2 Rough Grinding Stone → cap 2; 1–2 Copper Bar (or Light Leather), no rare |
| Wrangler's Boots `29804` (green leather, no level req, ilvl 111) | T6, Salvage Leather, skill 300 | 1–2 Knothide Leather, 3% Skinner T6 rare |
| Argent Avenger `13246` (blue sword, no level req, ilvl 62) | T5, Salvage Metal, skill 250 | 2–3 Thorium Bar, 6% Miner T5 rare |
| Bastard Sword `1194` (white, vendor) | — | refused: "Items sold by vendors cannot be salvaged." |
| Mining Pick `2901` (white, vendor) | — | refused as a misc weapon ("Only weapons and armor can be salvaged."); it is vendor-sold too |

### Bag space and saving
Bag space is checked for the **worst case before anything is rolled**, in OnCheckCast: every material listed for
the tier at the maximum count (bonus included, crafted cap applied), plus one slot when a rare can drop. Partial
stacks are filled first (`CanStoreNewItem`), and the salvaged item's own slot counts as free (it is always in
the backpack or a normal bag). If that does not fit, the cast is refused up front with the client's red
"Inventory is full." and no GCD or roll is spent. Checking after the roll would let a player with full bags
recast until a roll happened to fit (keep a partial Saronite stack, no slot for Cobalt; the same for rares).

Once rolled, a salvage is never refused: the item is destroyed (`mod-item-enhancements` drops its enhancement
row through `CanItemRemove`), what fits is stored, and anything that still does not fit (only a bag-type corner
case, for example free slots that are all in a profession bag) goes by Postmaster mail. Inventory, gold and that
mail are saved in **one transaction** (`SaveInventoryAndGoldToDB` + `MailDraft::SendMailTo(trans, ...)`), so a
crash keeps either the item or the materials, never both. Chat: "You salvage [item]: 2x [Copper Bar],
1x [Malachite]."

## Data / tables touched 🟢
- `spell_dbc` 105000–105003: cloned from Disenchant 13262 (ability attributes, GCD, interrupt flags,
  `Targets` = `TARGET_FLAG_ITEM`), effect 0 = `SPELL_EFFECT_DUMMY` with no implicit target,
  `CastingTimeIndex` 5 (2 s), crafting visual (395 Blacksmithing / Engineering, 4439 Leatherworking,
  1168 Tailoring), icons `INV_Ingot_03` 1276, `INV_Misc_LeatherScrap_08` 323, `INV_Fabric_Silk_02` 324,
  `INV_Misc_Gear_01` 353.
- `skilllineability_dbc` 105000–105003 (same ID as the spell): `AcquireMethod` 1, `MinSkillLineRank` 1,
  trivial ranks 0/0.
- `spell_script_names`: the four spells → `spell_salvage`.
- Read at startup (cached until restart): `npc_vendor`, `game_event_npc_vendor` (money and token vendor sets),
  quest templates (repeatable / daily / weekly / monthly rewards), `item_loot_template` GroupId 1 of crates
  100001–100027 (rare pools), all profession spells that create weapons/armor with `SPELL_EFFECT_CREATE_ITEM`
  or `CREATE_ITEM_2` (crafted cap).

## Server work 🟡
`modules/mod-salvage` (see its README): `spell_salvage` (OnCheckCast validation with chat messages,
OnEffectHit does the work) and a WorldScript that loads config and the startup sets.

### Spell mechanic (why a dummy)
The spell needs an item target the client lets the player pick from the bags, without core effect logic in the
way. Options checked against `Spell.cpp` / `SpellEffects.cpp` / `SpellInfo.cpp`:
- **Borrow-and-prevent enchant (effect 53, like the kits):** works, but the client shows the "replace
  enchant?" prompt on enchanted items, and the core's `CheckItems` enchant branch adds its own checks.
- **Disenchant (99) / Prospecting (127) / Milling (158):** `Spell::CheckItems` rejects the target before any
  script runs: Disenchant needs `DisenchantID`, green+ and Enchanting skill (whites could never be salvaged,
  and a blacksmith without Enchanting could not cast it), Prospecting and
  Milling need the prospectable / millable flag and 5 in a stack.
- **Chosen: custom spell, `SPELL_EFFECT_DUMMY`, `Targets` = `TARGET_FLAG_ITEM` (0x10), no implicit target.**
  `SpellInfo::_InitializeExplicitTargetMask` starts from `Targets`, so the item stays the explicit target
  (`SpellCastTargets::Update` resolves it from the bags by guid) and `CheckItems` only checks it exists. The
  dummy has `EFFECT_IMPLICIT_TARGET_NONE`, so `_handle_immediate_phase` calls the effect once in HIT mode, where
  `EffectDummy` returns at once: no core logic, no enchant prompt, no item flags required. Nothing calls
  `UpdateCraftSkill` for it, so there is no skill-up and `mod-profession-xp` (which hooks
  `OnPlayerUpdateCraftingSkill` / `OnPlayerUpdateSkill`) never fires. Blizzard has no dummy spell with an
  item target, but the client derives item targeting from the same `Targets` mask as Disenchant (which has
  no implicit target either), so the client side is expected to work; to be confirmed in the first playtest.
- After destroying the item the script re-resolves the spell's targets from their guids, so the spell never
  keeps a pointer to the freed item.

## Client work 🔴
`apps/client-patch/build_client_patch.py` ships the four spells and their SkillLineAbility rows (IDs >= 100000)
automatically; its spot checks print them with their `Targets` mask. Re-run with `--install` and relaunch.

## Tuning knobs
All in `mod_salvage.conf.dist`: `Salvage.Enable`, per-profession enables, `Salvage.Count.<Quality>`,
`Salvage.LargeItemBonus`, `Salvage.RareChance.<Quality>`, `Salvage.Crafted.ReturnRatio`,
`Salvage.Crafted.MatchRecipeProducts`, `Salvage.ExcludeTokenVendorItems`, `Salvage.ExcludeRepeatableQuestRewards`,
`Salvage.TierMinSkill`. List options allow spaces; a malformed list logs an error and falls back to its default;
counts are clamped to min >= 1 and max >= min. Materials per tier are a table in the module.

## Anti-abuse / balance
- **Gold → mats:** anything a vendor sells for money is refused, so buying vendor whites to salvage does not
  work. Token gear (honor, arena, emblems) is refused too by default, and so are rewards of repeatable quests.
- **Reroll:** all checks, worst-case bag space included, run before the roll; a rolled salvage always completes.
- **Craft → salvage loops:** an item that is signed ("Made by") or that any profession recipe creates returns at
  most 25% of its recipe's main reagent count (the largest count among reagents no vendor sells for money,
  divided by the items created),
  rounded down, and never rolls a rare. If that is 0 the cast is refused and the item kept. Example: a
  2-bar crafted white is refused; Runed Copper Gauntlets (8 bars) return at most 2. Signed items with no known
  recipe are refused.
- **No leveling:** no skill-ups (dummy effect, trivial ranks 0/0) and no crafting XP. Salvage is never a skill-up
  source.
- **Skill gate:** low-skill alts cannot salvage high-tier gear (tier minimum skill).
- Yield stays below crafting cost: a green gives 1–2 base mats, while the cheapest leveling recipe of the band
  costs about 3 ([balance.md](../balance.md) recipe rule), and the rare chance is at or below a crate's.
- Duplication: the item is destroyed and the materials stored in the same tick and saved in one transaction.

## Acceptance criteria
- [x] Four spells exist, auto-learned with their profession, shipped in the client patch.
- [x] Eligibility, vendor exclusion, crafted cap, skill gate and bag-space check in the module.
- [x] `ninja worldserver` builds clean; SQL is idempotent; client patch validates.
- [ ] Playtest: cast each spell on a bag item (confirm the client's item cursor for the dummy spell), refusals,
  full bags, crafted item, vendor item, enhancement row dropped.

## Open questions
- Should boss drops of boss-themed recipe items (Robe of Evocation etc.) count as crafted? Default yes
  (`Salvage.Crafted.MatchRecipeProducts`), per the "product of a known craft spell" rule; with vendor reagents
  ignored, the Ragefire Chasm crafts (3 Embers as the main reagent) are refused outright.
- Woodworking (bows, staves, wands, shields as wood), Jewelcrafting (rings, necks) and Inscription (off-hands,
  relics) salvage once those lines exist.
- Engineering parts are a fixed pick per tier; retune if parts turn out too valuable next to bars.
