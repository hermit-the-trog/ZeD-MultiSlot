-- ZeD-MultiSlot/42/media/lua/shared/ZeDMultiSlot/SizeTable.lua
-- ============================================================================
-- THE HAND-MADE SIZES: the items the automatic rule gets wrong.
--
-- What this file is for
--   Sizes.lua sizes every item from its kind and weight. A few come out
--   wrong: an axe is short for a two-hander but has a wide head, a guitar is
--   light but big. Each line here overrides one item type.
--
-- How to make your own
--   Copy this file into your own mod as shared/<YourMod>/MultiSlotSizes.lua,
--   keep the first two lines, and list your items. Or call ZMS.Sizes.set from
--   anywhere that runs after this add-on's shared files. Your mod does not
--   need to require ZeD Multi-Slot: the "if" below makes your file do nothing
--   when the add-on is not on.
--
--   The numbers are squares across, then squares down, as the item lies
--   before the player turns it. Long things are 1 across, N down.
-- ============================================================================

require "ZeDMultiSlot/Sizes"
if not (ZMS and ZMS.Sizes) then return end
local set, share = ZMS.Sizes.set, ZMS.Sizes.setShare

-- Two-handed tools with a wide head
set("Base.Axe", 2, 4)
set("Base.WoodAxe", 2, 4)
set("Base.Sledgehammer", 2, 4)
set("Base.Sledgehammer2", 2, 4)
set("Base.PickAxe", 2, 4)
set("Base.Shovel", 1, 5)
set("Base.Shovel2", 1, 5)
set("Base.GardenHoe", 1, 5)
set("Base.Rake", 2, 5)
set("Base.LeafRake", 2, 5)

-- Light but big
set("Base.GuitarAcoustic", 2, 5)
set("Base.GuitarElectric", 2, 4)
set("Base.GuitarElectricBass", 2, 5)
set("Base.Keytar", 2, 4)
set("Base.Mov_Umbrella", 1, 4)
set("Base.FishingRod", 1, 5)
set("Base.CraftedFishingRod", 1, 5)

-- Heavy and awkward
set("Base.PropaneTank", 2, 3)
set("Base.CarBattery1", 2, 2)
set("Base.CarBattery2", 2, 2)
set("Base.CarBattery3", 2, 2)
set("Base.Generator", 4, 4)

-- Small for their weight
set("Base.WaterBottle", 1, 2)
set("Base.PopBottle", 1, 2)
set("Base.Pot", 2, 2)
set("Base.Saucepan", 2, 2)
set("Base.Pan", 2, 2)
set("Base.Book", 1, 2)

-- Shared squares beyond the automatic ones
share("Base.Nails", 50)
share("Base.Screws", 50)
share("Base.Paperclip", 50)
share("Base.Matches", 5)
share("Base.Pills", 5)
