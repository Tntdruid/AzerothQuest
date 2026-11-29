local root = assert(arg[1], "addon root required")

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
assert(loadfile(root .. "/QuestItems.lua"))()
addon.guides = {kalimdor = {steps = {}}, eastern_kingdoms = {steps = {}}}
assert(loadfile(root .. "/Guides/StartingZones.lua"))()
assert(loadfile(root .. "/Guides/Darkshore.lua"))()
assert(loadfile(root .. "/Guides/Ashenvale.lua"))()

local inoculationTask
local blackwoodCorruptedTask
local sleeperTask
local woodenKeyTask
local shrineRodTask
local krolgRodTask
local elementalBracersTask
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId == 9303 then
				inoculationTask = task
			elseif type(task) == "table" and task.questId == 4763 then
				blackwoodCorruptedTask = task
			elseif type(task) == "table" and task.questId == 5321 then
				sleeperTask = task
			elseif type(task) == "table" and task.questId == 1026 then
				woodenKeyTask = task
			elseif type(task) == "table" and task.questId == 1028 then
				shrineRodTask = task
			elseif type(task) == "table" and task.questId == 1030 then
				krolgRodTask = task
			elseif type(task) == "table" and task.questId == 1016 then
				elementalBracersTask = task
			end
		end
	end
end
assert(inoculationTask, "the guide should include Inoculation")
assert(blackwoodCorruptedTask and blackwoodCorruptedTask.useItemId == 12347
	and blackwoodCorruptedTask.useItemName == "Filled Cleansing Bowl",
	"The Blackwood Corrupted should expose the Filled Cleansing Bowl as its active quest item")
assert(sleeperTask and sleeperTask.useItemId == 13536 and sleeperTask.useItemName == "Horn of Awakening",
	"The Sleeper Has Awakened should expose the Horn of Awakening as its active quest item")
assert(woodenKeyTask and woodenKeyTask.useItemId == 5475 and woodenKeyTask.useItemName == "Wooden Key",
	"Raene's Cleansing (4) should expose the Wooden Key as its active quest item")
assert(shrineRodTask and shrineRodTask.useItemId == 5462
	and shrineRodTask.useItemName == "Dartol's Rod of Transformation",
	"Raene's Cleansing (6) should expose Dartol's Rod at the Hidden Shrine")
assert(krolgRodTask and krolgRodTask.useItemId == 5462
	and krolgRodTask.useItemName == "Dartol's Rod of Transformation",
	"Raene's Cleansing (9) should expose Dartol's Rod for Krolg")
assert(elementalBracersTask and elementalBracersTask.useItemId == 5456
	and elementalBracersTask.useItemName == "Divining Scroll",
	"Elemental Bracers should expose the Divining Scroll as its active quest item")

local updateTracker = addon.Tracker.update
local getQuestTrackerItemButton = addon.Tracker.getQuestTrackerItemButton
local getQuestTaskState = addon.QuestState.getQuestTaskState
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function()
	return "Inoculation", 2, nil, 0, false, false, false, false, 9303
end
GetNumQuestLeaderBoards = function() return 1 end
local objectiveType = "monster"
local objectiveComplete = false
local objectiveText = "Defias Bandit slain: 0/1"
GetQuestLogLeaderBoard = function()
	return objectiveText, objectiveType, objectiveComplete
end
GetItemCount = function(item)
	if item == 22962 or item == "Inoculating Crystal" or item == 12347 or item == 13536
		or item == 5475 or item == 5462 or item == 5456 then return 1 end
	return 0
end
local itemTexture = "Interface\\Icons\\INV_Misc_Orb_05"
GetItemInfo = function(itemId)
	if itemId == 22962 or itemId == "Inoculating Crystal" then
		return "Inoculating Crystal", "|Hitem:22962|h[Inoculating Crystal]|h", 1, 1, 1,
			"Quest", "Quest", 20, "INVTYPE_NON_EQUIP", itemTexture
	elseif itemId == 13536 then
		return "Horn of Awakening", "|Hitem:13536|h[Horn of Awakening]|h", 1, 1, 1,
			"Quest", "Quest", 20, "INVTYPE_NON_EQUIP", itemTexture
	end
end
GetQuestLogSpecialItemInfo = function()
	return "|cffffffff|Hitem:22962:0:0:0|h[Inoculating Crystal]|h|r", 136
end

local useItem, itemName, itemId = getQuestTrackerItemButton(inoculationTask, "active")
assert(useItem == "item:22962" and itemName == "Inoculating Crystal" and itemId == 22962,
	"the active quest should expose its Use button for a special item hyperlink")
useItem, itemName, itemId = getQuestTrackerItemButton(blackwoodCorruptedTask, "active")
assert(useItem == "item:12347" and itemName == "Filled Cleansing Bowl" and itemId == 12347,
	"The Blackwood Corrupted should expose a Use button for the Filled Cleansing Bowl")
useItem, itemName, itemId = getQuestTrackerItemButton(sleeperTask, "active")
assert(useItem == "item:13536" and itemName == "Horn of Awakening" and itemId == 13536,
	"The Sleeper Has Awakened should expose a Use button for the Horn of Awakening")
useItem, itemName, itemId = getQuestTrackerItemButton(woodenKeyTask, "active")
assert(useItem == "item:5475" and itemName == "Wooden Key" and itemId == 5475,
	"Raene's Cleansing (4) should expose a Use button for the Wooden Key")
useItem, itemName, itemId = getQuestTrackerItemButton(shrineRodTask, "active")
assert(useItem == "item:5462" and itemName == "Dartol's Rod of Transformation" and itemId == 5462,
	"Raene's Cleansing (6) should expose a Use button for Dartol's Rod")
useItem, itemName, itemId = getQuestTrackerItemButton(krolgRodTask, "active")
assert(useItem == "item:5462" and itemName == "Dartol's Rod of Transformation" and itemId == 5462,
	"Raene's Cleansing (9) should expose a Use button for Dartol's Rod")
useItem, itemName, itemId = getQuestTrackerItemButton(elementalBracersTask, "active")
assert(useItem == "item:5456" and itemName == "Divining Scroll" and itemId == 5456,
	"Elemental Bracers should expose a Use button for the Divining Scroll")
local status, _, monsterTargetName = getQuestTaskState(inoculationTask)
assert(status == "active" and monsterTargetName == "Defias Bandit",
	"an active kill objective should provide its exact target name")
objectiveType = "item"
status, _, monsterTargetName = getQuestTaskState(inoculationTask)
assert(status == "active" and not monsterTargetName,
	"item objectives should not expose the skull marker action")
objectiveType = "monster"
objectiveComplete = true
status, _, monsterTargetName = getQuestTaskState(inoculationTask)
assert(status == "turnin" and not monsterTargetName,
	"completed monster objectives should be ready to turn in without the skull marker action")
objectiveComplete = false
objectiveText = "Talk to Apothecary: 0/1"
status, _, monsterTargetName = getQuestTaskState(inoculationTask)
assert(status == "active" and not monsterTargetName,
	"non-kill monster objectives should not expose the skull marker action")
objectiveText = "Defias Bandit slain: 0/1"

GetQuestLogSpecialItemInfo = function()
	return "Interface\\Icons\\INV_Misc_Orb_05", "Inoculating Crystal", 0, 0
end
useItem, itemName, itemId = getQuestTrackerItemButton(inoculationTask, "active")
assert(useItem == "Inoculating Crystal" and itemName == "Inoculating Crystal" and itemId == nil,
	"the active quest should expose its Use button for a legacy quest item name")

local function makeButtonMock()
	local button = {scripts = {}}
	function button:SetSize() end
	function button:SetPoint() end
	function button:ClearAllPoints() end
	function button:RegisterForClicks() end
	function button:SetAttribute(name, value)
		self.attributes = self.attributes or {}
		self.attributes[name] = value
	end
	function button:SetText(text) self.text = text end
	function button:SetScript(event, script) self.scripts[event] = script end
	function button:Hide() end
	function button:Show() end
	function button:CreateTexture()
		local texture = {}
		function texture:SetSize() end
		function texture:SetPoint() end
		function texture:SetTexCoord(...) self.texCoords = {...} end
		function texture:SetTexture(value) self.value = value end
		return texture
	end
	return button
end
CreateFrame = function(frameType, name, _, template)
	assert(frameType == "Button" and (template:find("SecureActionButtonTemplate", 1, true)
		or template:find("UIPanelButtonTemplate2", 1, true)), "tracker actions should use button templates")
	local button = makeButtonMock()
	if name then _G[name] = button end
	return button
end
local getTrackerRow = addon.Tracker.getTrackerRow
local createTrackerItemButton = addon.Tracker.createTrackerItemButton
local row = {}
createTrackerItemButton(row, itemName, itemId)
assert(row.itemButton.icon.value == itemTexture and row.itemButton.text == "",
	"the secure Use button should display the quest item's texture")
InCombatLockdown = function() return false end
local hasTarget = true
UnitExists = function(unit) return unit == "target" and hasTarget end
GetNumRaidMembers = function() return 0 end
GetNumPartyMembers = function() return 1 end
UnitIsPartyLeader = function() return true end
UnitIsRaidOfficer = function() return false end
local markedUnit, markedIcon
SetRaidTarget = function(unit, icon)
	markedUnit, markedIcon = unit, icon
end
local createTrackerMarkButton = addon.Tracker.createTrackerMarkButton
local markRow = {}
createTrackerMarkButton(markRow, "Moss Creep")
assert(markRow.markButton.icon.value == "Interface\\TargetingFrame\\UI-RaidTargetingIcons",
	"the skull action should use the raid-target icon texture")
assert(markRow.markButton.attributes.type1 == "macro"
	and markRow.markButton.attributes.macrotext1:find("/targetexact Moss Creep", 1, true)
	and markRow.markButton.attributes.macrotext1:find("/target [noexists] Moss Creep", 1, true)
	and markRow.markButton.attributes.macrotext1:find("/target [noexists] Moss", 1, true)
	and markRow.markButton.attributes.macrotext1:find("AzerothQuest:MarkCurrentQuestTarget()", 1, true),
	"the skull action should try full and prefix target names, then call the guarded marker function")
addon:MarkCurrentQuestTarget()
assert(markedUnit == "target" and markedIcon == 8, "the skull action should mark the current target")
markedUnit = nil
hasTarget = false
addon:MarkCurrentQuestTarget()
assert(markedUnit == nil, "the skull action should do nothing without a target")
hasTarget = true
UnitIsPartyLeader = function() return false end
addon:MarkCurrentQuestTarget()
assert(markedUnit == nil, "the skull action should require group marking permission")
UnitIsPartyLeader = function() return true end
InCombatLockdown = function() return true end
addon:MarkCurrentQuestTarget()
assert(markedUnit == nil, "the skull action should not mark during combat")

useItem = getQuestTrackerItemButton(inoculationTask, "pickup")
assert(useItem == nil, "the quest item button should not appear before the quest is active")
useItem = getQuestTrackerItemButton(woodenKeyTask, "pickup")
assert(useItem == nil, "the Wooden Key button should not appear before quest 1026 is active")
useItem = getQuestTrackerItemButton(shrineRodTask, "pickup")
assert(useItem == nil, "the Rod button should not appear before quest 1028 is active")

GetItemCount = function() return 0 end
useItem = getQuestTrackerItemButton(inoculationTask, "active")
assert(useItem == nil, "the quest item button should not appear when the item is absent")
useItem = getQuestTrackerItemButton(sleeperTask, "active")
assert(useItem == nil, "the Horn of Awakening button should not appear when the item is absent")
useItem = getQuestTrackerItemButton(woodenKeyTask, "active")
assert(useItem == nil, "the Wooden Key button should not appear when the item is absent")
useItem = getQuestTrackerItemButton(shrineRodTask, "active")
assert(useItem == nil, "the Hidden Shrine rod button should not appear when the item is absent")
useItem = getQuestTrackerItemButton(krolgRodTask, "active")
assert(useItem == nil, "the Krolg rod button should not appear when the item is absent")
useItem = getQuestTrackerItemButton(elementalBracersTask, "active")
assert(useItem == nil, "the Divining Scroll button should not appear when the item is absent")

print("PASS: tracker item and skull-target macro")