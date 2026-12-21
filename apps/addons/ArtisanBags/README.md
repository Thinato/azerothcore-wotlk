# ArtisanBags

One combined bag window for a 3.3.5a (Interface 30300) client. All slots of the backpack and bags 1-4
sit in one grid, with search, category filters and a sorter. At a banker, a second window does the same
for the bank (slot container -1 plus bank bags 5-11). The windows use the stock 3.3.5 look: the trade skill
frame art stretched to the grid (portrait ring with the backpack or the banker, title bar, grey header band,
dark inner panel, bottom bar), red panel buttons, an input box search, friends-list style filter tabs and a
real money frame.

## Use

- **Open / close**: the bag keys (B, Shift-B, F8-F12), the backpack and bag buttons, `/abags`, Escape.
  Merchants and the mailbox open it and close it again if they opened it, like the stock backpack.
- **Grid**: 12 columns by default. Item buttons are Blizzard's own (`ContainerFrameItemButtonTemplate`,
  and `BankItemButtonGenericTemplate` for bank slots), so click, drag, Shift-click split, right-click
  use or sell, socketing, linking and tooltips behave like the stock bags. Slots have the stock look: the
  empty bag slot picture, the item button frame, and a quality glow for green and better items (yellow for
  quest items).
- **Search**: dims items whose name does not contain the text (case-insensitive).
- **Filters**: tabs on the inner panel's top edge: All, Materials (Trade Goods, Reagent, Gem; this includes
  the server's custom mats), Gear (Weapon, Armor), Recipes, Consumables, Junk (grey quality; grey gear counts
  as junk). The selected tab shows its item count; hover any tab for its count. With a filter the grid
  collapses to the matching items; "All" shows the real slot order with empty slots. `/abags filter dim` keeps
  every slot and dims non-matches instead.
- **Sort**: merges partial stacks, then orders by group (materials, recipes, consumables, gear, other,
  junk last), subclass, quality, item level, name, stack size. Profession bags (herb, mining, ...) are
  filled with the items that fit them first. Items move one at a time, waiting for each move to finish;
  sorting stops if you enter combat, pick an item up, or the bank closes.
- **Bag slots** (under the grid): the backpack and bags 1-4, or bank bags 5-11, as item slot buttons with the
  bag icon (or the empty bag slot picture) and its slot count. Drop a bag on one to equip or swap it, drag one
  off to unequip it, hover one to highlight its slots. Items dropped on the backpack go into it. Unbought bank
  slots are tinted red.
- **Bottom bar**: used / total slots on the left. Your money (a stock money frame) on the bag window; on the
  bank window the next slot's price and a "Purchase" button (uses the stock confirmation).
- **Move**: drag the title bar. The position is saved per window.

## Slash commands

| Command | Effect |
|---|---|
| `/abags` | toggle the bag window |
| `/abags columns N` | grid width, 6-24 (default 12) |
| `/abags scale X` | window scale, 0.5-2 (default 1) |
| `/abags filter hide\|dim` | filters hide (default) or dim non-matching items |
| `/abags reset` | reset position, columns, scale and filter mode |

Settings live in `SavedVariables` `ArtisanBagsDB` (`columns`, `scale`, `filterMode`, `pos`).

## Files

| File | Contents |
|---|---|
| `Core.lua` | namespace (`ArtisanBags` global), settings, once-per-frame refresh queue, timers |
| `Items.lua` | item data cache, categories, bag scan, the filtered grid view (pure `BuildView`) |
| `Sort.lua` | sort order, target plan and next move (pure), and the step-by-step runner |
| `Frame.lua` | the window factory used for both the bag and the bank window (frame art, tabs, footer) |
| `Hooks.lua` | replaced bag functions, bank takeover, events, `/abags` |

## Implementation notes

- Replaced globals: `ToggleBackpack`, `ToggleBag`, `OpenBag`, `CloseBag`, `OpenBackpack` (returns
  "was open" for `MerchantFrame`), `CloseBackpack`, `OpenAllBags`, `CloseAllBags`. Keyring calls go to
  the originals. A `ContainerFrame_GenerateFrame` hook hides any stock container frame that still opens
  for bags 0-11.
- Bank: the stock `BankFrame` has its events unregistered so it never shows (its `OnHide` calls
  `CloseBankFrame`). The bank window opens on `BANKFRAME_OPENED`, closes on `BANKFRAME_CLOSED`, and
  closing it ends the bank session.
- Quality comes from `GetItemInfo` (the `GetContainerItemInfo` quality is often -1 in 3.3.5).
  Uncached items are shown by their link name and refreshed after a second (3.3.5 has no
  `GET_ITEM_INFO_RECEIVED`).
- Bag item buttons are created at login (16 + 4 x 36); bank buttons on the first bank visit. Item
  buttons are not secure, so creating more later (a bigger bag) is fine even in combat.
- Offline test: `lua5.1 apps/addons/tools/test_artisanbags.lua` loads every file against API stubs and
  checks the filters and the sorter (including 400 random bag layouts with profession bags), and the window
  wiring (filter tabs, portrait, bag slot pictures, quality glow, money frames, the templates used).
