-- CustomItemFix, built in: a custom item the client shows with a question mark gets its icon from GetItemInfo in the
-- bags (GetContainerItemInfo), and nothing is done while CustomItemFix itself is loaded.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local ItemIcons = assert(addon.ItemIcons, "ItemIcons.lua is in the TOC")
select = select or function(n, ...) return (({...})[n]) end
local hooked = {}
hooksecurefunc = function(name) hooked[name] = true end
CreateFrame = function() return {SetScript = function() end, RegisterEvent = function() end} end
GetContainerItemLink = function() return "|Hitem:900001:0|h[Glassweb Silk]|h" end
GetItemInfo = function(item)
	assert(item:find("900001", 1, true))
	return "Glassweb Silk", item, 1, 45, 0, "Quest", "Quest", 20, "", "Interface/Icons/INV_Fabric_Silk_02"
end
GetContainerItemInfo = function() return "Interface/Icons/INV_Misc_QuestionMark", 3, nil, 1, nil end

local loaded = true
IsAddOnLoaded = function(name) return name == "CustomItemFix" and loaded end
ItemIcons.install()
assert(not ItemIcons.installed and not next(hooked), "CustomItemFix enabled: nothing done")
loaded = false
ItemIcons.install()
assert(ItemIcons.installed and hooked.ContainerFrame_Update and hooked.ActionButton_Update, "installed")
local texture, count = GetContainerItemInfo(0, 1)
assert(texture == "Interface/Icons/INV_Fabric_Silk_02" and count == 3, "the item's own icon: " .. tostring(texture))

-- Any client language: Attack and Auto Shot by spell ID, armor and weapons by where they are worn.
GetSpellInfo = function(id) return ({[6603] = "Angreifen", [75] = "Automatischer Schuss"})[id] end
assert(ItemIcons.weaponSlotForSpell("Angreifen") == 16 and ItemIcons.weaponSlotForSpell("Automatischer Schuss") == 18,
	"German Attack and Auto Shot find their weapon slots")
assert(ItemIcons.weaponSlotForSpell("Attack") == nil, "names come from the client, not English text")
local equipLocs = {["|Hitem:1|h"] = "INVTYPE_CHEST", ["|Hitem:2|h"] = "INVTYPE_RANGEDRIGHT", ["|Hitem:3|h"] = "INVTYPE_BAG",
	["|Hitem:4|h"] = ""}
GetItemInfo = function(link) return "x", link, 1, 1, 1, "Rüstung", "Stoff", 1, equipLocs[link] end
assert(ItemIcons.isWornGear("|Hitem:1|h") and ItemIcons.isWornGear("|Hitem:2|h"), "armor and a gun are worn gear")
assert(not ItemIcons.isWornGear("|Hitem:3|h") and not ItemIcons.isWornGear("|Hitem:4|h"), "a bag and silk are not")

print("PASS: custom item icons are fixed without CustomItemFix, in any client language")
