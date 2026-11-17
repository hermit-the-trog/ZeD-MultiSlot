-- ZeD-MultiSlot/42/media/lua/shared/ZeDMultiSlot/Sizes.lua
-- ============================================================================
-- HOW BIG IS AN ITEM? (in squares: w across, h down)
--
-- What this file is for
--   Every item in the game, and every item any other mod adds, needs a size.
--   Nobody can hand-size thousands of items, so the size is worked out from
--   what the game already knows about the item (its kind and its weight).
--   A short table (SizeTable.lua) then fixes the few that come out wrong.
--   The director's pick (Nov 15 2026): automatic plus a hand-made table.
--
-- The order a size is decided in (S.of):
--   1. A bag, or anything else that holds things: its own grid's shape. A
--      4 x 3 bag needs a 4 x 3 space (the director's rule: "a 12 slot bag
--      takes up 12 slots out of a 48 slot bag").
--   2. The table: S.set("Base.Axe", 2, 4) wins over everything after it.
--   3. Automatic: weapons by length, clothing folded, the rest by weight.
--   0.2 (shaped items): Shapes.lua decides an item's shape and uses this file
--   for the blocks (S.autoBlock, S.fromTable); S.of answers the box round the
--   shape. Sizes here are in 0.1's squares and scaled to 0.2's (S.fine).
--
-- How to size your own mod's items
--   From any Lua file of your mod that loads after this one (put
--   require "ZeDMultiSlot/Sizes" at the top):
--       if ZMS and ZMS.Sizes then
--           ZMS.Sizes.set("MyMod.BigThing", 3, 2)         -- 3 across, 2 down
--           ZMS.Sizes.setShare("MyMod.Pebble", 40)        -- 40 pebbles share a square
--       end
--   That is all. Put it in shared/, next to this file, so it loads before
--   anything that asks for a size.
--
-- Why shared/
--   In 42.22 the rule is checked in each player's own game (the game's move
--   action is client code; see Rule.lua). shared/ still suits sizes: it is
--   plain data with no drawing, and it loads before client/, so every client
--   file can count on it.
-- ============================================================================

require "ZeDMultiSlot/Config"
require "ZeDMultiSlot/Grids"

ZMS = ZMS or {}
ZMS.Sizes = ZMS.Sizes or {}
local S = ZMS.Sizes

-- The hand-made table: fullType -> { w, h }. Filled by S.set (SizeTable.lua
-- and other mods). Kept on the module so a reload of this file keeps it.
S.table = S.table or {}
-- How many of one kind share a square: fullType -> count. Filled by S.setShare.
S.shareTable = S.shareTable or {}

--- Size one item type by hand (the 0.1 way: a block). w squares across, h down (each 1 to 8), in 0.1's
--- squares: 0.2 scales them to its finer squares (S.fine), so a 0.1 mod's sizes keep their meaning.
--- For a shape, use ZMS.Shapes.set.
function S.set(fullType, w, h)
    if type(fullType) ~= "string" then return end
    w = math.max(1, math.min(8, math.floor(tonumber(w) or 1)))
    h = math.max(1, math.min(8, math.floor(tonumber(h) or 1)))
    S.table[fullType] = { w, h }
    S.clearCache()
    if ZMS.Shapes and ZMS.Shapes.clearCache then ZMS.Shapes.clearCache() end
end

--- How many of this type share one square (1 = it never shares).
function S.setShare(fullType, count)
    if type(fullType) ~= "string" then return end
    S.shareTable[fullType] = math.max(1, math.floor(tonumber(count) or 1))
end

-- ----------------------------------------------------------------------------
-- A CACHE. Working a size out costs a handful of calls into the game's Java.
-- The grid asks for every item each time a bag is laid out, so the answer is
-- kept per item TYPE (every "Base.Hammer" is the same size). Bags are the one
-- exception: their size comes from their capacity, which is also per type.
-- ----------------------------------------------------------------------------
local cache = {}
function S.clearCache() cache = {} end

-- (pcall: a call into Java that fails on an odd item must never stop the
-- whole grid. pcall runs the function and returns false instead of crashing.)
local function try(fn, ...)
    local ok, v = pcall(fn, ...)
    if ok then return v end
    return nil
end

-- ----------------------------------------------------------------------------
-- 1. THINGS THAT HOLD THINGS. Grids.lua owns the rule that turns a capacity
--    into a grid; here we only ask it, so a bag inside a bag takes exactly
--    the squares it would have as a bag of its own.
-- ----------------------------------------------------------------------------
local function holderShape(item)
    if not instanceof(item, "InventoryContainer") then return nil end
    local cap = try(function() return item:getInventory():getCapacity() end)
    if not cap or cap <= 0 then return nil end
    return ZMS.Grids.fromCapacity(cap)
end

-- ----------------------------------------------------------------------------
-- 3. AUTOMATIC. The numbers below are design, not physics: they were picked so
--    a school bag holds a fair day's scavenging, a rifle lies along one side,
--    and a can is a can. Change them freely in your own copy.
-- ----------------------------------------------------------------------------
local function byWeight(wt)
    if wt <= 0.3 then return 1, 1 end
    if wt <= 1.0 then return 1, 2 end
    if wt <= 2.5 then return 2, 2 end
    if wt <= 5   then return 2, 3 end
    if wt <= 10  then return 3, 3 end
    if wt <= 15  then return 3, 4 end
    if wt <= 25  then return 4, 4 end
    return 4, 5            -- a generator, a corpse: only a trunk or the floor takes it
end

local function weaponShape(item, wt)
    -- Guns: two-handed ones (rifles, shotguns) are long; pistols are small.
    if try(item.isRanged, item) then
        if try(item.isTwoHandWeapon, item) then return 1, 4 end
        return 2, 1
    end
    -- Melee: how far it reaches is the best clue to how long it is.
    local reach = try(item.getMaxRange, item) or 1
    if try(item.isTwoHandWeapon, item) then
        if reach >= 1.6 then return 1, 5 end   -- spears
        if reach >= 1.3 then return 1, 4 end   -- long blades, long blunt
        return 1, 3                              -- axes, sledgehammers (the table makes some wider)
    end
    if reach >= 1.2 or wt > 1.5 then return 1, 3 end   -- machetes, bats held in one hand
    if wt > 0.6 then return 1, 2 end                    -- hammers, hand axes
    return 1, 1                                          -- knives, screwdrivers
end

local function clothingShape(wt)
    if wt <= 0.2 then return 1, 1 end    -- socks, a bandana
    if wt <= 0.5 then return 1, 2 end    -- gloves, a cap, a shirt rolled up
    if wt < 1.5  then return 2, 2 end    -- folded trousers, a jacket
    return 2, 3                           -- a heavy coat, armor
end

local function autoShape(item)
    -- (The game keeps weights as floats: a CD of "0.3" reads 0.30000001, which would
    -- tip it over the 0.3 line into 1 x 2. Taking a hair off first, 0.005, puts every
    -- weight on the side of the line it shows as in the game. Found in game, Nov 15.)
    local wt = (try(item.getActualWeight, item) or 0.5) - 0.005
    if instanceof(item, "HandWeapon") then return weaponShape(item, wt) end
    if instanceof(item, "Clothing") then return clothingShape(wt) end
    return byWeight(wt)
end

-- ----------------------------------------------------------------------------
-- 0.2: FINER SQUARES. A square is two thirds of 0.1's on each side, so a 0.1
-- size of n squares is about n x 1.5 now (1 stays 1: a small thing keeps one
-- square, its picture near 0.1's size). The numbers above stay in 0.1's squares
-- (they read better), and so does S.set from 0.1 callers: both are scaled here.
-- ----------------------------------------------------------------------------
function S.fine(n)
    n = math.max(1, math.floor(n or 1))
    if n == 1 then return 1 end
    return math.floor(n * 1.5)
end

--- A block for an item with no shape of its own (Shapes.lua's last rule), in 0.2's squares.
function S.autoBlock(item)
    local w, h = autoShape(item)
    return S.fine(w), S.fine(h)
end

--- The hand-made 0.1 size of a type (S.set), in 0.2's squares; nil when it has none.
function S.fromTable(ft)
    local t = S.table[ft]
    if not t then return nil end
    return S.fine(t[1]), S.fine(t[2])
end

--- The item's box in squares: w, h (before the player turns it). 0.2: the box
--- round its shape (Shapes.lua); a bag's own grid.
function S.of(item)
    if not item then return 1, 1 end
    if ZMS.Shapes and ZMS.Shapes.of then
        local m = ZMS.Shapes.of(item)
        return m.w, m.h
    end
    local ft = try(item.getFullType, item) or "?"
    local c = cache[ft]
    if c then return c[1], c[2] end
    local w, h = holderShape(item)
    if not w then
        w, h = S.fromTable(ft)
        if not w then w, h = S.autoBlock(item) end
    end
    cache[ft] = { w, h }
    return w, h
end

-- ----------------------------------------------------------------------------
-- SHARING A SQUARE. Thirty bullets in one square, not thirty squares.
-- ----------------------------------------------------------------------------
local AMMO_SHARE = 30
function S.shareCount(item)
    if not ZMS.Config.share() then return 1 end
    local ft = try(item.getFullType, item) or "?"
    local t = S.shareTable[ft]
    if t then return t end
    if instanceof(item, "InventoryContainer") or instanceof(item, "HandWeapon") or instanceof(item, "Clothing") then return 1 end
    if try(item.getDisplayCategory, item) == "Ammo" then return AMMO_SHARE end
    local wt = try(item.getActualWeight, item) or 1
    if wt <= 0.02 then return 50 end    -- nails, screws, paperclips
    if wt <= 0.05 then return 20 end    -- seeds, pills, thread
    return 1
end

-- ----------------------------------------------------------------------------
-- THINGS THAT TAKE NO SQUARES: worn, held in a hand, or hung on the belt.
-- The game lists them in your inventory; they are on you, not in it.
-- ----------------------------------------------------------------------------
function S.takesNoSpace(item, player)
    if not (item and player) then return false end
    if try(player.isEquipped, player, item) then return true end            -- worn or in a hand
    if try(player.isPrimaryHandItem, player, item) then return true end
    if try(player.isSecondaryHandItem, player, item) then return true end
    local slot = try(item.getAttachedSlot, item)
    if slot and slot > 0 then return true end                                -- on the belt
    return false
end

return S
