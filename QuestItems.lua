local addon = AzerothQuest
if not addon then return end

-- QuestState.lua provides the context; without it Core reports the missing module at start-up.
local context = addon._questItemContext
if not context then return end

local questItems = {}
addon.QuestItems = questItems

local lootedQuestStarterItems = {}
local lootedQuestStarterItemsByQuestId = {}
local questStarterTooltip
local questStarterScanDetails = {bagItems = 0, questieMatches = 0, tooltipMatches = 0, questieQuery = false}

local function getQuestStarterAction(task, status)
	local item = task.startItem or task.startItemId
	if status ~= "pickup" or not item or not GetItemCount then
		return nil
	end
	if GetItemCount(task.startItemId or task.startItem) > 0 then
		return task.startItem or ("item:" .. task.startItemId)
	end
end

local function itemBeginsQuest(bag, slot, itemLink)
	if not CreateFrame then
		return false
	end
	if not questStarterTooltip then
		local tooltipName = "AzerothQuestQuestStarterScanTooltip"
		questStarterTooltip = _G[tooltipName]
			or CreateFrame("GameTooltip", tooltipName, UIParent, "GameTooltipTemplate")
		questStarterTooltip:SetOwner(UIParent, "ANCHOR_NONE")
		questStarterTooltip:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -10000, 10000)
		questStarterTooltip:SetAlpha(0)
	end
	if not questStarterTooltip.SetBagItem and not questStarterTooltip.SetHyperlink then
		return false
	end
	questStarterTooltip:ClearLines()
	questStarterTooltip:Show()
	local ok = pcall(questStarterTooltip.SetBagItem, questStarterTooltip, bag, slot)
	if (not ok or questStarterTooltip:NumLines() == 0) and questStarterTooltip.SetHyperlink then
		questStarterTooltip:ClearLines()
		ok = pcall(questStarterTooltip.SetHyperlink, questStarterTooltip, itemLink)
	end
	if not ok then
		questStarterTooltip:Hide()
		return false
	end
	local questText = ITEM_STARTS_QUEST or "This Item Begins a Quest"
	for lineIndex = 1, questStarterTooltip:NumLines() do
		local line = _G[questStarterTooltip:GetName() .. "TextLeft" .. lineIndex]
		local text = line and line:GetText()
		if text and (text:find(questText, 1, true) or text:find("This Item Begins a Quest", 1, true)) then
			questStarterTooltip:Hide()
			return true
		end
	end
	questStarterTooltip:Hide()
	return false
end

local function scanQuestStarterItems()
	local items, itemsByQuestId = {}, {}
	local scanDetails = {bagItems = 0, questieMatches = 0, tooltipMatches = 0, questieQuery = false}
	questStarterScanDetails = scanDetails
	if not GetContainerNumSlots or not GetContainerItemLink then
		return items, itemsByQuestId
	end
	local questieDB
	if QuestieLoader and QuestieLoader.ImportModule then
		local imported, result = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
		if imported then
			questieDB = result
		end
	end
	scanDetails.questieQuery = questieDB and questieDB.QueryItemSingle ~= nil or false
	local seenItemIds = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, GetContainerNumSlots(bag) do
			local itemLink = GetContainerItemLink(bag, slot)
			local itemId = itemLink and tonumber(itemLink:match("item:(%d+)"))
			if itemId then
				scanDetails.bagItems = scanDetails.bagItems + 1
			end
			if itemId and not seenItemIds[itemId] then
				seenItemIds[itemId] = true
				local questId
				if questieDB and questieDB.QueryItemSingle then
					local ok, result = pcall(questieDB.QueryItemSingle, itemId, "startQuest")
					if ok and type(result) == "number" and result > 0 then
						questId = result
					end
				end
				local tooltipMatch = not questId and itemBeginsQuest(bag, slot, itemLink)
				if questId or tooltipMatch then
					if questId then
						scanDetails.questieMatches = scanDetails.questieMatches + 1
					else
						scanDetails.tooltipMatches = scanDetails.tooltipMatches + 1
					end
				end
				if (questId or tooltipMatch) and (not questId or (not itemsByQuestId[questId]
					and not context.isQuestSatisfied(questId) and not context.findQuestLogEntry(questId))) then
					local itemName = GetItemInfo and GetItemInfo(itemId) or itemLink:match("%[(.-)%]")
					local questName
					if questId and questieDB and questieDB.QueryQuestSingle then
						local questNameLoaded, result = pcall(questieDB.QueryQuestSingle, questId, "name")
						if questNameLoaded and type(result) == "string" then
							questName = result
						end
					end
					local starter = {
						itemId = itemId,
						itemName = itemName or ("item:" .. itemId),
						questId = questId,
						questName = questName or (questId and ("quest " .. questId)),
					}
					items[#items + 1] = starter
					if questId then
						itemsByQuestId[questId] = starter
					end
				end
			end
		end
	end
	return items, itemsByQuestId
end

local function getLootedQuestStarterForTask(task)
	local questIds = task.questIds or (task.questId and {task.questId}) or {}
	for _, questId in ipairs(questIds) do
		if lootedQuestStarterItemsByQuestId[questId] then
			return lootedQuestStarterItemsByQuestId[questId]
		end
	end
end

local function getQuestTrackerItemButton(task, status)
	local useItem = getQuestStarterAction(task, status)
	local itemName, itemId = task.startItem, task.startItemId
	if not useItem and status == "pickup" then
		local starter = getLootedQuestStarterForTask(task)
		if starter then
			useItem = "item:" .. starter.itemId
			itemName, itemId = starter.itemName, starter.itemId
		end
	end
	if not useItem and status == "active" and task.useItemId and GetItemCount
		and GetItemCount(task.useItemId) > 0 then
		useItem = "item:" .. task.useItemId
		itemName = task.useItemName or (GetItemInfo and GetItemInfo(task.useItemId))
		itemId = task.useItemId
	elseif not useItem and status == "active" and GetQuestLogSpecialItemInfo
		and GetNumQuestLogEntries and GetItemCount then
		local questIds = task.questIds or (task.questId and {task.questId}) or {}
		for questLogIndex = 1, GetNumQuestLogEntries() do
			local _, isHeader, _, loggedQuestId = context.readQuestLogEntry(questLogIndex)
			local matchesTask = false
			for _, questId in ipairs(questIds) do
				if questId == loggedQuestId then
					matchesTask = true
					break
				end
			end
			if not isHeader and matchesTask then
				local itemLinkOrTexture, questItemName = GetQuestLogSpecialItemInfo(questLogIndex)
				local specialItemId = type(itemLinkOrTexture) == "string"
					and tonumber(itemLinkOrTexture:match("|Hitem:(%d+)"))
				if specialItemId and GetItemCount(specialItemId) > 0 then
					useItem = "item:" .. specialItemId
					itemName = itemLinkOrTexture:match("%[(.-)%]")
						or (GetItemInfo and GetItemInfo(specialItemId)) or "quest item"
					itemId = specialItemId
				elseif type(questItemName) == "string" and questItemName ~= ""
					and GetItemCount(questItemName) > 0 then
					useItem = questItemName
					itemName = questItemName
				end
				if useItem then
					break
				end
			end
		end
	end
	return useItem, itemName, itemId
end

function questItems.Scan()
	lootedQuestStarterItems, lootedQuestStarterItemsByQuestId = scanQuestStarterItems()
	return lootedQuestStarterItems, lootedQuestStarterItemsByQuestId
end

function questItems.GetTrackerItemButton(task, status)
	return getQuestTrackerItemButton(task, status)
end

function questItems.GetLootedQuestStarterForTask(task)
	return getLootedQuestStarterForTask(task)
end

function questItems.GetLootedQuestStarterItems()
	return lootedQuestStarterItems
end

function questItems.GetLootedQuestStarterItemsByQuestId()
	return lootedQuestStarterItemsByQuestId
end

function questItems.GetScanDetails()
	return questStarterScanDetails
end

-- Items in the bags that open with a right-click (ITEM_OPENABLE): the Satchel of Helpful Goods from the dungeon
-- finder, clams, crates. They are easily forgotten; the tracker shows a button to open them. Locked boxes are
-- left out (a rogue or a key opens them). Whether an item opens is read from its tooltip once per item.
local openableById = {}
local openTooltip

local function isOpenable(bag, slot, itemId)
	if openableById[itemId] ~= nil then
		return openableById[itemId]
	end
	if not CreateFrame then
		return false
	end
	if not openTooltip then
		openTooltip = CreateFrame("GameTooltip", "AzerothQuestOpenableScanTooltip", UIParent, "GameTooltipTemplate")
		openTooltip:SetOwner(UIParent, "ANCHOR_NONE")
	end
	openTooltip:ClearLines()
	if not pcall(openTooltip.SetBagItem, openTooltip, bag, slot) or openTooltip:NumLines() == 0 then
		return false
	end
	local opens, locked = false, false
	local openText, lockedText = ITEM_OPENABLE or "<Right Click to Open>", LOCKED or "Locked"
	for lineIndex = 1, openTooltip:NumLines() do
		local line = _G["AzerothQuestOpenableScanTooltipTextLeft" .. lineIndex]
		local text = line and line:GetText()
		if text == openText then
			opens = true
		elseif text == lockedText then
			locked = true
		end
	end
	openableById[itemId] = opens and not locked
	return openableById[itemId]
end

-- {itemId, name, count} for each kind of openable item in the bags, in bag order.
function questItems.GetOpenableItems()
	local found, seen = {}, {}
	if not (GetContainerNumSlots and GetContainerItemLink) then
		return found
	end
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, GetContainerNumSlots(bag) or 0 do
			local link = GetContainerItemLink(bag, slot)
			local itemId = link and tonumber(link:match("item:(%d+)"))
			if itemId and not seen[itemId] then
				seen[itemId] = true
				if isOpenable(bag, slot, itemId) then
					found[#found + 1] = {itemId = itemId, name = link:match("%[(.-)%]") or ("item " .. itemId),
						count = GetItemCount and GetItemCount(itemId) or 1}
				end
			end
		end
	end
	return found
end
