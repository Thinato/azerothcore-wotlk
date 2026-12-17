# Server Config (worldserver.conf overrides)

The `worldserver.conf` values this server needs. Keys are from
`src/server/apps/worldserver/worldserver.conf.dist`; apply them in the live `worldserver.conf`
(not tracked in git).

| Key | Value | Default | Why |
|---|---|---|---|
| `CharacterCreating.Disabled.ClassMask` | `32` | `0` | Disables **Death Knight** creation. Mask is `1 << (class_id - 1)`; Death Knight is class 6, so `1 << 5 = 32`. (To also disable other classes, add their bits, e.g. DK + Warlock = `32 + 256 = 288`.) |
| `MaxPrimaryTradeSkill` | see `modules/mod-profession-slots/README.md` | `2` | Engine-side ceiling on primary professions. The slot module (unlocks by level) documents the value it needs; this must be at least that high. |
| `Rate.XP.Kill` | see `modules/mod-profession-xp/README.md` | `1` | Kill XP scaling is handled by mod-profession-xp so crafting/gathering can be a real leveling path. Set the base rate as that module documents rather than tuning it here independently. |
| `SkillGain.Gathering` | `1` | `1` | Leave at default for now. Skill range is 1-1000 on this server, so raising it would trivialise the long gathering bands; revisit only if playtests feel grindy. |
| `SkillChance.MiningSteps` | `0` | `0` | Keep disabled: mining success chance does not decay with skill, consistent with veins being a reliable (but respawn-limited) source. |
| `Rate.Skill.Discovery` | `1` | `1` | Default; recipe discovery is not part of the design. |

## Notes

- Gathering node respawn is **not** a config setting; it is data. See the migration
  `data/sql/updates/pending_db_world/rev_1786467768969355001.sql` (timers halved, floor 60s).
- Re-check this table whenever a module (profession slots, profession XP) changes its documented values.

## Player settings (required by mod-profession-xp)

| Key | Value | Why |
|---|---|---|
| `EnablePlayerSettings` | `1` | mod-profession-xp stores per-skill high-water marks (anti unlearn/relearn XP farming) in `character_settings`. With `0` the module disables profession XP and logs an error. |

## Instances (required by mod-content-scaling)

| Key | Value | Why |
|---|---|---|
| `Instance.IgnoreRaid` | `1` | Lets a plain 5-player party enter raids (raid cap 5 is enforced by mod-content-scaling). |
