# Profession: Inscription

- **Type:** Crafting
- **Skill line ID:** 773
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** n/a — **mills** herbs into pigments → inks (Milling is the supply action)
- **Feeds into:** glyphs, scrolls, off-hand tomes, Darkmoon card decks/trinkets, shoulder enchants
- **Fed by:** Herbalism (herbs → Milling → pigments → inks)
- **Status:** 🧭 Planned — crafting profession, templated from Blacksmithing

## Fantasy / role
The scribe. On this server Inscription owns two things nobody else can supply: **glyphs** (every
character's spell customization) and **shoulder enchants** (the profession-exclusive shoulder upgrade).
Around that it makes scrolls, off-hand tomes/relics, and the lucrative **Darkmoon card** decks. Like
Alchemy it runs on herbs — but through **Milling** rather than the alchemist's cauldron, so Herbalism
feeds both crafts from the same nodes.

## Unique perk / incentive
- **Shoulder enchants** — Inscription-**exclusive**. The scribe applies the best shoulder enchant to
  their own gear (self-only tier) and sells a lesser tier to everyone else. The one shoulder-slot
  upgrade path on the server runs through this profession.
- **Darkmoon card decks/trinkets** — assemble card sets into powerful BoE trinkets; a high-value,
  RNG-flavored money sink and the profession's "jackpot" craft.
- **Own off-hands / relics** — scribes craft their own off-hand tomes and relic items (idols, totems,
  librams, sigils), a self-supplied gear slot.

## Branching / specializations 🟡🔴
Inscription historically has **no specializations** — kept as-is. Its identity comes from the exclusive
outputs (glyphs, shoulder enchants, Darkmoon decks), not a branch choice. No gating spell here; if we
ever add scribe branches (e.g. a "Master of Glyphs" discovery line) it would be a 🟡 gated spell like
Alchemy's, but that is out of scope for now.

## Milling loop (supply action)
- **Milling** consumes a stack of herbs and returns **pigments** — the Inscription equivalent of
  Smelting/Prospecting. Pigments are combined (with a solvent) into **inks**; inks + a light reagent
  (parchment) make the finished glyphs/scrolls/cards.
- Milling inputs are the **same herb tiers as Herbalism** — higher-tier herbs mill into higher-tier
  pigments, so a scribe leans on herbalists exactly like an alchemist does.
- Common pigment per band drives the workhorse ink; the **uncommon/rare pigment** drives the colored
  inks used for **Darkmoon cards** and top glyphs.

## Progression tiers (skill 1–1000)
Classic pigments **1–350** · Outland pigments **350–700** · Northrend pigments **700–1000** (bands land
on the expansion caps). Reagent = the matching Herbalism herb tier, milled.

| Skill band | Milled from (herbs) | Pigment → Ink | Key outputs |
|---|---|---|---|
| 1–70 | Peacebloom / Silverleaf | Alabaster → Moonglow Ink | scrolls, first minor glyphs |
| 70–140 | Briarthorn / Bruiseweed | Dusky → Midnight Ink | minor glyphs |
| 140–210 | Kingsblood / Liferoot | Golden → Lion's Ink | major glyphs |
| 210–290 | Sungrass / Khadgar's Whisker | Emerald/Violet → Dawnstar/Royal Ink | glyphs, first off-hands |
| 290–350 | Dreamfoil / Mountain Silversage | Silvery → Celestial Ink | high Classic glyphs, off-hand tomes |
| 350–475 | Felweed | Nether → Ink of the Sea | Outland glyphs, scrolls |
| 475–600 | Dreaming Glory | Nether/*Ebon* → Fiery Ink | **shoulder enchants**, relics |
| 600–700 | Terocone · *Nightmare Vine* | *Ebon* → Darkflame Ink | **Darkmoon card decks** |
| 700–820 | Goldclover / Talandra's Rose | Azure → Ink of the Sea | WotLK glyphs |
| 820–920 | Lichbloom / Icethorn | Azure → Snowfall Ink | off-hand tomes, higher shoulder enchants |
| 920–1000 | *Frost Lotus* + *Icy Pigment* | Icy → Snowfall Ink | endgame glyphs, Northrend Darkmoon decks |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| Mill Herbs | 1 | 5× same herb | pigments | the supply action — tutorial |
| Scroll of Stamina | 1 | Moonglow Ink, parchment | buff scroll | tutorial craft |
| Glyph (minor) | 75 | Midnight Ink, parchment | spell-customizing glyph | core Inscription draw |
| Master's Inscription (shoulder) | 550 | Fiery Ink + mats | **shoulder enchant (self tier)** | Inscription-exclusive |
| Darkmoon Card (deck) | 640 | Darkflame Ink + rare pigment | Darkmoon trinket | assemble a set → BoE trinket |

## Cross-profession / interactions
- **Herbalism** is the lifeline — every band mills that band's herbs. Herbalism + Inscription is the
  self-sufficient combo, mirroring Herbalism + Alchemy.
- **Competes with Alchemy for herbs** — both crafts drain the same nodes (milling vs brewing), which is
  *why* herb nodes are tuned denser than ore (see [herbalism.md](herbalism.md)).
- **Shoulder enchants are the exclusive hook** — every other slot has an enchanter/BS/LW upgrade path;
  the shoulder slot's best enchant is Inscription-only, so raiders need a scribe.
- **No item-enhancement ladder** — glyphs/scrolls/cards are consumables or enchant-style effects, so the
  Superior→Mythical upgrade-kit ladder does **not** apply here; off-hand tomes are the exception (they
  are craftable gear and can take the normal kit ladder).

## UI category tabs 🔴
Proposed tabs in the custom UI: **Glyphs | Scrolls | Shoulder Enchants | Darkmoon Cards | Off-hands &
Relics | Inks & Pigments (Milling) | Materials**. (Glyphs alone are dozens of entries — the native list
is unusable; Milling gets its own tab like Smelting does for Mining.)

## Open questions
- Shoulder-enchant tiers — how many, and how big is the gap between the scribe's self-only tier and the
  sold tier? Enough to matter, not so much it feels mandatory to *be* a scribe.
- Do we keep glyph **learning/discovery** (research-style) or make every glyph a flat learnable recipe?
  Leaning flat-learnable to fit the "all items craftable" pillar.
- Darkmoon card decks: keep the RNG card-draw assembly, or make decks a deterministic mat sink? Leaning
  keep-RNG for flavor, but with a pity/bad-luck floor.
- Pigment rarity split — should the uncommon/rare pigment (Ebon/Icy) be a milling *proc* at node rarity
  (consistent with Mining gems), or a guaranteed lower-rate side yield? Leaning proc-at-node-rarity.
- Off-hand tomes on the upgrade-kit ladder — confirm they take kits while glyphs/scrolls/cards do not.
