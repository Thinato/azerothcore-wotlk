# Profession: First Aid

- **Type:** Crafting (secondary)
- **Skill line ID:** 129
- **Skill cap:** 1000 (Classic → 350, TBC → 700, WotLK → 1000)
- **Gathering source:** n/a (consumes cloth)
- **Feeds into:** out-of-combat self/ally heals (bandages); anti-venom
- **Fed by:** cloth — Tailoring output and humanoid cloth drops (competes with Tailoring for cloth)
- **Status:** 🧭 Planned — secondary crafting profession (does **not** cost a primary slot, see below)

## Fantasy / role
The field medic. On a small server where dungeons are soloable and a healer isn't guaranteed, First Aid
is the "everyone can patch up" utility — a strong **out-of-combat self-heal** that lets any class
recover between pulls without a healer. Bandages are cheap, universal insurance.

## Unique perk / incentive
- **Strong out-of-combat self-heal without a healer** — the core draw; keeps solo/small-group play
  smooth between fights.
- **Anti-venom** — dedicated poison cleanse, situational but exclusive to First Aid.
- Everyone can carry it (secondary), so it's the universal "top yourself off" tool — low cost, high
  quality-of-life on a soloable-dungeon server.

## Progression tiers (skill 1–1000)
Classic **1–350** · TBC **350–700** · WotLK **700–1000** — keyed to the cloth tiers (Linen →
Frostweave), so First Aid advances in lockstep with cloth availability. Contiguous; caps land exactly
on 350/700/1000. **Bandages compete with Tailoring for the same cloth.**

| Skill band | Cloth tier | Key inputs | Key outputs |
|---|---|---|---|
| 1–80 | Linen | Linen Cloth | Linen / Heavy Linen Bandage |
| 80–150 | Wool | Wool Cloth | Wool / Heavy Wool Bandage |
| 150–210 | Silk | Silk Cloth | Silk / Heavy Silk Bandage; Anti-Venom |
| 210–290 | Mageweave | Mageweave Cloth | Mageweave / Heavy Mageweave Bandage; Strong Anti-Venom |
| 290–350 | Runecloth | Runecloth | Runecloth / Heavy Runecloth Bandage; Powerful Anti-Venom |
| 350–525 | Netherweave (TBC) | Netherweave Cloth | Netherweave / Heavy Netherweave Bandage |
| 525–700 | Netherweave+ (TBC) | Netherweave Cloth | top TBC bandages |
| 700–850 | Frostweave (WotLK) | Frostweave Cloth | Frostweave Bandage |
| 850–1000 | Heavy Frostweave (WotLK) | Frostweave Cloth ×heavy | Heavy Frostweave Bandage (best heal) |

## Signature recipes (implement first)
| Recipe | Skill | Reagents | Output | Notes |
|---|---|---|---|---|
| Linen Bandage | 1 | 1 Linen Cloth | out-of-combat self/ally heal | classic tutorial recipe |
| Anti-Venom | 150 | Silk Cloth + Small Venom Sac | poison cleanse | First Aid-exclusive utility |
| Heavy Runecloth Bandage | 300 | 2 Runecloth | top Classic heal | |
| Heavy Frostweave Bandage | 950 | Frostweave Cloth ×heavy | best out-of-combat heal | **no cooldown** |

## Cross-profession / interactions
- **Tailoring competition** — bandages and cloth gear pull from the *same* cloth pool, so a player who
  runs both must split cloth between patching up and crafting. A deliberate tension, not a bug.
- **Cloth supply** — humanoid mob drops plus **Tailor's Crate** (quest reward) feed the cloth both
  professions want.
- No gathering source of its own — First Aid is downstream of whatever produces cloth.

## UI category tabs 🔴
Proposed tabs in the custom UI: **Bandages | Anti-Venom | Materials**. (Small list, but it shares the
same tabbed AddOn as every other profession for consistency.)

## Open questions
- **Secondary-slot question (shared across Cooking / Fishing / First Aid):** do these historically
  *secondary* professions cost a **primary slot**, or stay **free/secondary** as in retail?
  **Presumption: First Aid stays FREE (secondary) and does not cost a slot** — it's a universal
  survivability tool everyone should carry, not a gathering firehose. Flagged for the user to confirm.
  *Balance recommendation:* keep free (already free in the slot module, assumed by
  [../balance.md](../balance.md)).
- ~~Bandage scaling?~~ **Decided:** tier only.
- ~~Bandage debuff?~~ **Decided:** keep *Recently Bandaged* but shorten it to 30 s (solo play QoL).
- ~~Anti-Venom scope?~~ **Decided:** poison-only, all expansions' poisons.
