-- ZeD-MultiSlot/42/media/lua/shared/ZeDMultiSlot/Rule.lua
-- ============================================================================
-- THE RULE: with Space counts on, a thing goes into a container only if it
-- fits the squares (and the weight, which the game checks as always).
--
-- What this file is for
--   This is the add-on's new game rule, and the one place it is enforced.
--   It hooks the game itself, not ZeD: every move of an item from one
--   container to another in Project Zomboid is an ISInventoryTransferAction
--   (a "timed action": the little progress bar over your head). Before the
--   game starts or continues one, it asks the action isValid(). We wrap that
--   question: the game's own answer first, then ours.
--
--   Where it runs: in 42.22 the game's ISInventoryTransferAction is client code
--   (media/lua/client/TimedActions), so the hook runs in each player's own
--   game, single player and multiplayer alike. The rule itself (R.check) is in
--   shared/ so anything, client or server, can ask it; if a later game version
--   moves the transfer action to shared code, the same hook will run on the
--   server too with no change here.
--
--   ZeD learns the rule too (client/ZeDMultiSlot/Actions.lua registers it with
--   ZeD.ItemRules), but only to show the reason BEFORE a move is tried: the red
--   ghost and "No room for ...". The enforcement is here.
--
-- How to hook a game function yourself (the pattern used below)
--   1. Make sure it exists when you wrap it: wrap it on OnGameBoot, when every
--      file of the game and of every mod has loaded. (Requiring a client file
--      from shared code would load it out of order, so this file doesn't.)
--   2. Keep the original:          local original = ISSomething.method
--   3. Replace it with a function that calls the original and adds to it.
--   4. Guard against wrapping twice (a reload runs your file again).
--   Never copy the game's function body into yours: when the game updates,
--   your copy goes stale. Calling the original keeps you in step with it.
-- ============================================================================

require "ZeDMultiSlot/Config"
require "ZeDMultiSlot/Grids"
require "ZeDMultiSlot/Cells"
require "ZeDMultiSlot/Pack"

ZMS = ZMS or {}
ZMS.Rule = ZMS.Rule or {}
local R = ZMS.Rule
local C, G, Cells, Pack = ZMS.Config, ZMS.Grids, ZMS.Cells, ZMS.Pack

-- ----------------------------------------------------------------------------
-- Words. getText reads the add-on's media/lua/shared/Translate/<language>/UI.json;
-- %1, %2 in the text are filled from the extra arguments.
-- ----------------------------------------------------------------------------
local function nameOfItem(item)
    local ok, n = pcall(item.getName, item)
    return ok and n or "?"
end

local function nameOfContainer(inv, player)
    if player and inv == player:getInventory() then return getText("UI_ZMS_Pockets") end
    local ok, holder = pcall(inv.getContainingItem, inv)
    if ok and holder then return nameOfItem(holder) end
    local okT, t = pcall(inv.getType, inv)
    local key = "IGUI_ContainerTitle_" .. tostring(okT and t or "")
    local okW, word = pcall(getTextOrNull, key)
    return (okW and word) or getText("UI_ZMS_Container")
end

-- ----------------------------------------------------------------------------
-- A SHORT MEMORY. The game may ask isValid() every tick while an item moves.
-- Packing a bag is cheap, but not free, so the last answer for the same item,
-- the same container and the same number of things in it is kept half a second.
-- ----------------------------------------------------------------------------
local memo = { key = nil, at = 0, ok = true, why = nil }

local function memoKey(item, dest)
    local okN, n = pcall(function() return dest:getItems():size() end)
    local okI, id = pcall(item.getID, item)
    return tostring(dest) .. ":" .. tostring(okN and n or "?") .. ":" .. tostring(okI and id or item)
end

--- May `item` go into `dest`? Returns ok, reason (reason: words for the player).
function R.check(item, dest, player)
    if not (item and dest) then return true end
    if not C.spaceCounts() then return true end                -- Sizes shown: weight alone decides
    local cols, rows, limited = G.forContainer(dest, player)
    if not limited then return true end                          -- the floor never refuses

    local k = memoKey(item, dest)
    local now = getTimestampMs()
    if memo.key == k and now - memo.at < 500 then return memo.ok, memo.why end

    local ok, why = true, nil
    local own = player ~= nil and dest == player:getInventory()

    -- Bags in bags (a world setting). "Not allowed" means a bag never goes
    -- into another bag or your pockets; worn on your back or in your hands is fine.
    if instanceof(item, "InventoryContainer") and not C.bagsInBags() then
        local okH, holder = pcall(dest.getContainingItem, dest)
        if own or (okH and holder) then ok, why = false, getText("UI_ZMS_NoBagsInBags") end
    end

    if ok then
        -- Everything already in there, plus the newcomer: could it all fit?
        local list = {}
        for _, it in ipairs(Cells.toList(dest:getItems())) do
            if it ~= item then list[#list + 1] = it end
        end
        local before = Cells.build(list, player, own)
        list[#list + 1] = item
        local pieces = Cells.build(list, player, own)
        if not Pack.fitsAll(pieces, cols, rows) then
            ok = false
            if not Pack.fitsAll(before, cols, rows) then
                why = getText("UI_ZMS_OverflowFirst", nameOfContainer(dest, player))   -- it was already too full
            else
                local w, h = ZMS.Sizes.of(item)
                why = getText("UI_ZMS_NoRoom", nameOfItem(item), nameOfContainer(dest, player), tostring(w), tostring(h))
            end
        end
    end

    memo.key, memo.at, memo.ok, memo.why = k, now, ok, why
    return ok, why
end

-- ----------------------------------------------------------------------------
-- PASSING THROUGH. The game moves an item into your inventory on its way to
-- your hands, your body or your mouth: equip a rifle from your bag and the game
-- first moves it to your inventory, then equips it. Pockets that are full
-- must not stop that, because the rifle ends up in your hands (no squares).
-- So: if a later action in the player's queue uses this same item, it is
-- passing through, and the rule lets it by.
-- ----------------------------------------------------------------------------
local function passingThrough(action)
    local okQ, q = pcall(ISTimedActionQueue.getTimedActionQueue, action.character)
    if not (okQ and q and q.queue) then return false end
    local seen = false
    for _, a in ipairs(q.queue) do
        if a == action then
            seen = true
        elseif seen and a.Type ~= "ISInventoryTransferAction" then
            if a.item == action.item or a.clothing == action.item or a.weapon == action.item or a.book == action.item then return true end
        end
    end
    return false
end

-- ----------------------------------------------------------------------------
-- TELLING THE PLAYER. Over the character's head, in the game's own red
-- "halo" text (ZeD turns those into its own bubble when its option is on).
-- Once per item and reason per two seconds: isValid can be asked every tick.
-- Only on the player's own game: a server has no screen.
-- ----------------------------------------------------------------------------
local told = { key = nil, at = 0 }
function R.tell(player, why, item)
    if not (player and why) or isServer() then return end
    local k = tostring(item) .. why
    local now = getTimestampMs()
    if told.key == k and now - told.at < 2000 then return end
    told.key, told.at = k, now
    pcall(function() HaloTextHelper.addBadText(player, why) end)
end

-- ----------------------------------------------------------------------------
-- THE HOOK. Wrap ISInventoryTransferAction:isValid once.
-- ----------------------------------------------------------------------------
function R.install()
    local A = ISInventoryTransferAction
    if not A or A._zmsWrapped then return end
    A._zmsWrapped = true
    local original = A.isValid
    function A:isValid(...)
        if not original(self, ...) then return false end         -- the game said no: nothing to add
        if passingThrough(self) then return true end
        local ok, why = R.check(self.item, self.destContainer, self.character)
        if not ok then R.tell(self.character, why, self.item) end
        return ok
    end
end

Events.OnGameBoot.Add(R.install)             -- once everything has loaded (R.install does nothing where the action doesn't exist)
if Events.OnServerStarted then Events.OnServerStarted.Add(R.install) end   -- (a server, should a game version run the action there)

return R
