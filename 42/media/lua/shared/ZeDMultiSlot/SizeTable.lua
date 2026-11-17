-- ZeD-MultiSlot/42/media/lua/shared/ZeDMultiSlot/SizeTable.lua
-- ============================================================================
-- THE HAND-MADE SHAPES: the items the automatic rule gets wrong.
--
-- What this file is for
--   Shapes.lua shapes every item from its kind and weight. Some come out
--   wrong: a guitar is light but big, a shovel is a long pole, a saucepan has
--   a handle. Each line here sets one item type's shape. (0.2: the 0.1 sizes
--   that lived here are converted to shapes in the finer squares.)
--
-- How to make your own
--   Copy this file into your own mod as shared/<YourMod>/MultiSlotShapes.lua,
--   keep the first two lines, and list your items. Or call ZMS.Shapes.set from
--   anywhere that runs after this add-on's shared files. Your mod does not
--   need to require ZeD Multi-Slot: the "if" below makes your file do nothing
--   when the add-on is not on.
--
--   A shape is written row by row, as the item lies before the player turns
--   it: X is a square, a dot is a hole, "/" starts the next row. The game's
--   picture goes in the first square (the top row's leftmost X). Keep to the
--   families (Shapes.lua): straight runs, a head on one side, a T, a long gun,
--   a pistol, or a plain block.
-- ============================================================================

require "ZeDMultiSlot/Shapes"
if not (ZMS and ZMS.Shapes) then return end
local set, F = ZMS.Shapes.set, ZMS.Shapes.FAMILIES
local share = ZMS.Sizes.setShare
local straight = ZMS.Shapes.straight

-- The approved examples (the director's shapes)
set("Base.Axe", F.axe)
set("Base.WoodAxe", F.axe)
set("Base.HandAxe", F.hatchet)
set("Base.AxeStone", F.hatchet)
set("Base.Sledgehammer", F.sledgehammer)
set("Base.Sledgehammer2", F.sledgehammer)
set("Base.PickAxe", F.pickaxe)
set("Base.Hammer", F.hammer)
set("Base.BallPeenHammer", F.hammer)
set("Base.ClubHammer", F.hammer)
set("Base.WoodenMallet", F.hammer)
set("Base.HuntingKnife", F.knife)
set("Base.KitchenKnife", F.knife)
set("Base.Crowbar", F.crowbar)
set("Base.MetalPipe", F.crowbar)
set("Base.BaseballBat", F.bat)
set("Base.SpearCrafted", F.spear)
set("Base.Pistol", F.pistol)
set("Base.Pistol2", F.pistol)
set("Base.Pistol3", F.pistol)
set("Base.Revolver", F.revolver)
set("Base.Revolver_Long", F.revolver)
set("Base.Revolver_Short", F.pistol)
set("Base.Shotgun", F.rifle)
set("Base.ShotgunSawnoff", F.shotgun)
set("Base.DoubleBarrelShotgun", F.rifle)
set("Base.DoubleBarrelShotgunSawnoff", F.shotgun)
set("Base.VarmintRifle", F.rifle)
set("Base.AssaultRifle", F.rifle)
set("Base.AssaultRifle2", F.rifle)
set("Base.HuntingRifle", F.longrifle)

-- Long poles: straight
set("Base.Shovel", F.spear)
set("Base.Shovel2", F.spear)
set("Base.SnowShovel", F.spear)
set("Base.GardenHoe", F.spear)
set("Base.Broom", F.spear)
set("Base.Mop", F.spear)
set("Base.FishingRod", F.spear)
set("Base.CraftedFishingRod", F.spear)
set("Base.Mov_Umbrella", F.bat)
set("Base.UmbrellaBlack", F.bat)
set("Base.UmbrellaBlue", F.bat)
set("Base.UmbrellaRed", F.bat)
set("Base.UmbrellaWhite", F.bat)

-- A head on a long handle: a T
set("Base.Rake", "XXX/.X./.X./.X./.X./.X./.X.")
set("Base.LeafRake", "XXX/.X./.X./.X./.X./.X./.X.")

-- Guitars: a T with its wide end at the foot (the body), the neck up
set("Base.GuitarAcoustic", ".X./.X./.X./.X./.X./XXX/XXX")
set("Base.GuitarElectric", ".X./.X./.X./.X./XXX/XXX")
set("Base.GuitarElectricBass", ".X./.X./.X./.X./.X./XXX/XXX")
set("Base.Keytar", "XXXXX/XXXXX")

-- A pan with a handle: a head on one side
set("Base.Pan", F.hatchet)
set("Base.Saucepan", F.hatchet)
set("Base.GridlePan", F.hatchet)

-- Heavy and awkward (blocks, in the finer squares)
set("Base.PropaneTank", "XXX/XXX/XXX/XXX")
set("Base.CarBattery1", "XXX/XXX/XXX")
set("Base.CarBattery2", "XXX/XXX/XXX")
set("Base.CarBattery3", "XXX/XXX/XXX")
set("Base.Generator", "XXXXXX/XXXXXX/XXXXXX/XXXXXX/XXXXXX/XXXXXX")

-- Small for their weight
set("Base.WaterBottle", straight(3))
set("Base.PopBottle", straight(3))
set("Base.Pot", "XXX/XXX/XXX")
set("Base.Book", "XX/XX")

-- Shared squares beyond the automatic ones
share("Base.Nails", 50)
share("Base.Screws", 50)
share("Base.Paperclip", 50)
share("Base.Matches", 5)
share("Base.Pills", 5)
