# ZeD Multi-Slot 0.2: shaped items. The build brief (Nov 16 2026)

The director, Nov 16 evening: "Can you build the new inventory, the one that we just decided on? Send that to build,
and get that all set up and QA'd overnight so it's ready for me to approve and upload in the morning as an update.
Please also take new screenshots, including one that is a full screenshot."

The design is settled and approved. Build should not take design questions to the director tonight. Where this brief
leaves something open, make the call, write it down in the "Calls made" section at the end, and keep going. The
director reviews everything in the morning.

## 1. What the player sees (approved)

Read `docs/ideas/shaped_items/README.md` and look at its two pictures first. In short:

- **Items take simple shapes:** straight runs of squares, upright or lying flat, never diagonal and never traced from
  the picture. The six families are in `docs/ideas/shaped_items/shape_families.png`, approved as drawn, with the
  square count of each variant.
  - Straight: knife 2, crowbar or pipe 4, bat 5, spear 7 (one column).
  - Head on one side: hatchet 6 (`XX/XX/X./X.`), axe 10 (`XXX/XXX/X../X../X../X..`).
  - T: hammer 6 (`XXX/.X./.X./.X.`), sledgehammer 11 (`XXX/XXX/.X./.X./.X./.X./.X.`), pickaxe 10
    (`XXXXX/..X../..X../..X../..X../..X..`).
  - Long gun: short shotgun 8 (`XXXXX/XXX..`), rifle 9 (`XXXXXX/XXX...`), long rifle 10 (`XXXXXXX/XXX....`).
  - Pistol: pistol 3 (`XX/X.`), revolver 4 (`XXX/X..`).
  - Block: a rectangle sized by weight, as today, for everything else.
- **The squares are smaller than 0.1's.** Target about two thirds of today's square on each side, so the picture in
  a square stays near today's picture size. A bag should hold about what it holds in 0.1: scale the squares per
  capacity to match (Bag room Tight / Standard / Roomy keep their meaning).
- **The picture** is the game's own, untouched (still on its slant) and the same size for every item. It always
  sits in the item's first square: the top row, leftmost. When an item is turned, the picture moves to whatever
  square is then top left.
- **Colors:** the whole shape takes the item's light tint, the picture square included. Use the tint ZeD-GUI
  already bakes for item-colored tiles (commits 74e61b03e and 96945fba9: Light, Dark and High contrast versions,
  with the plain tile for gray items and other mods' items). Inside the shape, light grid lines one shade darker
  than the tint. The shape's outer outline stays dark (the director's pick).
  - Open: whether the shape tint follows the item-colored tiles setting (off by default) or is always on in
    Multi-Slot. The approved mockups were all tinted. Recommended call: on in the shaped grid, with the existing
    setting governing plain tiles only. Note the call.

## 2. How items get their shapes (approved plan)

Same layers as today's `Sizes.lua`:

1. **Bags** stay rectangles: their own grid's shape.
2. **The hand-made list** wins next, written row by row: `ZMS.Shapes.set("Base.Axe", "XXX/XXX/X../X../X../X..")`.
   Keep `ZMS.Sizes.set(ft, w, h)` working for 0.1 callers: it makes a block.
3. **Automatic:**
   - Melee weapons by the game's weapon type: Axe goes to head on one side. Blunt and Small Blunt go to T if
     the item is a hammer, mallet or sledge (name or tags), else straight. Long Blade, Small Blade and Spear go to
     straight.
   - Reach and weight set the length.
   - Ranged: two-handed goes to long gun, one-handed to pistol.
   - Everything else is a block by weight, with today's rules, clothing folded.
4. **Mods' items** fall into the same families on their own. Mod makers can set a shape with one line (document
   it in ADDON_GUIDE.md and in the Workshop text's "For mod makers" section).

Seed the hand-made list with the approved examples and the obvious misses: shovels, rakes, guitars, fishing rods,
brooms, umbrellas, and the current SizeTable entries converted.

## 3. Where the work splits

**ZeD-GUI (Build owns mods\ZeD-UI):** the grid hook only knows rectangles today (`GridLayout.lua`, provider w, h
spans, `GL.VERSION = 1`). Shapes need a hook version 2:

- A cell can be a mask of squares, not just w x h: drawing (tint per square, inner lines, dark outline, picture in
  the first square), hit-testing (a click or hover on any square of the shape is that item; the empty squares
  inside its bounding box are not), selection and hover washes over the shape's squares only, the focus mark, and
  the condition bar and weight label (put them where they read well; note the call).
- Drag ghost and the controller's place mode drawing a shape, with `canPlace` and `turn` answering for masks.
- Keep version 1 providers working unchanged.

**The add-on (repo `ZeD-MultiSlot`, this folder):** Shapes (families, list, automatic rule), packing with masks
(`Cells.lua`, Arrange biggest-first still), the space rule with masks (`Rule.lua`), turning masks, the finer grid
scale, saved spots. Old 0.1 spots are in old squares. Recommended call: convert them, or drop them and let the
next layout place things fresh. Either way, nothing is ever lost from a bag; only grid spots can be forgotten.
With an older ZeD-GUI (hook version 1), 0.2 falls back to each shape's bounding block, so it never breaks.

Version: `0.2.0-beta1` in `42/mod.info`. The Workshop title stays "ZeD Multi-Slot [BETA]". Update
`workshop/description.bbcode` (Sizes and For mod makers sections) and `ADDON_GUIDE.md`. Raise the needed ZeD-GUI
version in mod.info and the description to whichever beta carries hook version 2.

## 4. Tests

- `tests/pack_test.lua` and `narrow_test.lua` grow mask cases: an axe's open squares beside its handle take a
  small item; a turned rifle; Arrange packs a mixed bag with no overlap; Space counts refuses a spear in a bag too
  short for it.
- A test that every approved family shape in section 1 comes out exactly as written (the director's shapes are
  locked; a test must fail if one changes).
- Kahlua parse of every file (`kahlua` check per memory: no next(), local limit, no non-ASCII literals).

## 5. Overnight QA (QA ZeD-GUI runs it once Build's whole queue is in)

The usual two passes: what changed, plus the 5-minute release check. QA reports to `ZeDUI/PUNCH_LIST.md`.

- Mouse: drag each family in and out of a bag; turn with R and the wheel; the green and red outline.
- Controller: hold X, move, tap A to turn, let go to place.
- Arrange, the Overflow strip, a bag in a bag, narrowing the window, Space counts and Sizes shown.
- 4K at 1.75x and the Deck size. Dark, Light and High contrast.
- Hook version 1 fallback: the add-on with the current Workshop ZeD-GUI shows blocks and nothing breaks.

## 6. Screenshots (QA, at the end of the run)

Into `docs/shots/` with `zms2_` names, then `tools/make_gallery.py` updated to pick them:

1. **A full-screen capture, the whole game screen at 4K** (the director: "people like to see the whole screen as
   it looks in-game, me included"). A stocked bag with an axe, a rifle, bats, a hammer and small things packed
   around them, the character and world visible behind the windows.
2. Close-ups: a packed backpack beside the inventory; a drag with the green outline; the controller's place mode;
   ZeD setup's Multi-slot group.

New cover: `tools/make_cover.py` crops the real grid. Point it at the new close-up so the cover shows shapes.

## 7. Morning hand-off (nothing goes to Steam without the director)

Stage only: run `tools/stage_workshop.py`. **No upload.** Leave a short note for the director: what changed,
the QA result, the screenshots, the "Calls made" list, and which ZeD-GUI beta must go up first (Multi-Slot 0.2
needs hook version 2 live on the Workshop, or it shows blocks). The director approves and uploads in the morning.

## Calls made (Build fills this in)

Build, Nov 16 2026 night. Everything below is reversible; none of it changes an approved shape.

- **ZeD-GUI release:** hook version 2 is in ZeD-GUI 0.3.0-beta19 (not yet live). Multi-Slot 0.2 needs beta 19 up
  on the Workshop first; with beta 17 or 18 it runs on blocks (each shape's box), never breaks.
- **Tint:** always on in the shaped grid, as recommended. The Item-colored tiles setting still governs ZeD's own plain
  tiles. Gray items take the soft neutral gray tint (the director's tile pick of Nov 16); an item with no baked color
  (most other mods' items) keeps the plain tile.
- **Square size:** two thirds of ZeD's square on each side. The picture is ZeD's own picture size, held to at most
  80 percent of the square so it keeps a margin.
- **Lines:** the gaps between a shape's squares are its tint one shade darker (80 percent); the outer outline is the
  tint at 45 percent, dark on every theme.
- **Labels:** the weight sits top right of the top row's run of squares (a one-wide shape: on its last square). The
  condition strip, the stack count and the read mark sit on the last square (bottom row, rightmost), so the picture
  stays clear. The controller's focus mark and the waiting-to-move bar sit on the first square.
- **Turning:** a quarter turn clockwise each press (R, the wheel, pad A, the menu's Turn); an axe has four
  positions, a block or a straight run two, a 1 x 1 or a square none (the menu hides Turn for those).
- **Old spots:** 0.1 spots are forgotten once (a version stamp in the character's mod data); the first layout
  places things fresh. Nothing leaves a bag.
- **Finer grid numbers:** Bag room 4.5 / 5.6 / 6.75 squares per unit (2.25 times 0.1's), Pockets 5 x 3, 6 x 5,
  8 x 6, the widest grid 15. 0.1 block sizes times 1.5 (1 stays 1, halves round down); ZMS.Sizes.set callers are
  scaled the same, so a 0.1 mod's sizes keep their meaning.
- **Automatic rule details:** guns held in two hands: sawed-off to the short shotgun, range 25 or more (or over
  4.5 kg) to the long rifle, the rest the rifle; one hand: revolver, magnum or over 1.2 kg to the revolver, the
  rest the pistol. Axe type: a pick to the pickaxe, two-handed to the axe, else the hatchet. Blunt: sledge to the
  sledgehammer, hammer or mallet to the hammer (two-handed and 4 kg or more: the sledgehammer). Straight lengths:
  spear type or a two-hander reaching 1.6 is 7, other two-handers 5, light short small blades 2, reach 1.2 or over
  1.5 kg is 4, over 0.6 kg is 3, else 2. (A straight 3 sits between the approved 2 and 4 for screwdriver-sized
  things.)
- **Hand-made list:** the full shotgun takes the rifle shape, the hunting rifle the long rifle, sawn-offs the short
  shotgun. Shovels, the hoe, brooms, mops and fishing rods straight 7; umbrellas straight 5; rakes a long T; guitars
  an upside-down T (the body at the foot); the saucepan and pans the hatchet shape (pan and handle). The rest of
  0.1's table became blocks in the finer squares.
- **Controller moves:** the D-pad still moves between items by each shape's box (the focus mark is on its first
  square). QA to watch whether a small thing in an axe's hole is easy to reach.
- **Safety:** a shape wider than its grid draws as a block cut to the grid, so a very narrow column never breaks.
- **Tests:** tests/shapes_test.lua (82 checks: every approved pattern letter for letter, turning, the automatic rule,
  the hand list, 0.1's sizes, the version 1 fallback), pack_test.lua grows the mask cases, narrow_test.lua passes;
  ZeD-GUI's grid_layout_sim.lua grows a version 2 section (the outline closes all round, the holes take no click).
  Every file parses with the game's own Kahlua compiler.
