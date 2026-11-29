-- The gear upgrade popup shows the best bag upgrade with its stat changes, and Skip/close keep it quiet.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
local GearPopup = assert(addon.GearPopup, "GearPopup should load with the addon modules")

-- Minimal WoW frame mock: unknown methods are no-ops; text, visibility and scripts are recorded.
local frames = {}
local function mockFrame(name)
	local object = {shown = true, scripts = {}, points = {}}
	local methods = {
		SetText = function(self, text) self.text = text end,
		GetText = function(self) return rawget(self, "text") end,
		Show = function(self) self.shown = true end,
		Hide = function(self) self.shown = false end,
		IsShown = function(self) return self.shown end,
		SetScript = function(self, event, handler) self.scripts[event] = handler end,
		SetPoint = function(self, ...) self.points[#self.points + 1] = {...} end,
		GetPoint = function() return "CENTER", nil, "CENTER", 0, 140 end,
		SetHeight = function(self, height) self.height = height end,
		SetTexture = function(self, texture) self.texture = texture end,
		NumLines = function(self) return rawget(self, "lines") or 0 end,
		CreateFontString = function() return mockFrame() end,
		CreateTexture = function() return mockFrame() end,
	}
	setmetatable(object, {__index = function(_, key)
		return methods[key] or function() end
	end})
	if name then _G[name] = object end
	frames[#frames + 1] = object
	return object
end
CreateFrame = function(_, name) return mockFrame(name) end
UIParent = mockFrame()
GameTooltip = mockFrame()
ITEM_BIND_ON_EQUIP, ITEM_SOULBOUND = "Binds when equipped", "Soulbound"
ITEM_MOD_STAMINA_SHORT, ITEM_MOD_AGILITY_SHORT = "Stamina", "Agility"
GetItemIcon = function() return "Interface\\Icons\\INV_Misc_QuestionMark" end
UnitClass = function() return "Druid", "DRUID" end
addon.Print = function() end
UnitLevel = function() return 20 end

local inCombat = false
InCombatLockdown = function() return inCombat end
local stats = {
	["item:1"] = {ITEM_MOD_STAMINA_SHORT = 5, ITEM_MOD_AGILITY_SHORT = 4},
	["item:2"] = {ITEM_MOD_STAMINA_SHORT = 8, ITEM_MOD_AGILITY_SHORT = 2, RESISTANCE0_NAME = 30},
}
GetItemStats = function(link) return stats[link] end
GetInventoryItemLink = function(_, slot) return slot == 10 and "item:1" or nil end

local equipped
addon.GearUpgrades = {Equip = function(suggestion) equipped = suggestion end, Refresh = function() end}
state.db = {gearUpgradePopup = true, declinedUpgrades = {}}

local gloves = {link = "item:2", label = "Hands", gain = 6.5, baseline = 13, role = "physical", source = "Bags",
	bag = 0, slot = 3, replaces = {10}, equip = {{link = "item:2", slot = 10}}}
local reward = {link = "item:9", label = "Head", gain = 20, source = "Quest reward", equip = {{link = "item:9", slot = 1}}}

-- Stat differences: gains first, then losses, with readable names.
local diff = GearPopup.statDiff({"item:2"}, {"item:1"})
local text = GearPopup.formatStatLines(diff)
assert(text:find("+30 ", 1, true) and text:find("+3 Stamina", 1, true) and text:find("-2 Agility", 1, true),
	"the popup should list stat gains and losses: " .. text)
assert(text:find("+30", 1, true) < text:find("-2 Agility", 1, true), "gains come before losses")

-- Quest rewards are left to the reward window; the bag upgrade is shown.
assert(GearPopup.pickOffer({reward, gloves}) == gloves, "quest rewards are not offered in the popup")
GearPopup.offer({reward, gloves}, "physical")
local popup = assert(GearPopup.getFrame(), "offering an upgrade should create the popup")
assert(GearPopup.isShown(), "an upgrade in the bags should show the popup")
assert(popup.slot.text == "Hands" and popup.summary.text:find("+6.5 score", 1, true)
	and popup.summary.text:find("(+50%)", 1, true), "the popup should name the slot and the score gain")
assert(popup.equipped.texts[1].text == "item:1" and popup.upgrade.texts[1].text == "item:2",
	"the popup should compare the equipped item with the upgrade")

-- Equip uses the advisor's equip queue; in combat the window stays for later.
inCombat = true
popup.equipButton.scripts.OnClick()
assert(equipped == gloves and GearPopup.isShown(), "a refused combat swap keeps the popup open")
inCombat = false
popup.equipButton.scripts.OnClick()
assert(not GearPopup.isShown(), "equipping closes the popup")

-- No new popup in combat; it comes after combat with the next scan.
inCombat = true
GearPopup.offer({gloves}, "physical")
assert(not GearPopup.isShown(), "a new upgrade should not pop up during combat")
inCombat = false
GearPopup.offer({gloves}, "physical")
assert(GearPopup.isShown(), "the upgrade is offered again after combat")

-- Skip item never offers it again; /aq gear reset brings it back.
popup.skipButton.scripts.OnClick()
assert(state.db.declinedUpgrades["item:2"] and not GearPopup.isShown(), "Skip item should remember the item")
GearPopup.offer({gloves}, "physical")
assert(not GearPopup.isShown(), "a skipped item is not offered again")
addon:SlashCommand("gear reset")
GearPopup.offer({gloves}, "physical")
assert(GearPopup.isShown(), "/aq gear reset offers skipped items again")

-- Closing the window only quiets that upgrade for this session.
popup.close.scripts.OnClick()
GearPopup.offer({gloves}, "physical")
assert(not GearPopup.isShown(), "a closed upgrade stays closed for the session")
addon:SlashCommand("gear reset")

-- A quest tool is shown as such, without a score, and a returning item says why.
local bane = {link = "item:7297", label = "Off hand", gain = 1000000, baseline = 0, source = "Bags", bag = 0, slot = 4,
	replaces = {17}, equip = {{link = "item:7297", slot = 17}},
	questTask = {questId = 55, text = "Morbent Fel (55)", useItemId = 7297}}
GearPopup.offer({bane}, "physical")
assert(popup.title.text == "Quest item" and popup.summary.text:find("Needed for Morbent Fel", 1, true)
	and not popup.summary.text:find("score", 1, true), "a quest tool should say which quest needs it")
local shield = {link = "item:2", label = "Off hand", gain = 12, baseline = 0, source = "Bags", bag = 0, slot = 5,
	replaces = {17}, equip = {{link = "item:2", slot = 17}}, reason = "Quest done: put it back on"}
GearPopup.offer({shield}, "physical")
assert(popup.title.text == "Gear upgrade" and popup.summary.text:find("Quest done: put it back on", 1, true),
	"gear coming back after a quest should say so")

-- The option turns the popup off.
GearPopup.offer({gloves}, "physical")
assert(GearPopup.isShown())
addon:SlashCommand("gear popup")
assert(state.db.gearUpgradePopup == false and not GearPopup.isShown(), "/aq gear popup should turn the popup off")
GearPopup.offer({gloves}, "physical")
assert(not GearPopup.isShown(), "a disabled popup stays hidden")

print("PASS: gear upgrade popup compares, equips, skips and respects combat and its option")
