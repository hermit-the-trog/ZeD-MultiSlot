-- ZeD-MultiSlot/tests/narrow_test.lua (Nov 16 2026): a narrower column keeps where things were put.
-- Run from the add-on folder with any Lua 5.1:  lua tests/narrow_test.lua
-- Layout.lua runs with the game parts stubbed out: only the packer (Pack.lua) is real.
package.path = "42/media/lua/shared/?.lua;" .. package.path
local realRequire = require
function require(n) if n == "ZeDMultiSlot/Pack" then return realRequire(n) end end
ZMS = { Config = { spaceCounts = function() return false end, masks = function() return true end, SCALE = 2 / 3 },
        Grids = { UNLIMITED = 1000, forContainer = function() return 3, 3, true end },
        Options = { sizesOn = function() return true end, turnToFit = function() return true end, newToEnd = function() return false end,
                    showEmpty = function() return true end, noFitMark = function() return false end },
        Rule = {}, Cells = {} }
require "ZeDMultiSlot/Pack"
Events = { OnGameBoot = { Add = function() end } }
getText = function(k) return k end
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
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
