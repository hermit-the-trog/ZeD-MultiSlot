ZeD Multi-Slot 0.1.0-beta1
An add-on for ZeD-GUI (0.3.0-beta17 or later), Project Zomboid Build 42.

WHAT IT IS
In ZeD's grid view, bigger items take more squares: a rifle lies along four, an axe stands in
two by four, small things like shells share one square.

TWO WAYS TO PLAY (sandbox settings, picked per world)
- Sizes shown (the default): items draw at their size and weight still decides what fits.
- Space counts: every bag has fixed squares; a thing goes in only if it fits the squares and
  the weight.

MOVING THINGS
- Mouse: drag to a square. Green outline = fits, red = something in the way. R or the mouse
  wheel turns the item while dragging.
- Controller: hold X to pick up, D-pad moves square by square, A turns, let go of X to put down.
- Menu: Turn and Arrange (packs a bag tight, biggest things first).

SETTINGS
Sandbox (the world's): Space rule, Bag room, Pockets, Bags in bags, When it doesn't fit,
Small things share a square.
ZeD setup, group Multi-slot inventory (yours): Item sizes in the grid, Show empty squares,
New items go, Turn items to fit, Would-not-fit mark.

FOR MOD MAKERS
Size your own items from a shared/ Lua file of your mod:
    ZMS.Sizes.set("MyMod.BigThing", 3, 2)      -- 3 across, 2 down
    ZMS.Sizes.setShare("MyMod.Pebble", 40)     -- 40 share a square
ADDON_GUIDE.md, beside this file, walks through making a ZeD-GUI add-on with this one as
the example.

Not for use with Inventory Tetris. Remove it at any time: your things stay in their bags.
Made by Hermit the Trog. ZeD-GUI's source-available license covers it (LICENSE.txt).
