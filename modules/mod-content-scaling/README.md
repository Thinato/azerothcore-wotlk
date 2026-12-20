# mod-content-scaling

Fixed difficulty for dungeons and raids on a small-population server, a 5-player raid cap and a
global instance reset every 4 hours. Design and the reasoning behind the numbers:
[`design/features/content-scaling.md`](../../design/features/content-scaling.md).

**No dynamic scaling.** Every multiplier is a constant per content category (or per map). Player
count and player level never enter a formula, so a mob always has the same health and hits for the
same amount.

## What it does

1. **Fixed instance multipliers.** Creatures in dungeons and raids get constant health, melee damage
   and spell damage multipliers. The category comes from `Map.dbc` (dungeon or raid) and
   `MapDifficulty.dbc` (max players, so 40-man classic raids are not treated as 10-man):

   | Category | Health | Melee | Spell | Target |
   |---|---|---|---|---|
   | 5-man normal | 0.35 | 0.50 | 0.50 | 1 strong player |
   | 5-man heroic | 0.30 | 0.40 | 0.40 | 1 strong player, better gear |
   | 10-man normal | 0.50 | 0.45 | 0.45 | 5 players (1 tank / 1 healer / 3 DPS) |
   | 10-man heroic | 0.45 | 0.40 | 0.40 | 5 players |
   | 20-man | 0.30 | 0.40 | 0.40 | 5 players |
   | 25-man normal | 0.20 | 0.30 | 0.30 | 5 players |
   | 25-man heroic | 0.18 | 0.27 | 0.27 | 5 players |
   | 40-man | 0.15 | 0.25 | 0.25 | 5 players |

   `ContentScaling.MapOverrides` replaces these for single maps or map + difficulty pairs.
2. **Raid size cap.** A group with more than `ContentScaling.RaidSizeCap` (5) members cannot enter a
   raid. Set the core option `Instance.IgnoreRaid = 1` so a normal party can enter raids.
3. **Global timed reset.** Every 4 hours (00:00, 04:00, ... UTC) every dungeon and raid instance is
   reset. Players get warnings at 15, 5 and 1 minutes. An instance with players inside skips the tick
   and resets once it is empty, at most 60 minutes later, with a 10-minute warning before that
   deadline. The client's "Reset all instances" button is refused. The first kill in any instance
   binds everyone inside permanently, so changing difficulty or group members cannot give a fresh
   instance either.

4. **Revival haste.** A player who comes back to life inside a dungeon or raid more than 40 yards from
   their corpse (the ghost run: the core resurrects a ghost at the instance entrance) gets Spirit's Haste,
   spell 100103: +150% run speed for 60 s. It ends on entering combat and on leaving the instance. The
   spell row is in `data/sql/updates/pending_db_world/rev_1797806113644073826.sql`; the client patch
   (`apps/client-patch`) ships its icon and tooltip.

## How it works

| Part | Hook | Notes |
|---|---|---|
| Health | `AllCreatureScript::OnCreatureSelectLevel` | Fires at the end of `Creature::SelectLevel()`, which the core runs on spawn and on every respawn, right after it sets health from the template. The module scales create health, the `UNIT_MOD_HEALTH` base value, max health and current health. Evade (`SetFullHealth`), respawn and later stat recalculations keep the scaled value, and the factor never compounds. |
| Guardian health | `AllCreatureScript::OnCreatureAddWorld` | NPC-summoned guardians: `Guardian::InitStats` → `InitStatsForLevel` runs after `SelectLevel` and sets create health again. The module re-scales once when the guardian enters the world, but only if create health differs from the value it last set (stored in the creature's `CustomData`), so it never compounds. |
| Damage | `UnitScript::ModifyMeleeDamage`, `ModifySpellDamageTaken`, `ModifyPeriodicDamageAurasTick` | Creature spells use fixed spell base points, not the creature's weapon damage, so scaling base damage at spawn would miss spells. The hooks cover melee, direct spells and DoTs in one place. A DoT whose caster has despawned (no attacker) on a player-side target uses the map's spell multiplier. |
| NPC heals | `UnitScript::ModifyHealReceived` | Heals from a scaled NPC to a scaled NPC use the health multiplier. |
| Percent effects | all damage / heal hooks | Not multiplied: the core computes them from the target's max health (already scaled for NPCs) before the hooks, so the multiplier would apply twice. Detected from the spell's effects: `SPELL_AURA_PERIODIC_DAMAGE_PERCENT` (damage); `SPELL_EFFECT_HEAL_PCT`, `SPELL_EFFECT_HEAL_MAX_HEALTH`, `SPELL_AURA_OBS_MOD_HEALTH` and the heal part of `SPELL_EFFECT_HEALTH_LEECH` / `SPELL_AURA_PERIODIC_LEECH` (heals; the leech damage is already scaled). Scripted percent spells go in `ContentScaling.NeverScaleSpells`. |
| Raid cap | `PlayerScript::OnPlayerCanEnterMap` | Called by `MapMgr::PlayerCannotEnter` before the instance is created or entered. |
| Manual reset off | `ServerScript::CanPacketReceive` | Drops `CMSG_RESET_INSTANCES`. |
| First-kill binds | `UnitScript::OnUnitDeath` | On a player-side kill in a dungeon or raid, calls `InstanceMap::PermBindAllPlayers()` unless the save is already non-resettable and every non-GM player inside is permanently bound. See "Closing early resets" below. |
| Timed reset | `WorldScript::OnStartup` / `OnUpdate` | See below. |
| Revival haste | `PlayerScript::OnPlayerResurrect`, `OnPlayerEnterCombat`, `OnPlayerMapChanged` | In `mod_content_scaling_revival_haste.cpp`. `OnPlayerResurrect` runs at the end of `Player::ResurrectPlayer`, while the corpse location is still set. The buff is cast triggered. The instance id it was given in is kept in the player's `CustomData`; arriving on another map or instance removes it, a relog in the same instance keeps it. |

### Who is scaled

Scaled: every creature in a dungeon or raid map, including adds that a boss summons and quest or
escort NPCs.

Not scaled:

- player pets, guardians, totems and minions
- charmed or player-controlled units
- player-ridden vehicles: vehicles with spell click, and vehicles a player summoned (Oculus and Eye of
  Eternity drakes have no spell click)
- entries listed in `ContentScaling.ExcludeEntries` (default: the Oculus and Eye of Eternity drakes)

Which multiplier applies to damage:

| Attacker | Target | Multiplier |
|---|---|---|
| scaled NPC | player side (players, their pets, charmed units) | melee or spell multiplier |
| scaled NPC | scaled NPC | health multiplier, so NPC-vs-NPC fights keep stock proportions |
| anything else | anything | stock damage |

### Timed reset

The core's own global reset (`InstanceSaveMgr`) cannot do 4 hours without a core change. It rounds
the period down to whole days (`period = resetTime * Rate.InstanceResetTime / DAY * DAY`, minimum one
day). It does not cover normal 5-mans (their `MapDifficulty.resetTime` is 0). Its reset functions are
private.

So the module runs its own wall-clock timer and resets with public core calls, the same pair that
`Player::ResetInstances` uses:

1. It reads all instance ids from the character DB `instance` table. `InstanceSaveMgr` holds the same
   saves in memory but has no public iterator.
2. Instances with non-GM players inside are deferred: they reset as soon as they are empty, checked
   every second, or at the grace deadline (`GraceMinutes`, 60). Players still inside get the client
   warning `GraceWarningMinutes` (10) before the deadline. GMs never delay a reset.
3. To reset an instance, it calls `InstanceMap::Reset(INSTANCE_RESET_GLOBAL)` if the map is
   loaded. This moves the players out and discards the map when it unloads.
4. It calls `InstanceSaveMgr::DeleteInstanceSavedData` and `InstanceSaveMgr::UnbindAllFor`. This
   removes every bind, perm and temporary, online and offline.
5. It refreshes the raid-info panel of online players.
6. If players are still inside the discarded map (the teleport out is processed later), the module
   keeps tracking it and repeats the teleport every 30 seconds until it is empty.

The instance list is read with a raw `SELECT id FROM instance` query: `CharacterDatabase` has no
prepared statement for it, and a module cannot add one without a core change. It runs once per tick.

### Closing early resets

Before any boss dies, the core still lets a group reset an instance in two ways that the dropped
`CMSG_RESET_INSTANCES` does not cover:

- **Difficulty change** (`MiscHandler.cpp`, `INSTANCE_RESET_CHANGE_DIFFICULTY`) resets every save of
  the old difficulty whose `InstanceSave::CanReset()` is true.
- **Group join / leave** (`Group.cpp`, `PlayerMisc.cpp`, `INSTANCE_RESET_GROUP_JOIN` / `_LEAVE`) drops
  every temporary bind.

`ContentScaling.Reset.BindOnFirstKill` closes both: the first player-side kill in any dungeon or raid
calls `InstanceMap::PermBindAllPlayers()`. A permanent bind sets `CanReset()` to false and is not
dropped by group changes. Later kills bind anyone who entered unbound since; group members who join a
started instance also get the core's 60-second bind prompt. Binding on entry was rejected: a player who
zones into the wrong copy or difficulty by mistake would be locked out of it for up to 4 hours. Before
the first kill there is nothing worth resetting.

Before the tick, warnings go out as a server-wide message. With `GraceMinutes = 0`, players inside an
instance also get `InstanceMap::SendResetWarnings`, the client's own "instance will reset in N
minutes" message. With grace on, that message is used only before the grace deadline.

The time of the last reset is stored in the character DB `worldstates` row 100001. If the server was
down when a reset was due, that reset runs once at startup.

The core's daily heroic and weekly raid resets still run. They only add resets, so they cannot break
the 4-hour cycle.

## Configuration

Copy `conf/mod_content_scaling.conf.dist` to `mod_content_scaling.conf`. Every option is documented
there. Required core setting: `Instance.IgnoreRaid = 1` (5-player parties enter raids).

## Known limits

- **Scripted encounters that set health themselves** (shared-health bosses, scripts that call
  `SetMaxHealth`, encounters that compare health to fixed numbers) are not covered by the health
  multiplier. If one breaks, add its entry to `ContentScaling.ExcludeEntries` or add a map override.
- **Percentage-of-max-health spells** are detected per spell, not per effect. A spell that mixes a
  percent effect with a flat one (rare) is left unscaled for both. Scripted spells that compute a
  percent themselves are not detected: list them in `ContentScaling.NeverScaleSpells`.
- **Extended raid lockouts are wiped** by the 4-hour reset: `UnbindAllFor` removes extended binds too.
- **First boot with the module resets every existing lockout.** The stored last-reset time starts at
  0, so the startup catch-up reset runs once for all instances.
- **Normal-mode permanent binds affect the dungeon finder.** LFG does not show a normal 5-man bind as
  a lock, so a bound player can be matched into another copy of the same dungeon and then cannot enter
  it until the next global reset.
- **The raid cap counts offline members.** `Group::GetMembersCount()` counts the whole roster, so a
  6-member group with one member offline is still refused.
- **Instances created just before a tick** may not be in the `instance` table yet (rows are written
  asynchronously) and then reset at the next tick.
- **Mechanics** written for 10 or 25 players (tank swaps, split-raid phases, soaks) are not changed by
  numbers. They need per-encounter work.
- **Client lockout timers**: the raid-info panel shows the core's reset time for a save (3 days for
  normal 5-mans, daily or weekly for heroic and raid). The real reset is the 4-hour cycle, which the
  warnings announce.
- **Config reload** (`.reload config`) rewrites the multiplier tables while map threads may be reading
  them. Reload during quiet times, or restart.
- **"Empty" includes a corpse run.** A group that wipes and releases leaves the map. If that happens
  during the grace window, the instance resets before they run back.
- The reset is server-local. It does not handle the optional ToCloud9 cross-realm sidecar.
