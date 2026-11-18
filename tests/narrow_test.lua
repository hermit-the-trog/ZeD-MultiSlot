-- ZeD-MultiSlot/tests/narrow_test.lua (Nov 16 2026): a narrower column keeps where things were put.
-- Run from the add-on folder with any Lua 5.1:  lua tests/narrow_test.lua
-- Layout.lua runs with the game parts stubbed out: only the packer (Pack.lua) is real.
package.path = "42/media/lua/shared/?.lua;" .. package.path
local realRequire = require
function require(n) if n == "ZeDMultiSlot/Pack" then return realRequire(n) end end
ZMS = { Config = { spaceCounts = function() return false end, masks = function() return true end, SCALE = 0.8 },
        Grids = { UNLIMITED = 1000, forContainer = function() return 3, 3, true end },
        Options = { sizesOn = function() return true end, turnToFit = function() return true end, newToEnd = function() return false end,
                    showEmpty = function() return true end, noFitMark = function() return false end },
        Rule = {}, Cells = {} }
require "ZeDMultiSlot/Pack"
Events = { OnGameBoot = { Add = function() end } }
getText = function(k, ...) return table.concat({ k, ... }, " ") end
getTimestampMs = function() return 0 end
dofile("42/media/lua/client/ZeDMultiSlot/Layout.lua")
local L = ZMS.Layout
local pieces = { { key = "cd", rep = "cd", items = { "cd" }, w = 1, h = 1 },
                 { key = "hammer", rep = "hammer", items = { "hammer" }, w = 1, h = 2 },
                 { key = "rifle", rep = "rifle", items = { "rifle" }, w = 1, h = 4 } }
ZMS.Cells.build = function() return pieces, {} end
local md = {}
local player = { getModData = function() return md end, getInventory = function() return "pockets" end }
local inv = { getContainingItem = function() return { getName = function() return "Bag" end } end }
local function lay(cols)
  local r = L.layout({ inv = inv, player = player, key = "bag", cols = cols, items = {} })
  local at = {}
  for _, c in ipairs(r.cells) do at[c.item] = c.x .. "," .. c.y end
  return at
end
local fails = 0
local function check(ok, what) print((ok and "PASS " or "FAIL ") .. what); if not ok then fails = fails + 1 end end
local a = lay(3)
md.ZMS_Places.bag.rifle = { x = 2, y = 0 }                  -- the player puts the rifle at the right edge
a = lay(3); check(a.rifle == "2,0", "3 wide: the rifle at 2,0 (" .. a.rifle .. ")")
a = lay(2); check(a.rifle ~= "2,0", "2 wide: the rifle drawn in a gap (" .. a.rifle .. ")")
check(md.ZMS_Places.bag.rifle.x == 2, "2 wide: its 2,0 spot is still remembered")
a = lay(2); check(md.ZMS_Places.bag.rifle.x == 2, "2 wide, laid out again: still remembered")
a = lay(3); check(a.rifle == "2,0", "3 wide again: the rifle back at 2,0 (" .. a.rifle .. ")")
check(a.cd == "0,0" and a.hammer == "1,0", "the others never moved (cd " .. a.cd .. ", hammer " .. a.hammer .. ")")
L.arrangeNext.bag = true; a = lay(2); a = lay(3)
check(md.ZMS_Places.bag.rifle.x < 2, "Arrange at 2 wide forgets the old spot on purpose")
-- (Nov 18 2026, QA at the Deck: one remembered spot changed while the column was narrow.) Two ways that can happen:
-- a thing remembered INSIDE the narrow grid pushed off its spot by one drawn in a gap, and a thing wider than every
-- turn of the narrow grid waiting in Overflow. Both keep their spots while the grid is narrower.
pieces[#pieces + 1] = { key = "crate", rep = "crate", items = { "crate" }, w = 3, h = 3 }
md.ZMS_Places = nil
L.arrangeNext.bag = nil
a = lay(3)
md.ZMS_Places.bag.rifle = { x = 2, y = 0 }
md.ZMS_Places.bag.cd = { x = 0, y = 2 }
a = lay(3)
local before = {}
for k, v in pairs(md.ZMS_Places.bag) do before[k] = v.x .. "," .. v.y end
a = lay(2)
local moved = {}
for k, s in pairs(before) do
  local v = md.ZMS_Places.bag[k]
  if not (v and (v.x .. "," .. v.y) == s) then moved[#moved + 1] = k end
end
table.sort(moved)
check(#moved == 0, "2 wide: every remembered spot is kept, the crate in Overflow too (changed: " .. table.concat(moved, " ") .. ")")
a = lay(3)
local back = {}
for k, s in pairs(before) do if a[k] ~= s then back[#back + 1] = k .. " " .. tostring(a[k]) .. " not " .. s end end
check(#back == 0, "3 wide again: everything back where it was (" .. table.concat(back, ", ") .. ")")
-- (Nov 18 2026, QA zms6: with Space counts a bag's grid wider than its column shrank its squares, 21 px at the Deck.)
-- Now it wraps to the column with whole squares: the same squares plus less than a row, the line counting the bag's own.
ZMS.Config.spaceCounts = function() return true end
ZMS.Grids.forContainer = function() return 5, 3, true end   -- 15 squares
ZeD = { GridLayout = { colsAt = function(ctx) return ctx.fit end } }
md.ZMS_Places = nil
local function layFit(fit)
  return L.layout({ inv = inv, player = player, key = "bag", cols = 5, avail = 100, fit = fit, items = {} })
end
local r = layFit(9)
check(L.last.bag.cols == 5 and L.last.bag.rows == 3, "Space counts, room to spare: the bag's own 5 x 3 (" .. L.last.bag.cols .. " x " .. L.last.bag.rows .. ")")
r = layFit(4)
check(L.last.bag.cols == 4 and L.last.bag.rows == 4, "Space counts, a 4-wide column: wrapped to 4 x 4 (" .. L.last.bag.cols .. " x " .. L.last.bag.rows .. ")")
check(r.cols == 4 and r.rows == 4 and r.scale == 0.8, "the answer keeps the squares' scale, so nothing shrinks")
check(r.headLine and r.headLine:sub(-3) == " 15", "the line counts the bag's own 15 squares (" .. tostring(r.headLine) .. ")")
local usedN = tonumber(r.headLine and r.headLine:match("(%d+) 15$") or "99")
check(usedN <= 15, "the 16th square (the end of the last row) takes nothing: " .. tostring(usedN) .. " of 15 used")
local okB, whyB = L.canPlace({ "cd" }, { key = "bag", inv = inv, player = player }, 3, 3, 1, 1)
check(L.last.bag.squares == 15 and okB == false, "a drop on the 16th square is refused (" .. tostring(whyB) .. ")")
local placed = 0
for _, c in ipairs(r.cells) do placed = placed + 1 end
local over = 0
for _ in ipairs(r.overflow and r.overflow.cells or r.overflow or {}) do over = over + 1 end
check(placed + over >= #pieces, "nothing lost when wrapped (" .. placed .. " placed, " .. over .. " in Overflow)")
r = layFit(5)
check(L.last.bag.cols == 5 and L.last.bag.rows == 3, "wide again: back to 5 x 3")
-- (QA zms7, the Deck: a 6-wide purse block went to Overflow in a pack wrapped to 5.) Never narrower than the widest
-- thing at its narrowest turn: here the 3 x 3 crate, so a 2-wide column still wraps to 3.
r = layFit(2)
check(L.last.bag.cols == 3 and L.last.bag.rows == 5, "a 2-wide column: wrapped to 3 x 5, the crate's width (" .. L.last.bag.cols .. " x " .. L.last.bag.rows .. ")")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
