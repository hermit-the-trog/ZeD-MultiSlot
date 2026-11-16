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

print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
