-- ZeD-MultiSlot/tests/shapes_test.lua (Nov 16 2026, 0.2 shaped items)
-- ============================================================================
-- The director's shapes are LOCKED: this test fails if any approved pattern
-- changes by a single letter. It also checks turning, the automatic rule that
-- puts every weapon in its family, the hand-made list, 0.1's sizes scaled to
-- 0.2's finer squares, and the fall back to blocks on an older ZeD-GUI.
-- Run from the add-on's folder with any Lua 5.1:  lua tests/shapes_test.lua
-- ============================================================================
package.path = "42/media/lua/shared/?.lua;" .. package.path

-- the game's parts the shared files touch, stubbed
function instanceof(o, cls)
    if type(o) ~= "table" then return false end
    if cls == "InventoryItem" then return true end
    return o._class == cls
end
SandboxVars = {}
Events = { OnGameBoot = { Add = function() end } }
getText = function(k) return k end

require "ZeDMultiSlot/Shapes"
require "ZeDMultiSlot/SizeTable"
local S, P, Z = ZMS.Shapes, ZMS.Pack, ZMS.Sizes

local fails, n = 0, 0
local function check(what, cond, detail)
    n = n + 1
    if cond then print("ok   " .. what) else fails = fails + 1; print("FAIL " .. what .. (detail and (" (" .. tostring(detail) .. ")") or "")) end
end

-- ---------------------------------------------------------------------------
-- 1. THE APPROVED SHAPES, letter for letter (SHAPES_BUILD_BRIEF.md section 1, shape_families.png)
-- ---------------------------------------------------------------------------
local LOCKED = {
    { "knife", "X/X", 2 },
    { "crowbar", "X/X/X/X", 4 },
    { "bat", "X/X/X/X/X", 5 },
    { "spear", "X/X/X/X/X/X/X", 7 },
    { "hatchet", "XX/XX/X./X.", 6 },
    { "axe", "XXX/XXX/X../X../X../X..", 10 },
    { "hammer", "XXX/.X./.X./.X.", 6 },
    { "sledgehammer", "XXX/XXX/.X./.X./.X./.X./.X.", 11 },
    { "pickaxe", "XXXXX/..X../..X../..X../..X../..X..", 10 },
    { "shotgun", "XXXXX/XXX..", 8 },
    { "rifle", "XXXXXX/XXX...", 9 },
    { "longrifle", "XXXXXXX/XXX....", 10 },
    { "pistol", "XX/X.", 3 },
    { "revolver", "XXX/X..", 4 },
}
for _, e in ipairs(LOCKED) do
    local name, words, count = e[1], e[2], e[3]
    check("LOCKED: " .. name .. " is " .. words, S.FAMILIES[name] == words, S.FAMILIES[name])
    local m = P.mask(S.FAMILIES[name] or "")
    check("LOCKED: " .. name .. " takes " .. count .. " squares", m and m.n == count, m and m.n)
    check("LOCKED: " .. name .. " reads back as written", m and m.str == words, m and m.str)
end
local fams = 0
for _ in pairs(S.FAMILIES) do fams = fams + 1 end
check("LOCKED: fourteen patterns, no more, no fewer", fams == #LOCKED, fams)

-- ---------------------------------------------------------------------------
-- 2. TURNING (quarter turns clockwise; the picture goes to the new first square)
-- ---------------------------------------------------------------------------
local axe = P.mask(S.FAMILIES.axe)
local a1 = P.turned(axe, 1)
check("TURN: the axe once: lying flat, 6 x 3", a1.w == 6 and a1.h == 3, a1.w .. "x" .. a1.h)
check("TURN: the axe once: the head on the right, the handle along the top", a1.str == "XXXXXX/....XX/....XX", a1.str)
check("TURN: four turns: the axe again (the same table)", P.turned(axe, 4) == axe and P.turned(P.turned(a1, 1), 2) == axe)
check("TURN: true (0.1's memory) counts as one turn", P.turned(axe, true) == a1)
check("TURN: the axe needs four turns, a bat two, a 1 x 1 one",
    P.period(axe) == 4 and P.period(P.mask(S.FAMILIES.bat)) == 2 and P.period(P.block(1, 1)) == 1 and P.period(P.block(3, 3)) == 1 and P.period(P.block(2, 3)) == 2)
local r2 = P.turned(P.mask(S.FAMILIES.rifle), 2)
check("TURN: the rifle half way: the stock top right", r2.str == "...XXX/XXXXXX", r2.str)
check("TURN: the hammer's T upside down", P.turned(P.mask(S.FAMILIES.hammer), 2).str == ".X./.X./.X./XXX")
check("MASK: trimmed and read the same however written", P.mask("..../.XX./.X..") == P.mask(S.FAMILIES.pistol))
check("MASK: no square: nil", P.mask("...") == nil and P.mask(nil) == nil)

-- ---------------------------------------------------------------------------
-- 3. THE AUTOMATIC RULE (a mod's item falls into a family on its own)
-- ---------------------------------------------------------------------------
local id = 0
local function weapon(t)
    id = id + 1
    local it = { _class = "HandWeapon", _ft = "Mod.W" .. id, _type = t.type or ("W" .. id), _wt = t.wt or 1,
                 _two = t.two or false, _ranged = t.ranged or false, _reach = t.reach or 1, _cats = t.cats or {} }
    function it:getFullType() return self._ft end
    function it:getType() return self._type end
    function it:getName() return self._type end
    function it:getActualWeight() return self._wt end
    function it:isTwoHandWeapon() return self._two end
    function it:isRanged() return self._ranged end
    function it:getMaxRange() return self._reach end
    function it:getCategories() return self._cats end
    return it
end
local function thing(t)
    id = id + 1
    local it = { _class = t.class, _ft = t.ft or ("Mod.T" .. id), _wt = t.wt or 0.5, _cap = t.cap }
    function it:getFullType() return self._ft end
    function it:getType() return "T" end
    function it:getName() return "T" end
    function it:getActualWeight() return self._wt end
    function it:getInventory() local c = self._cap; return { getCapacity = function() return c end } end
    return it
end
local function is(item, fam) return S.of(item) == P.mask(S.FAMILIES[fam]) end
check("AUTO: an Axe held in two hands: the axe", is(weapon({ cats = { "Axe" }, two = true, wt = 3 }), "axe"))
check("AUTO: an Axe in one hand: the hatchet", is(weapon({ cats = { "Axe" }, wt = 1.2 }), "hatchet"))
check("AUTO: a Blunt hammer: the hammer", is(weapon({ cats = { "SmallBlunt" }, type = "ClawHammer", wt = 1 }), "hammer"))
check("AUTO: a mallet: the hammer", is(weapon({ cats = { "Blunt" }, type = "RubberMallet", wt = 1 }), "hammer"))
check("AUTO: a sledge: the sledgehammer", is(weapon({ cats = { "Blunt" }, type = "MySledge", two = true, wt = 6 }), "sledgehammer"))
check("AUTO: a heavy two-handed hammer: the sledgehammer", is(weapon({ cats = { "Blunt" }, type = "WarHammer", two = true, wt = 5 }), "sledgehammer"))
check("AUTO: a pick: the pickaxe", is(weapon({ cats = { "Axe" }, type = "IcePick", two = true, wt = 3 }), "pickaxe"))
check("AUTO: a two-handed bat: straight 5", is(weapon({ cats = { "Blunt" }, type = "Bat", two = true, wt = 1.5, reach = 1.3 }), "bat"))
check("AUTO: a spear: straight 7", is(weapon({ cats = { "Spear" }, two = true, wt = 1.5, reach = 1.6 }), "spear"))
check("AUTO: a pipe (one hand, long reach): straight 4", is(weapon({ cats = { "Blunt" }, type = "Pipe", wt = 1.5, reach = 1.25 }), "crowbar"))
check("AUTO: a small blade: straight 2", is(weapon({ cats = { "SmallBlade" }, wt = 0.3, reach = 0.9 }), "knife"))
check("AUTO: a two-handed gun: the rifle", is(weapon({ ranged = true, two = true, wt = 3.5, reach = 15 }), "rifle"))
check("AUTO: a long-range gun: the long rifle", is(weapon({ ranged = true, two = true, wt = 4, reach = 30 }), "longrifle"))
check("AUTO: a sawed-off: the short shotgun", is(weapon({ ranged = true, two = true, type = "SawedOffShotgun", wt = 2.5, reach = 6 }), "shotgun"))
check("AUTO: a one-handed gun: the pistol", is(weapon({ ranged = true, wt = 0.9 }), "pistol"))
check("AUTO: a revolver: the revolver", is(weapon({ ranged = true, type = "MyRevolver", wt = 1 }), "revolver"))
check("AUTO: a can (0.6): a 1 x 3 block (0.1's 1 x 2, scaled)", (function() local m = S.of(thing({ wt = 0.6 })); return m.w == 1 and m.h == 3 and m.n == 3 end)())
check("AUTO: a small thing (0.2): one square", S.of(thing({ wt = 0.2 })).n == 1)
check("AUTO: a heavy thing (8): 4 x 4 (0.1's 3 x 3)", (function() local m = S.of(thing({ wt = 8 })); return m.w == 4 and m.h == 4 end)())
check("AUTO: a jacket (1.0): 3 x 3 folded (0.1's 2 x 2)", (function() local m = S.of(thing({ class = "Clothing", wt = 1.0 })); return m.w == 3 and m.h == 3 end)())
local bag = thing({ class = "InventoryContainer", cap = 10 })
check("AUTO: a bag: its own grid's rectangle (capacity 10 at 5.6 a unit: 56 squares, 8 x 7)", (function() local m = S.of(bag); return m.w == 8 and m.h == 7 end)())

-- ---------------------------------------------------------------------------
-- 4. THE HAND-MADE LIST and 0.1's way
-- ---------------------------------------------------------------------------
local axeItem = weapon({ cats = { "Blunt" }, wt = 1 })   -- (would come out straight)
axeItem._ft = "Base.Axe"
check("LIST: Base.Axe is the axe, whatever the rule says", is(axeItem, "axe"))
check("LIST: a guitar is a T, wide end at the foot", S.of(thing({ ft = "Base.GuitarAcoustic", wt = 2 })).str == ".X./.X./.X./.X./.X./XXX/XXX")
S.set("Mod.Odd", "XX/XX")
check("LIST: a mod's S.set wins", S.of(thing({ ft = "Mod.Odd", wt = 9 })).str == "XX/XX")
S.set("Mod.Bad", "....")
check("LIST: a pattern with no square is ignored", S.table["Mod.Bad"] == nil)
Z.set("Mod.Old", 2, 4)
check("0.1: ZMS.Sizes.set still makes a block, in 0.2's squares (2 x 4 -> 3 x 6)", (function() local m = S.of(thing({ ft = "Mod.Old", wt = 0.1 })); return m.w == 3 and m.h == 6 and m.n == 18 end)())
check("0.1: ZMS.Sizes.of answers the box round the shape", (function() local w, h = Z.of(axeItem); return w == 3 and h == 6 end)())

-- ---------------------------------------------------------------------------
-- 5. AN OLDER ZeD-GUI (hook version 1): every shape as its box, a block
-- ---------------------------------------------------------------------------
check("MASKS: no ZeD loaded (a server, this test): shapes count", ZMS.Config.masks() == true)
ZeD = { GridLayout = { VERSION = 1 } }
local blk = S.pieceShape(axeItem)
check("MASKS: hook version 1: the axe goes as its 3 x 6 box", ZMS.Config.masks() == false and blk.w == 3 and blk.h == 6 and blk.n == 18)
ZeD.GridLayout.VERSION = 2
check("MASKS: hook version 2: the axe's own shape", S.pieceShape(axeItem) == P.mask(S.FAMILIES.axe))
ZeD = nil

print(string.format("shapes_test: %d checks, %d failed", n, fails))
if fails > 0 then os.exit(1) end
