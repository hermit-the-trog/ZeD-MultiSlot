-- ZeD-MultiSlot/tests/qa/zedqa_multislot.lua  (Nov 15 2026): ZeD Multi-Slot in game. grep "ZEDQA zms".
-- Run by ZeD-UI's QA runner (tests/qa/multislot.txt) on a staged copy of the ZeD-QA save, with a ZeD that has the
-- add-on hooks (branch addon-hooks) and this add-on active:
--   pwsh -File <ZeD-UI>\ZeDUI\tools\qa\stage_branch_run.ps1 -ZedDir <the addon-hooks worktree>
--        -ExtraMod "$env:USERPROFILE\Zomboid\ZeD-MultiSlot" -ExtraId ZeDMultiSlot
--        -Manifest "$env:USERPROFILE\Zomboid\ZeD-MultiSlot\tests\qa\multislot.txt" -Report multislot
-- What it checks (PASS / FAIL lines) and shows (Screenshots/zqa_zms_*.png):
--   1 the add-on is on: its provider is ZeD's active grid layout, its rule and options group are with ZeD
--   2 sizes: a rifle 1 x 4, an axe 2 x 4, shotgun shells sharing a square
--   3 Sizes shown: the inventory as a grid with sized items (shot 1)
--   4 Space counts: the pockets' fixed 4 x 3 grid, worn things aside, the rest in Overflow (shot 2)
--   5 the rule in the game's own move: a rifle into a roomy bag moves; an axe into a full bag is refused
--   6 the controller's place mode on a cell: start, a square right, A turns, let go places (shot 3 while held)
--   7 ZeD setup in the pause menu's Options, scrolled to the add-on's group (shot 4)
-- Everything given carries ZeDQA_spawned and is taken away at the end; the world settings and the grid choice are
-- put back. The run is on a staged copy of the save, so nothing here lasts anyway.
local function say(s) print("ZEDQA zms " .. tostring(s)) end
local fails = 0
local function check(ok, what, extra)
    if not ok then fails = fails + 1 end
    say((ok and "PASS " or "FAIL ") .. what .. (extra ~= nil and (" | " .. tostring(extra)) or ""))
end
local function shot(n) pcall(function() getCore():TakeFullScreenshot("zqa_zms_" .. n .. ".png") end); say("shot zqa_zms_" .. n) end

local p = getPlayer()
local pn = p:getPlayerNum()
local GL, IR = ZeD and ZeD.GridLayout, ZeD and ZeD.InventoryRenderer
if not (ZMS and ZMS.Layout and GL and IR) then
    say("ERR the add-on or ZeD's grid hook is not loaded (ZMS " .. tostring(ZMS ~= nil) .. ", GridLayout " .. tostring(GL ~= nil) .. ")")
    say("DONE"); return
end
local Focus = ZeD.Input and ZeD.Input.Focus
local Det = ZeD.Input and ZeD.Input.Detector
local inv = p:getInventory()
local L = { items = {} }
local was = { grid = IR.isGridKey("player", p), rule = SandboxVars.ZeDMultiSlot and SandboxVars.ZeDMultiSlot.Rule }
SandboxVars.ZeDMultiSlot = SandboxVars.ZeDMultiSlot or {}
local SV = SandboxVars.ZeDMultiSlot

local function mark(it) if it then it:getModData().ZeDQA_spawned = true; L.items[#L.items + 1] = it end; return it end
local function give(ft, into)
    if not getScriptManager():FindItem(ft) then say("ERR no item type " .. ft); return nil end
    return mark((into or inv):AddItem(ft))
end
local function cw() return ZeD_CharacterWindow.getWindow() end
local function relayout() GL.dirty(nil); pcall(IR.dirtyModels) end
local function tab(id)
    local w = cw(); local strip = w and w._tabStripPanel
    for _, z in ipairs(strip and strip._hitZones or {}) do
        if z.id == "tab:" .. id then if w._activeTab ~= id then strip:onMouseDown(z.x + 2, z.y + 2) end; return true end
    end
end
local function layoutNow() local c = cw() and cw()._mainContent; return c and GL.layoutOf(c, inv) end
local function cellsOf()
    local last = ZMS.Layout.last.player
    local n, over = 0, 0
    if last then for _ in pairs(last.pieceOf) do n = n + 1 end end
    return n, last
end

local steps, T = {}, 0
local function at(n, fn) T = T + n; steps[#steps + 1] = { n = T, fn = fn } end

local R = {}   -- the things the steps share

-- 1. on, and plugged in
at(2, function()
    if not (cw() and cw():isVisible()) then ZeD_CharacterWindow.toggleBothPaired(pn) end
    SV.Rule = 1
    check(GL.active() ~= nil, "a grid layout provider is active", "VERSION " .. tostring(GL.VERSION))
    check(ZeD.ItemRules and ZeD.ItemRules.any and ZeD.ItemRules.any() or false, "a rule is registered with ZeD.ItemRules")
    local found = false
    for _, g in ipairs(ZeD.Options and ZeD.Options.groups or {}) do if g.owner == "ZeDMultiSlot" then found = true end end
    check(found, "the options group is with ZeD.Options")
end)
at(15, function() tab("loot"); IR.setGridKey("player", true, p) end)

-- 2. sizes
at(10, function()
    R.rifle = give("Base.HuntingRifle")
    R.axe = give("Base.Axe")
    R.hammer = give("Base.Hammer")
    R.crowbar = give("Base.Crowbar")
    R.kit = give("Base.FirstAidKit")
    R.bottle = give("Base.WaterBottle")
    for _ = 1, 4 do give("Base.TinnedBeans") end
    for _ = 1, 40 do give("Base.ShotgunShells") end
    R.bag = give("Base.Bag_Schoolbag")
    local S = ZMS.Sizes
    if R.rifle then local w, h = S.of(R.rifle); check(w == 1 and h == 4, "rifle is 1 x 4", w .. "x" .. h) end
    if R.axe then local w, h = S.of(R.axe); check(w == 2 and h == 4, "axe is 2 x 4 (the table)", w .. "x" .. h) end
    local shells = inv:getFirstTypeRecurse("Base.ShotgunShells")
    if shells then check(S.shareCount(shells) == 30, "shotgun shells share a square 30 to one", S.shareCount(shells)) end
    if R.bag then
        local w, h = S.of(R.bag)
        local cap = R.bag:getInventory():getCapacity()
        say("school bag: capacity " .. cap .. ", its footprint " .. w .. "x" .. h)
    end
    relayout()
end)

-- 3. Sizes shown
at(60, function()
    local n, last = cellsOf()
    check(last ~= nil and n > 0, "Sizes shown: the add-on laid the inventory out", n .. " items in cells, " .. tostring(last and last.cols) .. " across")
    if R.rifle and last then
        local pc = last.pieceOf[R.rifle]
        check(pc ~= nil and pc.w * pc.h == 4, "the rifle's cell spans 4 squares")
    end
    local Lz = layoutNow()
    say("ZeD's layout of the column: " .. tostring(Lz ~= nil) .. (Lz and (" flat " .. tostring(Lz.flat) .. " cols " .. tostring(Lz.cols)) or ""))
    pcall(function() Mouse.setXY(getCore():getScreenWidth() - 4, getCore():getScreenHeight() - 4) end)
end)
at(10, function() shot("1_sizes_shown") end)

-- 4. Space counts
at(10, function() SV.Rule = 2; relayout() end)
at(60, function()
    local last = ZMS.Layout.last.player
    check(last and last.limited and last.cols == 4 and last.rows == 3, "Space counts: the pockets are 4 x 3", last and (last.cols .. "x" .. last.rows))
    local ok, why = ZMS.Rule.check(R.hammer or R.rifle, inv, p)
    say("the rule on one more thing into the full pockets: " .. tostring(ok) .. " | " .. tostring(why))
end)
at(10, function() shot("2_space_counts") end)

-- 5. the rule in the game's own move: wear the bag, a rifle in (fits), fill it, an axe in (refused)
at(10, function()
    if not R.bag then say("ERR no school bag"); return end
    local loc = R.bag:canBeEquipped()
    pcall(function() p:setWornItem(loc, R.bag) end)
    R.bagInv = R.bag:getInventory()
    local c, r = ZMS.Grids.forContainer(R.bagInv, p)
    say("the school bag worn on " .. tostring(loc) .. ": its grid " .. c .. "x" .. r)
    IR.setGridKey(IR.containerKey(R.bagInv, p), true, p)
    if R.rifle then ISTimedActionQueue.add(ISInventoryTransferAction:new(p, R.rifle, inv, R.bagInv)) end
end)
at(240, function()
    if not R.bagInv then return end
    check(R.rifle and R.rifle:getContainer() == R.bagInv, "the rifle moved into the school bag (it fits)")
    -- fill the rest of the bag straight in (no move: a mod's gift), then ask for the axe by the game's move
    local c, r = ZMS.Grids.forContainer(R.bagInv, p)
    for _ = 1, c * r do give("Base.TinnedBeans", R.bagInv) end
    if R.axe then ISTimedActionQueue.add(ISInventoryTransferAction:new(p, R.axe, inv, R.bagInv)) end
end)
at(240, function()
    if not (R.bagInv and R.axe) then return end
    check(R.axe:getContainer() == inv, "the axe was refused by the full school bag (it stays in the pockets)", tostring(R.axe:getContainer()))
    local ok, why = ZMS.Rule.check(R.axe, R.bagInv, p)
    check(ok == false, "the rule says no for the axe", why)
end)

-- 6. the controller's place mode on a pocket cell
at(20, function()
    SV.Rule = 1; relayout()
    if Det then Det.setLockedMode(Det.MODE_GAMEPAD) end
    if Focus then Focus.claimFocus(cw()) end
end)
at(60, function()
    local w = cw()
    local el = nil
    for _, z in ipairs(w._focusRing or {}) do
        for _, e in ipairs(z.elements or {}) do
            if not el and e.item == R.hammer and e.onHoldContextDrag then el = e end
        end
    end
    if not el then
        for _, z in ipairs(w._focusRing or {}) do
            for _, e in ipairs(z.elements or {}) do if not el and e.item and e.holdDragIf then el = e end end
        end
    end
    R.el = el
    check(el ~= nil, "a grid cell has the X hold of place mode", el and el.item and el.item:getName())
    if not el then return end
    check(el.holdDragIf(w, el) == true, "place mode may start on it")
    say("its focus rect: " .. tostring(el.x) .. "," .. tostring(el.y) .. " " .. tostring(el.w) .. "x" .. tostring(el.h))
    el.onHoldContextDrag(w, el, nil)
    el.onHoldContextDrag(w, el, "down")
    GL.padButton(pn, Joypad.AButton)
    check(GL.padPrompts(pn) ~= nil, "place mode is on (its prompts are up)")
end)
at(20, function() shot("3_pad_place_mode") end)
at(10, function()
    local w, el = cw(), R.el
    if not el then return end
    local key = nil
    local last = ZMS.Layout.last.player
    local pc = last and last.pieceOf[el.item]
    el.onHoldContextRelease(w, el)
    local mem = ZMS.Layout.memory(p, "player")
    local m = pc and mem[pc.key]
    say("after letting go: remembered " .. tostring(m and (m.x .. "," .. m.y .. " turned " .. tostring(m.r))))
    check(GL.padPrompts(pn) == nil, "place mode ended on letting go")
    if Det then Det.setLockedMode(Det.MODE_KBM); Det.setLockedMode(nil) end
end)

-- 7. ZeD setup, the add-on's group (the pause menu's Options)
at(30, function()
    local MM = ZeD.MainMenu
    if not (MM and MM.openOptions and ToggleEscapeMenu) then say("ERR no pause menu to open"); return end
    ToggleEscapeMenu(Keyboard.KEY_ESCAPE)
    R.paused = true
end)
at(30, function() pcall(ZeD.MainMenu.openOptions) end)
at(40, function()
    local w = ZeD.MainMenu.pauseOpts
    if not w then say("ERR no Options window"); return end
    local idx = 1
    for i, pg in ipairs(w:pages()) do if pg.setup then idx = i end end
    w.pageIdx = idx; w.scroll = 0
    local rows = w:rowsFor(w:pages()[idx])
    local y, found = 0, nil
    for i, r in ipairs(rows) do
        local t = tostring(r.text or r.label or r.title or "")
        if not found and t:find(getText("UI_ZMS_Options_Group"), 1, true) then found = { i = i, y = y } end
        y = y + (r._h or ZeD.T.px(30))
    end
    check(found ~= nil, "ZeD setup has the Multi-slot inventory group", found and ("row " .. found.i))
    if found then w.scroll = math.max(0, found.y - ZeD.T.px(40)) end
end)
at(30, function() shot("4_zed_setup_group") end)
at(10, function()
    local w = ZeD.MainMenu.pauseOpts
    if w then pcall(function() w:back() end) end
end)
at(20, function() if R.paused then ToggleEscapeMenu(Keyboard.KEY_ESCAPE) end end)

-- put everything back
at(30, function()
    pcall(function() if R.bag then p:removeWornItem(R.bag) end end)
    for _, it in ipairs(L.items) do
        pcall(function() local c = it:getContainer(); if c then c:DoRemoveItem(it) end end)
    end
    SV.Rule = was.rule or 1
    IR.setGridKey("player", was.grid, p)
    relayout()
    say("cleaned up " .. #L.items .. " things | " .. (fails == 0 and "all checks passed" or (fails .. " FAILED")))
    say("DONE")
end)

local tick = 0
local function onTick()
    tick = tick + 1
    for _, s in ipairs(steps) do
        if s.n == tick then local ok, e = pcall(s.fn); if not ok then say("ERR step " .. s.n .. " " .. tostring(e)) end end
    end
    if tick > T + 5 then Events.OnTick.Remove(onTick) end
end
Events.OnTick.Add(onTick)
say("start")
