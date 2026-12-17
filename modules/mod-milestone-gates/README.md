# mod-milestone-gates

Milestone gates and the expansion skill cap for the profession-focused server. Design:
[`design/features/milestone-gates.md`](../../design/features/milestone-gates.md).

## What it does

1. **Gates.** A profession skill cannot pass a gate (default 100 and 200) until the player has turned
   in that profession's gate quest. The skill bar shows the gated max, so the player sees it stop.
2. **Expansion cap.** Every profession's max is also clamped by character level: below 58 → 350,
   58–67 → 700, 68+ → 1000. Reaching 58 or 68 lifts it with no other action.
3. **Messages.** On the skill-up that reaches a gate (and once per login while sitting on one):
   `Your Blacksmithing is gated at 200. Complete 'Blacksmithing Milestone: 200' for a Blacksmithing
   trainer to advance further.` At the expansion cap: `Your Tailoring is capped at 350 until you reach
   level 58.` On turn-in: `Your Blacksmithing can now advance to 225.`

```
allowed = min(first configured gate whose quest is not rewarded, expansionCap(level))
max     = OwnMax ? allowed : min(stock rank max, allowed)      -- never below the current value
```

## How it works

- **Enforcement is the skill max itself** (the `PLAYER_SKILL_VALUE` update field). The core's
  skill-up code (`Player::UpdateSkillPro`) never raises a value past max, so crafting, gathering and
  any other skill-up source stop at the gate. No skill-up gain is touched, so
  [`mod-profession-xp`](../mod-profession-xp) keeps working; it already pays no XP at max
  (`CappedSkillMultiplier = 0`), so a gated skill gives no repeatable XP.
- **When the max is rewritten:**
  - `OnPlayerSetSkill`: after every `Player::SetSkill` (learning a profession, buying Journeyman …
    Grand Master, GM `.setskill`/`.learn`). The core has just written its own max; the module
    replaces it. Skipped while the player is loading (rewarded quests may not be known yet).
  - `OnPlayerLogin`, `OnPlayerLevelChanged`: all professions.
  - `OnPlayerCompleteQuest`: the profession whose gate quest was just rewarded.
- **Stock rank max** (clamp mode) is read from the rank spells the player knows
  (`SpellMgr::GetSpellLearnSkill`, `step × 75`), not from the skill field, because the field holds
  the gated value (`SpellMgr::GetSkillRankSpells` + `Player::HasSpell`). Without a rank spell
  (GM-set skill) the max follows the cap (or stays as is when nothing caps it), so a turn-in still
  raises it.
- **Missing gate quests:** at startup (and on config reload) every gate quest of every gated skill
  is looked up; a missing one is logged as an error and its gate is skipped, so a missing quest
  never blocks a profession for good.
- **Never takes skill away:** the max is never set below the current value, so characters that
  were already past a gate keep their skill (they just cannot raise the max until they do the quest).
- **Gate state** comes from the quest log (`Player::GetQuestRewardStatus`); there is no extra table.
  Gate quest id = `QuestBase + prof × 10 + (gate / 100 − 1)`, profession index from
  [`design/id-ranges.md`](../../design/id-ranges.md) (Blacksmithing gate 200 = 100051).

## Modes (`MilestoneGates.OwnMax`)

| Value | Max | Use when |
|---|---|---|
| `0` (default) | `min(stock rank max, gate, expansion cap)` | Trainers still sell the stock rank spells (now). A rank raises the max only as far as the gates allow. |
| `1` | `min(gate, expansion cap)` | Trainers stop selling rank spells and recipes exist past 450 (the designed 100-step / 1000 system). |

## Content

`data/sql/updates/pending_db_world/rev_1797531016982452401.sql` adds the gate-100 and gate-200
quests (22) for the 11 stock primary professions, on the capital-city trainers (Stormwind,
Ironforge, Orgrimmar, Undercity; Jewelcrafting in the Exodar and Silvermoon). The requirement list
is in the design doc.

Only list gates in `MilestoneGates.Gates` whose quests exist; a gate with a missing quest is logged
at startup and skipped.

## Configuration

See [`conf/mod_milestone_gates.conf.dist`](conf/mod_milestone_gates.conf.dist): enable, gate list,
quest id base, skills without gates (default: Fishing, Cooking, First Aid), expansion cap schedule,
mode, and message texts.

## Limits / not done

- Secondary-profession "light gates", gates 300–900, Mastery, commissions and Artisan's Seals are
  not built (see the design doc's status section).
- Woodcutting (900) and Woodworking (901) are in the table but inert until the skill lines exist.
- **Disabling** (`Enable = 0`) restores on login every profession's max to its stock rank max when
  that is higher than the saved one (the core would not: `Player::_addSpell` only raises a max to a
  new rank's max, and the next rank needs more skill than a gated max allows).
- **Rank achievements while gated:** buying Journeyman … Grand Master still learns the rank spell, so
  the rank achievements ("Journeyman Blacksmith" etc.) are awarded at purchase even though the max
  stays at the gate.
- **GM `.setskill` max is overwritten:** `OnPlayerSetSkill` rewrites any max a GM sets to the gated
  one (the value itself is kept). Disable the module or reward the gate quests to lift it.
- **Racial skill bonuses** (e.g. Gnome Engineering +15, Draenei Jewelcrafting +5, Blood Elf
  Enchanting +10) count for the gate quests' skill requirement (`GetBaseSkillValue`), so those races
  can take a gate quest slightly before the skill bar reaches the gate.
- `OwnMax = 1` applies to gated skills only; excluded skills keep `min(stock rank max, expansion cap)`.
- A level below the lowest level in `ExpansionCap.Schedule` has no expansion cap.
