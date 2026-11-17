-- ZeD-MultiSlot/42/media/lua/client/ZeDMultiSlot/Actions.lua
-- ============================================================================
-- THE NEW ACTIONS: Turn and Arrange, and the rule handed to ZeD.
--
-- What this file is for
--   ZeD's rule for its own work: every action can be done three ways, by
--   mouse and keyboard, by controller, and from the item's menu. Here is how
--   an add-on gets each of them without touching ZeD's code:
--
--   * THE MENU: the game's own event OnFillInventoryObjectContextMenu. Every
--     mod that adds to an item's right-click menu uses it, and ZeD reads that
--     same menu into its own (the strip or the list, and the controller's X).
--     So one event gives a menu entry to the mouse AND the controller.
--   * A BUTTON on the container's band (Take all, Transfer all...):
--     ZeD.ContainerControls.addProvider. ZeD draws it, and the controller
--     reaches it with the D-pad like every band button.
--   * WHILE DRAGGING: R or the mouse wheel, and on a controller A while X is
--     held. ZeD catches those and calls the provider's turn() (Layout.lua).
--
--   And the rule: ZeD.ItemRules.register lets ZeD ask our rule before it
--   moves anything, so it can show the reason instead of trying and failing.
-- ============================================================================

require "ZeDMultiSlot/Config"
require "ZeDMultiSlot/Rule"
require "ZeDMultiSlot/Layout"

ZMS = ZMS or {}
ZMS.Actions = ZMS.Actions or {}
local A = ZMS.Actions
local C, L, Rule = ZMS.Config, ZMS.Layout, ZMS.Rule

local function keyOf(inv, player)
    local IR = ZeD and ZeD.InventoryRenderer
    if not (IR and IR.containerKey and inv) then return nil end
    return IR.containerKey(inv, player)
end

local function dirty(inv)
    if ZeD and ZeD.GridLayout and ZeD.GridLayout.dirty then ZeD.GridLayout.dirty(inv) end
end

-- ----------------------------------------------------------------------------
-- ARRANGE: forget where things were put and pack the container tight,
-- biggest things first. Layout.lua does the packing on the next layout.
-- ----------------------------------------------------------------------------
function A.arrange(inv, player)
    local key = keyOf(inv, player)
    if not key then return end
    L.arrangeNext[key] = true
    dirty(inv)
    pcall(function() ZeD.uiSound("UISelectListItem") end)
end

-- ----------------------------------------------------------------------------
-- TURN: the remembered spot of the item's piece turns a quarter clockwise. If
-- it no longer fits there turned, the next layout finds it the first gap. A
-- shape that looks the same half way round (a block, a straight run) comes
-- back after two turns (ZMS.Pack.period).
-- ----------------------------------------------------------------------------
function A.turn(item, player)
    local inv = item and item:getContainer()
    local key = keyOf(inv, player)
    local last = key and L.last[key]
    local piece = last and last.pieceOf[item]
    if not piece then return end
    local memory = L.memory(player, key)
    local m = memory[piece.key] or { x = 0, y = 0 }
    local per = ZMS.Pack.period(ZMS.Pack.base(piece))
    local r = ZMS.Pack.turnOf(m) + 1
    r = r - math.floor(r / per) * per
    memory[piece.key] = { x = m.x, y = m.y, r = (r ~= 0) and r or nil }
    dirty(inv)
end

-- ----------------------------------------------------------------------------
-- THE MENU. items is the game's list for the menu: each entry is an item, or
-- a table { items = { ... } } for a stack (the first is the stack's own item,
-- repeated). We act on the first real item.
-- ----------------------------------------------------------------------------
local function firstItem(items)
    local e = items and items[1]
    if type(e) == "table" and e.items then e = e.items[1] end
    return e
end

local function onMenu(playerNum, context, items)
    if not ZMS.Options.sizesOn() then return end
    local player = getSpecificPlayer(playerNum)
    local item = firstItem(items)
    if not (player and item and instanceof(item, "InventoryItem")) then return end
    local inv = item:getContainer()
    local key = keyOf(inv, player)
    -- only for a container shown as a grid (in the list view sizes mean nothing)
    if not (key and ZeD.InventoryRenderer.isGridKey(key, player)) then return end
    -- (Turn only for a shape that changes when turned: not a 1 x 1 or a square block)
    if ZMS.Pack.period(ZMS.Shapes.pieceShape(item)) > 1 then context:addOption(getText("UI_ZMS_Turn"), item, A.turn, player) end
    context:addOption(getText("UI_ZMS_Arrange"), inv, A.arrange, player)
end
Events.OnFillInventoryObjectContextMenu.Add(onMenu)

-- ----------------------------------------------------------------------------
-- THE BAND BUTTON: "Arrange", for a container shown as a grid.
-- The provider is called when ZeD rebuilds the band (inside pcall: a mistake
-- here costs the button, never the band). It returns a list of buttons.
-- ----------------------------------------------------------------------------
local function bandButtons(side, content, inv, other)
    if not (inv and content and content._playerObj and ZMS.Options.sizesOn()) then return nil end
    local player = content._playerObj
    local key = keyOf(inv, player)
    if not (key and ZeD.InventoryRenderer.isGridKey(key, player)) then return nil end
    return { {
        id = "zms:arrange",
        label = getText("UI_ZMS_Arrange"),
        enabled = true,
        help = getText("UI_ZMS_ArrangeHelp"),
        run = function() A.arrange(inv, player) end,
    } }
end

-- ----------------------------------------------------------------------------
-- HANDING ZeD THE RULE and the button, once ZeD is loaded (guarded: an older
-- ZeD without the hooks simply gets neither).
-- ----------------------------------------------------------------------------
function A.register()
    if A._done then return end
    A._done = true
    if ZeD and ZeD.ItemRules and ZeD.ItemRules.register then
        -- dest is nil when a thing is dropped on the ground from a list (Rule.check lets that go).
        -- ZeD counts only an explicit false as a refusal, and shows its reason in a notice.
        ZeD.ItemRules.register(C.MOD_ID, {
            canPut = function(item, dest, player, src) return Rule.check(item, dest, player) end,
        })
    end
    if ZeD and ZeD.ContainerControls and ZeD.ContainerControls.addProvider then
        ZeD.ContainerControls.addProvider(C.MOD_ID, bandButtons)
    end
end
Events.OnGameBoot.Add(A.register)

-- ----------------------------------------------------------------------------
-- OVERFLOW TO THE FLOOR (a world setting; the default holds it in Overflow).
-- Once a game minute, each local player's own inventory and worn bags are
-- packed tight; what doesn't fit is dropped with the game's own Drop, the
-- same action as the menu's Drop. Never twice for the same item.
-- ----------------------------------------------------------------------------
local dropping = {}   -- item id -> when its drop was asked for

local function overflowOf(inv, player, own)
    local cols, rows, limited = ZMS.Grids.forContainer(inv, player)
    if not limited then return {} end
    local pieces = ZMS.Cells.build(inv:getItems(), player, own)
    local res = ZMS.Pack.place(pieces, { cols = cols, rows = rows, arrange = true, turnFit = true })
    local out = {}
    for _, p in ipairs(res.over) do for _, it in ipairs(p.items) do out[#out + 1] = it end end
    return out
end

local function dropOverflow()
    if not (C.spaceCounts() and C.dropOverflow()) then return end
    for n = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(n)
        if player and not player:isDead() then
            local invs = { { player:getInventory(), true } }
            local worn = player:getWornItems()
            for i = 0, (worn and worn:size() or 0) - 1 do
                local it = worn:get(i):getItem()
                if it and instanceof(it, "InventoryContainer") then invs[#invs + 1] = { it:getInventory(), false } end
            end
            local toDrop = {}
            for _, e in ipairs(invs) do
                for _, it in ipairs(overflowOf(e[1], player, e[2])) do
                    local id = it:getID()
                    if not dropping[id] then dropping[id] = getTimestampMs(); toDrop[#toDrop + 1] = it end
                end
            end
            if #toDrop > 0 then pcall(ISInventoryPaneContextMenu.onDropItems, toDrop, n) end
        end
    end
    -- forget a drop after two minutes: done by then, or refused (then it may be tried again)
    local now = getTimestampMs()
    for id, at in pairs(dropping) do
        if now - at > 120000 then dropping[id] = nil end
    end
end
Events.EveryOneMinute.Add(dropOverflow)

return A
