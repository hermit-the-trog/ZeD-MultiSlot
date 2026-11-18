-- ZeD-MultiSlot/42/media/lua/shared/ZeDMultiSlot/Grids.lua
-- ============================================================================
-- HOW MANY SQUARES DOES A CONTAINER HAVE?
--
-- What this file is for
--   With Space counts on, every container has a fixed grid. This file answers
--   "how many squares across and down" for any container the game has: your
--   pockets, a bag, a shelf, a car trunk, the floor.
--
-- The rules
--   * Your own inventory (no bag): the Pockets world setting, 6 x 5 by default.
--   * The floor: no limit. Dropping must always work.
--   * Everything else: from its capacity, the same number the game uses for
--     weight (with the Organized or Disorganized trait already counted, so
--     those traits give or take squares just as they give or take weight).
--     Squares = capacity x the Bag room setting (5.6 at Standard), laid out
--     as close to square as we can, never more than MAX_COLS across.
--
-- How to change it in your own mod
--   Replace ZMS.Grids.forContainer after this file loads:
--       local base = ZMS.Grids.forContainer
--       ZMS.Grids.forContainer = function(inv, player)
--           if inv:getType() == "fridge" then return 6, 8 end   -- every fridge 6 x 8
--           return base(inv, player)
--       end
--   Wrapping a function this way ("keep the old one, call it for everything
--   you don't handle") is how you hook almost anything in Project Zomboid.
-- ============================================================================

require "ZeDMultiSlot/Config"

ZMS = ZMS or {}
ZMS.Grids = ZMS.Grids or {}
local G = ZMS.Grids

G.MAX_COLS = 8           -- the widest grid; a bigger container grows down. (Nov 18 2026, the director: "taller grids", so a
                         -- big bag keeps four-fifths squares in a window rather than shrinking them to fit; 0.2.0-beta1 had 15)
G.UNLIMITED = 1000       -- rows for a container with no limit (the floor)

--- A grid for a capacity: cols, rows.
function G.fromCapacity(cap)
    local n = math.max(1, math.floor(cap * ZMS.Config.squaresPerCapacity() + 0.5))
    local cols = math.max(2, math.min(G.MAX_COLS, math.ceil(math.sqrt(n))))
    local rows = math.max(1, math.ceil(n / cols))
    return cols, rows
end

local function isFloor(inv)
    local ok, t = pcall(function() return inv:getType() end)
    return ok and t == "floor"
end

--- The grid of a container for this player: cols, rows, limited.
--- limited = false: no limit (the floor), rows is then G.UNLIMITED.
function G.forContainer(inv, player)
    if not inv then return 1, 1, true end
    if isFloor(inv) then return G.MAX_COLS, G.UNLIMITED, false end
    if player and inv == player:getInventory() then
        local c, r = ZMS.Config.pockets()
        return c, r, true
    end
    -- (pcall returns ok, value; on a failure value is the error words, which the
    -- type check below throws away)
    local cap
    if player then
        local ok, v = pcall(function() return inv:getEffectiveCapacity(player) end)
        if ok then cap = v end
    end
    if type(cap) ~= "number" then
        local ok, v = pcall(function() return inv:getCapacity() end)
        if ok then cap = v end
    end
    if type(cap) ~= "number" or cap <= 0 then return G.MAX_COLS, G.UNLIMITED, false end
    local c, r = G.fromCapacity(cap)
    return c, r, true
end

return G
