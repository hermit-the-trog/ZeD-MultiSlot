-- ZeD-MultiSlot/42/media/lua/client/ZeDMultiSlot/Options.lua
-- ============================================================================
-- THE PLAYER'S OPTIONS, and how they get into ZeD's options screen.
--
-- What this file is for
--   Two steps, and you need both for your own add-on:
--
--   1. Make the options with the game's own API, PZAPI.ModOptions. That is
--      what saves them (Zomboid/Lua/ModOptions.ini) and what every mod uses.
--      On its own, the game shows them on the Mods page of its options.
--
--   2. Tell ZeD about them with ZeD.Options.addGroup. ZeD then shows them as
--      a group on ZeD setup, drawn with ZeD's own controls (checkboxes, radio
--      buttons), with the help band, Find and Reset to defaults, exactly like
--      ZeD's own options. Nothing is stored twice: ZeD draws the same option.
--
-- Rules that keep a player's saved choice meaning the same thing
--   * A combo box is saved as its item's POSITION (1, 2, ...). Never insert
--     or reorder items once you've shipped: only add new ones at the end.
--   * ZeD's on/off checkbox reads item 1 as Off and item 2 as On.
--   * Make the options when the file loads (not in an event), so they exist
--     on the main menu, before any game starts.
--
-- These are the player's own. The world's rule (Space counts and the rest)
-- is a sandbox setting: shared/ZeDMultiSlot/Config.lua.
-- ============================================================================

require "PZAPI/ModOptions"
require "ZeDMultiSlot/Config"

ZMS = ZMS or {}
ZMS.Options = ZMS.Options or {}
local O = ZMS.Options

local opts = PZAPI.ModOptions:create(ZMS.Config.MOD_ID, getText("UI_ZMS_Name"))

-- An Off / On switch (item 1 Off, item 2 On: what ZeD's checkbox expects).
local function onOff(id, nameKey, on)
    local o = opts:addComboBox(id, getText(nameKey), getText(nameKey .. "Tip"))
    o:addItem(getText("UI_Off"), not on)
    o:addItem(getText("UI_On"), on)
    return o
end

local sizes  = onOff("sizes", "UI_ZMS_Opt_Sizes", true)
local empty  = onOff("showEmpty", "UI_ZMS_Opt_Empty", true)
local newGo  = opts:addComboBox("newGo", getText("UI_ZMS_Opt_NewGo"), getText("UI_ZMS_Opt_NewGoTip"))
newGo:addItem(getText("UI_ZMS_Opt_NewGoGap"), true)
newGo:addItem(getText("UI_ZMS_Opt_NewGoEnd"), false)
local turnFit = onOff("turnFit", "UI_ZMS_Opt_TurnFit", true)
local noFit   = onOff("noFitMark", "UI_ZMS_Opt_NoFit", true)

-- What the rest of the add-on reads. Read the option each time (getValue is
-- cheap): a change on the options screen then holds at once, no restart.
local function on(o) return (o:getValue() or 2) == 2 end
function O.sizesOn()   return on(sizes) or ZMS.Config.spaceCounts() end   -- (with Space counts the sizes always show)
function O.showEmpty() return on(empty) end
function O.newToEnd()  return (newGo:getValue() or 1) == 2 end
function O.turnToFit() return on(turnFit) end
function O.noFitMark() return on(noFit) end

-- When an option changes, every grid should be laid out again.
opts.apply = function()
    if ZeD and ZeD.GridLayout and ZeD.GridLayout.dirty then ZeD.GridLayout.dirty(nil) end
end

-- ----------------------------------------------------------------------------
-- STEP 2: the group on ZeD setup. The row shape is ZeD's own
-- (G.ZED_GROUPS in ZeD's ZeD_MainMenuOptionGroups.lua):
--   { option id, style }   style: "onoff" a checkbox, "radio" radio buttons,
--                          nil a pop-up menu
--   needs = id             the row dims while that switch (one of OURS) is off,
--   needsWhy = key         with this line saying why
--   default = item         the item ZeD's Reset to defaults goes back to (2 = On)
-- The full row shape is in ZeD's shared/ZeD/AddonOptions.lua header.
-- ----------------------------------------------------------------------------
local function addToZeD()
    -- ZeD.Options.VERSION is ZeD's promise about this call's shape (1: the one used here)
    if O._inZeD or not (ZeD and ZeD.Options and ZeD.Options.addGroup and (ZeD.Options.VERSION or 0) >= 1) then return end
    O._inZeD = ZeD.Options.addGroup {
        owner = ZMS.Config.MOD_ID,
        title = "UI_ZMS_Options_Group",
        after = "UI_ZeD_Options_ZedWindows",          -- next to ZeD's own inventory options
        rows  = {
            { "sizes", "onoff", default = 2 },
            { "showEmpty", "onoff", default = 2 },
            { "newGo", "radio", default = 1 },
            { "turnFit", "onoff", default = 2 },
            { "noFitMark", "onoff", default = 2, needs = "sizes", needsWhy = "UI_ZMS_Opt_NeedsSizes" },
        },
    } == true                                          -- (addGroup answers true when ZeD took the group)
end
addToZeD()                          -- ZeD loads first (mod.info requires it), so normally now
Events.OnGameBoot.Add(addToZeD)     -- and once more after every mod has loaded, in case

return O
