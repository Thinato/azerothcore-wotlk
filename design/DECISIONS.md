# Decisions Log

Running log of design and balance decisions made during implementation. Newest last.
Format: **date — area — decision.** *Why:* reasoning.

- **2026-12-17 — IDs —** Custom ID ranges fixed in [id-ranges.md](id-ranges.md). Crates use
  `100000 + family*10 + tier`. *Why:* deterministic IDs let quest, loot and docs reference crates without lookup.
