-- ZeD-MultiSlot/42/media/lua/shared/ZeDMultiSlot/Config.lua
-- ============================================================================
-- THE WORLD SETTINGS, READ IN ONE PLACE.
--
-- What this file is for
--   The add-on has two kinds of settings:
--     * World settings (sandbox options): the rule itself, bag room, pockets,
--       bags in bags, overflow, small things sharing a square. The host picks
--       them when the world is made; on a server the server's choice holds for
--       everyone. They live in media/sandbox-options.txt and the game hands
--       them to Lua as SandboxVars.ZeDMultiSlot.<Name>.
--     * Player settings (mod options): how the grid LOOKS for you. Those are
--       client only and live in client/ZeDMultiSlot/Options.lua.
--   This file reads the world settings. It sits in shared/ because the rule
--   (Rule.lua) runs on the server too, and the server has no client files.
--
-- How to make your own
--   1. Declare the option in media/sandbox-options.txt:
--          option MyMod.MyThing { type = enum, numValues = 2, default = 1,
--                                 page = MyMod, translation = MyMod_MyThing, }
--   2. Name it in media/lua/shared/Translate/EN/Sandbox.json:
--          "Sandbox_MyMod_MyThing": "My thing",
--          "Sandbox_MyMod_MyThing_option1": "First choice", ...
--   3. Read it with SandboxVars.MyMod.MyThing. An enum is a number from 1.
--   Always read it through a function like the ones below, never once at file
--   load: SandboxVars is filled when a world loads, after the files load.
-- ============================================================================

ZMS = ZMS or {}
ZMS.Config = ZMS.Config or {}
local C = ZMS.Config

-- The add-on's id. The same word names its sandbox page (SandboxVars.ZeDMultiSlot),
-- its mod options (PZAPI.ModOptions "ZeDMultiSlot") and its folder in 42/mod.info.
C.MOD_ID = "ZeDMultiSlot"

-- One sandbox value, or the fallback when the world has none (a world made
-- before the add-on was turned on, or the main menu where no world is loaded).
local function sv(name, fallback)
    local page = SandboxVars and SandboxVars[C.MOD_ID]
    local v = page and page[name]
    if v == nil then return fallback end
    return v
end

--- Space counts? (Rule: 1 Sizes shown, 2 Space counts.) The director's default
--- for a new world is Sizes shown (Nov 15 2026).
function C.spaceCounts() return sv("Rule", 1) == 2 end

--- How many squares a bag gets per unit of capacity (BagRoom: 1 Tight, 2 Standard, 3 Roomy).
--- 0.2: an item takes more squares than in 0.1 (its shape), so a bag has 2.25 times as many
--- (0.1's 2.0 / 2.5 / 3.0 per unit) and holds about what it held in 0.1. (The squares are four
--- fifths of ZeD's since Nov 18 2026, so a bag takes more room on screen than in 0.1.)
local ROOM = { 4.5, 5.6, 6.75 }
function C.squaresPerCapacity() return ROOM[sv("BagRoom", 2)] or 5.6 end

--- Your own inventory's grid, with no bag (Pockets: 1 is 5 x 3, 2 is 6 x 5, 3 is 8 x 6;
--- 0.1's 3 x 2, 4 x 3 and 5 x 4 in 0.2's finer squares).
local POCKETS = { { 5, 3 }, { 6, 5 }, { 8, 6 } }
function C.pockets()
    local p = POCKETS[sv("Pockets", 2)] or POCKETS[2]
    return p[1], p[2]
end

--- Bags in bags (Nest: 1 at their own size, 2 not allowed).
function C.bagsInBags() return sv("Nest", 1) == 1 end

--- Things with no room (Overflow: 1 hold in Overflow, 2 drop on the floor).
function C.dropOverflow() return sv("Overflow", 1) == 2 end

--- Small things share a square (Share: a true/false option, on by default).
function C.share() return sv("Share", true) == true end

--- Shapes on (0.2)? Only with a ZeD-GUI whose grid hook draws them (ZeD.GridLayout.VERSION 2
--- or later). An older ZeD-GUI draws blocks only: each shape then takes its box, as a block, so
--- the add-on never breaks on it. With no ZeD loaded (a server, the tests) shapes count.
function C.masks()
    local GL = ZeD and ZeD.GridLayout
    if GL then return (GL.VERSION or 1) >= 2 end
    return true
end

--- The squares' size as a share of ZeD's own: four fifths (the director, Nov 18 2026). 0.2.0-beta1 had two thirds;
--- the director asked for squares "big enough for picture so you can see things at a glance", then, after seeing
--- ZeD's full size fill the default windows (3 squares across), "a little bit smaller".
C.SCALE = 0.8

return C
