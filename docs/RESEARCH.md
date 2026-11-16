# Research notes: grid inventories

*Nov 15 2026. Read-only research: how other games and mods do it. No code or art was taken from any of them.*

## Inventory Tetris (Project Zomboid mod)

- Every item has a size; every container has a grid. Items from other mods are sized automatically from their data (weight is one input), with hand-tuned fixes on top.
- Sizes and container layouts can be shared as "packs" (override tables). Players like that the defaults cover everything.
- Many containers shrink when empty. Damaged car trunks shrink.
- Rotation on R (rebindable). Stackable items stack; double-click gathers, Ctrl-drag splits.
- All equipped bags are shown at once; double-click opens a bag inside a bag in its own popup. Bags add real room.
- Worn and held items take no space. Each hand holds one item of any size (how furniture is carried).
- Adding it to an old save makes players drop what no longer fits.
- Complaints: wrong sizes with item-category mods, items too big for any bag, slowdowns (it offers off-screen drawing to help), crashes after game patches, co-op and server rough edges. No word on controller support.

## The genre

- **Resident Evil 4**: one fixed case, rotation, upgrades buy more room. The remake added one-press auto-sort; you can still arrange by hand. The packing is a small puzzle you enjoy; the tedium is reshuffling before a pickup.
- **Escape from Tarkov**: rigs and backpacks are sets of fixed sub-grids; bags go in bags; a container may hold more than its own footprint; attachments make guns bigger, some fold smaller. Real choices about gear; heavy stash management.
- **Deus Ex**: no rotation, a forced loadout choice. Human Revolution rearranges the grid by itself to fit a pickup when it can: the best convenience that keeps the stakes.
- **Diablo I and II**: 10 x 4, fixed shapes, no rotation. Awkward 2 x 3 items are the classic complaint.
- **STALKER Anomaly**: the grid is mostly for looks because weight is the real limit, and players ignore it. The warning for a "sizes shown" mode.
- **DayZ, Arma Reforger mods**: per-slot containers with sizes; R to rotate, free placement.

## Controllers

- RE4 remake: shoulder buttons rotate, a face button picks up and places, a stick press sorts.
- Diablo II Resurrected: cursor moved by stick; reviewers' biggest gripe was hunting small items.
- Pattern that works: the cursor snaps item to item; it moves square by square only while you hold something; one button picks up and places; one turns; auto-place and sort have their own buttons.

## What we take from it

1. One switch changes the rule, nothing else: same grid, same sizes, same drawing.
2. "Sizes shown" must not be decorative: a quiet would-not-fit mark.
3. Automatic sizes from kind and weight, plus an override table any mod can add to.
4. Each container's grid from its capacity, with a table for hand-made layouts.
5. Things too big for any bag are carried in the hands.
6. Rotation on one key and one pad button, with a preview; auto-place turns items too.
7. Bags in bags with a limit; a bag never goes into itself.
8. Worn and held items take no squares.
9. Never delete on overflow: hold it where it can be seen, or drop it on request.
10. Auto-place on every move plus a one-press Arrange.
11. Controller: item-to-item cursor, square-by-square only while placing.
12. Multiplayer: the server checks the rule; where things sit stays each player's own.
13. Read the game's own item data, never names, so category mods don't break sizes.
14. Work out each grid once and keep it until something changes; never per frame.

## Sources

- Inventory Tetris Workshop page, changelog and comments (Steam Workshop item 2982070344)
- Project Zomboid blog, mod spotlight: Notloc (Aug 2023)
- PC Gamer on Tarkov's gear and storage; Tarkov wiki backpack pages
- Kotaku, Game8, GameWith, Bloody Disgusting on RE4 remake auto-sort and the case
- Giant Bomb "Inventory Grid" concept page; GamesRadar greatest inventories
- Neowin and Wccftech on Diablo II Resurrected console controls
- Arma Reforger Workshop inventory mods
