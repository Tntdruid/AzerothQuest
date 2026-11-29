-- Satchels of Helpful Goods from the dungeon finder were left unopened in the bags. Anything that opens with a
-- right-click gets a tracker reminder with a button that opens it; locked boxes and other items do not.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.state.db = {completedQuests = {}, skippedQuests = {}}

-- Bags: a satchel twice, a locked box, a hearthstone.
local bags = {
	[0] = {"|cff1eff00|Hitem:51999:0|h[Satchel of Helpful Goods]|h|r", "|cffffffff|Hitem:6948:0|h[Hearthstone]|h|r"},
	[1] = {"|cff1eff00|Hitem:51999:0|h[Satchel of Helpful Goods]|h|r", "|cffffffff|Hitem:4632:0|h[Ornate Bronze Lockbox]|h|r"},
}
local tooltips = {
	[51999] = {"Satchel of Helpful Goods", "<Right Click to Open>"},
	[6948] = {"Hearthstone", "Use: Returns you to the inn"},
	[4632] = {"Ornate Bronze Lockbox", "Locked", "<Right Click to Open>"},
}
NUM_BAG_SLOTS = 1
ITEM_OPENABLE, LOCKED = "<Right Click to Open>", "Locked"
GetContainerNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end
GetContainerItemLink = function(bag, slot) return bags[bag] and bags[bag][slot] end
GetItemCount = function(itemId)
	local count = 0
	for _, slots in pairs(bags) do
		for _, link in ipairs(slots) do
			if tonumber(link:match("item:(%d+)")) == itemId then count = count + 1 end
		end
	end
	return count
end
local scans = 0
CreateFrame = function(_, name)
	local lines = {}
	local tooltip = {}
	function tooltip.SetOwner() end
	function tooltip.ClearLines() for index in pairs(lines) do lines[index] = nil; _G[name .. "TextLeft" .. index] = nil end end
	function tooltip.SetBagItem(_, bag, slot)
		scans = scans + 1
		local itemId = tonumber(bags[bag][slot]:match("item:(%d+)"))
		for index, text in ipairs(tooltips[itemId]) do
			lines[index] = text
			_G[name .. "TextLeft" .. index] = {GetText = function() return text end}
		end
	end
	function tooltip.NumLines() return #lines end
	return tooltip
end

local items = addon.QuestItems.GetOpenableItems()
assert(#items == 1 and items[1].itemId == 51999 and items[1].count == 2, "only the satchel, twice: " .. #items)
assert(items[1].name == "Satchel of Helpful Goods", items[1].name)
local scanned = scans
addon.QuestItems.GetOpenableItems()
assert(scans == scanned, "each item's tooltip is read once")

GetBindLocation = function() return nil end
local reminder
for _, entry in ipairs(addon.Steps.getStepReminders({tasks = {}})) do
	if entry.kind == "openItem" then reminder = entry end
end
assert(reminder and reminder.text == "Open: Satchel of Helpful Goods (2)" and reminder.useItem == "item:51999"
	and reminder.itemName == "Satchel of Helpful Goods", reminder and reminder.text)
-- Opened: no reminder.
bags = {[0] = {"|cffffffff|Hitem:6948:0|h[Hearthstone]|h|r"}, [1] = {}}
assert(#addon.QuestItems.GetOpenableItems() == 0, "nothing left to open")
print("PASS: items to open get a tracker button")
