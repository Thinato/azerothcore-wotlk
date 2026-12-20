"""Loot context classification: which loot rows are boss loot, which are not, through reference tables."""
from collections import defaultdict, Counter

from data import LOOT_TABLES

# Creature flags
EXTRA_INSTANCE_BIND = 0x1
RANK_BOSS = 3

# Phase 1 hand list (apps/loot-rework/gen.py): spell-credit kills and Violet Hold portal bosses.
MANUAL_BOSSES = {26632: 600, 35451: 650, 29313: 608, 29266: 608, 29312: 608, 29314: 608, 26798: 576,
                 # Summoned (never spawned) bosses with their own loot: Edge of Madness alternatives (Zul'Gurub),
                 # Opera alternatives (Karazhan), Fjola Lightbane (Val'kyr Twins), Lord Valthalak (UBRS summon),
                 # Kael'thas' weapons (Tempest Keep, legendary loot only).
                 15082: 309, 15084: 309, 15085: 309, 17521: 532, 17533: 532, 17534: 532, 18168: 532, 34497: 649,
                 16042: 229, 21268: 550, 21273: 550}
# Encounter credits that are not a killed creature (announcer / controller with no loot).
NOT_BOSSES = {10096}
# Last bosses the encounter data does not mark (Ulduar has no lastEncounterDungeon): Yogg-Saron, Algalon.
MANUAL_FINAL = {33288, 32871}

# Boss chests that are not spawned in an instance map (summoned by scripts, or on a gunship transport).
CHEST_MAPS = {
    179564: 429, 181074: 230, 181083: 329, 181366: 533, 193426: 533, 186667: 568, 186672: 568, 187021: 568,
    187892: 547, 188192: 547, 190663: 595, 193597: 595, 193905: 616, 193967: 616,
    194312: 603, 194313: 603, 194314: 603, 194315: 603, 194324: 603, 194325: 603, 194326: 603, 194327: 603,
    194328: 603, 194329: 603, 194330: 603, 194331: 603, 194789: 603, 194956: 603, 194957: 603, 194958: 603,
    194821: 603, 194822: 603, 195046: 603, 195047: 603,
    195323: 650, 195324: 650, 195374: 650, 195375: 650, 195709: 650, 195710: 650,
    195631: 649, 195632: 649, 195633: 649, 195635: 649, 195665: 649, 195666: 649, 195667: 649, 195669: 649,
    195670: 649, 195671: 649,
    195668: 649, 195672: 649,
    201959: 631, 202338: 631, 202339: 631, 202340: 631, 202212: 668, 202337: 668, 201710: 668, 202336: 668,
    201872: 631, 201873: 631, 201874: 631, 201875: 631, 202177: 631, 202178: 631, 202179: 631, 202180: 631,
}
# Chest loot that is a boss reward and the last encounter of its instance (token count / cost).
FINAL_CHESTS = {190663, 193597, 193905, 193967, 194821, 194822, 202212, 202337, 201710, 202336, 185168, 185169}
# Heroic / 25-man difficulty of boss chests (5-man: 1 = heroic; raid: 0 10N, 1 25N, 2 10H, 3 25H).
CHEST_DIFF = {185169: 1, 193597: 1, 193603: 1, 193996: 1, 195324: 1, 195375: 1, 195710: 1, 202337: 1, 202336: 1,
              188192: 1,
              181366: 0, 193426: 1, 193905: 0, 193967: 1,
              195631: 0, 195632: 1, 195633: 2, 195635: 3,                    # Champions' Cache 10N/25N/10H/25H
              195665: 2, 195666: 2, 195667: 2, 195668: 2,                    # Argent Crusade Tribute 10H
              195669: 3, 195670: 3, 195671: 3, 195672: 3}                    # Argent Crusade Tribute 25H


class Context:
    def __init__(self, inst, rows, items, ct, cspawn, gt, gspawn, encounters, report):
        self.inst = inst
        self.rows = rows
        self.items = items
        self.ct = ct
        self.cspawn = cspawn
        self.gt = gt
        self.gspawn = gspawn
        self.enc = encounters
        self.report = report
        self._families()
        self._bosses()
        self._sources()
        self._references()

    # ------------------------------------------------------------------ creature families
    def _families(self):
        self.parent = {}      # difficulty template -> (root, slot)
        for e, c in self.ct.items():
            for k in (1, 2, 3):
                d = c['difficulty_entry_%d' % k]
                if d:
                    self.parent[d] = (e, k)
        self.members = defaultdict(set)
        for e in self.ct:
            self.members[self.root(e)].add(e)

    def root(self, e):
        seen = 0
        while e in self.parent and seen < 4:
            e = self.parent[e][0]
            seen += 1
        return e

    def slot(self, e):
        return self.parent[e][1] if e in self.parent else 0

    def family_maps(self, e):
        r = self.root(e)
        out = set()
        for m in self.members[r] | {r}:
            out |= self.cspawn.get(m, set())
        return out

    # ------------------------------------------------------------------ bosses
    def _bosses(self):
        inst = self.inst
        self.boss = {}        # root entry -> dict(map, final, name)
        spell_credit_maps = set()
        for en in self.enc:
            if en['map'] not in inst:
                continue
            if en['credit_type'] != 0:
                spell_credit_maps.add(en['map'])
                continue
            if en['credit'] not in self.ct or en['credit'] in NOT_BOSSES:
                continue
            r = self.root(en['credit'])
            b = self.boss.setdefault(r, dict(map=en['map'], final=False, name=self.ct[r]['name'], why='encounter'))
            if en['last']:
                b['final'] = True
        for e, m in MANUAL_BOSSES.items():
            self.boss.setdefault(self.root(e), dict(map=m, final=e in (26632, 35451), name=self.ct[e]['name'],
                                                    why='manual'))
        # Rank 3 or instance-bind creatures that live only in instance maps (raid bosses whose encounter is a
        # spell credit, council members, Opera / Edge of Madness alternatives, holiday and summoned bosses).
        for r, mem in self.members.items():
            if r in self.boss or r not in self.ct:
                continue
            c = self.ct[r]
            if c['rank'] != RANK_BOSS and not (c['flags_extra'] & EXTRA_INSTANCE_BIND):
                continue
            maps = self.family_maps(r)
            im = [m for m in maps if m in inst]
            if not im or len(im) != len(maps):
                continue
            self.boss[r] = dict(map=min(im), final=False, name=c['name'], why='rank3/bind')
        for r in MANUAL_FINAL:
            if r in self.boss:
                self.boss[r]['final'] = True
        self.boss_entries = {}
        for r, b in self.boss.items():
            for m in self.members[r] | {r}:
                self.boss_entries[m] = (r, self.slot(m) if m != r else 0)

    # ------------------------------------------------------------------ loot sources
    def _sources(self):
        """source key (table, entry) -> dict(boss=bool, maps={map or None}, bossinfo=[(map, slot, final, label)])"""
        inst = self.inst
        self.src = {}
        by_lootid = defaultdict(list)
        for e, c in self.ct.items():
            if c['lootid']:
                by_lootid[c['lootid']].append(e)
        for t in LOOT_TABLES:
            if t == 'reference':
                continue
            for entry in {r['Entry'] for r in self.rows[t]}:
                info = dict(boss=False, nonboss=False, maps=set(), bossinfo=[], label='')
                if t == 'creature':
                    cons = by_lootid.get(entry, [])
                    if not cons:
                        info['nonboss'] = True
                        info['maps'].add(None)
                        info['label'] = 'creature loot %d (no template)' % entry
                    for e in cons:
                        if e in self.boss_entries:
                            r, sl = self.boss_entries[e]
                            b = self.boss[r]
                            info['boss'] = True
                            info['maps'].add(b['map'])
                            info['bossinfo'].append((b['map'], sl, b['final'], self.ct[e]['name']))
                        else:
                            info['nonboss'] = True
                            fm = self.family_maps(e)
                            info['maps'] |= fm if fm else {None}
                    if cons:
                        info['label'] = self.ct[cons[0]]['name']
                    if info['boss'] and info['nonboss']:
                        self.report['mixed_creature_lootid'].append(
                            f"{entry}: {[(e, self.ct[e]['name']) for e in cons]} (treated as boss)")
                        info['nonboss'] = False
                elif t == 'gameobject':
                    cons = [g for g in self.gt.values() if g['loot'] == entry and g['type'] == 3]
                    if not cons:
                        info['nonboss'] = True
                        info['maps'].add(None)
                    for g in cons:
                        maps = self.gspawn.get(g['entry'], set())
                        if g['entry'] in CHEST_MAPS:
                            maps = {CHEST_MAPS[g['entry']]}
                        im = {m for m in maps if m in inst}
                        if self.is_boss_chest(g, maps, im):
                            m = min(im)
                            info['boss'] = True
                            info['maps'].add(m)
                            info['bossinfo'].append((m, CHEST_DIFF.get(g['entry'], 0), g['entry'] in FINAL_CHESTS,
                                                     g['name']))
                        else:
                            info['nonboss'] = True
                            info['maps'] |= maps if maps else {None}
                    if cons:
                        info['label'] = cons[0]['name']
                    if info['boss'] and info['nonboss']:
                        self.report['mixed_gameobject_loot'].append(
                            f"{entry}: {[(g['entry'], g['name']) for g in cons]} (treated as boss)")
                        info['nonboss'] = False
                else:
                    info['nonboss'] = True
                    info['maps'].add(None)
                    info['label'] = f'{t} loot {entry}'
                self.src[(t, entry)] = info

    def chest_gear(self, loot):
        """Distinct gear items (quality >= 2) a gameobject loot id can give, through references."""
        out = set()
        stack = [('gameobject', loot)]
        seen = set()
        while stack:
            k = stack.pop()
            if k in seen:
                continue
            seen.add(k)
            for r in self.rows_by.get(k, []):
                if r['Reference']:
                    stack.append(('reference', r['Reference']))
                else:
                    it = self.items.get(r['Item'])
                    if it and it['class'] in (2, 4) and it['Quality'] >= 2:
                        out.add(r['Item'])
        return out

    def is_boss_chest(self, g, maps, im):
        if not hasattr(self, 'rows_by'):
            self.rows_by = defaultdict(list)
            for t in LOOT_TABLES:
                for r in self.rows[t]:
                    self.rows_by[(t, r['Entry'])].append(r)
        if g['entry'] in CHEST_MAPS:
            return True
        if not im or len(im) != len(maps):
            return False
        gear = self.chest_gear(g['loot'])
        if not gear:
            return False
        bop = [i for i in gear if self.items[i]['bonding'] == 1 and self.items[i]['Quality'] >= 3]
        return len(bop) * 2 >= len(gear)

    # ------------------------------------------------------------------ references
    def _references(self):
        """Propagate source contexts into reference tables (any depth)."""
        refs_of = defaultdict(set)    # source key -> reference ids it uses
        for t in LOOT_TABLES:
            for r in self.rows[t]:
                if r['Reference']:
                    refs_of[(t, r['Entry'])].add(r['Reference'])
        self.ref = defaultdict(lambda: dict(boss=False, nonboss=False, maps=set(), bossinfo=[], users=set()))
        for key, info in self.src.items():
            stack = [(rid, 0) for rid in refs_of.get(key, ())]
            seen = set()
            while stack:
                rid, depth = stack.pop()
                if rid in seen or depth > 6:
                    continue
                seen.add(rid)
                d = self.ref[rid]
                d['boss'] |= info['boss']
                d['nonboss'] |= info['nonboss']
                d['maps'] |= info['maps']
                d['bossinfo'] += info['bossinfo']
                d['users'].add(key)
                for sub in refs_of.get(('reference', rid), ()):
                    stack.append((sub, depth + 1))
        for rid in {r['Entry'] for r in self.rows['reference']}:
            if rid not in self.ref:
                d = self.ref[rid]
                d['nonboss'] = True
                d['maps'].add(None)

    def context(self, table, entry):
        if table == 'reference':
            return self.ref[entry]
        return self.src[(table, entry)]

    def map_kinds(self, maps):
        out = set()
        for m in maps:
            out.add(self.inst[m][2] if m in self.inst else 'world')
        return out


def summary(cx):
    c = Counter()
    for k, v in cx.src.items():
        c[(k[0], 'boss' if v['boss'] else 'nonboss')] += 1
    for rid, v in cx.ref.items():
        c[('reference', 'mixed' if v['boss'] and v['nonboss'] else 'boss' if v['boss'] else 'nonboss')] += 1
    return c
