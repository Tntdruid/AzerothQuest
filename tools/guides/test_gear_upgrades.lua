local root = assert(arg[1], "addon root required")

local tocFile = assert(io.open(root .. "/AzerothQuest.toc", "r"))
local toc = tocFile:read("*a")
tocFile:close()
assert(toc:find("GearUpgrades.lua", 1, true), "the gear advisor must load from the addon TOC")

AzerothQuest = {}
NUM_BAG_SLOTS = 0
UnitClass = function() return "Mage", "MAGE" end
UnitLevel = function() return 80 end
CreateFrame = function()
	local frame = {}
	function frame:Hide() self.shown = false end
	function frame:Show() self.shown = true end
	function frame:SetScript() end
	function frame:RegisterEvent() end
	return frame
end
SlashCmdList = {}
hooksecurefunc = function(target, method, callback)
	local original = target[method]
	target[method] = function(...)
		original(...)
		callback(...)
	end
end
local knownSpells = {}
IsSpellKnown = function(spellId) return knownSpells[spellId] end
GetActiveTalentGroup = function() return 1 end
GetNumTalentTabs = function() return 3 end
GetTalentTabInfo = function(tab)
	return "Talent tab", "", tab == 1 and 31 or 0
end

local items = {
	[100] = {name = "Worn Hood", level = 10, requiredLevel = 1, equipLoc = "INVTYPE_HEAD"},
	[200] = {name = "Better Hood", level = 20, requiredLevel = 1, equipLoc = "INVTYPE_HEAD"},
	[201] = {name = "Worse Hood", level = 5, requiredLevel = 1, equipLoc = "INVTYPE_HEAD"},
	[300] = {name = "Unusable Hood", level = 30, requiredLevel = 1, equipLoc = "INVTYPE_HEAD"},
	[24434] = {name = "The Discipline Stick", level = 10, requiredLevel = 0, equipLoc = "INVTYPE_2HWEAPON"},
	[26054] = {name = "Blade of Argus", level = 16, requiredLevel = 0, equipLoc = "INVTYPE_WEAPON"},
	[500] = {name = "Hunter's Mace", level = 30, requiredLevel = 1, equipLoc = "INVTYPE_2HWEAPON", subType = "Two-Handed Maces"},
	[501] = {name = "Hunter's Axe", level = 20, requiredLevel = 1, equipLoc = "INVTYPE_2HWEAPON", subType = "Two-Handed Axes"},
	[502] = {name = "Hunter's One-Handed Mace", level = 30, requiredLevel = 1, equipLoc = "INVTYPE_WEAPON", subType = "One-Handed Maces"},
}
local itemStats = {
	[100] = {ITEM_MOD_SPELL_POWER_SHORT = 10},
	[200] = {ITEM_MOD_SPELL_POWER_SHORT = 20},
	[201] = {ITEM_MOD_SPELL_POWER_SHORT = 8},
	[300] = {ITEM_MOD_SPELL_POWER_SHORT = 50},
	[24434] = {DAMAGE_PER_SECOND = 5.76},
	[26054] = {ITEM_MOD_AGILITY_SHORT = 1, ITEM_MOD_STAMINA_SHORT = 1, DAMAGE_PER_SECOND = 8.13},
	[500] = {DAMAGE_PER_SECOND = 100},
	[501] = {DAMAGE_PER_SECOND = 10},
	[502] = {DAMAGE_PER_SECOND = 100},
}

local function itemId(itemLink)
	return tonumber(itemLink:match("item:(%d+)"))
end

GetItemInfo = function(itemLink)
	local item = items[itemId(itemLink)]
	if not item then return nil end
	return item.name, itemLink, 3, item.level, item.requiredLevel, "Armor", item.subType or "Cloth", 1, item.equipLoc
end
-- The 3.3.5 auction house list leaves out hidden subclasses, so its positions are not subclass IDs.
GetAuctionItemSubClasses = function(classId)
	if classId == 1 then
		return "One-Handed Axes", "Two-Handed Axes", "Bows", "Guns", "One-Handed Maces", "Two-Handed Maces",
			"Polearms", "One-Handed Swords", "Two-Handed Swords", "Staves", "Fist Weapons", "Miscellaneous",
			"Daggers", "Thrown", "Crossbows", "Wands", "Fishing Poles"
	elseif classId == 2 then
		return "Miscellaneous", "Cloth", "Leather", "Mail", "Plate", "Shields", "Librams", "Idols", "Totems", "Sigils"
	end
end
GetItemStats = function(itemLink)
	return itemStats[itemId(itemLink)]
end
local questRewardLink
GetNumQuestChoices = function()
	return questRewardLink and 1 or 0
end
GetNumQuestRewards = function()
	return 0
end
GetQuestItemLink = function(buttonType, index)
	return buttonType == "choice" and index == 1 and questRewardLink or nil
end
IsEquippableItem = function(itemLink)
	return itemId(itemLink) ~= 300
end
local equippedItemId = 100
local bagItems = {"item:200", "item:201", "item:300"}
GetInventoryItemLink = function(_, slot)
	if slot == 1 and equippedItemId == 100 then
		return "item:100"
	end
	if slot == 16 and equippedItemId then
		return "item:" .. equippedItemId
	end
end
GetContainerNumSlots = function(bag)
	return bag == 0 and #bagItems or 0
end
GetContainerItemLink = function(bag, slot)
	if bag ~= 0 then return nil end
	return bagItems[slot]
end

local mockAceGUI = {}
function mockAceGUI:Create(widgetType)
	if widgetType == "Label" then
		local label = {}
		function label:SetFullWidth() end
		function label:SetRelativeWidth() end
		function label:SetText(text) self.text = text end
		function label:SetColor() end
		return label
	end
	if widgetType == "Button" then
		local button = {}
		function button:SetText() end
		function button:SetRelativeWidth() end
		function button:SetCallback() end
		return button
	end
	local window = {children = {}, shown = true, frame = {shown = true, width = 420, height = 300}}
	function window.frame:SetFrameStrata() end
	function window.frame:SetToplevel() end
	function window.frame:SetAlpha() end
	function window.frame:ClearAllPoints() end
	function window.frame:SetPoint() end
	function window.frame:Show() self.shown = true end
	function window.frame:Raise() end
	function window:SetTitle(title) self.title = title end
	function window:SetLayout() end
	function window:SetWidth() end
	function window:SetHeight() end
	function window:SetCallback(_, callback) self.onClose = callback end
	function window:ReleaseChildren() self.children = {} end
	function window:AddChild(child) self.children[#self.children + 1] = child end
	function window:DoLayout() end
	function window:Show()
		self.shown = true
		self.frame.shown = true
	end
	function window:Hide()
		self.shown = false
		self.frame.shown = false
		if self.onClose then self.onClose(self) end
	end
	function window.frame:IsShown() return self.shown end
	function window.frame:IsVisible() return self.shown end
	function window.frame:GetWidth() return self.width end
	function window.frame:GetHeight() return self.height end
	return window
end
LibStub = function(library)
	assert(library == "AceGUI-3.0", "the gear advisor should use its existing AceGUI dependency")
	return mockAceGUI
end

assert(loadfile(root .. "/GearUpgrades.lua"))()
local suggestions, role = AzerothQuest.GearUpgrades.FindUpgrades()
assert(role == "caster", "Mage Arcane talents should select caster weights")
assert(#suggestions == 1, "only the better usable hood should be recommended")
assert(suggestions[1].name == "Better Hood", "the highest-scoring bag item should be recommended")
assert(suggestions[1].label == "Head", "the recommendation should identify its equipment slot")
assert(math.abs(suggestions[1].gain - 10) < 0.001, "the recommendation should report the weighted score gain")
AzerothQuest.GearUpgrades:SetEnabled(true)
assert(AzerothQuest.GearUpgrades.panel.shown, "enabling the option should show the advisor panel")
assert(AzerothQuest.GearUpgrades:IsPanelShown(), "the addon should be able to diagnose panel visibility")
assert(AzerothQuest.GearUpgrades:GetPanelStatus() == "shown=yes visible=yes size=420x300",
	"the advisor should force and report a visible centered window")
assert(AzerothQuest.GearUpgrades.panel.title == "Gear upgrades - Mage caster",
	"the advisor should identify the active class and role")
assert(AzerothQuest.GearUpgrades.panel.children[1].text:find("Bag: Head", 1, true),
	"bag upgrades should include their source and equipment slot")
AzerothQuest.GearUpgrades:SetEnabled(false)
assert(not AzerothQuest.GearUpgrades.panel.shown, "disabling the option should hide the advisor panel")

UnitClass = function() return "Warlock", "WARLOCK" end
equippedItemId = 24434
bagItems = {}
questRewardLink = "item:26054"
local warlockSuggestions, warlockRole = AzerothQuest.GearUpgrades.FindUpgrades()
assert(warlockRole == "caster", "Warlocks should use caster stat weights")
assert(#warlockSuggestions == 1 and warlockSuggestions[1].name == "Blade of Argus",
	"Blade of Argus should be considered as a quest reward against The Discipline Stick for a Warlock")
assert(warlockSuggestions[1].source == "Quest reward", "quest reward suggestions should identify their source")
AzerothQuest.GearUpgrades:SetEnabled(true)
assert(AzerothQuest.GearUpgrades.panel.children[1].text:find("Reward: One hand", 1, true),
	"the panel should identify the Blade of Argus as a one-hand quest reward")

UnitClass = function() return "Hunter", "HUNTER" end
equippedItemId = 24434
bagItems = {"item:500", "item:501", "item:502"}
questRewardLink = nil
local hunterSuggestions = AzerothQuest.GearUpgrades.FindUpgrades()
assert(#hunterSuggestions == 1 and hunterSuggestions[1].name == "Hunter's Axe",
	"hunters should not see mace upgrades but should still see usable weapon upgrades")

local nextWeaponItemId = 600
local function assertWeaponFiltering(class, unusableSubType, unusableEquipLoc, usableSubType, usableEquipLoc)
	local unusableId, usableId = nextWeaponItemId, nextWeaponItemId + 1
	nextWeaponItemId = nextWeaponItemId + 2
	items[unusableId] = {name = class .. " unusable", level = 20, requiredLevel = 1,
		equipLoc = unusableEquipLoc, subType = unusableSubType}
	items[usableId] = {name = class .. " usable", level = 20, requiredLevel = 1,
		equipLoc = usableEquipLoc, subType = usableSubType}
	itemStats[unusableId] = {DAMAGE_PER_SECOND = 100, ITEM_MOD_STAMINA_SHORT = 100}
	itemStats[usableId] = {DAMAGE_PER_SECOND = 10, ITEM_MOD_STAMINA_SHORT = 10}
	UnitClass = function() return class, class end
	equippedItemId = nil
	bagItems = {"item:" .. unusableId, "item:" .. usableId}
	local suggestions = AzerothQuest.GearUpgrades.FindUpgrades()
	local suggestionNames = {}
	for _, suggestion in ipairs(suggestions) do
		suggestionNames[#suggestionNames + 1] = suggestion.name .. " [" .. suggestion.key .. "]"
	end
	assert(#suggestions == 1 and suggestions[1].name == class .. " usable",
		class .. " should only be recommended weapons it can equip; got " .. table.concat(suggestionNames, ", "))
end

assertWeaponFiltering("WARRIOR", "Wands", "INVTYPE_RANGED", "Bows", "INVTYPE_RANGED")
assertWeaponFiltering("PALADIN", "Staves", "INVTYPE_2HWEAPON", "Two-Handed Axes", "INVTYPE_2HWEAPON")
assertWeaponFiltering("HUNTER", "Two-Handed Maces", "INVTYPE_2HWEAPON", "Two-Handed Axes", "INVTYPE_2HWEAPON")
assertWeaponFiltering("ROGUE", "Wands", "INVTYPE_RANGED", "Thrown", "INVTYPE_THROWN")
assertWeaponFiltering("PRIEST", "One-Handed Swords", "INVTYPE_WEAPON", "Wands", "INVTYPE_RANGED")
assertWeaponFiltering("DEATHKNIGHT", "Bows", "INVTYPE_RANGED", "Two-Handed Axes", "INVTYPE_2HWEAPON")
assertWeaponFiltering("SHAMAN", "One-Handed Swords", "INVTYPE_WEAPON", "Daggers", "INVTYPE_WEAPON")
assertWeaponFiltering("MAGE", "One-Handed Maces", "INVTYPE_WEAPON", "Daggers", "INVTYPE_WEAPON")
assertWeaponFiltering("WARLOCK", "Two-Handed Axes", "INVTYPE_2HWEAPON", "Staves", "INVTYPE_2HWEAPON")
assertWeaponFiltering("DRUID", "One-Handed Swords", "INVTYPE_WEAPON", "One-Handed Maces", "INVTYPE_WEAPON")
assertWeaponFiltering("SHAMAN", "Two-Handed Axes", "INVTYPE_2HWEAPON", "Daggers", "INVTYPE_WEAPON")
-- Wands, daggers and staves sit after the hidden subclasses and must stay usable for casters.
assertWeaponFiltering("MAGE", "Fist Weapons", "INVTYPE_WEAPON", "Wands", "INVTYPE_RANGEDRIGHT")
assertWeaponFiltering("PRIEST", "Fist Weapons", "INVTYPE_WEAPON", "Daggers", "INVTYPE_WEAPON")
assertWeaponFiltering("WARLOCK", "Crossbows", "INVTYPE_RANGEDRIGHT", "Wands", "INVTYPE_RANGEDRIGHT")
assertWeaponFiltering("ROGUE", "Two-Handed Swords", "INVTYPE_2HWEAPON", "Fist Weapons", "INVTYPE_WEAPON")
assertWeaponFiltering("DRUID", "Wands", "INVTYPE_RANGEDRIGHT", "Staves", "INVTYPE_2HWEAPON")

knownSpells[16268] = true
local shamanMaceId = nextWeaponItemId
items[shamanMaceId] = {name = "Shaman trained two-hand mace", level = 20, requiredLevel = 1,
	equipLoc = "INVTYPE_2HWEAPON", subType = "Two-Handed Maces"}
itemStats[shamanMaceId] = {DAMAGE_PER_SECOND = 10, ITEM_MOD_STAMINA_SHORT = 10}
UnitClass = function() return "SHAMAN", "SHAMAN" end
equippedItemId = nil
bagItems = {"item:" .. shamanMaceId}
local trainedShamanSuggestions = AzerothQuest.GearUpgrades.FindUpgrades()
assert(#trainedShamanSuggestions == 1 and trainedShamanSuggestions[1].name == "Shaman trained two-hand mace",
	"shamans with Two-Handed Axes and Maces should be able to get mace recommendations")

-- Learned proficiencies decide: a druid may use polearms, mail and plate never, but only trained skills count.
local function suggestedNames(class, knownSpellIds, skillLines)
	UnitClass = function() return class, class end
	for spellId in pairs(knownSpells) do knownSpells[spellId] = nil end
	for _, spellId in ipairs(knownSpellIds) do knownSpells[spellId] = true end
	GetNumSkillLines = function() return #skillLines end
	GetSkillLineInfo = function(index) return skillLines[index][1], skillLines[index][2] end
	local names = {}
	for _, suggestion in ipairs(AzerothQuest.GearUpgrades.FindUpgrades()) do
		names[suggestion.name] = true
	end
	return names
end
items[700] = {name = "Untrained Polearm", level = 20, requiredLevel = 1, equipLoc = "INVTYPE_2HWEAPON", subType = "Polearms"}
items[701] = {name = "Trained Staff", level = 20, requiredLevel = 1, equipLoc = "INVTYPE_2HWEAPON", subType = "Staves"}
items[702] = {name = "Mail Gloves", level = 20, requiredLevel = 1, equipLoc = "INVTYPE_HAND", subType = "Mail"}
items[703] = {name = "Leather Gloves", level = 20, requiredLevel = 1, equipLoc = "INVTYPE_HAND", subType = "Leather"}
items[704] = {name = "Libram of Light", level = 20, requiredLevel = 1, equipLoc = "INVTYPE_RELIC", subType = "Librams"}
items[705] = {name = "Idol of the Wild", level = 20, requiredLevel = 1, equipLoc = "INVTYPE_RELIC", subType = "Idols"}
for id = 700, 705 do itemStats[id] = {DAMAGE_PER_SECOND = 10, ITEM_MOD_AGILITY_SHORT = 10, RESISTANCE0_NAME = 50} end
equippedItemId = nil
bagItems = {"item:700", "item:701", "item:702", "item:703", "item:704", "item:705"}

local druid = suggestedNames("DRUID", {227, 198, 9078, 9077}, {})
assert(not druid["Untrained Polearm"] and druid["Trained Staff"], "only trained weapon skills are suggested")
assert(not druid["Mail Gloves"] and druid["Leather Gloves"], "armor needs a learned armor proficiency")
assert(druid["Idol of the Wild"] and not druid["Libram of Light"], "relics are limited to their class")
druid = suggestedNames("DRUID", {}, {{"Weapon Skills", true}, {"Staves", false}, {"Armor Proficiencies", true},
	{"Leather", false}, {"Cloth", false}})
assert(not druid["Untrained Polearm"] and druid["Trained Staff"] and druid["Leather Gloves"] and not druid["Mail Gloves"],
	"the skill list is a fallback when the proficiency spells are not reported")
local trainedDruid = suggestedNames("DRUID", {227, 200, 9077}, {})
assert(trainedDruid["Untrained Polearm"], "a trained polearm skill makes polearms count")
GetNumSkillLines, GetSkillLineInfo = nil, nil
for spellId in pairs(knownSpells) do knownSpells[spellId] = nil end

UnitClass = function() return "Mage", "MAGE" end
equippedItemId = 100
bagItems = {"item:200"}
local bagnonArrow = {shown = false}
function bagnonArrow:SetTexture(path) self.texture = path end
function bagnonArrow:SetTexCoord() end
function bagnonArrow:SetWidth() end
function bagnonArrow:SetHeight() end
function bagnonArrow:SetPoint() end
function bagnonArrow:Show() self.shown = true end
function bagnonArrow:Hide() self.shown = false end
local bagnonButton = {itemLink = "item:200"}
function bagnonButton:GetFrameID() return "inventory" end
function bagnonButton:IsCached() return false end
function bagnonButton:GetItem() return self.itemLink end
function bagnonButton:CreateTexture() return bagnonArrow end
local bagnonInventory = {GetItemFrame = function()
	return {itemSlots = {bagnonButton}}
end}
Bagnon = {
	ItemSlot = {Update = function() end},
	GetFrame = function(_, frameId) return frameId == "inventory" and bagnonInventory or nil end,
}
AzerothQuest.GearUpgrades:SetEnabled(true)
assert(bagnonArrow.shown, "Bagnon should show a green arrow on a bag item that is an upgrade")
-- 3.3.5 has no UI-MicroStream textures, so the arrow must be the addon's own file.
local texturePath = assert(bagnonArrow.texture:match("^Interface\\AddOns\\AzerothQuest\\(.+)$"),
	"the upgrade arrow should use a texture shipped with AzerothQuest")
local textureFile = io.open(root .. "/" .. texturePath:gsub("\\", "/") .. ".tga", "rb")
assert(textureFile:read(18):byte(17) == 32, "the arrow must be a 32-bit TGA so it keeps its transparency")
textureFile:seek("set", 0)
assert(textureFile, "the upgrade arrow texture file is missing: " .. texturePath)
textureFile:close()
bagnonButton.itemLink = "item:201"
	Bagnon.ItemSlot.Update(bagnonButton)
assert(not bagnonArrow.shown, "Bagnon should hide the arrow when the item is not an upgrade")
AzerothQuest.GearUpgrades:SetEnabled(false)

-- Quest tools: Morbent's Bane must be held in the off hand to use it on Morbent Fel.
UnitClass = function() return "Warrior", "WARRIOR" end
for spellId in pairs(knownSpells) do knownSpells[spellId] = nil end
items[7297] = {name = "Morbent's Bane", level = 25, requiredLevel = 0, equipLoc = "INVTYPE_HOLDABLE", subType = "Miscellaneous"}
items[800] = {name = "Guard Shield", level = 25, requiredLevel = 1, equipLoc = "INVTYPE_SHIELD", subType = "Shields"}
itemStats[7297] = nil
itemStats[800] = {ITEM_MOD_STAMINA_SHORT = 6, RESISTANCE0_NAME = 300}
local questStatus = "active"
AzerothQuest.state = {activeGuide = {steps = {{tasks = {
	{questId = 55, text = "Morbent Fel (55)", useItemId = 7297, useItemName = "Morbent's Bane"},
}}}}}
AzerothQuest.QuestState = {getQuestTaskState = function() return questStatus end}
local offHand = "item:800"
GetInventoryItemLink = function(_, slot)
	return slot == 17 and offHand or nil
end

-- In the bags during the quest: offered first, into the off hand, with the quest as its reason.
bagItems = {"item:7297"}
local toolSuggestions = AzerothQuest.GearUpgrades.FindUpgrades()
local toolSuggestion = toolSuggestions[1]
assert(toolSuggestion and toolSuggestion.name == "Morbent's Bane" and toolSuggestion.questTask.questId == 55
	and toolSuggestion.equip[1].slot == 17, "an active quest tool in the bags should be offered for its slot")
GetInventoryItemLink = function(_, slot) return slot == 17 and offHand or nil end
EquipItemByName = function() end
InCombatLockdown = function() return false end
AzerothQuest.Print = function() end
AzerothQuest.GearUpgrades.Equip(toolSuggestion)
assert(AzerothQuest.GearUpgrades.replacedByQuestTool[17] == 800, "equipping a quest tool remembers the gear it replaces")

-- Held during the quest: the shield in the bags is not offered back.
offHand = "item:7297"
bagItems = {"item:800"}
for _, suggestion in ipairs(AzerothQuest.GearUpgrades.FindUpgrades()) do
	assert(suggestion.name ~= "Guard Shield", "a worn quest tool must not be swapped out while its quest is active")
end

-- Quest done: the shield comes back as an upgrade with the reason.
questStatus = "turnin"
local returnSuggestion = AzerothQuest.GearUpgrades.FindUpgrades()[1]
assert(returnSuggestion and returnSuggestion.name == "Guard Shield" and returnSuggestion.reason == "Quest done: put it back on",
	"after the quest the replaced gear should be offered back")
offHand = "item:800"
AzerothQuest.GearUpgrades.FindUpgrades()
assert(not AzerothQuest.GearUpgrades.replacedByQuestTool[17], "wearing the gear again clears the reminder")

-- The Argent Dawn Commission (no stats) keeps its trinket slot in the Plaguelands: Scourgestones only drop while it
-- is worn, and any trinket outscored it. Elsewhere it is a trinket like any other.
items[12846] = {name = "Argent Dawn Commission", level = 1, requiredLevel = 0, equipLoc = "INVTYPE_TRINKET", subType = "Miscellaneous"}
items[901] = {name = "Good Trinket", level = 50, requiredLevel = 1, equipLoc = "INVTYPE_TRINKET", subType = "Miscellaneous"}
items[902] = {name = "Other Trinket", level = 50, requiredLevel = 1, equipLoc = "INVTYPE_TRINKET", subType = "Miscellaneous"}
itemStats[12846] = nil
itemStats[901] = {ITEM_MOD_STAMINA_SHORT = 20}
itemStats[902] = {ITEM_MOD_STAMINA_SHORT = 10}
GetInventoryItemLink = function(_, slot) return slot == 13 and "item:12846" or slot == 14 and "item:901" or nil end
bagItems = {"item:902"}
local zone = "Stormwind City"
GetRealZoneText = function() return zone end
local function trinketOffered()
	for _, suggestion in ipairs(AzerothQuest.GearUpgrades.FindUpgrades()) do
		if suggestion.name == "Other Trinket" then return true end
	end
	return false
end
assert(trinketOffered(), "outside the Plaguelands a better trinket replaces the commission")
for _, plaguelands in ipairs({"Western Plaguelands", "Eastern Plaguelands", "Stratholme", "Scholomance"}) do
	zone = plaguelands
	assert(not trinketOffered(), "in " .. plaguelands .. " the commission stays on")
end
GetRealZoneText = nil

-- A level 14 hunter cannot dual wield yet (Dual Wield comes at 20): Daryl's Shortsword was offered for the empty
-- off hand and the game said "This item cannot be equipped". The off hand is only used once Dual Wield (spell 674)
-- is known: the 3.3.5 client has no CanDualWield().
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 14 end
items[2565] = {name = "Daryl's Shortsword", level = 12, requiredLevel = 7, equipLoc = "INVTYPE_WEAPON", subType = "One-Handed Swords"}
items[2566] = {name = "Stonesplinter Dagger", level = 13, requiredLevel = 8, equipLoc = "INVTYPE_WEAPON", subType = "Daggers"}
items[2567] = {name = "Training Off-Hand Blade", level = 12, requiredLevel = 1, equipLoc = "INVTYPE_WEAPONOFFHAND", subType = "One-Handed Swords"}
itemStats[2565] = {DAMAGE_PER_SECOND = 8.7, ITEM_MOD_AGILITY_SHORT = 2}
itemStats[2566] = {DAMAGE_PER_SECOND = 7.0, ITEM_MOD_AGILITY_SHORT = 1}
itemStats[2567] = {DAMAGE_PER_SECOND = 6.0}
GetInventoryItemLink = function(_, slot) return slot == 16 and "item:2566" or nil end
bagItems = {"item:2565", "item:2567"}
for spellId in pairs(knownSpells) do knownSpells[spellId] = nil end
knownSpells[201] = true -- One-Handed Swords
knownSpells[1180] = true -- Daggers
for _, suggestion in ipairs(AzerothQuest.GearUpgrades.FindUpgrades()) do
	for _, step in ipairs(suggestion.equip or {}) do
		assert(step.slot ~= 17, ("%s must not go in the off hand before Dual Wield"):format(suggestion.name))
	end
	assert(suggestion.name ~= "Training Off-Hand Blade", "an off-hand weapon is no upgrade without Dual Wield")
end
knownSpells[674] = true -- Dual Wield, learned at 20
local offHandWeapon = false
for _, suggestion in ipairs(AzerothQuest.GearUpgrades.FindUpgrades()) do
	for _, step in ipairs(suggestion.equip or {}) do
		offHandWeapon = offHandWeapon or step.slot == 17
	end
end
assert(offHandWeapon, "with Dual Wield the empty off hand takes a weapon again")

-- GearUpgrades reads weapon and armor subtypes in English, matched through the auction house's list.
GetAuctionItemSubClasses = function(classId)
	if classId == 1 then
		return "Einhandäxte", "Zweihandäxte", "Bogen", "Schusswaffen", "Einhandstreitkolben", "Zweihandstreitkolben",
			"Stangenwaffen", "Einhandschwerter", "Zweihandschwerter", "Stäbe", "Faustwaffen", "Verschiedenes",
			"Dolche", "Wurfwaffen", "Armbrüste", "Zauberstäbe", "Angelruten"
	end
	return "Verschiedenes", "Stoff", "Leder", "Schwere Rüstung", "Platte", "Schilde", "Buchbände", "Götzen",
		"Totems", "Siegel"
end
-- A fresh copy, as the names are read once.
assert(loadfile(root .. "/GearUpgrades.lua"))()
local gear = AzerothQuest.GearUpgrades
assert(gear.englishSubType("Schusswaffen") == "Guns" and gear.englishSubType("Stangenwaffen") == "Polearms",
	"German weapon subtypes in English")
assert(gear.englishSubType("Schwere Rüstung") == "Mail" and gear.englishSubType("Götzen") == "Idols",
	"German armor subtypes in English")
assert(gear.englishSubType("Unbekannt") == "Unbekannt", "an unknown name is left as it is")
print("PASS: standalone gear scoring, candidate filtering, addon load order and subtypes in any client language")