# Client AddOns

UI AddOns for this server's 3.3.5a client (Interface 30300, Lua 5.1). Each folder with a matching
`<Folder>.toc` is one AddOn.

- **[ArtisanBags](ArtisanBags/README.md)** (`/abags`): one combined bag window and bank window. Every
  slot in one grid, search, category filters (materials, gear, recipes, consumables, junk) and a sorter
  that respects profession bags.
- **[ArtisanCraft](ArtisanCraft/README.md)** (`/acraft`): one window for every profession plus a gear
  planner. See the ArtisanCraft section below.

## Install

```sh
python3 apps/addons/install_addons.py               # install every AddOn
python3 apps/addons/install_addons.py ArtisanBags   # only the named ones
python3 apps/addons/install_addons.py --dry-run     # show what would be copied
```

The installer copies each AddOn folder to `<client>/Interface/AddOns/<Folder>`, deleting the old copy
first so removed files do not linger. `tools/`, `tests/`, dotfiles and `__pycache__` are not copied.
`--client` defaults to `~/Games/ebonhold/drive_c/WoW/ChromieCraft_3.3.5a`, the same default as
`apps/client-patch/build_client_patch.py`. Python 3 stdlib only.

After installing, `/reload` in game (or restart the client for a new AddOn or a changed `.toc`), and
make sure the AddOn is enabled in the character-select AddOns list.

## Tests

`tools/` holds offline harnesses that stub the WoW API (not loaded by the game):

```sh
lua5.1 apps/addons/tools/test_artisanbags.lua
```

Syntax check: `luac5.1 -p apps/addons/*/*.lua`.

## ArtisanCraft

Replaces the trade skill window with one profession window (rail of learned professions, grouping by source,
category or item slot, reagent hints) and adds a gear planner by item slot across every profession. `/acraft`.
Details: [ArtisanCraft/README.md](ArtisanCraft/README.md).

- `ArtisanCraft/Data/RecipeDB.lua` is generated: `python3 apps/addons/tools/gen_recipe_db.py` (needs the
  world DB and `~/acore-extract/dbc`). Re-run it after recipe, loot or craft-conversion changes.
- Tests: `lua5.1 apps/addons/tools/harness.lua`. Syntax check including the data file:
  `luac5.1 -p apps/addons/ArtisanCraft/*.lua apps/addons/ArtisanCraft/Data/*.lua`.
