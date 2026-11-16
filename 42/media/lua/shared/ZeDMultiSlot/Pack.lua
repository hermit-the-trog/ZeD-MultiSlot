-- ZeD-MultiSlot/42/media/lua/shared/ZeDMultiSlot/Pack.lua
-- ============================================================================
-- PACKING: where pieces go in a grid, and whether they all fit.
--
-- What this file is for
--   This is the puzzle itself, kept apart from the game on purpose: it only
--   sees plain Lua tables ("a piece 2 across and 3 down"), never an item. That
--   makes it easy to read, and it can be tested outside the game
--   (tests/pack_test.lua runs it on its own).
--
-- Words used below
--   piece    one thing that takes squares: { key = "...", w = 2, h = 3 }.
--            One item, or a few small items sharing a square (Cells.lua).
--   turned   the piece lies the other way: it takes h across and w down.
--   occupied a table: square number -> the piece on it. Square number =
--            y * cols + x, counting from 0 at the top left.
--   memory   where the player last put each piece: key -> { x, y, r }.
--
-- The two questions the add-on asks
--   P.place(pieces, opts)    lay a bag out for drawing: remembered spots first,
--                            then the first gap for everything else.
--   P.fitsAll(pieces, c, r)  the rule's question: could ALL of these fit in a
--                            c x r grid in SOME arrangement? Biggest first,
--                            which is how people pack a real bag. It answers
--                            "is there room", never "is THIS square free", so
--                            a server and two players can agree without
--                            knowing where anyone put anything.
-- ============================================================================

ZMS = ZMS or {}
ZMS.Pack = ZMS.Pack or {}
local P = ZMS.Pack

-- A piece's shape as it lies: turned swaps across and down.
local function shape(piece, turned)
    if turned then return piece.h, piece.w end
    return piece.w, piece.h
end
P.shape = shape

-- Is the w x h block with its top left on x, y inside the grid and free?
local function free(occ, cols, rows, x, y, w, h)
    if x < 0 or y < 0 or x + w > cols or y + h > rows then return false end
    for j = y, y + h - 1 do
        local row = j * cols
        for i = x, x + w - 1 do
            if occ[row + i] then return false end
        end
    end
    return true
end
P.free = free

local function mark(occ, cols, x, y, w, h, who)
    for j = y, y + h - 1 do
        local row = j * cols
        for i = x, x + w - 1 do occ[row + i] = who end
    end
end

-- The first square, reading like a page (left to right, then down), where a
-- w x h block fits, starting the search at square number `from`.
-- (x is worked out as n - row * cols, not with %, which Kahlua, the game's
-- Lua, gets wrong for big numbers. See the ZeD guide's Kahlua notes.)
local function firstGap(occ, cols, rows, w, h, from)
    local last = cols * rows - 1
    for n = from or 0, last do
        local y = math.floor(n / cols)
        local x = n - y * cols
        if y + h > rows then return nil end
        if not occ[n] and free(occ, cols, rows, x, y, w, h) then return x, y end
    end
    return nil
end

-- Biggest first; equal sizes keep their order (key breaks the tie, so the
-- sort is the same every time: table.sort is not stable on its own).
local function biggestFirst(list)
    local out = {}
    for i, p in ipairs(list) do out[i] = p end
    table.sort(out, function(a, b)
        local A, B = a.w * a.h, b.w * b.h
        if A ~= B then return A > B end
        local la, lb = math.max(a.w, a.h), math.max(b.w, b.h)
        if la ~= lb then return la > lb end
        return tostring(a.key) < tostring(b.key)
    end)
    return out
end

-- Put one piece in the first gap: as it lies, then turned (when allowed).
-- Returns x, y, turned or nil.
local function gapFor(occ, cols, rows, piece, preferTurned, canTurn, from)
    local w, h = shape(piece, preferTurned)
    local x, y = firstGap(occ, cols, rows, w, h, from)
    if x then return x, y, preferTurned end
    if canTurn and piece.w ~= piece.h then
        w, h = shape(piece, not preferTurned)
        x, y = firstGap(occ, cols, rows, w, h, from)
        if x then return x, y, not preferTurned end
    end
    return nil
end

--- Could every piece fit in a cols x rows grid? Turning allowed.
function P.fitsAll(pieces, cols, rows)
    local occ = {}
    for _, p in ipairs(biggestFirst(pieces)) do
        local x, y, t = gapFor(occ, cols, rows, p, false, true, 0)
        if not x then return false end
        local w, h = shape(p, t)
        mark(occ, cols, x, y, w, h, p)
    end
    return true
end

--- Lay pieces out for drawing.
---   opts.cols, opts.rows  the grid (rows may be huge: no limit)
---   opts.memory           key -> { x, y, r } (nil: nothing remembered)
---   opts.turnFit          may a piece be turned to fit (the player's option)
---   opts.toEnd            new pieces go after the last placed one, not in the first gap
---   opts.arrange          forget the memory and pack biggest first (the Arrange button)
--- Returns { placed = { { piece, x, y, turned } ... }, over = { piece ... },
---           occ = occupied, repacked = true when the memory had to be dropped }
function P.place(pieces, opts)
    local cols, rows = opts.cols, opts.rows
    local memory = (not opts.arrange) and opts.memory or nil
    local occ, placed, rest = {}, {}, {}
    local endAt = 0                                   -- (for toEnd: the square after the last placed piece)

    -- 1. Remembered spots, where they are still free.
    for _, p in ipairs(pieces) do
        local m = memory and memory[p.key]
        local w, h = shape(p, m and m.r)
        if m and free(occ, cols, rows, m.x, m.y, w, h) then
            mark(occ, cols, m.x, m.y, w, h, p)
            placed[#placed + 1] = { piece = p, x = m.x, y = m.y, turned = m.r and true or false }
            endAt = math.max(endAt, m.y * cols + m.x + w)
        else
            rest[#rest + 1] = p
        end
    end

    -- 2. Everything else in the first gap (Arrange: biggest first).
    if opts.arrange then rest = biggestFirst(rest) end
    local over = {}
    for _, p in ipairs(rest) do
        local m = memory and memory[p.key]
        local x, y, t = gapFor(occ, cols, rows, p, m and m.r or false, opts.turnFit, opts.toEnd and endAt or 0)
        if not x and opts.toEnd then x, y, t = gapFor(occ, cols, rows, p, m and m.r or false, opts.turnFit, 0) end
        if x then
            local w, h = shape(p, t)
            mark(occ, cols, x, y, w, h, p)
            placed[#placed + 1] = { piece = p, x = x, y = y, turned = t }
            endAt = math.max(endAt, y * cols + x + w)
        else
            over[#over + 1] = p
        end
    end

    -- 3. Something left over, but the whole lot WOULD fit packed tight: the
    --    player's arrangement is what's in the way, not the bag. Pack it tight
    --    so the grid agrees with the rule (P.fitsAll), and say so.
    if #over > 0 and not opts.arrange and P.fitsAll(pieces, cols, rows) then
        local again = {}
        for k, v in pairs(opts) do again[k] = v end
        again.arrange, again.turnFit = true, true
        local r = P.place(pieces, again)
        r.repacked = true
        return r
    end
    return { placed = placed, over = over, occ = occ }
end

return P
