# mod-profession-xp

Crafting and gathering award character XP; mob-kill XP is scaled down. Part of the profession-server
design — see `design/02-progression-and-slots.md` section 2 for the balance rationale and numbers.

## What it does

| Source | Hook (this tree) | Fires |
|---|---|---|
| Crafting | `OnPlayerUpdateCraftingSkill` (`Player::UpdateCraftSkill`) | Once per successful craft, every color incl. gray, before the skill-up roll. Create-item (once per cast, not per item in the stack or extra-item proc), enchant, vellum scroll, smelting, disenchant. Not limited to self-cast: enchanting another player's item (trade window) and disenchanting also pay the caster. Only skill points above the character's high-water mark pay (see below). |
| Gathering | `OnPlayerUpdateGatheringSkill` (`Player::UpdateGatherSkill`) | Once per node until it respawns (core skill-up list), once per skinned corpse. Filtered to `Gathering.Skills` (drops lockpicking / prospecting / milling). |
| Fishing | `OnPlayerUpdateFishingSkill` (`GameObject::Use`) | Every in-time bobber click; XP only on a real catch. Off by default. Always returns `true`. |
| Kill XP | `OnPlayerGiveXP` with `XPSOURCE_KILL` | Every kill-XP grant (solo and group). Quest / explore / BG untouched. |

Crafting is limited to skill lines of category Profession or Secondary (Cooking, First Aid), so class
abilities that create items (conjured food, healthstones) never pay XP. Abilities without trivial ranks
(profession rank spells, Prospecting, Milling) are skipped. Secondary professions cost no profession
slot, so their crafting XP is multiplied by `Secondary.Ratio` (0.35).

## Each skill point pays once (high-water mark)

Per character and skill line the module stores the highest skill value ever reached (raised on every
skill-up, on each craft/gather, and seeded at login for characters that predate it). Crafting,
gathering and fishing pay only while the current value is `>=` that mark. Unlearning a profession
and relearning it therefore pays nothing until the skill climbs back past its old peak — no
unlearn/relearn XP farming (including the slot refund from `mod-profession-slots`).

The mark lives in the core Player settings store (`character_settings`, source `mod-profession-xp`,
index = skill line id): loaded with the character, saved in the same transaction as its skills, and
deleted with it. No module SQL is needed, but **`EnablePlayerSettings = 1` is required in
`worldserver.conf`**. With it off the mark cannot persist across relogs, so the module fails closed:
crafting/gathering/fishing XP is disabled and an error is logged at startup (the kill cut still works).

## Formula

```
xp = Fraction * XPForLevel(Leff) * LevelsPerSkillPoint(refSkill) * ColorMult

refSkill   recipe: TrivialSkillLineRankLow (yellow threshold); node: RedLevel + 25 (yellow threshold)
Leff       min(SkillToLevel(refSkill), playerLevel), clamped to [1, MaxPlayerLevel - 1]
ColorMult  orange 1.0 / yellow 0.75 / green 0.25 / gray 0 (same thresholds as the core's roll);
           at the skill's current max (rank or absolute cap) capped to CappedSkillMultiplier (0)
Fraction   Crafting.Fraction (0.15); gathering * Gathering.Ratio (0.5); fishing * Fishing.Ratio (0.25)
```

Because `ColorMult` equals the core's skill-up chance per color, expected XP per **skill point** is
the same for any color. So leveling a profession from skill A to B pays about `Fraction` of the XP of
the character levels A..B map to — no matter whether the player crafts oranges or greens — and once
the skill can no longer rise, XP stops. Total XP from a profession is bounded; cheap low recipes pay
low-level amounts (their `Leff` is low) and go gray.

## Install

Drop the folder in `modules/`, re-run CMake, build. Copy `conf/mod_profession_xp.conf.dist` to
`mod_profession_xp.conf` in the server's config dir (modules dir). All knobs are documented there.

Set `EnablePlayerSettings = 1` in `worldserver.conf` (see above). Leave `Rate.XP.Kill = 1` there and
tune `ProfessionXP.Kill.Multiplier` instead (they multiply), so the kill cut is versioned with this
module.

## Known limits

- A spell with two create-item effects would award twice (core calls `UpdateCraftSkill` per effect).
  No stock trade-skill recipe is known to do this.
- Kill multiplier also reduces pet XP (core reuses the same value).
- Leveling a profession ahead of character level is front-loaded: pays current-level XP per point
  (less in total than leveling it in band). Bounded by trainer rank caps + `CappedSkillMultiplier`.
- Recruit-a-Friend: profession XP goes through `Player::GiveXP`, so a RaF-linked pair near each other
  gets the core's 3x bonus on it, exactly like kill XP. Known and accepted (RaF is off unless used).
- `SkillChance.MiningSteps` / `SkinningSteps` (worldserver) should stay 0. If set, gathering XP mirrors
  the core's halving so XP per point holds, but those skills level far slower.
- Smelting is a crafting ability of Mining, so a miner earns crafting XP for smelting skill-ups and
  gathering XP for node skill-ups.
