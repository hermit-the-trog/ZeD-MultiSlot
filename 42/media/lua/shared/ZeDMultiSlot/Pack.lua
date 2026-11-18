-- ZeD-MultiSlot/42/media/lua/shared/ZeDMultiSlot/Pack.lua
-- ============================================================================
-- PACKING: where pieces go in a grid, and whether they all fit.
--
-- What this file is for
--   This is the puzzle itself, kept apart from the game on purpose: it only
--   sees plain Lua tables ("a piece shaped like an axe"), never an item. That
--   makes it easy to read, and it can be tested outside the game
--   (tests/pack_test.lua runs it on its own).
--
-- Words used below
--   shape    the squares a thing takes, written row by row: "XXX/XXX/X../X.."
--            is an axe (X a square, a dot a hole). P.mask turns the words into
--            { w, h, has, n, str }: has[dy * w + dx] is true on each square.
--            Holes are free: a small thing can sit beside an axe's handle.
--   piece    one thing that takes squares: { key = "...", shape = <a shape> },
--            or the 0.1 way, { key = "...", w = 2, h = 3 } (a block).
--            One item, or a few small items sharing a square (Cells.lua).
--   turn     a quarter turn clockwise; r is how many (0 to 3). The shape turns,
--            the game's picture does not (it moves to the new first square).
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

-- ----------------------------------------------------------------------------
-- SHAPES. Made once per kind of thing and kept (P.mask caches by its words),
-- so a layout never builds the same shape twice.
-- ----------------------------------------------------------------------------
local masks = {}   -- words -> shape

local function isSq(ch) return ch == "X" or ch == "x" or ch == "#" end

-- A shape's words from its has table (the canonical form: "X" and ".", rows split by "/")
local function wordsOf(w, h, has)
    local rows = {}
    for dy = 0, h - 1 do
        local r = {}
        for dx = 0, w - 1 do r[#r + 1] = has[dy * w + dx] and "X" or "." end
        rows[#rows + 1] = table.concat(r)
    end
    return table.concat(rows, "/")
end

--- A shape from its words ("XX/X."), or nil for words with no square. Empty
--- rows and columns at the edges are trimmed. Kept: the same words, the same table.
function P.mask(words)
    if type(words) ~= "string" then return nil end
    local m = masks[words]
    if m ~= nil then return m or nil end
    -- the rows, split by "/" by hand (Kahlua, the game's Lua, mishandles empty captures)
    local rows, at = {}, 1
    while true do
        local j = string.find(words, "/", at, true)
        if not j then rows[#rows + 1] = string.sub(words, at); break end
        rows[#rows + 1] = string.sub(words, at, j - 1)
        at = j + 1
    end
    local x0, y0, x1, y1 = 1000, 1000, -1, -1
    for y = 1, #rows do
        for x = 1, string.len(rows[y]) do
            if isSq(string.sub(rows[y], x, x)) then
                if x < x0 then x0 = x end
                if x > x1 then x1 = x end
                if y < y0 then y0 = y end
                if y > y1 then y1 = y end
            end
        end
    end
    if x1 < 0 then masks[words] = false; return nil end
    local w, h = x1 - x0 + 1, y1 - y0 + 1
    local has, n = {}, 0
    for y = y0, y1 do
        for x = x0, x1 do
            if isSq(string.sub(rows[y], x, x)) then has[(y - y0) * w + (x - x0)] = true; n = n + 1 end
        end
    end
    m = { w = w, h = h, has = has, n = n }
    m.str = wordsOf(w, h, has)
    -- the same shape under its canonical words too, so a turn finds it again
    if masks[m.str] then m = masks[m.str] else masks[m.str] = m end
    masks[words] = m
    return m
end

--- A w x h block as a shape (every square).
function P.block(w, h)
    w = math.max(1, math.floor(w or 1))
    h = math.max(1, math.floor(h or 1))
    local rows = {}
    for _ = 1, h do rows[#rows + 1] = string.rep("X", w) end
    return P.mask(table.concat(rows, "/"))
end

-- a shape turned a quarter clockwise: square (dx, dy) goes to (h - 1 - dy, dx)
local function quarter(m)
    if m.q then return m.q end
    local w, h = m.h, m.w
    local has = {}
    for dy = 0, m.h - 1 do
        for dx = 0, m.w - 1 do
            if m.has[dy * m.w + dx] then has[dx * w + (m.h - 1 - dy)] = true end
        end
    end
    local q = P.mask(wordsOf(w, h, has))
    m.q = q
    return q
end

--- A shape turned r quarters clockwise (r: 0 to 3; true counts as 1, the 0.1 memory).
function P.turned(m, r)
    if r == true then r = 1 end
    r = tonumber(r) or 0
    r = r - math.floor(r / 4) * 4
    for _ = 1, r do m = quarter(m) end
    return m
end

--- How many quarter turns bring a shape back to itself: 1 (a square, a 1 x 1),
--- 2 (a block, a straight run) or 4 (an axe, a pistol). Turning cycles through these.
function P.period(m)
    if m.period then return m.period end
    local p = 4
    if quarter(m) == m then p = 1 elseif quarter(quarter(m)) == m then p = 2 end
    m.period = p
    return p
end

-- A piece's shape, unturned (a 0.1 piece of w x h: a block)
local function base(piece)
    if piece.shape then return piece.shape end
    piece.shape = P.block(piece.w, piece.h)
    return piece.shape
end
P.base = base

--- A piece's shape as it lies, turned r quarters.
function P.shapeOf(piece, r) return P.turned(base(piece), r) end

--- (0.1) A piece's box as it lies: w, h. turned true or an odd r swaps them.
function P.shape(piece, turned)
    local m = P.shapeOf(piece, turned)
    return m.w, m.h
end

-- ----------------------------------------------------------------------------
-- THE GRID.
-- ----------------------------------------------------------------------------
-- May shape m sit with its box's top left on x, y: inside the grid, and every
-- one of its squares free? (Its holes may be over other things.)
local function free(occ, cols, rows, x, y, m)
    if x < 0 or y < 0 or x + m.w > cols or y + m.h > rows then return false end
    local w, has = m.w, m.has
    for dy = 0, m.h - 1 do
        local row = (y + dy) * cols + x
        for dx = 0, w - 1 do
            if has[dy * w + dx] and occ[row + dx] then return false end
        end
    end
    return true
end
P.free = free

local function mark(occ, cols, x, y, m, who)
    local w, has = m.w, m.has
    for dy = 0, m.h - 1 do
        local row = (y + dy) * cols + x
        for dx = 0, w - 1 do
            if has[dy * w + dx] then occ[row + dx] = who end
        end
    end
end
P.mark = mark

-- The first spot, reading like a page (left to right, then down), where shape
-- m fits, starting the search at square number `from`.
-- (x is worked out as n - row * cols, not with %, which Kahlua, the game's
-- Lua, gets wrong for big numbers. See the ZeD guide's Kahlua notes.)
local function firstGap(occ, cols, rows, m, from)
    local last = cols * rows - 1
    for n = from or 0, last do
        local y = math.floor(n / cols)
        local x = n - y * cols
        if y + m.h > rows then return nil end
        if free(occ, cols, rows, x, y, m) then return x, y end
    end
    return nil
end

-- Biggest first (most squares, then the longest side); equal ones keep their
-- order (key breaks the tie, so the sort is the same every time: table.sort
-- is not stable on its own).
local function biggestFirst(list)
    local out = {}
    for i, p in ipairs(list) do out[i] = p end
    table.sort(out, function(a, b)
        local A, B = base(a), base(b)
        if A.n ~= B.n then return A.n > B.n end
        local la, lb = math.max(A.w, A.h), math.max(B.w, B.h)
        if la ~= lb then return la > lb end
        return tostring(a.key) < tostring(b.key)
    end)
    return out
end

-- Put one piece in the first gap: as it lies (r), then each other turn (when
-- allowed). Returns x, y, r or nil.
local function gapFor(occ, cols, rows, piece, r, canTurn, from)
    local m = P.shapeOf(piece, r)
    local x, y = firstGap(occ, cols, rows, m, from)
    if x then return x, y, r end
    if canTurn then
        local per = P.period(base(piece))
        for k = 1, per - 1 do
            local r2 = (r + k) - math.floor((r + k) / 4) * 4
            m = P.shapeOf(piece, r2)
            x, y = firstGap(occ, cols, rows, m, from)
            if x then return x, y, r2 end
        end
    end
    return nil
end

-- the remembered turn as a number (the 0.1 memory kept true for "turned")
local function turnOf(spot)
    local r = spot and spot.r
    if r == true then return 1 end
    return tonumber(r) or 0
end
P.turnOf = turnOf

-- A grid wrapped to a narrow column keeps the bag's own number of squares: the squares from `squares` on (the end
-- of its last row) are taken by this mark, so nothing goes there. (Nov 18 2026.)
P.BLOCKED = P.BLOCKED or { blocked = true }
local function blockFrom(occ, cols, rows, squares)
    if not squares then return end
    for n = squares, cols * rows - 1 do occ[n] = P.BLOCKED end
end

--- Could every piece fit in a cols x rows grid (only its first `squares` squares, when given)? Turning allowed.
function P.fitsAll(pieces, cols, rows, squares)
    local occ = {}
    blockFrom(occ, cols, rows, squares)
    for _, p in ipairs(biggestFirst(pieces)) do
        local x, y, r = gapFor(occ, cols, rows, p, 0, true, 0)
        if not x then return false end
        mark(occ, cols, x, y, P.shapeOf(p, r), p)
    end
    return true
end

--- Lay pieces out for drawing.
---   opts.cols, opts.rows  the grid (rows may be huge: no limit)
---   opts.memory           key -> { x, y, r } (nil: nothing remembered)
---   opts.turnFit          may a piece be turned to fit (the player's option)
---   opts.toEnd            new pieces go after the last placed one, not in the first gap
---   opts.arrange          forget the memory and pack biggest first (the Arrange button)
---   opts.squares          only this many squares, reading order (a grid wrapped to a narrow column; nil: all)
--- Returns { placed = { { piece, x, y, r, turned, shape } ... }, over = { piece ... },
---           occ = occupied, repacked = true when the memory had to be dropped }
---   (turned: true when r is not 0, as 0.1 had it; shape: the piece's shape as it lies)
function P.place(pieces, opts)
    local cols, rows = opts.cols, opts.rows
    local memory = (not opts.arrange) and opts.memory or nil
    local occ, placed, rest = {}, {}, {}
    blockFrom(occ, cols, rows, opts.squares)
    local endAt = 0                                   -- (for toEnd: the square after the last placed piece)

    -- 1. Remembered spots, where they are still free.
    for _, p in ipairs(pieces) do
        local spot = memory and memory[p.key]
        local r = turnOf(spot)
        local m = P.shapeOf(p, r)
        if spot and free(occ, cols, rows, spot.x, spot.y, m) then
            mark(occ, cols, spot.x, spot.y, m, p)
            placed[#placed + 1] = { piece = p, x = spot.x, y = spot.y, r = r, turned = r ~= 0, shape = m }
            endAt = math.max(endAt, spot.y * cols + spot.x + m.w)
        else
            rest[#rest + 1] = p
        end
    end

    -- 2. Everything else in the first gap (Arrange: biggest first).
    if opts.arrange then rest = biggestFirst(rest) end
    local over = {}
    for _, p in ipairs(rest) do
        local r0 = turnOf(memory and memory[p.key])
        local x, y, r = gapFor(occ, cols, rows, p, r0, opts.turnFit, opts.toEnd and endAt or 0)
        if not x and opts.toEnd then x, y, r = gapFor(occ, cols, rows, p, r0, opts.turnFit, 0) end
        if x then
            local m = P.shapeOf(p, r)
            mark(occ, cols, x, y, m, p)
            placed[#placed + 1] = { piece = p, x = x, y = y, r = r, turned = r ~= 0, shape = m }
            endAt = math.max(endAt, y * cols + x + m.w)
        else
            over[#over + 1] = p
        end
    end

    -- 3. Something left over, but the whole lot WOULD fit packed tight: the
    --    player's arrangement is what's in the way, not the bag. Pack it tight
    --    so the grid agrees with the rule (P.fitsAll), and say so.
    if #over > 0 and not opts.arrange and P.fitsAll(pieces, cols, rows, opts.squares) then
        local again = {}
        for k, v in pairs(opts) do again[k] = v end
        again.arrange, again.turnFit = true, true
        local res = P.place(pieces, again)
        res.repacked = true
        return res
    end
    return { placed = placed, over = over, occ = occ }
end

return P
