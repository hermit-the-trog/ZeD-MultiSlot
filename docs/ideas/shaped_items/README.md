# Shaped items (idea, parked Nov 16 2026)

The director's idea for a later version: items take simple shapes on a finer grid instead of rectangles.
Approved on Nov 16, then set aside on purpose ("this is as far as I want to push this idea" for now).

## What was approved

- **Shapes are simple runs of squares**, never traced outlines or diagonals. Items stand upright or lie flat.
  The director's own examples, column letter + row number:
  - Axe: A1-A6, B1-B2, C1-C2 (a handle six tall, a 2 x 2 head at the top right).
  - Rifle: A1-A2, B1-B2, C1-C2, D1, E1, F1 (a 3 x 2 stock, the barrel along the top row).
- **Squares are smaller** than today's.
- **The picture** is the game's own, untouched and the same size for every item. It always sits in the item's
  first square (top row, leftmost).
- **Colors:** the whole shape takes a light tint of the item's main color, the picture square included.
  Light grid lines inside the shape are one shade darker than the tint. The outer outline stays dark.
- **The families** are in `shape_families.png`, approved as drawn: straight, head on one side, T, long gun,
  pistol and block.

## How items would get their shapes (proposed, not built)

1. The game picks the family: the melee weapon type (Axe, Blunt, Small Blunt, Long Blade, Small Blade, Spear),
   one or two hands, and ranged or not. Everything else is a block.
2. Reach and weight set the length. Weight sets a block's size, as today.
3. A short hand-made list fixes the misses, written row by row: `Base.Axe "XXX/XXX/X../X../X../X.."`.
4. Other mods' items fall into the same families on their own. Mod makers can set a shape with one line.

## Open when it comes back

- What a turned item looks like (the picture moves to whatever square is then top left).
- The Dark and High Contrast tints.
- A controller on finer squares: step a whole square at a time, with a fine adjust.

## Files

- `shape_families.png`: every family, short to long, with its square count.
- `shapes_a1_tinted.png`: a packed bag with the approved look.
- `tile_tint_soft.png`: the item-colored tile tint the director picked for plain tiles (handed to Build ZeD-GUI Nov 16).
