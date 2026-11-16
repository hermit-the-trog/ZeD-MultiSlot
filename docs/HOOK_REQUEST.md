# Request to Build ZeD-GUI: a public grid hook for add-ons

*From the ZeD Multi-Slot add-on session, Nov 15 2026. Design: `DESIGN.md` beside this file (director-approved Nov 15). Mockup: https://claude.ai/artifact/Fa3mB2v6bCMV22YQ21FVjh*

The add-on never touches ZeD's private code. It needs three small public surfaces in ZeD, in the style of the hooks ZeD already has (`ZeD.ContainerGates`, `ContainerControls.addProvider`, `addContainerProvider`). Every call below is a proposal; rename or reshape anything that fits ZeD better, and tell me what you landed so the add-on and its guide follow it. With no provider registered, ZeD draws and behaves exactly as today.

Please put a version number on it, so an add-on can check it is talking to a ZeD that has the hook:

```lua
ZeD.GridLayout.VERSION = 1
```

---

## 1. `ZeD.GridLayout`: where each item sits and how many squares it spans

```lua
ZeD.GridLayout.register(id, provider)   -- id: the add-on's mod id. One provider is active; a second logs a warning and wins.
ZeD.GridLayout.unregister(id)
ZeD.GridLayout.active()                 -- the provider or nil
ZeD.GridLayout.dirty(inv)               -- ask for a new layout of this container (nil: every container) next frame
```

### `provider.layout(ctx)` (required)

ZeD calls it for a grid column when that column's list model is rebuilt (its own dirty path, `dirtyModels`) or after `dirty(inv)`. Never every frame: ZeD keeps the answer until then.

`ctx` (read only):

| Field | What |
|---|---|
| `inv` | the ItemContainer |
| `player` | the IsoPlayer whose window it is |
| `key` | ZeD's container key (`containerKey`) |
| `cols` | how many squares fit across the column at ZeD's cell size (what `gridState` works out today) |
| `items` | EVERY item the column lists, one entry per item (stacks not merged), in ZeD's order, filter and sort applied, category folding ignored |
| `stacks` | ZeD's stack table for reference: `stacks[rep] = { count, items }` |

Returns. **The provider decides the cells** (rev 2, see below why):

| Field | What |
|---|---|
| `cells` | a list of cells: `{ item = rep, items = { ... }, x =, y =, w =, h = }`, 0-based squares. A cell is one or more items drawn as one (its count `#items`, its weight their sum, its condition strip as a stack's today, its drag carrying all of `items` as a stack's drag does). Selection, hover, hit zone and focus key on `item`. An item ZeD lists that is in no cell, no `overflow` and no `aside` draws in the first free square after the others (safety net). |
| `aside` | optional cells drawn in a strip above the grid with `asideText` as its heading, one square each, not part of the grid: the add-on's "Worn and held" (they take no squares) |
| `asideText` | that strip's heading |
| `cols` | squares across. If larger than `ctx.cols`, ZeD shrinks the cell to fit the column (never a sideways scroll). nil: `ctx.cols`. |
| `rows` | the grid's fixed height in squares, or nil (as tall as the items need) |
| `fixed` | true: draw every square of `cols x rows` as an empty slot where no item is (ZeD's own token, a faint outline) |
| `flat` | true: no category headings in this column, one grid (a bag is one space) |
| `overflow` | cells (same shape, x/y ignored) drawn in a strip under the grid, one square each, with `overflowText` as its heading in `T.warning` and the warning mark |
| `overflowText` | the strip's heading ("No room: move these out first") |
| `headLine` | optional words for the column heading's second line in place of the item count ("15 / 30 squares") |

**Why the provider makes the cells (rev 2).** With space counting, five cans are five squares, not one stack cell; but 30 bullets share one square. And a worn jacket listed in the inventory takes no squares at all. So ZeD hands over every item and the provider groups them: identical small things into one cell up to a count, everything else one cell per item, worn and held things into `aside`.

A cell spanning w x h squares draws as one cell of `w*cell + (w-1)*gap` by `h*cell + (h-1)*gap`: the same stripe, border, hover, selection wash, controller mark, weight chip, count, condition strip, belt key, read mark and Filter dim as `drawGridCell` today, with the icon scaled to fit the span (aspect kept, at most 2x the 1 x 1 size). The hit zone is the whole span. `GV.xmap / ymap` plus new `wmap / hmap` carry the span, so the controller's focus rects (`ZeD_CharacterWindow` / `ZeD_WorldWindow` grid elements, the `w = gcell, h = gcell` lines) use the real size and the cone pick moves item to item.

### `provider.decorate(panel, item, x, y, w, h)` (optional)

Called after ZeD draws a cell, in panel coords, to add a small mark (the add-on's "would not fit" square). Called every frame for visible cells only: must not allocate.

### Dragging onto a grid (mouse and controller)

While a drag from any ZeD list is over a grid column with a provider, ZeD asks:

```lua
provider.dragShape(items, ctx)                -> w, h          -- the footprint of what is dragged (first item)
provider.canPlace(items, ctx, x, y, w, h)     -> ok, reason    -- may it land with its top-left on square x, y?
provider.turn(items, ctx)                     -> nothing       -- turn the dragged thing a quarter (dragShape answers the new shape)
provider.drop(items, ctx, x, y, srcInv)       -> handled       -- the drop
```

- ZeD draws the ghost: the footprint at the square under the pointer (centered on it), `T.positive` edge when `ok`, `T.danger` when not, and `reason` on the help line (`ZeD.Help.set`).
- **Turn:** R pressed, or the mouse wheel rolled, during a mouse drag over a grid; **A** pressed while X is held in the controller's drag (director's pick, Nov 15). ZeD calls `turn`, then redraws the ghost.
- **Drop on the same container:** ZeD calls `drop` and does nothing else when it returns true (the add-on re-places the item).
- **Drop on another container:** ZeD calls `drop` first (the add-on records the square it should land on), then makes its usual move. If `canPlace` said no, ZeD makes no move and the help line keeps the reason.

### The controller's place mode

On a grid cell, the X hold that starts ZeD's drag (`onHoldContextDrag`) enters place mode when a provider is active:

- the D-pad moves the ghost one square (off the column's edge: on to the neighboring column's grid, top row kept)
- **A** turns (above)
- releasing X calls `drop` at the ghost's square
- **B** cancels (nothing moves)
- the prompt strip reads: D-pad Move, A Turn, release X Place, B Cancel

Without a provider, X hold on a cell stays as it is today.

---

## 2. `ZeD.ItemRules`: a rule about what may go where

```lua
ZeD.ItemRules.register(id, rule)
ZeD.ItemRules.unregister(id)
ZeD.ItemRules.check(item, dest, player, src) -> ok, reason    -- every registered rule; first refusal wins
```

`rule.canPut(item, dest, player, src) -> ok, reason`. Called by ZeD:

- while dragging over a column (with a grid provider, `canPlace` is asked as well): a refusal shows the reason and makes no move on drop;
- in its own moves (`ContainerControls`' Take all, Transfer all, Same type, To floor, the pad's X grab, the strip drops): refused items are left where they are, and the first reason shows once the way ZeD tells the player a move did not happen (its notice bubble).

The add-on also enforces the rule in the game's own `ISInventoryTransferAction.isValid`, so a path ZeD does not know about is covered. `ZeD.ItemRules` is for ZeD to show the reason before a move is tried, not the enforcement itself.

---

## 3. `ZeD.Options.addGroup`: an add-on's options on ZeD setup

```lua
ZeD.Options.addGroup {
    owner = "ZeDMultiSlot",                 -- the add-on's PZAPI.ModOptions id
    title = "UI_ZMS_Options_Group",         -- a translation key (ZeD.tr / getText) or plain words
    after = "UI_ZeD_Options_ZedWindows",    -- optional: the ZeD group it follows (default: before Trouble)
    rows  = {                               -- the same row shape as G.ZED_GROUPS
        { "sizes", "onoff" },
        { "showEmpty", "onoff" },
        { "newItems", "radio" },
        { "turnToFit", "onoff" },
        { "noFitMark", "onoff", needs = "sizes", needsWhy = "UI_ZMS_Options_NeedsSizes" },
    },
}
```

- `ZeD_MainMenuOptionGroups` builds the group from that mod's ModOptions exactly as it builds ZeD's own (`zrow`, `copyRow`, `zedStyle`, `under`, `short`, `needs`, `needsWhy`), placed after `after`.
- The name and help: the option's own name and tooltip as the add-on passed them to `addComboBox` (already in the player's language), or a `nameKey` / `tipKey` on the row read through `ZeD.tr` (so the test language reaches it). Help band, Find, Reset to defaults and the changed dot treat them as ZeD's own.
- The add-on's options stay on the Mods page too (as every mod's do today).
- The add-on's sandbox settings need nothing new: ZeD's "Sandbox in game" already shows them.

---

## 4. Things the add-on uses that already exist (please keep them public)

- `ZeD.InventoryRenderer.containerKey`, `isGridKey`, `capacityOf`
- `ContainerControls.addProvider` (the add-on's **Arrange** band button)
- the game's `OnFillInventoryObjectContextMenu` reaching ZeD's menus (the add-on's **Turn** and **Arrange** menu entries)
- `ZeD.Help.set`, `ZeD.tr`, `ZeD.trDefaults`, `ZeD.T` tokens, `ZeD.Atoms.frame`

## 5. How I'll check it

The add-on lives at `%USERPROFILE%\Zomboid\ZeD-MultiSlot` (its own repo). I'll test it in game with `stage_branch_run.ps1 -ExtraMod ... -ExtraId ZeDMultiSlot` once the hook lands on a branch: mouse drag and turn, the pad's place mode, the options group, a refused move's reason. I'll report anything I find back to you rather than edit ZeD.
