# Backbone Systems: Profession Slots & Crafting XP

The two systems the whole vision hangs on. Design here; professions/features reference these.

---

## 1. Profession-slot system 🟡

**Goal:** everyone starts with one primary profession and unlocks more slots by level, so a dedicated
player can eventually train *all* professions — with incentives to do so.

### The constraint
WoW 3.3.5 **hardcodes a limit of 2 primary professions** (client + server both enforce it).
Lifting this is core/module work, not data. This must be prototyped early (spike in build order).

### Proposed unlock schedule (draft — numbers TBD)

| Character level | Primary slots available |
|---|---|
| 1 (start) | 1 — a class-themed **gathering** profession (auto-trained) |
| 5 | 2 — first **crafting** profession can be picked up here |
| 20 | 3 |
| 40 | 4 |
| 60 | 5 |
| 80 | 6 (or uncapped) |

**Decided:** gathering professions **consume a slot**, same as crafting. Every profession competes for
the same primary slots, so choosing what to train (and in what order) is a real trade-off — you can't
freely stack all the gatherers on top of your crafters. Mastering everything still happens eventually
via the level-gated unlocks, but early game forces meaningful choices.

### Starting profession by class (draft)
Every class starts with a **gathering** profession, auto-trained at rank 1. Gathering fits the early
game — nodes respawn fast and quests hand out mats — so new characters immediately feed the crafting
loop. The **first crafting profession is picked up at level 5** (the 2nd slot).

> **Death Knight is disabled for now** — excluded from this draft.

| Class | Starting gathering profession (draft) |
|---|---|
| Warrior | Mining |
| Paladin | Mining |
| Rogue | Skinning |
| Hunter | Skinning |
| Shaman | Skinning |
| Mage | Herbalism |
| Warlock | Herbalism |
| Priest | Herbalism |
| Druid | Woodcutting |

Draft — we'll rebalance the class→profession mapping after testing.

### Implementation notes
- Likely a **module** that: (a) overrides the primary-profession count check, (b) grants slots on
  level-up, (c) trains the starting profession on character create.
- Client also enforces the 2-cap in its UI — verify whether the custom UI AddOn sidesteps this or
  whether a client patch is needed. **Spike required.**
- Incentive layer: each profession should grant a unique perk/item so "collect them all" is rewarding,
  not just grindy. Enumerate perks per-profession in each profession doc.
- **Death Knight is disabled for now** — exclude from the starting-profession mapping and disable the
  class in character creation (separate config/DBC task).

---

## 2. Crafting XP 🟡

**Goal:** crafting a recipe awards character XP, scaled by recipe difficulty color, so leveling and
profession progress reinforce each other.

### XP by recipe color (skill-relative difficulty)

| Color | Meaning | XP reward |
|---|---|---|
| 🟠 Orange | guaranteed skill-up | **Full** XP |
| 🟡 Yellow | likely skill-up | High |
| 🟢 Green | occasional skill-up | Reduced |
| ⚪ Gray | no skill-up | **Zero** XP |

Color is derived from `skilllineability_dbc` trivial ranks (`TrivialSkillLineRankHigh/Low`) vs current
skill — the same data that colors the recipe. The module reads current skill vs those thresholds.

### Tuning knobs
- Base XP per craft as a function of recipe skill level (higher recipes = more XP).
- **No per-player throttles.** If a player has the mats, they earned them and get the **same XP as
  anyone else** — we do *not* cap crafts/day or diminish repeat crafts. Gray = 0 XP is the only
  natural brake, which is enough.

### Leveling economy (rebalance)
To make professions the real path to level cap instead of mob grinding:
- **Gathering grants XP** — *decided yes*, at a **lower** rate than crafting. Rewards the gather half
  of the loop without eclipsing crafting.
- **Mob-kill XP is reduced** (global cut) so grinding mobs isn't the efficient route — this stops e.g.
  mages AoE-grinding to cap and nudges everyone toward gather → craft.
- **Quests keep their good XP** — already a solid progression goal, and now they also reward mats, so
  they remain a primary leveling avenue.
- Intended XP mix: **quests + crafting lead, gathering supports, mob kills are minor.**

### Implementation notes
- **Module** hooking the successful-craft event (`OnCreateItem` / loot-on-craft, or a spell-cast
  success hook for trade skills). Compute color from skill vs trivial ranks, award XP via the player's
  `GiveXP`. The same/related module handles gathering XP.
- **Reduced mob XP is a config change** (`Rate.XP.Kill` in `worldserver.conf`) — trivial to apply and
  tune independently of the module.
- No client work needed — XP is server-authoritative and the client shows it via standard XP packets.
- This module is small and mostly independent → good early win after the slot spike.

---

## Dependencies

```
Slot system ──► unlocks the "master everything" pillar ──► every profession doc assumes it
Crafting XP ──► independent, but references recipe color (skilllineability trivial ranks)
```
