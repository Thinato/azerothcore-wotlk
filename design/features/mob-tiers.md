# Feature: Mob Tier System

- **Tier:** 🟢🟡 Gameplay (classification + placement) + 🔴 Client (portrait borders)
- **Status:** 🧭 Planned — flagged **fun but complex**
- **Depends on:** [content-scaling.md](content-scaling.md) (tiers map to where mobs appear & what drops)

## Goal
Replace WoW's rare/elite classification with a **clearer, expandable tier ladder**, shown by the
unit-frame **portrait border** (the "dragon" ring) and tied to where each mob appears.

## Current WoW system
The portrait border is driven by creature **classification** (`creature_template.rank`):

| rank | Classification | Border |
|---|---|---|
| 0 | Normal | none |
| 1 | Elite | golden dragon **with wings** |
| 2 | Rare-Elite | silver dragon **with wings** |
| 3 | World Boss | (boss) |
| 4 | Rare | silver dragon, **no wings** |

Only these fixed borders exist client-side.

## Proposed tiers
| Tier | Border (proposed) | Where it appears |
|---|---|---|
| **Bronze** | bronze dragon w/ wings | open world + dungeon trash |
| **Silver** | silver dragon w/ wings | dungeon bosses + raid trash |
| **Elite** | golden dragon w/ wings | raid bosses |

Room to add more tiers later.

## Feasibility (honest split)
- **Gameplay classification & placement** 🟢🟡 — *which* mobs are *which* tier and *where* they spawn
  is data: `creature_template.rank`/flags + spawn placement + (optionally) tier-based stat conventions.
  We can model the gameplay tiers **now** with existing rank values.
- **The visual borders** 🔴 — new border art (a "bronze dragon with wings") and the client logic that
  picks a border by classification are **hardcoded/client-side**. New borders need **custom client
  textures + UI code** shipped in the client patch. **This is the hard part** and the reason this is a
  long-term item, not a quick data change.

### Interim path (recommended)
Ship the **gameplay** tiers immediately by mapping them onto the **3 existing borders**:
- Bronze → reuse Rare (silver, no wings) or Normal
- Silver → reuse Rare-Elite (silver, winged)
- Elite → reuse Elite (golden, winged)

The tier *system* works with data today; the *pretty custom borders* (true bronze dragon, extra tiers)
become a later 🔴 client push once the rest of the server is proven.

## Open questions
- Reuse existing borders short-term, or invest in custom client border art up front?
- Final tier count and names (Bronze/Silver/Elite + future tiers?).
- Do tiers carry **mechanical** meaning (fixed stat multipliers, extra mechanics) or only visual +
  placement? (Ties into content-scaling's constant-multiplier rule.)
