# mod-item-enhancements

Tiered item enhancements applied with crafted upgrade kits. Design: `design/features/item-enhancements.md`
(ladder, stat curve) and `design/features/upgrade-kits.md` (kit lines, tiers, targeting, costs).

## Using a kit

Right-click a kit, then click the item to enhance (bags or equipped). The kit casts spell **47101**
(Blizzard test spell "Test Riding Crop Enchant": 4 s cast, any-item target, its enchant 3288 has no
effects, no item uses it). **Spell 47101 and enchant 3288 are reserved for kits**: never give them to
another item or script. `spell_item_enhancement_kit` (bound in `spell_script_names`) checks the
target when the cast starts and again when it finishes, then cancels the enchant effect and raises the
item's step by one. Every application succeeds; there is no RNG.

| Step | Label | Stats | Weapon damage | Armor / block | Costs |
|---|---|---|---|---|---|
| 1 / 2 | Superior / Superior+ | +5 / +10 % | +3 / +5 % | +3 / +5 % | 1 regular kit each |
| 3 / 4 | Masterful / Masterful+ | +16 / +22 % | +8 / +11 % | +8 / +11 % | 2 regular kits each |
| 5 / 6 | Godly / Godly+ | +26 / +32 % | +15 / +19 % | +13 / +16 % | 1 Godly Catalyst each |
| 7 / 8 | Mythical / Mythical+ | +40 / +48 % | +24 / +30 % | +20 / +24 % | 1 Mythical Catalyst each |

Balance target: solo heroic dungeons at Masterful+, not solo raids at Mythical+. Weapon damage and
armor get about half the stat curve (damage also multiplies every stat bonus; armor must stay clear of
the 75 % reduction cap). Enhancements apply in PvP too (owner decision for now).

Checks, in order (failures print a chat line and a red cast error):

1. The target belongs to the caster (not a trade-window item).
2. Global exclusions: only weapons and armor; no shirt, tabard, fishing pole, misc weapon, heirloom,
   scaling-stat item, or item with nothing to scale (no stat, armor, block, damage, random property
   or random suffix).
3. Engineering-only gear (`RequiredSkill = 202`) takes only Tinker kits.
4. The kit line accepts the item's class / subclass / inventory type (`IsLineTarget`). Mail takes
   Plating or Tanning. Joinery refuses anything that stacks.
5. Regular kits: next step must be 1-4, and the kit tier must be at least the item's tier (first tier
   whose RequiredLevel and ItemLevel ceilings the item fits under).
6. Catalysts: next step 5-6 (Godly) or 7-8 (Mythical), the item must be an expansion-endgame item and
   the catalyst's expansion must be the same or later. Endgame: Classic RequiredLevel 60 with ItemLevel
   <= 92; TBC RequiredLevel 70 with ItemLevel 100-164; WotLK RequiredLevel 80. Northrend leveling gear
   (RequiredLevel 70-79 above ItemLevel 164) is not eligible.
7. Enough kits of the same entry in the bags (2 for steps 3-4). The cast takes one kit through the
   item's spell charge; the script takes the second one without touching the cast item's last charge.

## Stats

No enchant or gem slot is used, so enhancements stack with enchants, temporary enchants and gems.
The bonus is added while the core applies item mods:

| Part | Hook | Notes |
|---|---|---|
| Item stats | `OnPlayerApplyItemModsBefore` | Every positive stat value, rounded, at least the step's floor |
| Random property / suffix stats | `OnPlayerApplyEnchantmentItemModsBefore` | Stat effects in `PROP_ENCHANTMENT_SLOT_0-4`, recorded per equipment slot, enchant slot and stat |
| Weapon damage | `OnPlayerApplyWeaponDamage` | Min/max damage x (1 + `WeaponDamagePercents`). Removal resets damage, nothing to undo |
| Armor, shield block | `OnPlayerCustomScalingStatValueBefore` | `ArmorPercents`; core's armor base and modifier type; a per-slot flag skips the repeat call for weapon slots |

Floor: a positive value gains at least `MinGainPerStat x 1, 1, 2, 2, 3, 3, 4, 4` (steps 1-8), but
never more than its own value, so every step adds something on low-level gear.

What was added to each equipment slot is recorded on the player (`Player::CustomData`), and the removal
subtracts exactly that. A step change on a worn item re-applies its mods (`_ApplyItemMods` off / on, as
the core does for durability). It survives relog, unequip/equip, trade, mail and the auction house
because the step is keyed by the item guid.

Not scaled: resistances (also random "of ... Resistance" suffixes), druid feral attack power from
weapon DPS, item spells (on-use / on-equip, also random properties that work through an equip spell),
scaling-stat (heirloom) items.

Known quirk (accepted): disarm (and the feral-form weapon swap) runs the core's weapon-damage removal
for the slot, which also fires the armor hook, so the **enhancement** armor / block bonus of a disarmed
weapon or shield is gone until the disarm ends. The item's base armor stays; nothing is left behind.

## Data

| Table | DB | Use |
|---|---|---|
| `custom_upgrade_kit` | world | kit entry -> line (0-7), tier (1-11), kind (0 regular, 1 Godly, 2 Mythical) |
| `custom_item_enhancement` | characters | item guid -> step, last kit line / tier, character that applied it (the GM for `.enhance set`) |

Both are loaded at world init (`OnBeforeWorldInitialized`), before the realm accepts logins. Rows whose
item no longer exists are deleted first, so an item guid reused after a restart never inherits an old
step.

Writes: a step change is committed in **one transaction with the owner's inventory and gold**
(`SaveInventoryAndGoldToDB`). For a kit this happens in `AfterCast`, after the core took the cast
item's charge, so a crash can neither keep the kits nor lose the step. `Player::DestroyItem`
(`AllItemScript::CanItemRemove`) only drops the cache entry: the item's own deletion is saved later,
so the row stays until the startup sweep (item guids are never reused while the server runs).

SQL: `data/sql/updates/pending_db_characters/rev_1797531315913593538.sql` (table) and
`data/sql/updates/pending_db_world/rev_1797531391669389029.sql` (catalog, kits, recipes).

## Commands

| Command | Level | Effect |
|---|---|---|
| `.enhance info` | player | Lists the step of each enhanced item equipped or in the backpack / bags (GMs: of the selected player) |
| `.enhance set <slot 0-18> <step 0-8>` | GM | Sets the step of an equipped item, ignoring kit rules (testing); `applied_by` = the GM |

## Config

See `conf/mod_item_enhancements.conf.dist`: `ItemEnhancements.Enable`, `ItemEnhancements.StepPercents`,
`ItemEnhancements.WeaponDamagePercents`, `ItemEnhancements.ArmorPercents`, `ItemEnhancements.MinGainPerStat`.

## Not done yet

- Client tag under the item name (AddOn tooltip hook; the module does not send the step to the client yet).
- Catalyst items and recipes (the module already handles kind 1 / 2 rows in `custom_upgrade_kit`).
- Kits T6-T11, Joinery recipes (needs the Woodworking skill line), Engineering consumable kits.
- Client patch: recipe spells 101000+ in Spell.dbc / SkillLineAbility.dbc; optionally rename spell 47101
  and enchant 3288 so the cast bar and the "replace enchant?" prompt read "Upgrade Kit".
