# Economy & Progression Balance

- **Status:** 🧭 Planned — v1 model, numbers are **targets** to verify in playtest
- **Owns:** time-to-cap targets, source rates, mat sinks, the grind audit, the Artisan's Seal /
  Relic Shard exchange rates
- **Related:** [features/upgrade-kits.md](features/upgrade-kits.md),
  [features/milestone-gates.md](features/milestone-gates.md),
  [features/profession-crates.md](features/profession-crates.md),
  [features/content-scaling.md](features/content-scaling.md),
  [02-progression-and-slots.md](02-progression-and-slots.md)

## Assumptions
- **Small population** (tens of players online, not hundreds): no one can rely on a market for rare
  mats, so every rare needs a solo path.
- **Node respawn halved** (60 s floor, see [DECISIONS.md](DECISIONS.md)); herb nodes ~25% denser than
  ore because Alchemy *and* Inscription eat herbs.
- **Crates** give ~8.2 mats with one rare roll at single-node chance; 1246 quests are transformed
  (crate volume follows Blizzard's original gear pacing).
- A player who maxes a profession plays it actively for the hours below; "hours" = active play.

## 1. Source rates (one player, at-level zone)
Targets the data should land near. Measure these first in playtest.

| Source | Base mats / h | Rares / h | Notes |
|---|---|---|---|
| Ore / herb / wood nodes | 50–70 nodes → **150–200** | gems/saps 2–5% per node → 2–4; lotus 2–3% → ~1.5 | Main firehose |
| Skinning (corpses) | 60–80 corpses → **150–200** (leather + scraps) | hides/scales 4–8% → 3–5 | Lever = beast density |
| Cloth (humanoids) | 40–60 while questing, 90–120 farming | — | Free byproduct of leveling |
| Fishing | 80–100 fish | 2–5% | Never node-starved |
| Quest crates | 6–8 quests/h → **50–65** | ~0.2–0.4 | Comes with XP + gold; supplement only |
| Solo dungeon (~25 min) | ~40 trash mats + DE mats | **10–12 Relic Shards / h** | 4h reset, many dungeons per expansion |
| 5-player raid clear (Naxx-size, ~3 h) | DE mats | **~6 Essences + ~9 shards per player** | Fixed loot, split 5 ways |
| Commissions | consumes 30–60 mats each | **2 Artisan's Seals** per ~12 min | Seal ≈ 15 min incl. mat cost |

## 2. Skill-gain step — decided
The cap is 1000 but retail content was built for 450. Retail TBC is 75 points (300→375); ours is 350
(4.7×). Retail WotLK is 75; ours is 300 (4×). At 1 point per skill-up the TBC and WotLK bands would be
4–5× retail's mat cost — the single biggest grind risk on the server.

- **Decision:** a skill-up grants **1 point in 1–349** and **2 points in 350–1000**, for crafting and
  gathering alike. TBC becomes ~175 skill-ups (2.3× retail), WotLK ~150 (2×).
- **Implementation:** module hook on the skill-up gain (AzerothCore `PlayerScript`
  gathering/crafting skill-update hooks pass the gain by reference) — fits `mod-profession-xp`. The
  global `SkillGain.Crafting/Gathering` stay **1** (as [server-config.md](server-config.md) says);
  only the 350+ bands change.
- **XP note:** crafting XP must stay tied to the **skill range covered**, not the number of crafts,
  so the 2-point step doesn't double XP per band (check `mod-profession-xp`'s formula when adding it).

## 3. Time-to-cap targets
| Profession type | 1–350 | 350–700 | 700–1000 | 1–1000 | Gates (extra) |
|---|---|---|---|---|---|
| Gatherer (Mining, Herbalism, Skinning, Woodcutting) | 5 h | 5 h | 5 h | **~15 h** | ~3 h |
| Crafter, mats supplied by others/crates | 3 h | 3 h | 3 h | **~9 h** | ~3–4 h |
| Crafter + its paired gatherer, self-supplied | 8 h | 8 h | 9 h | **~25 h for both** | ~6–7 h |
| Secondary (Cooking, First Aid, Fishing) | 2 h | 2 h | 2.5 h | **~6.5 h** | ~0.5 h (light gate) |

### Material budget per crafting profession (target)
| Band | Skill-ups | Crafts (×1.3) | Base mats / craft | Base mats |
|---|---|---|---|---|
| Classic 1–350 | 350 | ~455 | 3 | ~1,350 |
| TBC 350–700 | 175 | ~230 | 4 | ~900 |
| WotLK 700–1000 | 150 | ~195 | 5 | ~1,000 |
| **Total** | | ~880 | | **~3,250** |

- **Recipe-design rule:** leveling-path recipes average **3 / 4 / 5 base mats** per craft by
  expansion. Expensive recipes are fine off the leveling path.
- A gatherer leveling 1→1000 harvests ~880 nodes ≈ **2,600 base mats** + crates, which covers one
  crafter's ~3,250 with crates and a bit of extra gathering. Pairs are self-sufficient by design.

## 4. Total grind sanity check (6+ professions)
- **Six primaries** (three gatherer + crafter pairs): 3 × 25 h + 6 × 3.5 h gates ≈ **~96 h**, plus two
  secondaries ≈ 13 h. Leveling 1→80 runs in parallel (crafting/gathering give XP), so a dedicated
  player has six professions maxed roughly when they reach 80. ✅ Reasonable.
- **Everything** (13 primaries + 3 secondaries): ≈ 13 × ~15 h + 13 × 3.5 h + ~20 h ≈ **~260 h**
  (crafters after the first few reuse gatherers already leveled). ~4 months at 15 h/week — the
  intended long tail of "master everything over time". ✅
- The expensive part is **enhancing gear**, not leveling professions: a full Mythical+ WotLK set
  ≈ 136 Relic Shards + 34 Essences + ~100 line rares (see
  [features/upgrade-kits.md](features/upgrade-kits.md)). That is the endgame chase, by design.

## 5. Mat sinks
| Sink | Size | Notes |
|---|---|---|
| Skill-up crafting | ~3,250 base mats per crafter | The biggest sink; green junk crafts feed Disenchant |
| Upgrade kits | 6 kits per item per tier (~48–72 mats) | Replaced gear loses its enhancement |
| Catalysts | 2 top kits + 2 shards + rare (Godly) | Endgame sink for boss mats + rares |
| Milestone gates | per profession: proof crafts, 15 rares, 23 shards, 916g | Varied, not bulk |
| Commissions | 30–60 mats per 2 seals | Converts commons into rares at ~farming parity |
| Consumables | flasks, food, bandages, ammo, bombs | Recurring demand, no cooldowns |
| Gold | trainer costs, gate gold, branch respecs | Respec: 25g (<350), 150g (350–699), 500g (≥700) |

## 6. Grind audit
Verdicts: 🟢 fine · 🟡 tight, small fix · 🔴 too scarce/grindy, must fix. "Band reagent" means a
leveling band lists the rare as a key input — a design bug on a small server.

**General rules (decided, apply to every profession):**
1. **No rare mat in a required leveling recipe.** Rares go into top items, catalysts, gates.
2. **Every rare has ≥ 2 sources** (node proc + crate/mob/boss) **plus a deterministic floor**
   (Artisan's Seal exchange).
3. **Upward conversion inside an expansion** for proc mats (4 lower → 1 higher), always lossy.

| Material | Used by | Source today | Verdict | Fix (decided) |
|---|---|---|---|---|
| **Arcane Crystal** | Arcanite (BS, Engi), JC 260–350, Classic catalysts, Mining gate | Thorium veins, crate T5 2% | 🔴 | 4% on all Thorium veins; Transmutation Master extra output; 25% on lvl 55–60 dungeon final bosses; seal 3. BS "arcanite" only in top Classic recipes |
| **Black Lotus** | Classic flasks, Herbalism/Alchemy gates | proc-only (crate 2%) | 🟡 | 2% on **every** 290–350 herb node; mastery perk ×1.25; seal 4; never in a leveling recipe |
| Nightmare Vine | TBC flasks, Herb gate | crate 8%, Terocone band | 🟢 | — |
| **Frost Lotus** | WotLK flasks, cauldrons, Inscription top, **Alchemy 920–1000 band reagent** | 3% node/crate | 🔴 | Band reagent → Icethorn/Lichbloom; Frost Lotus only in flasks/cauldrons/top decks; 3% on all 820–1000 herb nodes (incl. Adder's Tongue); seal 3 |
| **Titanium** | Titansteel, **BS/Engi 920–1000 band reagent**, T11 kits, catalysts, Dragon's Eye | rare vein in Saronite pools, crate 10% | 🔴 | Titanium veins ≈ 25% of high-zone Saronite pool slots (Storm Peaks, Icecrown, Sholazar, Wintergrasp); Saronite veins 3% Titanium Ore; band recipes mainly Saronite; seal 2 per Titanium Bar |
| Khorium | BS 600–700, T8 kits, TBC catalysts | rare vein, crate 10% | 🟡 | Khorium ≈ 20% of Adamantite pool slots in Netherstorm/Shadowmoon; Adamantite veins 3% Khorium Ore; seal 2 per bar |
| **Netherweb Spider Silk** | **Tailoring 475–600 band reagent**, spellthreads, bags, TBC catalyst/gate | Outland spiders, crate 5% | 🔴 | ≤ 1 per recipe and in ≤ ⅓ of band recipes; spider drop 25%; seal 2; recommend crate 8% |
| Nerubian Chitin | LW 820–920, T11 Tanning kits | skinning, crate 6% | 🟡 | 30% base yield on nerubian/insect/spider corpses, 8% on other 820+ beasts; seal 1 |
| **Arctic Fur** | **LW 920–1000 band reagent**, drums, WotLK LW catalyst, Skinning gate | crate 2% | 🔴 | Band reagent → Heavy Borean Leather; 4% on 920+ beasts; LW recipe *Cure Arctic Fur* (10 Heavy Borean Leather + 1 Crystallized Water → 1); seal 3 |
| Nether Dragonscales | TBC LW catalyst (×2), gates | crate 2% | 🟡 | Base yield on nether drakes, 5% on TBC dragonkin; seal 2 |
| Felcloth / Mooncloth | Classic Tailoring catalyst, gate | Felwood/demon humanoids, crate 3% | 🟢 | No cooldown on Mooncloth (decided earlier) |
| Motes / Primals (TBC) | T6–T8 kits, Tailoring, Engi | Earth/Fire: veins; Life: herbs; Water: fishing; Air: gas clouds; Shadow/Mana: mobs only | 🟡 | Keep all Blizzard primal-shift transmutes (no cooldown); woodcutting procs: Fel Wood/Terokkar → Mote of Air 5%, Terokkar → Mote of Shadow 3%, Netherwood → Mote of Mana 5%; seal 2 per Primal |
| Crystallized / Eternals (WotLK) | T9–T11 kits, special cloths, Titansteel | veins (Earth/Shadow), herbs (Life), fishing (Water), mobs | 🟡 | Keep Eternal-shift transmutes; woodcutting procs: Northern Pine → Crystallized Air 5%, Crystalsong → Crystallized Shadow 3%, Frostwood → Crystallized Water 5%; seal 2 per Eternal |
| **Woodcutting saps** | WW top recipes, WW catalysts, gates; **Refined Frostwood needed Frozen Sap** | node proc, crate 2–5% | 🔴 | Refined Frostwood = logs only; saps only in top items/catalysts; node proc 5% (Classic) / 4% (TBC, WotLK); upward conversion 4 → 1 inside an expansion; seal 2 per top sap |
| **Disenchant mats** | all of Enchanting | DE of gear — but bosses and quests no longer give gear | 🔴 structural | Boss loot keeps the **DE-equivalent mats** of the gear it used to drop; green skill-up crafts (~880 per crafter) are DE fodder; Abyss Crystal 1 per WotLK raid boss; recommend an Arcanist's Crate (below) |
| Dragon's Eye | JC prismatic line, WotLK JC catalyst, gate | Titanium prospecting only | 🔴 | 2% per Saronite **and** Titanium prospect; seal 4 |
| Relic Shards | gates (23 per profession), catalysts | dungeon bosses | 🟢 | 1 per boss, 2 on the final boss, +1 heroic; 2% on Bronze world elites, 25% on Silver rare-elites; seal 4 → 1 shard |
| Raid Essences | Mythical catalysts | raid bosses | 🟡 | 2 per boss, 4 on final bosses (split); **6 Relic Shards → 1 Essence** so dungeon-only players can reach Mythical |
| Herbs (general) | Alchemy + Inscription | herb nodes | 🟡 | Herb density ~1.25× ore (already in herbalism.md) |
| Thread, vials, parchment, Northern Spices | many | vendors | 🟢 | Stay vendor items |

### Exchange rates (Artisan Quartermaster, repeatable exchange quests 100400–100499)
| Pay | Get |
|---|---|
| 4 Artisan's Seals | 1 Relic Shard (any expansion the character has reached by level) |
| 6 Relic Shards (same expansion) | 1 raid Essence of that expansion |
| 1 seal | Nerubian Chitin · Felcloth |
| 2 seals | Netherweb Spider Silk · Nether Dragonscales · Khorium Bar · Titanium Bar · any Primal · any Eternal · any top sap (Heartwood / Nether Resin / Frozen) |
| 3 seals | Arcane Crystal · Frost Lotus · Arctic Fur · Abyss Crystal |
| 4 seals | Black Lotus · Dragon's Eye |

At ~15 min per seal (commission time + its mats), the floor costs about what farming the rare costs.
It removes bad luck, not effort.

## 7. Recommendations for docs owned by other agents
Not edited here — for the owners of these docs to pick up.

**[features/profession-crates.md](features/profession-crates.md)**
- Tailor T6: Netherweb Spider Silk 5% → **8%** (band reagent pressure).
- Skinner T7: Arctic Fur 2% → **4%**; Nerubian Chitin into the base roll (×0–2).
- Add a crate family **7 Arcanist's Crate** (dusts / essences / small shards per tier, IDs in the
  reserved 100070–100077 block) so Enchanting has a quest-reward source like every other mat line.
- Woodcutter crates: also roll the new mote/crystallized procs at node rate.

**[features/quest-reward-rework.md](features/quest-reward-rework.md)**
- Dungeon quests (which used to pay blue gear) also reward **1–2 Relic Shards** of their expansion;
  elite/group quests +1 shard.
- Check the money curve covers gate gold: ~16g of Classic gates by level 58, ~150g of TBC gates,
  ~750g of WotLK gates per profession.

**[02-progression-and-slots.md](02-progression-and-slots.md)**
- Keep **6 slots at 80**, and consider **+1 slot per Mastery** (gate 1000) so all 13 primaries stay
  reachable without making the 6-slot game trivial.
- Add the 2-point skill step for 350–1000 to `mod-profession-xp` (section 2).
- Fishing: agree it stays **secondary** — its output feeds a free secondary (Cooking), so a slot cost
  would make it a dead pick.

## 8. What to measure first (playtest)
1. Nodes/hour and base mats/hour per band (target 150–200).
2. Hours 1→350 for one pair (target ~8 h) — if > 12 h, lower recipe mats/craft before touching rates.
3. Relic Shards/hour solo (target 10–12).
4. Rare/hour for each 🔴 row above after the fix.
