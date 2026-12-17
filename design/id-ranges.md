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
| 100606–100699 | Reserved (more boss mats / token catalogue) |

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
| 100000–100199 | System / perk spells (module-driven) |
| 100200–100999 | Misc custom recipes (100200 = Craft Linen Cloth) |
| 100300–100349 | Grind-relief conversion recipes (balance.md: Cure Arctic Fur, 4→1 sap upgrades, …) |
| 101000–101999 | Upgrade-kit recipes: kits `101000 + line*12 + (tier-1)` (to 101095); catalysts `101100 + line*6 + exp*2 + kind` (to 101147) |
| 102000–102999 | Woodworking recipes |
| 103000–103999 | Milestone-gate spells: `103000 + prof*10 + g` (g 0–8 = gates 100–900, 9 = Mastery perk), to 103159 |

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
| 100400–100499 | Exchange quests (seals → rares, shards → essences), repeatable |
| 100500–100999 | Reserved (milestone/economy quests) |

## Custom DB tables (world DB, prefix `custom_`)
| Table | Use |
|---|---|
| `custom_quest_reward_backup` | Original quest reward columns, for per-quest revert |
| `custom_gameobject_respawn_backup` | Original `gameobject.spawntimesecs` (guid PK) for gathering nodes, for revert; written by the node-respawn migration |
| `custom_quest_recipe_choice` | Curated quest → recipe reward choice (quest rework) |
| `custom_quest_reward_exempt` | Manual exempt list; keeps reverted quests reverted |
| `custom_upgrade_kit` | *(planned)* Kit item → line, tier, kind (regular/godly/mythical); read by the enhancement module |

## World states (characters DB `worldstates.entry`)
Stock rows top out at 20008; 100000+ is custom.
| ID | Use | Owner |
|---|---|---|
| 100001 | Time of the last global 4h instance reset (`ContentScaling.Reset.WorldStateId`) | modules/mod-content-scaling |
