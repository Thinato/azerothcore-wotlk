# Backbone Systems: Profession Slots & Crafting XP

The two systems the whole vision hangs on. Design here; professions/features reference these.

---

## 1. Profession-slot system 🟡

**Goal:** everyone starts with one primary profession and unlocks more slots by level, so a dedicated
player can eventually train *all* professions — with incentives to do so.

**Status:** 🛠️ Implemented as `modules/mod-profession-slots` (code complete, statically checked;
**not yet built or tested in game**). See [the module README](../modules/mod-profession-slots/README.md).

### The constraint
Stock WoW 3.3.5 allows 2 primary professions. In AzerothCore the limit is **not hardcoded**: it is
one per-player counter, the free primary profession points (`PLAYER_CHARACTER_POINTS2`). Its start
value comes from `MaxPrimaryTradeSkill` (default 2). The server trainer (`Trainer::CanTeachSpell`)
and the client trainer window both read that counter. A module can take it over, so no core edit is
needed.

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
| Druid | Woodcutting (until it exists: **Herbalism**, configurable) |

Draft — we'll rebalance the class→profession mapping after testing.

### Implementation notes (as built)
- **Module `mod-profession-slots`** owns the counter:
  `free = max(0, slotsForLevel(level) - primary skill lines known)`. It recalculates the counter in
  `OnPlayerLogin`, `OnPlayerLevelChanged`, and `OnPlayerSetSkill` (only when a primary skill line is
  added or removed). `OnPlayerSetSkill` runs after the core's own counter changes in
  `addSpell`/`removeSpell`, so the module's value always wins and `MaxPrimaryTradeSkill` never limits
  it. This covers trainers, the unlearn button, and GM commands.
- **Schedule** is configurable: `ProfessionSlots.Schedule = "1:1,5:2,20:3,40:4,60:5,80:6"`.
- **Primary = SkillLine category 11**, through the core's `IsPrimaryProfessionSkill()`. Checked
  against the extracted `SkillLine.dbc`: Mining (186), Herbalism (182) and Skinning (393) are category
  11, so gathering uses a slot with no extra code. Fishing (356), Cooking (185) and First Aid (129) are
  category 9 (secondary, free).
- **Fishing: stays secondary (free) for now** (see DECISIONS). To make it use a slot, change data
  only: set `categoryId = 11` for skill 356 in `skillline_dbc` and in the client `SkillLine.dbc`
  patch. The module then counts it with no code change.
- **Starting profession:** on first login (`OnPlayerFirstLogin`) the module calls
  `learnSpell(<skill spell>)`, with the same result as a trainer's "Apprentice X" (skill 1/75 plus
  abilities such as Find Minerals). Spell IDs, checked in `Spell.dbc` (effect 118
  `SPELL_EFFECT_SKILL`) and `spell_ranks` (rank 1): Mining **2575**, Herb Gathering **2366**, Skinning
  **8613**. Each class's spell is set by `ProfessionSlots.StartingSpell.<Class>`.
- **Unlock message:** a level-up that opens a slot prints
  `You can now learn another profession (N/M).` (configurable text).
- **Required `worldserver.conf`:**
  - `CharacterCreating.Disabled.ClassMask = 32` disables Death Knight (core setting, not in the
    module).
  - `MaxPrimaryTradeSkill = 6` (the schedule's highest slot count) is recommended, not required.
- **Client UI:** no client-side 2-cap was found. The client trainer window greys out profession spells
  from the same counter, using `PointCost[1]`, so any value the server sends should be shown.
  **Not tested in game yet.** If the 3.3.5 client turns out to cap the count somewhere, it would
  need the UI AddOn or a client patch; the server enforces the limit either way.
- Incentive layer: each profession should grant a unique perk/item so "collect them all" is rewarding,
  not just grindy. Enumerate perks per-profession in each profession doc.

---

## 2. Crafting XP 🟡

**Goal:** crafting a recipe awards character XP, scaled by recipe difficulty color, so leveling and
profession progress reinforce each other.

**Status:** implemented in `modules/mod-profession-xp/` (crafting, gathering, optional fishing, kill-XP
cut). Statically verified, awaiting first build + in-game test. Balance below is the v1 baseline.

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
- Base XP per craft as a function of recipe skill level (higher recipes = more XP) — see
  [Formula](#formula-v1) below; every knob is in `mod_profession_xp.conf`.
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

### Formula (v1)

```
xp = Fraction × XPForLevel(Leff) × LevelsPerSkillPoint(refSkill) × ColorMult

refSkill   recipe: TrivialSkillLineRankLow (yellow threshold) · node: RedLevel + 25 (yellow threshold)
Leff       min(SkillToLevel(refSkill), playerLevel), clamped to [1, 79]
SkillToLevel  piecewise-linear "1:1, 300:60, 375:70, 450:80" (stock recipe bands; conf knob)
LevelsPerSkillPoint  slope of that map: 0.197 (skill 1–300), 0.133 (300–450)
ColorMult  orange 1.0 · yellow 0.75 · green 0.25 · gray 0  (= stock SkillChance.* / 100)
           capped to 0 when the skill is at its current max (rank cap or absolute cap)
Fraction   crafting 0.15 (secondary: Cooking / First Aid × 0.35 = 0.0525) · gathering 0.15 × 0.5 = 0.075
           · fishing 0.075 × 0.25 (off by default)
XPForLevel player_xp_for_level (world DB)
```

**Why this shape.** `ColorMult` equals the core's skill-up chance for that color, so the *expected XP
per skill point* is identical whether a player crafts oranges or greens. Leveling a profession from
skill A to B therefore pays ≈ `Fraction` of the XP of the character levels A..B map to — in every band,
whatever the level curve does (the 60→70 and 70→80 XP jumps are absorbed by `XPForLevel`). Integrated
over 1→450 in band this is **15.1 %** of all XP 1→80 (24.07 M) for one crafting profession.

**Anti-trivialisation, without throttles:**
- *Gray = 0* and *capped = 0*: every XP-paying action is one that can still raise the skill, so the
  total a profession can ever pay is bounded by its skill points. Orange recipes frozen at a trainer
  rank cap (or at 450) pay nothing — that was the one real infinite loop.
- *Leff ≤ recipe level*: a skill-50 recipe pays level-10 amounts forever (until it goes gray), even at 79.
- *Leff ≤ player level*: a level-35 Artisan crafting skill-300 recipes gets level-35 amounts, not
  level-60. Leveling ahead of your level pays *less* in total than leveling in band.
- Repeat green crafts are allowed (mats = effort) but pay ¼ and still push the skill toward gray.
- *High-water mark*: each skill point pays once per character. The module stores the highest value
  each skill ever reached (core Player settings, saved with the character) and pays only while
  current ≥ mark, so unlearn → relearn (which also refunds the slot) pays nothing until the old peak
  is passed. Requires `EnablePlayerSettings = 1`; otherwise profession XP fails closed (off + error).

### Worked numbers (defaults)

Typical quest = `RewardXPDifficulty` 5 (most common, 3244 quests), QuestXP.dbc at player level.
Same-level mob = core base gain (`lvl×5 + 45/235/580` by content), before/after the 0.5 cut.
"In-band skill" = the skill that maps to the player's level; recipe/node yellow ≈ in-band + 10 / + 5.

| Player lvl | XP to next | Quest | Quests/lvl | Craft O / Y / G | Gather O / G | Mob (×0.5) | Skill-ups/lvl |
|---|---|---|---|---|---|---|---|
| 10 | 7 600 | 840 | 9 | 225 / 169 / 56 | 112 / 28 | 95 → 48 | 5.1 |
| 30 | 38 800 | 2 450 | 16 | 1 148 / 861 / 287 | 574 / 144 | 195 → 98 | 5.1 |
| 60 | 290 000 | 9 550 | 30 | 5 800 / 4 350 / 1 450 | 2 900 / 725 | 535 → 268 | 7.5 |
| 75 | 1 604 200 | 20 950 | 77 | 32 084 / 24 063 / 8 021 | 16 042 / 4 010 | 955 → 478 | 7.5 |

Reading it:
- **Per level, one crafting profession leveled in band = 15 % of the level; one gathering = 7.5 %.**
  E.g. level 30: ~6 skill-up crafts (5.1 points ÷ ~0.85 avg chance) ≈ 5.8 k of 38.8 k.
- An orange craft is worth ~¼–½ quest early, ~1.5 quests at 75 — but there are only ~7.5 skill points
  per level, so crafting cannot replace questing; it tops it up.
- Rushing a profession ahead of level is bounded: Journeyman→Expert rush 75→225 at level 20 pays
  ≈ 89.5 k ≈ 4.3 levels at level 20 (vs. more, later, if leveled in band), then that profession is
  rank-capped (0 XP) until level 35.
- Cheap low recipes: a skill-50 recipe crafted at level 75 pays ≈ 0.15 × 7 600 × 0.197 ≈ 225 XP
  orange, ≈ 56 green — 0.003 % of a level-75 level. Not worth the cast time.

**Intended mix** (assumption: stock leveling ≈ 60 % quests / 35 % kills / 5 % exploration; player
levels 2 crafting + 1 gathering profession in band):
quests 60 · kills 35 × 0.5 = 17.5 · explore 5 · crafting 2 × 15 = 30 · gathering 7.5 → total 120
⇒ **quests 50 %, crafting 25 %, kills 15 %, gathering 6 %, explore 4 %**, ~17 % less time to cap.
Secondary professions are slot-free, so they pay `Secondary.Ratio` 0.35: Cooking + First Aid leveled in
band add 2 × 15 × 0.35 ≈ 10.5 (instead of +30 at full rate) → total ≈ 130.5, crafting ≈ 31 %.
A "master everything" player (4 crafting + 2 gathering in band at 60–80) reaches crafting ≈ 60 / 157.5
≈ 38 % —
the profession path is the fastest path, by design, and still costs mats for four professions.

### Configuration (`modules/mod-profession-xp/conf/mod_profession_xp.conf.dist`)

| Key | Default | Meaning |
|---|---|---|
| `ProfessionXP.Enable` | 1 | master switch |
| `ProfessionXP.Crafting.Enable` / `.Fraction` | 1 / 0.15 | crafting XP, share per profession in band |
| `ProfessionXP.Secondary.Ratio` | 0.35 | multiplier for Cooking / First Aid crafting XP (no slot cost) |
| `ProfessionXP.Gathering.Enable` / `.Ratio` | 1 / 0.5 | gathering XP relative to crafting |
| `ProfessionXP.Gathering.Skills` | `182,186,393` | gathering skill lines (add Woodcutting later) |
| `ProfessionXP.Fishing.Enable` / `.Ratio` | 0 / 0.25 | fishing XP relative to gathering |
| `ProfessionXP.Color.Orange/Yellow/Green/Gray` | 1 / 0.75 / 0.25 / 0 | keep = `SkillChance.*` |
| `ProfessionXP.CappedSkillMultiplier` | 0 | color cap when skill is at max |
| `ProfessionXP.SkillToLevel` | `1:1,300:60,375:70,450:80` | update to `1:1,350:60,700:70,1000:80` with the cap raise |
| `ProfessionXP.Kill.Enable` / `.Multiplier` | 1 / 0.5 | kill-XP cut (stacks with `Rate.XP.Kill`; leave that at 1) |
| `ProfessionXP.MaxLevel.CopperPerXP` | 0 | at max level pay money instead of XP (off) |

### Implementation notes
- **Hooks** (verified in this tree): `OnPlayerUpdateCraftingSkill` — called from
  `Player::UpdateCraftSkill` once per successful craft, for every color including gray, before the
  skill-up roll (create-item once per cast regardless of stack size / extra-item procs; enchant —
  including on another player's item via trade, which pays the enchanter; smelting; disenchant).
  `OnPlayerUpdateGatheringSkill` — once per node until respawn, once per skin; filtered
  to `Gathering.Skills` because it also fires for lockpicking / prospecting / milling.
  `OnPlayerUpdateFishingSkill` — XP only on a real catch. `OnPlayerGiveXP` with `XPSOURCE_KILL`.
  `OnCreateItem` was rejected: it doesn't carry the skill-line ability and also fires for non-craft items.
- Crafting XP only for skill lines of category Profession/Secondary (no conjured food / healthstones).
- XP goes through `Player::GiveXP(xp, nullptr)`: no rested bonus, honours max level / no-XP flag.
  Recruit-a-Friend's 3× bonus does apply (core adds it in `GiveXP` regardless of source) — accepted.
- High-water marks: `character_settings` source `mod-profession-xp`, index = skill line id; raised in
  `OnPlayerUpdateSkill`, in each XP handler and at login (seeds pre-existing characters).
- `SkillChance.MiningSteps` / `SkinningSteps` should stay 0; if set, gathering XP mirrors the core's
  `>> (skill / steps)` halving so XP per point is unchanged.
- **Reduced mob XP lives in the module** (`ProfessionXP.Kill.Multiplier`), versioned with the rest of
  the balance, instead of `Rate.XP.Kill`.
- No client work needed — XP is server-authoritative and the client shows it via standard XP packets.
- **Known risks:** a spell with two create-item effects would pay twice (none known among recipes);
  the kill cut also cuts pet XP; the "60/35/5" stock mix is an estimate — measure on the test realm
  and retune `Crafting.Fraction` / `Kill.Multiplier`.

---

## Dependencies

```
Slot system ──► unlocks the "master everything" pillar ──► every profession doc assumes it
Crafting XP ──► independent, but references recipe color (skilllineability trivial ranks)
```
