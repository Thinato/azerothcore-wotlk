# Custom ID Registry

Single source of truth for custom IDs. **Claim a range here before using it.** Blizzard 3.3.5a data
tops out at item entry 56806 and spell ~80864, so 100000+ is collision-free for both.

## Items (`item_template.entry`)
| Range | Use | Owner doc |
|---|---|---|
| 100000–100069 | Profession crates: `100000 + family*10 + tier` (tier 1–7) | features/profession-crates.md |
| 100070–100099 | Reserved (crate variants / event crates) | features/profession-crates.md |
| 100100–100199 | Woodcutting materials (logs, saps, resins) | professions/woodcutting.md |
| 100200–100399 | New rare materials for non-Mining professions | professions/*.md |
| 100400–100699 | Upgrade kits (incl. Godly/Mythical) | features/upgrade-kits.md |
| 100700–100799 | Milestone-gate tokens / quest items | features/milestone-gates.md |
| 100800–100999 | Woodworking products | professions/woodworking.md |
| 101000–101999 | Boss-themed recipe items (Plans/Patterns): `recipe item = craft spell - 3000` | features/content-scaling.md |
| 110000–119999 | Craft conversion recipe items: recipe item = craft spell = skill line ability id, pinned in `apps/craft-conversion/ids.json` | features/content-scaling.md |

Crate families: 0 Miner, 1 Skinner, 2 Tailor, 3 Herbalist, 4 Woodcutter, 5 Fisher, 6 Cook.
Example: Herbalist's Crate T3 = 100033.

Woodcutting materials in use (server-side `item_template` only, no client DBC rows yet):
| Range | Items |
|---|---|
| 100100–100110 | Logs, by skill band: Soft, Rough, Hard, Seasoned, Ironbark, Fel, Terokkar, Netherwood, Northern Pine, Crystalsong, Frostwood |
| 100111–100119 | Free (future logs) |
| 100120–100130 | Saps/resins, same order: Sticky Sap, Pine Resin, Amber Sap, Hardened Resin, Heartwood Sap, Fel Resin, Bramblesap, Nether Resin, Chilled Sap, Crystalline Resin, Frozen Sap |
| 100131–100199 | Free (kindling, refined wood, etc.) |

100200–100399 (new non-Mining rare mats): **none allocated** — crate rares all use existing Blizzard items.

Upgrade kits (features/upgrade-kits.md). Kit lines: 0 Plating (BS), 1 Honing (BS), 2 Stitching
(Tailoring), 3 Tanning (LW), 4 Joinery (WW), 5 Tinker (Engi), 6 Setting (JC), 7 Binding (Inscription).
| Range | Items |
|---|---|
| 100400–100495 | Regular kits: `100400 + line*12 + (tier-1)`, tier 1–11 (12th slot per line reserved) |
| 100496–100499 | Reserved |
| 100500–100547 | Catalysts: `100500 + line*6 + exp*2 + kind` (exp 0 Classic/1 TBC/2 WotLK; kind 0 Godly/1 Mythical) |
| 100548–100599 | Reserved |
| 100600–100605 | Boss mats: Azerothian Relic Shard, Primordial Essence, Outland Relic Shard, Fel-Touched Essence, Northrend Relic Shard, Titanic Essence |
| 100606–100699 | Instance tokens (one per dungeon or raid; craft conversion) + more boss mats |

Upgrade kits in use (mod-item-enhancements, `rev_1797531391669389029.sql`): tiers T1–T5 of every line,
i.e. `100400 + line*12 + 0..4` = 100400–100404, 100412–100416, 100424–100428, 100436–100440,
100448–100452, 100460–100464, 100472–100476, 100484–100488. T6–T11 and catalysts: not created yet.

Boss mats in use (dungeon loot rework phase 1, `rev_1797650962606462106.sql`): Relic Shards **100600**
Azerothian, **100602** Outland, **100604** Northrend. Raid essences (craft conversion,
`rev_1797736111634163044.sql`): **100601** Primordial, **100603** Fel-Touched, **100605** Titanic.

Instance tokens in use: **100606** Ragefire Ember (Ragefire Chasm, `rev_1797728009172667932.sql`);
**100607–100679** one per dungeon and raid, first assigned in map-id order by the craft conversion
(`rev_1797736111634163044.sql`, names in `apps/craft-conversion/tokens.py`), pinned map → id in
`apps/craft-conversion/ids.json`. Next free: 100680 (to 100699); the generator gives a new instance the next
free id.

Craft conversion recipe items in use: **110000–118682** (8,683 items; `ids.json` holds gear item → id, new
gear takes the next free id). Next free: 118683.

Boss-themed recipe items in use (same file): **101000–101005** Ragefire Chasm (Plans: Chanting Blade,
Plans: Cursed Felblade, Pattern: Cavedweller Bracers, Pattern: Robe of Evocation, Pattern: Crystalline Cuffs,
Pattern: Subterranean Cape). Allocate each dungeon a contiguous block, in roll-out order.

Milestone gates (features/milestone-gates.md). Profession index `prof`: 0 Mining, 1 Herbalism,
2 Skinning, 3 Woodcutting, 4 Fishing, 5 Blacksmithing, 6 Leatherworking, 7 Tailoring, 8 Woodworking,
9 Engineering, 10 Jewelcrafting, 11 Enchanting, 12 Alchemy, 13 Inscription, 14 Cooking, 15 First Aid.
| Range | Items |
|---|---|
| 100700 | Artisan's Seal (commission currency) |
| 100701–100716 | Grandmaster's Tabard of <Profession>: `100701 + prof` |
| 100717–100799 | Reserved |

## Spells (`spell_dbc.ID`)
| Range | Use |
|---|---|
| 100000–100199 | System / perk spells (module-driven). **Upstream AC already uses 100001 and 100099–100102** (server-only spells) — skip those |
| 100200–100999 | Misc custom recipes (100200 = Craft Linen Cloth) |
| 100300–100349 | Grind-relief conversion recipes (balance.md: Cure Arctic Fur, 4→1 sap upgrades, …) |
| 101000–101999 | Upgrade-kit recipes: kits `101000 + line*12 + (tier-1)` (to 101095); catalysts `101100 + line*6 + exp*2 + kind` (to 101147) |
| 102000–102999 | Woodworking recipes |
| 103000–103999 | Milestone-gate spells: `103000 + prof*10 + g` (g 0–8 = gates 100–900, 9 = Mastery perk), to 103159 |
| 104000–104999 | Boss-themed recipe crafts (make a dungeon boss item); recipe item = spell − 3000 |
| 110000–119999 | Craft conversion crafts (make a converted gear item); spell = recipe item = `skilllineability_dbc` id. **In use:** 110000–118682 |
| 105000–105099 | Profession ability spells (Salvage, future profession-wide abilities) |

Boss-themed recipe crafts in use: **104000–104005** Ragefire Chasm (`rev_1797728009172667932.sql`); their
`skilllineability_dbc` rows reuse the spell id.

Upgrade-kit recipes in use: `101000 + line*12 + 0..4` for lines 0–3 and 5–7 (35 spells, T1–T5). Joinery
(line 4) recipes 101048–101052 are reserved but not created (no Woodworking skill line yet).

Profession abilities in use (`mod-salvage`, `rev_1797730027976021173.sql`): **105000** Salvage Metal (Blacksmithing),
**105001** Salvage Leather (Leatherworking), **105002** Salvage Cloth (Tailoring), **105003** Salvage Parts
(Engineering); their `skilllineability_dbc` rows reuse the spell id. Next free: 105004.

System spells in use (100000–100199): **100103** Spirit's Haste (`mod-content-scaling` revival haste,
+150% run speed for 60 s, `rev_1797806113644073826.sql`). Next free: 100104 (100001 and 100099–100102 are
upstream).

Borrowed Blizzard spell: **47101** "Test Riding Crop Enchant" is the use spell of every upgrade kit; it is
bound to `spell_item_enhancement_kit` in `spell_script_names`. Do not give it to any other item.

## Spell item enchantments (`spellitemenchantment_dbc.ID`)
Stock rows top out at 3883.

| Range | Use | Source |
|---|---|---|
| 100000–100023 | Enhancement tooltip tags, step 1–8 × weapon / armor / other (text only, no effects) | `mod-item-enhancements`, `rev_1797648019613667077.sql` |

## Skill lines
| ID | Skill |
|---|---|
| 900 | Woodcutting (planned, needs client SkillLine.dbc) |
| 901 | Woodworking (planned, needs client SkillLine.dbc) |

## Quests (`quest_template.ID`)
| Range | Use |
|---|---|
| 100000–100159 | Gate quests: `100000 + prof*10 + g` — **in use:** g 0–1 (gates 100, 200) for prof 0, 1, 2, 5, 6, 7, 9, 10, 11, 12, 13 (22 quests, `rev_1797531016982452401.sql`) |
| 100200–100359 | Commission quests (repeatable): `100200 + prof*10 + band` (band 0–9) |
| 100400–100499 | Exchange quests (seals → rares, shards → essences), repeatable — **in use:** 100401–100407 Relic Exchange, `100400 + crate tier` (1 shard → choice of 6 crates; `rev_1797650962606462106.sql`) |
| 100500–100999 | Reserved (milestone/economy quests) |

## Reference loot (`reference_loot_template.Entry`)
Stock entries top out at 1619100; 9100000+ is custom. In a referencing row `Item` = `Reference` = this id.
| Range | Use | Source |
|---|---|---|
| 9100000–9100099 | Dungeon trash base mats: `9100000 + family*10 + tier` (crate family numbering) | `rev_1797650962606462106.sql` |
| 9100100–9100199 | Dungeon trash rare: `9100100 + family*10 + tier` | same |
| 9100200–9100209 | Dungeon boss crate (random playable family): `9100200 + tier` | same |
| 9100210–9100999 | Reserved (loot rework phase 2, mob tiers) | |
| 9101000–9101999 | Boss-themed recipe drop groups (retired: the craft conversion drops recipes in place of items). 9101000 Ragefire Chasm is deleted by its file; do not reuse | `rev_1797728009172667932.sql` |

In use: 9100001–9100007, 9100032, 9100034–9100037 (base); 9100101–9100107, 9100132, 9100134–9100137
(rare; Herbalist T1 has no rare pool and no Herbalist T1/T3 trash exists); 9100202–9100207 (boss crates; no
dungeon boss is below level 16).

## Custom DB tables (world DB, prefix `custom_`)
| Table | Use |
|---|---|
| `custom_quest_reward_backup` | Original quest reward columns, for per-quest revert |
| `custom_gameobject_respawn_backup` | Original `gameobject.spawntimesecs` (guid PK) for gathering nodes, for revert; written by the node-respawn migration |
| `custom_quest_recipe_choice` | Curated quest → recipe reward choice (quest rework) |
| `custom_quest_reward_exempt` | Manual exempt list; keeps reverted quests reverted |
| `custom_upgrade_kit` | Kit item → line, tier, kind (0 regular / 1 Godly / 2 Mythical); read by mod-item-enhancements at world init |
| `custom_craft_loot_backup` | Craft conversion: stock loot rows it replaced (`TableName` + loot key, `NewItem` = recipe) |
| `custom_craft_item_backup` | Craft conversion: stock `item_template.bonding` of items whose binding it changed |
| `custom_craft_vendor_backup` | Craft conversion: removed tier-token exchange rows of `npc_vendor` |
| `custom_craft_condition_backup` | Craft conversion: stock loot `conditions` rows it moved to the recipe item (`NewEntry`) |
| `custom_craft_added_loot` | Craft conversion: token / essence loot rows it added |
| `custom_craft_recipe` | Craft conversion: gear item → recipe item, spell, skill line, source; `Custom` = 1 when the file made the recipe |

## World states (characters DB `worldstates.entry`)
Stock rows top out at 20008; 100000+ is custom.
| ID | Use | Owner |
|---|---|---|
| 100001 | Time of the last global 4h instance reset (`ContentScaling.Reset.WorldStateId`) | modules/mod-content-scaling |

## Custom DB tables (characters DB, prefix `custom_`)
| Table | Use |
|---|---|
| `custom_item_enhancement` | Item guid → enhancement step (+ last kit line/tier, who applied it); owned by mod-item-enhancements |
