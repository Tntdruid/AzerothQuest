local addon = AzerothQuest
if not addon then return end
local state = addon.state

-- Gear upgrade popup: when a bag item is an upgrade, show the equipped item next to it with the
-- stat changes, score gain and an Equip button, one upgrade at a time. GearUpgrades scores the
-- items and calls GearPopup.offer after every scan; frames are only created on the first show.
local GearPopup = {}
addon.GearPopup = GearPopup

local WIDTH = 360
local ICON_SIZE = 32
local ARROW_TEXTURE = "Interface\\AddOns\\AzerothQuest\\Textures\\UpgradeArrow"
local GOOD_COLOR, BAD_COLOR, MUTED_COLOR = "|cff67d391", "|cffff6060", "|cffb0b0b0"

local frame
local current
local dismissedThisSession = {}

-- Declines are kept per item, not per copy, so another drop of a skipped item stays quiet.
local function itemKey(itemLink)
	local itemId = itemLink and itemLink:match("item:(%d+)")
	return itemId and ("item:" .. itemId) or itemLink
end

local function isDeclined(itemLink)
	local declined = state.db and state.db.declinedUpgrades
	return declined and declined[itemKey(itemLink)] or false
end

-- The best bag upgrade that was not skipped. Quest rewards keep their arrow in the reward window.
local function pickOffer(suggestions)
	for _, suggestion in ipairs(suggestions or {}) do
		if suggestion.source ~= "Quest reward" and suggestion.bag and suggestion.equip
			and not dismissedThisSession[suggestion.link] then
			local declined = false
			for _, step in ipairs(suggestion.equip) do
				declined = declined or isDeclined(step.link)
			end
			if not declined then
				return suggestion
			end
		end
	end
end

local function equippedLinks(suggestion)
	local links = {}
	for _, slot in ipairs(suggestion.replaces or {}) do
		local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
		if link then
			links[#links + 1] = link
		end
	end
	return links
end

local function newLinks(suggestion)
	local links = {}
	for _, step in ipairs(suggestion.equip or {}) do
		links[#links + 1] = step.link
	end
	return links
end

local function addStats(totals, links, sign)
	for _, link in ipairs(links) do
		local ok, stats = pcall(GetItemStats, link)
		if ok and type(stats) == "table" then
			for key, value in pairs(stats) do
				value = tonumber(value)
				if value then
					totals[key] = (totals[key] or 0) + sign * value
				end
			end
		end
	end
end

local function statLabel(key)
	local label = _G[key]
	if type(label) == "string" and label ~= "" then
		return (label:gsub("%%s", ""):gsub("^%s+", ""):gsub("%s+$", ""))
	end
	return (key:gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):gsub("_", " "):lower():gsub("^%l", string.upper))
end

-- Stat changes from the equipped items to the new ones, largest first.
local function statDiff(newItemLinks, oldItemLinks)
	local totals = {}
	if not GetItemStats then
		return {}
	end
	addStats(totals, newItemLinks, 1)
	addStats(totals, oldItemLinks, -1)
	local diff = {}
	for key, value in pairs(totals) do
		if math.abs(value) >= 0.05 then
			diff[#diff + 1] = {key = key, label = statLabel(key), value = value}
		end
	end
	table.sort(diff, function(left, right)
		if (left.value > 0) ~= (right.value > 0) then
			return left.value > 0
		end
		if math.abs(left.value) ~= math.abs(right.value) then
			return math.abs(left.value) > math.abs(right.value)
		end
		return left.label < right.label
	end)
	return diff
end

local function formatStatLines(diff)
	local lines = {}
	for _, entry in ipairs(diff) do
		local value = math.floor(entry.value) == entry.value and ("%+d"):format(entry.value)
			or ("%+.1f"):format(entry.value)
		lines[#lines + 1] = ("%s%s %s|r"):format(entry.value > 0 and GOOD_COLOR or BAD_COLOR, value, entry.label)
	end
	return #lines > 0 and table.concat(lines, "\n") or (MUTED_COLOR .. "No stat changes|r")
end

local function questTitle(task)
	return (task.text:gsub("%s*%(%d+%)$", ""))
end

local function formatSummary(suggestion, role)
	if suggestion.questTask then
		return ("|cffffd100Needed for %s|r  %sequip it to use it|r"):format(questTitle(suggestion.questTask), MUTED_COLOR)
	end
	if suggestion.reason then
		return ("%s%s|r  %s+%.1f score|r"):format(GOOD_COLOR, suggestion.reason, MUTED_COLOR, suggestion.gain)
	end
	local percent = ""
	if suggestion.baseline and suggestion.baseline > 0 then
		percent = (" (%+.0f%%)"):format(suggestion.gain / suggestion.baseline * 100)
	end
	local build = addon.aqTalents and addon.aqTalents.GetSelectedBuildTitle and addon.aqTalents.GetSelectedBuildTitle()
	return ("%s+%.1f score%s|r  %sfor %s%s|r"):format(GOOD_COLOR, suggestion.gain, percent, MUTED_COLOR,
		role or suggestion.role or "your role", build and (", " .. build) or "")
end

-- Bind-on-equip items in the bags say so in their tooltip until they are equipped.
local scanTip
local function isBindOnEquip(bag, slot)
	if not bag or not slot or not CreateFrame or not ITEM_BIND_ON_EQUIP then
		return false
	end
	scanTip = scanTip or CreateFrame("GameTooltip", "AzerothQuestGearPopupTip", UIParent, "GameTooltipTemplate")
	scanTip:SetOwner(UIParent, "ANCHOR_NONE")
	scanTip:SetBagItem(bag, slot)
	local boe = false
	for index = 2, math.min(scanTip:NumLines() or 0, 5) do
		local line = _G["AzerothQuestGearPopupTipTextLeft" .. index]
		local text = line and line:GetText()
		if text == ITEM_SOULBOUND then
			break
		elseif text == ITEM_BIND_ON_EQUIP then
			boe = true
			break
		end
	end
	scanTip:Hide()
	return boe
end

local function savePosition()
	local point, _, relativePoint, x, y = frame:GetPoint()
	if state.db and point then
		state.db.gearPopupPosition = {point, relativePoint, x, y}
	end
end

local function createItemRow(parent, caption, anchor, offset)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(ICON_SIZE)
	row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offset)
	row:SetPoint("RIGHT", parent, "RIGHT", -16, 0)
	row.caption = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	row.caption:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	row.caption:SetText(caption)
	row.icons, row.texts = {}, {}
	for index = 1, 2 do
		local icon = CreateFrame("Button", nil, row)
		icon:SetWidth(ICON_SIZE)
		icon:SetHeight(ICON_SIZE)
		icon:SetPoint("TOPLEFT", row, "TOPLEFT", 64 + (index - 1) * 140, 0)
		icon.texture = icon:CreateTexture(nil, "ARTWORK")
		icon.texture:SetAllPoints(icon)
		icon:SetScript("OnEnter", function(self)
			if self.link then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetHyperlink(self.link)
				GameTooltip:Show()
			end
		end)
		icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
		local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		text:SetPoint("LEFT", icon, "RIGHT", 6, 0)
		text:SetWidth(100)
		text:SetJustifyH("LEFT")
		row.icons[index], row.texts[index] = icon, text
	end
	return row
end

local function setRowItems(row, links, emptyText)
	for index = 1, 2 do
		local link = links[index]
		local icon, text = row.icons[index], row.texts[index]
		icon.link = link
		-- One item gets the whole row; a main hand + off hand pair shares it.
		text:SetWidth(links[2] and 96 or 236)
		if link then
			icon.texture:SetTexture(GetItemIcon and GetItemIcon(link) or nil)
			icon:Show()
			text:SetText(link)
		elseif index == 1 then
			icon.texture:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
			icon:Show()
			text:SetText(MUTED_COLOR .. emptyText .. "|r")
		else
			icon:Hide()
			text:SetText("")
		end
	end
end

local function createButton(parent, label, width)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetWidth(width)
	button:SetHeight(22)
	button:SetText(label)
	return button
end

local function hidePopup()
	current = nil
	if frame then
		frame:Hide()
	end
end

local function createFrame()
	frame = CreateFrame("Frame", "AzerothQuestGearPopup", UIParent)
	frame:SetWidth(WIDTH)
	frame:SetHeight(300)
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		savePosition()
	end)
	frame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = {left = 4, right = 4, top = 4, bottom = 4},
	})
	frame:SetBackdropColor(0.05, 0.07, 0.1, 0.95)
	frame:SetBackdropBorderColor(0.4, 0.82, 0.45, 1)

	frame.arrow = frame:CreateTexture(nil, "ARTWORK")
	frame.arrow:SetTexture(ARROW_TEXTURE)
	frame.arrow:SetWidth(18)
	frame.arrow:SetHeight(18)
	frame.arrow:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -10)
	frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.title:SetPoint("LEFT", frame.arrow, "RIGHT", 4, 0)
	frame.title:SetText("Gear upgrade")
	frame.slot = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.slot:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -32, -14)
	frame.close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
	frame.close:SetScript("OnClick", function()
		if current then
			dismissedThisSession[current.link] = true
		end
		hidePopup()
	end)

	frame.equipped = createItemRow(frame, "Equipped", frame.arrow, -12)
	frame.upgrade = createItemRow(frame, "Upgrade", frame.equipped, -10)
	frame.summary = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	frame.summary:SetPoint("TOPLEFT", frame.upgrade, "BOTTOMLEFT", 0, -12)
	frame.summary:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	frame.summary:SetJustifyH("LEFT")
	frame.stats = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.stats:SetPoint("TOPLEFT", frame.summary, "BOTTOMLEFT", 0, -8)
	frame.stats:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	frame.stats:SetJustifyH("LEFT")
	frame.warning = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.warning:SetPoint("TOPLEFT", frame.stats, "BOTTOMLEFT", 0, -8)
	frame.warning:SetText("|cffffb347This item will bind to you when equipped.|r")

	frame.equipButton = createButton(frame, "Equip", 110)
	frame.equipButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 12)
	frame.equipButton:SetScript("OnClick", function()
		if current and addon.GearUpgrades and addon.GearUpgrades.Equip then
			addon.GearUpgrades.Equip(current)
		end
		-- In combat the swap is refused, so keep the window for afterwards.
		if not (InCombatLockdown and InCombatLockdown()) then
			hidePopup()
		end
	end)
	frame.skipButton = createButton(frame, "Skip item", 110)
	frame.skipButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -14, 12)
	frame.skipButton:SetScript("OnClick", function()
		GearPopup.decline(current)
	end)

	local position = state.db and state.db.gearPopupPosition
	if position then
		frame:SetPoint(position[1], UIParent, position[2], position[3], position[4])
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
	end
	frame:Hide()
	return frame
end

local function render(suggestion, role)
	frame = frame or createFrame()
	current = suggestion
	frame.slot:SetText(suggestion.label or "")
	frame.title:SetText(suggestion.questTask and "Quest item" or "Gear upgrade")
	setRowItems(frame.equipped, equippedLinks(suggestion), "Empty slot")
	setRowItems(frame.upgrade, newLinks(suggestion), "")
	frame.summary:SetText(formatSummary(suggestion, role))
	local statText = suggestion.questTask
		and (MUTED_COLOR .. "The guide keeps it on until the quest is done, then offers your gear back.|r")
		or formatStatLines(statDiff(newLinks(suggestion), equippedLinks(suggestion)))
	frame.stats:SetText(statText)
	local boe = isBindOnEquip(suggestion.bag, suggestion.slot)
	if boe then
		frame.warning:Show()
	else
		frame.warning:Hide()
	end
	local _, lineCount = statText:gsub("\n", "")
	frame:SetHeight(196 + (lineCount + 1) * 13 + (boe and 18 or 0))
	frame:Show()
end

-- Called by GearUpgrades after each scan with its suggestions, best first.
function GearPopup.offer(suggestions, role)
	if not state.db or state.db.gearUpgradePopup == false then
		hidePopup()
		return
	end
	local suggestion = pickOffer(suggestions)
	if not suggestion then
		hidePopup()
		return
	end
	-- Never pop up a new window in combat; the scan after combat offers it again.
	local shown = frame and frame:IsShown()
	if not shown and InCombatLockdown and InCombatLockdown() then
		return
	end
	render(suggestion, role)
end

-- "Skip item": never offer this item again (until /aq gear reset).
function GearPopup.decline(suggestion)
	if suggestion and state.db then
		state.db.declinedUpgrades = state.db.declinedUpgrades or {}
		for _, step in ipairs(suggestion.equip or {}) do
			state.db.declinedUpgrades[itemKey(step.link)] = true
		end
	end
	hidePopup()
	if addon.GearUpgrades then
		addon.GearUpgrades:Refresh()
	end
end

function GearPopup.resetDeclined()
	if state.db then
		state.db.declinedUpgrades = {}
	end
	for link in pairs(dismissedThisSession) do
		dismissedThisSession[link] = nil
	end
	if addon.GearUpgrades then
		addon.GearUpgrades:Refresh()
	end
end

function GearPopup.isShown()
	return frame and frame:IsShown() and true or false
end

function GearPopup.getFrame()
	return frame
end

GearPopup.pickOffer = pickOffer
GearPopup.statDiff = statDiff
GearPopup.formatStatLines = formatStatLines
GearPopup.hide = hidePopup
