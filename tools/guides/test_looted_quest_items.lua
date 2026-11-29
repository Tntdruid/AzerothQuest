local scriptPath = debug.getinfo(1, "S").source:sub(2)
local scriptDirectory = scriptPath:match("^(.*)[/\\]") or "."
local root = arg[1] or scriptDirectory .. "/../.."

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
assert(loadfile(root .. "/QuestItems.lua"))()
assert(loadfile(root .. "/Guides/EasternKingdoms.lua"))()
assert(loadfile(root .. "/Guides/DuskwoodWetlands.lua"))()

local itemQuestIds = {
	[101] = 1001,
	[102] = 1002,
	[104] = 1003,
	[105] = 1001,
	[2794] = 337,
}
local QuestieDB = {
	QueryItemSingle = function(itemId, field)
		assert(field == "startQuest")
		return itemQuestIds[itemId]
	end,
	QueryQuestSingle = function(questId, field)
		assert(field == "name")
		return "Quest " .. questId
	end,
}
QuestieLoader = {
	ImportModule = function(_, moduleName)
		assert(moduleName == "QuestieDB")
		return QuestieDB
	end,
}

local bagItems = {
	[1] = "|Hitem:101:0:0:0|h[Letter One]|h",
	[2] = "|Hitem:102:0:0:0|h[Letter Two]|h",
	[3] = "|Hitem:103:0:0:0|h[Not a Starter]|h",
	[4] = "|Hitem:104:0:0:0|h[Completed Starter]|h",
	[5] = "|Hitem:105:0:0:0|h[Duplicate Starter]|h",
	[6] = "|Hitem:2794:0:0:0|h[An Old History Book]|h",
	[7] = "|Hitem:106:0:0:0|h[Tooltip-Only Starter]|h",
}
local questStarterTooltipLines = {
	[1] = "This Item Begins a Quest",
	[2] = "This Item Begins a Quest",
	[4] = "This Item Begins a Quest",
	[5] = "This Item Begins a Quest",
	[7] = "This Item Begins a Quest",
}
NUM_BAG_SLOTS = 0
GetContainerNumSlots = function(bag)
	return bag == 0 and 7 or 0
end
GetContainerItemLink = function(bag, slot)
	return bag == 0 and bagItems[slot]
end
GetItemInfo = function(itemId)
	return ({
		[101] = "Letter One",
		[102] = "Letter Two",
		[104] = "Completed Starter",
		[105] = "Duplicate Starter",
		[2794] = "An Old History Book",
		[106] = "Tooltip-Only Starter",
	})[itemId]
end
UIParent = {}
CreateFrame = function(frameType, name)
	assert(frameType == "GameTooltip")
	local tooltip = {name = name, lines = {}}
	function tooltip:SetOwner() end
	function tooltip:SetPoint() end
	function tooltip:SetAlpha() end
	function tooltip:Show() end
	function tooltip:ClearLines()
		self.lines = {}
	end
	function tooltip:SetBagItem(_, slot)
		self.lines = questStarterTooltipLines[slot] and {questStarterTooltipLines[slot]} or {}
		for lineIndex, text in ipairs(self.lines) do
			_G[self.name .. "TextLeft" .. lineIndex] = {GetText = function() return text end}
		end
	end
	function tooltip:SetHyperlink(itemLink)
		if itemLink:find("item:2794:", 1, true) then
			self.lines = {"This Item Begins a Quest"}
			_G[self.name .. "TextLeft1"] = {GetText = function() return self.lines[1] end}
		end
	end
	function tooltip:NumLines()
		return #self.lines
	end
	function tooltip:GetName()
		return self.name
	end
	function tooltip:Hide() end
	_G[name] = tooltip
	return tooltip
end
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function()
	return "Accepted Quest", 1, nil, 0, nil, nil, 0, nil, 1002
end
IsQuestFlaggedCompleted = function(questId)
	return questId == 1003
end

local scanQuestStarterItems = addon.QuestItems.Scan
local starters, startersByQuestId = scanQuestStarterItems()
assert(#starters == 3, "Questie and tooltip-detected starters should both be included")
assert(starters[1].itemId == 101 and starters[1].questId == 1001,
	"the first matching starter item should be associated with its quest")
assert(startersByQuestId[1001] == starters[1], "starter lookup should be indexed by quest ID")
assert(starters[1].questName == "Quest 1001", "quest name should be displayed when Questie provides it")
assert(startersByQuestId[337] and startersByQuestId[337].itemId == 2794,
	"An Old History Book should be detected from Questie's startQuest ID without a tooltip match")
assert(startersByQuestId[337].questName == "Quest 337", "Questie's quest name should be displayed")
local historyBookTask
for _, task in ipairs(addon.guides.eastern_kingdoms.steps[1].tasks) do
	if type(task) == "table" and task.questId == 337 then
		historyBookTask = task
		break
	end
end
assert(historyBookTask, "An Old History Book should be included in the Duskwood guide step")
assert(historyBookTask.startItemId == 2794 and historyBookTask.navigateToTurnin,
	"the item-start quest should provide item use and turn-in navigation")
assert(historyBookTask.turninWaypoint.text == "Milton Sheaf",
	"An Old History Book should point to Milton Sheaf in Stormwind")
local foundTooltipOnlyStarter = false
for _, starter in ipairs(starters) do
	if starter.itemId == 106 and not starter.questId then foundTooltipOnlyStarter = true end
end
assert(foundTooltipOnlyStarter, "tooltip matching should remain as a fallback without Questie metadata")

assert(addon.QuestItems.GetLootedQuestStarterItemsByQuestId() == startersByQuestId,
	"a scan should cache its starters for the tracker")
local getQuestStarterButton = addon.QuestItems.GetTrackerItemButton
local useItem, itemName, itemId = getQuestStarterButton({questId = 1001}, "pickup")
assert(useItem == "item:101" and itemName == "Letter One" and itemId == 101,
	"the pickup task should receive a Use button for its looted starter")
assert(getQuestStarterButton({questId = 1001}, "active") == nil,
	"active quests must not show a quest starter button")

addon.RefreshGuide = function() end
-- Without CreateFrame the gathered refresh (ScheduleRefresh) runs at once.
local createFrame = CreateFrame
CreateFrame = nil
addon:OnQuestItemLoot("CHAT_MSG_LOOT", "You receive loot: |Hitem:2794:0:0:0|h[An Old History Book]|h.")
CreateFrame = createFrame
local cachedStarters = addon.QuestItems.GetLootedQuestStarterItems()
local foundLootEventStarter = false
for _, starter in ipairs(cachedStarters) do
	if starter.itemId == 2794 and starter.questId == 337 then foundLootEventStarter = true end
end
assert(foundLootEventStarter, "Questie's CHAT_MSG_LOOT path should refresh the quest starter row")

print("PASS: looted quest starters are detected and accepted/completed quests are excluded")
