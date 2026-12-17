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

## Spells (`spell_dbc.ID`)
| Range | Use |
|---|---|
| 100000–100199 | System / perk spells (module-driven) |
| 100200–100999 | Misc custom recipes (100200 = Craft Linen Cloth) |
| 101000–101999 | Upgrade-kit recipes |
| 102000–102999 | Woodworking recipes |
| 103000–103999 | Milestone-gate spells |

## Skill lines
| ID | Skill |
|---|---|
| 900 | Woodcutting (planned, needs client SkillLine.dbc) |
| 901 | Woodworking (planned, needs client SkillLine.dbc) |

## Quests (`quest_template.ID`)
| Range | Use |
|---|---|
| 100000–100999 | Milestone-gate quests |

## Custom DB tables (world DB, prefix `custom_`)
| Table | Use |
|---|---|
| `custom_quest_reward_backup` | Original quest reward columns, for per-quest revert |
| `custom_gameobject_respawn_backup` | Original `gameobject.spawntimesecs` (guid PK) for gathering nodes, for revert; written by the node-respawn migration |
| `custom_quest_recipe_choice` | Curated quest → recipe reward choice (quest rework) |
| `custom_quest_reward_exempt` | Manual exempt list; keeps reverted quests reverted |
