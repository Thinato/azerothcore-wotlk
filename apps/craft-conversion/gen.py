"""Craft conversion: boss gear and non-boss blue/epic gear in the loot tables become recipe drops.

Usage: python3 gen.py <out.sql> <revert.sql> <report.json>

Reads the world DB (stock loot reconstructed from the conversion's own backup tables when it is already
applied) and the client DBCs in ~/acore-extract/dbc. Recipe and token ids are pinned in ids.json (gear item ->
recipe id, map -> token id); new gear items and new instances get the next free id.
Design: design/features/content-scaling.md ("Craft conversion"), decisions in design/DECISIONS.md (2026-12-19).
"""
import json
import os
import re
import sys
from collections import Counter, defaultdict

from data import (HERE, LOOT_TABLES, BACKUP_LOOT, BACKUP_ITEM, BACKUP_VENDOR, BACKUP_CONDITION, CONDITION_SOURCE,
                  WARNINGS, q, instance_maps, load_loot, load_items, load_creatures, load_gameobjects,
                  load_encounters, load_vendors, extended_costs, SpellDbc, spell_columns)
from classify import Context, CHEST_MAPS
from convert import Conversion, ineligible_reason
from recipes import (PROFESSIONS, GUN_TEMPLATE, profession, craft_template, expansion_guess, mat_tier, skill_for,
                     base_reagents, merge, SHARD, ESSENCE, RARE, DUNGEON_TOKENS, RAID_TOKENS, RAID_DIFF_EXTRA)
from tokens import TOKENS, ESSENCES, RAGEFIRE_MAP, RAGEFIRE_EMBER, TOKEN_FIRST, TOKEN_LAST

RECIPE_FIRST, RECIPE_LAST = 110000, 119999
RFC_RECIPES = {14151: 101000, 14145: 101001, 14147: 101002, 14150: 101003, 14148: 101004, 14149: 101005}
IDS_FILE = os.path.join(HERE, 'ids.json')

# Raid token / essence drops per boss loot (non-final, final); +RAID_DIFF_EXTRA tokens on 25-man / heroic,
# +1 essence on any 25-man or heroic difficulty.
RAID_BOSS_TOKENS = (3, 5)
RAID_BOSS_ESSENCES = (2, 4)
TIER_ESSENCES = 2
RECIPE_SELL_FRACTION = 10     # recipe sells for 1/10 of the item it teaches
RECIPE_SELL_FLOOR = 2         # ... but at least 2 copper x recipe item level squared (ilvl 20: 8s, ilvl 80: 1.28g)
BIND_NONE, BIND_PICKUP, BIND_EQUIP = 0, 1, 2

CHUNK = 500
# Tier tokens: class 15 boss drops spent at vendors on gear. The name match also catches tokens whose drop is
# missing from this DB (Gauntlets of the Lost *, only in an unreferenced reference table).
TIER_TOKEN_NAME = re.compile(r"of the (Fallen|Vanquished|Forgotten|Lost|Wayward|Grand) |Mark of Sanctification|"
                             r"^Trophy of the Crusade$")


# ------------------------------------------------------------------------------------------------ SQL helpers
def esc(s):
    return s.replace("\\", "\\\\").replace("'", "''")


def lit(v):
    if v is None:
        return 'NULL'
    if isinstance(v, str):
        return "'%s'" % esc(v)
    if isinstance(v, float):
        return repr(v)
    return str(v)


def insert(table, cols, rows, keys):
    """Chunked INSERTs. Each chunk is preceded by a one-line DELETE of exactly its keys (codestyle-sql: the line
    before an INSERT must be its DELETE). keys = column names forming the key, a prefix of cols."""
    out = []
    k = len(keys)
    for i in range(0, len(rows), CHUNK):
        chunk = rows[i:i + CHUNK]
        if k == 1:
            out.append(f"DELETE FROM `{table}` WHERE `{keys[0]}` IN ({','.join(lit(r[0]) for r in chunk)});")
        else:
            tup = ','.join('(' + ','.join(lit(v) for v in r[:k]) + ')' for r in chunk)
            out.append(f"DELETE FROM `{table}` WHERE ({', '.join('`%s`' % c for c in keys)}) IN ({tup});")
        out.append(f"INSERT INTO `{table}` ({', '.join('`%s`' % c for c in cols)}) VALUES")
        out.append(',\n'.join('(' + ','.join(lit(v) for v in r) + ')' for r in chunk) + ';')
    return out


def idlist(xs):
    xs = sorted(set(xs))
    lines, cur = [], []
    for x in xs:
        cur.append(str(x))
        if len(cur) == 16:
            lines.append(','.join(cur))
            cur = []
    if cur:
        lines.append(','.join(cur))
    return ',\n'.join(lines)


def article(name):
    low = name.lower()
    if low.startswith(('the ', 'a ', 'an ')) or ',' in name or "'s " in name or name.endswith('s'):
        return ''
    return 'an ' if low[0] in 'aeiou' else 'a '


COND_COLS = ['SourceTypeOrReferenceId', 'SourceGroup', 'SourceEntry', 'SourceId', 'ElseGroup',
             'ConditionTypeOrReference', 'ConditionTarget', 'ConditionValue1', 'ConditionValue2', 'ConditionValue3',
             'NegativeCondition', 'ErrorType', 'ErrorTextId', 'ScriptName', 'Comment']
COND_KEY = COND_COLS[:10]


def cond_on(a, b, entry='SourceEntry'):
    """Join on the conditions primary key; `entry` names b's column matched against a.SourceEntry."""
    return ' AND '.join(f"`{a}`.`{c}` = `{b}`.`{entry if c == 'SourceEntry' else c}`" for c in COND_KEY)


def cols(alias, names):
    return ', '.join(f"`{alias}`.`{c}`" if alias else f"`{c}`" for c in names)


def undo_lines():
    """Put the DB back in stock state from the backup and registry tables (start of the file, and revert.sql)."""
    U = []
    for t in LOOT_TABLES:
        T = f"{t}_loot_template"
        U.append(f"DELETE `t` FROM `{T}` `t` JOIN `custom_craft_added_loot` `a` ON `a`.`TableName` = '{t}' AND "
                 "`a`.`Entry` = `t`.`Entry` AND `a`.`Item` = `t`.`Item` AND `t`.`Reference` = 0;")
    for t in LOOT_TABLES:
        T = f"{t}_loot_template"
        U.append(f"DELETE `t` FROM `{T}` `t` JOIN `{BACKUP_LOOT}` `b` ON `b`.`TableName` = '{t}' AND `b`.`Entry` = "
                 "`t`.`Entry` AND `b`.`NewItem` = `t`.`Item` AND `b`.`Reference` = `t`.`Reference` AND `b`.`GroupId` "
                 "= `t`.`GroupId`;")
        U.append(f"DELETE `t` FROM `{T}` `t` JOIN `{BACKUP_LOOT}` `b` ON `b`.`TableName` = '{t}' AND `b`.`Entry` = "
                 "`t`.`Entry` AND `b`.`Item` = `t`.`Item` AND `b`.`Reference` = `t`.`Reference` AND `b`.`GroupId` = "
                 "`t`.`GroupId`;")
        U.append(f"INSERT INTO `{T}` (`Entry`, `Item`, `Reference`, `Chance`, `QuestRequired`, `LootMode`, `GroupId`, "
                 "`MinCount`, `MaxCount`, `Comment`) SELECT `Entry`, `Item`, `Reference`, `Chance`, `QuestRequired`, "
                 f"`LootMode`, `GroupId`, `MinCount`, `MaxCount`, `Comment` FROM `{BACKUP_LOOT}` WHERE `TableName` = "
                 f"'{t}';")
    U.append(f"DELETE `c` FROM `conditions` `c` JOIN `{BACKUP_CONDITION}` `b` ON {cond_on('c', 'b', 'NewEntry')};")
    U.append(f"DELETE `c` FROM `conditions` `c` JOIN `{BACKUP_CONDITION}` `b` ON {cond_on('c', 'b')};")
    U.append(f"INSERT INTO `conditions` ({cols('', COND_COLS)}) SELECT {cols('', COND_COLS)} FROM "
             f"`{BACKUP_CONDITION}`;")
    U.append(f"UPDATE `item_template` `i` JOIN `{BACKUP_ITEM}` `b` ON `b`.`entry` = `i`.`entry` SET `i`.`bonding` = "
             "`b`.`bonding`;")
    U.append("DELETE `v` FROM `npc_vendor` `v` JOIN `custom_craft_recipe` `r` ON `r`.`RecipeItem` = `v`.`item` AND "
             "`r`.`Custom` = 1 AND `v`.`ExtendedCost` = 0;")
    U.append(f"DELETE `v` FROM `npc_vendor` `v` JOIN `{BACKUP_VENDOR}` `b` ON `b`.`entry` = `v`.`entry` AND "
             "`b`.`item` = `v`.`item` AND `b`.`ExtendedCost` = `v`.`ExtendedCost`;")
    U.append("INSERT INTO `npc_vendor` (`entry`, `slot`, `item`, `maxcount`, `incrtime`, `ExtendedCost`, "
             "`VerifiedBuild`) SELECT `entry`, `slot`, `item`, `maxcount`, `incrtime`, `ExtendedCost`, "
             f"`VerifiedBuild` FROM `{BACKUP_VENDOR}`;")
    U.append("DELETE `i` FROM `item_template` `i` JOIN `custom_craft_recipe` `r` ON `r`.`RecipeItem` = `i`.`entry` "
             "AND `r`.`Custom` = 1;")
    U.append("DELETE `s` FROM `spell_dbc` `s` JOIN `custom_craft_recipe` `r` ON `r`.`Spell` = `s`.`ID` AND "
             "`r`.`Custom` = 1;")
    U.append("DELETE `s` FROM `skilllineability_dbc` `s` JOIN `custom_craft_recipe` `r` ON `r`.`Spell` = `s`.`ID` "
             "AND `r`.`Custom` = 1;")
    return U


def recipe_ilvl(skill):
    """Stock recipe item level by required skill (300 -> 60, 375 -> 74, 450 -> 82)."""
    if skill <= 300:
        return max(1, skill // 5)
    if skill <= 375:
        return 60 + (skill - 300) * 14 // 75
    return 74 + (skill - 375) * 8 // 75


# ------------------------------------------------------------------------------------------------ main
def main(out_sql, out_revert, out_report):
    report = defaultdict(list)
    inst = instance_maps()
    rows = load_loot()
    items = load_items()
    ct, cspawn = load_creatures()
    gt, gspawn = load_gameobjects()
    enc = load_encounters()
    cx = Context(inst, rows, items, ct, cspawn, gt, gspawn, enc, report)
    cv = Conversion(cx, items, report)
    spells = SpellDbc()
    scols = spell_columns()
    ecost = extended_costs()
    vendors = load_vendors()

    # ------------------------------------------------------------------ tier tokens and the pieces they buy
    boss_items = set()
    for t in LOOT_TABLES:
        for r in rows[t]:
            if r['Reference']:
                continue
            ctx = cx.context(t, r['Entry'])
            if ctx['boss'] if t != 'reference' else (ctx['boss'] and not ctx['nonboss']):
                boss_items.add(r['Item'])
    tier_pieces = {}
    removed_vendor = []
    for v in sorted(vendors, key=lambda v: (v['ExtendedCost'], v['entry'], v['item'])):
        e = ecost.get(v['ExtendedCost'])
        it = items.get(v['item'])
        if not e or not it or it['class'] not in (2, 4):
            continue
        toks = [i for i, c in e['items'] if items.get(i, {}).get('class') == 15
                and (i in boss_items or TIER_TOKEN_NAME.search(items[i]['name']))]
        if not toks:
            continue
        why = ineligible_reason(it)
        if why or not profession(it, spells) or e['honor'] or e['arena']:
            report['tier_exchange_kept'].append(f"vendor {v['entry']} item {v['item']} {it['name']}: "
                                                f"{why or 'no profession or honor/arena cost'}")
            continue
        removed_vendor.append(v)
        p = tier_pieces.setdefault(v['item'], dict(cost=e['items'], token=toks[0], vendors=[]))
        p['vendors'].append((v['entry'], v['slot']))
    tier_tokens = sorted({p['token'] for p in tier_pieces.values()})

    # ------------------------------------------------------------------ per-item plan
    stock_recipe = {}
    for e, it in items.items():
        if (it['class'] == 9 and it['spellid_1'] == 483 and it['spellid_2'] and e < 100000
                and spells.has(it['spellid_2'])):
            raw = spells.raw(it['spellid_2'])
            if raw[71] in (24, 157) and raw[107]:
                stock_recipe.setdefault(raw[107], e)

    gear = sorted(set(cv.converted) | set(tier_pieces))
    plans = {}
    for i in gear:
        it = items[i]
        prof = profession(it, spells)
        if not prof:
            report['no_profession'].append(f"{i} {it['name']} class {it['class']}/{it['subclass']} inv "
                                           f"{it['InventoryType']}")
            continue
        inf = cv.info[i]
        boss = inf['boss']
        raid = sorted((k for k in boss if inst[k[0]][2] == 'raid'), key=lambda k: (-boss[k], k))
        dung = sorted((k for k in boss if inst[k[0]][2] == 'dungeon'), key=lambda k: (-boss[k], k))
        if i in tier_pieces:
            kind, src = 'tier', None
            exp = 1 if it['ItemLevel'] <= 164 else 2
        elif inf['nonboss'] or not (raid or dung):
            kind, src = 'world', None
            im = {inst[m][1] for m in inf['maps'] if m in inst}
            exp = im.pop() if len(im) == 1 else expansion_guess(it)
        elif raid:
            kind, src = 'raid', raid[0]
            exp = inst[src[0]][1]
        else:
            kind, src = 'dungeon', dung[0]
            exp = inst[src[0]][1]
        plans[i] = dict(item=i, prof=prof, kind=kind, src=src, exp=exp, quality=it['Quality'])

    # ------------------------------------------------------------------ instance tokens
    shard_rows = []
    for t in ('creature', 'gameobject'):
        for x in q(f"SELECT Entry, Item, MinCount, Comment FROM `{t}_loot_template` "
                   "WHERE Item IN (100600, 100602, 100604)"):
            shard_rows.append((t, int(x['Entry']), int(x['MinCount']), x['Comment']))

    def holder_info(t, entry):
        """(map, max difficulty slot, final, label) of a boss loot holder."""
        if (t, entry) in cx.src and cx.src[(t, entry)]['bossinfo']:
            bi = cx.src[(t, entry)]['bossinfo']
            maps = sorted({b[0] for b in bi})
            return maps[0], max(b[1] for b in bi), any(b[2] for b in bi), bi[0][3]
        if t == 'creature':
            for e, c in sorted(ct.items()):
                if c['lootid'] == entry and e in cx.boss_entries:
                    r, sl = cx.boss_entries[e]
                    return cx.boss[r]['map'], sl, cx.boss[r]['final'], c['name']
        else:
            for g in sorted(gt.values(), key=lambda g: g['entry']):
                if g['loot'] == entry:
                    maps = {CHEST_MAPS[g['entry']]} if g['entry'] in CHEST_MAPS else gspawn.get(g['entry'], set())
                    im = sorted(m for m in maps if m in inst)
                    if im:
                        return im[0], 0, False, g['name']
        return None

    token_maps = {p['src'][0] for p in plans.values() if p['src']}
    dungeon_holders = []
    for t, entry, count, comment in shard_rows:
        h = holder_info(t, entry)
        if not h:
            report['shard_holder_without_map'].append(f"{t} {entry} {comment}")
            continue
        dungeon_holders.append((t, entry, count, h))
        token_maps.add(h[0])
    ids = json.load(open(IDS_FILE)) if os.path.exists(IDS_FILE) else {}
    recipe_ids = {int(k): v for k, v in ids.get('recipes', {}).items()}
    token_ids = {int(k): v for k, v in ids.get('tokens', {}).items()}   # pinned: a new instance never shifts them
    token_of = {RAGEFIRE_MAP: RAGEFIRE_EMBER}
    nxt = max(set(token_ids.values()) | {TOKEN_FIRST - 1}) + 1
    for m in sorted(token_maps):
        if m == RAGEFIRE_MAP:
            continue
        assert m in TOKENS, f"no token defined for map {m} {inst[m][0]}"
        if m not in token_ids:
            token_ids[m] = nxt
            nxt += 1
        token_of[m] = token_ids[m]
    assert max(token_ids.values()) <= TOKEN_LAST

    # raid holders: boss loot in raid maps that now drops recipes (directly or through boss-only references)
    holders = set()
    for t, r in cv.rows:
        if r['Item'] not in plans:
            continue
        if t == 'reference':
            d = cx.ref[r['Entry']]
            if d['boss'] and not d['nonboss']:
                holders |= {u for u in d['users'] if cx.src[u]['boss']}
        elif cx.src[(t, r['Entry'])]['boss']:
            holders.add((t, r['Entry']))
    raid_holders = []
    for key in sorted(holders):
        h = holder_info(*key)
        if h and inst[h[0]][2] == 'raid':
            raid_holders.append((key[0], key[1], h))
    # dungeon boss loot without a Relic Shard row (event and heroic chests): tokens as a shard would drop there
    dungeon_keys = {(t, e) for t, e, _, _ in dungeon_holders}
    for key in sorted(holders):
        h = holder_info(*key)
        if h and inst[h[0]][2] == 'dungeon' and key not in dungeon_keys and h[0] != RAGEFIRE_MAP:
            n = 1 + (1 if h[2] else 0) + (1 if h[1] >= 1 else 0)
            dungeon_holders.append((key[0], key[1], n, h))
            report['dungeon_token_drop_without_shard'].append(f"{key} {h[3]} map {h[0]} x{n}")

    # ------------------------------------------------------------------ recipe ids
    nxt_id = max(set(recipe_ids.values()) | {RECIPE_FIRST - 1}) + 1
    for i in sorted(plans):
        p = plans[i]
        if i in RFC_RECIPES:
            p['recipe'], p['custom'] = RFC_RECIPES[i], False
        elif i in stock_recipe:
            p['recipe'], p['custom'] = stock_recipe[i], False
        else:
            if i not in recipe_ids:
                recipe_ids[i] = nxt_id
                nxt_id += 1
            p['recipe'], p['custom'] = recipe_ids[i], True
    assert nxt_id - 1 <= RECIPE_LAST
    with open(IDS_FILE, 'w') as f:
        json.dump({'tokens': {str(k): token_ids[k] for k in sorted(token_ids)},
                   'recipes': {str(k): recipe_ids[k] for k in sorted(recipe_ids)}}, f, indent=0)
        f.write('\n')

    # ------------------------------------------------------------------ costs
    for i, p in plans.items():
        it = items[i]
        qual = min(4, it['Quality'])
        tier = mat_tier(it, p['exp'])
        reag = base_reagents(p['prof'], it, tier, 4 if p['kind'] == 'tier' else qual)
        if p['kind'] == 'dungeon':
            m, slot, final = p['src']
            n = DUNGEON_TOKENS[qual] + (1 if qual == 4 and final else 0) + (2 if slot >= 1 else 0)
            reag.append((token_of[m], n))
            if qual >= 3:
                reag.append((SHARD[p['exp']], 1))
        elif p['kind'] == 'raid':
            m, slot, final = p['src']
            reag.append((token_of[m], RAID_TOKENS[qual] + RAID_DIFF_EXTRA[slot]))
            reag.append((ESSENCE[p['exp']], 2 if (qual == 4 and slot >= 1) else 1))
        elif p['kind'] == 'tier':
            reag += list(tier_pieces[i]['cost'])
            reag.append((ESSENCE[p['exp']], TIER_ESSENCES))
        elif qual == 4:
            reag.append((RARE[tier - 1], 1))
        reag = merge(reag)
        assert len(reag) <= 8, (i, reag)
        p['tier'] = tier
        p['reagents'] = reag
        p['skill'] = skill_for(it, p['exp'])

    # ------------------------------------------------------------------ loot rows
    def recipe_name(p):
        if p['custom']:
            return f"{PROFESSIONS[p['prof']]['prefix']}: {items[p['item']]['name']}"
        return items[p['recipe']]['name']

    def row_label(t, entry):
        if t in ('creature', 'gameobject'):
            return cx.src[(t, entry)]['label'] or f"{t} loot {entry}"
        if t == 'item':
            return items[entry]['name'] if entry in items else f"item loot {entry}"
        if t != 'reference':
            return f"{t.capitalize()} loot {entry}"
        d = cx.ref[entry]
        if d['boss'] and not d['nonboss']:
            labels = sorted({cx.src[u]['label'] for u in d['users'] if cx.src[u]['label']})
            if len(labels) == 1:
                return labels[0]
            maps = {m for m in d['maps'] if m in inst}
            if len(maps) == 1:
                return inst[maps.pop()][0]
        return 'World drop'

    stock_keys = {t: {(r['Entry'], r['Item'], r['Reference'], r['GroupId']) for r in rows[t]} for t in LOOT_TABLES}
    tmp_loot = []
    new_keys = set()
    for t, r in sorted(cv.rows, key=lambda x: (x[0], x[1]['Entry'], x[1]['Item'], x[1]['GroupId'])):
        p = plans.get(r['Item'])
        if not p:
            continue
        nk = (r['Entry'], p['recipe'], r['Reference'], r['GroupId'])
        if nk in stock_keys[t] or (t,) + nk in new_keys:
            report['loot_row_key_clash'].append(f"{t} {r} -> {p['recipe']} (kept as gear)")
            continue
        new_keys.add((t,) + nk)
        com = f"{row_label(t, r['Entry'])} - {recipe_name(p)}"
        tmp_loot.append((t, CONDITION_SOURCE[t], r['Entry'], r['Item'], r['Reference'], r['GroupId'], p['recipe'],
                         com[:255]))

    added_loot = []   # (table, Entry, Item, count, comment)
    for t, entry, count, h in sorted(dungeon_holders):
        if h[0] == RAGEFIRE_MAP:
            continue
        tok = token_of[h[0]]
        added_loot.append((t, entry, tok, count, f"{h[3]} - {TOKENS[h[0]][0]} x{count}"))
    for t, entry, h in raid_holders:
        m, slot, final, label = h
        n = RAID_BOSS_TOKENS[1 if final else 0] + RAID_DIFF_EXTRA[slot]
        ne = RAID_BOSS_ESSENCES[1 if final else 0] + (1 if slot >= 1 else 0)
        added_loot.append((t, entry, token_of[m], n, f"{label} - {TOKENS[m][0]} x{n}"))
        ess = ESSENCES[inst[m][1]]
        added_loot.append((t, entry, ess[0], ne, f"{label} - {ess[1]} x{ne}"))
    for t, entry, item, n, _ in added_loot:
        assert (entry, item, 0, 0) not in stock_keys[t], (t, entry, item)
    seen = set()
    for t, entry, item, n, _ in added_loot:
        assert (t, entry, item) not in seen, (t, entry, item)
        seen.add((t, entry, item))

    # ------------------------------------------------------------------ binding
    bonding = {}
    for i, p in plans.items():
        it = items[i]
        if p['kind'] == 'tier' or i not in cv.info:
            continue
        kinds = cx.map_kinds(cv.info[i]['maps'])
        if p['kind'] == 'raid' or 'raid' in kinds:
            continue
        if 'dungeon' in kinds and it['bonding'] == BIND_PICKUP:
            bonding[i] = BIND_EQUIP
    for tok in tier_tokens + [100600, 100602, 100604, RAGEFIRE_EMBER]:   # tier tokens, Relic Shards, Ragefire Ember
        if items[tok]['bonding'] != BIND_NONE:
            bonding[tok] = BIND_NONE

    # ------------------------------------------------------------------ vendors
    vendor_rows = []
    seen = set()
    for i in sorted(tier_pieces):
        p = plans[i]
        for vend, slot in tier_pieces[i]['vendors']:
            if (vend, p['recipe']) in seen:
                continue
            seen.add((vend, p['recipe']))
            vendor_rows.append((vend, slot, p['recipe'], 0, 0, 0, 0))
    stock_vendor_keys = {(v['entry'], v['item'], v['ExtendedCost']) for v in vendors}
    for v in vendor_rows:
        assert (v[0], v[2], 0) not in stock_vendor_keys, v

    write_sql(out_sql, out_revert, items, plans, tier_pieces, tier_tokens, token_of, inst, tmp_loot, added_loot,
              bonding, removed_vendor, vendor_rows, spells, scols)

    # ------------------------------------------------------------------ report
    rep = dict(report)
    if WARNINGS:
        rep['stale_backup'] = WARNINGS
        print(f"WARNING: {len(WARNINGS)} backed-up loot rows differ from the DB (upstream edits a re-apply would "
              f"overwrite); see stale_backup in {out_report}", file=sys.stderr)
        for w in WARNINGS[:10]:
            print('  ' + w, file=sys.stderr)
    by_prof = Counter(p['prof'] for p in plans.values() if p['custom'])
    by_exp = Counter(p['exp'] for p in plans.values() if p['custom'])
    by_kind = Counter(p['kind'] for p in plans.values())
    rep['counts'] = dict(
        converted_loot_rows=len(tmp_loot), converted_rows_by_table=dict(Counter(x[0] for x in tmp_loot)),
        gear_items=len(plans), custom_recipes=sum(1 for p in plans.values() if p['custom']),
        recipes_by_profession={PROFESSIONS[k]['name']: v for k, v in sorted(by_prof.items())},
        recipes_by_expansion={['Classic', 'TBC', 'WotLK'][k]: v for k, v in sorted(by_exp.items())},
        recipes_by_source=dict(by_kind), tokens_created=len(token_of) - 1, tier_tokens=len(tier_tokens),
        tier_pieces=len(tier_pieces), vendor_rows_removed=len(removed_vendor), vendor_recipe_rows=len(vendor_rows),
        token_loot_rows=len(added_loot), bonding_changes=len(bonding), kept_gear_rows=dict(cv.kept))
    rep['tokens'] = {f"{m} {inst[m][0]}": [tid, TOKENS[m][0] if m in TOKENS else 'Ragefire Ember']
                     for m, tid in sorted(token_of.items())}
    samples = {}
    for i, p in sorted(plans.items()):
        k = (p['kind'], p['exp'], p['quality'], p['prof'])
        if k not in samples:
            samples[k] = dict(item=f"{i} {items[i]['name']}", recipe=p['recipe'], skill=p['skill'], tier=p['tier'],
                              reagents=[f"{items[r]['name'] if r in items else r} x{n}" for r, n in p['reagents']])
    rep['samples'] = {f"{k[0]} exp{k[1]} q{k[2]} {k[3]}": v for k, v in sorted(samples.items())}
    json.dump(rep, open(out_report, 'w'), indent=1, default=str)
    print(json.dumps(rep['counts'], indent=1))


def write_sql(out_sql, out_revert, items, plans, tier_pieces, tier_tokens, token_of, inst, tmp_loot, added_loot,
              bonding, removed_vendor, vendor_rows, spells, scols):
    custom = sorted((p for p in plans.values() if p['custom']), key=lambda p: p['recipe'])
    recipe_ids = [p['recipe'] for p in custom]
    token_ids = sorted(t for t in token_of.values() if t != RAGEFIRE_EMBER)
    essence_ids = sorted(e[0] for e in ESSENCES.values())
    L = []
    L.append("""-- Craft conversion (design/features/content-scaling.md "Craft conversion", DECISIONS.md 2026-12-19).
-- Generated by apps/craft-conversion/gen.py; do not edit by hand. Revert: apps/craft-conversion/revert.sql.
--   1. Boss gear (dungeon and raid bosses and boss chests, quality green to epic) and blue/epic gear from every
--      other loot table becomes a recipe drop: the loot row keeps its chance, group and reference and drops
--      the item's recipe instead; its loot conditions move with it. Greens and whites from trash, the world,
--      chests and containers stay. Spell loot (craft outputs) and skinning loot are left alone.
--   2. One recipe per item (recipe item = craft spell = skill line ability id, 110000+, ids.json keeps them
--      stable); the Ragefire Chasm pilot recipes 101000-101005 replace their six items.
--   3. Instance tokens 100607+ (one per dungeon or raid) drop from bosses next to the Relic Shards; raid
--      bosses drop tokens and raid Essences 100601/100603/100605.
--   4. Tier tokens stay boss drops and become reagents: every piece a token bought at a vendor is now a craft,
--      its recipe sold by the same vendor; the token exchanges are removed.
--   5. Dungeon-only gear becomes BoE; tier tokens, Relic Shards and the Ragefire Ember become tradeable.
-- Re-runnable: every changed stock row is kept in custom_craft_*_backup (snapshot taken once per row) and is
-- restored before the transform runs again; added rows are listed in custom_craft_added_* and removed first.
""")
    L.append("-- Backup and registry tables")
    L.append(f"""CREATE TABLE IF NOT EXISTS `{BACKUP_LOOT}` (
    `TableName` VARCHAR(32) NOT NULL,
    `Entry` INT UNSIGNED NOT NULL,
    `Item` INT UNSIGNED NOT NULL,
    `Reference` INT NOT NULL,
    `GroupId` TINYINT UNSIGNED NOT NULL,
    `Chance` FLOAT NOT NULL,
    `QuestRequired` TINYINT NOT NULL,
    `LootMode` SMALLINT UNSIGNED NOT NULL,
    `MinCount` TINYINT UNSIGNED NOT NULL,
    `MaxCount` TINYINT UNSIGNED NOT NULL,
    `Comment` VARCHAR(255) NULL,
    `NewItem` INT UNSIGNED NOT NULL,
    `NewComment` VARCHAR(255) NULL,
    PRIMARY KEY (`TableName`, `Entry`, `Item`, `Reference`, `GroupId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Craft conversion: stock loot rows replaced by recipe drops';""")
    L.append(f"""CREATE TABLE IF NOT EXISTS `{BACKUP_ITEM}` (
    `entry` INT UNSIGNED NOT NULL,
    `bonding` TINYINT UNSIGNED NOT NULL,
    PRIMARY KEY (`entry`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Craft conversion: stock item binding';""")
    L.append(f"""CREATE TABLE IF NOT EXISTS `{BACKUP_VENDOR}` (
    `entry` INT UNSIGNED NOT NULL,
    `slot` SMALLINT NOT NULL,
    `item` INT NOT NULL,
    `maxcount` INT UNSIGNED NOT NULL,
    `incrtime` INT UNSIGNED NOT NULL,
    `ExtendedCost` INT UNSIGNED NOT NULL,
    `VerifiedBuild` INT NULL,
    PRIMARY KEY (`entry`, `item`, `ExtendedCost`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Craft conversion: removed tier token exchanges';""")
    L.append(f"""CREATE TABLE IF NOT EXISTS `{BACKUP_CONDITION}` (
    `SourceTypeOrReferenceId` INT NOT NULL,
    `SourceGroup` INT UNSIGNED NOT NULL,
    `SourceEntry` INT NOT NULL,
    `SourceId` INT NOT NULL,
    `ElseGroup` INT UNSIGNED NOT NULL,
    `ConditionTypeOrReference` INT NOT NULL,
    `ConditionTarget` TINYINT UNSIGNED NOT NULL,
    `ConditionValue1` INT UNSIGNED NOT NULL,
    `ConditionValue2` INT UNSIGNED NOT NULL,
    `ConditionValue3` INT UNSIGNED NOT NULL,
    `NegativeCondition` TINYINT UNSIGNED NOT NULL,
    `ErrorType` INT UNSIGNED NOT NULL,
    `ErrorTextId` INT UNSIGNED NOT NULL,
    `ScriptName` CHAR(64) NOT NULL,
    `Comment` VARCHAR(255) NULL,
    `NewEntry` INT NOT NULL,
    PRIMARY KEY (`SourceTypeOrReferenceId`, `SourceGroup`, `SourceEntry`, `SourceId`, `ElseGroup`,
        `ConditionTypeOrReference`, `ConditionTarget`, `ConditionValue1`, `ConditionValue2`, `ConditionValue3`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Craft conversion: loot conditions moved to the recipe';""")
    L.append("""CREATE TABLE IF NOT EXISTS `custom_craft_added_loot` (
    `TableName` VARCHAR(32) NOT NULL,
    `Entry` INT UNSIGNED NOT NULL,
    `Item` INT UNSIGNED NOT NULL,
    PRIMARY KEY (`TableName`, `Entry`, `Item`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Craft conversion: token / essence loot rows it added';""")
    L.append("""CREATE TABLE IF NOT EXISTS `custom_craft_recipe` (
    `GearItem` INT UNSIGNED NOT NULL,
    `RecipeItem` INT UNSIGNED NOT NULL,
    `Spell` INT UNSIGNED NOT NULL,
    `SkillLine` SMALLINT UNSIGNED NOT NULL,
    `Source` VARCHAR(16) NOT NULL,
    `Custom` TINYINT UNSIGNED NOT NULL COMMENT '1 = recipe item, spell and skill line ability made by this file',
    PRIMARY KEY (`GearItem`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Craft conversion: gear item -> recipe';""")
    L.append("")

    # ---------------------------------------------------------------- 1. restore the previous run
    L.append("-- 1. Undo the previous run: remove added rows, put every backed-up stock row back")
    L += undo_lines()
    L.append("")

    # ---------------------------------------------------------------- 2. registries
    L.append("-- 2. Registries for this run")
    L.append("DELETE FROM `custom_craft_recipe`;")
    L += insert('custom_craft_recipe', ['GearItem', 'RecipeItem', 'Spell', 'SkillLine', 'Source', 'Custom'],
                [(p['item'], p['recipe'], p['recipe'] if p['custom'] else 0, PROFESSIONS[p['prof']]['skill'],
                  p['kind'], 1 if p['custom'] else 0) for p in sorted(plans.values(), key=lambda p: p['item'])],
                ['GearItem'])
    L.append("DELETE FROM `custom_craft_added_loot`;")
    L += insert('custom_craft_added_loot', ['TableName', 'Entry', 'Item'],
                [(t, e, i) for t, e, i, _, _ in added_loot], ['TableName', 'Entry', 'Item'])
    L.append("")

    # ---------------------------------------------------------------- 3. loot rows
    L.append(f"-- 3. Loot rows: {len(tmp_loot)} stock rows drop the recipe instead of the item (same chance, group, "
             "reference)")
    L.append("DROP TEMPORARY TABLE IF EXISTS `tmp_craft_loot`;")
    L.append("""CREATE TEMPORARY TABLE `tmp_craft_loot` (
    `TableName` VARCHAR(32) NOT NULL,
    `SourceType` INT NOT NULL,
    `Entry` INT UNSIGNED NOT NULL,
    `Item` INT UNSIGNED NOT NULL,
    `Reference` INT NOT NULL,
    `GroupId` TINYINT UNSIGNED NOT NULL,
    `NewItem` INT UNSIGNED NOT NULL,
    `NewComment` VARCHAR(255) NULL,
    PRIMARY KEY (`TableName`, `Entry`, `Item`, `Reference`, `GroupId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;""")
    L.append("DELETE FROM `tmp_craft_loot`;")
    L += insert('tmp_craft_loot', ['TableName', 'SourceType', 'Entry', 'Item', 'Reference', 'GroupId', 'NewItem',
                                   'NewComment'], tmp_loot,
                ['TableName', 'SourceType', 'Entry', 'Item', 'Reference', 'GroupId'])
    L.append("-- Snapshot (once per row; rows no longer converted were restored above and leave the backup)")
    on = ("`k`.`TableName` = `b`.`TableName` AND `k`.`Entry` = `b`.`Entry` AND `k`.`Item` = `b`.`Item` "
          "AND `k`.`Reference` = `b`.`Reference` AND `k`.`GroupId` = `b`.`GroupId`")
    for t in LOOT_TABLES:
        T = f"{t}_loot_template"
        L.append(f"DELETE `b` FROM `{BACKUP_LOOT}` `b` LEFT JOIN `tmp_craft_loot` `k` ON {on} WHERE `b`.`TableName` = "
                 f"'{t}' AND `k`.`Entry` IS NULL;")
        if not any(x[0] == t for x in tmp_loot):
            continue
        L.append(f"INSERT IGNORE INTO `{BACKUP_LOOT}` (`TableName`, `Entry`, `Item`, `Reference`, `GroupId`, "
                 "`Chance`, `QuestRequired`, `LootMode`, `MinCount`, `MaxCount`, `Comment`, `NewItem`, `NewComment`) "
                 f"SELECT '{t}', `t`.`Entry`, `t`.`Item`, `t`.`Reference`, `t`.`GroupId`, `t`.`Chance`, "
                 "`t`.`QuestRequired`, `t`.`LootMode`, `t`.`MinCount`, `t`.`MaxCount`, `t`.`Comment`, `k`.`NewItem`, "
                 f"`k`.`NewComment` FROM `{T}` `t` JOIN `tmp_craft_loot` `k` ON `k`.`TableName` = '{t}' AND "
                 "`k`.`Entry` = `t`.`Entry` AND `k`.`Item` = `t`.`Item` AND `k`.`Reference` = `t`.`Reference` AND "
                 "`k`.`GroupId` = `t`.`GroupId`;")
    L.append(f"UPDATE `{BACKUP_LOOT}` `b` JOIN `tmp_craft_loot` `k` ON {on} SET `b`.`NewItem` = `k`.`NewItem`, "
             "`b`.`NewComment` = `k`.`NewComment`;")
    L.append("-- Transform: the stock row is replaced by the same row with the recipe as item")
    for t in LOOT_TABLES:
        T = f"{t}_loot_template"
        if not any(x[0] == t for x in tmp_loot):
            continue
        L.append(f"DELETE `t` FROM `{T}` `t` JOIN `tmp_craft_loot` `k` ON `k`.`TableName` = '{t}' AND `k`.`Entry` = "
                 "`t`.`Entry` AND `k`.`Item` = `t`.`Item` AND `k`.`Reference` = `t`.`Reference` AND `k`.`GroupId` = "
                 "`t`.`GroupId`;")
        L.append(f"INSERT INTO `{T}` (`Entry`, `Item`, `Reference`, `Chance`, `QuestRequired`, `LootMode`, `GroupId`, "
                 "`MinCount`, `MaxCount`, `Comment`) SELECT `b`.`Entry`, `b`.`NewItem`, `b`.`Reference`, "
                 "`b`.`Chance`, `b`.`QuestRequired`, `b`.`LootMode`, `b`.`GroupId`, `b`.`MinCount`, `b`.`MaxCount`, "
                 f"`b`.`NewComment` FROM `{BACKUP_LOOT}` `b` WHERE `b`.`TableName` = '{t}';")
    L.append("-- Loot conditions (faction, class, event, instance data) follow their row to the recipe")
    kon = ("`k`.`SourceType` = `b`.`SourceTypeOrReferenceId` AND `k`.`Entry` = `b`.`SourceGroup` AND "
           "`k`.`Item` = `b`.`SourceEntry`")
    L.append(f"DELETE `b` FROM `{BACKUP_CONDITION}` `b` LEFT JOIN `tmp_craft_loot` `k` ON {kon} WHERE `k`.`Entry` IS "
             "NULL;")
    L.append(f"INSERT IGNORE INTO `{BACKUP_CONDITION}` ({cols('', COND_COLS)}, `NewEntry`) SELECT "
             f"{cols('b', COND_COLS)}, `k`.`NewItem` FROM `conditions` `b` JOIN `tmp_craft_loot` `k` ON {kon};")
    L.append(f"UPDATE `{BACKUP_CONDITION}` `b` JOIN `tmp_craft_loot` `k` ON {kon} SET `b`.`NewEntry` = `k`.`NewItem`;")
    L.append(f"DELETE `c` FROM `conditions` `c` JOIN `{BACKUP_CONDITION}` `b` ON {cond_on('c', 'b')};")
    moved = [('NewEntry' if c == 'SourceEntry' else c) for c in COND_COLS]
    L.append(f"INSERT INTO `conditions` ({cols('', COND_COLS)}) SELECT {cols('', moved)} FROM `{BACKUP_CONDITION}`;")
    L.append("DROP TEMPORARY TABLE `tmp_craft_loot`;")
    L.append("")

    # ---------------------------------------------------------------- 4. binding
    L.append(f"-- 4. Binding: {sum(1 for v in bonding.values() if v == BIND_EQUIP)} dungeon-only items become BoE, "
             f"{sum(1 for v in bonding.values() if v == BIND_NONE)} tier tokens, the Relic Shards and the "
             "Ragefire Ember become "
             "tradeable (raid and tier gear stay BoP)")
    L.append("DROP TEMPORARY TABLE IF EXISTS `tmp_craft_bonding`;")
    L.append("CREATE TEMPORARY TABLE `tmp_craft_bonding` (`entry` INT UNSIGNED NOT NULL, `NewBonding` TINYINT "
             "UNSIGNED NOT NULL, PRIMARY KEY (`entry`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 "
             "COLLATE=utf8mb4_unicode_ci;")
    L.append("DELETE FROM `tmp_craft_bonding`;")
    L += insert('tmp_craft_bonding', ['entry', 'NewBonding'], sorted(bonding.items()), ['entry'])
    L.append(f"DELETE `b` FROM `{BACKUP_ITEM}` `b` LEFT JOIN `tmp_craft_bonding` `k` ON `k`.`entry` = `b`.`entry` "
             "WHERE `k`.`entry` IS NULL;")
    L.append(f"INSERT IGNORE INTO `{BACKUP_ITEM}` (`entry`, `bonding`) SELECT `i`.`entry`, `i`.`bonding` FROM "
             "`item_template` `i` JOIN `tmp_craft_bonding` `k` ON `k`.`entry` = `i`.`entry`;")
    L.append("UPDATE `item_template` `i` JOIN `tmp_craft_bonding` `k` ON `k`.`entry` = `i`.`entry` SET `i`.`bonding` "
             "= `k`.`NewBonding`;")
    L.append("DROP TEMPORARY TABLE `tmp_craft_bonding`;")
    L.append("")

    # ---------------------------------------------------------------- 5. vendor exchanges
    L.append(f"-- 5. Tier token exchanges: {len(removed_vendor)} vendor rows removed (backed up)")
    L.append("DROP TEMPORARY TABLE IF EXISTS `tmp_craft_vendor`;")
    L.append("CREATE TEMPORARY TABLE `tmp_craft_vendor` (`entry` INT UNSIGNED NOT NULL, `item` INT NOT NULL, "
             "`ExtendedCost` INT UNSIGNED NOT NULL, PRIMARY KEY (`entry`, `item`, `ExtendedCost`)) ENGINE=InnoDB "
             "DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;")
    L.append("DELETE FROM `tmp_craft_vendor`;")
    L += insert('tmp_craft_vendor', ['entry', 'item', 'ExtendedCost'],
                sorted((v['entry'], v['item'], v['ExtendedCost']) for v in removed_vendor),
                ['entry', 'item', 'ExtendedCost'])
    von = "`k`.`entry` = `b`.`entry` AND `k`.`item` = `b`.`item` AND `k`.`ExtendedCost` = `b`.`ExtendedCost`"
    L.append(f"DELETE `b` FROM `{BACKUP_VENDOR}` `b` LEFT JOIN `tmp_craft_vendor` `k` ON {von} WHERE `k`.`entry` IS "
             "NULL;")
    L.append(f"INSERT IGNORE INTO `{BACKUP_VENDOR}` (`entry`, `slot`, `item`, `maxcount`, `incrtime`, `ExtendedCost`, "
             "`VerifiedBuild`) SELECT `b`.`entry`, `b`.`slot`, `b`.`item`, `b`.`maxcount`, `b`.`incrtime`, "
             f"`b`.`ExtendedCost`, `b`.`VerifiedBuild` FROM `npc_vendor` `b` JOIN `tmp_craft_vendor` `k` ON {von};")
    L.append(f"DELETE `b` FROM `npc_vendor` `b` JOIN `tmp_craft_vendor` `k` ON {von};")
    L.append("DROP TEMPORARY TABLE `tmp_craft_vendor`;")
    L.append("")

    # ---------------------------------------------------------------- 6. new items
    item_cols = ['entry', 'class', 'subclass', 'SoundOverrideSubclass', 'name', 'displayid', 'Quality', 'Flags',
                 'BuyCount', 'BuyPrice', 'SellPrice', 'InventoryType', 'ItemLevel', 'RequiredLevel', 'maxcount',
                 'stackable', 'bonding', 'description', 'Material', 'VerifiedBuild']
    trows = []
    for m, tid in sorted(token_of.items(), key=lambda x: x[1]):
        if tid == RAGEFIRE_EMBER:
            continue
        name, desc, disp = TOKENS[m]
        exp = inst[m][1]
        raid = inst[m][2] == 'raid'
        trows.append((tid, 7, 11, -1, name, disp, 3 if raid else 2, 0, 1, 0, 0, 0, [30, 65, 75][exp], 0, 0, 200, 0,
                      desc, -1, 0))
    erows = [(eid, 7, 11, -1, name, disp, 4, 0, 1, 0, 0, 0, [60, 70, 80][exp], 0, 0, 200, 0, desc, -1, 0)
             for exp, (eid, name, desc, disp) in sorted(ESSENCES.items())]
    L.append(f"-- 6. Instance tokens {token_ids[0]}-{token_ids[-1]} (uncommon, rare for raids) and raid Essences "
             f"{', '.join(map(str, essence_ids))} (epic): Trade Goods / Other, stack 200, no binding, no vendor value")
    L += insert('item_template', item_cols, trows + erows, ['entry'])
    L.append("")

    rcols = ['entry', 'class', 'subclass', 'SoundOverrideSubclass', 'name', 'displayid', 'Quality', 'Flags',
             'BuyCount', 'BuyPrice', 'SellPrice', 'InventoryType', 'ItemLevel', 'RequiredLevel', 'RequiredSkill',
             'RequiredSkillRank', 'maxcount', 'stackable', 'spellid_1', 'spelltrigger_1', 'spellcharges_1',
             'spellid_2', 'spelltrigger_2', 'spellcharges_2', 'bonding', 'description', 'Material', 'BagFamily',
             'VerifiedBuild']
    rrows = []
    for p in custom:
        it = items[p['item']]
        pr = PROFESSIONS[p['prof']]
        if p['kind'] == 'tier':
            buy = max(20, it['ItemLevel'] // 2 // 5 * 5) * 10000
            sell = buy // 4
        else:
            sell = max(RECIPE_SELL_FLOOR * recipe_ilvl(p['skill']) ** 2, it['SellPrice'] // RECIPE_SELL_FRACTION)
            buy = sell * 4
        rrows.append((p['recipe'], 9, pr['sub'], -1, f"{pr['prefix']}: {it['name']}", pr['icon'],
                      3 if it['Quality'] >= 4 else 2, 64, 1, buy, sell, 0, recipe_ilvl(p['skill']), 0, pr['skill'],
                      p['skill'], 0, 1, 483, 0, -1, p['recipe'], 6, 0, BIND_EQUIP,
                      f"Teaches you how to craft {article(it['name'])}{it['name']}.", -1, pr['bag'], 0))
    L.append(f"-- Recipe items {recipe_ids[0]}-{recipe_ids[-1]} ({len(recipe_ids)}): like stock recipes, spell 483 "
             "teaches spellid_2; BoE; uncommon (rare for epic outputs)")
    L += insert('item_template', rcols, rrows, ['entry'])
    L.append("")

    # ---------------------------------------------------------------- 7. craft spells
    names = [c for c, _ in scols]
    ci = {c: k for k, c in enumerate(names)}
    strcols = [k for k, (c, typ) in enumerate(scols)
               if typ in ('varchar', 'text', 'char', 'tinytext', 'mediumtext', 'longtext')]
    templates = {}
    srows = []
    for p in custom:
        tpl = craft_template(p['prof'], items[p['item']])
        if tpl not in templates:
            templates[tpl] = spells.record(tpl, scols)
        row = list(templates[tpl])
        for k in strcols:
            row[k] = ''
        row[ci['ID']] = p['recipe']
        row[ci['Name_Lang_enUS']] = items[p['item']]['name']
        for n in range(8):
            r, c = p['reagents'][n] if n < len(p['reagents']) else (0, 0)
            row[ci['Reagent_%d' % (n + 1)]] = r
            row[ci['ReagentCount_%d' % (n + 1)]] = c
        row[ci['EffectItemType_1']] = p['item']
        row[ci['EffectBasePoints_1']] = 0
        srows.append(tuple(row))
    L.append("-- 7. Craft spells (create 1 item), copied from a stock craft of the profession: "
             + ', '.join(f"{v['name']} {v['template']} {spells.name(v['template'])}" for v in PROFESSIONS.values())
             + f"; guns and crossbows {GUN_TEMPLATE} {spells.name(GUN_TEMPLATE)} (anvil, hammer)")
    L += insert('spell_dbc', names, srows, ['ID'])
    L.append("")
    L.append("-- Skill line abilities: learned from the recipe only (AcquireMethod 0); yellow +20, green +35, grey +50")
    L += insert('skilllineability_dbc', ['ID', 'SkillLine', 'Spell', 'RaceMask', 'ClassMask', 'ExcludeRace',
                                         'ExcludeClass', 'MinSkillLineRank', 'SupercededBySpell', 'AcquireMethod',
                                         'TrivialSkillLineRankHigh', 'TrivialSkillLineRankLow', 'CharacterPoints_1',
                                         'CharacterPoints_2'],
                [(p['recipe'], PROFESSIONS[p['prof']]['skill'], p['recipe'], 0, 0, 0, 0, p['skill'], 0, 0,
                  p['skill'] + 50, p['skill'] + 20, 0, 0) for p in custom], ['ID'])
    L.append("")

    # ---------------------------------------------------------------- 8. token loot + vendors
    L.append(f"-- 8. Token and Essence drops ({len(added_loot)} rows): dungeon bosses like their Relic Shards "
             "(1, final 2, heroic +1); raid boss loot 3 tokens (final 5, +1 25-man or 10-heroic, +2 25-heroic) and "
             "2 Essences (final 4, +1 on 25-man / heroic)")
    lcols = ['Entry', 'Item', 'Reference', 'Chance', 'QuestRequired', 'LootMode', 'GroupId', 'MinCount', 'MaxCount',
             'Comment']
    for t in ('creature', 'gameobject'):
        rws = [(e, i, 0, 100, 0, 1, 0, n, n, c) for tt, e, i, n, c in added_loot if tt == t]
        if rws:
            L += insert(f"{t}_loot_template", lcols, rws, ['Entry', 'Item', 'Reference'])
    L.append("")
    L.append(f"-- Tier recipes sold for gold by the {len({v[0] for v in vendor_rows})} vendors that exchanged the "
             f"tokens ({len(vendor_rows)} rows, in the slot of the exchange they replace)")
    if vendor_rows:
        L += insert('npc_vendor', ['entry', 'item', 'ExtendedCost', 'slot', 'maxcount', 'incrtime', 'VerifiedBuild'],
                    [(v[0], v[2], 0, v[1], 0, 0, 0) for v in vendor_rows], ['entry', 'item', 'ExtendedCost'])

    text = '\n'.join(L) + '\n'
    open(out_sql, 'w').write(text)

    # ---------------------------------------------------------------- revert
    R = ["""-- Revert of the craft conversion (apps/craft-conversion). NOT a pending update: run it by hand.
-- Restores every stock row the conversion changed or deleted (loot rows, loot conditions, item binding, tier
-- token exchanges)
-- from its backup tables, removes everything it added, then drops its tables. Generated by gen.py.
-- To keep the conversion off afterwards, also remove its file from data/sql/updates/pending_db_world/ (the
-- worldserver re-applies a pending file it has not recorded in `updates`).
"""]
    R += undo_lines()
    R.append("-- Instance tokens and raid Essences")
    R.append(f"DELETE FROM `item_template` WHERE `entry` IN ({idlist(token_ids + essence_ids)});")
    for tname in (BACKUP_LOOT, BACKUP_ITEM, BACKUP_VENDOR, BACKUP_CONDITION, 'custom_craft_added_loot',
                  'custom_craft_recipe'):
        R.append(f"DROP TABLE IF EXISTS `{tname}`;")
    open(out_revert, 'w').write('\n'.join(R) + '\n')


if __name__ == '__main__':
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    main(*sys.argv[1:])
