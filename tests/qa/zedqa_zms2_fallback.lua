-- ZeD-MultiSlot/tests/qa/zedqa_zms2_fallback.lua  (Nov 17 2026, QA): the add-on 0.2 with an older ZeD-GUI (hook
-- version 1, the Workshop's 0.3.0-beta18). The brief: it shows blocks and nothing breaks. grep "ZEDQA zms2f".
-- Checks: ZeD's GridLayout says version 1 (or none); the add-on loaded; the inventory as a grid with an axe, a rifle,
-- two bats, a hammer, a knife and small things draws without a Lua error (a frame count of drawn frames goes up and
-- no error is printed); a bag opened in the grid draws too. Pictures: Screenshots/zqa_zms2f_*.png.
-- Puts back: the given things, the grid choice.
local function say(s) print("ZEDQA zms2f " .. tostring(s)) end
local fails = 0
local function check(ok, what) if ok then say("PASS " .. what) else fails = fails + 1; say("FAIL " .. what) end end
local function shot(n) pcall(function() getCore():TakeFullScreenshot("zqa_zms2f_" .. n .. ".png") end); say("shot zqa_zms2f_" .. n) end
local Q = {}
local function step(n, fn) Q[#Q + 1] = { n = n, fn = fn } end
local p = getPlayer()
local pn = p:getPlayerNum()
local S = { gave = {}, frames = 0, errs = 0 }
local GL, IR = ZeD and ZeD.GridLayout, ZeD and ZeD.InventoryRenderer
local function give(ft, into)
    local x = (into or p:getInventory()):AddItem(ft)
    if x then x:getModData().ZeDQA_spawned = true; S.gave[#S.gave + 1] = x end
    return x
end
local realPrint = print
local function countFrame() S.frames = S.frames + 1 end

step(10, function()
    say("ZeD " .. tostring(getModInfoByID and getModInfoByID("ZeDUI") and getModInfoByID("ZeDUI"):getModVersion()))
    say("GridLayout " .. tostring(GL ~= nil) .. ", version " .. tostring(GL and GL.VERSION) .. ", ZMS " .. tostring(ZMS ~= nil))
    check(GL == nil or GL.VERSION == nil or GL.VERSION < 2, "the ZeD here has the older hook (version " .. tostring(GL and GL.VERSION) .. ")")
    check(ZMS ~= nil, "the add-on loaded")
    S.grid = IR and IR.isGridKey and IR.isGridKey("player", p)
    if IR and IR.setGridKey then IR.setGridKey("player", true, p) end
    for _, ft in ipairs({ "Base.Axe", "Base.AssaultRifle", "Base.BaseballBat", "Base.BaseballBat", "Base.Hammer", "Base.KitchenKnife",
                          "Base.Apple", "Base.Battery", "Base.Bandage", "Base.Pencil", "Base.TinnedBeans" }) do give(ft) end
    S.bag = give("Base.Bag_BigHikingBag")
    if S.bag then
        local bi = S.bag:getInventory()
        for _, ft in ipairs({ "Base.Axe", "Base.Hammer", "Base.Crowbar", "Base.Apple", "Base.Screwdriver" }) do give(ft, bi) end
    end
    print = function(s, ...)
        if type(s) == "string" and (s:find("ERROR", 1, true) or s:find("attempted index", 1, true) or s:find("Exception", 1, true)) then S.errs = S.errs + 1 end
        return realPrint(s, ...)
    end
    Events.OnPreUIDraw.Add(countFrame)
    if not (ZeD_CharacterWindow.isOpen and ZeD_CharacterWindow.isOpen(pn)) then pcall(ZeD_CharacterWindow.toggleBothPaired, pn) end
    local cw = ZeD_CharacterWindow.getWindow(pn)
    if cw then cw._activeTab = "inventory" end
    pcall(function() if GL and GL.dirty then GL.dirty(nil) end; if IR.dirtyModels then IR.dirtyModels() end end)
end)
step(60, function()
    check(S.frames > 30 and S.errs == 0, "the grid with sized items draws (" .. S.frames .. " frames, " .. S.errs .. " error lines)")
    shot("1_inventory_blocks")
    -- the bag in the grid: its container chosen in the Character window
    pcall(function()
        local cw = ZeD_CharacterWindow.getWindow(pn)
        if cw and cw.selectContainer then cw:selectContainer(S.bag:getInventory()) end
    end)
    pcall(function() if IR.setGridKey then IR.setGridKey("item:" .. tostring(S.bag:getID()), true, p) end end)
end)
step(60, function()
    check(S.errs == 0, "a bag in the grid draws too (" .. S.errs .. " error lines)")
    shot("2_bag_blocks")
end)
step(10, function()
    print = realPrint
    Events.OnPreUIDraw.Remove(countFrame)
    if IR and IR.setGridKey then IR.setGridKey("player", S.grid and true or false, p) end
    for i = #S.gave, 1, -1 do local x = S.gave[i]; pcall(function() local c = x:getContainer(); if c then c:DoRemoveItem(x) end end) end
    say(fails == 0 and "all checks passed" or (fails .. " failed"))
    say("DONE")
end)

local qi, wait = 1, nil
local function tick()
    local s = Q[qi]
    if not s then Events.OnPreUIDraw.Remove(tick); return end
    wait = (wait or s.n) - 1
    if wait > 0 then return end
    wait = nil
    qi = qi + 1
    local ok, err = pcall(s.fn)
    if not ok then say("ERR step " .. (qi - 1) .. ": " .. tostring(err)) end
end
Events.OnPreUIDraw.Add(tick)
say("start")
