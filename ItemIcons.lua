local addon = AzerothQuest
if not addon then return end

-- Icons for the server's own items (CustomItemFix, by Tntdruid, after "Display IDs Fixer" by Ethos, built in so no
-- extra addon is needed). An item whose display ID the client does not know shows a question mark in the bags, the
-- bank and on the action bars, though GetItemInfo gives its icon from the server's item data; custom armor and
-- weapons cannot be equipped by right-click either. With CustomItemFix itself enabled, it does the work and this
-- does nothing.
local ItemIcons = {}
addon.ItemIcons = ItemIcons

local QUESTION_MARK = "INV_Misc_QuestionMark"

local function itemTexture(item)
	if not item or not GetItemInfo then
		return nil
	end
	local texture = select(10, GetItemInfo(item))
	return texture
end
ItemIcons.itemTexture = itemTexture

local function isQuestionMark(texture)
	return texture ~= nil and texture:find(QUESTION_MARK, 1, true) ~= nil
end

-- Bags: GetContainerItemInfo answers with the item's own icon, for every bag window and addon that asks.
local function fixContainerItemInfo()
	local original = GetContainerItemInfo
	GetContainerItemInfo = function(bag, slot)
		local texture, count, locked, quality, readable, lootable, link = original(bag, slot)
		if isQuestionMark(texture) then
			texture = itemTexture(GetContainerItemLink(bag, slot)) or texture
		end
		return texture, count, locked, quality, readable, lootable, link
	end
end

local function updateContainerFrame(frame)
	local bag, name = frame:GetID(), frame:GetName()
	for index = 1, frame.size or 0 do
		local button = _G[name .. "Item" .. index]
		local link = button and GetContainerItemLink(bag, button:GetID())
		local texture = link and itemTexture(link)
		if texture then
			SetItemButtonTexture(button, texture)
		end
	end
end

-- Attack (6603) and Auto Shot (75) by spell ID, so the names match in any client language.
local WEAPON_SPELL_SLOTS = {[6603] = 16, [75] = 18}
local weaponSlotBySpellName

local function weaponSlotForSpell(spell)
	if not weaponSlotBySpellName then
		weaponSlotBySpellName = {}
		for spellId, slot in pairs(WEAPON_SPELL_SLOTS) do
			local name = GetSpellInfo and GetSpellInfo(spellId)
			if name then
				weaponSlotBySpellName[name] = slot
			end
		end
	end
	return spell and weaponSlotBySpellName[spell] or nil
end
ItemIcons.weaponSlotForSpell = weaponSlotForSpell

-- Armor and weapons, told by where they are worn (not by the item type's name, which is in the client's
-- language): bags, quivers and ammunition are left to the client.
local NOT_WORN = {[""] = true, INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true}

local function isWornGear(link)
	local equipLoc = select(9, GetItemInfo(link))
	return equipLoc ~= nil and not NOT_WORN[equipLoc]
end
ItemIcons.isWornGear = isWornGear

-- Action bars: an item on a button gets its own icon; Attack and Auto Shot the weapon's.
local function updateActionButton(self)
	local button = self
	local action = button and button.action
	if not action or not GetActionTexture then
		return
	end
	local texture = GetActionTexture(action)
	if not isQuestionMark(texture) then
		return
	end
	local kind, id = GetActionInfo(action)
	if kind == "item" then
		texture = itemTexture(id)
	elseif kind == "spell" then
		local slot = weaponSlotForSpell(GetSpellName(id, BOOKTYPE_SPELL))
		if slot then
			texture = GetInventoryItemTexture("player", slot)
		end
	end
	local icon = _G[button:GetName() .. "Icon"]
	if icon and texture then
		icon:SetTexture(texture)
		icon:Show()
	end
end

-- Bank slots and bank bags.
local function updateBankButton(button)
	local icon = _G[button:GetName() .. "IconTexture"]
	local link = GetInventoryItemLink("player", button:GetInventorySlot())
	local texture = link and itemTexture(link)
	if icon and texture then
		icon:SetTexture(texture)
		icon:Show()
	end
end

-- The bag slots on the main bar, checked once a second as the original did.
local function updateBagSlots()
	for index = 1, NUM_BAG_SLOTS or 4 do
		local icon = _G["CharacterBag" .. (index - 1) .. "SlotIconTexture"]
		local name = GetBagName and GetBagName(index)
		local texture = name and itemTexture(name)
		if icon and texture and icon:GetTexture() ~= texture then
			icon:SetTexture(texture)
		end
	end
end

-- Right-click on custom armor or a custom weapon in the bags equips it, which the client cannot do for an item it
-- does not know. Only for the item the cursor came onto, so a stack moved meanwhile is not equipped.
local hoveredLink
local function onContainerButtonEnter(self)
	local parent = self and self:GetParent()
	hoveredLink = parent and parent.GetID and GetContainerItemLink(parent:GetID(), self:GetID()) or nil
end

local function onContainerButtonClick(self, mouseButton)
	local parent = self and self:GetParent()
	if not (parent and parent.GetID) then
		hoveredLink = nil
		return
	end
	local bag, slot = parent:GetID(), self:GetID()
	local link = GetContainerItemLink(bag, slot)
	if mouseButton == "RightButton" and link and link == hoveredLink and not InCombatLockdown() then
		if isWornGear(link) then
			PickupContainerItem(bag, slot)
			AutoEquipCursorItem()
		end
	end
	hoveredLink = link
end

function ItemIcons.install()
	if ItemIcons.installed or not hooksecurefunc then
		return
	end
	if IsAddOnLoaded and IsAddOnLoaded("CustomItemFix") then
		return
	end
	ItemIcons.installed = true
	fixContainerItemInfo()
	hooksecurefunc("ContainerFrame_Update", updateContainerFrame)
	hooksecurefunc("ActionButton_Update", updateActionButton)
	if BankFrameItemButton_Update then
		hooksecurefunc("BankFrameItemButton_Update", updateBankButton)
	end
	hooksecurefunc("ContainerFrameItemButton_OnEnter", onContainerButtonEnter)
	hooksecurefunc("ContainerFrameItemButton_OnClick", onContainerButtonClick)
	local elapsedSince = 0
	local ticker = CreateFrame("Frame")
	ticker:SetScript("OnUpdate", function(_, elapsed)
		elapsedSince = elapsedSince + elapsed
		if elapsedSince >= 1 then
			elapsedSince = 0
			updateBagSlots()
		end
	end)
end

-- At login every addon is loaded, so CustomItemFix, which loads after AzerothQuest, can be seen.
if CreateFrame then
	local events = CreateFrame("Frame")
	events:RegisterEvent("PLAYER_LOGIN")
	events:SetScript("OnEvent", function()
		ItemIcons.install()
	end)
end
