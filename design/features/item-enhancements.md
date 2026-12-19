# Feature: Tiered Item Enhancements

- **Tier:** 🟡 Server + 🔴 Client
- **Status:** 🚧 Server side implemented (`modules/mod-item-enhancements`), client tag pending
- **Depends on:** crafting economy (kits are crafted — see [upgrade-kits.md](upgrade-kits.md)); enhancement module
- **Related:** [upgrade-kits.md](upgrade-kits.md) (kit catalog & costs)

## Goal
Players improve gear beyond its base stats by applying **upgrade kits**. Each application is **always
successful** (no RNG), adds stats, and advances a visible **enhancement tier** shown as a **colored tag
under the item name**. Target power fantasy: strong enough to **solo heroic dungeons**.

## Display: a colored tag under the item name 🔴
- **Not** appended to the item name. A **colored sub-name tag**, exactly like the green **"Heroic"**
  text under heroic gear — e.g. a **"Masterful"** tag in its tier color.
- The tag **encodes how many enhancements are applied** via a base/`+` pattern (see ladder), so players
  read their progress at a glance.
- Per-tier tag colors — **decided:** Superior green → Masterful blue → Godly purple → Mythical orange
  (the `+` variants use the same color).
- **Technical:** the native "Heroic" tag is a hardcoded client flag; a custom "Masterful" colored line
  is **client work** — rendered from the item's enhancement data via the client patch / custom-AddOn
  tooltip hook. 🔴

## No RNG — upgrades never fail
Every kit application **succeeds**. No failure, no downgrade, no item destruction. Upgrading is fully
deterministic — the cost is the (deliberately non-cheap) kit itself, not risk.

## Tier ladder
Regular kits carry gear through the base tiers; the `+` suffix exposes the exact count.

| Enhancements | Label | Source | Stats | Weapon damage | Armor / block |
|---|---|---|---|---|---|
| 0 | (base) | — | none | none | none |
| 1 | Superior | regular kit | +5% | +3% | +3% |
| 2 | Superior+ | regular kit | +10% | +5% | +5% |
| 3 | Masterful | regular kit | +16% | +8% | +8% |
| 4 | Masterful+ | regular kit | +22% | +11% | +11% |
| 5 | Godly | **rare materials** | +26% | +15% | +13% |
| 6 | Godly+ | **rare materials** | +32% | +19% | +16% |
| 7 | Mythical | **rare materials** | +40% | +24% | +20% |
| 8 | Mythical+ | **rare materials** | +48% | +30% | +24% |

All values are **cumulative** bonuses to the item's own values: stats (primary/secondary, incl. random
property/suffix stats), weapon damage, armor and shield block value. Weapon damage and armor get about
half the stat curve: damage multiplies every other offensive bonus, and armor must stay clear of the
75% reduction cap. The top of the curve is flattened so Godly/Mythical is a chase, not a power spike.
**Balance target:** solo heroic dungeons at **Masterful+**; Mythical+ must not make raids soloable.
Launch values, tune in playtest (config `StepPercents`, `WeaponDamagePercents`, `ArmorPercents`).

**PvP:** enhancements apply in PvP too. **Owner decision (for now)** — revisit if enhanced gear
dominates battlegrounds/arenas.

- **Superior / Masterful (+)** are reachable with regular profession upgrade kits.
- **Godly / Mythical (+)** are a separate, harder track requiring **rare materials** (raid/dungeon mats,
  rare gathers) — *not* regular kits. The true endgame chase. Detailed in
  [upgrade-kits.md](upgrade-kits.md).

## Four coexisting item systems (different slots, all stack)
An item can carry **all** of these at once — they occupy different slots and **combine** for big power
(intended, so players can solo heroics):

1. **Enhancements** — this system (tier + stats).
2. **Enchantments** — existing (permanent enchant slot).
3. **Temporary enhancements** — existing (poison, sharpening stone, etc.; temp slot).
4. **Enchantment enhancements** — **LOW PRIORITY, deferred**: boost an existing enchant's values
   (e.g. Crusader 75–125 HP / 100 str → 85–135 HP / 110 str). Lots of tuning; designed later.

Enhancements must **not** consume the player's enchant or gem slots.

## Storage & stat application — decision: MODULE + side table 🟡
(You left this call to me.) Chosen approach and why:
- A **module** stores the per-item enhancement **count** in a **side table keyed by item GUID** and
  **applies the stat bump itself on equip**, rather than burning a native enchant slot.
- **Why module over enchant-slots:** enhancements must coexist with permanent enchant + temp enchant +
  gems + the future enchant-enhancement system. A side table sidesteps *all* slot contention and
  cleanly holds the tier counter that drives the label.
- **Evaluate existing AzerothCore item-upgrade modules** as a base before building from scratch.
- The client tag reads from the module's data (via AddOn/patch).

## Kits by profession (by crafted-gear material)
Each profession's kit enhances the gear that profession **crafts**:

| Profession | Enhances |
|---|---|
| Blacksmithing | Mail + Plate armor (Plating kits); metal melee weapons (Honing kits) |
| Tailoring | Cloth armor, incl. all cloaks |
| Leatherworking | Leather + Mail armor (mail takes BS **or** LW kits) |
| Woodworking | Staves, Shields, Bucklers, bows, crossbows, wands, thrown — **not ammo/arrows** |
| Engineering | Guns, Engineering Goggles, Grenades/Bombs, Target Dummies |
| Jewelcrafting | Necks, rings, trinkets |
| Inscription | Held-in-off-hand items (tomes), relics |

- ~~Other professions (e.g. Jewelcrafting rings/trinkets) — TBD.~~ **Decided:** JC and Inscription get
  kit lines, BS gets a weapon line, mail is shared by BS and LW, so every gear slot except shirt/tabard
  has a kit. Exact subclass rules in [upgrade-kits.md](upgrade-kits.md).
- **Full kit catalog + costs live in [upgrade-kits.md](upgrade-kits.md).** Illustrative low-tier costs:
  BS *Copper Plating Kit* = 12 Copper Bars · LW *Light Tanning Kit* = 12 Light Leather ·
  Tailoring *Linen Stitching Kit* = 12 Bolt of Linen Cloth (renamed from "… Upgrade Kit").

## Binding
Enhancing (like enchanting/gemming) does **not** change bind state — BoE stays BoE, BoP stays BoP.

## Implementation (server) 🟡
Module `modules/mod-item-enhancements` (README there has the details).
- **Applying:** a kit casts Blizzard test spell **47101** (4 s cast, any-item target, enchant 3288 has no
  effects, unused). The spell script checks the target, cancels the enchant and raises the step by one.
  The client already knows this spell, so kits work without a client patch. **Spell 47101 and enchant
  3288 are reserved for kits** — never reuse them for anything else.
- **Storage:** `characters.custom_item_enhancement` (item guid → step, last kit line/tier, who applied
  it — the GM for `.enhance set`). Cached at world init after deleting rows whose item no longer exists
  (a reused guid never inherits a step). Every step change is committed in one transaction with the
  owner's inventory and gold, so a crash can neither dupe kits nor lose a step. A destroyed item only
  leaves the cache; its row goes with the startup sweep.
- **Stats — why hooks, not an enchant slot:** a spare enchant slot (`PROP_ENCHANTMENT_SLOT_*`) would need
  one `SpellItemEnchantment` row per stat/amount, holds only 3 effects (items have up to 10 stats plus
  armor and damage), collides with random-property items that use those slots, and the client would
  show it. Instead four `PlayerScript` hooks add the bonus while the core applies item mods:
  `OnPlayerApplyItemModsBefore` (stats), `OnPlayerApplyEnchantmentItemModsBefore` (stat effects of
  random property/suffix enchants), `OnPlayerApplyWeaponDamage` (damage),
  `OnPlayerCustomScalingStatValueBefore` (armor and shield block value). The amount added per slot is
  recorded on the player and the removal subtracts exactly that, so relog, unequip/equip, trade, a step
  change on a worn item or a config reload cannot leave stats behind. No enchant, temp-enchant or gem
  slot is touched.
- **Rounding:** each positive value gets `round(value × bonus)`, at least `MinGainPerStat × 1,1,2,2,3,3,4,4`
  for steps 1–8 but never more than its own value, so every step adds something on low-level gear.
- **Not scaled (v1):** resistances, druid feral AP from weapon DPS, item spells (also random properties
  that work through an equip spell), heirlooms.
- **Known quirk (accepted):** disarm runs the core's weapon-damage removal, which also removes the
  **enhancement** armor/block of the disarmed weapon or shield until the disarm ends (base armor stays).
- **Testing:** `.enhance info` (any player: equipped and bag steps), `.enhance set <slot> <step>` (GM).
- **Tooltip tag (interim, 2026-12-18):** the step shows as a colored line in the item tooltip
  ("Masterful: +16% stats, +8% damage"; weapons show damage, armor and shields armor, the rest stats only), from a text-only enchant (100000–100023) that the module writes into
  enchant slot 11 (`PROP_ENCHANTMENT_SLOT_4`) on every step change and at login. It sits with the stat lines,
  not under the name, and the tooltip's stat numbers stay the base values (the character sheet shows the
  real totals). Items with the one random suffix that uses slot 11 get no tag.
- **Pending:** tag under the item name (AddOn), enchantment enhancements (deferred).

## Tuning knobs
- Stat magnitude curve per tier.
- How many regular-kit tiers vs rare-material tiers.
- Kit costs and rare-material sources (in [upgrade-kits.md](upgrade-kits.md)).

## Acceptance criteria
- [ ] Applying a kit advances the item's enhancement count and adds stats — **always successfully**. *(implemented server-side; not yet built or tested in game)*
- [ ] A **colored tag** ("Masterful", …) shows **under** the item name, encoding the count via base/`+`.
  *(interim: colored tooltip line from enchant slot 11; not under the name yet)*
- [ ] Enhancements **stack** with enchant + temp enchant + gems (no slot conflict). *(stats need no slot; the
  tooltip tag uses slot 11, which permanent, temporary and gem enchants never touch; untested in game)*
- [ ] Godly/Mythical require **rare materials**, not regular kits. *(module enforces catalysts; catalyst items not built)*
- [ ] Bind state is **unchanged** by enhancing. *(the module never touches binding)*

## Open questions
- ~~Exact stat magnitude curve per tier~~ **Decided (launch values):** stats +5/10/16/22/26/32/40/48%,
  weapon damage +3/5/8/11/15/19/24/30%, armor/block +3/5/8/11/13/16/20/24% cumulative (ladder table);
  tune in playtest against the solo-heroic target.
- ~~Client tag rendering: AddOn tooltip hook vs client-patch tooltip line?~~ **Decided:** custom-AddOn
  tooltip hook (the AddOn ships anyway; the module sends the step count via addon message). Client
  patch only if the hook can't place the line under the name.
- Enchantment-enhancement sub-system design (deferred, low priority).
