# Making a ZeD-GUI add-on: the multi-slot inventory as a worked example

*Nov 15 2026. Written alongside ZeD Multi-Slot, the add-on in this folder. Every file named here is in it, commented line by line, so you can read the guide and the code side by side.*

## What an add-on is

A separate mod that requires ZeD-GUI and changes or adds to what ZeD does, without touching ZeD's own files. ZeD keeps the game's own rules on purpose; an add-on is where a new rule belongs. ZeD Multi-Slot adds one: **bigger items take more squares, and (if the world says so) a thing only goes in a bag if it fits.**

An add-on never reaches into ZeD's private code (its `local` functions, its window fields). It uses ZeD's **public hooks**, the calls ZeD keeps stable for other mods, and the **game's own hooks**. When a hook you need doesn't exist, ask for one (that's what this add-on did: `docs/HOOK_REQUEST.md`) rather than patching ZeD.

## The pieces of this add-on

| File | What it does | What it teaches |
|---|---|---|
| `42/mod.info` | Names the mod, `require=\ZeD_UI` | Depending on ZeD so it loads first |
| `42/media/sandbox-options.txt` | The world settings (the rule, bag room, pockets...) | Making sandbox options |
| `42/media/lua/shared/Translate/EN/*.json` | Every word the player sees | Translations, `getText` with `%1` |
| `shared/ZeDMultiSlot/Config.lua` | Reads the world settings | `SandboxVars`, and why to read them late |
| `shared/ZeDMultiSlot/Shapes.lua` | An item's shape (0.2): the six families and the automatic rule | Working data out from the game's item fields; a public call other mods can use |
| `shared/ZeDMultiSlot/Sizes.lua` | The blocks (by weight, clothing folded) and sharing a square | Scaling an old API so its callers keep working |
| `shared/ZeDMultiSlot/SizeTable.lua` | The hand-made shapes | Overriding by table |
| `shared/ZeDMultiSlot/Grids.lua` | A container's grid | Wrapping a function to change it |
| `shared/ZeDMultiSlot/Pack.lua` | The packing puzzle, shapes and their turns | Keeping logic apart from the game so it can be tested (`tests/pack_test.lua`, `tests/shapes_test.lua`) |
| `shared/ZeDMultiSlot/Cells.lua` | Items into pieces (sharing, worn things) | Java lists from Lua |
| `shared/ZeDMultiSlot/Rule.lua` | The new rule, enforced | **Hooking the game**: wrapping `ISInventoryTransferAction:isValid` |
| `client/ZeDMultiSlot/Options.lua` | The player's options, in ZeD setup | **New options in ZeD**: `PZAPI.ModOptions` + `ZeD.Options.addGroup` |
| `client/ZeDMultiSlot/Layout.lua` | Tells ZeD's grid where things go | **ZeD's grid hook**: `ZeD.GridLayout` |
| `client/ZeDMultiSlot/Actions.lua` | Turn, Arrange, the rule handed to ZeD | **New actions** three ways: menu, band button, while dragging |

`shared/` runs everywhere (your game and a server), `client/` only in a player's game. Put a rule and anything a server might need in `shared/`; put drawing and options in `client/`.

## 1. Depend on ZeD

`42/mod.info`:

```
id=ZeDMultiSlot
require=\ZeD_UI
```

The backslash is how Build 42 names a required mod. The game then loads ZeD's files before yours and won't start your mod without ZeD.

Still, guard every ZeD call. A player may run an older ZeD without the hook you need:

```lua
if ZeD and ZeD.GridLayout and ZeD.GridLayout.register then
    ZeD.GridLayout.register(...)
else
    print("[My add-on] this ZeD-GUI has no grid hook: staying off.")
end
```

An add-on that switches itself off quietly beats one that throws an error every frame.

## 2. Hook the game (the new rule)

Every move of an item between containers is the game's `ISInventoryTransferAction`. Before it starts (and while it runs) the game asks the action `isValid()`. `Rule.lua` wraps that question:

```lua
local original = ISInventoryTransferAction.isValid
function ISInventoryTransferAction:isValid(...)
    if not original(self, ...) then return false end     -- the game's answer first
    local ok, why = ZMS.Rule.check(self.item, self.destContainer, self.character)
    if not ok then ZMS.Rule.tell(self.character, why, self.item) end
    return ok
end
```

The pattern works for almost anything in Project Zomboid:

1. Wrap it once every file has loaded (`Events.OnGameBoot`), and guard against wrapping twice.
2. Keep the original and call it. Never copy the game's function body into yours; when the game updates, a copy goes stale.
3. Add to its answer; don't replace it.

Two things this add-on learned the hard way, both in `Rule.lua`'s comments:

- The game moves an item into your inventory on its way to your hands. Full pockets must not stop you equipping a rifle from your bag, so a move followed by an action on the same item is "passing through".
- `isValid` can be asked every tick. Keep the answer for a moment (the half-second memo) and tell the player once, not sixty times a second.

## 3. Plug into ZeD's grid (`ZeD.GridLayout`)

ZeD draws the grid; it doesn't know about sizes. It asks one **layout provider** where each thing goes. `Layout.lua` is that provider:

```lua
ZeD.GridLayout.register("ZeDMultiSlot", {
    layout    = function(ctx) ... end,                    -- where every cell goes
    decorate  = function(panel, item, x, y, w, h) end,   -- a mark on a drawn cell
    dragShape = function(items, ctx) return w, h end,    -- the size of what is dragged
    canPlace  = function(items, ctx, x, y, w, h) return ok, reason end,
    turn      = function(items, ctx) end,                -- R / wheel / pad A while X is held
    drop      = function(items, ctx, x, y, srcInv) return handled end,
})
```

`layout(ctx)` gets the container (`ctx.inv`), the player, ZeD's stable key for the container (`ctx.key`), how many squares fit across (`ctx.cols`) and every item listed. It returns a list of **cells**, each one or more items drawn as one, with its square and span:

```lua
return {
    cells = { { item = rep, items = { ... }, x = 0, y = 0, w = 2, h = 3 }, ... },
    cols = 5, rows = 5, fixed = true,                  -- a fixed grid, empty squares drawn
    flat = true,                                       -- one grid, even when sorted by category
    overflow = { ... }, overflowText = "...",          -- a strip under the grid
    aside = { ... }, asideText = "...",                -- a strip above it (worn and held)
    headLine = "15 / 25 squares",
}
```

Return `nil` and ZeD draws that column exactly as it does without you. ZeD calls `layout` when the column's list is rebuilt (about once a second, and after a drop, a resize, a text-size change) or when you call `ZeD.GridLayout.dirty(inv)`, never every frame.

Things worth knowing, from ZeD's own header (`42/media/lua/client/ZeD/GridLayout.lua` in ZeD, the reference):

- `flat = true` matters. Without it, a player who sorts by category gets a grid per category that ZeD packs itself, and the drag ghost and the controller's place mode only work in a single grid.
- A cell with no `x`/`y` goes in the first free square that fits; a listed item in no cell gets a square of its own. You can't lose an item by forgetting it.
- Check the version before you register: `(ZeD.GridLayout.VERSION or 0) >= 1`.
- Version 2 (ZeD-GUI 0.3.0-beta19) adds shaped cells: a cell's `mask` (its squares row by row, `"XXX/XXX/X../X.."`;
  the holes in its box are free for other cells), `shapes = true` (every cell drawn square by square, tinted, the
  picture in its first square), `scale` (squares smaller than ZeD's, 0.4 to 1; this add-on uses 1, ZeD's own size), `ctx.avail`,
  `ctx.cell`, `ctx.gap` and `ZeD.GridLayout.colsAt(ctx, scale)`, and a third answer from `dragShape` (the mask as it
  lies) that `canPlace` receives as its seventh argument. This add-on checks the version and sends blocks to a
  version 1 ZeD-GUI (`ZMS.Config.masks()`), so it never asks for more than ZeD has.
- Every provider call is guarded by ZeD: an error in yours is logged once and ZeD falls back to its own grid.
- R turns a dragged item, but the game also hears R (Reload, by default). The wheel and the menu's Turn don't have that problem.

Everything else (the drawing, the hover, selection, the item card, the controller moving from cell to cell, the drag ghost) is ZeD's. You answer questions; ZeD does the UI. That is why an add-on looks and works like ZeD without a line of drawing code (except one small mark in `decorate`).

## 4. New actions, three ways each

ZeD's rule: every action works by mouse and keyboard, by controller, and from the item's menu.

- **The menu.** The game's own event `OnFillInventoryObjectContextMenu`. ZeD reads that same menu into its own, and the controller's X opens it. One event, both inputs:

  ```lua
  Events.OnFillInventoryObjectContextMenu.Add(function(playerNum, context, items)
      context:addOption(getText("UI_ZMS_Turn"), item, ZMS.Actions.turn, player)
  end)
  ```

- **A band button** (the row of Take all, Transfer all under a container): `ZeD.ContainerControls.addProvider(id, fn)`. `fn(side, content, inv, other)` returns a list of `{ id, label, enabled, help, run }`. ZeD draws them and the controller reaches them with the D-pad.
- **While dragging**: the provider's `turn`. ZeD calls it on R or the mouse wheel during a mouse drag, and on A while X is held on a controller.

And tell ZeD the rule, so it can show the reason before a move is tried:

```lua
ZeD.ItemRules.register("ZeDMultiSlot", {
    canPut = function(item, dest, player, src) return ZMS.Rule.check(item, dest, player) end,
})
```

## 5. New options inside ZeD's options

Two steps (`Options.lua`):

1. Make them with the game's API, `PZAPI.ModOptions`, when the file loads. That saves them and puts them on the game's Mods page.
2. Hand them to ZeD with `ZeD.Options.addGroup`. ZeD shows them as a group on ZeD setup with its own controls, help band, Find and Reset.

```lua
local opts = PZAPI.ModOptions:create("ZeDMultiSlot", getText("UI_ZMS_Name"))
local sizes = opts:addComboBox("sizes", getText("UI_ZMS_Opt_Sizes"), getText("UI_ZMS_Opt_SizesTip"))
sizes:addItem(getText("UI_Off"), false)   -- item 1 Off
sizes:addItem(getText("UI_On"), true)     -- item 2 On (ZeD's checkbox reads them so)

if ZeD and ZeD.Options and (ZeD.Options.VERSION or 0) >= 1 then
    ZeD.Options.addGroup {
        owner = "ZeDMultiSlot",
        title = "UI_ZMS_Options_Group",
        after = "UI_ZeD_Options_ZedWindows",
        rows  = { { "sizes", "onoff", default = 2 }, { "newGo", "radio", default = 1 } },
    }
end
```

`default` is the item Reset to defaults goes back to. `needs` / `needsNot` name another of your own options (the row dims while it's off / on). The full row shape is in ZeD's `42/media/lua/shared/ZeD/AddonOptions.lua` header. The call answers `true` when ZeD took the group.

A combo box is saved as its item's position. Never insert or reorder items once you ship; only add at the end.

World settings (the rule itself) are sandbox options instead: `sandbox-options.txt`, named in `Translate/EN/Sandbox.json`, read through `SandboxVars.<YourMod>.<Name>` (`Config.lua`). ZeD's "Sandbox in game" already shows them in game.

## 6. Words

Every word the player sees comes from `Translate/EN/UI.json` (`UI_...` keys) or `Sandbox.json` (`Sandbox_...`), read with `getText(key, ...)`; `%1`, `%2` are filled from the extra arguments. A translator adds `Translate/<language>/` with the same keys. ZeD's own style: plain words, sentence case on buttons, no jargon.

## 7. Testing

- **The logic, outside the game.** Keep the hard part away from the game's objects (`Pack.lua` sees only tables) and test it with any Lua 5.1:

  ```bash
  lua tests/pack_test.lua
  ```

- **The game's Lua is Kahlua, not real Lua.** It has no `next()`, `%` goes wrong past 2^31, and a function may have at most 200 locals in `-debug`. ZeD's `ZeDUI/tools/qa/kahlua_guard.py --path <your lua folder>` catches the common traps, and `KCheck` parses every file with the game's own compiler.
- **In game**, with ZeD's test rig (it runs from its own folder and never touches your saves):

  ```powershell
  ZeDUI\tools\qa\stage_branch_run.ps1 -ExtraMod "$env:USERPROFILE\Zomboid\ZeD-MultiSlot" -ExtraId ZeDMultiSlot
  ```

## 8. Make your own

Start from this folder: copy it, rename `ZeDMultiSlot` everywhere (the mod id, the Lua folder, the `UI_ZMS_` keys), keep the parts you need. To change only the shapes, you don't need an add-on at all: a mod of yours can call `ZMS.Shapes.set("MyMod.Thing", "XX/XX/X./X.")` (see `SizeTable.lua` and the families in `Shapes.lua`). 0.1's `ZMS.Sizes.set("MyMod.Thing", 2, 3)` still makes a block.
