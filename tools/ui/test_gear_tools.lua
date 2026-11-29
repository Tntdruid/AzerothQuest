-- The gear advisor offered a Skinning Knife as an upgrade. It is a tool (weapon subclass Miscellaneous), like
-- the Mining Pick and Blacksmith Hammer, and fishing poles are tools too: none of them is suggested.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
-- GearUpgrades.lua creates frames when it loads: give it frames whose methods do nothing.
local function mockFrame()
	return setmetatable({}, {__index = function() return function() return mockFrame() end end})
end
CreateFrame = function() return mockFrame() end
UIParent = mockFrame()
SlashCmdList = {}
assert(loadfile(root .. "/GearUpgrades.lua"))("AzerothQuest")
local canUseWeapon = AzerothQuest.GearUpgrades.canUseWeapon
for _, class in ipairs({"HUNTER", "WARRIOR", "ROGUE", "MAGE"}) do
	assert(not canUseWeapon(class, "INVTYPE_WEAPON", "Miscellaneous"), class .. ": the Skinning Knife is a tool")
	assert(not canUseWeapon(class, "INVTYPE_2HWEAPON", "Fishing Poles"), class .. ": a fishing pole is a tool")
end
assert(canUseWeapon("HUNTER", "INVTYPE_WEAPON", "One-Handed Axes"), "a hunter still gets axes")
assert(canUseWeapon("MAGE", "INVTYPE_TRINKET", "Miscellaneous"), "Miscellaneous armor such as trinkets is not a tool")
-- Armor counts little outside tanks: a grey mail chest with 350 armor beat a blue leather one with +5 agility and
-- +4 stamina for a hunter.
local gear = AzerothQuest.GearUpgrades
local physical = gear.ROLE_WEIGHTS.physical
local grey = gear.scoreStats({RESISTANCE0_NAME = 350}, physical)
local blue = gear.scoreStats({ITEM_MOD_AGILITY_SHORT = 5, ITEM_MOD_STAMINA_SHORT = 4, RESISTANCE0_NAME = 120}, physical)
assert(blue > grey, ("the blue item with stats wins: %.2f against %.2f"):format(blue, grey))
assert(gear.scoreStats({RESISTANCE0_NAME = 100}, physical) > 0, "an item with only armor still scores")
assert(gear.ROLE_WEIGHTS.tank.ARMOR > physical.ARMOR, "armor still counts more for tanks")
print("PASS: tools such as the Skinning Knife are not gear upgrades")
