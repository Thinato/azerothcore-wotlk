# Client patch generator

`build_client_patch.py` builds `patch-enUS-4.MPQ`, the client-side half of this server's custom content.
The server merges `spell_dbc`, `skilllineability_dbc` etc. from the world DB into its DBC stores at
startup, but the 3.3.5a client (build 12340) only knows what its own DBCs contain: without matching
records it cannot show custom recipes in the trade-skill window or the class/icon of custom items.

Python 3 standard library only. External tools: the `mysql` client and `smpq` (StormLib CLI, AUR).

## Usage

```sh
python3 apps/client-patch/build_client_patch.py            # build + validate, staging only
python3 apps/client-patch/build_client_patch.py --install  # also install into the client
```

Re-run it after every change to custom spells, recipes or items, then restart the client (and the
worldserver, for the DB side). The output is deterministic: same DB + same base DBCs give the same bytes.

| Option | Default |
|---|---|
| `--base` | `~/acore-extract/dbc` (pristine extractor output, never written) |
| `--staging` | `~/wow-patch-staging` (DBCs in `DBFilesClient/`, the MPQ at the root) |
| `--client` | `~/Games/ebonhold/drive_c/WoW/ChromieCraft_3.3.5a` |
| `--host`, `--port` | `127.0.0.1`, `3306` |
| `--user`, `--password` | `acore`, `acore` (or `$MYSQL_PWD`) |
| `--database` | `acore_world` |
| `--mysql` / `--smpq` | first `mysql` / `smpq` on `PATH` |
| `--mpq-name` | `patch-enUS-4.MPQ` |

`--install` copies the MPQ to `<client>/Data/enUS/`, first saving any existing file as
`patch-enUS-4.MPQ.<timestamp>.bak`, and deletes `<client>/Cache/WDB` (the client caches item names and
tooltips there; it is rebuilt from server queries). Close the client first.

## AddOns

The UI AddOns (combined bags, unified profession window) are not part of the MPQ. They live in
`apps/addons/` and install with `python3 apps/addons/install_addons.py` (same `--client` default as this
script); see `apps/addons/README.md`.

## What goes into the MPQ

Upstream serverside spells 100001 and 100099-100102 ship with AzerothCore's base SQL
(`data/sql/base/db_world/spell_dbc.sql`) and are left out (`UPSTREAM_SERVERSIDE_SPELLS`).

| DBC | Source | Notes |
|---|---|---|
| `Spell.dbc` | `spell_dbc` rows with `ID >= 100000` | Plus the rename of spell 47101 |
| `SkillLineAbility.dbc` | `skilllineability_dbc` rows with `ID >= 100000` | Links each recipe to its skill line |
| `Item.dbc` | `item_template` rows with `entry >= 100000` | Class, subclass, sound, material, display, slot, sheath |
| `SpellItemEnchantment.dbc` | rename of enchant 3288 | |

Merge rule: a record whose ID exists in the base DBC is replaced in place, any other is appended. If
the base file is sorted by ID the output is re-sorted (Spell, Item and SpellItemEnchantment are sorted;
the stock SkillLineAbility.dbc is not, which shows the client indexes records by ID and does not need
order, but sorted files are kept sorted to be safe).

Layout: `spell_dbc` and `skilllineability_dbc` have exactly one column per client field, in client order
(`SpellEntryfmt` / `SkillLineAbilityfmt` in `src/server/shared/DataStores/DBCfmt.h`; the script aborts
if the column count differs from the DBC's field count). Column types come from `information_schema`:
`float` columns are packed as floats, text columns become offsets into the string block (16 locale
strings followed by an int `*_Mask` column), everything else is a 32-bit int. Strings are read with
`HEX()` so NULL, tabs and newlines survive. New strings are appended after the untouched base string
block, so base records keep their exact bytes.

### Kit spell 47101 and enchant 3288

mod-item-enhancements borrows Blizzard test spell 47101 ("Test Riding Crop Enchant", effect 53
ENCHANT_ITEM, enchant 3288) as the use spell of every upgrade kit; the server script cancels the enchant
on hit and raises the item's enhancement step instead. The patch renames:

- spell 47101 to **Apply Upgrade Kit** (cast bar) with a plain description (the kits' "Use:" tooltip line);
- enchant 3288 to **Upgrade Kit (current enchant is kept)**.

The "Do you want to replace X with Y?" prompt cannot be switched off with a DBC field. The client raises
it for any permanent-enchant spell (effect 53) cast on an item that already has a permanent enchant;
no known `Spell.dbc` or `SpellItemEnchantment.dbc` field suppresses it. The prompt shows the enchant
names, so 3288's new name tells the player the enchant is not lost (the enhancement does not use an
enchant slot). Removing the prompt would need a different spell effect on
the client side, which changes how the client picks the item target; that is untested and not done.

## Validation (built in, fails the run on any error)

- Re-parses each written DBC: header math (`20 + recordCount * recordSize + stringBlockSize` = file
  size), unchanged field count / record size, NUL-terminated string block whose base part is unchanged.
- Every custom ID is present exactly once; sorted files are still sorted; record count = base + added.
- Every base record not replaced is byte-identical to the pristine file.
- Every custom record decodes back to the DB values (ints, floats, strings).
- Spot prints: spells 100200 (Craft Linen Cloth), 101000 (first kit recipe), 47101, 105000-105003 (Salvage,
  with their `Targets` mask); items 100031
  (crate), 100100 (wood), 100400 (kit); enchant 3288.
- MPQ: `smpq --list`, a hash-table lookup of each `DBFilesClient\<name>.dbc` using the Blizzard hash
  (independent of smpq, so backslash paths are proven), and an extract round-trip compared byte for byte.

The archive is MPQ v1, zlib, built from the staging root so internal paths are `DBFilesClient\X.dbc`,
and without an `(attributes)` file so it contains no timestamps.

## Why patch-enUS-4

Locale patches `patch-enUS-N.MPQ` load with the highest priority. ChromieCraft already ships `-2` and
`-3`, so `-4` is the next free slot.

## Next steps (not done here)

- `SkillLine.dbc` entries for Woodcutting (900) and Woodworking (901), plus their `SkillLineAbility`
  rows and `SkillRaceClassInfo` / `SkillTiers` as needed; then Joinery recipes 101048-101052.
- Client display of the raised skill cap (1000).
- The profession UI AddOn (in progress: `apps/addons/ArtisanCraft`).
- Enhancement tag under item names (AddOn tooltip hook; the server does not send the step yet).
- Item display IDs: custom items reuse stock display IDs, so no `ItemDisplayInfo.dbc` rows are needed
  until custom icons are added.
