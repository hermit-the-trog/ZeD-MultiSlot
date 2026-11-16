# Multi-slot inventory add-on for ZeD-GUI: design

*Nov 15 2026. Mockup: `mockup_v1.html` (published as an Artifact).*

## Decided with the director (Nov 15 2026)

| Question | Decision |
|---|---|
| Name | **ZeD Multi-Slot** (folder and repo ZeD-MultiSlot) |
| A new world starts on | **Sizes shown**; Space counts is a world setting |
| Bags in bags | A bag takes as many squares as its own grid; a bigger bag doesn't go in a smaller one |
| Turning on a controller | **A** while X is held |
| How sizes are decided | **Automatic plus a hand-made table** other mods can add to |
| With Space counts, weight too? | **Both count** |
| Things that arrive with no room | **Hold in Overflow** |
| Pockets | **4 x 3** |

## What it is

A separate mod that requires ZeD-GUI. In ZeD's grid view, bigger items take more squares: a rifle lies across four, a jacket folds into a 2 x 2, a can of beans takes one. It has two ways to play:

- **Sizes shown.** Every item draws at its size, packed into the grid. Weight still decides what fits, exactly as in the game. Nothing about your stakes changes; the grid just reads like a real bag.
- **Space counts.** Every bag has a fixed grid of squares (a school bag 5 x 4, a hiking bag 6 x 6). An item goes in only if there is room for its shape, AND the weight still fits. You pack by hand, turn items to fit and arrange the bag yourself.

ZeD itself keeps vanilla's rules. A rule change like "space counts" belongs in an add-on, and this one shows modders exactly how to make one: a new rule, new actions, new options in ZeD's options screen, and hooks into the game.

## What the research says (short)

Full notes: `RESEARCH.md`.

- Grids are fun when space forces a real choice (Resident Evil 4's case, Tarkov's bags) and tedious when you shuffle to fit every pickup. Every well-liked grid has an auto-place and a one-press "Arrange" (RE4 remake, Deus Ex: Human Revolution).
- A grid that is only for looks gets ignored (STALKER Anomaly). "Sizes shown" earns its place by telling you, quietly, when something WOULD NOT fit if space counted.
- Sizes must make sense at a glance. Inventory Tetris for Zomboid sizes items automatically from their data and lets players override items by hand; players praise that it covers every mod's items without a list.
- Worn and held items take no squares (Inventory Tetris and vanilla agree).
- Nothing is ever deleted when it does not fit. Overflow is held where you can see it.
- Controller grids fail when the cursor has to hunt for tiny cells (Diablo II Resurrected reviews). The cursor jumps item to item, never square by square, except while you are placing something.

## How sizes are decided

Both: automatic for every item (the game's and every mod's), and a table that overrides single items by hand.

**Automatic**, from the item's kind and weight:

| Kind | Shape |
|---|---|
| Anything up to 0.3 | 1 x 1 |
| Long weapons (spears, rifles, shotguns, long blunt and long blades, fishing rods) | 1 wide, 3 to 5 long by length class |
| Pistols, short blades, short blunt | 1 x 2 or 2 x 2 by weight |
| Clothing (not worn) | 2 x 2, coats and heavy items 2 x 3 |
| Bags and anything that holds things (not worn) | its own grid's shape (see Bags in bags) |
| Food, drink, medical, small tools | by weight: 1 x 1 to 0.5, 1 x 2 to 1.5, 2 x 2 to 3 |
| Everything else | by weight: 1 x 1, 1 x 2, 2 x 2, 2 x 3, 3 x 3, 3 x 4 above 10 |

**Small things share a square.** Ammo, nails, screws, thread, seeds, pills and the like stack in one square up to a count (bullets 30, nails 50, pills 20). A stack past that takes the next square.

**The table.** One Lua file of overrides (`Base.Axe = "2x4"`), plus a public call any mod can use to size its own items. The table ships with the obvious fixes (axes, sledgehammer, guitars, propane tank, car battery).

**Too big for any bag** (a generator, a corpse): it can only be carried in your hands, as in the game.

## Bags and their grids (space counts)

- A bag's grid comes from its capacity: about 1 square per 0.6 of capacity, laid out as close to the bag's look as we can (wide for duffels, tall for hiking bags). The table can set any bag's grid by hand.
- Your own inventory (pockets, no bag) is a small grid: 4 x 3 by default.
- Furniture, cars and the floor: their grids come from capacity too. **The floor never refuses**: it grows, as dropping must always work.
- The Organized trait gives every bag one more column, Disorganized one fewer, like the game's capacity bonus.

## Bags in bags

**Decided (director, Nov 15):** anything that holds things (a bag, a pot, a first aid kit, a toolbox) takes as many squares as its own grid. A 4 x 3 bag takes a 4 x 3 space in a bigger bag, full or empty. A bag bigger than the space it's going into doesn't go in. That is the whole point of multi-slot: a 48-square bag will not fit in a 12-square bag, but a 12-square bag takes 12 of a 48-square bag's squares.

- A bag never goes inside itself or inside a bag it holds.
- Its contents count for weight as the game counts them.
- World option "Bags in bags": At their own size (default) / Not allowed.

## Turning items

Any item turns a quarter, so a 1 x 4 rifle fits along a column. The add-on remembers how you turned it.

- Mouse and keyboard: while dragging, press **R** or roll the mouse wheel. Or right-click, **Turn**.
- Controller: hold **X** to pick it up (ZeD's drag), the D-pad moves it square by square, tap **A** to turn it, let go of X to drop it in place. Or tap X for the menu, **Turn**.
- Auto-place turns items by itself when that is the only way they fit.

## What happens when it doesn't fit

- A move that would not fit is refused, with the reason on the help line: "No room for Hunting Rifle in School Bag (needs 1 x 4)".
- Things that arrive without a move you chose (a save made before the add-on, a crafted result, a mod's gift) land in **Overflow**, a strip under the grid with a warning mark. They still count for weight. While anything is in Overflow, nothing new goes in that bag until you sort it.
- Option: overflow drops to the floor instead (for strict servers).

## The new actions

All three ways for each: mouse, controller, menu.

| Action | Mouse and keyboard | Controller | Menu |
|---|---|---|---|
| Place where you want | drag and drop on a square | X hold, D-pad, release | Move to... |
| Turn | R / wheel while dragging | A while X held | Turn |
| Arrange this bag (pack tight, biggest first) | band button | band button (D-pad to it, A) | Arrange |
| Fill the first gap (auto-place) | Ctrl-drag or the game's own moves | the game's moves (X grab) | |
| See how big | the size shows on the card and the help line | same | |

## Options inside ZeD's options

A group **Multi-slot inventory** on ZeD setup, drawn with ZeD's own controls (the add-on registers it through the hook below). The rule itself is a world setting so a server decides it for everyone; the rest belong to the player.

**For this world** (sandbox settings, shown read-only in game unless you are the host):

| Option | Choices | Default |
|---|---|---|
| Space rule | Sizes shown / Space counts | Sizes shown |
| Bag room | Tight / Standard / Roomy | Standard |
| Pockets | 3 x 2 / 4 x 3 / 5 x 4 | 4 x 3 |
| Bags in bags | At their own size / Not allowed | At their own size |
| When it doesn't fit | Hold in Overflow / Drop on the floor | Hold in Overflow |
| Small things share a square | On / Off | On |

**For you** (ZeD options):

| Option | Choices | Default |
|---|---|---|
| Item sizes in the grid | On / Off | On |
| Show empty squares | On / Off | On with Space counts, Off with Sizes shown |
| New items go | First gap / End of the grid | First gap |
| Turn items to fit | On / Off | On |
| Would-not-fit mark (Sizes shown) | On / Off | On |

## The ZeD hook (what Build adds to ZeD)

The add-on never reaches into ZeD's own code. ZeD gets a small public surface, in the style of the hooks it already has (`ZeD.ContainerGates`, `ContainerControls.addProvider`, `addContainerProvider`). Full request: `HOOK_REQUEST.md`.

1. **`ZeD.GridLayout`**: one layout provider for the grid view. ZeD asks it, per column, where each item goes and how many squares it spans; ZeD draws, hit-tests, focuses and scrolls by that answer.
2. **`ZeD.ItemRules`**: register a rule (`canPut(item, dest, player)` returning ok and a reason). ZeD asks it before its own drops and moves and shows the reason; the add-on also enforces it in the game's own transfer action, so every path is covered.
3. **`ZeD.Options.addGroup`**: an add-on's own PZAPI.ModOptions shown as a group on ZeD setup, with ZeD's controls (radio, on/off, slider).

New actions ride on hooks that already exist: the band buttons (`ContainerControls.addProvider`) and the game's own context menu event (`OnFillInventoryObjectContextMenu`), which ZeD already reads.

## Multiplayer

- The rule runs in each player's own game: in 42.22 the game's move action (`ISInventoryTransferAction`) is client code, so that is where it can be checked. The rule itself sits in `shared/` code, so if a later game version runs moves on the server, the same hook checks them there with no change. (Found while building, Nov 15: the server cannot check it in 42.22.)
- The rule asks "is there room anywhere for this shape?", not "is this exact square free?". Where things sit is each player's own arrangement, saved with the character. Two players looking into the same crate never fight over squares, and nothing extra goes over the network.
- The space rule is a sandbox setting: the server's choice holds for everyone.

## Not in this add-on

- Item weight changes, new bags, new items.
- Changes to ZeD's list view beyond the optional size column.
- Inventory Tetris compatibility: the two are a pick-one, like the full overhauls. The add-on says so in its description.
