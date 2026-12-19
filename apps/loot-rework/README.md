# Dungeon loot rework generator (phase 1)

Generates `data/sql/updates/pending_db_world/rev_1797650962606462106.sql` (themed trash mats, Relic Shard
boss drops, Relic Exchange quests) from the world DB and the client DBCs in `~/acore-extract/dbc/`.
Design: `design/features/content-scaling.md` ("Loot rework phase 1"), decision in `design/DECISIONS.md`
(2026-12-19).

```sh
cd apps/loot-rework
python3 dump.py                 # snapshot spawns, creature templates and model names into *.pkl
python3 gen.py out.sql report.json
```

Run `dump.py` against a DB where the phase 1 SQL is **not** applied yet (it sets `lootid` on 11 templates
that had none), or the output can differ. Tunables (chances, reference ids, crate families) are the
constants at the top of `gen.py`. The `*.pkl` snapshots are build artefacts: don't commit them.
