"""World DB + client DBC snapshot for the craft conversion generator.

Everything here reflects the STOCK loot state: when the conversion is already applied, the live rows it
changed are swapped back from its backup tables in memory, and the rows it added are ignored. So the
generator gives the same output before and after the SQL is applied.
"""
import os
import struct
import sys
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'loot-rework'))
from common import q, ENC          # noqa: E402  (mysql helper, DungeonEncounter.dbc)
from dbc import read_dbc           # noqa: E402

DBC_DIR = os.path.expanduser('~/acore-extract/dbc')

LOOT_TABLES = ['creature', 'gameobject', 'reference', 'item', 'pickpocketing', 'skinning', 'disenchant',
               'fishing', 'mail', 'spell', 'prospecting', 'milling']
LOOT_COLS = ['Entry', 'Item', 'Reference', 'Chance', 'QuestRequired', 'LootMode', 'GroupId', 'MinCount',
             'MaxCount', 'Comment']

# Items this conversion (or earlier custom work) adds to loot tables; never part of the stock analysis.
CUSTOM_MIN = 100000
CUSTOM_REF_MIN = 9100000

BACKUP_LOOT = 'custom_craft_loot_backup'
BACKUP_ITEM = 'custom_craft_item_backup'
BACKUP_VENDOR = 'custom_craft_vendor_backup'
BACKUP_CONDITION = 'custom_craft_condition_backup'

# Loot table -> conditions.SourceTypeOrReferenceId (ConditionSourceType)
CONDITION_SOURCE = {'creature': 1, 'disenchant': 2, 'fishing': 3, 'gameobject': 4, 'item': 5, 'mail': 6,
                    'milling': 7, 'pickpocketing': 8, 'prospecting': 9, 'reference': 10, 'skinning': 11, 'spell': 12}

# Filled by load_loot(): backed-up rows whose live state no longer matches the backup (upstream edits that a
# re-apply would overwrite with the stale backup).
WARNINGS = []


def I(x):
    return int(x)


def table_exists(name):
    return bool(q(f"SELECT 1 AS x FROM information_schema.TABLES WHERE TABLE_SCHEMA = 'acore_world' "
                  f"AND TABLE_NAME = '{name}'"))


def instance_maps():
    """map id -> (name, expansion, kind) for 5-player dungeons ('dungeon') and raids ('raid')."""
    r, s = read_dbc(os.path.join(DBC_DIR, 'Map.dbc'))
    out = {}
    for x in r:
        if x[2] in (1, 2) and x[0] not in (44, 169, 598):
            out[x[0]] = (s(x[5]), x[63], 'dungeon' if x[2] == 1 else 'raid')
    return out


def load_loot():
    """{table: [row dict]} in stock state (Comment kept as text, numbers as int, Chance as str)."""
    rows = {}
    for t in LOOT_TABLES:
        rows[t] = []
        for x in q(f"SELECT {', '.join('`%s`' % c for c in LOOT_COLS)} FROM `{t}_loot_template`"):
            d = {c: x[c] for c in LOOT_COLS}
            for c in ('Entry', 'Item', 'Reference', 'QuestRequired', 'LootMode', 'GroupId', 'MinCount', 'MaxCount'):
                d[c] = I(d[c])
            rows[t].append(d)
    if table_exists(BACKUP_LOOT):
        back = q(f"SELECT `TableName`, `NewItem`, {', '.join('`%s`' % c for c in LOOT_COLS)} FROM `{BACKUP_LOOT}`")
        by_table = defaultdict(list)
        for b in back:
            by_table[b['TableName']].append(b)
        for t, bl in by_table.items():
            conv = {(I(b['Entry']), I(b['NewItem']), I(b['Reference']), I(b['GroupId'])) for b in bl}
            orig = {(I(b['Entry']), I(b['Item']), I(b['Reference']), I(b['GroupId'])) for b in bl}
            live_by = {(r['Entry'], r['Item'], r['Reference'], r['GroupId']): r for r in rows[t]}
            for b in bl:
                k = (I(b['Entry']), I(b['NewItem']), I(b['Reference']), I(b['GroupId']))
                ko = (I(b['Entry']), I(b['Item']), I(b['Reference']), I(b['GroupId']))
                if ko in live_by:
                    WARNINGS.append(f"{t} {ko}: stock row exists again next to its backup (upstream re-added it); "
                                    "a re-apply replaces it with the backup")
                lr = live_by.get(k)
                if lr is None:
                    if ko not in live_by:
                        WARNINGS.append(f"{t} {ko}: converted row missing from the DB; a re-apply restores it")
                    continue
                diff = [c for c in ('Chance', 'QuestRequired', 'LootMode', 'MinCount', 'MaxCount')
                        if str(lr[c]) != str(b[c]) and not (c == 'Chance' and float(lr[c]) == float(b[c]))]
                if diff:
                    WARNINGS.append(f"{t} {ko}: live row differs from backup in {', '.join(diff)}; "
                                    "a re-apply restores the backup values")
            live = [r for r in rows[t] if (r['Entry'], r['Item'], r['Reference'], r['GroupId']) not in conv
                    and (r['Entry'], r['Item'], r['Reference'], r['GroupId']) not in orig]
            for b in bl:
                d = {c: b[c] for c in LOOT_COLS}
                for c in ('Entry', 'Item', 'Reference', 'QuestRequired', 'LootMode', 'GroupId', 'MinCount',
                          'MaxCount'):
                    d[c] = I(d[c])
                live.append(d)
            rows[t] = live
    # Drop custom rows (Relic Shards, crates, tokens, recipe references, essences, ...): not stock.
    for t in LOOT_TABLES:
        rows[t] = [r for r in rows[t] if r['Item'] < CUSTOM_MIN and r['Reference'] < CUSTOM_REF_MIN
                   and r['Entry'] < (CUSTOM_REF_MIN if t == 'reference' else 10 ** 9)]
    return rows


ITEM_COLS = ['entry', 'class', 'subclass', 'name', 'displayid', 'Quality', 'Flags', 'BuyPrice', 'SellPrice',
             'InventoryType', 'AllowableClass', 'ItemLevel', 'RequiredLevel', 'RequiredSkill', 'RequiredSkillRank',
             'bonding', 'startquest', 'ScalingStatDistribution', 'Material', 'maxcount', 'stackable']
ITEM_COLS += ['stat_type%d' % i for i in range(1, 11)] + ['stat_value%d' % i for i in range(1, 11)]
ITEM_COLS += ['spellid_%d' % i for i in range(1, 6)] + ['spelltrigger_%d' % i for i in range(1, 6)]


def load_items():
    items = {}
    for x in q(f"SELECT {', '.join('`%s`' % c for c in ITEM_COLS)} FROM `item_template`"):
        d = {}
        for c in ITEM_COLS:
            d[c] = x[c] if c == 'name' else I(x[c])
        items[d['entry']] = d
    if table_exists(BACKUP_ITEM):
        for b in q(f"SELECT `entry`, `bonding` FROM `{BACKUP_ITEM}`"):
            if I(b['entry']) in items:
                items[I(b['entry'])]['bonding'] = I(b['bonding'])
    return items


def load_creatures():
    ct = {}
    for x in q("SELECT entry, difficulty_entry_1, difficulty_entry_2, difficulty_entry_3, name, `rank`, lootid, "
               "pickpocketloot, skinloot, flags_extra, minlevel, maxlevel FROM creature_template"):
        ct[I(x['entry'])] = {k: (v if k == 'name' else I(v)) for k, v in x.items()}
    spawns = defaultdict(set)
    for x in q("SELECT id, map FROM creature GROUP BY id, map"):
        spawns[I(x['id'])].add(I(x['map']))
    return ct, spawns


def load_gameobjects():
    gt = {}
    for x in q("SELECT entry, type, name, Data1 FROM gameobject_template WHERE type IN (3, 25)"):
        gt[I(x['entry'])] = {'entry': I(x['entry']), 'type': I(x['type']), 'name': x['name'], 'loot': I(x['Data1'])}
    spawns = defaultdict(set)
    for x in q("SELECT id, map FROM gameobject GROUP BY id, map"):
        spawns[I(x['id'])].add(I(x['map']))
    return gt, spawns


def load_encounters():
    out = []
    for x in q("SELECT entry, creditType, creditEntry, lastEncounterDungeon FROM instance_encounters"):
        enc = ENC.get(I(x['entry']))
        if enc:
            out.append(dict(enc, credit_type=I(x['creditType']), credit=I(x['creditEntry']),
                            last=I(x['lastEncounterDungeon']), id=I(x['entry'])))
    return out


def load_vendors():
    rows = [{k: I(v) if v != 'NULL' else None for k, v in x.items()} for x in
            q("SELECT entry, slot, item, maxcount, incrtime, ExtendedCost, VerifiedBuild FROM npc_vendor")]
    live_keys = {(r['entry'], r['item'], r['ExtendedCost']) for r in rows}
    if table_exists(BACKUP_VENDOR):
        for x in q(f"SELECT entry, slot, item, maxcount, incrtime, ExtendedCost, VerifiedBuild FROM `{BACKUP_VENDOR}`"):
            d = {k: I(v) if v != 'NULL' else None for k, v in x.items()}
            if (d['entry'], d['item'], d['ExtendedCost']) not in live_keys:
                rows.append(d)
    # recipe rows this conversion adds are custom ids
    return [r for r in rows if not (r['item'] >= CUSTOM_MIN)]


def extended_costs():
    r, _ = read_dbc(os.path.join(DBC_DIR, 'ItemExtendedCost.dbc'))
    return {x[0]: dict(honor=x[1], arena=x[2], items=[(x[4 + i], x[9 + i]) for i in range(5) if x[4 + i]]) for x in r}


class SpellDbc:
    """Stock Spell.dbc records, decoded to spell_dbc column values."""

    def __init__(self):
        path = os.path.join(DBC_DIR, 'Spell.dbc')
        self.data = open(path, 'rb').read()
        _, n, f, size, _ = struct.unpack('<4s4I', self.data[:20])
        self.n, self.f, self.size = n, f, size
        self.strbase = 20 + n * size
        self.index = {}
        for i in range(n):
            sid = struct.unpack_from('<I', self.data, 20 + i * size)[0]
            self.index[sid] = 20 + i * size

    def string(self, off):
        e = self.data.index(b'\0', self.strbase + off)
        return self.data[self.strbase + off:e].decode('utf8', 'replace')

    def has(self, sid):
        return sid in self.index

    def raw(self, sid):
        return struct.unpack_from('<%dI' % self.f, self.data, self.index[sid])

    def name(self, sid):
        return self.string(self.raw(sid)[136])

    def record(self, sid, columns):
        """columns: [(name, type)] of spell_dbc, same order as the DBC fields."""
        assert len(columns) == self.f, (len(columns), self.f)
        raw = self.raw(sid)
        out = []
        for (name, typ), v in zip(columns, raw):
            if typ in ('varchar', 'text', 'char', 'tinytext', 'mediumtext', 'longtext'):
                out.append(self.string(v) if v else '')
            elif typ in ('float', 'double', 'decimal'):
                out.append(struct.unpack('<f', struct.pack('<I', v))[0])
            else:
                out.append(struct.unpack('<i', struct.pack('<I', v))[0])
        return out


def spell_columns():
    return [(x['COLUMN_NAME'], x['DATA_TYPE'].lower()) for x in
            q("SELECT COLUMN_NAME, DATA_TYPE FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'acore_world' "
              "AND TABLE_NAME = 'spell_dbc' ORDER BY ORDINAL_POSITION")]
