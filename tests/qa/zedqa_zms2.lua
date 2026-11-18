-- ZeD-MultiSlot/tests/qa/zedqa_zms2.lua  (Nov 17 2026): ZeD Multi-Slot 0.2, shaped items, in game. grep "ZEDQA zms2".
-- Runs like zedqa_multislot.lua (ZeD-UI's QA runner on a staged copy of the ZeD-QA save, a ZeD-GUI with grid hook
-- version 2, this add-on active). It does not repeat that script (the hook on, sizes, the pockets' 6 x 5, the move
-- rule, the first place-mode run) except where a picture needs it.
-- The steps run on OnTickEvenPaused (OnTick where the game has none), so ZeD setup on the pause screen does not stop
-- them. Everything is driven through the real code: the Character window's own mouse handlers (onMouseDown,
-- onMouseMove, onMouseWheel, onMouseUp, with the pointer put there by Mouse.setXY), R through OnKeyPressed,
-- FocusManager's own presses and holds (Focus.dispatchJoypadDown / dispatchJoypadDir, Focus.qaButton for held
-- buttons, the input mode locked to gamepad), ZMS.Actions.arrange (the Arrange button's call).
-- What it checks (PASS / FAIL lines):
--   A  set-up: an ALICE pack worn and open as a grid column beside the pockets, stocked
--   B  mouse: a drag of each family (axe, bat, rifle, hammer, a small battery) from the pockets into the pack, a bat
--      out of the pack and back; the drag starts on a press, the green outline over a free spot, red over a taken
--      one, and the outline drawn is the mask's edges (ZeD's GridLayout.geom is read as the ghost asks it, and the
--      rects drawn in the positive / danger color are matched to its edges), not the box; turns by the wheel and R
--      (axe 4 positions, bat 2), ZeD's ghost turning with it; the drop lands on the square let go
--   C  controller: every cell's focus rect is its shape's box; the focus mark is drawn on the first square (axe,
--      hammer); the battery sits in the axe's hole and the D-pad reaches it; hold X (place mode), a square right,
--      A turns, let go places
--   D  Space counts: the pack's own grid and its "used / all" line; a purse in the pack (a block of its own grid);
--      Arrange (no overlap, biggest first, nothing leaves); the Overflow strip (a pack stuffed past its squares,
--      nothing leaves); Sizes shown (no strip, the would-not-fit marks); narrowing the Character window keeps every
--      remembered spot and nothing leaves; widening puts every thing back where it was
--   E  labels (read from what the cell draws): the weight, the condition strip and a stack's count all on the
--      shape's first square, the picture's (the director, Nov 18 2026)
--   F  themes Dark, Light, High contrast: the axe's tint at the theme's lightness, the lines inside one shade darker
--      (0.8), the outline dark (0.45), read from what the cell draws
--   G  old saves: 0.1's spots (character mod data ZMS_Places, no ZMS_PlacesV stamp) are forgotten once, things are
--      placed fresh, nothing leaves the pack, and the next layout keeps the new spots
-- Pictures (Screenshots/zms2_*.png): 3_drag_green (in B), 4_pad_place (in C), theme_dark, theme_light, 6_cover_dark,
--   theme_hicon (in F), 2_packed_bag, 1_full_screen (Character and World windows with Loot columns, world around),
--   5_setup_group (ZeD setup's Multi-slot group, opened as the window menu opens it)
-- Put back at the end: every thing given (marked ZeDQA_spawned) taken away, the pack off and any back item worn
-- before put back on, the sandbox values (Rule, Overflow, Nest), the grid choice of the pockets, the theme
-- (base, accent, size), the Character window's place and size, the World window shown, the input mode lock, the
-- game speed, the character's remembered spots (ZMS_Places, ZMS_PlacesV), ZeD's draw hooks this script wrapped.
-- Nov 17 rework after the first run (the pack never on screen):
--   * the save's own things in the pockets are set aside for the run and put back at the end (they took 58 rows and
--     pushed the given things off screen); worn, held and belt things stay
--   * (third run) every given thing goes straight into the pack (pack:getInventory():AddItem), and the pack is the
--     Character window's MAIN grid for the whole run, selected with the bag strip's own select (its pad stop's
--     onActivate), no Loot columns (they close on their own). Before every section and picture the script reads which
--     container the main grid draws (content._inventory) and that the pack's cells are on screen, and logs it
--     ("pack view (...)"). ZeD keeps a closed column's last layout, so a layout is only read while it is drawn.
--   * the mouse: a drag is started on a cell and the pointer walked over the pack until ZeD's own drag state says the
--     place is free (green); its outline is read then. Drops are not made ("not run": zedqa_multislot.lua covers the
--     add-on's drop and rule). The battery goes into the axe's hole through the add-on's memory and a new layout.
--   * the pointer: Mouse.setXY does not hold, so the content panel's getMouseX / getMouseY answer the script's point
--     while it is set, and the globals are swapped only during a handler call
--   * before each picture: the item card closed (selection cleared, the drawer updated), ZeD.InvTip.want muted, the
--     pointer parked off the panel and the real cursor sent to a corner
--   * Sizes shown reads the world setting back; Overflow there may hold only things wider than the column
--   * narrowing: the window is at its minimum with one grid, so it is widened, then narrowed back
--   * checks of what is drawn that cannot be read reliably (the condition strip, the count) say "not read" instead

local S = { fails = 0, items = {}, steps = {}, T = 0, R = {}, was = {} }
local function say(s) print("ZEDQA zms2 " .. tostring(s)) end
local function check(ok, what, extra)
    if not ok then S.fails = S.fails + 1 end
    say((ok and "PASS " or "FAIL ") .. what .. (extra ~= nil and (" | " .. tostring(extra)) or ""))
end
local function shot(n) pcall(function() getCore():TakeFullScreenshot("zms2_" .. n .. ".png") end); say("shot zms2_" .. n) end
local function at(n, fn) S.T = S.T + n; S.steps[#S.steps + 1] = { n = S.T, fn = fn } end
local function near(a, b, tol) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (tol or 0.02) end

local p = getPlayer()
local pn = p and p:getPlayerNum() or 0
local GL, IR = ZeD and ZeD.GridLayout, ZeD and ZeD.InventoryRenderer
if not (p and ZMS and ZMS.Layout and ZMS.Actions and GL and IR) then
    say("ERR the add-on or ZeD's grid hook is not loaded (ZMS " .. tostring(ZMS ~= nil) .. ", GridLayout " .. tostring(GL ~= nil) .. ")")
    say("DONE"); return
end
local Focus = ZeD.Input and ZeD.Input.Focus
local Det = ZeD.Input and ZeD.Input.Detector
SandboxVars.ZeDMultiSlot = SandboxVars.ZeDMultiSlot or {}
local SV = SandboxVars.ZeDMultiSlot
S.inv = p:getInventory()

-- ---------------------------------------------------------------------------
-- helpers (Build's, plus the ones a drag needs)
-- ---------------------------------------------------------------------------
function S.mark(it) if it then it:getModData().ZeDQA_spawned = true; S.items[#S.items + 1] = it end; return it end
function S.give(ft, into)
    if not getScriptManager():FindItem(ft) then say("ERR no item type " .. ft); return nil end
    return S.mark((into or S.inv):AddItem(ft))
end
function S.cw() return ZeD_CharacterWindow.getWindow(pn) end
function S.content() local w = S.cw(); return w and w._contentPanel end
function S.relayout() GL.dirty(nil); pcall(IR.dirtyModels) end
function S.tab(id)
    local w = S.cw(); local strip = w and w._tabStripPanel
    for _, z in ipairs(strip and strip._hitZones or {}) do
        if z.id == "tab:" .. id then if w._activeTab ~= id then strip:onMouseDown(z.x + 2, z.y + 2) end; return true end
    end
end
-- a container's column is on screen this frame: a click zone of one of its things was added in the last draw
function S.shown(inv)
    local c = S.content()
    if not (c and inv) then return false end
    for _, z in ipairs(c._hitZones or {}) do
        local id = z.id
        if type(id) ~= "string" and type(id) ~= "number" and id ~= nil then
            local ok, ct = pcall(function() return id:getContainer() end)
            if ok and ct == inv then return true end
        end
    end
    return false
end
-- the layout ZeD draws inv's column with NOW (nil when the column is not drawn: ZeD keeps a closed column's last layout)
function S.layOf(inv)
    local c = S.content()
    if not (c and inv and S.shown(inv)) then return nil end
    return GL.layoutOf(c, inv) or nil
end
-- The pack as the Character window's MAIN view (one list, no Loot columns: those close on their own when the window
-- is too narrow, on a tab change or a pad press on the bag strip). Selected with the bag strip's own handler: the
-- strip's pad stop for the pack ("container:<n>", its onActivate sets _activeContainer / _viewedContainer, as a tap
-- does); when that stop is not in the ring, the same three fields the click sets. What was tried is logged.
function S.mainInv() local c = S.content(); return c and c._inventory end
function S.packIsMain()
    local c = S.content()
    return c ~= nil and c._inventory == S.R.bagInv and not (c._colStates and #c._colStates > 0)
end
function S.ensureBag(why)
    local R, w, c = S.R, S.cw(), S.content()
    if not (R.bagInv and w and c) then return end
    local tried = {}
    if w._activeTab ~= "loot" then S.tab("loot"); tried[#tried + 1] = "the Loot tab" end
    if not S.packIsMain() then
        if #(w._mcSelected or {}) > 0 then
            pcall(ZeD_CharacterWindow.closeColumns, w)
            tried[#tried + 1] = "Loot columns closed"
        end
        local el = nil
        for _, z in ipairs(w._focusRing or {}) do
            for _, e in ipairs(z.elements or {}) do
                if not el and e.inventory == R.bagInv and e.containerIdx and e.onActivate then el = e end
            end
        end
        if el then
            local ok, err = pcall(el.onActivate, w, el)
            tried[#tried + 1] = "the bag strip's own select (" .. tostring(el.id) .. ") " .. tostring(ok) .. (ok and "" or (" " .. tostring(err)))
        else
            local ci = nil
            for i, ct in ipairs(w._containers or {}) do if ct.inventory == R.bagInv then ci = i end end
            if ci then
                w._activeContainer, w._viewedContainer, w._mainVisible = ci, ci, false
                tried[#tried + 1] = "the strip's fields set by hand (container " .. ci .. ")"
            else
                tried[#tried + 1] = "the pack is not in the window's bag list (" .. #(w._containers or {}) .. " bags)"
            end
        end
    end
    IR.setGridKey(S.keyOf(R.bagInv), true, p)
    say("pack view (" .. why .. "): the main grid draws " .. tostring(S.mainInv() == R.bagInv and "the pack" or S.mainInv())
        .. (#tried > 0 and (" | tried: " .. table.concat(tried, ", ")) or ""))
end
function S.bagShownCheck(why)
    local main, shown = S.packIsMain(), S.shown(S.R.bagInv)
    check(main and shown, "the pack is the Character window's main grid, its cells on screen (" .. why .. ")",
          "main grid " .. tostring(S.mainInv() == S.R.bagInv and "the pack" or S.mainInv()) .. ", cells " .. tostring(shown))
    return main and shown
end
function S.ensureSteps(why)
    at(5, function() S.ensureBag(why) end)
    at(40, function() S.bagShownCheck(why) end)
end
-- before a picture: no item card open (the selection cleared, the drawer updated as a deselect does) and no tooltip
-- (ZeD.InvTip.want is muted while the picture settles), the pointer parked
function S.clearCard()
    local w, c = S.cw(), S.content()
    if not (w and c) then return end
    c._selectedItems = {}
    c._lastClickedItem = nil
    for _, cs in ipairs(c._colStates or {}) do cs.selectedItems = {}; cs.lastClickedItem = nil end
    if w._updateDrawer then pcall(w._updateDrawer, c) end
    w._drawerItem = nil
end
function S.mute(on)
    local IT = ZeD.InvTip
    if not IT then return end
    if on and not S.wantOld then
        S.wantOld = IT.want
        IT.want = function() end
    elseif not on and S.wantOld then
        IT.want = S.wantOld
        S.wantOld = nil
    end
end
function S.forPicture() S.clearCard(); S.mute(true); S.parkPointer() end
-- THE POINTER. Mouse.setXY does not hold (the game reads the desktop cursor every frame), and ZeD's lists read the
-- pointer from the panel (self:getMouseX(), the Java element's) and its handlers from the globals. So the content
-- panel's getMouseX / getMouseY are wrapped (an instance field over the class method) to answer S.fake while it is
-- set, and the globals are swapped only for the length of a handler call (S.callAt).
function S.pointAt(lx, ly)
    local c = S.content()
    if not c then return end
    S.fake = { x = lx, y = ly }
    if S.fakePanel ~= c then
        S.pointUnhook()
        S.fakePanel = c
        local okx, x0 = pcall(rawget, c, "getMouseX")
        local oky, y0 = pcall(rawget, c, "getMouseY")
        S.fakeOld = { okx and x0 or nil, oky and y0 or nil }
        local bx, by = c.getMouseX, c.getMouseY
        c.getMouseX = function(self) local f = S.fake; if f then return f.x end; return bx(self) end
        c.getMouseY = function(self) local f = S.fake; if f then return f.y end; return by(self) end
    end
    pcall(function() Mouse.setXY(math.floor(c:getAbsoluteX() + lx), math.floor(c:getAbsoluteY() + ly)) end)
end
function S.pointUnhook()
    if S.fakePanel then
        S.fakePanel.getMouseX = S.fakeOld[1]
        S.fakePanel.getMouseY = S.fakeOld[2]
        S.fakePanel = nil
    end
    S.fake = nil
end
function S.callAt(fn)
    local c, f = S.content(), S.fake
    local gx, gy = getMouseX, getMouseY
    if c and f then
        local sx, sy = math.floor(c:getAbsoluteX() + f.x), math.floor(c:getAbsoluteY() + f.y)
        getMouseX = function() return sx end
        getMouseY = function() return sy end
    end
    local ok, r = pcall(fn)
    getMouseX, getMouseY = gx, gy
    if not ok then say("ERR a handler call: " .. tostring(r)) end
    return ok, r
end
-- the pointer off every window before a picture: the real cursor to the screen's corner (as asked), and the panel's
-- reading far outside it, so no cell is hovered and no tooltip shows
function S.parkPointer()
    pcall(function() Mouse.setXY(getCore():getScreenWidth() - 2, getCore():getScreenHeight() - 2) end)
    if S.content() then S.pointAt(-20000, -20000) end
    pcall(function() Mouse.setXY(getCore():getScreenWidth() - 2, getCore():getScreenHeight() - 2) end)
end
-- the save's own things in the pockets are set aside for the run (they filled 58 rows, so the given things were
-- drawn far below the window), and put back at the end; worn, held and belt things stay
function S.parkPockets()
    S.parked = {}
    local list = S.inv:getItems()
    local all = {}
    for i = 0, list:size() - 1 do all[#all + 1] = list:get(i) end
    for _, it in ipairs(all) do
        local keep = false
        pcall(function() keep = ZMS.Sizes.takesNoSpace(it, p) end)
        if not keep then S.inv:DoRemoveItem(it); S.parked[#S.parked + 1] = it end
    end
    say("set aside " .. #S.parked .. " of the save's own things in the pockets for the run (" .. (#all - #S.parked) .. " worn or held stay)")
end
function S.unparkPockets()
    local n = 0
    for _, it in ipairs(S.parked or {}) do
        local ok = pcall(function() S.inv:AddItem(it) end)
        if ok then n = n + 1 end
    end
    say("put back " .. n .. " of " .. #(S.parked or {}) .. " set-aside things into the pockets")
    S.parked = {}
end
function S.layoutNow() return S.layOf(S.inv) end
function S.keyOf(inv) return IR.containerKey(inv, p) end
function S.bagCount() local b = S.R.bagInv; return b and b:getItems():size() or 0 end
function S.nameOf(it) local ok, n = pcall(function() return it:getName() end); return ok and tostring(n) or "?" end

-- the first click zone of a thing's cell this frame (its first square: GridLayout.geom lists the top row first)
function S.zone(item)
    local c = S.content()
    for _, z in ipairs(c and c._hitZones or {}) do if z.id == item then return z end end
    return nil
end
-- the panel-local top left of a cell's box and its drawing (nil: not on screen)
function S.cellAt(L, rep)
    local g = L and L.geo[rep]
    local z = S.zone(rep)
    if not (g and z and g.hits[1]) then return nil end
    return z.x - g.hits[1], z.y - g.hits[2], g
end
-- the panel-local top left of square 0,0 of layout L, from any cell of it on screen
function S.origin(L)
    if not L then return nil end
    local st = L.cell + L.gap
    for _, rep in ipairs(L.list) do
        if L.kind[rep] == "grid" then
            local x, y = S.cellAt(L, rep)
            if x then return x - L.sqx[rep] * st, y - L.sqy[rep] * st end
        end
    end
    return nil
end
function S.sqPoint(L, sx, sy)
    local ox, oy = S.origin(L)
    if not ox then return nil end
    local st = L.cell + L.gap
    return ox + sx * st + math.floor(L.cell / 2), oy + sy * st + math.floor(L.cell / 2)
end
function S.mouseTo(lx, ly) S.pointAt(lx, ly) end
function S.mouseAway() S.parkPointer() end
-- squares a cell takes in layout L
function S.nOf(L, rep)
    local has, w, h = L.has[rep], L.sqw[rep] or 1, L.sqh[rep] or 1
    if not has then return w * h end
    local n = 0
    for i = 0, w * h - 1 do if has[i] then n = n + 1 end end
    return n
end
-- any square overlap among the grid cells of L: count of squares claimed twice
function S.overlaps(L)
    local occ, bad = {}, 0
    for _, rep in ipairs(L.list) do
        if L.kind[rep] == "grid" then
            local w, h, has = L.sqw[rep], L.sqh[rep], L.has[rep]
            for dy = 0, h - 1 do
                for dx = 0, w - 1 do
                    if not has or has[dy * w + dx] then
                        local k = (L.sqy[rep] + dy) * L.cols + L.sqx[rep] + dx
                        if occ[k] then bad = bad + 1 end
                        occ[k] = true
                    end
                end
            end
        end
    end
    return bad
end

-- ---------------------------------------------------------------------------
-- reading what is drawn: the Character window's content panel's drawRect / drawText and ZeD.Focus.mark are wrapped
-- while a read is on (an instance field over the class method; put back at the end), and GridLayout.geom while a
-- ghost is asked for (the drag ghost and place mode build theirs with an outline of px(2), the cells px(1))
-- ---------------------------------------------------------------------------
function S.recStart()
    local c = S.content()
    if not c then return end
    S.rec = { on = true, rects = {}, texts = {}, marks = {} }
    if S.recPanel == c then return end
    S.recUnhook()
    S.recPanel = c
    local ok1, r0 = pcall(rawget, c, "drawRect")
    local ok2, t0 = pcall(rawget, c, "drawText")
    S.recOld = { ok1 and r0 or nil, ok2 and t0 or nil }
    local bR, bT = c.drawRect, c.drawText
    c.drawRect = function(self, x, y, w, h, a, r, g, b)
        local R = S.rec
        if R and R.on and #R.rects < 40000 then R.rects[#R.rects + 1] = { x, y, w, h, a, r, g, b } end
        return bR(self, x, y, w, h, a, r, g, b)
    end
    c.drawText = function(self, s, x, y, r, g, b, a, f)
        local R = S.rec
        if R and R.on and #R.texts < 8000 then R.texts[#R.texts + 1] = { s, x, y, f } end
        return bT(self, s, x, y, r, g, b, a, f)
    end
    if ZeD.Focus and ZeD.Focus.mark and not S.markOld then
        S.markOld = ZeD.Focus.mark
        ZeD.Focus.mark = function(panel, x, y, w, h, ...)
            local R = S.rec
            if R and R.on and panel == S.recPanel then R.marks[#R.marks + 1] = { x, y, w, h } end
            return S.markOld(panel, x, y, w, h, ...)
        end
    end
end
function S.recStop() if S.rec then S.rec.on = false end end
function S.recUnhook()
    if S.recPanel then
        S.recPanel.drawRect = S.recOld[1]
        S.recPanel.drawText = S.recOld[2]
        S.recPanel = nil
    end
    if S.markOld then ZeD.Focus.mark = S.markOld; S.markOld = nil end
end
function S.geoHook(on)
    if on and not S.geoOld then
        S.geoOld = GL.geom
        S.geoT = math.max(1, ZeD.T.px(2))
        GL.geom = function(has, w, h, cell, gap, t)
            local g = S.geoOld(has, w, h, cell, gap, t)
            if t == S.geoT then S.geoLast = { has = has, w = w, h = h, g = g } end
            return g
        end
    elseif not on and S.geoOld then
        GL.geom = S.geoOld
        S.geoOld = nil
    end
end
-- a rect drawn at x, y, w, h (to half a px) in r, g, b (to 0.01)
function S.findRect(x, y, w, h, r, g, b)
    for _, q in ipairs(S.rec and S.rec.rects or {}) do
        if near(q[1], x, 0.5) and near(q[2], y, 0.5) and near(q[3], w, 0.5) and near(q[4], h, 0.5)
           and near(q[6], r, 0.01) and near(q[7], g, 0.01) and near(q[8], b, 0.01) then return q end
    end
    return nil
end
-- every edge piece of a ghost's drawing (gl.g.edges) drawn in color col at one offset
function S.outline(gl, col)
    if not (gl and gl.g and col) then return false, "no shape drawing was asked for" end
    local e = gl.g.edges
    if #e == 0 then return false, "the shape has no edges" end
    local list = {}
    for _, q in ipairs(S.rec and S.rec.rects or {}) do
        if near(q[6], col.r, 0.01) and near(q[7], col.g, 0.01) and near(q[8], col.b, 0.01) then list[#list + 1] = q end
    end
    if #list == 0 then return false, "nothing drawn in that color" end
    local set = {}
    for _, q in ipairs(list) do
        set[math.floor(q[1] + 0.5) .. "," .. math.floor(q[2] + 0.5) .. "," .. math.floor(q[3] + 0.5) .. "," .. math.floor(q[4] + 0.5)] = true
    end
    for i = 1, math.min(#list, 300) do
        local ox, oy = math.floor(list[i][1] + 0.5) - e[1], math.floor(list[i][2] + 0.5) - e[2]
        local miss = 0
        for k = 1, #e, 4 do
            if not set[math.floor(ox + e[k] + 0.5) .. "," .. math.floor(oy + e[k + 1] + 0.5) .. "," .. math.floor(e[k + 2] + 0.5) .. "," .. math.floor(e[k + 3] + 0.5)] then
                miss = miss + 1
            end
        end
        if miss == 0 then return true, (#e / 4) .. " edge pieces, every one drawn" end
    end
    return false, #list .. " rects in that color, none set matching all " .. (#e / 4) .. " edge pieces"
end

-- ---------------------------------------------------------------------------
-- A. set-up
-- ---------------------------------------------------------------------------
at(2, function()
    local w0 = S.cw()
    if not (w0 and w0:isVisible()) then ZeD_CharacterWindow.toggleBothPaired(pn) end
    S.was.grid = IR.isGridKey("player", p)
    S.was.sv = { Rule = SV.Rule, Overflow = SV.Overflow, Nest = SV.Nest }
    S.was.theme = { ZeD.currentBase, ZeD.currentAccent, ZeD.currentSize }
    local md = p:getModData()
    S.was.places, S.was.placesV = md.ZMS_Places, md.ZMS_PlacesV
    pcall(function() S.was.speed = getGameSpeed() end)
    check((GL.VERSION or 0) >= 2 and ZMS.Config.masks(), "ZeD-GUI's hook draws shapes (version 2)", "VERSION " .. tostring(GL.VERSION))
    SV.Rule, SV.Overflow, SV.Nest = 1, 1, 1
    -- (Nov 18 2026, the director: "retake the picture gallery in dark mode": every picture in the Dark theme;
    -- the theme checks in F switch it on their own, and I puts the player's theme back)
    ZeD.applyTheme("dark", S.was.theme[2], S.was.theme[3])
end)
at(15, function()
    local w = S.cw()
    if w then S.was.rect = { w:getX(), w:getY(), w:getWidth(), w:getHeight() } end
    local ww = ZeD_WorldWindow and ZeD_WorldWindow.getWindow and ZeD_WorldWindow.getWindow(pn)
    S.was.worldShown = ww and ww:isVisible() or false
    S.tab("loot")
    IR.setGridKey("player", true, p)
    if S.was.speed and S.was.speed < 2 then pcall(setGameSpeed, 2) end
end)
at(10, function()
    local R = S.R
    S.parkPockets()
    R.bag = S.give("Base.Bag_ALICEpack") or S.give("Base.Bag_BigHikingBag")
    if not R.bag then say("ERR no backpack"); return end
    R.loc = R.bag:canBeEquipped()
    pcall(function() R.wasBack = p:getWornItem(R.loc) end)
    pcall(function() p:setWornItem(R.loc, R.bag) end)
    -- everything goes straight into the pack's own inventory (pack:getInventory():AddItem)
    R.bagInv = R.bag:getInventory()
    local B = R.bagInv
    R.axe = S.give("Base.Axe", B)
    R.rifle = S.give("Base.Shotgun", B)
    R.bat1 = S.give("Base.BaseballBat", B)
    R.bat2 = S.give("Base.BaseballBat", B)
    R.hammer = S.give("Base.Hammer", B)
    R.battery = S.give("Base.Battery", B)
    R.knife = S.give("Base.KitchenKnife", B)
    R.bottle = S.give("Base.WaterBottle", B)
    for _ = 1, 3 do S.give("Base.TinnedBeans", B) end
    for _ = 1, 40 do S.give("Base.ShotgunShells", B) end
    R.purse = S.give("Base.Purse", B)
    if R.purse then S.give("Base.Pencil", R.purse:getInventory()); S.give("Base.Lipstick", R.purse:getInventory()) end
    local SH = ZMS.Shapes
    for _, k in ipairs({ "axe", "rifle", "bat1", "hammer", "battery", "knife" }) do
        if R[k] then local m = SH.pieceShape(R[k]); say("shape of " .. k .. " (" .. S.nameOf(R[k]) .. "): " .. tostring(m.str) .. ", " .. m.n .. " squares") end
    end
    S.relayout()
end)
at(60, function()
    if not S.R.bagInv then return end
    S.ensureBag("set-up")
    S.relayout()
    S.mouseAway()
end)
at(60, function()
    local Lb = S.layOf(S.R.bagInv)
    S.bagShownCheck("set-up")
    check(Lb ~= nil and Lb.shapes == true, "the pack's grid is laid out by the add-on, square by square")
    local miss = {}
    for _, k in ipairs({ "axe", "rifle", "bat1", "bat2", "hammer", "battery" }) do
        if S.R[k] and S.R[k]:getContainer() ~= S.R.bagInv then miss[#miss + 1] = k end
    end
    check(#miss == 0, "the axe, rifle, bats, hammer and battery are in the pack", table.concat(miss, ", "))
end)
-- the battery into the axe's hole, by the add-on's own memory (where the player put things) and a new layout
at(5, function()
    local R, L = S.R, S.layOf(S.R.bagInv)
    local last = ZMS.Layout.last[S.keyOf(R.bagInv)]
    if not (L and last and L.has[R.axe] and L.sqx[R.axe]) then say("ERR the axe is not laid out as a shape in the pack"); return end
    local pc = last.pieceOf[R.battery]
    local bw = L.sqw[R.axe]
    for dy = 0, L.sqh[R.axe] - 1 do
        for dx = 0, bw - 1 do
            local x, y = L.sqx[R.axe] + dx, L.sqy[R.axe] + dy
            if not R.hole and not L.has[R.axe][dy * bw + dx] and not last.owner[y * last.cols + x] then R.hole = { x, y } end
        end
    end
    -- (Nov 18 2026: with the bigger squares the pack fills the axe's holes as it packs. Then take a hole square held
    -- by some other thing and forget that thing's spot: the battery's spot wins and that thing packs elsewhere.)
    if not R.hole then
        local mem = ZMS.Layout.memory(p, S.keyOf(R.bagInv))
        for dy = 0, L.sqh[R.axe] - 1 do
            for dx = 0, bw - 1 do
                local x, y = L.sqx[R.axe] + dx, L.sqy[R.axe] + dy
                local own = last.owner[y * last.cols + x]
                if not R.hole and not L.has[R.axe][dy * bw + dx] and own and own.key then
                    R.hole = { x, y }
                    if own ~= pc then mem[own.key] = nil end
                    say("the axe's holes are all packed: the battery takes " .. x .. "," .. y .. " from " .. tostring(own.key))
                end
            end
        end
    end
    if not (pc and R.hole) then say("ERR no free square in the axe's hole"); return end
    ZMS.Layout.memory(p, S.keyOf(R.bagInv))[pc.key] = { x = R.hole[1], y = R.hole[2] }
    GL.dirty(R.bagInv)
end)
at(40, function()
    local R, L = S.R, S.layOf(S.R.bagInv)
    if not (L and R.hole) then return end
    check(L.sqx[R.battery] == R.hole[1] and L.sqy[R.battery] == R.hole[2], "a small thing may sit in the axe's hole (the battery at "
          .. R.hole[1] .. "," .. R.hole[2] .. ")", tostring(L.sqx[R.battery]) .. "," .. tostring(L.sqy[R.battery]))
end)

-- ---------------------------------------------------------------------------
-- B. the mouse: a drag started on a cell through the window's own handlers, the pointer fed to them (S.pointAt /
-- S.callAt). The pointer is walked over the pack's grid until ZeD's own drag state says the place is free (green):
-- where it lands is read from ZeD (GL._over), not worked out here. Drops are not made here: the add-on's drop and
-- its rule are covered by zedqa_multislot.lua.
-- ---------------------------------------------------------------------------
-- points over the pack's grid to try: a lattice over the box its cells were drawn in this frame, and below it
function S.lattice()
    local c, inv = S.content(), S.R.bagInv
    local x0, y0, x1, y1 = nil, nil, nil, nil
    for _, z in ipairs(c and c._hitZones or {}) do
        local id = z.id
        if type(id) ~= "string" and type(id) ~= "number" and id ~= nil then
            local ok, ct = pcall(function() return id:getContainer() end)
            if ok and ct == inv then
                x0 = math.min(x0 or z.x, z.x); y0 = math.min(y0 or z.y, z.y)
                x1 = math.max(x1 or (z.x + z.w), z.x + z.w); y1 = math.max(y1 or (z.y + z.h), z.y + z.h)
            end
        end
    end
    if not x0 then return {} end
    local pts = {}
    local hgt = math.min(y1 - y0, c:getHeight() - y0 - 4)
    for j = 0, 9 do
        for i = 0, 6 do
            pts[#pts + 1] = { math.floor(x0 + (x1 - x0) * (i + 0.5) / 7), math.floor(y0 + hgt * (j + 0.5) / 10) }
        end
    end
    return pts
end
function S.overPack()
    local c, O = S.content(), GL._over
    return O.panel == c and (getTimestampMs() - (O.at or 0)) < 500 and O.inv == S.R.bagInv
end
function S.dPrep(job)
    job.ok = false
    local item = job.get()
    local L = S.layOf(S.R.bagInv)
    local z = item and S.zone(item)
    if not (L and z) then say("not run: " .. job.name .. "'s drag (its cell is not on screen)"); return end
    job.item, job.zx, job.zy = item, z.x + 2, z.y + 2
    job.pts = S.lattice()
    local _, _, mstr = ZMS.Layout.dragShape({ item }, L.ctx)
    job.m0 = mstr
    job.ok = #job.pts > 0
    say(job.name .. ": " .. S.nameOf(item) .. " " .. tostring(mstr) .. ", " .. #job.pts .. " points to try over the pack")
end
function S.dPress(job)
    if not job.ok then return end
    local c = S.content()
    S.geoHook(true)
    S.geoLast = nil
    S.pointAt(job.zx, job.zy)
    S.callAt(function() c:onMouseDown(job.zx, job.zy) end)
    check(c._drag:isPending() or c._drag:isActive(), job.name .. ": a press on its cell starts a drag")
end
-- one point of the walk: first read what the last point gave, then go to the next
function S.dWalk(job, i)
    if not job.ok or job.found then return end
    local c, O = S.content(), GL._over
    if i > 1 and S.overPack() then
        job.over = true
        if O.ok then job.found = true; S.recStart(); return end
    end
    local pt = job.pts[i]
    if not pt then return end
    S.pointAt(pt[1], pt[2])
    S.callAt(function() c:onMouseMove(pt[1] - job.zx, pt[2] - job.zy) end)
end
function S.dRead(job)
    S.recStop()
    if not job.ok then return end
    local c, O = S.content(), GL._over
    check(c._drag:isActive(), job.name .. ": the drag is on (past the threshold)")
    if not job.over then say("not run: " .. job.name .. "'s outline (the pointer never came over the pack's grid in ZeD's drag state)"); return end
    local gl, m = S.geoLast, ZMS.Pack.mask(job.m0)
    if gl and m then
        local n = 0
        for k = 0, gl.w * gl.h - 1 do if gl.has[k] then n = n + 1 end end
        check(n == m.n and gl.w == m.w and gl.h == m.h, job.name .. ": the ghost is built from its mask, " .. n .. " squares in a " .. gl.w .. " x " .. gl.h .. " box")
    else
        say("not run: " .. job.name .. "'s ghost drawing (no shape drawing seen)")
    end
    if not job.found then say("not run: " .. job.name .. "'s green outline (no free spot found on the walk)"); return end
    say(job.name .. ": ZeD says the place is free at " .. tostring(O.x) .. "," .. tostring(O.y))
    local ok, info = S.outline(gl, ZeD.T.positive)
    check(ok, job.name .. ": the green outline drawn is the mask's edges, not the box", info)
end
function S.dTurn(job, i)
    if not (job.ok and job.found) then return end
    if not S.overPack() then say("not run: " .. job.name .. "'s turn " .. i .. " (the drag is not over the pack this frame)"); return end
    if i - math.floor(i / 2) * 2 == 1 then
        local c = S.content()
        local ok, took = S.callAt(function() return c:onMouseWheel(-1) end)
        check(ok and took == true, job.name .. ": turn " .. i .. " by the wheel (the window's onMouseWheel takes it)")
    else
        local ok, err = pcall(triggerEvent, "OnKeyPressed", Keyboard.KEY_R)
        if not ok then say("not run: " .. job.name .. "'s turn by R (" .. tostring(err) .. ")") end
    end
end
function S.dTurnRead(job, i)
    if not (job.ok and job.found) then return end
    local L = S.layOf(S.R.bagInv)
    local _, _, mstr = ZMS.Layout.dragShape({ job.item }, L and L.ctx or GL._over.L.ctx)
    job.seen = job.seen or {}
    job.seen[i] = mstr
    say(job.name .. ": after turn " .. i .. " (" .. ((i - math.floor(i / 2) * 2 == 1) and "wheel" or "R") .. "): " .. tostring(mstr))
end
function S.dTurnsDone(job)
    if not (job.ok and job.found and job.turns) then return end
    local per, seen = job.turns, job.seen or {}
    local ok = seen[per] == job.m0
    for i = 1, per - 1 do if seen[i] == nil or seen[i] == job.m0 then ok = false end end
    if per == 4 and ok then ok = seen[1] ~= seen[2] and seen[2] ~= seen[3] and seen[1] ~= seen[3] end
    local list = { tostring(job.m0) }
    for i = 1, per do list[#list + 1] = tostring(seen[i]) end
    check(ok, job.name .. ": " .. per .. " different positions by the wheel and R, the " .. per .. "th brings it back", table.concat(list, " > "))
    check(ZMS.Pack.period(ZMS.Pack.mask(job.m0)) == per, job.name .. ": its shape turns through " .. per)
end
function S.dCancel()
    local c = S.content()
    if c and c._drag then pcall(function() c._drag:cancel() end); pcall(c.setCapture, c, false) end
    GL._over.at = 0
    S.geoHook(false)
    S.mute(false)
    S.parkPointer()
end
-- (Nov 18 2026, 0.2.0-beta2's bigger squares: a thing low in the pack can be scrolled out of the view, its first
-- square past the column's foot, so a press there starts nothing. Scroll the view a tenth at a time until the
-- thing's first square is wholly in view, before the press.)
function S.inView(item)
    local c = S.content()
    local gv, z = c and c._gv, S.zone(item)
    if not (gv and z and gv.top and gv.visH) then return false end
    return z.y >= gv.top and z.y + z.h <= gv.top + gv.visH
end
function S.dShow(job, i)
    if job.shown then return end
    local item = job.get()
    if item and S.inView(item) then
        job.shown = true
        if i > 1 then say(job.name .. ": scrolled into view (" .. (i - 1) .. " tenths)") end
        return
    end
    local c = S.content()
    local sc = c and c._scroll
    if sc and sc.setScrollPos then pcall(function() sc:setScrollPos(math.min(1, (i - 1) / 10)) end) end
end
-- (Nov 18 2026, QA zms7: the wrapped pack is taller than the view, on the Deck most of all.) Bring a thing's first
-- square into view before reading what it draws: up to 12 steps a tenth of the view apart, as S.dShow does for drags.
-- get: a function giving the thing (it may be found only when the steps run). S.scrollTop puts the view back.
function S.bring(name, get)
    local job = { name = name, get = get }
    for i = 1, 12 do
        local ii = i
        at(3, function() S.dShow(job, ii) end)
    end
    at(1, function() if not job.shown then say(name .. ": not brought into view") end end)
end
function S.scrollTop()
    local c = S.content()
    local sc = c and c._scroll
    if sc and sc.setScrollPos then pcall(function() sc:setScrollPos(0) end) end
end
-- For a picture: the things it must show put at the top of the pack, packed tight among themselves, as a player
-- would put them; everything else fills in round them (the layout places remembered spots first). The view at its top.
function S.stageTop(inv, keys)
    local R = S.R
    local key = S.keyOf(inv)
    local last = ZMS.Layout.last[key]
    if not last then say("ERR the pack has no layout (picture not staged)"); return end
    local pcs, seen = {}, {}
    for _, k in ipairs(keys) do
        local it = R[k]
        local pc = it and it:getContainer() == inv and last.pieceOf[it]
        if pc and not seen[pc] then seen[pc] = true; pcs[#pcs + 1] = pc end
    end
    local res = ZMS.Pack.place(pcs, { cols = last.cols, rows = last.rows, arrange = true, turnFit = true, squares = last.squares })
    local mem = {}
    for _, pl in ipairs(res.placed) do mem[pl.piece.key] = { x = pl.x, y = pl.y, r = (pl.r ~= 0) and pl.r or nil } end
    local md = p:getModData()
    md.ZMS_Places = md.ZMS_Places or {}
    md.ZMS_Places[key] = mem
    ZMS.Layout.arrangeNext[key] = nil   -- (an Arrange still waiting would forget this)
    S.scrollTop()
    S.relayout()
    say("staged at the top of the pack (" .. last.cols .. " across): " .. table.concat(keys, ", ") .. " (" .. #res.placed .. " placed)")
end
function S.drag(job)
    job.shown = false
    for i = 1, 12 do
        local ii = i
        at(3, function() S.dShow(job, ii) end)
    end
    at(15, function() S.dPrep(job) end)
    at(2, function() S.dPress(job) end)
    for i = 1, 71 do
        local ii = i
        at(3, function() S.dWalk(job, ii) end)
    end
    at(4, function() S.dRead(job) end)
    for i = 1, (job.turns or 0) do
        local ii = i
        at(3, function() S.dTurn(job, ii) end)
        at(5, function() S.dTurnRead(job, ii) end)
    end
    at(1, function() S.dTurnsDone(job) end)
    if job.shot then
        at(2, function() S.clearCard(); S.mute(true) end)
        at(30, function()
            if job.ok and job.found and S.overPack() and GL._over.ok then shot(job.shot)
            else say("not run: picture zms2_" .. job.shot .. " (no green outline up)") end
        end)
    end
    at(2, function() S.dCancel() end)
    at(2, function()
        local c = S.content()
        local sc = c and c._scroll
        if sc and sc.setScrollPos then pcall(function() sc:setScrollPos(0) end) end
    end)
end
S.ensureSteps("before the mouse drags")
say("not run: drops by mouse here (the add-on's drop and rule paths are zedqa_multislot.lua's)")
-- (Nov 18 2026: the picture is the bat's. With the bigger squares a packed pack has no free 3 x 6 for the axe, so
-- its walk finds no green spot; the bat's 1 x 5 finds one.)
S.drag({ name = "axe", get = function() return S.R.axe end, turns = 4 })
S.drag({ name = "bat", get = function() return S.R.bat1 end, turns = 2, shot = "3_drag_green" })
S.drag({ name = "rifle", get = function() return S.R.rifle end })
S.drag({ name = "hammer", get = function() return S.R.hammer end })
S.ensureSteps("before the controller")

-- ---------------------------------------------------------------------------
-- C. the controller (input mode locked to gamepad; held buttons through Focus.qaButton)
-- ---------------------------------------------------------------------------
function S.ringEl(w, item)
    for _, z in ipairs(w and w._focusRing or {}) do
        for _, e in ipairs(z.elements or {}) do if e.item == item then return e, z end end
    end
    return nil
end
function S.focusOn(item)
    local w = S.cw()
    local e, z = S.ringEl(w, item)
    if not e then return nil end
    return Focus.focusWhere(w, z.zone, function(el) return el.item == item end)
end
function S.focusedItem() local e = Focus.getFocusedElement(S.cw()); return e and e.item end
at(20, function()
    if not (Focus and Det) then say("not run: the controller part (ZeD.Input is missing)"); return end
    Det.setLockedMode(Det.MODE_GAMEPAD)
    Focus.claimFocus(S.cw())
    S.ensureBag("after the pad took the window", false)
end)
at(40, function()
    if not Focus then return end
    local w, L, R = S.cw(), S.layOf(S.R.bagInv), S.R
    if not L then return end
    local bad, n = {}, 0
    for _, rep in ipairs(L.list) do
        if L.kind[rep] == "grid" then
            local e = S.ringEl(w, rep)
            n = n + 1
            if not (e and near(e.w, L.wmap[rep], 1) and near(e.h, L.hmap[rep], 1)) then
                bad[#bad + 1] = S.nameOf(rep) .. " " .. tostring(e and e.w) .. "x" .. tostring(e and e.h) .. " vs " .. tostring(L.wmap[rep]) .. "x" .. tostring(L.hmap[rep])
            end
        end
    end
    check(#bad == 0, "the D-pad's stops in the pack are each shape's box (" .. n .. " cells)", table.concat(bad, "; "))
    local b, a = R.battery, R.axe
    local inHole = L.sqx[b] and L.sqx[a] and L.has[a] and L.sqx[b] >= L.sqx[a] and L.sqx[b] < L.sqx[a] + L.sqw[a]
                   and L.sqy[b] >= L.sqy[a] and L.sqy[b] < L.sqy[a] + L.sqh[a]
    check(inHole and true or false, "the battery sits inside the axe's box, in its hole", tostring(L.sqx[b]) .. "," .. tostring(L.sqy[b]))
    S.focusOn(a)
    S.recStart()
end)
-- the focus mark on the first square, for the axe and then the hammer
function S.markRead(item, what)
    S.recStop()
    local L = S.layOf(S.R.bagInv)
    local ax, cy, g = S.cellAt(L, item)
    if not ax then say("ERR " .. what .. ": its cell is not on screen"); return end
    check(S.focusedItem() == item, what .. ": the pad's focus is on it")
    local hit = nil
    for _, m in ipairs(S.rec and S.rec.marks or {}) do
        if near(m[1], ax + g.fx, 0.5) and near(m[2], cy + g.fy, 0.5) and near(m[3], g.cell, 0.5) and near(m[4], g.cell, 0.5) then hit = m end
    end
    local m1 = S.rec and S.rec.marks[1]
    check(hit ~= nil, what .. ": the focus mark is drawn on its first square (" .. g.fx .. "," .. g.fy .. " px in, one square)",
          m1 and ("drawn at " .. (m1[1] - ax) .. "," .. (m1[2] - cy) .. " " .. m1[3] .. "x" .. m1[4]) or "no mark drawn")
end
at(4, function() if Focus then S.markRead(S.R.axe, "axe") end end)
at(2, function() if Focus then S.focusOn(S.R.hammer); S.recStart() end end)
at(4, function() if Focus then S.markRead(S.R.hammer, "hammer") end end)
-- the battery in the axe's hole: one press each way from the axe, then a walk row by row over the pack
at(2, function()
    if not Focus then return end
    local w, names = S.cw(), {}
    for _, d in ipairs({ "right", "down", "left", "up" }) do
        S.focusOn(S.R.axe)
        pcall(Focus.dispatchJoypadDir, w, d, nil)
        local it = S.focusedItem()
        names[#names + 1] = d .. ": " .. (it and S.nameOf(it) or "(none)")
        if it == S.R.battery then S.R.reachedNear = true end
    end
    say("one D-pad press from the axe | " .. table.concat(names, ", "))
    local L = S.layOf(S.R.bagInv)
    S.padSeq, S.padSeen = {}, {}
    local first = nil
    for _, rep in ipairs(L and L.list or {}) do if not first and L.kind[rep] == "grid" then first = rep end end
    if first then S.focusOn(first) end
    for row = 1, math.min((L and L.rows or 0) + 1, 24) do
        local d = (row - math.floor(row / 2) * 2 == 1) and "right" or "left"
        for _ = 1, (L and L.cols or 0) do S.padSeq[#S.padSeq + 1] = d end
        S.padSeq[#S.padSeq + 1] = "down"
    end
end)
for i = 1, 160 do
    local ii = i
    at(1, function()
        local d = Focus and S.padSeq and S.padSeq[ii]
        if not d then return end
        pcall(Focus.dispatchJoypadDir, S.cw(), d, nil)
        local it = S.focusedItem()
        if it then S.padSeen[it] = true end
    end)
end
at(2, function()
    if not Focus then return end
    check(S.R.reachedNear or (S.padSeen and S.padSeen[S.R.battery]) or false, "the D-pad reaches the battery in the axe's hole",
          S.R.reachedNear and "one press from the axe" or "walking the pack row by row")
    -- place mode: hold X on the hammer
    S.focusOn(S.R.hammer)
    S.geoHook(true)
    S.geoLast = nil
    Focus.qaButton("X", true, pn)
    Focus.dispatchJoypadDown(S.cw(), Joypad.XButton, nil)
end)
at(40, function()
    if not Focus then return end
    local P = GL._pad[pn]
    check(GL.padPrompts(pn) ~= nil and P ~= nil, "X held past the hold on the hammer: place mode is on (FocusManager's own hold)")
    if not P then return end
    local _, _, mstr = ZMS.Layout.dragShape(P.items, P.L.ctx)
    check(P.mask == mstr and S.geoLast ~= nil, "place mode's ghost is the hammer's mask as it lies", tostring(P.mask))
    S.R.padX0, S.R.padMask0 = P.x, P.mask
    pcall(Focus.dispatchJoypadDir, S.cw(), "right", nil)
    local edge = P.x + P.w >= P.L.cols
    check(P.x == S.R.padX0 + 1 or (edge and P.x == S.R.padX0), "D-pad right moves the ghost a square", S.R.padX0 .. " > " .. P.x)
end)
at(3, function()
    local P = Focus and GL._pad[pn]
    if not P then return end
    S.geoLast = nil
    Focus.qaButton("A", true, pn)
    Focus.dispatchJoypadDown(S.cw(), Joypad.AButton, nil)
    Focus.qaButton("A", nil, pn)
    if P.mask ~= S.R.padMask0 and P.mask ~= nil then check(true, "A turns it a quarter", tostring(S.R.padMask0) .. " > " .. tostring(P.mask))
    else say("not run: A turns it (the turned shape came back as " .. tostring(P.mask) .. ", " .. tostring(P.w) .. " x " .. tostring(P.h) .. "; wider than the grid it is drawn as a box)") end
    S.recStart()
end)
at(30, function()
    S.recStop()
    local P = Focus and GL._pad[pn]
    if not P then return end
    local ok, info = S.outline(S.geoLast, P.ok and ZeD.T.positive or ZeD.T.danger)
    check(ok, "place mode's outline drawn is the turned mask's edges (" .. (P.ok and "green" or "red") .. ")", info)
    S.clearCard(); S.mute(true); shot("4_pad_place"); S.mute(false)
end)
at(2, function()
    local P = Focus and GL._pad[pn]
    if not P then return end
    S.R.padEnd = { x = P.x, y = P.y, ok = P.ok }
    Focus.qaButton("X", false, pn)
end)
at(8, function()
    if not Focus then return end
    Focus.qaButton("X", nil, pn)
    S.geoHook(false)
    check(GL.padPrompts(pn) == nil, "letting X go ends place mode")
    local e = S.R.padEnd
    local last = ZMS.Layout.last[S.keyOf(S.R.bagInv)]
    local pc = last and last.pieceOf[S.R.hammer]
    local mem = ZMS.Layout.memory(p, S.keyOf(S.R.bagInv))
    local m = pc and mem[pc.key]
    if e and e.ok then
        check(m ~= nil and m.x == e.x and m.y == e.y and (m.r or 0) ~= 0, "the hammer is remembered where it was let go, turned",
              m and (m.x .. "," .. m.y .. " r " .. tostring(m.r)) or "nothing remembered")
    elseif e then
        say("the ghost was red where it was let go: nothing moved (" .. tostring(e.x) .. "," .. tostring(e.y) .. ")")
    end
    Det.setLockedMode(Det.MODE_KBM); Det.setLockedMode(nil)
end)

-- ---------------------------------------------------------------------------
-- D. Space counts, a bag in a bag, Arrange, Overflow, Sizes shown, narrowing
-- ---------------------------------------------------------------------------
at(20, function() SV.Rule = 2; S.relayout() end)
S.ensureSteps("Space counts, the pack alone", true)
at(20, function()
    local R, L = S.R, S.layOf(S.R.bagInv)
    local key = S.keyOf(R.bagInv)
    local last = ZMS.Layout.last[key]
    if not (L and last) then say("ERR the pack has no layout"); return end
    local c, r = ZMS.Grids.forContainer(R.bagInv, p)
    -- (its own, or wrapped to a narrow column: the same squares plus less than a row)
    check(last.limited and ((last.cols == c and last.rows == r) or (last.cols < c and last.cols * last.rows >= c * r and last.cols * last.rows < c * r + last.cols)),
          "Space counts: the pack's grid is its own, " .. c .. " x " .. r .. " (or wrapped to the column)", last.cols .. "x" .. last.rows)
    local used = 0
    for _, rep in ipairs(L.list) do if L.kind[rep] == "grid" then used = used + S.nOf(L, rep) end end
    check(L.headLine == getText("UI_ZMS_Squares", tostring(used), tostring(c * r)), "Space counts: the pack's line counts the shapes' squares", tostring(L.headLine))
    if R.purse then
        local pw, ph = ZMS.Grids.fromCapacity(R.purse:getInventory():getCapacity())
        local m = ZMS.Shapes.of(R.purse)
        check(m.n == pw * ph and ((m.w == pw and m.h == ph) or (m.w == ph and m.h == pw)), "a purse in the pack is a block of its own grid, " .. pw .. " x " .. ph, m.str)
        check(L.kind[R.purse] ~= nil and R.purse:getInventory():getItems():size() == 2, "the purse is in the pack's grid with its two things inside")
    end
    R.countA = S.bagCount()
    ZMS.Actions.arrange(R.bagInv, p)
end)
at(60, function()
    local R, L = S.R, S.layOf(S.R.bagInv)
    if not L then return end
    check(S.overlaps(L) == 0, "Arrange: no square is taken twice", S.overlaps(L))
    local last = ZMS.Layout.last[S.keyOf(R.bagInv)]
    local top = last and last.owner[0]
    local most = 0
    for _, rep in ipairs(L.list) do if L.kind[rep] == "grid" then most = math.max(most, S.nOf(L, rep)) end end
    local n0 = top and ZMS.Pack.base(top).n or 0
    check(n0 == most, "Arrange: the biggest shape is packed first, at the top left", (top and S.nameOf(top.rep) or "none") .. " " .. n0 .. " of " .. most)
    check(S.bagCount() == R.countA, "Arrange: nothing left the pack", S.bagCount() .. " of " .. tostring(R.countA))
    R.extra = {}
    local _, rows = ZMS.Grids.forContainer(R.bagInv, p)
    for _ = 1, last and (last.cols * math.max(rows, last.rows)) or 150 do R.extra[#R.extra + 1] = S.give("Base.TinnedBeans", R.bagInv) end
    R.countB = S.bagCount()
end)
at(90, function()
    local R, L = S.R, S.layOf(S.R.bagInv)
    if not L then return end
    local over = 0
    for _, rep in ipairs(L.list) do if L.kind[rep] == "over" then over = over + 1 end end
    check(L.ovHeadY ~= nil and over > 0, "Space counts: a pack stuffed past its squares shows the Overflow strip", over .. " in it")
    check(S.bagCount() == R.countB, "Overflow: nothing left the pack (Overflow: hold)", S.bagCount() .. " of " .. tostring(R.countB))
    local ok = ZMS.Rule.check(R.battery, R.bagInv, p)
    say("the rule on one more thing into the stuffed pack: " .. tostring(ok))
    SV.Rule = 1; S.relayout()
    -- (read back: the add-on reads the world setting each layout, ZMS.Config.spaceCounts)
    check(SandboxVars.ZeDMultiSlot.Rule == 1 and ZMS.Config.spaceCounts() == false, "Sizes shown: the world setting switched (read back)",
          "Rule " .. tostring(SandboxVars.ZeDMultiSlot.Rule) .. ", spaceCounts " .. tostring(ZMS.Config.spaceCounts()))
end)
S.ensureSteps("Sizes shown", true)
at(20, function()
    local R, L = S.R, S.layOf(S.R.bagInv)
    local last = ZMS.Layout.last[S.keyOf(R.bagInv)]
    check(last ~= nil and last.limited == false, "Sizes shown: the add-on's own layout of the pack has no limit",
          last and ("limited " .. tostring(last.limited) .. ", " .. last.cols .. " across") or "no layout")
    if not L then say("ERR Sizes shown: the pack's column is not on screen (ZeD's drawing not read)"); return end
    local marked = 0
    for _, it in ipairs(R.extra or {}) do if ZMS.Layout.noFit[it] then marked = marked + 1 end end
    -- (in a narrow column a thing wider than every turn of it fits nowhere, so it waits in Overflow: the purse,
    -- 6 x 6, in a 4-wide column. Only such things may be there.)
    local over, wide = {}, 0
    for _, rep in ipairs(L.list) do
        if L.kind[rep] == "over" then
            local m = ZMS.Shapes.pieceShape(rep)
            if math.min(m.w, m.h) > L.cols then wide = wide + 1 else over[#over + 1] = S.nameOf(rep) end
        end
    end
    check(#over == 0 and L.fixedRows == nil, "Sizes shown: the grid as long as it needs, Overflow only for things wider than the column ("
          .. wide .. " of them, " .. L.cols .. " across)", "fixed rows " .. tostring(L.fixedRows) .. ", in Overflow: " .. table.concat(over, ", "))
    check(marked > 0, "Sizes shown: what would not fit carries the would-not-fit mark", marked .. " marked")
    for _, it in ipairs(R.extra or {}) do pcall(function() local c = it:getContainer(); if c then c:DoRemoveItem(it) end end) end
    S.relayout()
end)
-- narrowing the Character window (Sizes shown: the grid is as wide as the column). With the pack as the one main
-- grid the window already sits at its minimum width, so it is widened first and then narrowed back to where it was:
-- the narrowing is the second half.
S.ensureSteps("before narrowing")
function S.spotsNow(L)
    local t = {}
    for _, rep in ipairs(L.list) do if L.kind[rep] == "grid" then t[rep] = { L.sqx[rep], L.sqy[rep] } end end
    return t
end
function S.memKept(what)
    local R = S.R
    local mem, changed = ZMS.Layout.memory(p, S.keyOf(R.bagInv)), {}
    for k, v in pairs(R.mem0 or {}) do
        local m = mem[k]
        if not (m and m.x == v[1] and m.y == v[2] and m.r == v[3]) then changed[#changed + 1] = k end
    end
    check(#changed == 0, what .. ": every remembered spot is kept", table.concat(changed, " "))
end
at(20, function()
    local R, L, w = S.R, S.layOf(S.R.bagInv), S.cw()
    if not (L and w) then say("not run: narrowing (the pack is not on screen)"); return end
    R.cols0, R.count0, R.spot0, R.mem0 = L.cols, S.bagCount(), S.spotsNow(L), {}
    for k, v in pairs(ZMS.Layout.memory(p, S.keyOf(R.bagInv))) do R.mem0[k] = { v.x, v.y, v.r } end
    R.width0 = w:getWidth()
    local sw = getCore():getScreenWidth()
    local want = math.min(math.floor(R.width0 * 1.6), sw - w:getX() - ZeD.T.px(8))
    w:setWidth(want)
    if w.onResize then pcall(w.onResize, w) end
    say("narrowing: the window " .. R.width0 .. " px (its minimum " .. tostring(w.minimumWidth) .. "), widened to " .. w:getWidth()
        .. " first; the pack " .. L.cols .. " squares across")
end)
at(60, function()
    local R, L = S.R, S.layOf(S.R.bagInv)
    if not (R.cols0 and L) then if R.cols0 then say("ERR the pack left the screen when the window widened") end; return end
    R.colsWide = L.cols
    check(L.cols > R.cols0, "widening the window: the pack's grid is wider", R.cols0 .. " > " .. L.cols)
    check(S.bagCount() == R.count0 and S.overlaps(L) == 0, "widening: nothing left the pack, no square taken twice")
    S.memKept("widening")
    -- remember the spots as they are in the wide grid, then narrow
    R.mem0 = {}
    for k, v in pairs(ZMS.Layout.memory(p, S.keyOf(R.bagInv))) do R.mem0[k] = { v.x, v.y, v.r } end
    local w = S.cw()
    if w then w:setWidth(R.width0); if w.onResize then pcall(w.onResize, w) end end
end)
at(60, function()
    local R, L = S.R, S.layOf(S.R.bagInv)
    if not (R.colsWide and L) then if R.colsWide then say("ERR the pack left the screen when the window narrowed") end; return end
    check(L.cols < R.colsWide, "narrowing the window: the pack's grid is narrower", R.colsWide .. " > " .. L.cols)
    check(S.bagCount() == R.count0, "narrowing: nothing left the pack", S.bagCount() .. " of " .. R.count0)
    check(S.overlaps(L) == 0, "narrowing: the narrower grid has no square taken twice")
    S.memKept("narrowing (things past the edge are drawn in a gap for now)")
    local moved = {}
    for rep, s in pairs(R.spot0) do if L.sqx[rep] ~= s[1] or L.sqy[rep] ~= s[2] then moved[#moved + 1] = S.nameOf(rep) end end
    check(#moved == 0 and L.cols == R.cols0, "narrowing back: every thing is on the square it had before the widening", table.concat(moved, ", "))
end)

-- ---------------------------------------------------------------------------
-- E. labels, read from what the cells draw (Space counts on, the pack arranged)
-- ---------------------------------------------------------------------------
at(10, function()
    local R = S.R
    SV.Rule = 2
    for _, it in ipairs({ R.axe, R.knife, R.hammer }) do
        pcall(function() it:setCondition(math.floor(it:getConditionMax() * 0.6)) end)
    end
    ZMS.Actions.arrange(R.bagInv, p)
    S.relayout()
    S.mouseAway()
end)
S.ensureSteps("labels", true)
at(20, function() S.parkPointer() end)
-- (Nov 18 2026, the director: "move status and numbers back to icon tile". The weight, the condition strip and a
-- stack's count are all on the shape's FIRST square, the picture's, laid out as ZeD's own tile; the other squares
-- carry only the tint and the lines. Read from what the cell draws, with a little slack for the outline.)
function S.labelCheck(item, what)
    local L = S.layOf(S.R.bagInv)
    local ax, cy, g = S.cellAt(L, item)
    if not ax then say("ERR " .. what .. ": its cell is not on screen (labels not read)"); return end
    local px = ZeD.T.px
    local fx, fy, sq = ax + g.fx, cy + g.fy, g.cell
    local wt = string.format("%.1f", item:getUnequippedWeight() or 0)
    local hit, elsewhere = nil, nil
    for _, t in ipairs(S.rec.texts) do
        if t[1] == wt then
            local tw = ZeD.TM:MeasureStringX(t[4], wt)
            if t[2] + tw <= fx + sq + 1 and t[2] + tw >= fx + sq / 2 and t[3] >= fy - 1 and t[3] < fy + sq / 3 then hit = t
            elseif t[2] >= ax and t[2] < ax + g.bw and t[3] >= cy and t[3] < cy + g.bh then elsewhere = t end
        end
    end
    check(hit ~= nil, what .. ": the weight " .. wt .. " is drawn at the top right of the picture's square",
          elsewhere and ("drawn at " .. (elsewhere[2] - ax) .. "," .. (elsewhere[3] - cy) .. " in the cell instead") or "")
    local cond = nil
    for _, q in ipairs(S.rec.rects) do
        if q[1] >= fx - 1 and q[1] < fx + px(6) and q[2] >= fy + sq / 2 and q[2] < fy + sq and q[3] > sq / 2 and q[3] <= sq + 1 then cond = q end
    end
    if cond then check(true, what .. ": the condition strip is drawn along the picture's square's foot")
    else say("not read: " .. what .. "'s condition strip (no rect at the picture's square's foot; see the pictures)") end
end
at(3, function()
    local R = S.R
    do  -- (Nov 18 2026, the director's "taller grids": the pack's own grid, at most 8 across, keeps its squares;
        -- a grid wider than the column wraps to it, never shrinks: QA zms6 had 67 px at 4K and 21 at the Deck)
        local L0 = S.layOf(R.bagInv)
        local full = ZeD.T.px(52)
        if L0 then check(L0.cell >= math.floor(full * ZMS.Config.SCALE) - 1, "Space counts: the pack's " .. L0.cols .. "-wide grid keeps its squares (no shrink to fit)",
                         L0.cell .. " px, ZeD's " .. full) end
        local c0, r0 = ZMS.Grids.forContainer(R.bagInv, getPlayer())
        local last = ZMS.Layout.last[S.keyOf(R.bagInv)]
        if last then check(last.cols * last.rows >= c0 * r0 and last.cols * last.rows < c0 * r0 + last.cols,
                           "Space counts: the wrapped grid has the pack's squares, plus less than a row",
                           last.cols .. " x " .. last.rows .. " for " .. c0 .. " x " .. r0) end
    end
end)
-- each thing brought into view, then what it draws recorded and read
for _, k in ipairs({ "axe", "hammer", "knife" }) do
    local kk = k
    S.bring(kk, function() return S.R[kk] end)
    at(20, function() S.parkPointer(); S.recStart() end)
    at(3, function() S.recStop(); S.labelCheck(S.R[kk], kk) end)
end
function S.sharedRep()
    local L = S.layOf(S.R.bagInv)
    for _, it in ipairs(L and L.list or {}) do
        local st = L.stacks[it]
        if st and st.count > 1 and L.kind[it] == "grid" then return it end
    end
    return nil
end
S.bring("the shared square", S.sharedRep)
at(20, function() S.parkPointer(); S.recStart() end)
at(3, function()
    S.recStop()
    local L = S.layOf(S.R.bagInv)
    local rep = S.sharedRep()
    if not rep then say("ERR no shared square in the pack (the count not read)"); return end
    local ax, cy, g = S.cellAt(L, rep)
    if not ax then say("ERR the shared square is not on screen"); return end
    local s, hit = "(" .. L.stacks[rep].count .. ")", false
    for _, t in ipairs(S.rec.texts) do
        if t[1] == s and t[2] >= ax + g.fx and t[2] < ax + g.fx + g.cell and t[3] >= cy + g.fy and t[3] < cy + g.fy + g.cell then hit = true end
    end
    if hit then check(true, "the count " .. s .. " is drawn on the picture's square (" .. S.nameOf(rep) .. ")") else say("not read: the count " .. s .. " (not drawn by drawText on the picture's square; see the pictures)") end
end)
at(1, function() S.scrollTop() end)

-- ---------------------------------------------------------------------------
-- F. themes: Dark, Light, High contrast
-- ---------------------------------------------------------------------------
function S.themeCheck(base)
    S.recStop()
    local axe, L = S.R.axe, S.layOf(S.R.bagInv)
    local T = ZeD.T
    check(T.baseKey == base, "theme " .. base .. " is on", tostring(T.baseKey))
    local ax, cy, g = S.cellAt(L, axe)
    if not ax then say("ERR the axe is not on screen (theme " .. base .. " not read)"); return end
    local r, gg, b = ZeD.GridTint.of(T, axe:getTex(), true)
    if not r then check(false, base .. ": the axe has a baked tint"); return end
    local hi, lo = math.max(r, gg, b), math.min(r, gg, b)
    local rule = ZeD.GridTint.RULES[base]
    check(rule and near((hi + lo) / 2, rule.l, 0.03), base .. ": the axe's tint is at the theme's lightness", string.format("%.2f of %.2f", (hi + lo) / 2, rule and rule.l or -1))
    local f, gp, e = g.fill, g.gaps, g.edges
    check(f[1] and S.findRect(ax + f[1], cy + f[2], f[3], f[4], r, gg, b) ~= nil, base .. ": its squares are filled with the tint")
    check(gp[1] and S.findRect(ax + gp[1], cy + gp[2], gp[3], gp[4], r * 0.8, gg * 0.8, b * 0.8) ~= nil, base .. ": the lines inside are one shade darker (0.8)")
    check(e[1] and S.findRect(ax + e[1], cy + e[2], e[3], e[4], r * 0.45, gg * 0.45, b * 0.45) ~= nil, base .. ": the outline is dark (0.45)")
end
S.ensureSteps("themes", true)
for _, base in ipairs({ "dark", "light", "hicon" }) do
    local bk = base
    at(10, function() ZeD.applyTheme(bk, S.was.theme[2], S.was.theme[3]); S.mouseAway() end)
    S.bring("the axe (theme " .. bk .. ")", function() return S.R.axe end)
    at(40, function() S.recStart() end)
    at(3, function() S.themeCheck(bk) end)
    at(30, function() S.forPicture(); shot("theme_" .. bk); S.mute(false) end)
end
at(5, function() ZeD.applyTheme("dark", S.was.theme[2], S.was.theme[3]); S.scrollTop() end)   -- (back to Dark for the pictures)

-- ---------------------------------------------------------------------------
-- G. an old 0.1 save: spots with no version stamp
-- ---------------------------------------------------------------------------
S.ensureSteps("old save", true)
at(20, function()
    local R = S.R
    local key = S.keyOf(R.bagInv)
    local last, L = ZMS.Layout.last[key], S.layOf(R.bagInv)
    local pc = last and last.pieceOf[R.axe]
    if not (pc and L) then say("ERR the axe has no piece in the pack"); return end
    -- a spot that is free for the axe, as far from where it is as there is (bottom right first)
    local m = ZMS.Pack.base(pc)
    local fx, fy = nil, nil
    for y = last.rows - m.h, 0, -1 do
        for x = last.cols - m.w, 0, -1 do
            if not fx and (x ~= L.sqx[R.axe] or y ~= L.sqy[R.axe]) and ZMS.Layout.canPlace({ R.axe }, L.ctx, x, y, m.w, m.h, m.str) == true then fx, fy = x, y end
        end
    end
    if not fx then say("ERR no spot to fake for the axe"); return end
    R.fake = { x = fx, y = fy }
    R.fakeTbl = { [key] = { [pc.key] = { x = fx, y = fy } } }
    local md = p:getModData()
    md.ZMS_Places, md.ZMS_PlacesV = R.fakeTbl, nil
    R.countG = S.bagCount()
    say("0.1's memory faked: the axe at " .. fx .. "," .. fy .. ", no version stamp")
    GL.dirty(nil)
end)
at(60, function()
    local R, L = S.R, S.layOf(S.R.bagInv)
    local md = p:getModData()
    if not (R.fake and L) then return end
    check(md.ZMS_PlacesV == ZMS.Layout.PLACES_V and md.ZMS_Places ~= R.fakeTbl, "old save: 0.1's spots are forgotten once (the version stamp is set)", tostring(md.ZMS_PlacesV))
    check(not (L.sqx[R.axe] == R.fake.x and L.sqy[R.axe] == R.fake.y), "old save: the axe is placed fresh, not on 0.1's spot", tostring(L.sqx[R.axe]) .. "," .. tostring(L.sqy[R.axe]))
    check(S.bagCount() == R.countG and L.ovHeadY == nil, "old save: nothing left the pack, nothing in Overflow", S.bagCount() .. " of " .. tostring(R.countG))
    R.freshAt = { L.sqx[R.axe], L.sqy[R.axe] }
    GL.dirty(nil)
end)
at(40, function()
    local R, L = S.R, S.layOf(S.R.bagInv)
    if not (R.freshAt and L) then return end
    check(L.sqx[R.axe] == R.freshAt[1] and L.sqy[R.axe] == R.freshAt[2], "old save: the next layout keeps the new spots (forgotten only once)")
end)

-- ---------------------------------------------------------------------------
-- H. pictures: the packed pack, the whole screen, ZeD setup's group
-- ---------------------------------------------------------------------------
at(10, function() SV.Rule = 2; ZMS.Actions.arrange(S.R.bagInv, p); S.relayout() end)
-- the packed pack beside the inventory: both columns
S.ensureSteps("the packed-pack picture", false)
-- (what the pictures must show: the pack's big things on screen)
function S.packedCheck(what, keys)
    keys = keys or { "axe", "rifle", "bat1", "hammer", "pistol" }
    local miss = {}
    for _, k in ipairs(keys) do if S.R[k] and S.R[k]:getContainer() == S.R.bagInv and not S.zone(S.R[k]) then miss[#miss + 1] = k end end
    check(#miss == 0, what .. ": the pack's " .. table.concat(keys, ", ") .. " are on screen", table.concat(miss, ", "))
end
at(10, function() S.stageTop(S.R.bagInv, { "axe", "rifle", "bat1", "hammer", "pistol" }) end)
at(30, function() S.parkPointer(); S.packedCheck("packed-pack picture") end)
at(30, function() S.forPicture(); shot("2_packed_bag"); S.mute(false) end)
-- THE WHOLE SCREEN (the director, Nov 17: "show both world and personal, and with a few containers open to show
-- multi-column"; retake: within the weight limits, nothing in Overflow, no debug overlay, the pack wider): Dark; the
-- Character window with the pack (a lighter mix, 30-35 kg and within its limit) and a school bag held in the hand as
-- Loot columns; the World window with a duffel bag and a toolbox set down beside the character, and the Ground, as
-- columns; every column a grid, Sizes shown; the windows low on the screen so the character and the world show above.
function S.giveAll(list, into)
    for _, ft in ipairs(list) do if getScriptManager():FindItem(ft) then S.give(ft, into) end end
end
function S.squaresUsed(inv)
    local pieces = ZMS.Cells.build(inv:getItems(), p, false)
    local n = 0
    for _, pc in ipairs(pieces) do n = n + ZMS.Pack.base(pc).n end
    local c, r = ZMS.Grids.forContainer(inv, p)
    return n, c * r
end
function S.kg(inv)
    local w, cap = 0, 0
    pcall(function() w = inv:getCapacityWeight() end)
    pcall(function() cap = inv:getEffectiveCapacity(p) end)
    if not cap or cap <= 0 then pcall(function() cap = inv:getCapacity() end) end
    return w, cap
end
-- a bag set down on a square beside the character (the World window lists a bag on the ground as its own container)
function S.setDown(ft, dx, dy, fill)
    if not getScriptManager():FindItem(ft) then say("ERR no item type " .. ft); return nil end
    local sq = getCell():getGridSquare(math.floor(p:getX()) + dx, math.floor(p:getY()) + dy, math.floor(p:getZ()))
    if not sq then return nil end
    local it = instanceItem(ft)
    if not it then return nil end
    it:getModData().ZeDQA_spawned = true
    if fill and it.getInventory then S.giveAll(fill, it:getInventory()) end
    local ok = pcall(function() sq:AddWorldInventoryItem(it, 0.5, 0.5, 0) end)
    if not ok then return nil end
    S.worldItems = S.worldItems or {}
    S.worldItems[#S.worldItems + 1] = it
    return it
end
-- THE DEBUG OVERLAY at the bottom right is vanilla's ISVersionWaterMark (WaterMarkUI, media/lua/client/ISUI/
-- ISVersionWaterMark.lua, added on OnGameStart, kept in no global): its revButton is the build line ("42.22.2
-- pzBullet(...)"), it draws the "x: , y: , z: ; WxH@fps" line when isDebugEnabled() (-debug), and one line per cheat
-- set on the player (IGUI_CheatPanel_*: Invisible, God Mode). No debug option governs it, so for the pictures its
-- class render is wrapped to hide the panel (children with it), and shown again after.
function S.overlay(off)
    if off then
        if not WaterMarkUI then say("not run: hiding the build line (WaterMarkUI is not loaded)"); return end
        if not S.wmOld then
            S.wmOld = WaterMarkUI.render
            WaterMarkUI.render = function(self)
                S.wmPanel = self
                if S.wmHide then self:setVisible(false); return end
                return S.wmOld(self)
            end
        end
        S.wmHide = true
    else
        S.wmHide = false
        if S.wmOld then WaterMarkUI.render = S.wmOld; S.wmOld = nil end
        if S.wmPanel then pcall(function() S.wmPanel:setVisible(true) end) end
    end
end
-- the debug options whose names could be about that line, logged (none turns it off: the panel reads isDebugEnabled)
function S.logDebugOptions()
    local names = {}
    pcall(function()
        local D = getDebugOptions()
        for i = 0, D:getOptionCount() - 1 do
            local n = tostring(D:getOptionByIndex(i):getName())
            local l = string.lower(n)
            if string.find(l, "version", 1, true) or string.find(l, "watermark", 1, true) or string.find(l, "coord", 1, true)
               or string.find(l, "fps", 1, true) or string.find(l, "cheat", 1, true) or string.find(l, "overlay", 1, true) then
                names[#names + 1] = n
            end
        end
    end)
    say("debug options named like the overlay: " .. (#names > 0 and table.concat(names, ", ") or "none"))
end
-- the player's cheats off for the pictures (Invisible, God Mode draw lines on the overlay), zombies kept off instead
function S.cheats(off)
    if off then
        S.was.cheat = S.was.cheat or {}
        pcall(function() S.was.cheat.inv = p:isInvisible() end)
        pcall(function() S.was.cheat.god = p:isGodMod() end)
        pcall(function() S.was.cheat.zda = p:isZombiesDontAttack() end)
        pcall(function() p:setInvisible(false) end)
        pcall(function() p:setGodMod(false) end)
        pcall(function() p:setZombiesDontAttack(true) end)
        say("for the pictures: invisible " .. tostring(S.was.cheat.inv) .. " > false, god mode " .. tostring(S.was.cheat.god)
            .. " > false, zombies don't attack " .. tostring(S.was.cheat.zda) .. " > true")
    elseif S.was.cheat then
        local c = S.was.cheat
        if c.inv ~= nil then pcall(function() p:setInvisible(c.inv) end) end
        if c.god ~= nil then pcall(function() p:setGodMod(c.god) end) end
        if c.zda ~= nil then pcall(function() p:setZombiesDontAttack(c.zda) end) end
        S.was.cheat = nil
    end
end
function S.showcase() S.forPicture(); S.overlay(true) end
-- the weight and Overflow of every column shown
function S.columnsCheck(what)
    local list = { { "the pack", S.R.bagInv, S.content() } }
    if S.R.bag2 then list[#list + 1] = { "the school bag", S.R.bag2:getInventory(), S.content() } end
    local ww = ZeD_WorldWindow.getWindow(pn)
    local wc = ww and ww._mainContent
    for _, g in ipairs({ S.R.ground1, S.R.ground2 }) do if g then list[#list + 1] = { S.nameOf(g), g:getInventory(), wc } end end
    pcall(function() list[#list + 1] = { "the Ground", ISInventoryPage.GetFloorContainer(pn), wc } end)
    local heavy, over, notes = {}, {}, {}
    for _, e in ipairs(list) do
        local name, inv, panel = e[1], e[2], e[3]
        if name ~= "the Ground" then
            local kg, cap = S.kg(inv)
            notes[#notes + 1] = name .. " " .. string.format("%.1f / %.0f kg", kg, cap)
            if cap > 0 and kg > cap then heavy[#heavy + 1] = name end
        end
        local L = panel and GL.layoutOf(panel, inv)
        if L and L.ovHeadY ~= nil then
            -- (Nov 18 2026, bigger squares: a thing wider than every turn of it fits no narrow column, so it waits in
            -- Overflow by the rule, as in Sizes shown above: a bag set down on the Ground. Only the others count.)
            local n, wide = 0, 0
            for _, rep in ipairs(L.list) do
                if L.kind[rep] == "over" then
                    local ok, m = pcall(ZMS.Shapes.pieceShape, rep)
                    if ok and m and math.min(m.w, m.h) > L.cols then wide = wide + 1 else n = n + 1 end
                end
            end
            if wide > 0 then say(what .. ": " .. name .. " has " .. wide .. " thing(s) wider than its column in Overflow (allowed)") end
            if n > 0 then over[#over + 1] = name .. " (" .. n .. ")" end
        end
    end
    local pk = S.kg(p:getInventory())
    notes[#notes + 1] = "the character " .. string.format("%.1f / %.0f kg", pk, p:getMaxWeight())
    say(what .. ": " .. table.concat(notes, ", "))
    check(#heavy == 0, what .. ": every column is within its weight limit", table.concat(heavy, ", "))
    check(#over == 0, what .. ": nothing in Overflow in any column", table.concat(over, ", "))
end
at(5, function()
    local R = S.R
    S.logDebugOptions()
    -- the pack: a lighter mix (no heavy blocks): out go the purse, the bottle, the second bat; in a pistol; then cans
    -- (and shells near the top) until it holds 30 to 35 kg, within its limit
    for _, it in ipairs({ R.purse, R.bottle, R.bat2 }) do pcall(function() local c = it:getContainer(); if c then c:DoRemoveItem(it) end end) end
    R.pistol = S.give("Base.Pistol", R.bagInv)
    local _, cap = S.kg(R.bagInv)
    local hi = math.min(35, cap - 0.5)
    local lo = math.min(30, hi - 2)
    local n = 0
    while n < 120 do
        local kg = S.kg(R.bagInv)
        if kg >= lo then break end
        if kg + 0.8 <= hi then S.give("Base.TinnedBeans", R.bagInv) else S.give("Base.ShotgunShells", R.bagInv) end
        n = n + 1
    end
    local kg = S.kg(R.bagInv)
    local used, all = S.squaresUsed(R.bagInv)
    check(kg >= lo and kg <= hi, "the pack is staged at " .. string.format("%.1f", kg) .. " kg (" .. string.format("%.0f", lo) .. " to "
          .. string.format("%.0f", hi) .. ", its limit " .. string.format("%.0f", cap) .. ")", used .. " of " .. all .. " squares")
    ZMS.Actions.arrange(R.bagInv, p)
    -- a second bag held in the hand (held: it takes no room in the pockets, and it is in the Character window's bag list)
    R.bag2 = S.give("Base.Bag_Schoolbag")
    if R.bag2 then
        S.giveAll({ "Base.Hammer", "Base.KitchenKnife", "Base.TinnedBeans", "Base.TinnedBeans", "Base.Battery" }, R.bag2:getInventory())
        pcall(function() R.was2nd = p:getSecondaryHandItem() end)
        pcall(function() p:setSecondaryHandItem(R.bag2) end)
    end
    -- two bags set down beside the character, for the World window's columns
    R.ground1 = S.setDown("Base.Bag_DuffelBag", 1, 0, { "Base.Axe", "Base.Shotgun", "Base.BaseballBat", "Base.TinnedBeans", "Base.TinnedBeans" })
    R.ground2 = S.setDown("Base.Toolbox", 0, 1, { "Base.Hammer", "Base.Screwdriver", "Base.Saw", "Base.Wrench", "Base.Pliers" })
    say("set down beside the character: " .. tostring(R.ground1 and S.nameOf(R.ground1)) .. ", " .. tostring(R.ground2 and S.nameOf(R.ground2)))
    S.cheats(true)
    ZeD.applyTheme("dark", S.was.theme[2], S.was.theme[3])
    SV.Rule = 1
    S.relayout()
end)
at(60, function()
    local R, w = S.R, S.cw()
    if not w then return end
    -- the Character window: out of the pack-only view, then the pack and the school bag as Loot columns, the
    -- pockets' column hidden (the main column's own toggle, only while a bag column is up)
    pcall(ZeD_CharacterWindow.closeColumns, w)
    local okR = pcall(ZeD_Window.resetLayout, nil, pn)
    say("windows reset to their default places and sizes (ZeD_Window.resetLayout) " .. tostring(okR))
    w._viewedContainer, w._activeContainer, w._mainVisible = nil, 1, true
    if w._activeTab ~= "loot" then S.tab("loot") end
    local a = ZeD_CharacterWindow.toggleColumn(R.bagInv, pn)
    local b = R.bag2 and ZeD_CharacterWindow.toggleColumn(R.bag2:getInventory(), pn)
    if a and b then ZeD_CharacterWindow.toggleColumn(S.inv, pn) end
    for _, inv in ipairs({ R.bagInv, R.bag2 and R.bag2:getInventory() }) do IR.setGridKey(S.keyOf(inv), true, p) end
    say("Character window columns: the pack " .. tostring(a) .. ", the school bag " .. tostring(b) .. ", the pockets' column " .. tostring(w._mainVisible and "shown" or "hidden"))
    -- the World window: open on Loot
    local ww = ZeD_WorldWindow and ZeD_WorldWindow.getWindow and ZeD_WorldWindow.getWindow(pn)
    if not (ww and ww:isVisible()) then pcall(ZeD_WorldWindow.open, pn) end
    ww = ZeD_WorldWindow.getWindow(pn)
    if ww then
        S.was.wrect = S.was.wrect or { ww:getX(), ww:getY(), ww:getWidth(), ww:getHeight() }
        if ww._activeTab ~= "loot" then pcall(ZeD_WorldWindow.openTab, pn, "loot", false) end
    end
end)
at(40, function()
    local R = S.R
    local done = {}
    for _, g in ipairs({ R.ground1, R.ground2 }) do
        local inv = g and g:getInventory()
        if inv then
            IR.setGridKey(S.keyOf(inv), true, p)
            done[#done + 1] = S.nameOf(g) .. " " .. tostring(ZeD_WorldWindow.toggleColumn(inv, pn))
        end
    end
    pcall(function() IR.setGridKey(S.keyOf(ISInventoryPage.GetFloorContainer(pn)), true, p) end)
    say("World window columns: " .. table.concat(done, ", ") .. ", and the Ground")
    S.relayout()
end)
-- the windows where ZeD puts them by default (ZeD_Window.resetLayout, the wheel's "Reset both windows", run before
-- the columns open, as it closes them), never placed or sized here; then Arrange on every column shown
at(40, function()
    local R = S.R
    local list = { R.bagInv, R.bag2 and R.bag2:getInventory(), R.ground1 and R.ground1:getInventory(), R.ground2 and R.ground2:getInventory() }
    pcall(function() list[#list + 1] = ISInventoryPage.GetFloorContainer(pn) end)
    local n = 0
    for _, inv in pairs(list) do if inv then IR.setGridKey(S.keyOf(inv), true, p); ZMS.Actions.arrange(inv, p); n = n + 1 end end
    say("Arrange run on " .. n .. " columns, each as a grid")
    S.relayout()
    S.showcase()
end)
at(40, function()
    local R, c = S.R, S.content()
    local cols = c and c._colStates and #c._colStates or 0
    check(cols >= 2 and S.shown(R.bagInv), "full screen: the Character window shows Loot columns, the pack's grid among them", cols .. " columns")
    local wws = ZeD_WorldWindow.getWindow(pn)
    local wc = wws and wws._mainContent
    local wcols = wc and wc._colStates and #wc._colStates or 0
    check(wws ~= nil and wws:isVisible() and wcols >= 2, "full screen: the World window is up with Loot columns", wcols .. " columns")
    local Lb = S.layOf(R.bagInv)
    check(Lb ~= nil and Lb.shapes == true and not ZMS.Config.spaceCounts(), "full screen: the pack's column is a shaped grid, Sizes shown",
          Lb and (Lb.cols .. " squares across") or "")
    S.columnsCheck("full screen")
    S.packedCheck("full-screen picture", { "axe", "rifle" })   -- (default windows: the biggest, which Arrange puts first; the rest may sit below)
    S.showcase()
end)
at(30, function() S.showcase(); shot("1_full_screen"); S.mute(false) end)
-- the cover: the same packed pack, Dark theme, as the main grid, close and clear
at(5, function()
    local R, w = S.R, S.cw()
    pcall(function() local ww = ZeD_WorldWindow.getWindow(pn); ZeD_WorldWindow.closeColumns(ww) end)
    if w then pcall(ZeD_CharacterWindow.closeColumns, w); w._viewedContainer, w._activeContainer, w._mainVisible = nil, 1, true end
    SV.Rule = 2
    ZMS.Actions.arrange(R.bagInv, p)
    S.relayout()
end)
S.ensureSteps("the dark cover picture")
at(5, function()
    local w = S.cw()
    local _ = w
    -- (the default place and size, as for the full screen: nothing sized by hand)
    S.stageTop(S.R.bagInv, { "axe", "rifle", "bat1", "hammer", "pistol" })
    S.showcase()
end)
at(40, function()
    check(ZeD.T.baseKey == "dark", "cover: the Dark theme is on", tostring(ZeD.T.baseKey))
    local kg, cap = S.kg(S.R.bagInv)
    check(cap > 0 and kg <= cap, "cover: the pack is within its weight limit", string.format("%.1f / %.0f kg", kg, cap))
    local L = S.layOf(S.R.bagInv)
    check(L ~= nil and L.ovHeadY == nil, "cover: nothing in the pack's Overflow")
    S.packedCheck("dark cover picture")
    S.showcase()
end)
at(30, function() S.showcase(); shot("6_cover_dark"); S.mute(false) end)
at(5, function()
    S.overlay(false)
    S.cheats(false)
    -- (the theme stays Dark for ZeD setup's picture; I puts the player's back)
    local w, r0 = S.cw(), S.was.rect
    if w and r0 then w:setX(r0[1]); w:setY(r0[2]); w:setWidth(r0[3]); w:setHeight(r0[4]); if w.onResize then pcall(w.onResize, w) end end
    local ww, wr = ZeD_WorldWindow.getWindow(pn), S.was.wrect
    if ww and wr then ww:setX(wr[1]); ww:setY(wr[2]); ww:setWidth(wr[3]); ww:setHeight(wr[4]); if ww.onResize then pcall(ww.onResize, ww) end end
    if ww and not S.was.worldShown then ww:setVisible(false) end
    S.mouseAway()
end)
-- ZeD setup, as the window menu's ZeD setup opens it in game (the pause screen's Options): the steps go on, as they
-- run on OnTickEvenPaused
at(10, function()
    local WM, D = ZeD.WindowMenu, ZeD.DpadWheels
    local ok = false
    if WM and WM.openSetup then ok = pcall(WM.openSetup, S.cw())
    elseif D and D.H and D.H.openSetup then ok = pcall(D.H.openSetup, p, pn) end
    S.R.setupAsked = ok
    if not ok then say("not run: ZeD setup's picture (no opener found)") end
end)
at(45, function()
    if not S.R.setupAsked then return end
    local MM = ZeD.MainMenu
    local ow = MM and MM.pauseOpts
    check(ow ~= nil and MM.pauseView == "options", "ZeD setup is open (the pause screen's Options)", tostring(MM and MM.pauseView))
    if not ow then return end
    ow.pageIdx = 1
    local top = nil
    for _, b in ipairs(ow._specs or {}) do
        if b.rowRef and b.rowRef.zedOwner == "ZeDMultiSlot" and b.ry and (not top or b.ry < top) then top = b.ry end
    end
    check(top ~= nil, "the Multi-slot group's rows are on ZeD setup's first page")
    if top then ow.scroll = math.max(0, top - ZeD.T.px(70)) end
end)
at(30, function() if S.R.setupAsked then S.forPicture(); shot("5_setup_group") end end)
at(5, function()
    if not S.R.setupAsked then return end
    local MM = ZeD.MainMenu
    pcall(function() MM.pauseOpts:close() end)
    pcall(function() if MainScreen.instance and MainScreen.instance:isVisible() then ZeD.openPauseScreen() end end)
end)
at(30, function()
    if not S.R.setupAsked then return end
    local up = false
    pcall(function() up = MainScreen.instance:isVisible() end)
    check(not up, "ZeD setup and the pause screen closed again")
end)

-- ---------------------------------------------------------------------------
-- I. put everything back
-- ---------------------------------------------------------------------------
at(30, function()
    local R, c = S.R, S.content()
    if c and c._drag then pcall(function() c._drag:cancel() end) end
    pcall(GL.padCancel, pn)
    if Focus then Focus.qaButton("X", nil, pn); Focus.qaButton("A", nil, pn) end
    if Det then Det.setLockedMode(nil) end
    S.geoHook(false)
    S.recUnhook()
    S.pointUnhook()
    S.mute(false)
    pcall(function() local w0 = S.cw(); if w0 then ZeD_CharacterWindow.closeColumns(w0); w0._viewedContainer, w0._activeContainer, w0._mainVisible = nil, 1, true end end)
    pcall(function() if R.bag then p:removeWornItem(R.bag) end end)
    pcall(function() if R.wasBack and R.loc then p:setWornItem(R.loc, R.wasBack) end end)
    pcall(function() if R.bag2 then p:setSecondaryHandItem(R.was2nd) end end)
    S.overlay(false)
    S.cheats(false)
    for _, it in ipairs(S.items) do
        pcall(function() local ct = it:getContainer(); if ct then ct:DoRemoveItem(it) end end)
    end
    S.unparkPockets()
    pcall(function() ZeD_WorldWindow.closeColumns(ZeD_WorldWindow.getWindow(pn)) end)
    -- the bags set down beside the character, taken off the ground
    for _, it in ipairs(S.worldItems or {}) do
        pcall(function()
            local wo = it:getWorldItem()
            if wo then
                local sq = wo:getSquare()
                if sq then sq:transmitRemoveItemFromSquare(wo) end
                wo:removeFromWorld()
                wo:removeFromSquare()
            end
        end)
    end
    say("took " .. #(S.worldItems or {}) .. " bags off the ground")
    SV.Rule, SV.Overflow, SV.Nest = S.was.sv and S.was.sv.Rule or 1, S.was.sv and S.was.sv.Overflow, S.was.sv and S.was.sv.Nest
    IR.setGridKey("player", S.was.grid, p)
    if S.was.theme then ZeD.applyTheme(S.was.theme[1], S.was.theme[2], S.was.theme[3]) end
    local w, r0 = S.cw(), S.was.rect
    if w and r0 then w:setX(r0[1]); w:setY(r0[2]); w:setWidth(r0[3]); w:setHeight(r0[4]); if w.onResize then pcall(w.onResize, w) end end
    local md = p:getModData()
    md.ZMS_Places, md.ZMS_PlacesV = S.was.places, S.was.placesV
    if S.was.speed then pcall(setGameSpeed, S.was.speed) end
    S.relayout()
    say("cleaned up " .. #S.items .. " things | " .. (S.fails == 0 and "all checks passed" or (S.fails .. " FAILED")))
    say("DONE")
end)

-- the queue, on OnTickEvenPaused (ZeD setup's pause screen stops OnTick)
S.tick = 0
S.ev = Events.OnTickEvenPaused or Events.OnTick
function S.onTick()
    S.tick = S.tick + 1
    for _, s in ipairs(S.steps) do
        if s.n == S.tick then local ok, e = pcall(s.fn); if not ok then say("ERR step " .. s.n .. " " .. tostring(e)) end end
    end
    if S.tick > S.T + 5 then S.ev.Remove(S.onTick) end
end
S.ev.Add(S.onTick)
say("start (" .. S.T .. " ticks)")
