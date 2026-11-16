-- ZeD-MultiSlot/42/media/lua/client/ZeDMultiSlot/Layout.lua
-- ============================================================================
-- THE GRID: tells ZeD where every item sits and how many squares it spans.
--
-- What this file is for
--   ZeD draws its grid view. It does not know about sizes. Through its public
--   hook, ZeD.GridLayout, it asks one "layout provider" (this file) to lay out
--   each column, then draws, clicks, drags and moves the controller by the
--   answer. The add-on never touches ZeD's drawing code; ZeD never knows what
--   the add-on's rule is. That split is the whole idea of an add-on.
--
-- What ZeD asks, and when (the provider's functions, all below)
--   layout(ctx)                          a column needs laying out (only when
--                                        its contents changed, never per frame)
--   decorate(panel, item, x, y, w, h)    after ZeD drew a cell: add a mark
--   dragShape(items, ctx)                something is dragged over a grid: how big?
--   canPlace(items, ctx, x, y, w, h)     may it land with its top left on x, y?
--   turn(items, ctx)                     R, the wheel, or pad A while X is held
--   drop(items, ctx, x, y, srcInv)       it was let go over square x, y
--
-- Where the player put things
--   Remembered per character, in the character's mod data (saved with the
--   character, and sent to a server with it): container key -> piece key ->
--   { x, y, r }. ZeD gives every container a stable key (ctx.key). The rule
--   never reads this memory: "is there room" doesn't depend on it, so two
--   players looking in one crate each keep their own arrangement.
-- ============================================================================

require "ZeDMultiSlot/Config"
require "ZeDMultiSlot/Grids"
require "ZeDMultiSlot/Cells"
require "ZeDMultiSlot/Pack"
require "ZeDMultiSlot/Rule"
require "ZeDMultiSlot/Options"

ZMS = ZMS or {}
ZMS.Layout = ZMS.Layout or {}
local L = ZMS.Layout
local C, G, Cells, Pack, Rule = ZMS.Config, ZMS.Grids, ZMS.Cells, ZMS.Pack, ZMS.Rule
local O = ZMS.Options

-- ----------------------------------------------------------------------------
-- MEMORY: where this character put things.
-- ----------------------------------------------------------------------------
function L.memory(player, key)
    if not (player and key) then return nil end
    local md = player:getModData()
    md.ZMS_Places = md.ZMS_Places or {}
    md.ZMS_Places[key] = md.ZMS_Places[key] or {}
    return md.ZMS_Places[key]
end

-- Containers waiting for the Arrange button's tight pack on their next layout.
L.arrangeNext = L.arrangeNext or {}

-- The last layout of each container (by key): what canPlace and drop look at.
--   { cols, rows, limited, owner = square -> piece, pieceOf = item -> piece }
L.last = L.last or {}

-- Things that would not fit if space counted (the Sizes shown mark): item -> true.
L.noFit = L.noFit or {}

-- Spots chosen by a drop for things still on their way: key -> piece key -> { x, y, r, at }.
L.pending = L.pending or {}

local function idOf(item)
    local ok, id = pcall(item.getID, item)
    return ok and tostring(id) or tostring(item)
end

-- A piece as ZeD's cell: the representative item, all its items, its squares.
local function cellOf(pl)
    local w, h = Pack.shape(pl.piece, pl.turned)
    return { item = pl.piece.rep, items = pl.piece.items, x = pl.x, y = pl.y, w = w, h = h }
end
local function strip(pieces)
    local out = {}
    for _, p in ipairs(pieces) do out[#out + 1] = { item = p.rep, items = p.items, x = 0, y = 0, w = 1, h = 1 } end
    return out
end

local function containerName(inv, player)
    if player and inv == player:getInventory() then return getText("UI_ZMS_Pockets") end
    local ok, holder = pcall(inv.getContainingItem, inv)
    if ok and holder then return holder:getName() end
    return getText("UI_ZMS_Container")
end

-- ============================================================================
-- layout(ctx): the answer ZeD draws.
-- ============================================================================
function L.layout(ctx)
    if not O.sizesOn() then return nil end          -- nil: ZeD draws this column as it always does
    local player, inv = ctx.player, ctx.inv
    local own = player ~= nil and inv == player:getInventory()
    local pieces, aside = Cells.build(ctx.items, player, own)

    -- The grid: the container's own with Space counts, else as wide as the column and as long as needed.
    local space = C.spaceCounts()
    local cols, rows, limited
    if space then cols, rows, limited = G.forContainer(inv, player) end
    if not limited then cols, rows, limited = ctx.cols, G.UNLIMITED, false end

    local memory = L.memory(player, ctx.key)
    -- A spot picked by a drop from another container, for a thing still on its
    -- way (the move takes a moment): it wins over the memory until it arrives.
    local wait = L.pending[ctx.key]
    if wait and memory then
        local now = getTimestampMs()
        for pk, spot in pairs(wait) do
            if now - spot.at < 30000 then memory[pk] = spot else wait[pk] = nil end   -- (a move that never came: forgotten)
        end
    end
    local arranging = L.arrangeNext[ctx.key] == true
    local res = Pack.place(pieces, {
        cols = cols, rows = rows, memory = memory,
        turnFit = O.turnToFit(), toEnd = O.newToEnd(),
        arrange = arranging,
    })
    L.arrangeNext[ctx.key] = nil

    -- Remember where everything is now. Rebuilt from scratch, so things that
    -- left the container are forgotten (the memory never grows without end).
    --
    -- One exception: a column that got narrower. Without Space counts the grid
    -- is as wide as the column, and opening an item card or a second bag makes
    -- the column narrower. A thing remembered further right than the new width
    -- can't sit there for now, so it is drawn in a gap; but its old spot is
    -- what gets remembered, so it goes back when the column is wide again.
    -- (The director, Nov 16: "make it remember placements when the column
    -- narrows".) Arrange is the one way to forget on purpose.
    if memory then
        local fresh = {}
        for _, pl in ipairs(res.placed) do
            local key = pl.piece.key
            local old = memory[key]
            local oldW = old and (Pack.shape(pl.piece, old.r))
            if old and not limited and not arranging and old.x + oldW > cols then
                fresh[key] = old                                     -- off this narrower grid: keep the old spot
            else
                fresh[key] = { x = pl.x, y = pl.y, r = pl.turned or nil }
            end
            if wait then wait[key] = nil end        -- it arrived: no longer waiting
        end
        player:getModData().ZMS_Places[ctx.key] = fresh
    end

    -- For dragging: who is on each square, and which piece holds each item.
    local last = { cols = cols, rows = rows, limited = limited, owner = {}, pieceOf = {}, inv = inv }
    local cells, used = {}, 0
    for _, pl in ipairs(res.placed) do
        local c = cellOf(pl)
        cells[#cells + 1] = c
        used = used + c.w * c.h
        for j = c.y, c.y + c.h - 1 do
            for i = c.x, c.x + c.w - 1 do last.owner[j * cols + i] = pl.piece end
        end
        for _, it in ipairs(pl.piece.items) do last.pieceOf[it] = pl.piece end
    end
    L.last[ctx.key] = last

    -- Sizes shown: mark what would not fit if space counted (packed tight, so
    -- the mark means "too much for this bag", not "badly arranged").
    if not space and O.noFitMark() then
        local c2, r2, lim2 = G.forContainer(inv, player)
        if lim2 then
            for _, p in ipairs(pieces) do for _, it in ipairs(p.items) do L.noFit[it] = nil end end
            local tight = Pack.place(pieces, { cols = c2, rows = r2, arrange = true, turnFit = true })
            for _, p in ipairs(tight.over) do for _, it in ipairs(p.items) do L.noFit[it] = true end end
        end
    end

    local name = containerName(inv, player)
    return {
        cells = cells,
        cols = cols,
        rows = limited and rows or nil,
        -- flat: one grid for the whole container, even when the player sorts by
        -- category (a bag is one space). Without it ZeD would make a grid per
        -- category and pack it itself, and the drag ghost and the controller's
        -- place mode only work in a single grid.
        flat = true,
        fixed = limited and O.showEmpty(),
        overflow = (#res.over > 0) and strip(res.over) or nil,
        overflowText = getText("UI_ZMS_Overflow"),   -- (short: it is a heading over a narrow column; the help line and the over-the-head note say more)
        aside = (#aside > 0) and strip(aside) or nil,
        asideText = getText("UI_ZMS_Aside"),
        headLine = limited and getText("UI_ZMS_Squares", tostring(used), tostring(cols * rows)) or nil,
    }
end

-- ============================================================================
-- decorate: the would-not-fit mark, a small square in the warning color at
-- the cell's top left. Runs every frame for each visible cell: no new tables.
-- ============================================================================
function L.decorate(panel, item, x, y, w, h)
    if not L.noFit[item] or C.spaceCounts() then return end
    local T = ZeD.T
    local c = T.warning
    local s = T.px(6)
    panel:drawRect(x + T.px(2), y + T.px(2), s, s, c.a or 1, c.r, c.g, c.b)
end

-- ============================================================================
-- DRAGGING. ZeD draws the ghost; we answer its questions.
-- ============================================================================
local drag = { first = nil, turned = false }

-- A new drag starts with the item lying as the player last left it: if it
-- already sits in this container turned, the drag starts turned. (Found by
-- hand in game, Nov 16: a hammer laid sideways was picked up upright.)
local function dragOf(items, ctx)
    local first = items and items[1]
    if drag.first ~= first then
        drag.first, drag.turned = first, false
        local last = ctx and L.last[ctx.key]
        local piece = last and last.pieceOf[first]
        local memory = piece and L.memory(ctx.player, ctx.key)
        local spot = memory and memory[piece.key]
        if spot and spot.r then drag.turned = true end
    end
    return first
end

function L.dragShape(items, ctx)
    local first = dragOf(items, ctx)
    if not first then return 1, 1 end
    local w, h = ZMS.Sizes.of(first)
    if drag.turned then return h, w end
    return w, h
end

function L.turn(items, ctx)
    dragOf(items, ctx)
    drag.turned = not drag.turned
end

function L.canPlace(items, ctx, x, y, w, h)
    local first = dragOf(items, ctx)
    local last = ctx and L.last[ctx.key]
    if not (first and last) then return true end
    if x < 0 or y < 0 or x + w > last.cols or (last.limited and y + h > last.rows) then
        return false, getText("UI_ZMS_OffGrid")
    end
    -- the squares: free, or held by the very thing being dragged
    local mine = last.pieceOf[first]
    for j = y, y + h - 1 do
        for i = x, x + w - 1 do
            local who = last.owner[j * last.cols + i]
            if who and who ~= mine then return false, getText("UI_ZMS_SomethingThere") end
        end
    end
    -- from another container: the game's weight, then our rule
    local okS, src = pcall(first.getContainer, first)
    if okS and src ~= ctx.inv then
        local okW, room = pcall(function() return ctx.inv:hasRoomFor(ctx.player, first) end)
        if okW and room == false then return false, getText("UI_ZMS_TooHeavy", containerName(ctx.inv, ctx.player)) end
        local ok, why = Rule.check(first, ctx.inv, ctx.player)
        if not ok then return false, why end
    end
    return true
end

function L.drop(items, ctx, x, y, srcInv)
    local first = dragOf(items, ctx)
    if not (first and ctx) then return false end
    local memory = L.memory(ctx.player, ctx.key)
    local last = L.last[ctx.key]
    local piece = last and last.pieceOf[first]
    -- The key the piece will have: its own if it is already here, else the
    -- first item's id (the key Cells.build will give it on arrival).
    local key = piece and piece.key or ("i" .. idOf(first))
    local turned = drag.turned or nil
    drag.first = nil
    if piece and srcInv == ctx.inv then
        if memory then memory[key] = { x = x, y = y, r = turned } end
        ZeD.GridLayout.dirty(ctx.inv)   -- the same container: just lay it out again
        return true                      -- handled: ZeD makes no move
    end
    -- another container: keep the spot until the thing arrives, then ZeD makes its usual move
    L.pending[ctx.key] = L.pending[ctx.key] or {}
    L.pending[ctx.key][key] = { x = x, y = y, r = turned, at = getTimestampMs() }
    return false
end

-- ============================================================================
-- REGISTERING with ZeD. Guarded: if ZeD is an older version without the
-- hook, the add-on does nothing at all instead of breaking the game.
-- ============================================================================
function L.register()
    -- VERSION is ZeD's promise about the hook's shape: 1 is the one this add-on was written for.
    local GL = ZeD and ZeD.GridLayout
    if not (GL and GL.register and (GL.VERSION or 0) >= 1) then
        print("[ZeD Multi-Slot] this ZeD-GUI has no grid hook (ZeD.GridLayout): the add-on stays off. Update ZeD-GUI.")
        return
    end
    if L._registered then return end
    L._registered = true
    GL.register(C.MOD_ID, {
        layout = L.layout, decorate = L.decorate,
        dragShape = L.dragShape, canPlace = L.canPlace, turn = L.turn, drop = L.drop,
    })
end
Events.OnGameBoot.Add(L.register)

return L
