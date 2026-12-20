# ArtisanCraft

A unified profession window for the 3.3.5a client (Interface 30300). It replaces the Blizzard trade skill
window and adds a gear planner that lists what every profession can make for each item slot. The design
follows the Claude Design sketch (`Main.dc.html`, `GearPlanner.dc.html`): dark panel, thin gold border, the
sketch's palette and the default WoW fonts.

## Install

Copy the `ArtisanCraft` folder to `Interface/AddOns/` of the client (or use `apps/addons/install_addons.py`).
`Data/RecipeDB.lua` is generated and committed, so there is nothing to build.

## Use

- Open any profession: the ArtisanCraft window shows instead of the Blizzard one.
- `/acraft` toggles the window, `/acraft planner` opens the "By item slot" view.
- `/acraft blizzard` toggles the fallback to the Blizzard window.
- `/acraft scale 0.9` sets the scale (0.5 to 1.5), and `/acraft reset` resets the position and scale.
- Drag the title bar to move the window. Escape closes it. Position and scale are saved.

### By profession

- **Rail.** Your learned professions, primary and secondary, with their skill. Clicking one casts the
  profession spell, so it opens that window. Only one trade skill can be open at a time, so the window
  switches. Mining opens Smelting. Gathering professions (Herbalism, Skinning, Fishing, Woodcutting) have no
  window, so they show an info panel. "+N not learned" lists the rest.
- **Header.** Rank, a skill bar, the next milestone gate (every 100, with the 350/700 expansion clamp), the
  profession's Salvage spell if you know it (105000 to 105003), and an Upgrade kits filter.
- **Toolbar.** Search by recipe or reagent name. Group by Source (Boss recipes, World drops, Trainer, Other),
  Category (the trade skill headers) or Item slot. "Have materials first" and "Gives skill only" toggles.
- **List.** Rows are colored by difficulty and show `[N]` craftable or "missing". Shift-click links the recipe.
- **Detail.** The item tooltip lines, the source badge (hover it for the bosses and the recipe item), the
  difficulty, reagents with have/need and a where-to-get hint, the required tools, a quantity stepper
  (Shift for 10), Create all and Create. Hover a reagent for its tooltip. Shift-click links it.

### By item slot (gear planner)

For each slot, everything any profession can craft that your class can wear, by required level within ±5 of
your level. The "Levels" button cycles ±3/5/10/20/80. Status:

| Status | Meaning |
|---|---|
| Known · can craft | You know the recipe (remembered from the last time you opened that profession) |
| Skill too low (X) | You have the profession at skill X, below the recipe's required skill |
| Recipe needed | You have the skill but not the recipe |
| Profession not learned | |

"Only upgrades" compares the item level with what you wear in that slot. "Only my professions" hides
professions you do not have. The bottom cards show the best piece you can craft now, and a BoE piece from a
profession you lack ("ask a crafter").

Known recipes are captured per character every time a profession window is scanned, because the client can
only query the open one. Open each profession once after installing to sync the planner.

## Files

| File | Purpose |
|---|---|
| `Core.lua` | Namespace, palette, constants (slot schedule, salvage spells), helpers |
| `Data/RecipeDB.lua` | Generated recipe database (do not edit) |
| `Data.lua` | Lazy parser and lookups for RecipeDB: recipes, items, source text, reagent hints |
| `Logic.lua` | Frame-free logic: trade skill scan, grouping, search, gates, class gear rules, planner rows |
| `Widgets.lua` | Flat widgets in the sketch style |
| `Window.lua` | Main window: title bar, rail, header, toolbar, recipe list, detail, info panel |
| `Planner.lua` | "By item slot" view |
| `Events.lua` | Events, Blizzard window replacement, recipe capture, slash commands |

## RecipeDB

`apps/addons/tools/gen_recipe_db.py` reads `acore_world` and the client DBCs in `~/acore-extract/dbc` and
writes `Data/RecipeDB.lua`. The output is deterministic. Re-run it after any change to recipes, loot or the
craft conversion:

```
python3 apps/addons/tools/gen_recipe_db.py
```

For every craft spell of every profession, stock and custom, it stores the created item, the required skill,
the yellow and grey thresholds (green is the midpoint, as in the client), the reagents, tools and spell focus,
the source (trainer, auto-learned, boss and instance, world drop, vendor, quest or named drop) and the recipe
item. Crafted items carry their name, quality, equip slot, class and subclass, item level, required level and
binding. Custom reagents carry a name because the client cannot resolve uncached custom items. Instance tokens,
Relic Shards, raid essences and vendor-sold reagents carry a where-to-get hint. Lines are parsed lazily on the
first window open.

## Tests

```
lua5.1 apps/addons/tools/harness.lua
```

The harness stubs the WoW API and loads the AddOn in TOC order. It fakes an open Blacksmithing window, then
checks the RecipeDB samples, recipe capture, grouping, search, the toggles, the status computation and the
planner filters (level window, class, slot, only mine, only upgrades), the Blizzard fallback and the slash
commands.

## Known 3.3.5 limitations

- Profession tabs and the Salvage button are secure action buttons (`CastSpellByName` is protected). Their
  spells cannot change in combat, and the window cannot open or close in combat. A close request in combat
  runs when combat ends.
- Only the open trade skill can be queried. The planner's "Known" status comes from the last scan of each
  profession.
- Item names come from `GetItemInfo` when the item is cached and from RecipeDB otherwise. Hovering a
  planner row asks the server for the item.
- Crafted TBC and WotLK gear often has no required level. The planner estimates one from the item level.
- Weapon and armor proficiency follows the class defaults. Trained weapon skills are not read.
