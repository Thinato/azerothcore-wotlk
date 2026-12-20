# craft-conversion

Generator for the craft conversion: gear in the loot tables becomes recipe drops, bosses drop instance tokens
and raid essences, and tier tokens become reagents. Design: `design/features/content-scaling.md`
("Craft conversion"). Decisions: `design/DECISIONS.md` (2026-12-19).

```
python3 apps/craft-conversion/gen.py \
    data/sql/updates/pending_db_world/rev_1797736111634163044.sql \
    apps/craft-conversion/revert.sql \
    apps/craft-conversion/report.json
```

It reads `acore_world` (same mysql settings as `apps/loot-rework/common.py`) and the client DBCs in
`~/acore-extract/dbc` (Map, DungeonEncounter, Spell, ItemExtendedCost). Output is deterministic. If the
conversion is already applied, the stock state is rebuilt from its backup tables first. Running it against an
applied DB gives a byte-identical file.

## Files

| File | Purpose |
|---|---|
| `data.py` | Loads loot, items, creatures, gameobjects, encounters, vendors, extended costs and Spell.dbc, all in stock state |
| `classify.py` | Bosses (encounter credits, manual list, rank 3 / instance-bind families in instance maps), boss chests, references (boss-only, non-boss or mixed) |
| `convert.py` | Which loot rows convert: class 2/4, quality 2–4, equippable, not a shirt, tabard, misc weapon, fishing pole or quest item; boss loot at green+, everything else at blue+. Spell loot (craft outputs) and skinning loot are skipped |
| `recipes.py` | Profession per item, skill per item level, base, secondary and rare mats per profession and tier, token costs |
| `tokens.py` | Instance tokens (name, flavour, display) per map, raid essences |
| `gen.py` | Builds the plan and writes the SQL, `revert.sql` and `report.json` |
| `ids.json` | Pinned ids: `tokens` (map → instance token, 100607+) and `recipes` (gear item → recipe id, 110000+). New instances and items get the next free id, so existing ids never shift |
| `revert.sql` | Manual revert. Restores every backed-up stock row, deletes everything the conversion added and drops its tables. Not a pending update |
| `report.json` | Counts, token ids, one sample cost per (source, expansion, quality, profession), warnings (including `stale_backup`) |

## How the SQL stays re-runnable

1. Undo the previous run. Delete the rows listed in `custom_craft_added_loot` and the converted rows (by
   their `NewItem` keys). Re-insert every row in `custom_craft_loot_backup`. Put the loot conditions in
   `custom_craft_condition_backup` back on their gear item. Restore binding from
   `custom_craft_item_backup` and vendor rows from `custom_craft_vendor_backup`. Delete the recipe items,
   spells and skill line abilities listed in `custom_craft_recipe` (`Custom` = 1).
2. Snapshot. Backup rows that are no longer converted are deleted. Stock rows are copied with
   `INSERT IGNORE`, so a row is snapshotted only once.
3. Transform. Exact keys are deleted, then inserted again from the backup with the recipe as the item. Loot
   `conditions` on those rows (matched by source type, `SourceGroup` = loot entry, `SourceEntry` = item) are
   snapshotted the same way and moved to the recipe item.

No statement uses REPLACE, and no stock table is deleted by range.

**Stale backup.** The backup is a snapshot of the stock rows taken the first time a row was converted.
Every re-apply puts that snapshot back before converting again. So if an upstream update later changes a
converted loot row (its chance, counts, or re-adds the gear row), a re-apply overwrites the change with the
old values. The generator checks for this. It compares every backed-up row with the live DB and prints a
warning, listed under `stale_backup` in `report.json`, when the converted row is missing or differs, or the
stock row has reappeared. To take an upstream change, run `revert.sql`, let the upstream update apply, then
apply the conversion again.

## After changing the generator

Write over the same pending file, apply it twice and compare `CHECKSUM TABLE` of the 12 loot tables,
`conditions`, `item_template`, `npc_vendor`, `spell_dbc` and `skilllineability_dbc`. Then run
`python3 apps/client-patch/build_client_patch.py`.
