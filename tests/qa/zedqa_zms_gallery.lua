-- ZeD-MultiSlot/tests/qa/zedqa_zms_gallery.lua  (Dec 7 2026): Multi-Slot 1.0's Workshop gallery, shot in game.
-- Hermit, Dec 7: "We need to take new screenshots, hopefully animated screenshots, but our current screenshots are old
-- beta." His picks: drag and drop, turn and Arrange, the controller, bags in bags, the whole screen and ZeD setup; the
-- moving ones framed close on the window.
-- Runs after gallery_v1_c2_common.lua (C2: the 1.0 gallery's helpers and step queue), in Jon Zomboid's world, in the
-- living room of a house in West Point (as gallery_lo10.lua). Manifest zms_gallery.txt.
-- Every moving picture is a run of frames, Zomboid/Screenshots/zgal_<move>_<nn>.png, one per step of the move, taken
-- through the window's own handlers (the pointer fed to the content panel as zedqa_zms2.lua does). The game's
-- screenshot has no pointer, so each frame logs where the pointer is ("ptr <frame> x y up|down", screen pixels) and
-- the pointer is drawn in afterward (tools/gallery). Each frame also logs the Character window's box ("win ...") for
-- the close crop.
-- Moves: drag (the axe picked up, red over the rifle, green in a gap, put down), turn (the rifle turned by R to fit a
-- long gap, put down), arrange (Space counts: an untidy pack packed tight, the biggest things first, one at a time),
-- pad (the pointing hand on the hammer, hold X, the D-pad square by square, A turns it, let go), bag (a school bag
-- dragged into the pack, its own 6 x 5 block). Stills: zgal_full_screen (the game as played), zgal_setup (ZeD setup's
-- Multi-slot inventory group).
-- The run is on a copy of the gallery world (Saves/Sandbox/ZeD-Shots-MultiSlot); the sandbox rule, the input lock,
-- the windows and the things given are put back anyway. grep "ZEDQA zgal".
if not (C2 and C2.make and ZeD and ZeD_CharacterWindow and ZMS and ZMS.Layout and ZeD.GridLayout) then
    print("ZEDQA zgal ERR run gallery_v1_c2_common.lua first, with ZeD-GUI and Multi-Slot on"); print("ZEDQA zgal DONE"); return
end
local Q = C2.make("zgal")
Q.maxMs = 2400000
local p, pn = C2.p, C2.pn
local GL, IR = ZeD.GridLayout, ZeD.InventoryRenderer
local Focus = ZeD.Input and ZeD.Input.Focus
local Det = ZeD.Input and ZeD.Input.Detector
SandboxVars.ZeDMultiSlot = SandboxVars.ZeDMultiSlot or {}
local SV = SandboxVars.ZeDMultiSlot
local S = { R = {}, items = {}, was = {}, nf = {} }
local function say(s) Q.say(s) end
local function at(n, fn) Q.step(n, fn) end

-- ===================================================================== helpers (zedqa_zms2.lua's)
function S.nameOf(it) local ok, n = pcall(function() return it:getName() end); return ok and tostring(n) or "?" end
function S.give(ft, into)
    if not getScriptManager():FindItem(ft) then say("no item type " .. ft); return nil end
    local it = (into or p:getInventory()):AddItem(ft)
    if it then it:getModData().ZeDQA_spawned = true; S.items[#S.items + 1] = it end
    return it
end
function S.first(...) for _, ft in ipairs({ ... }) do if getScriptManager():FindItem(ft) then return ft end end return nil end
function S.cw() return C2.cw() end
function S.content() local w = S.cw(); return w and w._contentPanel end
function S.keyOf(inv) return IR.containerKey(inv, p) end
function S.relayout() GL.dirty(nil); pcall(IR.dirtyModels) end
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
function S.layOf(inv)
    local c = S.content()
    if not (c and inv and S.shown(inv)) then return nil end
    return GL.layoutOf(c, inv) or nil
end
function S.zone(item)
    local c = S.content()
    for _, z in ipairs(c and c._hitZones or {}) do if z.id == item then return z end end
    return nil
end
function S.tab(id)
    local w = S.cw(); local strip = w and w._tabStripPanel
    for _, z in ipairs(strip and strip._hitZones or {}) do
        if z.id == "tab:" .. id then if w._activeTab ~= id then strip:onMouseDown(z.x + 2, z.y + 2) end; return true end
    end
end
-- the pack as the Character window's main grid (the bag strip's own select), as zedqa_zms2.lua's S.ensureBag
function S.ensureBag()
    local R, w = S.R, S.cw()
    if not (R.bagInv and w) then return end
    if w._activeTab ~= "loot" then S.tab("loot") end
    local c = S.content()
    if not (c and c._inventory == R.bagInv and not (c._colStates and #c._colStates > 0)) then
        if #(w._mcSelected or {}) > 0 then pcall(ZeD_CharacterWindow.closeColumns, w) end
        local el = nil
        for _, z in ipairs(w._focusRing or {}) do
            for _, e in ipairs(z.elements or {}) do
                if not el and e.inventory == R.bagInv and e.containerIdx and e.onActivate then el = e end
            end
        end
        if el then pcall(el.onActivate, w, el)
        else
            for i, ct in ipairs(w._containers or {}) do
                if ct.inventory == R.bagInv then w._activeContainer, w._viewedContainer, w._mainVisible = i, i, false end
            end
        end
    end
    IR.setGridKey(S.keyOf(R.bagInv), true, p)
end
function S.clearCard(w, c)
    if not w then w, c = S.cw(), S.content() end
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
    if on and not S.wantOld then S.wantOld = IT.want; IT.want = function() end
    elseif not on and S.wantOld then IT.want = S.wantOld; S.wantOld = nil end
end
-- THE POINTER (zedqa_zms2.lua): the content panel's getMouseX / getMouseY answer S.fake while it is set; the globals
-- are swapped only for a handler call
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
function S.park()
    if S.content() then S.pointAt(-20000, -20000) end
    S.ptr = nil
end
function S.scrollTop()
    local c = S.content()
    local sc = c and c._scroll
    if sc and sc.setScrollPos then pcall(function() sc:setScrollPos(0) end) end
end
function S.overPack()
    local c, O = S.content(), GL._over
    return O and O.panel == c and (getTimestampMs() - (O.at or 0)) < 500 and O.inv == S.R.bagInv
end

-- ===================================================================== frames
-- one frame of a move: the gallery rule, the build line hidden, then the screenshot, the pointer and the window's box
function S.frame(move, note)
    S.nf[move] = (S.nf[move] or 0) + 1
    local name = string.format("zgal_%s_%02d", move, S.nf[move])
    C2.rule()
    pcall(function() Mouse.setCursorVisible(false) end)
    local ok, e = pcall(function() C2.core:TakeFullScreenshot(name .. ".png") end)
    if ok then Q.nOk = Q.nOk + 1 else Q.nErr = Q.nErr + 1; say("ERR shot " .. name .. ": " .. tostring(e)) end
    local c, w = S.content(), S.cw()
    if S.ptrScr then
        say(string.format("ptr %s %d %d %s", name, math.floor(S.ptrScr.x), math.floor(S.ptrScr.y), S.ptrScr.down and "down" or "up"))
    elseif S.ptr and c then
        say(string.format("ptr %s %d %d %s", name, math.floor(c:getAbsoluteX() + S.ptr.x), math.floor(c:getAbsoluteY() + S.ptr.y), S.ptr.down and "down" or "up"))
    else
        say("ptr " .. name .. " none")
    end
    -- (the bag clip: both windows, side by side, in one box)
    local ww = (move == "bag") and C2.ww() or nil
    if w and ww then
        pcall(function()
            local x0, y0 = math.min(w:getAbsoluteX(), ww:getAbsoluteX()), math.min(w:getAbsoluteY(), ww:getAbsoluteY())
            local x1 = math.max(w:getAbsoluteX() + w:getWidth(), ww:getAbsoluteX() + ww:getWidth())
            local y1 = math.max(w:getAbsoluteY() + w:getHeight(), ww:getAbsoluteY() + ww:getHeight())
            say(string.format("win %s %d %d %d %d", name, x0, y0, x1 - x0, y1 - y0))
        end)
    elseif w then pcall(function() say(string.format("win %s %d %d %d %d", name, w:getAbsoluteX(), w:getAbsoluteY(), w:getWidth(), w:getHeight())) end) end
    say("frame " .. name .. (note and (" " .. note) or ""))
end
-- the pointer at a panel point (and the handlers told, if a drag is on)
function S.moveTo(lx, ly)
    local c = S.content()
    if not c then return end
    S.pointAt(lx, ly)
    S.ptr = { x = lx, y = ly, down = S.ptr and S.ptr.down or false }
    if S.dz then S.callAt(function() c:onMouseMove(lx - S.dz.x, ly - S.dz.y) end) end
end

-- a lattice of points over the pack's cells this frame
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
    local gv = c._gv
    -- (Dec 8) down to the bottom of the visible grid: a tall shape (the school bag's 6 x 5) only fits in the open rows
    -- under the lowest thing, past where the old walk stopped
    local yEnd = y1 + (y1 - y0)
    if gv and gv.top and gv.visH then yEnd = gv.top + gv.visH - 6 end
    local pts = {}
    for j = 0, 13 do
        for i = 0, 7 do
            pts[#pts + 1] = { math.floor(x0 + (x1 - x0) * (i + 0.5) / 8), math.floor(y0 + (yEnd - y0) * (j + 0.5) / 14) }
        end
    end
    return pts
end

-- ===================================================================== a drag, in two passes
-- The scan: a drag started on the thing's cell (turned first if job.turn), the pointer walked over the lattice, each
-- point's answer from ZeD's own drag state (GL._over: over the pack, ok, square). Then the drag is let go.
-- The take: the drag again, framed: lifted, a few steps to a red point (job.red: over something), a few steps to a
-- green point (free, away from where it was), put down there (the window's onMouseUp), the result held.
function S.dragJob(job)
    job.res = {}
    at(10, function()
        local c, item = S.content(), job.get()
        local z = item and S.zone(item)
        job.ok = false
        if not (c and z) then say("not taken: " .. job.move .. " (" .. S.nameOf(item) .. " is not on screen)"); return end
        job.item, job.zx, job.zy = item, z.x + math.floor(z.w / 2), z.y + math.floor(z.h / 2)
        job.pts = S.lattice()
        job.ok = #job.pts > 0
        S.mute(true)
        S.moveTo(job.zx, job.zy)
        S.dz = { x = job.zx, y = job.zy }
        S.callAt(function() c:onMouseDown(job.zx, job.zy) end)
        say(job.move .. " scan: " .. S.nameOf(item) .. ", " .. #job.pts .. " points")
    end)
    at(3, function() if job.ok and job.turn then pcall(triggerEvent, "OnKeyPressed", Keyboard.KEY_R) end end)
    for i = 1, 112 do
        local ii = i
        at(3, function()
            if not job.ok then return end
            local O = GL._over
            if ii > 1 and job.pts[ii - 1] then
                local pt = job.pts[ii - 1]
                job.res[ii - 1] = { x = pt[1], y = pt[2], over = S.overPack(), ok = S.overPack() and O.ok or false, sx = O.x, sy = O.y, why = O.reason }
            end
            local pt = job.pts[ii]
            if pt then S.moveTo(pt[1], pt[2]) end
        end)
    end
    at(3, function()
        local c = S.content()
        if c and c._drag then pcall(function() c._drag:cancel() end); pcall(c.setCapture, c, false) end
        S.dz = nil
        GL._over.at = 0
        if not job.ok then return end
        -- the start square, from the layout
        local L = S.layOf(S.R.bagInv)
        local sx0, sy0 = L and L.sqx[job.item], L and L.sqy[job.item]
        local reds, greens = {}, {}
        for _, r in ipairs(job.res) do
            if r.over and not r.ok then reds[#reds + 1] = r end
            if r.over and r.ok and not (r.sx == sx0 and r.sy == sy0) then greens[#greens + 1] = r end
        end
        local function d2(a, x, y) return (a.x - x) * (a.x - x) + (a.y - y) * (a.y - y) end
        -- red: the nearest to the start (a short move onto something); green: the nearest to job.goal (a panel
        -- point) or else the farthest from the start, so the move reads
        table.sort(reds, function(a, b) return d2(a, job.zx, job.zy) < d2(b, job.zx, job.zy) end)
        job.redPt = reds[math.min(#reds, job.redPick or 3)] or reds[1]
        if job.goalFn then job.goal = job.goalFn(L) end
        if job.greenTop then
            -- (Dec 8) the first open spot from the top: a tall shape dropped low ran past the window's foot
            table.sort(greens, function(a, b) if a.sy ~= b.sy then return (a.sy or 0) < (b.sy or 0) end; return (a.sx or 0) < (b.sx or 0) end)
        elseif job.goal then
            table.sort(greens, function(a, b) return d2(a, job.goal[1], job.goal[2]) < d2(b, job.goal[1], job.goal[2]) end)
        else
            table.sort(greens, function(a, b) return d2(a, job.zx, job.zy) > d2(b, job.zx, job.zy) end)
        end
        job.greenPt = greens[1]
        local whys, wn = {}, 0
        for _, r in ipairs(job.res) do
            if r.over and not r.ok then
                local k = tostring(r.why) .. " at " .. tostring(r.sx) .. "," .. tostring(r.sy)
                if not whys[tostring(r.why)] and wn < 6 then whys[tostring(r.why)] = true; wn = wn + 1; say(job.move .. " red because: " .. k) end
            end
        end
        say(string.format("%s scan: %d red points, %d green; red %s, green %s", job.move, #reds, #greens,
            job.redPt and (job.redPt.x .. "," .. job.redPt.y) or "none", job.greenPt and (job.greenPt.x .. "," .. job.greenPt.y .. " square " .. tostring(job.greenPt.sx) .. "," .. tostring(job.greenPt.sy)) or "none"))
        if not job.greenPt then job.ok = false; say("not taken: " .. job.move .. " (no green spot over the pack)") end
    end)
    -- the take
    at(20, function()
        if not job.ok then return end
        S.clearCard()
        S.moveTo(job.zx, job.zy)
        S.ptr.down = false
    end)
    at(15, function() if job.ok then S.frame(job.move, "the pointer on " .. S.nameOf(job.item)) end end)
    at(3, function()
        if not job.ok then return end
        local c = S.content()
        S.dz = { x = job.zx, y = job.zy }
        S.ptr.down = true
        S.callAt(function() c:onMouseDown(job.zx, job.zy) end)
        S.moveTo(job.zx + 3, job.zy + 3)
    end)
    at(4, function() if job.ok then S.moveTo(job.zx + 8, job.zy + 8) end end)
    at(12, function() if job.ok then S.frame(job.move, "picked up") end end)
    local function walk(fromFn, toFn, steps, note)
        for k = 1, steps do
            local kk = k
            at(4, function()
                if not job.ok then return end
                local a, b = fromFn(), toFn()
                if not (a and b) then return end
                S.moveTo(math.floor(a[1] + (b[1] - a[1]) * kk / steps), math.floor(a[2] + (b[2] - a[2]) * kk / steps))
            end)
            at(10, function() if job.ok then S.frame(job.move, note .. " " .. kk .. "/" .. steps) end end)
        end
    end
    local function startP() return { job.zx + 8, job.zy + 8 } end
    local function redP() return job.redPt and { job.redPt.x, job.redPt.y } or nil end
    local function greenP() return job.greenPt and { job.greenPt.x, job.greenPt.y } or nil end
    if job.turn then
        -- a short move, then R turns it where it is, then on to the gap
        local mid = function() return { job.zx + 8, job.zy + 8 + 40 } end
        walk(startP, mid, 2, "carried")
        at(3, function() if job.ok then pcall(triggerEvent, "OnKeyPressed", Keyboard.KEY_R) end end)
        at(12, function() if job.ok then S.frame(job.move, "turned by R") end end)
        at(1, function() end)
        at(6, function() if job.ok then S.frame(job.move, "turned (held)") end end)
        walk(mid, greenP, 5, "to the gap")
    else
        walk(startP, redP, 4, "over something (red)")
        at(10, function() if job.ok then S.frame(job.move, "red, held") end end)
        walk(redP, greenP, 5, "to the gap (green)")
    end
    at(10, function()
        if not job.ok then return end
        S.frame(job.move, "green, held")
        local O = GL._over
        say(string.format("%s green check: over %s ok %s square %s,%s", job.move, tostring(S.overPack()), tostring(O.ok), tostring(O.x), tostring(O.y)))
    end)
    at(3, function()
        if not job.ok then return end
        local c = S.content()
        local g = job.greenPt
        S.callAt(function() c:onMouseUp(g.x, g.y) end)
        S.ptr.down = false
        S.dz = nil
        pcall(c.setCapture, c, false)
    end)
    at(25, function()
        if not job.ok then return end
        local L = S.layOf(S.R.bagInv)
        say(string.format("%s put down: %s now at %s,%s", job.move, S.nameOf(job.item), tostring(L and L.sqx[job.item]), tostring(L and L.sqy[job.item])))
        S.frame(job.move, "put down")
    end)
    at(10, function()
        if not job.ok then return end
        S.moveTo(job.greenPt.x + 60, job.greenPt.y + 30)
    end)
    at(10, function() if job.ok then S.frame(job.move, "the pointer moved off") end end)
    at(5, function()
        local c = S.content()
        if c and c._drag then pcall(function() c._drag:cancel() end) end
        S.dz = nil
        S.park()
        S.mute(false)
    end)
end

-- ===================================================================== the place: Jon in the living room (gallery_lo10.lua's)
at(5, function()
    C2.save(Q)
    if getGameSpeed() <= 0 then setGameSpeed(1) end
    C2.rule()
end)
C2.goWestPoint(Q)
at(2, function()
    S.B = C2.scan(C2.STORE.cx, C2.STORE.cy, 70)
    S.H = C2.house(Q, S.B)
    if not S.H then say("ERR no furnished house within 70 squares of the store") end
end)
at(5, function()
    if not S.H then return end
    C2.tpSq(S.H.living); C2.face("SE")
    C2.placeName = "the " .. tostring(S.H.living.room) .. " of a house in West Point"
    C2.power(true)
    pcall(function() getGameTime():setTimeOfDay(11.0) end)
end)
Q.waitFor(240, 7200, function() return not (GAL_VANTAGE_BUSY and GAL_VANTAGE_BUSY()) end, function() end)
at(90, function() if S.H then C2.lights(Q, S.H) end end)
-- (Dec 8, the director) a full turn on the spot so his view sweeps every side and the scene is drawn, not black
-- (as gallery_lo10.lua's look round): two turns through the eight directions, then back to facing SE
S.spin = 0
Q.waitFor(8, 400, function()
    S.spin = S.spin + 1
    local dirs = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
    pcall(function() p:setDir(IsoDirections[dirs[(S.spin - 1) % 8 + 1]]) end)
    return S.spin >= 17
end, function() end)
at(20, function() C2.face("SE"); say("look round done: " .. S.spin .. " turns of an eighth") end)
at(30, function() if S.H then C2.pairOpen() end end)
at(30, function()
    C2.sides(Q)
    -- every building within 40 explored, so no room draws black
    local cell = getCell()
    local px, py = math.floor(p:getX()), math.floor(p:getY())
    local done = {}
    for x = px - 40, px + 40, 2 do
        for y = py - 40, py + 40, 2 do
            local sq = cell:getGridSquare(x, y, 0)
            local b = sq and sq:getBuilding()
            local def = b and b:getDef()
            if def and not done[def] then
                done[def] = true
                pcall(function() def:setAllExplored(true) end)
                pcall(function() def:setHasBeenVisited(true) end)
            end
        end
    end
    pcall(function() p:getStats():setPanic(0) end)
    pcall(function() p:getStats():setStress(0) end)
end)

-- ===================================================================== the pack, stocked as a player packs one
at(10, function()
    local R = S.R
    S.was.rule = SV.Rule
    SV.Rule = 1
    R.bag = S.give(S.first("Base.Bag_ALICEpack", "Base.Bag_BigHikingBag"))
    if not R.bag then say("ERR no backpack"); return end
    R.loc = R.bag:canBeEquipped()
    pcall(function() R.wasBack = p:getWornItem(R.loc) end)
    pcall(function() p:setWornItem(R.loc, R.bag) end)
    R.bagInv = R.bag:getInventory()
    local B = R.bagInv
    R.rifle = S.give(S.first("Base.HuntingRifle", "Base.VarmintRifle", "Base.Shotgun"), B)
    R.axe = S.give(S.first("Base.Axe", "Base.WoodAxe"), B)
    R.bat = S.give("Base.BaseballBat", B)
    R.hammer = S.give("Base.Hammer", B)
    R.knife = S.give("Base.KitchenKnife", B)
    R.pistol = S.give("Base.Pistol", B)
    R.bottle = S.give("Base.WaterBottle", B)
    R.battery = S.give("Base.Battery", B)
    -- (Dec 8) a light load: thirty loose shells and three tins filled the pack's visible rows, so every drag spot on
    -- screen was red and drag, turn and bag were not taken; the free room has to show above the scroll
    for _ = 1, 2 do S.give("Base.TinnedBeans", B) end
    S.give(S.first("Base.Flashlight", "Base.HandTorch"), B)
    S.give("Base.Crisps", B)
    S.relayout()
end)
at(40, function() S.ensureBag(); S.relayout() end)
-- (Dec 8) a taller Character window: the rifle, axe, bat and hammer fill the 7 rows a 420 px window shows, so every
-- drag spot on screen was "Something is in the way"; at 860 px open rows show under them (C2.back puts it back)
at(10, function()
    local w = S.cw()
    if w then S.was.cwH = w:getHeight(); pcall(function() w:setHeight(860) end); pcall(function() if w.onResize then w:onResize() end end) end
    S.relayout()
    say("Character window height " .. tostring(w and w:getHeight()))
end)
at(30, function() S.ensureBag(); S.scrollTop(); S.relayout() end)
at(40, function()
    S.ensureBag()
    local w, cap = 0, 0
    pcall(function() w = S.R.bagInv:getCapacityWeight(); cap = S.R.bagInv:getEffectiveCapacity(p) end)
    local L = S.layOf(S.R.bagInv)
    say(string.format("the pack: %.1f of %.0f kg; main grid the pack %s; %s squares across", w, cap,
        tostring(S.content() and S.content()._inventory == S.R.bagInv), tostring(L and L.cols)))
    say("load: " .. C2.loadLine())
    if Det then Det.setLockedMode(Det.MODE_KBM) end
end)

-- a tidy start for the mouse moves: Arrange, then the rifle stood upright beside the axe, so the axe's walk crosses it
at(5, function() ZMS.Actions.arrange(S.R.bagInv, p); S.relayout() end)
at(40, function()
    S.ensureBag(); S.scrollTop()
    local L = S.layOf(S.R.bagInv)
    if L then
        local parts = {}
        for _, k in ipairs({ "rifle", "axe", "bat", "hammer", "knife", "pistol" }) do
            local it = S.R[k]
            parts[#parts + 1] = k .. " " .. tostring(L.sqx[it]) .. "," .. tostring(L.sqy[it]) .. " " .. tostring(L.sqw[it]) .. "x" .. tostring(L.sqh[it])
        end
        say("arranged: " .. table.concat(parts, "; ") .. " | grid " .. tostring(L.cols) .. " across")
    end
end)

-- ===================================================================== 1. drag and drop: the axe
S.dragJob({ move = "drag", get = function() return S.R.axe end, redPick = 1 })
at(20, function() S.ensureBag(); S.scrollTop() end)

-- ===================================================================== 2. turn: the rifle turned by R to lie in a long gap
-- (Arrange first: the rifle stands upright; the lower rows are free across, so a lying rifle fits there)
at(5, function() ZMS.Actions.arrange(S.R.bagInv, p); S.relayout() end)
at(40, function() S.ensureBag(); S.scrollTop() end)
S.dragJob({ move = "turn", get = function() return S.R.rifle end, turn = true })
at(20, function() S.ensureBag(); S.scrollTop() end)

-- ===================================================================== 3. Arrange, one thing at a time (Space counts)
at(5, function() SV.Rule = 2; S.relayout() end)
at(40, function() S.ensureBag(); S.scrollTop() end)
at(10, function()
    local key = S.keyOf(S.R.bagInv)
    local last = ZMS.Layout.last[key]
    if not last then say("not taken: arrange (no layout)"); S.arr = nil; return end
    local pcs, seen = {}, {}
    for _, pc in pairs(last.pieceOf) do if not seen[pc] then seen[pc] = true; pcs[#pcs + 1] = pc end end
    table.sort(pcs, function(a, b) return tostring(a.key) < tostring(b.key) end)
    -- untidy: small things first, each in the first gap, so the big ones land low and the rows are broken
    local small = {}
    for i = #pcs, 1, -1 do small[#small + 1] = pcs[i] end
    table.sort(small, function(a, b) return ZMS.Pack.base(a).n < ZMS.Pack.base(b).n end)
    local opts = { cols = last.cols, rows = last.rows, turnFit = true, squares = last.squares }
    local messy = ZMS.Pack.place(small, opts)
    -- spread the small ones: every other one moved down a row where the square is free, so it looks put in by hand
    local untidy = {}
    for _, pl in ipairs(messy.placed) do untidy[pl.piece.key] = { x = pl.x, y = pl.y, r = (pl.r ~= 0) and pl.r or nil } end
    local tidy = ZMS.Pack.place(pcs, { cols = last.cols, rows = last.rows, turnFit = true, arrange = true, squares = last.squares })
    S.arr = { key = key, untidy = untidy, order = {}, tidy = {} }
    for _, pl in ipairs(tidy.placed) do
        S.arr.order[#S.arr.order + 1] = pl.piece.key
        S.arr.tidy[pl.piece.key] = { x = pl.x, y = pl.y, r = (pl.r ~= 0) and pl.r or nil }
    end
    say(string.format("arrange: %d things, untidy %d placed (%d over), tidy %d placed (%d over)", #pcs, #messy.placed, #(messy.over or {}), #tidy.placed, #(tidy.over or {})))
    local md = p:getModData()
    md.ZMS_Places = md.ZMS_Places or {}
    md.ZMS_Places[key] = untidy
    ZMS.Layout.arrangeNext[key] = nil
    S.relayout()
end)
at(40, function() if S.arr then S.ensureBag(); S.scrollTop(); S.clearCard(); S.mute(true) end end)
at(10, function() if S.arr then S.frame("arrange", "untidy") end end)
at(8, function() if S.arr then S.frame("arrange", "untidy, held") end end)
-- one at a time, the biggest first: each step remembers the next thing's tidy spot; the things not yet moved keep
-- their untidy spots where they still can (the layout puts remembered spots first, the rest in gaps)
for i = 1, 24 do
    local ii = i
    at(6, function()
        local A = S.arr
        if not A or not A.order[ii] then return end
        local md = p:getModData()
        local mem = {}
        for k, v in pairs(A.untidy) do mem[k] = v end
        for j = 1, ii do
            local k = A.order[j]
            -- (a thing not yet moved that sits on a tidy spot taken now gives way)
            mem[k] = A.tidy[k]
        end
        md.ZMS_Places[A.key] = mem
        ZMS.Layout.arrangeNext[A.key] = nil
        S.relayout()
    end)
    at(14, function()
        local A = S.arr
        if not A or not A.order[ii] then return end
        S.frame("arrange", "step " .. ii .. " of " .. #A.order .. " (" .. tostring(A.order[ii]) .. ")")
    end)
end
at(5, function()
    local A = S.arr
    if not A then return end
    ZMS.Actions.arrange(S.R.bagInv, p)
    S.relayout()
end)
at(30, function() if S.arr then S.frame("arrange", "Arrange's own result") end end)
at(8, function() if S.arr then S.frame("arrange", "held") end; S.mute(false) end)
at(5, function() SV.Rule = 1; ZMS.Actions.arrange(S.R.bagInv, p); S.relayout() end)
at(40, function() S.ensureBag(); S.scrollTop() end)

-- ===================================================================== 4. the controller: the hammer, square by square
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
at(10, function()
    if not (Focus and Det) then say("not taken: pad (ZeD.Input is missing)"); S.noPad = true; return end
    Det.setLockedMode(Det.MODE_GAMEPAD)
    Focus.claimFocus(S.cw())
    S.ensureBag()
end)
at(30, function() if not S.noPad then S.clearCard(); S.mute(true); S.focusOn(S.R.hammer) end end)
at(20, function() if not S.noPad then S.frame("pad", "the pointing hand on the hammer") end end)
at(8, function() if not S.noPad then S.frame("pad", "held") end end)
at(3, function()
    if S.noPad then return end
    Focus.qaButton("X", true, pn)
    Focus.dispatchJoypadDown(S.cw(), Joypad.XButton, nil)
end)
at(40, function()
    if S.noPad then return end
    local P = GL._pad[pn]
    say("pad: place mode " .. tostring(P ~= nil) .. (P and (" at " .. tostring(P.x) .. "," .. tostring(P.y) .. " ok " .. tostring(P.ok)) or ""))
    S.frame("pad", "hold X: picked up")
end)
-- (Dec 8) down until it turns green: the old path stayed in the packed rows and never found a free place, so the clip
-- was red to the end; once green the rest of the presses are skipped
for _, d in ipairs({ "right", "down", "A", "down", "down", "down", "down", "down", "down", "down", "down" }) do
    local dd = d
    at(6, function()
        if S.noPad or not GL._pad[pn] then return end
        if S.padGreen then return end
        if dd == "A" then
            Focus.qaButton("A", true, pn)
            Focus.dispatchJoypadDown(S.cw(), Joypad.AButton, nil)
            Focus.qaButton("A", nil, pn)
        else
            pcall(Focus.dispatchJoypadDir, S.cw(), dd, nil)
        end
    end)
    at(12, function()
        local P = GL._pad[pn]
        if S.noPad or not P or S.padGreen then return end
        if P.ok then S.padGreen = true end
        S.frame("pad", (dd == "A" and "A turns it" or ("D-pad " .. dd)) .. " (" .. tostring(P.x) .. "," .. tostring(P.y) .. (P.ok and " green" or " red") .. ")")
    end)
end
at(3, function()
    local P = GL._pad[pn]
    if S.noPad or not P then return end
    S.padOk = P.ok
    Focus.qaButton("X", false, pn)
end)
at(10, function() if not S.noPad then Focus.qaButton("X", nil, pn) end end)
at(20, function() if not S.noPad then say("pad: let go (" .. (S.padOk and "green: put down" or "red: nothing moved") .. ")"); S.frame("pad", "let go of X") end end)
at(10, function() if not S.noPad then S.frame("pad", "held") end end)
at(5, function()
    S.mute(false)
    if Det then Det.setLockedMode(Det.MODE_KBM) end
end)
at(30, function() S.ensureBag(); S.scrollTop() end)

-- ===================================================================== 5. bags in bags: a school bag off the ground into the pack
-- (Dec 8, the director picked "from the ground") The school bag is set down at Jon's feet; the World window sits
-- beside the Character window for this clip (put back after) so both fit a close picture. One pointer for both
-- windows (S.scr, screen pixels): each content panel's getMouseX / getMouseY / isMouseOver answer from it, the drag
-- starts on the World window's ground grid and is let go over the pack's open rows, as a player drags across.
-- Where it may land is ZeD's own answer (GL._over over the pack), found by a scan pass first.
function S.hookBoth()
    S.pointUnhook()
    S.both = {}
    for _, c in ipairs({ S.content(), S.wc() }) do
        if c then
            local old = { c = c, x = rawget(c, "getMouseX"), y = rawget(c, "getMouseY"), o = rawget(c, "isMouseOver") }
            local bx, by, bo = c.getMouseX, c.getMouseY, c.isMouseOver
            c.getMouseX = function(self) local s = S.scr; if s then return s.x - self:getAbsoluteX() end; return bx(self) end
            c.getMouseY = function(self) local s = S.scr; if s then return s.y - self:getAbsoluteY() end; return by(self) end
            c.isMouseOver = function(self)
                local s = S.scr
                if not s then return bo(self) end
                local ax, ay = self:getAbsoluteX(), self:getAbsoluteY()
                return s.x >= ax and s.x < ax + self:getWidth() and s.y >= ay and s.y < ay + self:getHeight()
            end
            S.both[#S.both + 1] = old
        end
    end
end
function S.unhookBoth()
    for _, o in ipairs(S.both or {}) do o.c.getMouseX, o.c.getMouseY, o.c.isMouseOver = o.x, o.y, o.o end
    S.both, S.scr = nil, nil
end
function S.wc() local w = C2.ww(); return w and w._contentPanel end
-- the World window on the ground (a bag set down is its own container there, and the window opens it: the bag
-- is dragged from the ground's own list, where it is one thing), as a grid
function S.ensureGround()
    local w = C2.ww()
    if not w then return end
    local function isFloor(inv) local ok, t = pcall(function() return inv:getType() end); return ok and t == "floor" end
    local c = w._contentPanel
    if c and c._inventory and isFloor(c._inventory) and not (c._colStates and #c._colStates > 0) then
        S.floorInv = c._inventory
    else
        local el = nil
        for _, z in ipairs(w._focusRing or {}) do
            for _, e in ipairs(z.elements or {}) do
                if not el and e.inventory and isFloor(e.inventory) and e.containerIdx and e.onActivate then el = e end
            end
        end
        if el then pcall(el.onActivate, w, el); S.floorInv = el.inventory
        else
            for i, ct in ipairs(w._containers or {}) do
                if ct.inventory and isFloor(ct.inventory) then w._activeContainer, w._viewedContainer, w._mainVisible = i, i, false; S.floorInv = ct.inventory end
            end
        end
    end
    if S.floorInv then pcall(IR.setGridKey, S.keyOf(S.floorInv), true, p) end
end
-- the global pointer too, for the handlers that read it (the drop's other-window check)
function S.callScr(fn)
    local s, gx, gy = S.scr, getMouseX, getMouseY
    if s then getMouseX = function() return s.x end; getMouseY = function() return s.y end end
    local ok, r = pcall(fn)
    getMouseX, getMouseY = gx, gy
    if not ok then say("ERR a handler call: " .. tostring(r)) end
    return ok, r
end
-- the bag's cell on the World window's lists, in screen pixels (its middle)
function S.groundZone(it)
    local c = S.wc()
    for _, z in ipairs(c and c._hitZones or {}) do
        if z.id == it then return c:getAbsoluteX() + z.x + math.floor(math.min(z.w, 60) / 2), c:getAbsoluteY() + z.y + math.floor(math.min(z.h, 60) / 2) end
    end
    return nil
end
-- the pointer to screen x, y; while the drag is on, the World window's panel hears the move
function S.scrTo(x, y)
    S.scr = { x = x, y = y }
    S.ptrScr = { x = x, y = y, down = S.gb and S.gb.down or false }
    local c = S.wc()
    if S.gb and S.gb.down and c then
        S.callScr(function() c:onMouseMove(x - S.gb.sx, y - S.gb.sy) end)
    end
end
S.gb = { ok = false }
at(5, function()
    local G = S.gb
    -- the World window beside the Character window, its loot tab showing the ground
    local cw, ww = S.cw(), C2.ww()
    if not (cw and ww) then say("not taken: bag (a window is missing)"); return end
    G.wwPos = { ww:getX(), ww:getY(), ww:getHeight() }
    pcall(function() ww:setX(cw:getX() + cw:getWidth() + 8); ww:setY(cw:getY()); ww:setHeight(cw:getHeight()) end)
    pcall(function() if ww.onResize then ww:onResize() end end)
    if ww._activeTab ~= "loot" then pcall(ZeD_WorldWindow.openTab, pn, "loot", false) end
    -- the school bag at his feet, a pencil and a notebook inside
    local ft = S.first("Base.Bag_Schoolbag", "Base.Bag_Schoolbag_Kids")
    local sq = getCell():getGridSquare(math.floor(p:getX()), math.floor(p:getY()), math.floor(p:getZ()))
    local it = ft and instanceItem(ft)
    if not (it and sq) then say("not taken: bag (no school bag or square)"); return end
    it:getModData().ZeDQA_spawned = true
    pcall(function() it:getInventory():AddItem("Base.Pencil"); it:getInventory():AddItem("Base.Notebook") end)
    if not pcall(function() sq:AddWorldInventoryItem(it, 0.5, 0.5, 0) end) then say("not taken: bag (could not set it down)"); return end
    S.R.school, G.sq = it, sq
    S.items[#S.items + 1] = it
    ZMS.Actions.arrange(S.R.bagInv, p)
    pcall(function() triggerEvent("OnContainerUpdate") end)
    S.relayout()
end)
at(30, function() if S.gb.ok ~= nil then S.ensureGround(); S.relayout() end end)
at(60, function()
    local G = S.gb
    S.ensureBag(); S.scrollTop(); S.ensureGround(); S.relayout()
    say("bag: the World window on " .. tostring(S.floorInv and "the ground" or "something else"))
    local x, y = nil, nil
    if S.R.school then x, y = S.groundZone(S.R.school) end
    if not x then
        local c, names = S.wc(), {}
        for i, z in ipairs(c and c._hitZones or {}) do
            if i <= 16 then names[#names + 1] = (type(z.id) == "string" and z.id or S.nameOf(z.id)) .. "@" .. tostring(z.x) .. "," .. tostring(z.y) end
        end
        say("not taken: bag (the school bag is not on the World window); zones: " .. table.concat(names, " | "))
        return
    end
    G.ok, G.sx, G.sy = true, x, y
    G.pts = S.lattice()
    G.res = {}
    S.mute(true)
    S.hookBoth()
    -- the scan: the drag started on the bag, walked over the pack
    S.scrTo(x, y)
    G.down = true
    local c = S.wc()
    S.callScr(function() c:onMouseDown(x - c:getAbsoluteX(), y - c:getAbsoluteY()) end)
    say("bag: on the ground at " .. x .. "," .. y .. "; scan " .. #G.pts .. " points")
end)
for i = 1, 113 do
    local ii = i
    at(3, function()
        local G = S.gb
        if not G.ok then return end
        local O, cc = GL._over, S.content()
        if ii > 1 and G.pts[ii - 1] then
            local pt = G.pts[ii - 1]
            local over = S.overPack()
            G.res[#G.res + 1] = { x = cc:getAbsoluteX() + pt[1], y = cc:getAbsoluteY() + pt[2], over = over, ok = over and O.ok or false, sx = O.x, sy = O.y, why = O.reason }
        end
        local pt = G.pts[ii]
        if pt then S.scrTo(cc:getAbsoluteX() + pt[1], cc:getAbsoluteY() + pt[2]) end
    end)
end
at(3, function()
    local G = S.gb
    local c = S.wc()
    if c and c._drag then pcall(function() c._drag:cancel() end); pcall(c.setCapture, c, false) end
    G.down = false
    GL._over.at = 0
    if not G.ok then return end
    local reds, greens = {}, {}
    for _, r in ipairs(G.res) do
        if r.over and not r.ok then reds[#reds + 1] = r end
        if r.over and r.ok then greens[#greens + 1] = r end
    end
    -- red: the first over something on the way down; green: the first open spot from the top
    table.sort(reds, function(a, b) return a.y > b.y end)
    table.sort(greens, function(a, b) if a.sy ~= b.sy then return (a.sy or 0) < (b.sy or 0) end; return (a.sx or 0) < (b.sx or 0) end)
    G.red, G.green = reds[1], greens[1]
    local seen = {}
    for _, r in ipairs(reds) do
        local k = tostring(r.why)
        if not seen[k] then seen[k] = true; say("bag red because: " .. k .. " at " .. tostring(r.sx) .. "," .. tostring(r.sy)) end
    end
    say(string.format("bag scan: %d red, %d green; red %s, green %s", #reds, #greens,
        G.red and (G.red.x .. "," .. G.red.y) or "none", G.green and (G.green.x .. "," .. G.green.y .. " square " .. tostring(G.green.sx) .. "," .. tostring(G.green.sy)) or "none"))
    if not G.green then G.ok = false; say("not taken: bag (no green spot over the pack)") end
end)
-- the take
local function bagFrame(note) if S.gb.ok then S.frame("bag", note) end end
at(20, function() if S.gb.ok then S.scrTo(S.gb.sx, S.gb.sy) end end)
at(12, function() bagFrame("the pointer on the school bag, on the ground") end)
at(3, function()
    local G = S.gb
    if not G.ok then return end
    G.down = true
    S.ptrScr.down = true
    local c = S.wc()
    S.callScr(function() c:onMouseDown(G.sx - c:getAbsoluteX(), G.sy - c:getAbsoluteY()) end)
    S.scrTo(G.sx + 4, G.sy + 4)
end)
at(4, function() if S.gb.ok then S.scrTo(S.gb.sx + 10, S.gb.sy + 10) end end)
at(12, function() bagFrame("picked up") end)
local function bagWalk(fromFn, toFn, steps, note)
    for k = 1, steps do
        local kk = k
        at(4, function()
            if not S.gb.ok then return end
            local a, b = fromFn(), toFn()
            if not (a and b) then return end
            S.scrTo(math.floor(a[1] + (b[1] - a[1]) * kk / steps), math.floor(a[2] + (b[2] - a[2]) * kk / steps))
        end)
        at(10, function() bagFrame(note .. " " .. kk .. "/" .. steps) end)
    end
end
local function gStart() return { S.gb.sx + 10, S.gb.sy + 10 } end
local function gRed() return S.gb.red and { S.gb.red.x, S.gb.red.y } or gStart() end
local function gGreen() return S.gb.green and { S.gb.green.x, S.gb.green.y } or nil end
bagWalk(gStart, gRed, 5, "over the pack's things (red)")
at(10, function() bagFrame("red, held") end)
bagWalk(gRed, gGreen, 4, "to the open rows (green)")
at(10, function()
    if not S.gb.ok then return end
    bagFrame("green, held")
    local O = GL._over
    say(string.format("bag green check: over %s ok %s square %s,%s", tostring(S.overPack()), tostring(O.ok), tostring(O.x), tostring(O.y)))
end)
at(3, function()
    local G = S.gb
    if not G.ok then return end
    local c = S.wc()
    S.callScr(function() c:onMouseUp(G.green.x - c:getAbsoluteX(), G.green.y - c:getAbsoluteY()) end)
    G.down = false
    S.ptrScr.down = false
    pcall(c.setCapture, c, false)
end)
-- (letting go on the World window's panel also counts as a click there: its card for the bag opens. Closed, as a
-- player's drop shows no card.)
at(2, function() local ww = C2.ww(); if ww then S.clearCard(ww, ww._contentPanel) end; S.clearCard() end)
-- the game's own move takes a moment: wait for the bag to arrive in the pack
Q.waitFor(5, 900, function()
    local it = S.R.school
    return not S.gb.ok or (it and it:getContainer() == S.R.bagInv)
end, function()
    if not S.gb.ok then return end
    S.relayout()
end)
at(20, function()
    if not S.gb.ok then return end
    local L = S.layOf(S.R.bagInv)
    local it = S.R.school
    say(string.format("bag put down: in the pack %s, at %s,%s", tostring(it:getContainer() == S.R.bagInv), tostring(L and L.sqx[it]), tostring(L and L.sqy[it])))
    local ww = C2.ww(); if ww then S.clearCard(ww, ww._contentPanel) end; S.clearCard()
    bagFrame("put down: in the pack, its own block")
end)
at(10, function() if S.gb.ok then S.scrTo(S.gb.green.x + 80, S.gb.green.y + 40) end end)
at(10, function() bagFrame("the pointer moved off") end)
at(5, function()
    local G = S.gb
    local c = S.wc()
    if c and c._drag then pcall(function() c._drag:cancel() end) end
    S.unhookBoth()
    S.ptrScr = nil
    S.park()
    S.mute(false)
    -- the World window back where it was; the bag out of the pack before the whole-screen picture
    local ww = C2.ww()
    if ww and G.wwPos then pcall(function() ww:setX(G.wwPos[1]); ww:setY(G.wwPos[2]); ww:setHeight(G.wwPos[3]); if ww.onResize then ww:onResize() end end) end
    local it = S.R.school
    pcall(function()
        local ct = it and it:getContainer()
        if ct then ct:DoRemoveItem(it) end
        local wi = it and it:getWorldItem()
        if wi then wi:getSquare():transmitRemoveItemFromSquare(wi); wi:removeFromWorld(); wi:removeFromSquare() end
    end)
    ZMS.Actions.arrange(S.R.bagInv, p)
    S.relayout()
end)
at(20, function() S.ensureBag(); S.scrollTop() end)

-- ===================================================================== 6. the whole screen, as played
at(5, function()
    ZMS.Actions.arrange(S.R.bagInv, p)
    S.relayout()
    local ww = C2.ww()
    if ww and ww._activeTab ~= "loot" then pcall(ZeD_WorldWindow.openTab, pn, "loot", false) end
    -- the room's containers as grids
    pcall(function()
        local wc = ww and ww._mainContent
        if wc and wc._inventory then IR.setGridKey(S.keyOf(wc._inventory), true, p) end
    end)
end)
at(40, function() S.ensureBag(); S.scrollTop(); S.clearCard(); S.park() end)
C2.ready(Q)
at(10, function() C2.shot(Q, "zgal_full_screen") end)

-- ===================================================================== 7. ZeD setup: the Multi-slot inventory group
at(10, function()
    local WM, D = ZeD.WindowMenu, ZeD.DpadWheels
    local ok = false
    if WM and WM.openSetup then ok = pcall(WM.openSetup, S.cw())
    elseif D and D.H and D.H.openSetup then ok = pcall(D.H.openSetup, p, pn) end
    S.setupAsked = ok
    if not ok then say("not taken: setup (no opener found)") end
end)
at(45, function()
    if not S.setupAsked then return end
    local MM = ZeD.MainMenu
    local ow = MM and MM.pauseOpts
    if not ow then say("not taken: setup (ZeD setup did not open)"); S.setupAsked = false; return end
    ow.pageIdx = 1
    local top = nil
    for _, b in ipairs(ow._specs or {}) do
        if b.rowRef and b.rowRef.zedOwner == "ZeDMultiSlot" and b.ry and (not top or b.ry < top) then top = b.ry end
    end
    if top then ow.scroll = math.max(0, top - ZeD.T.px(70)) else say("setup: the group's rows were not found on the first page") end
end)
at(30, function() if S.setupAsked then S.clearCard(); C2.shot(Q, "zgal_setup", { menu = true }) end end)
at(5, function()
    if not S.setupAsked then return end
    local MM = ZeD.MainMenu
    pcall(function() MM.pauseOpts:close() end)
    pcall(function() if MainScreen.instance and MainScreen.instance:isVisible() then ZeD.openPauseScreen() end end)
end)

-- ===================================================================== put back
Q.mark()
at(30, function()
    local R, c = S.R, S.content()
    if c and c._drag then pcall(function() c._drag:cancel() end) end
    pcall(GL.padCancel, pn)
    if Focus then Focus.qaButton("X", nil, pn); Focus.qaButton("A", nil, pn) end
    if Det then Det.setLockedMode(nil) end
    S.pointUnhook()
    S.mute(false)
    SV.Rule = S.was.rule
    pcall(function() local w1 = S.cw(); if w1 and S.was.cwH then w1:setHeight(S.was.cwH); if w1.onResize then w1:onResize() end end end)
    pcall(function() local w0 = S.cw(); if w0 then ZeD_CharacterWindow.closeColumns(w0); w0._viewedContainer, w0._activeContainer, w0._mainVisible = nil, 1, true end end)
    pcall(function() if R.bag then p:removeWornItem(R.bag) end end)
    pcall(function() if R.wasBack then p:setWornItem(R.loc, R.wasBack) end end)
    local n = 0
    for _, it in ipairs(S.items) do
        pcall(function() local ct = it:getContainer(); if ct then ct:DoRemoveItem(it); n = n + 1 end end)
    end
    say("took back " .. n .. " things given")
    S.relayout()
end)
at(10, function() C2.back(Q) end)
Q.start()
