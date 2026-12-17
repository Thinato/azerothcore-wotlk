# Feature: Tiered Item Enhancements

- **Tier:** 🟡 Server + 🔴 Client
- **Status:** 🧭 Planned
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
- Per-tier tag colors TBD (e.g. Superior green → Masterful blue → Godly purple → Mythical orange).
- **Technical:** the native "Heroic" tag is a hardcoded client flag; a custom "Masterful" colored line
  is **client work** — rendered from the item's enhancement data via the client patch / custom-AddOn
  tooltip hook. 🔴

## No RNG — upgrades never fail
Every kit application **succeeds**. No failure, no downgrade, no item destruction. Upgrading is fully
deterministic — the cost is the (deliberately non-cheap) kit itself, not risk.

## Tier ladder
Regular kits carry gear through the base tiers; the `+` suffix exposes the exact count.

| Enhancements | Label | Source | Stat effect (draft) |
|---|---|---|---|
| 0 | (base) | — | none |
| 1 | Superior | regular kit | +small |
| 2 | Superior+ | regular kit | +small+ |
| 3 | Masterful | regular kit | +moderate |
| 4 | Masterful+ | regular kit | +moderate+ |
| 5 | Godly | **rare materials** | +large |
| 6 | Godly+ | **rare materials** | +large+ |
| 7 | Mythical | **rare materials** | +huge |
| 8 | Mythical+ | **rare materials** | +huge+ |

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
| Blacksmithing | Mail + Plate armor |
| Tailoring | Cloth armor |
| Leatherworking | Leather armor |
| Woodworking | Staves, Shields, Bucklers, wooden weapons — **not ammo/arrows** |
| Engineering | Guns, Engineering Goggles, Grenades/Bombs, Target Dummies |

- Other professions (e.g. Jewelcrafting rings/trinkets) — TBD.
- **Full kit catalog + costs live in [upgrade-kits.md](upgrade-kits.md).** Illustrative low-tier costs:
  BS *Copper Upgrade Kit* = 12 Copper Bars · LW *Light Upgrade Kit* = 12 Light Leather ·
  Tailoring *Linen Upgrade Kit* = 12 Bolt of Linen Cloth.

## Binding
Enhancing (like enchanting/gemming) does **not** change bind state — BoE stays BoE, BoP stays BoP.

## Tuning knobs
- Stat magnitude curve per tier.
- How many regular-kit tiers vs rare-material tiers.
- Kit costs and rare-material sources (in [upgrade-kits.md](upgrade-kits.md)).

## Acceptance criteria
- [ ] Applying a kit advances the item's enhancement count and adds stats — **always successfully**.
- [ ] A **colored tag** ("Masterful", …) shows **under** the item name, encoding the count via base/`+`.
- [ ] Enhancements **stack** with enchant + temp enchant + gems (no slot conflict).
- [ ] Godly/Mythical require **rare materials**, not regular kits.
- [ ] Bind state is **unchanged** by enhancing.

## Open questions
- Exact stat magnitude curve per tier (playtest).
- Client tag rendering: custom-AddOn tooltip hook vs client-patch tooltip line — decide during the UI spike.
- Enchantment-enhancement sub-system design (deferred, low priority).
