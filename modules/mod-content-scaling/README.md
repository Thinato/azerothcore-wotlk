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
   deadline. The client's "Reset all instances" button is refused. Normal 5-man boss kills bind the
   group, as heroic dungeons and raids already do, so changing group members cannot give a fresh
   instance either.

## How it works

| Part | Hook | Notes |
|---|---|---|
| Health | `AllCreatureScript::OnCreatureSelectLevel` | Fires at the end of `Creature::SelectLevel()`, which the core runs on spawn and on every respawn, right after it sets health from the template. The module scales create health, the `UNIT_MOD_HEALTH` base value, max health and current health. Evade (`SetFullHealth`), respawn and later stat recalculations keep the scaled value, and the factor never compounds. |
| Damage | `UnitScript::ModifyMeleeDamage`, `ModifySpellDamageTaken`, `ModifyPeriodicDamageAurasTick` | Creature spells use fixed spell base points, not the creature's weapon damage, so scaling base damage at spawn would miss spells. The hooks cover melee, direct spells and DoTs in one place. |
| NPC heals | `UnitScript::ModifyHealReceived` | Heals from a scaled NPC to a scaled NPC use the health multiplier. |
| Raid cap | `PlayerScript::OnPlayerCanEnterMap` | Called by `MapMgr::PlayerCannotEnter` before the instance is created or entered. |
| Manual reset off | `ServerScript::CanPacketReceive` | Drops `CMSG_RESET_INSTANCES`. |
| Normal-mode binds | `UnitScript::OnUnitDeath` | Calls `InstanceMap::PermBindAllPlayers()` for boss kills (`CREATURE_FLAG_EXTRA_INSTANCE_BIND` or dungeon boss) in normal 5-mans. |
| Timed reset | `WorldScript::OnStartup` / `OnUpdate` | See below. |

### Who is scaled

Scaled: every creature in a dungeon or raid map, including adds that a boss summons and quest or
escort NPCs.

Not scaled:

- player pets, guardians, totems and minions
- charmed or player-controlled units
- player-ridden vehicles (vehicles with spell click)
- entries listed in `ContentScaling.ExcludeEntries`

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
2. Instances with players inside are deferred: they reset as soon as they are empty, checked every
   second, or at the grace deadline (`GraceMinutes`, 60). Players still inside get the client
   warning `GraceWarningMinutes` (10) before the deadline.
3. To reset an instance, it calls `InstanceMap::Reset(INSTANCE_RESET_GLOBAL)` if the map is
   loaded. This moves the players out and discards the map when it unloads.
4. It calls `InstanceSaveMgr::DeleteInstanceSavedData` and `InstanceSaveMgr::UnbindAllFor`. This
   removes every bind, perm and temporary, online and offline.
5. It refreshes the raid-info panel of online players.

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
- **Percentage-of-max-health damage** from creatures (for example "deals 10% of max health") is also
  multiplied by the spell multiplier.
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
