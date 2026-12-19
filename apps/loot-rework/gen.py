"""Generate the dungeon loot rework (phase 1) SQL from the live world DB + client DBCs.

Writes the SQL to argv[1] and a JSON report to argv[2].
"""
import json
import pickle
import re
import sys
from collections import defaultdict

from common import q, MAPS, ENC

inmap, ct = pickle.load(open('data.pkl', 'rb'))   # spawns per entry/map, creature_template rows
mods = pickle.load(open('mods.pkl', 'rb'))        # entry -> [model names]

def I(x):
    return int(x)

# ---------------------------------------------------------------- constants
FAM_MINER, FAM_HERB = 0, 3
FAM_NAME = {0: 'Miner', 3: 'Herbalist'}
PLAYABLE_FAMILIES = [0, 1, 2, 3, 5, 6]          # crate families offered (Woodcutter 4 withheld)
SHARD = {0: 100600, 1: 100602, 2: 100604}       # by map expansion
REF_BASE, REF_RARE, REF_CRATE = 9100000, 9100100, 9100200
TRASH_BASE_CHANCE, TRASH_RARE_CHANCE = 35, 2
TRASH_BASE_CHANCE_NONELITE, TRASH_RARE_CHANCE_NONELITE = 12, 1   # rank 0 swarm adds (Whip Lasher, Crystalline Frayer, ...)

# Creature flags
UNIT_FLAG_NON_ATTACKABLE = 0x2
UNIT_FLAG_IMMUNE_TO_PC = 0x100
UNIT_FLAG_NOT_SELECTABLE = 0x2000000
EXTRA_INSTANCE_BIND, EXTRA_CIVILIAN, EXTRA_TRIGGER = 0x1, 0x2, 0x80

PLANT_MODELS = {'Lasher', 'LasherOrchid', 'Ent', 'AncientProtector', 'AncientProtectorCrystalSong',
                'AncientofWar', 'BogBeast', 'FungalGiant', 'FungalMonster'}
PLANT_NAME = re.compile(r"\b(Lasher|Treant|Frayer|Vine|Thornling|Bloodpetal|Sporeling)\b", re.I)
EARTH_FIRE_ELEMENTAL_MODELS = {'ElementalEarth', 'FireElemental', 'RevenantEarth', 'RevenantFire',
                               'GolemStone', 'GolemCannonStone', 'GolemIron', 'StoneKeeper',
                               'MountainGiant', 'MountainGiantCrystal', 'MountainGiantCrystal_Boss',
                               'Tharazun', 'LavaElemental', 'MoltenGiant', 'Infernal', 'RockElemental'}
EARTH_FIRE_NAME = re.compile(r"\b(Earth\w*|Stone\w*|Rock\w*|Molten|Magma\w*|Lava|Fire\w*|Flame\w*|"
                             r"Blaze|Blazing|Ember\w*|Obsidian|Slag|Golem|Construct|Crystalline)\b", re.I)
TROGG_KOBOLD_MODELS = {'Troglodyte', 'Kobold', 'KoboldLarge'}

def tier_for(level, exp):
    if exp == 1:
        return 6
    if exp == 2:
        return 7
    for t, top in ((1, 15), (2, 30), (3, 40), (4, 50)):
        if level <= top:
            return t
    return 5

# ---------------------------------------------------------------- helpers over templates
heroic_of = {}      # normal -> heroic
normal_of = {}      # heroic -> normal
for e, c in ct.items():
    d1 = I(c['difficulty_entry_1'])
    if d1:
        heroic_of[e] = d1
        normal_of[d1] = e
by_lootid = defaultdict(set)
for e, c in ct.items():
    if I(c['lootid']):
        by_lootid[I(c['lootid'])].add(e)

def eff_lootid(e):
    lid = I(ct[e]['lootid'])
    return lid if lid else e

existing_clt = defaultdict(int)
for r in q("SELECT Entry, COUNT(*) n FROM creature_loot_template "
                 "WHERE Reference NOT BETWEEN 9100000 AND 9100999 AND Item NOT IN (100600, 100602, 100604) GROUP BY Entry"):
    existing_clt[I(r['Entry'])] = I(r['n'])

report = defaultdict(list)

def dungeon_maps(e):
    return [m for m in inmap.get(e, {}) if m in MAPS]

# ---------------------------------------------------------------- bosses
# boss entry (normal template) -> dict(map, final, heroic_only)
bosses = {}
heroic_only_enc = defaultdict(lambda: [False, False])  # entry -> [seen normal, seen heroic]
for r in q("SELECT entry, creditType, creditEntry, lastEncounterDungeon, comment FROM instance_encounters"):
    enc = ENC.get(I(r['entry']))
    if not enc or enc['map'] not in MAPS:
        continue
    if I(r['creditType']) != 0:
        report['boss_spell_credit'].append(f"map {enc['map']} {enc['name']} (spell credit {r['creditEntry']})")
        continue
    e = I(r['creditEntry'])
    e = normal_of.get(e, e)
    b = bosses.setdefault(e, dict(map=enc['map'], final=False, name=enc['name']))
    if I(r['lastEncounterDungeon']):
        b['final'] = True
    heroic_only_enc[e][1 if enc['diff'] else 0] = True

# Spell-credit encounters whose boss is a killable creature with its own loot.
MANUAL_BOSSES = {
    26632: (600, True),    # The Prophet Tharon'ja (Drak'Tharon Keep final)
    35451: (650, True),    # The Black Knight (Trial of the Champion final)
    # Violet Hold: the DBC credits only Erekem/Moragg; each run spawns 2 of these 6 portal bosses.
    29313: (608, False), 29266: (608, False), 29312: (608, False), 29314: (608, False),
    26798: (576, False),   # Commander Kolurg (Horde copy of the heroic-only Nexus boss Stoutbeard)
}
for e, (m, fin) in MANUAL_BOSSES.items():
    bosses.setdefault(e, dict(map=m, final=fin, name=ct[e]['name']))
    heroic_only_enc[e][0 if e not in (26798,) else 1] = True
# Encounter credits that are not a killed creature (announcer only).
SKIP_BOSSES = {10096: "Ring of Law: credit is High Justice Grimstone (announcer, never killed); the arena "
                      "boss is random",
               17537: "Vazruden (Ramparts final): normal and heroic share one lootid, so the shards go into "
                      "the Reinforced Fel Iron Chest (normal/heroic) instead"}
TRASH_EXCLUDE = {29307: "Drakkari Colossus: phase of the Drakkari Colossus boss encounter"}
for e, why in SKIP_BOSSES.items():
    bosses.pop(e, None)
    report['boss_skipped'].append(why)

for e, b in bosses.items():
    b['heroic_only'] = heroic_only_enc[e][1] and not heroic_only_enc[e][0]
    b['exp'] = MAPS[b['map']][1]

# Bosses by rank 3 / instance-bind flag that are NOT encounters (just reported)
for e, c in ct.items():
    if e in bosses or e in normal_of:
        continue
    if I(c['rank']) == 3 or I(c['flags_extra']) & EXTRA_INSTANCE_BIND:
        dm = dungeon_maps(e)
        if dm:
            report['rank3_or_bind_not_encounter'].append(f"{e} {c['name']} map {dm} rank {c['rank']}")

# Chest-loot encounters (boss loot is in a gameobject, not the creature)
CHESTS = [  # (gameobject loot id, map, final, heroic, label)
    (21762, 543, True, False, 'Reinforced Fel Iron Chest (Vazruden, normal)'),
    (21764, 543, True, True, 'Reinforced Fel Iron Chest (Vazruden, heroic)'),
    (24661, 599, False, False, 'Tribunal Chest (Halls of Stone, normal)'),
    (26260, 599, False, True, 'Tribunal Chest (Halls of Stone, heroic)'),
    (24556, 595, True, False, "Dark Runed Chest (Mal'Ganis, normal)"),
    (24589, 595, True, True, "Dark Runed Chest (Mal'Ganis, heroic)"),
    (27321, 650, False, False, "Champion's Cache (Grand Champions, normal)"),
    (27414, 650, False, True, "Champion's Cache (Grand Champions, heroic)"),
    (27325, 650, False, False, "Eadric's Cache (Argent Champion, normal)"),
    (27416, 650, False, True, "Eadric's Cache (Argent Champion, heroic)"),
    (27327, 650, False, False, "Confessor's Cache (Argent Champion, normal)"),
    (27417, 650, False, True, "Confessor's Cache (Argent Champion, heroic)"),
    (27985, 668, True, False, "The Captain's Chest (Halls of Reflection, normal)"),
    (27993, 668, True, True, "The Captain's Chest (Halls of Reflection, heroic)"),
]

# ---------------------------------------------------------------- boss loot rows
boss_rows = {}      # lootid -> (shard item, count, crate tier, comment)
lootid_fix = set()  # entries whose lootid 0 is set to entry
boss_entries_all = set(bosses) | {heroic_of[e] for e in bosses if e in heroic_of}

def add_boss_target(e, count, tier, shard, label):
    lid = eff_lootid(e)
    sharers = by_lootid.get(lid, set()) | ({e} if not I(ct[e]['lootid']) else set())
    if not I(ct[e]['lootid']):
        others = by_lootid.get(e, set())
        if others:
            report['boss_skipped'].append(f"{e} {ct[e]['name']}: lootid 0 and entry id already used as lootid by {sorted(others)}")
            return
        lootid_fix.add(e)
    base_name = ct[e]['name'].replace(' (1)', '')
    bad = [s for s in sharers if s not in boss_entries_all and ct[s]['name'].replace(' (1)', '') != base_name]
    if bad:
        report['boss_skipped'].append(f"{e} {ct[e]['name']}: lootid {lid} shared with non-boss {sorted(bad)}")
        return
    prev = boss_rows.get(lid)
    if prev and prev[:3] != (shard, count, tier):
        report['boss_conflict'].append(f"lootid {lid} shared by bosses with different drops: {prev[3]} vs {label}")
        count = max(count, prev[1])
    boss_rows[lid] = (shard, count, tier, label)

for e, b in sorted(bosses.items()):
    c = ct[e]
    shard = SHARD[b['exp']]
    base = 2 if b['final'] else 1
    tier = tier_for(I(c['maxlevel']), b['exp'])
    b['tier'] = tier
    name = c['name']
    if b['heroic_only']:
        add_boss_target(e, base + 1, tier, shard, f"{name} (heroic-only)")
        if e in heroic_of:
            add_boss_target(heroic_of[e], base + 1, tier, shard, f"{name} (heroic-only, heroic template)")
        continue
    add_boss_target(e, base, tier, shard, name)
    h = heroic_of.get(e)
    if h:
        if eff_lootid(h) == eff_lootid(e):
            report['boss_conflict'].append(f"{e} {c['name']}: heroic shares the normal lootid; heroic +1 not applied")
        else:
            add_boss_target(h, base + 1, tier, shard, f"{name} (heroic)")
    elif b['exp'] > 0:
        report['boss_no_heroic_template'].append(f"{e} {c['name']} map {b['map']}")

# ---------------------------------------------------------------- trash
trash = {}   # entry -> (family, tier)
elite = {}   # entry -> rank 1
for e, mp in inmap.items():
    dm = dungeon_maps(e)
    if not dm or e not in ct:
        continue
    c = ct[e]
    if e in bosses or e in normal_of or e in SKIP_BOSSES:
        continue
    t = I(c['type'])
    model = (mods.get(e) or ['?'])[0]
    name = c['name']
    fam = None
    if model in PLANT_MODELS or (t in (1, 4, 5, 10) and PLANT_NAME.search(name)):
        fam = FAM_HERB
    elif t == 7 and (model in TROGG_KOBOLD_MODELS or re.search(r"\b(Trogg|Kobold)\b", name, re.I)):
        fam = FAM_MINER
    elif t == 4 and (model in EARTH_FIRE_ELEMENTAL_MODELS or EARTH_FIRE_NAME.search(name)):
        fam = FAM_MINER
    elif t in (5, 9):
        fam = FAM_MINER
    if fam is None:
        continue
    why = None
    if len(dm) != len(mp):
        why = 'also spawns outside 5-man dungeons'
    elif len({MAPS[m][1] for m in dm}) > 1:
        why = 'spawns in dungeons of different expansions'
    elif I(c['rank']) not in (0, 1):
        why = f"rank {c['rank']} (rare/boss)"
    elif I(c['flags_extra']) & (EXTRA_INSTANCE_BIND | EXTRA_CIVILIAN | EXTRA_TRIGGER):
        why = 'trigger/civilian/instance-bind flag'
    elif I(c['unit_flags']) & (UNIT_FLAG_NON_ATTACKABLE | UNIT_FLAG_IMMUNE_TO_PC | UNIT_FLAG_NOT_SELECTABLE):
        why = 'non-attackable / immune to players / not selectable'
    elif I(c['npcflag']):
        why = 'has npcflag'
    elif I(c['VehicleId']):
        why = 'vehicle'
    elif I(c['type']) in (8, 11, 12, 13):
        why = 'critter/totem'
    if e in TRASH_EXCLUDE:
        why = TRASH_EXCLUDE[e]
    if why:
        report['trash_skipped'].append(f"{e} {name} ({FAM_NAME[fam]}): {why}")
        continue
    exp = MAPS[dm[0]][1]
    trash[e] = (fam, tier_for(I(c['maxlevel']), exp))
    elite[e] = I(c['rank']) == 1

# expand to heroic templates and check lootid sharing
trash_targets = {}   # template entry -> (fam, tier)
elite_t = {}
for e, ft in trash.items():
    trash_targets[e] = ft
    elite_t[e] = elite[e]
    if e in heroic_of and heroic_of[e] in ct:
        trash_targets[heroic_of[e]] = ft
        elite_t[heroic_of[e]] = elite[e]

trash_rows = {}      # lootid -> (fam, tier, label)
trash_elite = {}
for e, ft in sorted(trash_targets.items()):
    c = ct[e]
    lid = eff_lootid(e)
    label = c['name']
    if not I(c['lootid']):
        others = by_lootid.get(e, set())
        if others:
            report['trash_skipped'].append(f"{e} {c['name']}: lootid 0 and entry id used as lootid by {sorted(others)}")
            continue
        if existing_clt.get(e):
            report['trash_lootid0_orphan_rows'].append(f"{e} {c['name']}: has {existing_clt[e]} orphan rows under its entry")
            continue
        lootid_fix.add(e)
        sharers = {e}
    else:
        sharers = by_lootid[lid]
    bad = [s for s in sharers if trash_targets.get(s) != ft or elite_t.get(s) != elite_t[e]]
    if bad:
        report['trash_skipped'].append(f"{e} {c['name']}: lootid {lid} shared with {sorted(bad)}")
        continue
    trash_rows[lid] = (ft[0], ft[1], label)
    trash_elite[lid] = elite_t[e]

# ---------------------------------------------------------------- crate pools
crate = {}
for r in q("SELECT Entry, Item, GroupId, Chance, MinCount, MaxCount FROM item_loot_template "
           "WHERE Entry BETWEEN 100001 AND 100067 ORDER BY Entry, GroupId, Item"):
    d = crate.setdefault(I(r['Entry']), {'base': [], 'rare': []})
    if I(r['GroupId']) == 0:
        d['base'].append((I(r['Item']), (I(r['MinCount']) + I(r['MaxCount'])) / 2))
    else:
        d['rare'].append((I(r['Item']), float(r['Chance'])))
names = {I(r['entry']): r['name'] for r in q(
    "SELECT entry, name FROM item_template WHERE entry IN (SELECT Item FROM item_loot_template WHERE Entry BETWEEN 100001 AND 100067) OR entry BETWEEN 100001 AND 100067")}

def normalize(pairs):
    """weights -> percentages summing to exactly 100 (2 decimals)"""
    tot = sum(w for _, w in pairs)
    out = [(i, round(w * 100 / tot, 2)) for i, w in pairs]
    diff = round(100 - sum(p for _, p in out), 2)
    k = max(range(len(out)), key=lambda j: out[j][1])
    out[k] = (out[k][0], round(out[k][1] + diff, 2))
    return out

ref_rows = []   # (Entry, Item, Chance, GroupId, Min, Max, Comment)
used_ft = sorted({(f, t) for f, t, _ in trash_rows.values()})
ref_ids = []
for f, t in used_ft:
    cr = crate[100000 + f * 10 + t]
    rid = REF_BASE + f * 10 + t
    ref_ids.append(rid)
    for item, pct in normalize(cr['base']):
        ref_rows.append((rid, item, pct, 1, 1, 2, f"{FAM_NAME[f]} T{t} dungeon trash base mat - {names[item]}"))
    if cr['rare']:
        rid = REF_RARE + f * 10 + t
        ref_ids.append(rid)
        for item, pct in normalize(cr['rare']):
            ref_rows.append((rid, item, pct, 1, 1, 1, f"{FAM_NAME[f]} T{t} dungeon trash rare - {names[item]}"))
crate_tiers = sorted({v[2] for v in boss_rows.values()} | {6, 7})
for t in crate_tiers:
    rid = REF_CRATE + t
    ref_ids.append(rid)
    for f in PLAYABLE_FAMILIES:
        item = 100000 + f * 10 + t
        ref_rows.append((rid, item, 0, 1, 1, 1, f"Dungeon boss crate T{t} - {names[item]}"))
ref_set = set(ref_ids)

# ---------------------------------------------------------------- creature_loot_template rows
clt = []  # (Entry, Item, Reference, Chance, GroupId, Min, Max, Comment)
for lid, (f, t, label) in sorted(trash_rows.items()):
    rb = REF_BASE + f * 10 + t
    ch = TRASH_BASE_CHANCE if trash_elite[lid] else TRASH_BASE_CHANCE_NONELITE
    clt.append((lid, rb, rb, ch, 0, 1, 1, f"{label} - {FAM_NAME[f]} T{t} trash mats"))
    rr = REF_RARE + f * 10 + t
    if rr in ref_set:
        clt.append((lid, rr, rr, TRASH_RARE_CHANCE if trash_elite[lid] else TRASH_RARE_CHANCE_NONELITE, 0, 1, 1, f"{label} - {FAM_NAME[f]} T{t} trash rare"))
shard_names = {100600: 'Azerothian Relic Shard', 100602: 'Outland Relic Shard', 100604: 'Northrend Relic Shard'}
for lid, (shard, count, tier, label) in sorted(boss_rows.items()):
    clt.append((lid, shard, 0, 100, 0, count, count, f"{label} - {shard_names[shard]} x{count}"))
    rc = REF_CRATE + tier
    clt.append((lid, rc, rc, 100, 0, 1, 1, f"{label} - profession crate T{tier}"))
# PK clash check against existing (non-custom) rows
existing_pk = {(I(r['Entry']), I(r['Item'])) for r in q(
    "SELECT Entry, Item FROM creature_loot_template WHERE Item IN (%s)" % ','.join(str(x[1]) for x in clt))}
clash = [x for x in clt if (x[0], x[1]) in existing_pk and x[1] not in (100600, 100602, 100604) and x[2] not in ref_set]
assert not clash, clash

golt = []
for lid, m, fin, hc, label in CHESTS:
    exp = MAPS[m][1]
    count = (2 if fin else 1) + (1 if hc else 0)
    shard = SHARD[exp]
    golt.append((lid, shard, 0, 100, 0, count, count, f"{label} - {shard_names[shard]} x{count}"))
    ctier = 6 if exp == 1 else 7
    rc = REF_CRATE + ctier
    golt.append((lid, rc, rc, 100, 0, 1, 1, f"{label} - profession crate T{ctier}"))

# ---------------------------------------------------------------- quests
QUEST_TIERS = {  # tier: (MinLevel, MaxLevel, QuestLevel, shard expansion)
    1: (1, 15, 10, 0), 2: (10, 30, 20, 0), 3: (25, 40, 35, 0), 4: (35, 50, 45, 0), 5: (45, 0, 55, 0),
    6: (58, 0, 65, 1), 7: (68, 0, 75, 2),
}
CLASSIC_GIVERS = [14722, 14723, 14725, 20604, 14726, 14729, 14728, 20612]  # cloth quartermasters
OUTLAND_GIVER, NORTHREND_GIVER = 21655, 32287
quests = {100400 + t: t for t in QUEST_TIERS}

def esc(s):
    return s.replace("\\", "\\\\").replace("'", "''")

def vals(rows):
    out = []
    for r in rows:
        parts = []
        for v in r:
            if isinstance(v, str):
                parts.append(f"'{esc(v)}'")
            elif isinstance(v, float):
                parts.append(('%.2f' % v).rstrip('0').rstrip('.'))
            else:
                parts.append(str(v))
        out.append('(' + ','.join(parts) + ')')
    return ',\n'.join(out) + ';'

def idlist(xs):
    xs = sorted(set(xs))
    lines, cur = [], []
    for x in xs:
        cur.append(str(x))
        if len(cur) == 14:
            lines.append(', '.join(cur))
            cur = []
    if cur:
        lines.append(', '.join(cur))
    return ', '.join(lines)

def insert(table, cols, rows, chunk=100000):
    s = []
    for i in range(0, len(rows), chunk):
        s.append(f"INSERT INTO `{table}` ({', '.join('`%s`' % c for c in cols)}) VALUES\n" + vals(rows[i:i + chunk]))
    return '\n'.join(s)

L = []
L.append("""-- Dungeon loot rework, phase 1 (design/features/content-scaling.md "Loot rework phase 1").
--   1. Themed trash mats: 5-player dungeon trash of the Miner family (troggs, kobolds, earth/fire
--      elementals, giants, mechanical) or Herbalist family (plant creatures) rolls a reference of its
--      crate tier's base mats (35%, 1-2) and, separately, of the crate's rare pool (2%, 1);
--      non-elite swarm adds roll 12% / 1%.
--   2. Relic Shards 100600 / 100602 / 100604 drop from every dungeon boss of their expansion:
--      1 per boss, 2 from the final boss, +1 on heroic; every boss also drops one profession crate
--      (random family, Woodcutter withheld) of its tier. Boss gear drops are kept (open decision).
--   3. "Relic Exchange" repeatable quests 100401-100407: 1 shard -> choice of 6 crates of a tier.
-- Generated from acore_world + Map.dbc / DungeonEncounter.dbc. Existing loot rows are never touched:
-- every DELETE names only custom ids (reference ids 9100001-9100207, shard items, quest ids).
-- Re-runnable.
""")
L.append("-- Relic Shards (class 7 Trade Goods / subclass 11 Other, rare, BoP, stack 100, no vendor value)")
L.append("DELETE FROM `item_template` WHERE `entry` IN (100600, 100602, 100604);")
item_cols = ['entry', 'class', 'subclass', 'SoundOverrideSubclass', 'name', 'displayid', 'Quality', 'Flags',
             'BuyCount', 'BuyPrice', 'SellPrice', 'InventoryType', 'ItemLevel', 'RequiredLevel', 'maxcount',
             'stackable', 'bonding', 'description', 'Material', 'VerifiedBuild']
L.append(insert('item_template', item_cols, [
    (100600, 7, 11, -1, 'Azerothian Relic Shard', 35403, 3, 0, 1, 0, 0, 0, 30, 0, 0, 100, 1,
     "Broken from a relic guarded by the lords of Azeroth's dungeons.", 2, 0),
    (100602, 7, 11, -1, 'Outland Relic Shard', 39198, 3, 0, 1, 0, 0, 0, 65, 0, 0, 100, 1,
     "Broken from a relic guarded by the lords of Outland's dungeons.", 2, 0),
    (100604, 7, 11, -1, 'Northrend Relic Shard', 56459, 3, 0, 1, 0, 0, 0, 75, 0, 0, 100, 1,
     "Broken from a relic guarded by the lords of Northrend's dungeons.", 2, 0),
]))
L.append("")
L.append(f"-- Reference loot: {REF_BASE} + family*10 + tier = trash base mats (one per roll, weighted like the")
L.append(f"-- crate's base counts, 1-2); {REF_RARE} + family*10 + tier = trash rare (crate rare pool, same")
L.append(f"-- relative odds, 1); {REF_CRATE} + tier = boss crate (one of the 6 playable families, equal odds).")
L.append(f"DELETE FROM `reference_loot_template` WHERE `Entry` IN ({idlist(ref_ids)});")
L.append(insert('reference_loot_template', ['Entry', 'Item', 'Reference', 'Chance', 'QuestRequired', 'LootMode',
                                             'GroupId', 'MinCount', 'MaxCount', 'Comment'],
                [(a, b, 0, float(c), 0, 1, g, mn, mx, cm) for a, b, c, g, mn, mx, cm in ref_rows]))
L.append("")
# Frozen at first generation (before the file was applied): templates that had lootid 0.
LOOTID_FIX_FROZEN = {9035, 13743, 26793, 27973, 28585, 30416, 30528, 30970, 31369, 31453, 36874}
fix = sorted(lootid_fix | LOOTID_FIX_FROZEN)
L.append("-- Templates with lootid 0 get their own entry as lootid (no rows existed under these entries).")
L.append(f"UPDATE `creature_template` SET `lootid` = `entry` WHERE `lootid` = 0 AND `entry` IN ({idlist(fix)});")
L.append("")
L.append("-- Hook-up rows. Trash rows are owned by their reference ids; boss shard rows by (lootid, shard item).")
L.append(f"DELETE FROM `creature_loot_template` WHERE `Reference` IN ({idlist(ref_ids)});")
boss_lids = sorted(boss_rows)
L.append(f"DELETE FROM `creature_loot_template` WHERE `Item` IN (100600, 100602, 100604) AND `Entry` IN ({idlist(boss_lids)});")
clt_cols = ['Entry', 'Item', 'Reference', 'Chance', 'QuestRequired', 'LootMode', 'GroupId', 'MinCount', 'MaxCount', 'Comment']
L.append(insert('creature_loot_template', clt_cols,
                [(a, b, r, float(c), 0, 1, g, mn, mx, cm) for a, b, r, c, g, mn, mx, cm in clt]))
L.append("")
L.append("-- Boss loot that lives in a chest (spell-credit encounters): same shards + crate.")
L.append(f"DELETE FROM `gameobject_loot_template` WHERE `Reference` IN ({REF_CRATE + 6}, {REF_CRATE + 7}) AND `Entry` IN ({idlist([g[0] for g in golt])});")
L.append(f"DELETE FROM `gameobject_loot_template` WHERE `Item` IN (100602, 100604) AND `Entry` IN ({idlist([g[0] for g in golt])});")
L.append(insert('gameobject_loot_template', clt_cols,
                [(a, b, r, float(c), 0, 1, g, mn, mx, cm) for a, b, r, c, g, mn, mx, cm in golt]))
L.append("")

# quests
qids = sorted(quests)
L.append("-- Relic Exchange: repeatable, 1 shard -> choice of the 6 playable crate families of the tier.")
L.append(f"DELETE FROM `quest_template` WHERE `ID` IN ({idlist(qids)});")
qcols = ['ID', 'QuestType', 'QuestLevel', 'MinLevel', 'QuestSortID', 'QuestInfoID', 'SuggestedGroupNum',
         'RewardXPDifficulty', 'RewardMoney', 'Flags',
         'RewardChoiceItemID1', 'RewardChoiceItemQuantity1', 'RewardChoiceItemID2', 'RewardChoiceItemQuantity2',
         'RewardChoiceItemID3', 'RewardChoiceItemQuantity3', 'RewardChoiceItemID4', 'RewardChoiceItemQuantity4',
         'RewardChoiceItemID5', 'RewardChoiceItemQuantity5', 'RewardChoiceItemID6', 'RewardChoiceItemQuantity6',
         'LogTitle', 'LogDescription', 'QuestDescription', 'QuestCompletionLog',
         'RequiredItemId1', 'RequiredItemCount1']
SHARD_LORE = {0: ('Azerothian', "the old kingdoms of Azeroth"), 1: ('Outland', "the broken halls of Outland"),
              2: ('Northrend', "the frozen vaults of Northrend")}
qrows = []
for qid in qids:
    t = quests[qid]
    mn, mx, ql, exp = QUEST_TIERS[t]
    sname, where = SHARD_LORE[exp]
    art = 'a' if sname == 'Northrend' else 'an'
    choices = []
    for f in PLAYABLE_FAMILIES:
        choices += [100000 + f * 10 + t, 1]
    qrows.append(tuple([qid, 2, ql, mn, 0, 0, 0, 0, 0, 0] + choices + [
        f'Relic Exchange (Tier {t})',
        f'Bring {art} {sname} Relic Shard to exchange it for a profession crate.',
        f"Shards of relics taken from {where} fetch a fair price, $N. Collectors pay well for them, and I "
        f"pay in goods.$B$BBring me one {sname} Relic Shard and pick a crate of materials for your trade.",
        f'Return with {art} {sname} Relic Shard.', SHARD[exp], 1]))
L.append(insert('quest_template', qcols, qrows))
L.append(f"DELETE FROM `quest_template_addon` WHERE `ID` IN ({idlist(qids)});")
L.append(insert('quest_template_addon', ['ID', 'MaxLevel', 'SpecialFlags'],
                [(qid, QUEST_TIERS[quests[qid]][1], 1) for qid in qids]))
L.append(f"DELETE FROM `quest_request_items` WHERE `ID` IN ({idlist(qids)});")
L.append(insert('quest_request_items', ['ID', 'EmoteOnComplete', 'EmoteOnIncomplete', 'CompletionText'],
                [(qid, 1, 1, 'Found another shard, $N?') for qid in qids]))
L.append(f"DELETE FROM `quest_offer_reward` WHERE `ID` IN ({idlist(qids)});")
L.append(insert('quest_offer_reward', ['ID', 'Emote1', 'RewardText'],
                [(qid, 1, 'A fine piece. Choose your crate.') for qid in qids]))
giv = []
for qid in qids:
    t = quests[qid]
    for npc in (CLASSIC_GIVERS if t <= 5 else [OUTLAND_GIVER] if t == 6 else [NORTHREND_GIVER]):
        giv.append((npc, qid))
L.append(f"DELETE FROM `creature_queststarter` WHERE `quest` IN ({idlist(qids)});")
L.append(insert('creature_queststarter', ['id', 'quest'], giv))
L.append(f"DELETE FROM `creature_questender` WHERE `quest` IN ({idlist(qids)});")
L.append(insert('creature_questender', ['id', 'quest'], giv))
L.append("-- Shattrath (Nakodu, Lower City Quartermaster) and Dalaran (Archmage Alvareaux, Kirin Tor Quartermaster)")
L.append("-- become quest givers; the 8 capital cloth quartermasters already are.")
L.append(f"UPDATE `creature_template` SET `npcflag` = `npcflag` | 2 WHERE `entry` IN ({OUTLAND_GIVER}, {NORTHREND_GIVER});")
L.append("-- The quest reward rework must never transform these quests.")
L.append(f"DELETE FROM `custom_quest_reward_exempt` WHERE `QuestID` IN ({idlist(qids)});")
L.append(insert('custom_quest_reward_exempt', ['QuestID', 'Reason'],
                [(qid, 'Relic Exchange (shard -> crate), dungeon loot rework') for qid in qids]))

open(sys.argv[1], 'w').write('\n'.join(L) + '\n')

# ---------------------------------------------------------------- report
inv = {}
for e, ft in trash.items():
    inv[e] = ft
def per_map(m):
    themed = 0
    mats = 0.0
    rares = 0.0
    rows = []
    for e, mp in inmap.items():
        if m in mp and e in trash and eff_lootid(e) in trash_rows:
            f, t = trash[e]
            themed += mp[m]
            mats += mp[m] * (TRASH_BASE_CHANCE if elite[e] else TRASH_BASE_CHANCE_NONELITE) / 100 * 1.5
            rares += mp[m] * (TRASH_RARE_CHANCE if elite[e] else TRASH_RARE_CHANCE_NONELITE) / 100
            rows.append((ct[e]['name'], e, FAM_NAME[f], t, mp[m], 'elite' if elite[e] else 'non-elite'))
    bl = [(ct[e]['name'], e, b['final'], b['tier']) for e, b in bosses.items() if b['map'] == m]
    return dict(themed_spawns=themed, expected_mats=round(mats, 1),
                expected_rares=round(rares, 2), mobs=sorted(rows), bosses=sorted(bl),
                shards_normal=sum(2 if x[2] else 1 for x in bl if not bosses[x[1]].get('heroic_only')))
rep = dict(report)
rep['counts'] = dict(trash_entries=len(trash), trash_lootids=len(trash_rows), boss_entries=len(bosses),
                     boss_lootids=len(boss_rows), lootid_fix=len(fix), ref_rows=len(ref_rows), clt_rows=len(clt),
                     golt_rows=len(golt), ref_ids=len(ref_ids))
rep['maps'] = {f"{m} {MAPS[m][0]}": per_map(m) for m in sorted(MAPS)}
rep['family_tier'] = {f"{FAM_NAME[f]} T{t}": sum(1 for v in trash_rows.values() if v[:2] == (f, t)) for f, t in used_ft}
rep['lootid_fix'] = [f"{e} {ct[e]['name']}" for e in fix]
json.dump(rep, open(sys.argv[2], 'w'), indent=1)
