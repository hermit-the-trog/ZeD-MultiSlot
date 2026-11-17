-- ZeD-MultiSlot/42/media/lua/shared/ZeDMultiSlot/Cells.lua
-- ============================================================================
-- FROM ITEMS TO PIECES: what takes squares, and what shares them.
--
-- What this file is for
--   The game hands us items. The grid works in pieces (Pack.lua). This file
--   turns one into the other:
--     * a hammer is one piece, its own size;
--     * 30 bullets are ONE piece of one square (they share it), 31 are two;
--     * 5 cans of beans are 5 pieces (cans don't share a square);
--     * a worn jacket, the knife in your hand, the flashlight on your belt:
--       no piece at all. They go "aside": on you, not in the bag.
--
-- Each piece keeps its items, so the grid can draw a shared square with a
-- count "(30)" and a drag can carry every bullet in it.
-- ============================================================================

require "ZeDMultiSlot/Sizes"
require "ZeDMultiSlot/Shapes"

ZMS = ZMS or {}
ZMS.Cells = ZMS.Cells or {}
local Cells = ZMS.Cells
local Sizes = ZMS.Sizes

-- A Java list (ArrayList) or a Lua list, as a Lua list. The game's
-- ItemContainer:getItems() is a Java ArrayList: counted from 0, size() not #.
function Cells.toList(items)
    if type(items) == "table" then return items end
    local out = {}
    if items and items.size then
        for i = 0, items:size() - 1 do out[#out + 1] = items:get(i) end
    end
    return out
end

local function idOf(item)
    local ok, id = pcall(item.getID, item)
    return ok and tostring(id) or tostring(item)
end

--- items: a list of InventoryItem; player: whose; own: true for the player's
--- own inventory (only there do worn, held and belt things go aside).
--- Returns pieces, aside. Each piece: { key, rep, items, w, h, shape } (0.2: shape is the item's
--- shape, Shapes.lua; w, h its box).
function Cells.build(items, player, own)
    local pieces, aside = {}, {}
    local open = {}   -- fullType -> the sharing piece still filling up
    for _, item in ipairs(Cells.toList(items)) do
        if own and Sizes.takesNoSpace(item, player) then
            aside[#aside + 1] = { key = "a" .. idOf(item), rep = item, items = { item }, w = 1, h = 1 }
        else
            local n = Sizes.shareCount(item)
            local ft = n > 1 and item:getFullType() or nil
            local p = ft and open[ft]
            if p and #p.items < n then
                p.items[#p.items + 1] = item
            else
                local m = ZMS.Shapes.pieceShape(item)
                -- the key is the first item's id: the memory of where the player put it
                p = { key = "i" .. idOf(item), rep = item, items = { item }, w = m.w, h = m.h, shape = m }
                pieces[#pieces + 1] = p
                if ft then open[ft] = p end
            end
        end
    end
    return pieces, aside
end

return Cells
