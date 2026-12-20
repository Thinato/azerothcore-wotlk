#!/usr/bin/env python3
"""Generate ArtisanCraft/Data/RecipeDB.lua from the world DB and the client DBCs.

    python3 apps/addons/tools/gen_recipe_db.py [out.lua]

Reads acore_world (same mysql helper as apps/loot-rework) and ~/acore-extract/dbc (Spell, SkillLineAbility,
SkillLine, SpellFocusObject, Map). Server tables override the stock DBC rows (spell_dbc, skilllineability_dbc).
Output is deterministic: same DB, same bytes.

Layout of the generated file (all lines are parsed lazily by the AddOn, see Data.lua):

  ArtisanCraftDB.S        string table; every name / source text is an index into it
  ArtisanCraftDB.skills   [skillLine] = {nameIdx, castSpellId, primary(1/0)}
  ArtisanCraftDB.items    one line per item: id;name;quality;invType;class;subclass;ilvl;reqLevel;bind
                          (outputs have every field; custom reagents / recipe items only id;name)
  ArtisanCraftDB.recipes  [skillLine] = lines:
                          spell;item;req;yellow;grey;kind;srcA;srcB;recipeItem;flags;reagents;totems;focus;tools
                          kind: T trainer, A auto-learned, B boss, W world drop, V vendor, Q quest, D named drop,
                          U unknown
                          reagents: id*count,id*count   totems: item id,id   focus: string idx
                          tools: totem category names, string idx,idx (Blacksmith Hammer, Arclight Spanner)
                          flags: 1 upgrade-kit output, 2 tier set recipe, 4 raid source
  ArtisanCraftDB.hints    [itemId] = string idx ("where to get" for instance tokens, shards, essences and
                          reagents that vendors sell for gold)
"""
import json
import os
import sys
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'apps', 'loot-rework'))
from common import q            # noqa: E402
from dbc import read_dbc        # noqa: E402

DBC_DIR = os.path.expanduser('~/acore-extract/dbc')
OUT_DEFAULT = os.path.join(ROOT, 'apps', 'addons', 'ArtisanCraft', 'Data', 'RecipeDB.lua')
IDS_FILE = os.path.join(ROOT, 'apps', 'craft-conversion', 'ids.json')

# skill line -> (English name, spell whose localized name opens the window (0 = none), primary)
SKILLS = {
    164: ('Blacksmithing', 2018, 1),
    165: ('Leatherworking', 2108, 1),
    171: ('Alchemy', 2259, 1),
    182: ('Herbalism', 0, 1),
    186: ('Mining', 2656, 1),          # Smelting
    197: ('Tailoring', 3908, 1),
    202: ('Engineering', 4036, 1),
    333: ('Enchanting', 7411, 1),
    393: ('Skinning', 0, 1),
    755: ('Jewelcrafting', 25229, 1),
    773: ('Inscription', 45357, 1),
    900: ('Woodcutting', 0, 1),
    901: ('Woodworking', 0, 1),
    185: ('Cooking', 2550, 0),
    129: ('First Aid', 3273, 0),
    356: ('Fishing', 0, 0),
}
CREATE_ITEM = (24, 157)
ENCHANT = (53, 54, 92)
RAGEFIRE_MAP, RAGEFIRE_EMBER = 389, 100606
SHARDS = {100600: 'Any Classic dungeon boss', 100602: 'Any Outland dungeon boss',
          100604: 'Any Northrend dungeon boss',
          100601: 'Classic raid bosses', 100603: 'Outland raid bosses', 100605: 'Northrend raid bosses'}
UPGRADE_KIT_RANGE = (100400, 100599)


def I(x):
    return int(x) if x not in ('NULL', '') else 0


class Strings:
    def __init__(self):
        self.idx = {}
        self.list = []

    def __call__(self, s):
        if not s:
            return 0
        if s not in self.idx:
            self.list.append(s)
            self.idx[s] = len(self.list)
        return self.idx[s]


def lua_str(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', ' ').replace('\r', '') + '"'


def instance_maps():
    r, s = read_dbc(os.path.join(DBC_DIR, 'Map.dbc'))
    return {x[0]: (s(x[5]), 'dungeon' if x[2] == 1 else 'raid') for x in r if x[2] in (1, 2)}


def spell_data(wanted):
    """spell id -> dict(effects, items, reagents, totems, focus) for the wanted ids; spell_dbc overrides DBC."""
    cols = [x['COLUMN_NAME'] for x in q("SELECT COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = "
                                        "'acore_world' AND TABLE_NAME = 'spell_dbc' ORDER BY ORDINAL_POSITION")]
    ci = {c: i for i, c in enumerate(cols)}
    need = (['Effect_%d' % i for i in (1, 2, 3)] + ['EffectItemType_%d' % i for i in (1, 2, 3)] +
            ['EffectTriggerSpell_%d' % i for i in (1, 2, 3)] +
            ['Reagent_%d' % i for i in range(1, 9)] + ['ReagentCount_%d' % i for i in range(1, 9)] +
            ['Totem_1', 'Totem_2', 'RequiredTotemCategoryID_1', 'RequiredTotemCategoryID_2', 'RequiresSpellFocus'])

    def build(get):
        return dict(effects=[get('Effect_%d' % i) for i in (1, 2, 3)],
                    items=[get('EffectItemType_%d' % i) for i in (1, 2, 3)],
                    triggers=[get('EffectTriggerSpell_%d' % i) for i in (1, 2, 3)],
                    reagents=[(get('Reagent_%d' % i), get('ReagentCount_%d' % i)) for i in range(1, 9)
                              if get('Reagent_%d' % i) > 0 and get('ReagentCount_%d' % i) > 0],
                    totems=[t for t in (get('Totem_1'), get('Totem_2')) if t],
                    cats=[t for t in (get('RequiredTotemCategoryID_1'), get('RequiredTotemCategoryID_2')) if t],
                    focus=get('RequiresSpellFocus'))

    out = {}
    import struct
    data = open(os.path.join(DBC_DIR, 'Spell.dbc'), 'rb').read()
    _, n, f, size, _ = struct.unpack('<4s4I', data[:20])
    assert f == len(cols), (f, len(cols))
    for i in range(n):
        off = 20 + i * size
        sid = struct.unpack_from('<I', data, off)[0]
        if sid in wanted:
            raw = struct.unpack_from('<%di' % f, data, off)
            out[sid] = build(lambda c: raw[ci[c]])
    for x in q("SELECT ID, %s FROM spell_dbc" % ', '.join('`%s`' % c for c in need)):
        sid = I(x['ID'])
        if sid in wanted:
            out[sid] = build(lambda c: I(x[c]))
    return out


def main(out_path):
    S = Strings()
    inst = instance_maps()

    # ------------------------------------------------------------------ skill line abilities
    sla = {}
    r, _ = read_dbc(os.path.join(DBC_DIR, 'SkillLineAbility.dbc'))
    for x in r:
        if x[1] in SKILLS:
            sla[x[0]] = dict(skill=x[1], spell=x[2], min=x[7], acq=x[9], grey=x[10], yellow=x[11])
    for x in q("SELECT ID, SkillLine, Spell, MinSkillLineRank, AcquireMethod, TrivialSkillLineRankHigh, "
               "TrivialSkillLineRankLow FROM skilllineability_dbc"):
        if I(x['SkillLine']) in SKILLS:
            sla[I(x['ID'])] = dict(skill=I(x['SkillLine']), spell=I(x['Spell']), min=I(x['MinSkillLineRank']),
                                   acq=I(x['AcquireMethod']), grey=I(x['TrivialSkillLineRankHigh']),
                                   yellow=I(x['TrivialSkillLineRankLow']))
    by_spell = {}
    for k in sorted(sla):
        a = sla[k]
        by_spell.setdefault(a['spell'], a)       # first (lowest id) row wins, like the client
    spells = spell_data(set(by_spell))

    crafts = {}
    for sid, a in by_spell.items():
        sp = spells.get(sid)
        if not sp:
            continue
        item = next((it for e, it in zip(sp['effects'], sp['items']) if e in CREATE_ITEM and it), 0)
        enchant = any(e in ENCHANT for e in sp['effects'])
        if not sp['reagents'] or not (item or enchant):
            continue
        crafts[sid] = dict(a, item=item, sp=sp)

    # ------------------------------------------------------------------ items
    item_cols = ['entry', 'name', 'Quality', 'InventoryType', 'class', 'subclass', 'ItemLevel', 'RequiredLevel',
                 'bonding', 'RequiredSkill', 'RequiredSkillRank', 'spellid_1', 'spellid_2']
    items = {}
    for x in q("SELECT %s FROM item_template" % ', '.join('`%s`' % c for c in item_cols)):
        items[I(x['entry'])] = {c: (x[c] if c == 'name' else I(x[c])) for c in item_cols}

    # recipe items: craft spell -> [recipe item]
    recipe_items = defaultdict(list)
    for e in sorted(items):
        it = items[e]
        if it['class'] != 9:
            continue
        sid = it['spellid_2'] if it['spellid_1'] == 483 else it['spellid_1']
        if sid in crafts:
            recipe_items[sid].append(e)
    rec_item_set = {e for v in recipe_items.values() for e in v}

    # ------------------------------------------------------------------ trainers
    trainer_req = {}
    for x in q("SELECT SpellId, MIN(ReqSkillRank) AS r FROM trainer_spell GROUP BY SpellId"):
        trainer_req[I(x['SpellId'])] = I(x['r'])

    # ------------------------------------------------------------------ recipe item sources
    ctemp = {}
    by_lootid = defaultdict(list)
    for x in q("SELECT entry, name, lootid FROM creature_template"):
        ctemp[I(x['entry'])] = x['name']
        if I(x['lootid']):
            by_lootid[I(x['lootid'])].append(I(x['entry']))
    cmaps = defaultdict(set)
    for x in q("SELECT id, map FROM creature GROUP BY id, map"):
        cmaps[I(x['id'])].add(I(x['map']))

    vendors = defaultdict(set)
    for x in q("SELECT entry, item FROM npc_vendor WHERE item > 0"):
        if I(x['item']) in rec_item_set:
            vendors[I(x['item'])].add(I(x['entry']))
    quests = defaultdict(set)
    qcols = ['RewardItem%d' % i for i in range(1, 5)] + ['RewardChoiceItemID%d' % i for i in range(1, 7)]
    qtitle = {}
    for x in q("SELECT ID, LogTitle, %s FROM quest_template" % ', '.join(qcols)):
        qtitle[I(x['ID'])] = x['LogTitle']
        for c in qcols:
            if I(x[c]) in rec_item_set:
                quests[I(x[c])].add(I(x['ID']))
    for x in q("SELECT QuestID, RecipeItemID FROM custom_quest_recipe_choice"):
        if I(x['RecipeItemID']) in rec_item_set and I(x['QuestID']) in qtitle:
            quests[I(x['RecipeItemID'])].add(I(x['QuestID']))

    loot = defaultdict(list)    # recipe item -> [(table, entry, comment)]
    rid = ','.join(str(e) for e in sorted(rec_item_set))
    for t in ('creature', 'gameobject', 'reference', 'item'):
        for x in q(f"SELECT Entry, Item, Comment FROM `{t}_loot_template` WHERE Item IN ({rid})"):
            loot[I(x['Item'])].append((t, I(x['Entry']), x['Comment'] or ''))
    gnames = {}
    for x in q("SELECT entry, name, type, Data1 FROM gameobject_template WHERE type = 3"):
        gnames.setdefault(I(x['Data1']), x['name'])

    # craft conversion: recipe item -> source kind; token -> map
    conv = {}
    for x in q("SELECT RecipeItem, Source FROM custom_craft_recipe"):
        conv[I(x['RecipeItem'])] = x['Source']
    ids = json.load(open(IDS_FILE))
    token_map = {v: int(k) for k, v in ids['tokens'].items()}
    token_map[RAGEFIRE_EMBER] = RAGEFIRE_MAP

    def boss_label(comment):
        lab = comment.split(' - ')[0].strip()
        if lab.endswith(')') and ' (' in lab:
            lab = lab[:lab.rindex(' (')]
        return lab

    def short_list(names, n=2):
        names = sorted(set(n_ for n_ in names if n_))
        if len(names) <= n:
            return ', '.join(names)
        return ', '.join(names[:n]) + ' +%d more' % (len(names) - n)

    def source(sid, c):
        """(kind, srcA, srcB, recipeItem, flags)"""
        recs = recipe_items.get(sid, [])
        rec = recs[0] if recs else 0
        flags = 0
        if sid in trainer_req:
            return 'T', 'Trainer', '', rec, flags
        if c['acq'] in (1, 2) and not recs:
            return 'A', 'Learned with skill', '', rec, flags
        for r_ in recs:
            kind = conv.get(r_)
            if kind in ('dungeon', 'raid'):
                m = next((token_map[i] for i, _ in c['sp']['reagents'] if i in token_map), None)
                where = inst[m][0] if m in inst else ''
                bosses = [boss_label(cm) for t, e, cm in loot.get(r_, []) if cm and not cm.startswith('World drop')]
                if kind == 'raid':
                    flags |= 4
                return 'B', where, short_list(bosses), r_, flags
            if kind == 'tier':
                vs = [ctemp.get(v, '') for v in vendors.get(r_, [])]
                return 'V', 'Tier set vendor', short_list(vs), r_, flags | 2
            if kind == 'world':
                maps = set()
                for t, e, cm in loot.get(r_, []):
                    if t == 'creature':
                        for ce in by_lootid.get(e, []):
                            maps |= cmaps.get(ce, set())
                im = {inst[m][0] for m in maps if m in inst}
                return 'W', 'World drop', (im.pop() + ' trash') if len(im) == 1 and len(maps) == 1 else '', r_, flags
        for r_ in recs:
            if vendors.get(r_):
                return 'V', 'Vendor', short_list(ctemp.get(v, '') for v in vendors[r_]), r_, flags
        for r_ in recs:
            if quests.get(r_):
                return 'Q', 'Quest', short_list(qtitle[x] for x in quests[r_]), r_, flags
        for r_ in recs:
            rows = loot.get(r_, [])
            if not rows:
                continue
            if any(t == 'reference' for t, _, _ in rows):
                return 'W', 'World drop', '', r_, flags
            names, maps = [], set()
            for t, e, cm in rows:
                if t == 'creature':
                    for ce in by_lootid.get(e, []):
                        names.append(ctemp.get(ce, ''))
                        maps |= cmaps.get(ce, set())
                elif t == 'gameobject':
                    names.append(gnames.get(e, ''))
                elif t == 'item':
                    names.append(items.get(e, {}).get('name', ''))
            if len(set(names)) > 4:
                return 'W', 'World drop', '', r_, flags
            im = sorted({inst[m][0] for m in maps if m in inst})
            return 'D', im[0] if len(im) == 1 else 'Drop', short_list(names), r_, flags
        if c['acq'] in (1, 2):
            return 'A', 'Learned with skill', '', rec, flags
        return 'U', 'No known source' if not recs else 'Recipe', '', rec, flags

    # ------------------------------------------------------------------ focus names
    r, s = read_dbc(os.path.join(DBC_DIR, 'SpellFocusObject.dbc'))
    focus = {x[0]: s(x[1]) for x in r}
    r, s = read_dbc(os.path.join(DBC_DIR, 'TotemCategory.dbc'))
    totem_cat = {x[0]: s(x[1]) for x in r}

    # ------------------------------------------------------------------ build lines
    out_items = {}      # id -> line
    custom_ids = set()

    def note_custom(i):
        if i >= 100000 and i in items:
            custom_ids.add(i)

    rec_lines = defaultdict(list)
    counts = defaultdict(int)
    for sid in sorted(crafts):
        c = crafts[sid]
        kind, sa, sb, rec, flags = source(sid, c)
        recs = recipe_items.get(sid, [])
        req = 0
        if recs:
            req = items[recs[0]]['RequiredSkillRank']
        if not req and sid in trainer_req:
            req = trainer_req[sid]
        if not req:
            req = c['min']
        item = c['item']
        if UPGRADE_KIT_RANGE[0] <= item <= UPGRADE_KIT_RANGE[1]:
            flags |= 1
        reag = ','.join('%d*%d' % (i, n) for i, n in c['sp']['reagents'])
        for i, _ in c['sp']['reagents']:
            note_custom(i)
        if item and item in items:
            it = items[item]
            out_items[item] = ';'.join(str(v) for v in (
                item, S(it['name']), it['Quality'], it['InventoryType'], it['class'], it['subclass'],
                it['ItemLevel'], it['RequiredLevel'], it['bonding']))
        rec_lines[c['skill']].append(';'.join(str(v) for v in (
            sid, item, req, c['yellow'], c['grey'], kind, S(sa), S(sb), rec, flags, reag,
            ','.join(str(t) for t in c['sp']['totems']), S(focus.get(c['sp']['focus'], '')),
            ','.join(str(S(totem_cat[t])) for t in c['sp']['cats'] if t in totem_cat))))
        counts[kind] += 1
    for i in sorted(custom_ids):
        if i not in out_items:
            out_items[i] = '%d;%d' % (i, S(items[i]['name']))

    hints = {}
    for tok, m in sorted(token_map.items()):
        if m in inst:
            hints[tok] = S(inst[m][0] + ' bosses')
    for i, h in SHARDS.items():
        hints[i] = S(h)
    # reagents sold for gold by some vendor (no extended cost), when nothing better is known
    reagent_ids = sorted({i for c in crafts.values() for i, _ in c['sp']['reagents']} - set(hints))
    if reagent_ids:
        sold = {I(x['item']) for x in q("SELECT DISTINCT item FROM npc_vendor WHERE ExtendedCost = 0 AND maxcount = 0 "
                                        "AND item IN (%s)" % ','.join(str(i) for i in reagent_ids))}
        for i in sorted(sold):
            hints[i] = S('Sold by vendors')
    skill_names = {sk: S(SKILLS[sk][0]) for sk in sorted(SKILLS)}

    # ------------------------------------------------------------------ write
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    w = []
    w.append('-- GENERATED by apps/addons/tools/gen_recipe_db.py. Do not edit; re-run the generator.')
    w.append('-- Format: see the docstring of the generator. %d recipes, %d items, %d strings.' % (
        sum(len(v) for v in rec_lines.values()), len(out_items), len(S.list)))
    w.append('ArtisanCraftDB = {}')
    w.append('local D = ArtisanCraftDB')
    w.append('D.version = 1')
    # string table in chunks of 2000 to keep constructors small
    w.append('D.S = {}')
    for k in range(0, len(S.list), 2000):
        chunk = S.list[k:k + 2000]
        w.append('do local s = D.S local b = %d' % k)
        w.append('for i, v in ipairs({')
        w.extend(lua_str(x) + ',' for x in chunk)
        w.append('}) do s[b + i] = v end end')
    w.append('D.skills = {')
    for sk in sorted(SKILLS):
        name, cast, prim = SKILLS[sk]
        w.append('  [%d] = {%d, %d, %d},' % (sk, skill_names[sk], cast, prim))
    w.append('}')
    w.append('D.items = [[')
    w.extend(out_items[i] for i in sorted(out_items))
    w.append(']]')
    w.append('D.recipes = {}')
    for sk in sorted(rec_lines):
        w.append('D.recipes[%d] = [[' % sk)
        w.extend(rec_lines[sk])
        w.append(']]')
    w.append('D.hints = {')
    w.extend('  [%d] = %d,' % (i, hints[i]) for i in sorted(hints))
    w.append('}')
    text = '\n'.join(w) + '\n'
    with open(out_path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(text)
    print('wrote %s: %d bytes, %d recipes (%s), %d items, %d strings' % (
        out_path, len(text.encode('utf-8')), sum(len(v) for v in rec_lines.values()),
        ', '.join('%s %d' % kv for kv in sorted(counts.items())), len(out_items), len(S.list)))


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else OUT_DEFAULT)
