# mod-profession-slots

Level-gated primary-profession slots for the profession-focused server. Design:
[`design/02-progression-and-slots.md`](../../design/02-progression-and-slots.md) section 1.

## What it does

1. **Slots by level.** A character can know as many primary professions as its level allows. Default
   schedule (`ProfessionSlots.Schedule`): L1 = 1, L5 = 2, L20 = 3, L40 = 4, L60 = 5, L80 = 6.
   Gathering (Mining, Herbalism, Skinning) and crafting professions use the same slots.
2. **Starting gathering profession.** On first login the class's gathering profession is taught at
   Apprentice (skill 1/75), the same result as buying it from a trainer. The matching gathering tool
   (Mining Pick 2901 / Skinning Knife 7005) is added to the bags too (`ProfessionSlots.StartingTool.Enable`):

   | Class | Profession | Spell |
   |---|---|---|
   | Warrior, Paladin | Mining | 2575 |
   | Hunter, Rogue, Shaman | Skinning | 8613 |
   | Priest, Mage, Warlock | Herbalism | 2366 |
   | Druid | Herbalism (stand-in, Woodcutting does not exist yet) | 2366 |
   | Death Knight | none (class disabled) | 0 |

3. **Unlock message.** A level-up that opens a slot prints
   `You can now learn another profession (N/M).` (N = slots now, M = max slots in the schedule).

## How it works

The core already has one counter for this: the player's *free primary profession points*
(`PLAYER_CHARACTER_POINTS2`, `Player::GetFreePrimaryProfessionPoints` / `SetFreePrimaryProfessions`).

- **Server:** `Trainer::CanTeachSpell` refuses a rank-1 primary profession when the counter is 0.
- **Client:** the trainer window reads the same field to grey out profession spells (the trainer
  list sends `PointCost[1] = 1` for them). No separate hardcoded 2-cap was found on the server.

Stock code seeds the counter from `MaxPrimaryTradeSkill` and changes it by 1 on learn and unlearn.
This module **takes over the counter**:

```
free = max(0, slotsForLevel(level) - number of primary skill lines the player knows)
```

It recalculates the counter on login, on level change, and whenever a primary skill line is added or
removed (`OnPlayerSetSkill`). `OnPlayerSetSkill` fires at the end of `Player::SetSkill`, after the
core's own changes in `addSpell`/`removeSpell`, so the module's value always wins. That hook catches
trainers, the Skills-pane unlearn button, and GM `.learn`/`.unlearn`/`.setskill`.

"Primary" is whatever the core's `IsPrimaryProfessionSkill()` says: SkillLine category 11. In stock
3.3.5 data that is Alchemy, Blacksmithing, Enchanting, Engineering, Herbalism, Inscription,
Jewelcrafting, Leatherworking, Mining, Skinning and Tailoring (checked against the extracted
`SkillLine.dbc`). Fishing, Cooking and First Aid are category 9 (secondary), so they are free.

### Fishing

Fishing **stays secondary (free)** in this module for now; see `design/DECISIONS.md`. To make it use a
slot later, change no code: set `categoryId = 11` for skill 356 in `skillline_dbc` (server) and in the
client `SkillLine.dbc` patch. The core then treats it as a primary profession everywhere (trainer
point cost, counter, this module's count).

## Required `worldserver.conf` settings

| Setting | Value | Why |
|---|---|---|
| `MaxPrimaryTradeSkill` | `6` (recommended: the highest slot count in the schedule) | Not strictly required while the module is enabled, because the module overwrites the counter. Matching it keeps the counter sensible in the short gap between character load and `OnPlayerLogin`, and makes the server behave the same if `ProfessionSlots.Enable = 0` is set temporarily. |
| `CharacterCreating.Disabled.ClassMask` | `32` | Disables Death Knight creation (class 6, bit `1 << 5`). This is a core setting; the module does not reimplement it. Add bits if more classes need disabling. |

## Install

Modules are picked up automatically from `modules/` by CMake (loader `Addmod_profession_slotsScripts`).
Re-run CMake, build, then copy `conf/mod_profession_slots.conf.dist` to
`<etc>/modules/mod_profession_slots.conf` and change values as needed.

Note: the repository `.gitignore` ignores `/modules/*`. To track this module in this repository, add
`!/modules/mod-profession-slots` to the custom section of `.gitignore`.

## Known limitations

- **Level loss** (GM level-down) never removes professions. Extra ones are kept and the counter stays
  at 0 until the level catches up.
- **`.reload config`** updates the settings, but an online player's counter only changes at their next
  login, level change or profession change.
- **Starting profession** is taught only on the very first login (`AT_LOGIN_FIRST`) and only if the
  character knows no primary profession yet. Characters that existed before the module was installed
  are not changed.
- **Client UI** has not been tested in game yet. The 3.3.5 client is expected to show any free-point
  value. If a client-side 2-cap turns up, it needs a client patch or AddOn; the server side is
  enforced either way.
