# Feature: Upgrade Kits (catalog)

- **Tier:** 🟢 Data (kit items + recipes) — mechanics live in [item-enhancements.md](item-enhancements.md)
- **Status:** 🧭 STUB — to be expanded (you plan to detail this)
- **Related:** [item-enhancements.md](item-enhancements.md)

## Purpose
The **catalog** of upgrade-kit items — which profession crafts them, their reagents, and which
enhancement tier they apply. The *how it works* (tiers, labels, stacking, storage) is in
[item-enhancements.md](item-enhancements.md); **this doc is the item/recipe list.**

## Kit families (by profession / crafted-gear material)
| Profession | Kit family | Enhances |
|---|---|---|
| Blacksmithing | metal upgrade kits | Mail + Plate |
| Tailoring | cloth upgrade kits | Cloth |
| Leatherworking | leather upgrade kits | Leather |
| Woodworking | wood upgrade kits | Staves / Shields / Bucklers / wooden weapons (**not ammo**) |
| Engineering | tinker kits | Guns / Goggles / Bombs / Target Dummies |

## Illustrative low-tier costs (draft)
Kits are intentionally **not cheap** — the reason there's no failure RNG is that the cost *is* the kit.

| Kit | Profession | Reagents |
|---|---|---|
| Copper Upgrade Kit | Blacksmithing | 12 Copper Bars |
| Light Upgrade Kit | Leatherworking | 12 Light Leather |
| Linen Upgrade Kit | Tailoring | 12 Bolt of Linen Cloth |

## Godly / Mythical track
Beyond regular kits: these tiers require **rare materials** (raid/dungeon mats, rare gathers), not
standard kits. Separate recipes/catalog — TBD.

## TODO (to expand)
- [ ] Full kit list per tier per profession (skill 1 → 1000).
- [ ] Reagent cost curve per tier (how cost scales as gear climbs Superior → Masterful+).
- [ ] Rare-material recipes for the Godly / Mythical track.
- [ ] Item-subclass targeting rules per kit (which exact item types each kit validates against).
- [ ] Woodworking "not ammo" exclusion — encode as a validation rule.
