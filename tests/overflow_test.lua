-- ZeD-MultiSlot/tests/overflow_test.lua (Dec 8 2026): a thing wider than the grid shows red when ZeD asks with its
-- width cut to the grid's (a school bag 8 wide in a pack wrapped to 7 showed green, then went back to Overflow).
-- Run from the add-on folder with any Lua 5.1:  lua tests/overflow_test.lua
-- Layout.lua runs with the game parts stubbed out: only the packer (Pack.lua) is real.
package.path = "42/media/lua/shared/?.lua;" .. package.path
local realRequire = require
function require(n) if n == "ZeDMultiSlot/Pack" then return realRequire(n) end end
ZMS = { Config = { spaceCounts = function() return true end, masks = function() return true end, SCALE = 0.8 },
        Grids = { UNLIMITED = 1000, forContainer = function() return 4, 7, true end },
        Options = { sizesOn = function() return true end, turnToFit = function() return false end, newToEnd = function() return false end,
                    showEmpty = function() return true end, noFitMark = function() return false end },
        Rule = {}, Cells = {}, Shapes = {} }
require "ZeDMultiSlot/Pack"
local P = ZMS.Pack
Events = { OnGameBoot = { Add = function() end } }
getText = function(k, ...) return table.concat({ k, ... }, " ") end
getTimestampMs = function() return 0 end
ZeD = { GridLayout = { dirty = function() end } }
dofile("42/media/lua/client/ZeDMultiSlot/Layout.lua")
local L = ZMS.Layout
local shapes = { box = P.block(2, 2), wide = P.block(5, 1), crate = P.block(4, 4) }
ZMS.Shapes.pieceShape = function(it) return shapes[it] end
local function pc(k) local m = shapes[k]; return { key = k, rep = k, items = { k }, w = m.w, h = m.h } end
local pieces = { pc("crate"), pc("box") }
ZMS.Cells.build = function() return pieces, {} end
local md = {}
local inv = { getContainingItem = function() return { getName = function() return "Bag" end } end,
              getContainer = function() return nil end }
local player = { getModData = function() return md end, getInventory = function() return "pockets" end }
local ctx = { inv = inv, player = player, key = "bag", cols = 4, items = {} }
local function lay() return L.layout(ctx) end
local function spot(r, k) for _, c in ipairs(r.cells) do if c.item == k then return c.x .. "," .. c.y end end; return nil end
for _, k in ipairs({ "crate", "box", "wide" }) do _G[k] = k end
local fails = 0
local function check(ok, what) print((ok and "PASS " or "FAIL ") .. what); if not ok then fails = fails + 1 end end

-- 1. the 4 x 7 grid: crate 4x4 at the top, box 2x2 under it, a 2x2 gap beside the box, row 6 free
local r = lay()
check(spot(r, "crate") == "0,0" and spot(r, "box") == "0,4", "crate at 0,0, box at 0,4")

-- 2. a 5-wide thing in a 4-wide grid: ZeD asks with w cut to 4; the real shape says no
check(select(1, L.canPlace({ "wide" }, ctx, 0, 6, 4, 1)) == false, "a 5-wide thing asked as 4 wide on the free row 6: red, past the edge")
check(select(1, L.canPlace({ "box" }, ctx, 2, 4, 2, 2)) == true, "the box at the free 2,4: green")

-- 3. Space counts off: the grid is as wide as the column, but never narrower than its widest thing at its
-- narrowest turn (a school bag 8 x 11 in a pack in a column 7 wide sat in Overflow for good)
ZMS.Config.spaceCounts = function() return false end
ZMS.Grids.MAX_COLS = 8
shapes.school = P.block(8, 11); _G.school = "school"
pieces = { pc("crate"), pc("box"), pc("school") }
local ctx7 = { inv = inv, player = player, key = "pack", cols = 7, items = {} }
r = L.layout(ctx7)
check(r.cols == 8, "Space counts off, column 7 wide, an 8-wide bag inside: the grid is 8 wide (" .. tostring(r.cols) .. ")")
check(not r.overflow and spot(r, "school") ~= nil, "the bag is laid out, not in Overflow (" .. tostring(spot(r, "school")) .. ")")
pieces = { pc("crate"), pc("box") }
r = L.layout(ctx7)
check(r.cols == 7, "without it the grid is the column's 7 again (" .. tostring(r.cols) .. ")")
-- 4. dragged in from elsewhere while the grid is still 7 wide: judged on the grid it will widen to (8): green on
-- free rows, red where something is, red past the widest grid
check(select(1, L.canPlace({ "school" }, ctx7, 0, 8, 7, 11)) == true, "the 8-wide bag dragged in, asked as 7 wide on free rows: green")
check(select(1, L.canPlace({ "school" }, ctx7, 0, 0, 7, 11)) == false, "over the crate: red")
shapes.huge = P.block(9, 2); _G.huge = "huge"
check(select(1, L.canPlace({ "huge" }, ctx7, 0, 8, 7, 2)) == false, "9 wide, past the widest grid (8): red")

print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
