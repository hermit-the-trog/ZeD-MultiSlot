-- ZeD-MultiSlot/42/media/lua/shared/ZeDMultiSlot/Shapes.lua
-- ============================================================================
-- WHAT SHAPE IS AN ITEM? (0.2: shaped items, the director's approved design, Nov 16 2026)
--
-- What this file is for
--   In 0.1 every item was a block of squares. In 0.2 an item takes a simple
--   shape: straight runs of squares, upright or lying flat, never diagonal and
--   never traced from its picture. An axe is a head and a handle; a rifle is a
--   long barrel over a short stock. The game's own picture sits in the shape's
--   first square (the top row, leftmost). docs/ideas/shaped_items has the
--   pictures the director approved.
--
-- The six families (each pattern is written row by row: X a square, . a hole)
--   Straight      knife 2, crowbar or pipe 4, bat 5, spear 7 (one column)
--   Head on one side  hatchet  XX/XX/X./X.          axe  XXX/XXX/X../X../X../X..
--   T             hammer  XXX/.X./.X./.X.     sledgehammer  XXX/XXX/.X./.X./.X./.X./.X.
--                 pickaxe  XXXXX/..X../..X../..X../..X../..X..
--   Long gun      short shotgun  XXXXX/XXX..   rifle  XXXXXX/XXX...   long rifle  XXXXXXX/XXX....
--   Pistol        pistol  XX/X.                revolver  XXX/X..
--   Block         a rectangle sized by weight, as in 0.1, for everything else
--   tests/shapes_test.lua checks every pattern above letter for letter: the
--   director's shapes are locked, and a change to one fails the test.
--
-- The order a shape is decided in (S.of):
--   1. A bag, or anything else that holds things: its own grid's rectangle.
--   2. The hand-made list: S.set("Base.Axe", "XXX/XXX/X../X../X../X..") wins
--      over everything after it (SizeTable.lua has the list). ZMS.Sizes.set
--      (the 0.1 way, a block) still works, below the shapes.
--   3. Automatic: melee weapons by the game's weapon type, guns by how they are
--      held, everything else a block by weight (Sizes.lua).
--
-- How to shape your own mod's items (put it in shared/, after this add-on loads)
--       if ZMS and ZMS.Shapes then
--           ZMS.Shapes.set("MyMod.BattleAxe", "XXX/XXX/X../X../X../X..")
--           ZMS.Shapes.set("MyMod.Dagger", ZMS.Shapes.FAMILIES.knife)
--       end
--   Your items fall into the families on their own if you do nothing.
-- ============================================================================

require "ZeDMultiSlot/Config"
require "ZeDMultiSlot/Grids"
require "ZeDMultiSlot/Pack"
require "ZeDMultiSlot/Sizes"

ZMS = ZMS or {}
ZMS.Shapes = ZMS.Shapes or {}
local S = ZMS.Shapes
local P = ZMS.Pack

-- A straight run of n squares, upright
function S.straight(n)
    local t = {}
    for i = 1, n do t[i] = "X" end
    return table.concat(t, "/")
end

-- The approved patterns (the director's, Nov 16 2026: locked; see the test)
S.FAMILIES = {
    knife = S.straight(2), crowbar = S.straight(4), bat = S.straight(5), spear = S.straight(7),
    hatchet = "XX/XX/X./X.",
    axe = "XXX/XXX/X../X../X../X..",
    hammer = "XXX/.X./.X./.X.",
    sledgehammer = "XXX/XXX/.X./.X./.X./.X./.X.",
    pickaxe = "XXXXX/..X../..X../..X../..X../..X..",
    shotgun = "XXXXX/XXX..",
    rifle = "XXXXXX/XXX...",
    longrifle = "XXXXXXX/XXX....",
    pistol = "XX/X.",
    revolver = "XXX/X..",
}
local F = S.FAMILIES

-- The hand-made list: fullType -> the shape's words. Filled by S.set (SizeTable.lua
-- and other mods). Kept on the module so a reload of this file keeps it.
S.table = S.table or {}

local cache = {}
function S.clearCache() cache = {} end

--- Shape one item type by hand: its pattern, row by row ("XX/X."). A pattern
--- with no square is ignored.
function S.set(fullType, words)
    if type(fullType) ~= "string" or not P.mask(words) then return end
    S.table[fullType] = words
    S.clearCache()
end

local function try(fn, ...)
    local ok, v = pcall(fn, ...)
    if ok then return v end
    return nil
end

-- ----------------------------------------------------------------------------
-- AUTOMATIC SHAPES FOR WEAPONS
-- ----------------------------------------------------------------------------
-- Does the weapon have the game's weapon type (category) cat: "Axe", "Blunt",
-- "SmallBlunt", "LongBlade", "SmallBlade", "Spear"?
local function hasCat(item, cat)
    local list = try(item.getCategories, item)
    if list == nil then
        local si = try(item.getScriptItem, item)
        list = si and try(si.getCategories, si)
    end
    if list == nil then return false end
    if type(list) == "table" then
        for _, c in ipairs(list) do if c == cat then return true end end
        return false
    end
    return try(list.contains, list, cat) == true
end
S._hasCat = hasCat

-- the item's type and name in small letters, for the few words the rule looks for
local function words(item)
    local t = tostring(try(item.getType, item) or "") .. " " .. tostring(try(item.getName, item) or "")
    return string.lower(t)
end

local function has(s, w) return string.find(s, w, 1, true) ~= nil end

-- A straight run as long as the weapon: reach and weight set the length
local function straightFor(item, wt, two)
    if hasCat(item, "Spear") then return F.spear end
    local reach = try(item.getMaxRange, item) or 1
    if two then
        if reach >= 1.6 then return F.spear end   -- (a long two-hander: a pole)
        return F.bat                                -- (bats, long blades held in two hands)
    end
    if hasCat(item, "SmallBlade") and reach < 1.2 and wt <= 1.0 then return F.knife end
    if reach >= 1.2 or wt > 1.5 then return F.crowbar end   -- (machetes, pipes, crowbars)
    if wt > 0.6 then return S.straight(3) end
    return F.knife
end

local function gunShape(item, wt, two, w)
    if not two then
        if has(w, "revolver") or has(w, "magnum") or wt > 1.2 then return F.revolver end
        return F.pistol
    end
    if has(w, "sawed") or has(w, "sawn") or has(w, "sawedoff") then return F.shotgun end
    local range = try(item.getMaxRange, item) or 0
    if range >= 25 or wt > 4.5 then return F.longrifle end
    return F.rifle
end

local function weaponShape(item, wt)
    local two = try(item.isTwoHandWeapon, item) == true
    local w = words(item)
    if try(item.isRanged, item) then return gunShape(item, wt, two, w) end
    if hasCat(item, "Axe") then
        if has(w, "pick") then return F.pickaxe end
        if two then return F.axe end
        return F.hatchet
    end
    if hasCat(item, "Blunt") or hasCat(item, "SmallBlunt") then
        if has(w, "sledge") then return F.sledgehammer end
        if has(w, "pickaxe") or has(w, "pick axe") then return F.pickaxe end
        if has(w, "hammer") or has(w, "mallet") then
            if two and wt >= 4 then return F.sledgehammer end
            return F.hammer
        end
    end
    return straightFor(item, wt, two)
end

-- ----------------------------------------------------------------------------
-- THE SHAPE
-- ----------------------------------------------------------------------------
--- The item's shape (Pack.lua's shape table: w, h, has, n, str), as it lies
--- before the player turns it.
function S.of(item)
    if not item then return P.block(1, 1) end
    local ft = try(item.getFullType, item) or "?"
    local c = cache[ft]
    if c then return c end
    local m
    -- 1. things that hold things: their own grid's rectangle
    if instanceof(item, "InventoryContainer") then
        local cap = try(function() return item:getInventory():getCapacity() end)
        if cap and cap > 0 then m = P.block(ZMS.Grids.fromCapacity(cap)) end
    end
    -- 2. the hand-made list, then the 0.1 way (ZMS.Sizes.set: a block)
    if not m and S.table[ft] then m = P.mask(S.table[ft]) end
    if not m then
        local w, h = ZMS.Sizes.fromTable(ft)
        if w then m = P.block(w, h) end
    end
    -- 3. automatic
    if not m then
        local wt = (try(item.getActualWeight, item) or 0.5) - 0.005
        if instanceof(item, "HandWeapon") then m = P.mask(weaponShape(item, wt)) end
        if not m then m = P.block(ZMS.Sizes.autoBlock(item)) end
    end
    cache[ft] = m
    return m
end

--- The shape a piece of this item takes in the grid: its shape with ZeD-GUI's
--- hook version 2, else its box as a block (an older ZeD-GUI draws blocks only;
--- the add-on never breaks on it, Config.masks).
function S.pieceShape(item)
    local m = S.of(item)
    if ZMS.Config.masks() then return m end
    return P.block(m.w, m.h)
end

return S
