#!/usr/bin/env python3
"""Build the client patch (patch-enUS-4.MPQ) for this server's custom content.

Reads pristine DBCs from the extractor output, merges the custom rows from the world DB, writes the
patched DBCs to a staging folder, packs them with smpq and validates the result. Python 3 stdlib only.
See README.md in this folder.
"""

import argparse
import datetime
import os
import shutil
import struct
import subprocess
import sys
import tempfile

HEADER = struct.Struct("<4s4I")
MAGIC = b"WDBC"

# spell_dbc rows >= 100000 that ship with upstream AzerothCore (data/sql/base/db_world/spell_dbc.sql).
# They are serverside-only spells, so the client must not get them.
UPSTREAM_SERVERSIDE_SPELLS = {100001, 100099, 100100, 100101, 100102}

CUSTOM_MIN_ID = 100000

# Borrowed Blizzard records renamed for mod-item-enhancements. Field indices follow the client layout
# (SpellEntryfmt / SpellItemEnchantmentfmt in src/server/shared/DataStores/DBCfmt.h; enUS = locale 0).
SPELL_NAME_ENUS = 136
SPELL_DESCRIPTION_ENUS = 170
ENCHANT_NAME_ENUS = 14
KIT_SPELL = 47101
KIT_ENCHANT = 3288
STRING_OVERRIDES = {
    "Spell.dbc": {
        KIT_SPELL: {
            SPELL_NAME_ENUS: "Apply Upgrade Kit",
            SPELL_DESCRIPTION_ENUS: "Raises the enhancement step of a weapon or armor piece by one. "
                                    "Existing enchants and gems are kept.",
        },
    },
    "SpellItemEnchantment.dbc": {
        # Shown only in the client's "Do you want to replace X with Y?" prompt (see README).
        KIT_ENCHANT: {ENCHANT_NAME_ENUS: "Upgrade Kit (current enchant is kept)"},
    },
}

ITEM_COLUMNS = ["entry", "class", "subclass", "SoundOverrideSubclass", "Material", "displayid",
                "InventoryType", "sheath"]

STRING_TYPES = {"char", "varchar", "text", "tinytext", "mediumtext", "longtext"}
FLOAT_TYPES = {"float", "double", "decimal"}


class Dbc:
    def __init__(self, path):
        data = open(path, "rb").read()
        magic, count, fields, size, strsize = HEADER.unpack_from(data)
        if magic != MAGIC:
            raise SystemExit(f"{path}: not a WDBC file")
        if size != fields * 4:
            raise SystemExit(f"{path}: record size {size} != {fields} fields * 4")
        if len(data) != HEADER.size + count * size + strsize:
            raise SystemExit(f"{path}: size mismatch")
        self.fields = fields
        self.size = size
        body = data[HEADER.size:HEADER.size + count * size]
        self.records = [body[i * size:(i + 1) * size] for i in range(count)]
        self.strings = bytearray(data[HEADER.size + count * size:])
        if strsize < 1 or self.strings[0] != 0:
            raise SystemExit(f"{path}: string block must start with NUL")
        self.added = {}

    def record_id(self, record):
        return struct.unpack_from("<I", record)[0]

    def ids(self):
        return [self.record_id(r) for r in self.records]

    def add_string(self, text):
        if not text:
            return 0
        if text not in self.added:
            self.added[text] = len(self.strings)
            self.strings += text.encode("utf-8") + b"\0"
        return self.added[text]

    def get_string(self, offset):
        end = self.strings.index(b"\0", offset)
        return self.strings[offset:end].decode("utf-8")

    def merge(self, new_records):
        """Replace records whose ID exists, append the rest. Keeps an ID-sorted file sorted."""
        ids = self.ids()
        was_sorted = ids == sorted(ids)
        index = {rid: i for i, rid in enumerate(ids)}
        replaced, appended = [], []
        for rid in sorted(new_records):
            if rid in index:
                self.records[index[rid]] = new_records[rid]
                replaced.append(rid)
            else:
                self.records.append(new_records[rid])
                appended.append(rid)
        if was_sorted:
            self.records.sort(key=self.record_id)
        return replaced, appended

    def write(self, path):
        with open(path, "wb") as out:
            out.write(HEADER.pack(MAGIC, len(self.records), self.fields, self.size, len(self.strings)))
            out.writelines(self.records)
            out.write(self.strings)


def mysql(args, query):
    env = dict(os.environ, MYSQL_PWD=args.password)
    cmd = [args.mysql, "-h", args.host, "-P", str(args.port), "-u", args.user, "--batch",
           "--skip-column-names", args.database, "-e", query]
    res = subprocess.run(cmd, env=env, capture_output=True, text=True)
    if res.returncode != 0:
        raise SystemExit(f"mysql failed: {res.stderr.strip()}")
    return [line.split("\t") for line in res.stdout.splitlines()]


def table_columns(args, table):
    rows = mysql(args, "SELECT COLUMN_NAME, DATA_TYPE FROM information_schema.COLUMNS "
                       f"WHERE TABLE_SCHEMA = '{args.database}' AND TABLE_NAME = '{table}' "
                       "ORDER BY ORDINAL_POSITION")
    return [(name, dtype.lower()) for name, dtype in rows]


def fetch(args, table, columns, where):
    """Rows as lists of Python values; strings travel hex-encoded so tabs/newlines/NULL are exact."""
    select = []
    for name, dtype in columns:
        select.append(f"HEX(`{name}`)" if dtype in STRING_TYPES else f"`{name}`")
    rows = mysql(args, f"SELECT {', '.join(select)} FROM `{table}` WHERE {where} ORDER BY 1")
    out = []
    for raw in rows:
        values = []
        for (name, dtype), cell in zip(columns, raw):
            if dtype in STRING_TYPES:
                values.append("" if cell == "NULL" else bytes.fromhex(cell).decode("utf-8"))
            elif cell == "NULL":
                values.append(0)
            elif dtype in FLOAT_TYPES:
                values.append(float(cell))
            else:
                values.append(int(cell))
        out.append(values)
    return out


def pack_row(dbc, columns, values):
    if len(columns) != dbc.fields:
        raise SystemExit(f"{len(columns)} DB columns != {dbc.fields} DBC fields")
    parts = []
    for (name, dtype), value in zip(columns, values):
        if dtype in STRING_TYPES:
            parts.append(struct.pack("<I", dbc.add_string(value)))
        elif dtype in FLOAT_TYPES:
            parts.append(struct.pack("<f", value))
        else:
            parts.append(struct.pack("<I", value & 0xFFFFFFFF))
    return b"".join(parts)


def apply_overrides(dbc, name):
    out = {}
    index = {dbc.record_id(r): r for r in dbc.records}
    for rid, fields in STRING_OVERRIDES.get(name, {}).items():
        if rid not in index:
            raise SystemExit(f"{name}: record {rid} to rename not found")
        values = list(struct.unpack(f"<{dbc.fields}I", index[rid]))
        for field, text in fields.items():
            values[field] = dbc.add_string(text)
        out[rid] = struct.pack(f"<{dbc.fields}I", *values)
    return out


def build(args):
    """Returns {dbc name: (Dbc, {id: (columns, values) or None for overrides}, replaced, appended)}."""
    spell_cols = table_columns(args, "spell_dbc")
    sla_cols = table_columns(args, "skilllineability_dbc")
    item_cols = [(c, "int") for c in ITEM_COLUMNS]
    sie_cols = table_columns(args, "spellitemenchantment_dbc")
    excluded = ",".join(str(i) for i in sorted(UPSTREAM_SERVERSIDE_SPELLS))
    sources = {
        "Spell.dbc": (spell_cols, fetch(args, "spell_dbc", spell_cols,
                                        f"ID >= {CUSTOM_MIN_ID} AND ID NOT IN ({excluded})")),
        "SkillLineAbility.dbc": (sla_cols, fetch(args, "skilllineability_dbc", sla_cols,
                                                 f"ID >= {CUSTOM_MIN_ID}")),
        "Item.dbc": (item_cols, fetch(args, "item_template", item_cols, f"entry >= {CUSTOM_MIN_ID}")),
        "SpellItemEnchantment.dbc": (sie_cols, fetch(args, "spellitemenchantment_dbc", sie_cols,
                                                     f"ID >= {CUSTOM_MIN_ID}")),
    }
    result = {}
    for name, (columns, rows) in sources.items():
        dbc = Dbc(os.path.join(args.base, name))
        new = apply_overrides(dbc, name)
        expected = {rid: None for rid in new}
        for values in rows:
            rid = values[0]
            if rid in new:
                raise SystemExit(f"{name}: {rid} is both a DB row and a rename override")
            new[rid] = pack_row(dbc, columns, values)
            expected[rid] = (columns, values)
        replaced, appended = dbc.merge(new)
        result[name] = (dbc, expected, replaced, appended)
    return result


def check(cond, msg, errors):
    if not cond:
        errors.append(msg)


def validate_dbc(name, path, base_path, expected, errors):
    out = Dbc(path)
    base = Dbc(base_path)
    data_len = os.path.getsize(path)
    check(data_len == HEADER.size + len(out.records) * out.size + len(out.strings),
          f"{name}: header math", errors)
    check(out.fields == base.fields and out.size == base.size, f"{name}: layout changed", errors)
    check(out.strings[-1] == 0, f"{name}: string block not NUL-terminated", errors)
    check(out.strings[:len(base.strings)] == base.strings, f"{name}: base string block changed", errors)
    ids = out.ids()
    counts = {}
    for rid in ids:
        counts[rid] = counts.get(rid, 0) + 1
    for rid in expected:
        check(counts.get(rid) == 1, f"{name}: id {rid} present {counts.get(rid, 0)} times", errors)
    check(len(ids) == len(set(ids)), f"{name}: duplicate ids", errors)
    base_ids = base.ids()
    if base_ids == sorted(base_ids):
        check(ids == sorted(ids), f"{name}: not sorted by id", errors)
    out_index = {out.record_id(r): r for r in out.records}
    identical = 0
    for record in base.records:
        rid = base.record_id(record)
        if rid in expected:
            continue
        if out_index.get(rid) == record:
            identical += 1
        else:
            errors.append(f"{name}: base record {rid} changed")
    added = len(set(expected) - set(base_ids))
    check(len(ids) == len(base_ids) + added, f"{name}: record count", errors)
    # Every custom record must decode back to the DB values.
    for rid, source in expected.items():
        values = struct.unpack(f"<{out.fields}I", out_index[rid])
        if source is None:
            for field, text in STRING_OVERRIDES[name][rid].items():
                check(out.get_string(values[field]) == text, f"{name}: {rid} field {field} text", errors)
            continue
        columns, db_values = source
        for i, ((col, dtype), want) in enumerate(zip(columns, db_values)):
            if dtype in STRING_TYPES:
                got = out.get_string(values[i]) if values[i] else ""
            elif dtype in FLOAT_TYPES:
                got = struct.unpack("<f", struct.pack("<I", values[i]))[0]
                want = struct.unpack("<f", struct.pack("<f", want))[0]
            else:
                got, want = values[i], want & 0xFFFFFFFF
            if got != want:
                errors.append(f"{name}: {rid}.{col} = {got!r}, DB has {want!r}")
    print(f"  {name}: {len(ids)} records ({len(base_ids)} base, {added} added, "
          f"{len(set(expected) & set(base_ids))} replaced), {identical} base records byte-identical, "
          f"string block {len(base.strings)} -> {len(out.strings)} bytes")
    return out, out_index


def spot_print(staged):
    spell, spells = staged["Spell.dbc"]
    sla, slas = staged["SkillLineAbility.dbc"]
    item, items = staged["Item.dbc"]
    sie, sies = staged["SpellItemEnchantment.dbc"]
    by_spell = {struct.unpack_from("<I", r, 8)[0]: struct.unpack("<14I", r) for r in slas.values()}
    print("  Spot checks:")
    for sid in (100200, 101000, KIT_SPELL, 105000, 105001, 105002, 105003):
        if sid not in spells:
            print(f"    spell {sid}: MISSING")
            continue
        v = struct.unpack(f"<{spell.fields}i", spells[sid])
        line = (f"    spell {sid} '{spell.get_string(v[SPELL_NAME_ENUS])}': reagent {v[52]} x{v[60]}, "
                f"effect {v[71]}, creates {v[107]}, enchant {v[110]}, targets {v[16]}")
        if sid in by_spell:
            s = by_spell[sid]
            line += f"; SkillLineAbility {s[0]}: skill {s[1]}, min rank {s[7]}, acquire {s[9]}"
        print(line)
    desc = struct.unpack_from("<I", spells[KIT_SPELL], SPELL_DESCRIPTION_ENUS * 4)[0]
    print(f"    spell {KIT_SPELL} description: '{spell.get_string(desc)}'")
    for iid in (100031, 100100, 100400):
        if iid in items:
            v = struct.unpack("<8i", items[iid])
            print(f"    item {iid}: class {v[1]}, subclass {v[2]}, sound {v[3]}, material {v[4]}, "
                  f"display {v[5]}, invtype {v[6]}, sheath {v[7]}")
        else:
            print(f"    item {iid}: MISSING")
    v = struct.unpack(f"<{sie.fields}I", sies[KIT_ENCHANT])
    print(f"    enchant {KIT_ENCHANT}: '{sie.get_string(v[ENCHANT_NAME_ENUS])}', effects {v[2:5]}")
    for eid in (100000, 100007):
        if eid in sies:
            v = struct.unpack(f"<{sie.fields}I", sies[eid])
            print(f"    enchant {eid}: '{sie.get_string(v[ENCHANT_NAME_ENUS])}', effects {v[2:5]}")
        else:
            print(f"    enchant {eid}: MISSING")


# --- MPQ hash-table check (Blizzard algorithm, independent of smpq) ---------------------------------

def _crypt_table():
    table, seed = [0] * 0x500, 0x00100001
    for i in range(0x100):
        idx = i
        for _ in range(5):
            seed = (seed * 125 + 3) % 0x2AAAAB
            hi = (seed & 0xFFFF) << 16
            seed = (seed * 125 + 3) % 0x2AAAAB
            table[idx] = hi | (seed & 0xFFFF)
            idx += 0x100
    return table


CRYPT = _crypt_table()


def mpq_hash(name, kind):
    s1, s2 = 0x7FED7FED, 0xEEEEEEEE
    for ch in name.upper().encode("ascii"):
        s1 = (CRYPT[kind * 0x100 + ch] ^ (s1 + s2)) & 0xFFFFFFFF
        s2 = (ch + s1 + s2 + (s2 << 5) + 3) & 0xFFFFFFFF
    return s1


def mpq_decrypt(data, key):
    out, seed2 = [], 0xEEEEEEEE
    for (value,) in struct.iter_unpack("<I", data):
        seed2 = (seed2 + CRYPT[0x400 + (key & 0xFF)]) & 0xFFFFFFFF
        plain = value ^ ((key + seed2) & 0xFFFFFFFF)
        key = ((((~key) << 21) + 0x11111111) | (key >> 11)) & 0xFFFFFFFF
        seed2 = (plain + seed2 + (seed2 << 5) + 3) & 0xFFFFFFFF
        out.append(plain)
    return out


def mpq_has_file(path, name):
    data = open(path, "rb").read()
    if data[:4] != b"MPQ\x1a":
        raise SystemExit(f"{path}: no MPQ header at offset 0")
    hash_pos, _, hash_size = struct.unpack_from("<III", data, 16)
    table = mpq_decrypt(data[hash_pos:hash_pos + hash_size * 16], mpq_hash("(hash table)", 3))
    start = mpq_hash(name, 0) % hash_size
    a, b = mpq_hash(name, 1), mpq_hash(name, 2)
    for n in range(hash_size):
        i = (start + n) % hash_size
        ha, hb, _, block = table[i * 4:i * 4 + 4]
        if block == 0xFFFFFFFF:
            return False
        if ha == a and hb == b and block != 0xFFFFFFFE:
            return True
    return False


def package(args, names):
    mpq = os.path.join(args.staging, args.mpq_name)
    files = [f"DBFilesClient/{n}" for n in names]
    # -A: no (attributes) file, so the archive carries no timestamps and is reproducible.
    cmd = [args.smpq, "--create", "--mpq-version", "1", "--force", "--no-attributes", "--quiet",
           args.mpq_name] + files
    res = subprocess.run(cmd, cwd=args.staging, capture_output=True, text=True)
    if res.returncode != 0:
        raise SystemExit(f"smpq failed: {res.stdout}{res.stderr}")
    return mpq


def validate_mpq(args, mpq, names, errors):
    listing = subprocess.run([args.smpq, "--list", mpq], capture_output=True, text=True).stdout
    print("  MPQ listing:")
    for line in listing.splitlines():
        print(f"    {line.strip()}")
    for n in names:
        internal = f"DBFilesClient\\{n}"
        check(mpq_has_file(mpq, internal), f"MPQ: hash lookup of {internal} failed", errors)
    with tempfile.TemporaryDirectory() as tmp:
        files = [f"DBFilesClient/{n}" for n in names]
        subprocess.run([args.smpq, "--extract", "--quiet", os.path.abspath(mpq)] + files, cwd=tmp,
                       check=True, capture_output=True)
        for n in names:
            extracted = os.path.join(tmp, "DBFilesClient", n)
            same = os.path.exists(extracted) and \
                open(extracted, "rb").read() == open(os.path.join(args.staging, "DBFilesClient", n), "rb").read()
            check(same, f"MPQ: extracted {n} differs from staged file", errors)
    print(f"  MPQ: {os.path.getsize(mpq)} bytes; hash lookups (backslash names) and extract round-trip done")


def install(args, mpq):
    data_dir = os.path.join(args.client, "Data", "enUS")
    if not os.path.isdir(data_dir):
        raise SystemExit(f"client data folder not found: {data_dir}")
    target = os.path.join(data_dir, args.mpq_name)
    if os.path.exists(target):
        stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
        backup = f"{target}.{stamp}.bak"
        shutil.copy2(target, backup)
        print(f"  backed up existing {args.mpq_name} -> {backup}")
    shutil.copyfile(mpq, target)
    print(f"  installed {target}")
    wdb = os.path.join(args.client, "Cache", "WDB")
    if os.path.isdir(wdb):
        shutil.rmtree(wdb)
        print(f"  cleared {wdb} (cached item/quest/creature names; the client rebuilds it)")
    else:
        print(f"  no WDB cache at {wdb}")


def main():
    home = os.path.expanduser("~")
    p = argparse.ArgumentParser(description="Build patch-enUS-4.MPQ from the world DB's custom rows.")
    p.add_argument("--base", default=os.path.join(home, "acore-extract", "dbc"),
                   help="pristine extracted DBCs (read-only)")
    p.add_argument("--staging", default=os.path.join(home, "wow-patch-staging"),
                   help="staging root; DBCs go to <staging>/DBFilesClient, the MPQ to <staging>")
    p.add_argument("--mpq-name", default="patch-enUS-4.MPQ")
    p.add_argument("--client", default=os.path.join(home, "Games", "ebonhold", "drive_c", "WoW",
                                                    "ChromieCraft_3.3.5a"),
                   help="client root (contains Data/ and Cache/)")
    p.add_argument("--install", action="store_true", help="copy the MPQ into the client and clear Cache/WDB")
    p.add_argument("--mysql", default=shutil.which("mysql") or "mysql")
    p.add_argument("--smpq", default=shutil.which("smpq") or "smpq")
    p.add_argument("--host", default="127.0.0.1")
    p.add_argument("--port", type=int, default=3306)
    p.add_argument("--user", default="acore")
    p.add_argument("--password", default=os.environ.get("MYSQL_PWD", "acore"))
    p.add_argument("--database", default="acore_world")
    args = p.parse_args()

    if os.path.realpath(os.path.join(args.staging, "DBFilesClient")) == os.path.realpath(args.base):
        raise SystemExit("staging folder must not be the base DBC folder")

    print("Building DBCs from", args.database)
    result = build(args)
    out_dir = os.path.join(args.staging, "DBFilesClient")
    os.makedirs(out_dir, exist_ok=True)
    names = sorted(result)
    for name in names:
        dbc, _, replaced, appended = result[name]
        dbc.write(os.path.join(out_dir, name))
        print(f"  wrote {name}: {len(appended)} appended, replaced {replaced or 'none'}")

    print("Validating DBCs")
    errors, staged = [], {}
    for name in names:
        staged[name] = validate_dbc(name, os.path.join(out_dir, name), os.path.join(args.base, name),
                                    result[name][1], errors)
    spot_print(staged)

    print("Packaging")
    mpq = package(args, names)
    validate_mpq(args, mpq, names, errors)

    if errors:
        print("VALIDATION FAILED:")
        for e in errors:
            print("  " + e)
        return 1
    print("Validation passed")

    if args.install:
        print("Installing")
        install(args, mpq)
    return 0


if __name__ == "__main__":
    sys.exit(main())
