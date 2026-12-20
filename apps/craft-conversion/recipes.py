"""Recipe definitions: profession, skill, reagents for every converted gear item and every tier piece."""
from collections import Counter

# ----------------------------------------------------------------------------------------------- professions
# key: (skill line, recipe item subclass, recipe prefix, recipe icon displayid, stock template craft spell)
PROFESSIONS = {
    'BS': dict(skill=164, sub=4, prefix='Plans', icon=15274, template=3292, bag=0, name='Blacksmithing'),
    'LW': dict(skill=165, sub=1, prefix='Pattern', icon=1102, template=2149, bag=8, name='Leatherworking'),
    'TA': dict(skill=197, sub=2, prefix='Pattern', icon=15274, template=2386, bag=0, name='Tailoring'),
    'EN': dict(skill=202, sub=3, prefix='Schematic', icon=6270, template=3956, bag=128, name='Engineering'),
    'JC': dict(skill=755, sub=10, prefix='Design', icon=6270, template=25280, bag=0, name='Jewelcrafting'),
    'EC': dict(skill=333, sub=8, prefix='Formula', icon=7798, template=14293, bag=64, name='Enchanting'),
    'AL': dict(skill=171, sub=6, prefix='Recipe', icon=15274, template=11459, bag=0, name='Alchemy'),
    'IN': dict(skill=773, sub=0, prefix='Technique', icon=36488, template=59475, bag=16, name='Inscription'),
}

# Item stat types (ItemModType)
PHYSICAL_STATS = {3, 4, 12, 13, 14, 15, 16, 17, 19, 20, 28, 29, 37, 38, 39, 44, 48}
CASTER_STATS = {5, 6, 18, 21, 30, 41, 42, 43, 45, 47}  # int, spirit, spell hit/crit/haste, healing, spell power, mp5
# Spell aura types on equip / use spells
PHYSICAL_AURAS = {9, 52, 99, 124, 138, 140, 166}     # attack speed, melee crit, (ranged) attack power, haste, AP %
CASTER_AURAS = {8, 13, 57, 71, 85, 110, 115, 123, 135, 136, 174, 175, 216}  # heal, spell dmg/heal/crit, regen, haste
AURA_MOD_STAT, AURA_MOD_RATING, AURA_PERIODIC_ENERGIZE = 29, 189, 24
AURA_PROC_TRIGGER, AURA_PERIODIC_TRIGGER = 42, 23
STAT_CASTER = {3, 4}                                  # MOD_STAT misc value: intellect, spirit
RATING_CASTER = (1 << 7) | (1 << 10) | (1 << 19)      # spell hit, crit, haste
RATING_PHYSICAL = ((1 << 5) | (1 << 6) | (1 << 8) | (1 << 9) | (1 << 17) | (1 << 18) | (1 << 23) | (1 << 24))
EFFECT_HEAL, EFFECT_ENERGIZE, EFFECT_TRIGGER = 10, 30, 64
CASTER_CLASSES = (1 << 4) | (1 << 7) | (1 << 8)       # priest, mage, warlock
PHYSICAL_CLASSES = (1 << 0) | (1 << 2) | (1 << 3) | (1 << 5)   # warrior, hunter, rogue, death knight
GUN_TEMPLATE = 3936   # Deadly Blunderbuss: stock guns need the anvil and a blacksmith hammer

MELEE_WEAPONS = {0, 1, 4, 5, 6, 7, 8, 11, 12, 13, 15, 16, 17}
LARGE_INVTYPES = {5, 7, 17, 20}   # chest, legs, two-hand, robe


def profession(it, spells):
    if it['RequiredSkill'] == 202:
        return 'EN'
    c, s, inv = it['class'], it['subclass'], it['InventoryType']
    if c == 2:
        if s in MELEE_WEAPONS:
            return 'BS'
        if s in (3, 18):
            return 'EN'
        if s == 2:
            return 'LW'   # bows: Woodworking has no client skill line yet
        if s == 10:
            return 'IN'   # staves: same reason
        if s == 19:
            return 'EC'
        return None
    if s == 1:
        return 'TA'
    if s in (2, 3):
        return 'LW'
    if s in (4, 5, 6):
        return 'BS'
    if s in (7, 8, 9, 10):
        return 'IN'
    if s == 0:
        if inv in (2, 11):
            return 'JC'
        if inv == 12:
            return trinket_profession(it, spells)
        if inv == 23:
            return 'IN'
        if inv == 16:
            return 'TA'
        return 'TA'   # other misc armor (held flowers, costume pieces)
    return None


def spell_score(spells, sid, depth=0):
    """(physical, caster) points of an equip / use spell, following proc and trigger spells one level."""
    phys = caster = 0
    if sid <= 0 or not spells.has(sid):
        return 0, 0
    raw = spells.raw(sid)
    for k in range(3):
        eff, aura, misc, trig = raw[71 + k], raw[95 + k], raw[110 + k], raw[116 + k]
        if aura in PHYSICAL_AURAS:
            phys += 1
        elif aura in CASTER_AURAS:
            caster += 1
        elif aura == AURA_MOD_STAT and misc >= 0:
            if misc in STAT_CASTER:
                caster += 1
            elif misc in (0, 1):
                phys += 1
        elif aura == AURA_MOD_RATING:
            caster += bool(misc & RATING_CASTER)
            phys += bool(misc & RATING_PHYSICAL)
        elif aura == AURA_PERIODIC_ENERGIZE and misc == 0:
            caster += 1
        if eff in (EFFECT_HEAL, EFFECT_ENERGIZE) and not (eff == EFFECT_ENERGIZE and misc != 0):
            caster += 1
        if depth == 0 and trig and (aura in (AURA_PROC_TRIGGER, AURA_PERIODIC_TRIGGER) or eff == EFFECT_TRIGGER):
            p, c = spell_score(spells, trig, 1)
            phys += p
            caster += c
    return phys, caster


def trinket_profession(it, spells):
    """Alchemy for caster trinkets (spell power, healing, mana, intellect, spirit), Engineering otherwise."""
    phys = caster = 0
    for i in range(1, 11):
        t, v = it['stat_type%d' % i], it['stat_value%d' % i]
        if v > 0:
            if t in PHYSICAL_STATS:
                phys += 1
            elif t in CASTER_STATS:
                caster += 1
    for i in range(1, 6):
        p, c = spell_score(spells, it['spellid_%d' % i])
        phys += p
        caster += c
    if caster == phys:
        cls = it['AllowableClass'] & 0x7FF if it['AllowableClass'] > 0 else 0
        if cls and not cls & ~CASTER_CLASSES:
            return 'AL'
        if cls and not cls & ~PHYSICAL_CLASSES:
            return 'EN'
    return 'AL' if caster > phys else 'EN'


def craft_template(prof, it):
    if prof == 'EN' and it['class'] == 2 and it['subclass'] in (3, 18):
        return GUN_TEMPLATE
    return PROFESSIONS[prof]['template']


# ----------------------------------------------------------------------------------------------- tiers / skill
TIER_MAX_LEVEL = (15, 30, 40, 50, 60, 70)


def level_tier(level):
    for i, top in enumerate(TIER_MAX_LEVEL):
        if level <= top:
            return i + 1
    return 7


def expansion_guess(it):
    """Expansion for items without an instance source (world drops)."""
    lvl, ilvl, qual = it['RequiredLevel'], it['ItemLevel'], it['Quality']
    if lvl >= 71 or ilvl >= 166:
        return 2
    if ilvl <= 65 or lvl <= 57 or (lvl <= 60 and qual >= 4 and ilvl <= 92):
        return 0
    if lvl >= 68 and ilvl >= 130 and not (qual >= 4 and lvl == 70 and ilvl <= 164):
        return 2
    return 1


def mat_tier(it, exp):
    if exp == 1:
        return 6
    if exp == 2:
        return 7
    if it['RequiredLevel']:
        return min(5, level_tier(it['RequiredLevel']))
    return min(5, level_tier(it['ItemLevel']))


def skill_for(it, exp):
    """Required skill: the item level band in stock skill (RFC pilot: ilvl 18 -> 90)."""
    ilvl = it['ItemLevel']
    if exp == 0:
        s = min(300, 5 * ilvl)
    elif exp == 1:
        s = min(375, max(300, 300 + (ilvl - 66) * 75 / 49))
    else:
        s = min(450, max(350, 350 + (ilvl - 130) * 100 / 70))
    return max(5, int(round(s / 5.0)) * 5)


# ----------------------------------------------------------------------------------------------- materials
# Base materials per profession, tier 1-7 (two entries: green items / blue and epic items).
BASE = {
    'BS': [(2840,) * 2, (2841,) * 2, (3575,) * 2, (3860,) * 2, (12359,) * 2, (23445, 23446), (36916, 36913)],
    'EN': [(2840,) * 2, (2841,) * 2, (3575,) * 2, (3860,) * 2, (12359,) * 2, (23445, 23446), (36916, 36913)],
    'JC': [(2840,) * 2, (2841,) * 2, (3577,) * 2, (6037,) * 2, (12359,) * 2, (23445, 23446), (36916, 36913)],
    'LW': [(2318,) * 2, (2319,) * 2, (4234,) * 2, (4304,) * 2, (8170,) * 2, (21887,) * 2, (33568,) * 2],
    'TA': [(2996,) * 2, (2997,) * 2, (4305,) * 2, (4339,) * 2, (14048,) * 2, (21840,) * 2, (41510,) * 2],
    'EC': [(10940,) * 2, (11083,) * 2, (11137,) * 2, (11176,) * 2, (16204,) * 2, (22445,) * 2, (34054,) * 2],
    'AL': [(765,) * 2, (2453,) * 2, (3821,) * 2, (8838,) * 2, (13463,) * 2, (22785,) * 2, (36901,) * 2],
    'IN': [(39469,) * 2, (43116,) * 2, (43118,) * 2, (43120,) * 2, (43122,) * 2, (43124,) * 2, (43126,) * 2],
}
# Secondary material per profession and tier, and its count by output quality (green, blue, epic).
SECONDARY = {
    'BS': ([3470, 3478, 3486, 7966, 12644, 22573, 37701], (1, 2, 3)),     # grinding stones, Mote / Crystallized Earth
    'EN': ([4359, 4375, 4387, 10560, 15994, 23783, 39681], (1, 1, 2)),    # Salvage Parts' engineering parts
    'JC': ([774, 1206, 1529, 3864, 12799, 23077, 36917], (1, 1, 2)),      # uncommon gems
    'LW': ([2320, 2321, 4291, 8343, 14341, 14341, 38426], (1, 2, 3)),     # thread
    'TA': ([2320, 2321, 4291, 8343, 14341, 14341, 38426], (1, 2, 3)),
    'EC': ([10938, 10998, 11134, 11174, 16202, 22447, 34056], (1, 2, 3)),  # lesser essences
    'AL': ([3371, 3371, 3372, 3372, 8925, 18256, 18256], (1, 2, 3)),      # vials
    'IN': ([39354, 39354, 39354, 10648, 10648, 39501, 39502], (1, 2, 3)),  # parchment
}
# One rarer material for world-drop epics, per tier.
RARE = [1210, 1705, 7909, 7910, 12363, 23436, 36918]

SHARD = {0: 100600, 1: 100602, 2: 100604}
ESSENCE = {0: 100601, 1: 100603, 2: 100605}

# Base material count = about 2x the Salvage average for the quality (green 1.5, blue 2.5, epic 3.5), +2 for
# two-handers, chests, robes and legs; Salvage gives 1-2 / 2-3 / 3-4 (+1 large), so a craft always costs more.
BASE_COUNT = {2: 3, 3: 5, 4: 7}
LARGE_BONUS = 2

DUNGEON_TOKENS = {2: 2, 3: 3, 4: 4}
RAID_TOKENS = {2: 3, 3: 4, 4: 5}
RAID_DIFF_EXTRA = {0: 0, 1: 1, 2: 1, 3: 2}


def base_reagents(prof, it, tier, qual):
    q = min(4, max(2, qual))
    out = []
    base = BASE[prof][tier - 1][0 if q == 2 else 1]
    n = BASE_COUNT[q] + (LARGE_BONUS if it['InventoryType'] in LARGE_INVTYPES else 0)
    out.append((base, n))
    sec, counts = SECONDARY[prof]
    out.append((sec[tier - 1], counts[q - 2]))
    return out


def merge(reagents):
    c = Counter()
    order = []
    for i, n in reagents:
        if i not in c:
            order.append(i)
        c[i] += n
    return [(i, c[i]) for i in order]
