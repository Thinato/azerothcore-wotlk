# Server Design Docs

Design documentation for this profession-focused WotLK (3.3.5a) private server, built on AzerothCore.

These are **living design docs** — they capture intent, mechanics, and the technical approach for each
feature *before* implementation. Keep them in sync as decisions change.

## How this is organized

| Doc | Purpose |
|---|---|
| [00-vision.md](00-vision.md) | The pillars — what this server is and why |
| [01-feasibility.md](01-feasibility.md) | Every feature classified by technical tier (data / server C++ / client) |
| [02-progression-and-slots.md](02-progression-and-slots.md) | Backbone systems: profession-slot unlocks + crafting XP |
| `features/*.md` | One spec per cross-cutting feature (quest rework, enhancements, crates, …) |
| `professions/*.md` | One spec per profession (recipes, tiers, branching, gathering loop) |
| `templates/` | Copy these when starting a new feature or profession doc |

## Status legend (use in every doc)

- 🟢 **Data** — achievable with DB edits (+ our DBC/MPQ recipe pipeline). No engine changes.
- 🟡 **Server** — needs C++ core changes or a module.
- 🔴 **Client** — needs a client-side patch or custom AddOn.
- 🧭 **Planned** — not yet designed; open questions remain.

## Writing order

1. Lock the backbone systems (vision, feasibility, slots + XP). ← *foundation, do first*
2. Fill one profession end-to-end as the reference (Blacksmithing).
3. Fan out the remaining professions from the template.
4. Detail each cross-cutting feature.

## Related engineering references

- Recipe creation pipeline (spell_dbc + skilllineability + MPQ): see project memory `custom-recipe-pipeline`.
- DB editing: Keira3. Client DBC/MPQ: scripted DBC patch + `smpq`.
