"""Which loot rows turn into recipe drops, and what each converted item's sources are."""
from collections import Counter, defaultdict

from data import LOOT_TABLES

INVTYPE_NON_EQUIP, INVTYPE_BODY, INVTYPE_TABARD = 0, 4, 19
WEAPON_MISC, WEAPON_FISHING_POLE = 14, 20
BIND_QUEST = (4, 5)
# Tables left alone: spell loot holds craft outputs (64051 Rituals of the New Moon creates 45854 through it),
# skinning loot only Loque'Nahak's pelt.
SKIP_TABLES = {'spell', 'skinning'}


def ineligible_reason(it):
    """None when the item is gear this conversion makes craftable."""
    if it['class'] not in (2, 4):
        return 'not weapon/armor'
    if it['InventoryType'] == INVTYPE_NON_EQUIP:
        return 'cannot be equipped'
    if it['InventoryType'] in (INVTYPE_BODY, INVTYPE_TABARD):
        return 'shirt/tabard'
    if it['class'] == 2 and it['subclass'] in (WEAPON_MISC, WEAPON_FISHING_POLE):
        return 'misc weapon / fishing pole'
    if it['bonding'] in BIND_QUEST or it['startquest']:
        return 'quest item'
    if it['Quality'] >= 5:
        return 'legendary or better'
    if it['Quality'] < 2:
        return 'grey/white'
    return None


class Conversion:
    def __init__(self, cx, items, report):
        self.cx = cx
        self.items = items
        self.report = report
        self.rows = []          # (table, row dict) converted, in stock form
        self.kept = Counter()   # why gear rows stay
        self.info = defaultdict(lambda: dict(boss=Counter(), maps=set(), nonboss=False, tables=set(), rows=0))
        self._scan()

    def _scan(self):
        cx, items = self.cx, self.items
        for t in LOOT_TABLES:
            if t in SKIP_TABLES:
                continue
            for r in cx.rows[t]:
                if r['Reference']:
                    continue
                it = items.get(r['Item'])
                if not it or it['class'] not in (2, 4):
                    continue
                ctx = cx.context(t, r['Entry'])
                is_boss = ctx['boss'] if t != 'reference' else (ctx['boss'] and not ctx['nonboss'])
                inf = self.info[r['Item']]
                inf['maps'] |= ctx['maps']
                why = ineligible_reason(it)
                if why:
                    if it['Quality'] >= 2:
                        self.kept[why] += 1
                    continue
                if not is_boss:
                    inf['nonboss'] = True     # also a world / chest drop: costed as a world recipe
                if not is_boss and it['Quality'] < 3:
                    self.kept['green, not boss loot'] += 1
                    continue
                self.rows.append((t, r))
                inf['rows'] += 1
                inf['tables'].add(t)
                if is_boss:
                    for m, slot, final, label in ctx['bossinfo']:
                        inf['boss'][(m, slot, final)] += 1
        self.converted = sorted({r['Item'] for _, r in self.rows})
