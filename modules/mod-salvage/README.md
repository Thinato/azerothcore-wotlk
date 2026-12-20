# mod-salvage

Crafting professions break weapons and armor down into tier materials. Design: `design/features/salvage.md`
(rules, yield table, anti-exploit, why a dummy spell).

## Spells

| Spell | Name | Profession | Takes |
|---|---|---|---|
| 105000 | Salvage Metal | Blacksmithing | metal melee weapons, mail, plate, shields |
| 105001 | Salvage Leather | Leatherworking | leather, mail |
| 105002 | Salvage Cloth | Tailoring | cloth, cloaks |
| 105003 | Salvage Parts | Engineering | guns, crossbows, Engineering gear (only this spell) |

Learned with the profession (`skilllineability_dbc` `AcquireMethod` 1, rank 1; existing characters get it at
their next login). Each is a 2 s cast, `SPELL_EFFECT_DUMMY` without implicit target, `Targets` =
`TARGET_FLAG_ITEM`, bound to `spell_salvage` in `spell_script_names`. No core effect logic runs and nothing calls
`UpdateCraftSkill`, so salvage gives no skill-ups and no crafting XP.

## Checks (OnCheckCast, again when the cast finishes and once more on hit, always before the roll)

1. Item selected, owned by the caster, in the bags (not equipped, not bank), not in the trade window, not a
   stack (count 1).
2. Weapon or armor, not shirt / tabard / fishing pole / misc weapon / heirloom / scaling / statless (same as
   `mod-item-enhancements`), quality Common to Epic, not conjured / timed / quest (bonding 4 or 5, starts a
   quest) / refundable.
3. Engineering gear (`RequiredSkill` 202) only with Salvage Parts; the item matches the spell's materials.
4. Not sold by a vendor: for money always (`npc_vendor` / `game_event_npc_vendor`, `ExtendedCost` 0), for
   tokens too with `Salvage.ExcludeTokenVendorItems` (default on).
5. Not a reward of a repeatable / daily / weekly / monthly quest (`Salvage.ExcludeRepeatableQuestRewards`,
   default on).
6. Base profession skill (`GetPureSkillValue`) >= the tier's minimum (`Salvage.TierMinSkill`).
7. Crafted (signed, or created by any profession recipe): count capped at `Salvage.Crafted.ReturnRatio` x the
   recipe's main reagent count, rounded down, no rare; refused if the cap is 0.
8. Worst-case bag space: every listed material of the tier at the maximum count, plus one slot when a rare
   can drop; the salvaged item's own slot counts as free.

Every refusal prints a chat line and a red cast error (bag space: the client's "Inventory is full."); the item
is never touched. Nothing is rolled before all checks pass, so recasting cannot fish for a better roll.

## Yield

Tier = `RequiredLevel` band: 1–15, 16–30, 31–40, 41–50, 51–60, 61–70, 71+. Items without a level requirement
use `ItemLevel`: up to 65 by the same bands (at most T5), 66–115 T6, above T7.
Base count by quality (`Salvage.Count.*`) + `Salvage.LargeItemBonus` for 2H / chest / robe / legs. Materials per
profession and tier are `BASE_MATERIALS` in `src/mod_salvage.cpp` (two entries = 50/50 per unit). Rare roll
(`Salvage.RareChance.*`) on the crate's `GroupId` 1 pool: Miner's crate for Metal and Parts, Skinner's for
Leather, Tailor's for Cloth.

## On hit

Re-check (above) → roll outputs → destroy the item (`mod-item-enhancements` drops its step through
`CanItemRemove`) → re-resolve the spell's targets so it holds no pointer to the freed item → store what fits →
one transaction: `SaveInventoryAndGoldToDB` + Postmaster mail (`MailDraft::SendMailTo(trans, ...)`) of anything
that did not fit (only a bag-type corner case can get there) → chat summary. Once rolled, nothing is refused.

## Loaded at world init (restart required)

Money- and token-vendor item sets, rewards of repeatable / daily / weekly / monthly quests, crafted gear → main
reagent count (every profession spell with `SPELL_EFFECT_CREATE_ITEM` / `CREATE_ITEM_2` of a weapon / armor;
largest reagent count that a vendor does not sell for money; the smallest over its recipes), crate rare pools.
These caches are **not** refreshed by `.reload` commands: restart the worldserver after changing vendors,
quests, recipes or crate loot. Log line: `mod-salvage: excluded N money-vendor, N token-vendor and N
repeatable-quest items; N craftable gear entries capped.`

## Config

`conf/mod_salvage.conf.dist`: `Salvage.Enable`, `Salvage.<Profession>.Enable`, `Salvage.Count.<Quality>`,
`Salvage.LargeItemBonus`, `Salvage.RareChance.<Quality>`, `Salvage.Crafted.ReturnRatio`,
`Salvage.Crafted.MatchRecipeProducts`, `Salvage.ExcludeTokenVendorItems`, `Salvage.ExcludeRepeatableQuestRewards`,
`Salvage.TierMinSkill`. List options allow spaces; a malformed list logs an error and uses its default.

## Data

SQL: `data/sql/updates/pending_db_world/rev_1797730027976021173.sql` (`spell_dbc`, `skilllineability_dbc`,
`spell_script_names`). Client: `apps/client-patch/build_client_patch.py --install` ships the spells.

## Not done yet

- Woodworking, Jewelcrafting and Inscription salvage (no item classes for them here yet).
- In-game check that the client opens the item cursor for the dummy spell (expected, as for Disenchant's
  `Targets` mask).
