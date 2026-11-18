-- ZeD-MultiSlot/tests/pack_test.lua
-- ============================================================================
-- Tests for the packing puzzle (shared/ZeDMultiSlot/Pack.lua), outside the
-- game. Pack.lua sees only plain tables, so plain Lua 5.1 runs it.
-- Run from the add-on's folder:
--   lua tests/pack_test.lua
-- (any Lua 5.1 or LuaJIT; the VS Code Lua debugger ships one)
-- ============================================================================
package.path = "42/media/lua/shared/?.lua;" .. package.path
require "ZeDMultiSlot/Pack"
local P = ZMS.Pack

local fails = 0
local function check(what, cond)
    if cond then print("ok   " .. what) else print("FAIL " .. what); fails = fails + 1 end
end
local function piece(key, w, h) return { key = key, w = w, h = h } end

-- fitsAll
check("a 1x4 rifle fits a 5x4 bag", P.fitsAll({ piece("rifle", 1, 4) }, 5, 4))
check("a 1x5 spear does not fit a 5x4 bag upright, but fits turned", P.fitsAll({ piece("spear", 1, 5) }, 5, 4))
check("a 1x6 does not fit a 5x4 bag either way", not P.fitsAll({ piece("pole", 1, 6) }, 5, 4))
check("twelve 1x1 fill a 4x3 exactly", (function()
    local t = {} for i = 1, 12 do t[i] = piece("c" .. i, 1, 1) end return P.fitsAll(t, 4, 3) end)())
check("thirteen 1x1 do not fit a 4x3", (function()
    local t = {} for i = 1, 13 do t[i] = piece("c" .. i, 1, 1) end return not P.fitsAll(t, 4, 3) end)())
check("a 4x3 bag fits in a 7x7 bag", P.fitsAll({ piece("bag", 4, 3) }, 7, 7))
check("a 7x7 bag does not fit in a 4x3 bag", not P.fitsAll({ piece("big", 7, 7) }, 4, 3))
check("two 2x2 and four 1x1 fill a 4x3 exactly", P.fitsAll({ piece("a", 2, 2), piece("b", 2, 2), piece("c", 1, 1), piece("d", 1, 1), piece("e", 1, 1), piece("f", 1, 1) }, 4, 3))

-- place: memory is kept
local r = P.place({ piece("a", 1, 1), piece("b", 2, 2) }, { cols = 5, rows = 4, memory = { a = { x = 4, y = 3 }, b = { x = 0, y = 0 } } })
local at = {} for _, pl in ipairs(r.placed) do at[pl.piece.key] = pl end
check("remembered spots are kept", at.a and at.a.x == 4 and at.a.y == 3 and at.b.x == 0 and #r.over == 0)

-- place: a remembered spot that is taken goes to the first gap
r = P.place({ piece("a", 2, 2), piece("b", 1, 1) }, { cols = 5, rows = 4, memory = { a = { x = 0, y = 0 }, b = { x = 1, y = 1 } } })
at = {} for _, pl in ipairs(r.placed) do at[pl.piece.key] = pl end
check("a taken spot moves to the first gap", at.b and at.b.x == 2 and at.b.y == 0)

-- place: turned when that is the only way
r = P.place({ piece("rifle", 1, 4) }, { cols = 5, rows = 2, turnFit = true })
check("turned to fit a 5x2", #r.over == 0 and r.placed[1].turned == true)
r = P.place({ piece("rifle", 1, 4) }, { cols = 5, rows = 2, turnFit = false })
check("not turned when turning is off: falls back to a tight pack (it fits turned)", #r.over == 0 and r.repacked == true)

-- place: overflow when it cannot fit at all
r = P.place({ piece("a", 3, 3), piece("b", 3, 3) }, { cols = 4, rows = 3 })
check("two 3x3 in a 4x3: one over", #r.over == 1)

-- place: the arrangement is in the way, a tight pack fixes it
r = P.place({ piece("x", 1, 1), piece("big", 4, 2) }, { cols = 4, rows = 3, memory = { x = { x = 1, y = 1 } } })
check("a bad arrangement is repacked", #r.over == 0 and r.repacked == true)

-- place: no limit (the floor) keeps going down
local many = {} for i = 1, 40 do many[i] = piece("m" .. i, 2, 2) end
r = P.place(many, { cols = 10, rows = 1000 })
check("forty 2x2 on the floor all placed", #r.over == 0 and #r.placed == 40)

-- toEnd: a new piece goes after the last one, not into the first gap
r = P.place({ piece("a", 1, 1), piece("new", 1, 1) }, { cols = 5, rows = 4, toEnd = true, memory = { a = { x = 3, y = 1 } } })
at = {} for _, pl in ipairs(r.placed) do at[pl.piece.key] = pl end
check("toEnd puts the new piece after the last", at.new and at.new.y == 1 and at.new.x == 4)

-- ============================================================================
-- 0.2: SHAPES (masks). A shape's holes are free squares.
-- ============================================================================
local function shaped(key, words) return { key = key, shape = P.mask(words) } end
local AXE = "XXX/XXX/X../X../X../X.."
local RIFLE = "XXXXXX/XXX..."
local SPEAR = "X/X/X/X/X/X/X"

-- the axe's open squares beside its handle take a small thing
r = P.place({ shaped("axe", AXE), piece("nut", 1, 1) }, { cols = 3, rows = 6, memory = { axe = { x = 0, y = 0 }, nut = { x = 1, y = 3 } } })
at = {} for _, pl in ipairs(r.placed) do at[pl.piece.key] = pl end
check("0.2: a small thing sits beside the axe's handle", at.nut and at.nut.x == 1 and at.nut.y == 3 and #r.over == 0)
check("0.2: the axe and two 2x2 fill a 3x6 (the 2x2s in its holes)", P.fitsAll({ shaped("axe", AXE), piece("a", 2, 2), piece("b", 2, 2) }, 3, 6))
check("0.2: not three 2x2 (only 8 squares are free)", not P.fitsAll({ shaped("axe", AXE), piece("a", 2, 2), piece("b", 2, 2), piece("c", 2, 2) }, 3, 6))
-- a nut remembered ON the handle's square: moved to a gap (a hole or past the axe)
r = P.place({ shaped("axe", AXE), piece("nut", 1, 1) }, { cols = 3, rows = 6, memory = { axe = { x = 0, y = 0 }, nut = { x = 0, y = 4 } } })
at = {} for _, pl in ipairs(r.placed) do at[pl.piece.key] = pl end
check("0.2: a spot on the handle is taken: the nut goes to the first hole", at.nut and at.nut.x == 1 and at.nut.y == 2, at.nut and (at.nut.x .. "," .. at.nut.y))

-- a turned rifle: 2 across and 6 down fits it only on its side
check("0.2: a rifle fits a 2 x 6 only turned", P.fitsAll({ shaped("rifle", RIFLE) }, 2, 6))
r = P.place({ shaped("rifle", RIFLE) }, { cols = 2, rows = 6, turnFit = true })
check("0.2: placed turned (an odd number of quarter turns), 2 x 6", #r.over == 0 and (r.placed[1].r == 1 or r.placed[1].r == 3) and r.placed[1].shape.w == 2)
r = P.place({ shaped("rifle", RIFLE) }, { cols = 6, rows = 6, memory = { rifle = { x = 0, y = 0, r = 2 } } })
check("0.2: a remembered half turn is kept", r.placed[1].r == 2 and r.placed[1].shape.str == "...XXX/XXXXXX")
r = P.place({ shaped("rifle", RIFLE) }, { cols = 6, rows = 6, memory = { rifle = { x = 0, y = 0, r = true } } })
check("0.2: 0.1's remembered 'turned' reads as one quarter turn", r.placed[1].r == 1 and r.placed[1].shape.w == 2)

-- Arrange packs a mixed bag with no overlap
local mixed = { shaped("axe", AXE), shaped("rifle", RIFLE), shaped("bat", "X/X/X/X/X"), shaped("hammer", "XXX/.X./.X./.X."),
                shaped("pistol", "XX/X."), piece("can1", 1, 3), piece("can2", 1, 3), piece("box", 3, 3) }
for i = 1, 8 do mixed[#mixed + 1] = piece("s" .. i, 1, 1) end
r = P.place(mixed, { cols = 8, rows = 8, arrange = true, turnFit = true })
local seen, overlap = {}, false
for _, pl in ipairs(r.placed) do
    local m = pl.shape
    for dy = 0, m.h - 1 do for dx = 0, m.w - 1 do
        if m.has[dy * m.w + dx] then
            local k = (pl.y + dy) * 8 + pl.x + dx
            if seen[k] or pl.x + dx >= 8 or pl.y + dy >= 8 then overlap = true end
            seen[k] = true
        end
    end end
end
check("0.2: Arrange packs a mixed bag, nothing over", #r.over == 0, #r.over)
check("0.2: no two things on one square, none off the grid", not overlap)
check("0.2: Arrange agrees with the rule (fitsAll)", P.fitsAll(mixed, 8, 8))

-- Space counts refuses a spear in a bag too short for it, either way round
check("0.2: a spear (7) does not fit a 5 x 5 bag", not P.fitsAll({ shaped("spear", SPEAR) }, 5, 5))
check("0.2: a spear fits a 7 x 2 bag, lying flat", P.fitsAll({ shaped("spear", SPEAR) }, 7, 2))

-- (Nov 18 2026) a grid wrapped to a narrow column: 15 squares in a 4 x 4 grid, the 16th takes nothing
do
  local six = {}
  for i = 1, 16 do six[i] = piece("c" .. i, 1, 1) end
  local w = P.place(six, { cols = 4, rows = 4, squares = 15 })
  local on16 = false
  for _, pl in ipairs(w.placed) do if pl.x == 3 and pl.y == 3 then on16 = true end end
  check("wrapped: 15 placed, 1 over, nothing on the 16th square", #w.placed == 15 and #w.over == 1 and not on16)
  check("wrapped: the rule agrees (15 fit, 16 don't)", P.fitsAll({ unpack(six, 1, 15) }, 4, 4, 15) and not P.fitsAll(six, 4, 4, 15))
end
print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
