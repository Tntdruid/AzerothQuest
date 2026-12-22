local addon = AzerothQuest
if not addon then return end
local state = addon.state
local getQuestTaskState = addon.QuestState.getQuestTaskState
local taskIsPlayerRaceAvailable = addon.QuestState.taskIsPlayerRaceAvailable
local findCurrentStep = addon.Steps.findCurrentStep
local getCurrentZoneName = addon.Steps.getCurrentZoneName
local stepIsRaceAvailable = addon.Steps.stepIsRaceAvailable
local findZoneIndex = addon.Waypoints.findZoneIndex
local getPlayerZonePosition = addon.Waypoints.getPlayerZonePosition
local getTaskWaypoint = addon.Waypoints.getTaskWaypoint
local withPurpose = addon.Waypoints.withPurpose

-- The on-screen quest tracker: the current step's logged quests sorted by distance, with
-- objective progress, item and target-marking buttons, and the talent hint.
local Tracker = {}
addon.Tracker = Tracker

local trackerFrame
local trackerEnabled = true

local function getTrackerHeaderZone(step)
	return getCurrentZoneName() or (step and step.zone) or "AzerothQuest"
end

local function getQuestTrackerItemButton(task, status)
	return addon.QuestItems.GetTrackerItemButton(task, status)
end

local REMINDER_ICONS = {
	flightPath = "|TInterface\\Icons\\Ability_Mount_Gryphon_01:14:14:0:-1|t ",
	hearthstone = "|TInterface\\Icons\\INV_Misc_Rune_01:14:14:0:-1|t ",
	breadcrumb = "|TInterface\\GossipFrame\\AvailableQuestIcon:14:14:0:-1|t ",
	classQuest = "|TInterface\\GossipFrame\\TrainerGossipIcon:14:14:0:-1|t ",
	forLater = "|TInterface\\GossipFrame\\AvailableQuestIcon:14:14:0:-1|t ",
	logFull = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14:0:-1|t ",
	hearthUse = "|TInterface\\Icons\\INV_Misc_Rune_01:14:14:0:-1|t ",
	turninXP = "|TInterface\\GossipFrame\\ActiveQuestIcon:14:14:0:-1|t ",
	openItem = "|TInterface\\Icons\\INV_Misc_Bag_10:14:14:0:-1|t ",
	bestZone ="|TInterface\\Icons\\INV_Misc_Map_01:14:14:0:-1|t ",
}

local TRACKER_WIDTH = 320

local SAME_SPOT_YARDS = 250

local function isTaskInQuestLog(task, questLog)
	for _, questId in ipairs(task.questIds or {task.questId}) do
		if questLog[questId] then
			return true
		end
	end
	return false
end

-- Quests that share a target spot are worth doing in one trip: the same target, or targets within
-- SAME_SPOT_YARDS of each other (Bookie Herod's Strongbox for The Hidden Key and the Kurzen Commandos
-- for Special Forces are in one cave, 170-240 yards apart). Sets entry.spotKey; returns {key: entries}.
local function groupSameSpots(entries)
	local groups, anchors = {}, {}
	for _, entry in ipairs(entries) do
		local waypoint = entry.waypoint
		if waypoint then
			for key, anchor in pairs(anchors) do
				if anchor.mapZone == waypoint.mapZone and (anchor.text == waypoint.text
					or addon.Waypoints.areWaypointsClose(anchor, waypoint, SAME_SPOT_YARDS)) then
					entry.spotKey = key
					break
				end
			end
			if not entry.spotKey then
				entry.spotKey = tostring(waypoint.mapZone) .. "|" .. tostring(waypoint.text)
				anchors[entry.spotKey] = waypoint
			end
			groups[entry.spotKey] = groups[entry.spotKey] or {}
			table.insert(groups[entry.spotKey], entry)
		end
	end
	return groups
end

-- Quest timers: the row text holds this placeholder, replaced by the time left every second.
local TIMER_PLACEHOLDER = "{timer}"

local function formatTimeLeft(seconds)
	seconds = math.max(0, math.floor(seconds))
	if seconds >= 3600 then
		return ("%d:%02d:%02d"):format(math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
	end
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function formatTimerText(text, questId)
	local left = addon.QuestState.getQuestTimeLeft(questId)
	local timer = left and ("|cffff8060%s|r"):format(formatTimeLeft(left)) or "|cffff8060-|r"
	return (text:gsub(TIMER_PLACEHOLDER, timer, 1))
end
local TRACKER_PADDING = 10
local TRACKER_HEADER_HEIGHT = 34
local TRACKER_ROW_GAP = 5
local TRACKER_ICONS = {
	turnin = "|TInterface\\GossipFrame\\ActiveQuestIcon:14:14:0:-1|t ",
	active = "|TInterface\\GossipFrame\\IncompleteQuestIcon:14:14:0:-1|t ",
	pickup = "|TInterface\\GossipFrame\\AvailableQuestIcon:14:14:0:-1|t ",
	locked = "|cff6b7278-|r ",
}
local TRACKER_TITLE_COLORS = {
	turnin = "ffd100",
	active = "ffffff",
	pickup = "9fc7ff",
	locked = "7d858c",
}
local TRACKER_PRIORITY = addon.QuestState.STATUS_PRIORITY
local function isQuestTrackerStatusActive(status)
	return status == "active" or status == "turnin"
end

-- Another step's quest whose destination is in another zone (Stormpike's Delivery for Loch Modan, in the log in
-- Westfall) is not what to do next: like the arrow, the tracker puts it after the quests of the step.
local function isAwayFromStep(entry)
	local zone = GetRealZoneText and GetRealZoneText()
	return not entry.currentStep and entry.waypoint and zone and entry.waypoint.mapZone ~= zone or false
end

local function trackerEntryComesBefore(left, right)
	if left.task.trackerLast ~= right.task.trackerLast then
		return not left.task.trackerLast
	end
	if (left.tooHigh or false) ~= (right.tooHigh or false) then
		return not left.tooHigh
	end
	if isAwayFromStep(left) ~= isAwayFromStep(right) then
		return not isAwayFromStep(left)
	end
	if left.distance and right.distance and left.distance ~= right.distance then
		return left.distance < right.distance
	elseif left.distance ~= right.distance then
		return left.distance ~= nil
	end
	local leftPriority = TRACKER_PRIORITY[left.status] or 5
	local rightPriority = TRACKER_PRIORITY[right.status] or 5
	if leftPriority ~= rightPriority then
		return leftPriority < rightPriority
	end
	return left.order < right.order
end

local function getTrackerWaypointHint(status, waypoint)
	if not waypoint then
		return nil
	end
	local target = waypoint.text:gsub("%s*%(NPC %d+%)%s*$", "")
	if status == "pickup" then
		return "Start at: " .. target
	elseif status == "turnin" then
		return "Turn in to: " .. target
	elseif status == "active" then
		return "Next: " .. target
	end
	return nil
end

local updateTracker

local function trackerStopMoving()
	trackerFrame:StopMovingOrSizing()
	local point, _, relativePoint, x, y = trackerFrame:GetPoint()
	state.db.trackerPosition = {point, relativePoint, x, y}
end

local function trackerStartMoving()
	trackerFrame:StartMoving()
end

local function colorObjective(text)
	local current, maximum = text:match("(%d+)%s*/%s*(%d+)")
	current, maximum = tonumber(current), tonumber(maximum)
	local color = "b8c0c8"
	if current and maximum then
		if current >= maximum then
			color = "67d391"
		elseif current > 0 then
			color = "ffd75a"
		end
	end
	return "|cff" .. color .. text .. "|r"
end

-- Sums the "n/m" counters in a quest's objective lines.
local function summarizeObjectives(objectives)
	local current, maximum = 0, 0
	for _, objective in ipairs(objectives or {}) do
		local c, m = objective:match("(%d+)%s*/%s*(%d+)")
		if c then
			current, maximum = current + tonumber(c), maximum + tonumber(m)
		end
	end
	return current, maximum
end

local function colorProgress(current, maximum)
	local color = "b8c0c8"
	if maximum > 0 then
		if current >= maximum then
			color = "67d391"
		elseif current > 0 then
			color = "ffd75a"
		end
	end
	return "|cff" .. color .. current .. "/" .. maximum .. "|r"
end

local function stripWaypointTag(text)
	return (text:gsub("%s*%(NPC %d+%)%s*$", ""))
end

local trackerItemButtonSequence = 0
local trackerMarkButtonSequence = 0

local function positionTrackerActionButtons(row)
	if row.markButton then
		row.markButton:ClearAllPoints()
		row.markButton:SetPoint("TOPRIGHT", -2, 0)
	end
	if row.itemButton then
		row.itemButton:ClearAllPoints()
		row.itemButton:SetPoint("TOPRIGHT", row.markButton and -20 or -2, 0)
	end
end

local function canMarkTrackerTarget()
	if (InCombatLockdown and InCombatLockdown()) or not SetRaidTarget
		or not UnitExists or not UnitExists("target") then
		return false
	end
	if GetNumRaidMembers and GetNumRaidMembers() > 0 then
		return (UnitIsPartyLeader and UnitIsPartyLeader("player"))
			or (UnitIsRaidOfficer and UnitIsRaidOfficer("player"))
	end
	if GetNumPartyMembers and GetNumPartyMembers() > 0 then
		return UnitIsPartyLeader and UnitIsPartyLeader("player")
	end
	return false
end

function addon:MarkCurrentQuestTarget()
	if canMarkTrackerTarget() then
		SetRaidTarget("target", 8)
	end
end

-- The kill button's macro: the exact name first, then a partial match, the singular of a plural
-- objective name ("Defias Bandits"), and only when it is safe the first word of the name.
local function buildMarkTargetMacro(targetName, byPrefix, alternates)
	local macroText = "/cleartarget\n/targetexact " .. targetName
		.. "\n/target [noexists] " .. targetName
	local singular = targetName:match("^(.-)e?s$")
	if singular and #singular > 2 then
		macroText = macroText .. "\n/target [noexists] " .. singular
	end
	for _, alternate in ipairs(alternates or {}) do
		macroText = macroText .. "\n/target [noexists] " .. alternate
	end
	local targetPrefix = targetName:match("^(%S+)")
	if byPrefix and targetPrefix and targetPrefix ~= targetName then
		macroText = macroText .. "\n/target [noexists] " .. targetPrefix
	end
	return macroText
end

local function createTrackerMarkButton(row, targetName, byPrefix, alternates)
	if not targetName or (InCombatLockdown and InCombatLockdown()) then
		return
	end
	local macroText = buildMarkTargetMacro(targetName, byPrefix, alternates)
	macroText = macroText .. "\n/run if AzerothQuest then AzerothQuest:MarkCurrentQuestTarget() end"
	if row.markButton then
		row.markButton:SetAttribute("macrotext1", macroText)
		row.markButton.targetName = targetName
		return
	end
	local buttonName
	repeat
		trackerMarkButtonSequence = trackerMarkButtonSequence + 1
		buttonName = "AzerothQuestMarkTargetButton" .. trackerMarkButtonSequence
	until not _G[buttonName]
	local button = CreateFrame("Button", buttonName, row,
		"SecureActionButtonTemplate,UIPanelButtonTemplate2")
	button:SetSize(16, 16)
	button:RegisterForClicks("LeftButtonUp")
	button:SetAttribute("type1", "macro")
	button:SetAttribute("macrotext1", macroText)
	button.targetName = targetName
	button:SetText("")
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetSize(12, 12)
	button.icon:SetPoint("CENTER")
	button.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	button.icon:SetTexCoord(0.75, 1, 0.5, 1)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Target and mark " .. self.targetName, 1, 1, 1)
		GameTooltip:AddLine("Requires party leader or raid assistant; use outside combat.", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	button:Hide()
	row.markButton = button
	positionTrackerActionButtons(row)
end

local function setTrackerItemButtonTexture(button, itemName, itemId)
	local itemTexture
	if GetItemInfo then
		local _, _, _, _, _, _, _, _, _, texture = GetItemInfo(itemId or itemName)
		itemTexture = texture
	end
	button.icon:SetTexture(itemTexture)
	button:SetText(itemTexture and "" or "Use")
end

local function createTrackerItemButton(row, itemName, itemId)
	if InCombatLockdown and InCombatLockdown() then
		return
	end
	if row.itemButton then
		setTrackerItemButtonTexture(row.itemButton, itemName, itemId)
		positionTrackerActionButtons(row)
		return
	end
	local buttonName
	repeat
		trackerItemButtonSequence = trackerItemButtonSequence + 1
		buttonName = "AzerothQuestStarterItemButton" .. trackerItemButtonSequence
	until not _G[buttonName]
	local button = CreateFrame("Button", buttonName, row, "SecureActionButtonTemplate,UIPanelButtonTemplate2")
	button:SetSize(16, 16)
	button:RegisterForClicks("LeftButtonUp")
	button:SetAttribute("type", "item")
	button:SetAttribute("item", itemName or ("item:" .. itemId))
	button.itemName = itemName or "quest item"
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetSize(14, 14)
	button.icon:SetPoint("CENTER")
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	setTrackerItemButtonTexture(button, itemName, itemId)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Use " .. self.itemName, 1, 1, 1)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	button:Hide()
	row.itemButton = button
	positionTrackerActionButtons(row)
end

local function getTrackerRow(index, itemName, itemId, markTarget, markByPrefix, markAlternates)
	local row = trackerFrame.rows[index]
	if row then
		if itemName or itemId then
			createTrackerItemButton(row, itemName, itemId)
		end
		if markTarget then
			createTrackerMarkButton(row, markTarget, markByPrefix, markAlternates)
		end
		return row
	end
	row = CreateFrame("Button", nil, trackerFrame)
	row:SetWidth(TRACKER_WIDTH - TRACKER_PADDING * 2)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", trackerStartMoving)
	row:SetScript("OnDragStop", trackerStopMoving)
	row.highlight = row:CreateTexture(nil, "BACKGROUND")
	row.highlight:SetAllPoints()
	row.highlight:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	row.highlight:SetBlendMode("ADD")
	row.highlight:SetAlpha(0)
	-- thin bar marking the focus quest (what to do next)
	row.accent = row:CreateTexture(nil, "ARTWORK")
	row.accent:SetTexture(0.4, 0.82, 0.57, 1)
	row.accent:SetPoint("TOPLEFT", 0, 0)
	row.accent:SetPoint("BOTTOMLEFT", 0, 0)
	row.accent:SetWidth(2)
	row.accent:Hide()
	row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.text:SetPoint("TOPLEFT", 7, -1)
	row.text:SetWidth(TRACKER_WIDTH - TRACKER_PADDING * 2 - 4)
	row.text:SetJustifyH("LEFT")
	row.text:SetJustifyV("TOP")
	row.text:SetSpacing(2)
	row:SetScript("OnClick", function(self, button)
		local alt = IsAltKeyDown and IsAltKeyDown()
		local control = IsControlKeyDown and IsControlKeyDown()
		-- Right-click (or Alt-click) shows the quest chain. Alt-click alone shared the quest for a player whose game
		-- reported Shift down and Alt up; a right-click needs no modifier. Shift-click shares only with no other key.
		if (button == "RightButton" or alt) and self.questIds and addon.QuestChains then
			addon.QuestChains.show(self.questIds[1])
		elseif button == "RightButton" then
			return
		elseif IsShiftKeyDown and IsShiftKeyDown() and not alt and not control and self.questIds and addon.Group then
			if not addon.Group.share(self.questIds[1]) then
				addon:Print("This quest cannot be shared, or you are not in a party.")
			end
		elseif self.waypoint then
			addon:SetWaypoint(self.waypoint, nil, self.questIds)
		end
	end)
	row:SetScript("OnEnter", function(self)
		if not (self.waypoint or self.detailLines) then
			return
		end
		self.highlight:SetAlpha(self.waypoint and 0.6 or 0.3)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		-- compact rows only show one line; the rest of the quest is here
		if self.detailLines then
			GameTooltip:AddLine(self.detailTitle or "", 1, 0.82, 0.35)
			for _, line in ipairs(self.detailLines) do
				GameTooltip:AddLine(line, 0.8, 0.84, 0.88, true)
			end
			if self.waypoint then
				GameTooltip:AddLine(" ")
			end
		end
		if self.waypoint then
			-- The chain only where there is one: a quest pack quest on its own said "not part of a chain".
			local chain = self.questIds and addon.QuestChains and addon.QuestChains.getChain(self.questIds[1])
			GameTooltip:AddLine(chain and #chain > 1 and "Click to set waypoint, right-click for its quest chain"
				or "Click to set waypoint", 1, 1, 1)
			GameTooltip:AddLine(("%s - %s"):format(self.waypoint.title or self.waypoint.text, self.waypoint.mapZone), 0.7, 0.7, 0.7)
		end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function(self)
		self.highlight:SetAlpha(0)
		GameTooltip:Hide()
	end)
	if itemName or itemId then
		createTrackerItemButton(row, itemName, itemId)
	end
	if markTarget then
		createTrackerMarkButton(row, markTarget, markByPrefix, markAlternates)
	end
	trackerFrame.rows[index] = row
	return row
end

local function createTracker()
	if trackerFrame then
		return trackerFrame
	end
	trackerFrame = CreateFrame("Frame", "AzerothQuestTracker", UIParent)
	trackerFrame:SetWidth(TRACKER_WIDTH)
	trackerFrame:SetMovable(true)
	trackerFrame:EnableMouse(true)
	trackerFrame:RegisterForDrag("LeftButton")
	trackerFrame:SetScript("OnDragStart", trackerStartMoving)
	trackerFrame:SetScript("OnDragStop", trackerStopMoving)
	if state.db and state.db.trackerPosition then
		local position = state.db.trackerPosition
		trackerFrame:SetPoint(position[1], UIParent, position[2], position[3], position[4])
	else
		trackerFrame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -90)
	end
	trackerFrame:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
		insets = {left = 1, right = 1, top = 1, bottom = 1},
	})
	trackerFrame:SetBackdropColor(0.04, 0.05, 0.07, 0.88)
	trackerFrame:SetBackdropBorderColor(0.2, 0.28, 0.33, 1)
	trackerFrame.rows = {}

	-- Keep the list sorted by distance as you move: check twice a second-ish and
	-- only rebuild once you are about a map unit away from where it was last sorted.
	trackerFrame.moveElapsed = 0
	trackerFrame.timerElapsed = 0
	trackerFrame:SetScript("OnUpdate", function(self, elapsed)
		self.timerElapsed = self.timerElapsed + elapsed
		if self.timerElapsed >= 1 then
			self.timerElapsed = 0
			for _, row in ipairs(self.rows) do
				if row.timerQuestId and row:IsShown() then
					row.text:SetText(formatTimerText(row.timerText, row.timerQuestId))
				end
			end
		end
		self.moveElapsed = self.moveElapsed + elapsed
		if self.moveElapsed < 1.5 then
			return
		end
		self.moveElapsed = 0
		if (InCombatLockdown and InCombatLockdown()) or (state.db and state.db.trackerCollapsed) then
			return
		end
		local continent, zone, x, y = getPlayerZonePosition()
		if not continent then
			return
		end
		local last = self.lastSortPosition
		if last and last.continent == continent and last.zone == zone
			and (x - last.x) ^ 2 + (y - last.y) ^ 2 < 1 then
			return
		end
		updateTracker()
	end)

	local header = CreateFrame("Button", nil, trackerFrame)
	header:SetPoint("TOPLEFT", 0, 0)
	header:SetPoint("TOPRIGHT", 0, 0)
	header:SetHeight(TRACKER_HEADER_HEIGHT - 6)
	header:RegisterForClicks("RightButtonUp")
	header:RegisterForDrag("LeftButton")
	header:SetScript("OnDragStart", trackerStartMoving)
	header:SetScript("OnDragStop", trackerStopMoving)
	header:SetScript("OnClick", function()
		if IsShiftKeyDown() then
			state.db.trackerFull = not state.db.trackerFull
		else
			state.db.trackerCollapsed = not state.db.trackerCollapsed
		end
		updateTracker()
	end)
	header:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		local stats = trackerFrame and trackerFrame.stats
		if stats then
			GameTooltip:AddLine("This step", 1, 0.82, 0.35)
			GameTooltip:AddLine(("Ready to turn in: %d"):format(stats.ready), 1, 0.82, 0.35)
			GameTooltip:AddLine(("In progress: %d"):format(stats.active), 0.8, 0.84, 0.88)
			GameTooltip:AddLine(("Done: %d / %d"):format(stats.done, stats.total), 0.4, 0.82, 0.57)
			GameTooltip:AddLine(" ")
		end
		GameTooltip:AddLine("Drag to move", 1, 1, 1)
		GameTooltip:AddLine("Right-click to collapse or expand", 0.7, 0.7, 0.7)
		GameTooltip:AddLine("Shift+right-click: compact / full detail", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	header:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	local closeButton = CreateFrame("Button", nil, header)
	closeButton:SetSize(16, 16)
	closeButton:SetPoint("TOPRIGHT", header, "TOPRIGHT", -TRACKER_PADDING, -7)
	closeButton.label = closeButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	closeButton.label:SetPoint("CENTER", 0, 0)
	closeButton.label:SetText("x")
	closeButton.label:SetTextColor(0.68, 0.72, 0.78)
	closeButton:SetScript("OnClick", function()
		trackerEnabled = false
		trackerFrame:Hide()
	end)
	closeButton:SetScript("OnEnter", function(self)
		self.label:SetTextColor(1, 0.45, 0.4)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Hide tracker", 1, 1, 1)
		GameTooltip:Show()
	end)
	closeButton:SetScript("OnLeave", function(self)
		self.label:SetTextColor(0.68, 0.72, 0.78)
		GameTooltip:Hide()
	end)
	trackerFrame.header = header
	header.closeButton = closeButton

	header.count = header:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	header.count:SetPoint("TOPRIGHT", closeButton, "TOPLEFT", -4, -2)
	header.title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	header.title:SetPoint("TOPLEFT", TRACKER_PADDING, -8)
	header.title:SetPoint("RIGHT", header.count, "LEFT", -6, 0)
	header.title:SetJustifyH("LEFT")

	local barWidth = TRACKER_WIDTH - TRACKER_PADDING * 2
	trackerFrame.barBackground = trackerFrame:CreateTexture(nil, "ARTWORK")
	trackerFrame.barBackground:SetPoint("TOPLEFT", TRACKER_PADDING, -26)
	trackerFrame.barBackground:SetSize(barWidth, 3)
	trackerFrame.barBackground:SetTexture(0.2, 0.25, 0.3, 0.6)
	trackerFrame.barFill = trackerFrame:CreateTexture(nil, "OVERLAY")
	trackerFrame.barFill:SetPoint("TOPLEFT", trackerFrame.barBackground, "TOPLEFT", 0, 0)
	trackerFrame.barFill:SetHeight(3)
	trackerFrame.barFill:SetTexture(0.4, 0.82, 0.57, 1)
	trackerFrame.barWidth = barWidth
	trackerFrame.talentHint = trackerFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	trackerFrame.talentHint:SetPoint("TOPLEFT", trackerFrame, "TOPLEFT", TRACKER_PADDING, -TRACKER_HEADER_HEIGHT - 4)
	trackerFrame.talentHint:SetWidth(TRACKER_WIDTH - TRACKER_PADDING * 2)
	trackerFrame.talentHint:SetJustifyH("LEFT")
	trackerFrame.talentHint:SetSpacing(2)
	trackerFrame.talentHint:Hide()

	trackerFrame:SetHeight(TRACKER_HEADER_HEIGHT + TRACKER_PADDING)
	return trackerFrame
end

-- True while a fight locks the tracker: once a row holds a secure button, the tracker frame and its
-- rows are protected, so they cannot be shown, hidden, moved or resized until combat ends.
local function isTrackerFrozen(tracker)
	if not (InCombatLockdown and InCombatLockdown()) then
		return false
	end
	for _, row in ipairs(tracker.rows) do
		if row.markButton or row.itemButton then
			return true
		end
	end
	return false
end

local function appendItems(items, more)
	for _, item in ipairs(more) do
		table.insert(items, item)
	end
end

-- Quests of the step to pick up nearby: the tracker lists the quest log, so with nothing taken yet in
-- Kharanos it only said "No guide quests in your quest log." and never mentioned Frostmane Hold or Operation
-- Recombobulation. The nearest few in the player's zone are listed below the logged quests; click one for
-- its waypoint. Optional, grey, not yet looted and reputation-locked quests are left out.
local MAX_PICKUP_ROWS = 3
local function collectPickupItems(pickups, currentZoneName)
	if addon.QuestState.isQuestLogFull() then
		return {}
	end
	local continent, zone, playerX, playerY = getPlayerZonePosition()
	local candidates = {}
	for _, task in ipairs(pickups) do
		local waypoint = task.pickupWaypoint
		-- Its starting item in the bags: listed first, wherever the player is, with a button to use it.
		local useItem, itemName, itemId = getQuestTrackerItemButton(task, "pickup")
		if useItem then
			candidates[#candidates + 1] = {task = task, distance = -1, useItem = useItem, itemName = itemName,
				itemId = itemId}
		elseif waypoint and waypoint.mapZone == currentZoneName and not task.optional
			and not addon.QuestState.isRandomDropPending(task) and not addon.QuestState.isReputationBlocked(task)
			and not addon.QuestState.isWaitingForOtherQuest(task)
			and not (task.questId and addon.QuestState.isQuestTrivial(task.questId)) then
			local distance = 0
			if continent and waypoint.continent == continent and findZoneIndex(waypoint.continent, waypoint.mapZone) == zone then
				local dx, dy = (waypoint.x - playerX) * 1.5, waypoint.y - playerY
				distance = dx * dx + dy * dy
			end
			candidates[#candidates + 1] = {task = task, distance = distance}
		end
	end
	-- Quest starters in the bags for quests outside the current step: A Mangled Journal (Williden's Journal) looted
	-- while the guide stood on another step got no button. Any item that starts a quest not done and not in the
	-- log gets one, with the guide's title when the guide has the quest.
	local covered = {}
	for _, candidate in ipairs(candidates) do
		for _, questId in ipairs(candidate.task.questIds or {candidate.task.questId}) do
			covered[questId] = true
		end
	end
	local starters = addon.QuestItems and addon.QuestItems.GetLootedQuestStarterItems
		and addon.QuestItems.GetLootedQuestStarterItems() or {}
	if #starters > 0 then
		local tasksByItem, tasksByQuest = {}, {}
		for _, guideStep in ipairs(state.activeGuide and state.activeGuide.steps or {}) do
			for _, task in ipairs(guideStep.tasks or {}) do
				if type(task) == "table" and task.questId then
					tasksByQuest[task.questId] = tasksByQuest[task.questId] or task
					if task.startItemId then
						tasksByItem[task.startItemId] = tasksByItem[task.startItemId] or task
					end
				end
			end
		end
		for _, starter in ipairs(starters) do
			local task = (starter.questId and tasksByQuest[starter.questId]) or tasksByItem[starter.itemId]
			local questId = starter.questId or (task and task.questId)
			if questId and not covered[questId] and not addon.QuestState.isQuestSatisfied(questId)
				and not addon.QuestState.scanQuestLog()[questId] then
				covered[questId] = true
				candidates[#candidates + 1] = {
					task = task or {questId = questId, text = starter.questName or ("quest " .. questId)},
					distance = -1, useItem = "item:" .. starter.itemId, itemName = starter.itemName,
					itemId = starter.itemId,
				}
			end
		end
	end
	table.sort(candidates, function(left, right) return left.distance < right.distance end)
	local items = {}
	for index = 1, math.min(MAX_PICKUP_ROWS, #candidates) do
		local candidate = candidates[index]
		local task = candidate.task
		local title = task.text:gsub("%s*%(%d+%)%s*$", "")
		if candidate.useItem then
			local name = candidate.itemName or task.startItem or "the quest item"
			table.insert(items, {
				text = TRACKER_ICONS.pickup .. "|cff8b9299Use:|r " .. name .. "  |cff8b9299to start " .. title .. "|r",
				questIds = task.questIds or (task.questId and {task.questId}),
				useItem = candidate.useItem,
				itemName = name,
				startItem = name,
				startItemId = candidate.itemId,
			})
		else
			table.insert(items, {
				text = TRACKER_ICONS.pickup .. "|cff8b9299Pick up:|r " .. title .. "  |cff8b9299"
					.. stripWaypointTag(task.pickupWaypoint.text) .. "|r",
				waypoint = withPurpose(task.pickupWaypoint, "pickup", task),
				questIds = task.questIds or (task.questId and {task.questId}),
			})
		end
	end
	return items
end

-- One compact line for the quests in the log that are still too high, lowest first in its tooltip.
local function buildLaterQuestsItem(laterEntries)
	if #laterEntries == 0 then
		return nil
	end
	local sorted = {}
	for _, entry in ipairs(laterEntries) do
		table.insert(sorted, entry)
	end
	table.sort(sorted, function(left, right)
		if left.tooHigh ~= right.tooHigh then
			return left.tooHigh < right.tooHigh
		end
		return left.order < right.order
	end)
	local lines = {}
	for _, entry in ipairs(sorted) do
		local title = entry.task.text:gsub("%s*%(%d+%)%s*$", "")
		local zone = entry.waypoint and entry.waypoint.mapZone
		table.insert(lines, ("|cffff8060%d|r  |cffc8ced4%s|r%s"):format(entry.tooHigh, title,
			zone and ("  |cff8b9299" .. zone .. "|r") or ""))
	end
	local count = #sorted
	return {
		text = ("%s|cff9aa3ab%d %s for later|r  |cff8b9299level %d+|r"):format(TRACKER_ICONS.locked, count,
			count == 1 and "quest" or "quests", sorted[1].tooHigh),
		detailTitle = "Too high for now: come back at the level shown",
		detailLines = lines,
	}
end

-- In the compact view, the entries to list one by one and the line for the quests that are still too high.
local function splitLaterQuests(entries, compactMode)
	if not compactMode then
		return entries, nil
	end
	local listed, later = {}, {}
	for _, entry in ipairs(entries) do
		-- A hand-in that waits for its level (The Legend of Stalvan, Deliveries to Sven) waits here too.
		table.insert(entry.tooHigh and not entry.arrowTarget and later or listed, entry)
	end
	return listed, buildLaterQuestsItem(later)
end

-- Where the quest stands in its chain and where the next link goes (QuestChains.lua): Gather Rot Blossoms is 7 of
-- 15, and Juice Delivery after it goes back to Abercrombie.
local function appendChainHint(details, task)
	local hint = addon.QuestChains and task.questId and addon.QuestChains.describeNext(task.questId)
	if hint then
		table.insert(details, "|cff8b9299" .. hint .. "|r")
	end
end

-- The quest the arrow goes to comes first: in Darkshire with Rot Blossoms ready for Tavernkeep Smitts the tracker
-- put them on top, while the arrow went west to Jitters and The Night Watch, to hand in both back in Darkshire.
-- The quests on the planned route (Route.lua) in the route's order, numbered (entry.routeRank); the others after
-- them in the order they had.
local function sortByRoute(entries)
	local routeOrder = addon.Route and addon.Route.lastQuestOrder() or {}
	if not next(routeOrder) then
		return
	end
	for position, entry in ipairs(entries) do
		entry.sortPosition = position
		entry.routeRank = entry.task.questId and routeOrder[entry.task.questId] or nil
	end
	table.sort(entries, function(left, right)
		if (left.routeRank ~= nil) ~= (right.routeRank ~= nil) then
			return left.routeRank ~= nil
		end
		if left.routeRank and left.routeRank ~= right.routeRank then
			return left.routeRank < right.routeRank
		end
		return left.sortPosition < right.sortPosition
	end)
end

local function putArrowTargetFirst(entries)
	local destination = addon.Waypoints.getAutoDestination()
	if not destination then
		return
	end
	for position, entry in ipairs(entries) do
		local waypoint = entry.waypoint
		if waypoint and waypoint.mapZone == destination.mapZone
			and waypoint.x == destination.x and waypoint.y == destination.y then
			-- Above the level lead too, when the arrow has nothing else: War Banners (level 28, at 25 with +2)
			-- had the arrow while the tracker hid it among the quests for later.
			entry.arrowTarget = true
			table.remove(entries, position)
			table.insert(entries, 1, entry)
			return
		end
	end
end

-- The tracker line when no quest of the step is listed.
local function getEmptyStepMessage(step, noneForRace, questCount, doneCount, skippedCount)
	if noneForRace then
		return "|cff8b9299No quests in this step for your character's race.|r"
	elseif questCount > 0 and questCount == doneCount and skippedCount > 0 then
		return "|cff67d391All quests in this step are done or skipped.|r"
	elseif questCount > 0 and questCount == doneCount then
		return "|cff67d391All quests in this step are done.|r"
	elseif questCount > 0 then
		return "|cff8b9299No guide quests in your quest log.|r"
	end
	return step.text or "No quest tasks"
end

-- Fills and places one tracker row; returns the offset below it.
local function layoutTrackerRow(tracker, index, item, offset)
	local row = getTrackerRow(index, item.startItem, item.startItemId, item.markTarget, item.markByPrefix,
		item.markAlternates)
	row.waypoint = item.waypoint
	row.questIds = item.questIds
	row.detailLines = item.detailLines
	row.detailTitle = item.detailTitle
	row.timerQuestId, row.timerText = item.timerQuestId, item.timerQuestId and item.text or nil
	row.text:SetText(item.timerQuestId and formatTimerText(item.text, item.timerQuestId) or item.text)
	if row.accent then
		if item.focus then
			if item.status == "turnin" then
				row.accent:SetTexture(1, 0.82, 0.35, 1)
			else
				row.accent:SetTexture(0.4, 0.82, 0.57, 1)
			end
			row.accent:Show()
		else
			row.accent:Hide()
		end
	end
	local combat = InCombatLockdown and InCombatLockdown()
	if row.itemButton and not combat then
		if item.useItem then
			row.itemButton:SetAttribute("type", "item")
			row.itemButton:SetAttribute("item", item.useItem)
			row.itemButton.itemName = item.itemName or item.startItem or "quest item"
			row.itemButton:Show()
		else
			row.itemButton:Hide()
		end
	end
	-- A row with a secure button is protected in combat: Show, Hide and SetPoint on it are blocked.
	local rowFrozen = combat and (row.markButton or row.itemButton)
	if row.markButton and not combat then
		if item.markTarget then
			row.markButton:Show()
		else
			row.markButton:Hide()
		end
	end
	local actionButtonWidth = 9
	if row.itemButton and row.itemButton:IsShown() then
		actionButtonWidth = actionButtonWidth + 18
	end
	if row.markButton and row.markButton:IsShown() then
		actionButtonWidth = actionButtonWidth + 18
	end
	row.text:SetWidth(TRACKER_WIDTH - TRACKER_PADDING * 2 - actionButtonWidth)
	local hasButton = (row.itemButton and row.itemButton:IsShown()) or (row.markButton and row.markButton:IsShown())
	if item.detailLines then
		-- compact: one line, long titles are cut off with "..."
		row.text:SetHeight(13)
		if not rowFrozen then
			row:SetHeight(hasButton and 17 or 15)
		end
	else
		row.text:SetHeight(0)
		if not rowFrozen then
			row:SetHeight(math.max(row.text:GetStringHeight() + 4, hasButton and 17 or 0))
		end
	end
	if not rowFrozen then
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", tracker, "TOPLEFT", TRACKER_PADDING, -offset)
		row:Show()
	end
	return offset + row:GetHeight() + TRACKER_ROW_GAP
end

-- Items used for quests outside the guide that the quest log does not name as their quest item: the Water
-- Bucket from the barrels for Hallow's End's fire quests (Fire Brigade Practice, Fire Training, Stop the Fires!,
-- "Let the Fires Come!"). Quests with a quest log item get its button anyway.
local OTHER_QUEST_ITEMS = {
	[11131] = 32971, [11219] = 32971, [11360] = 32971, [11361] = 32971, [11439] = 32971, [11440] = 32971,
	[11449] = 32971, [11450] = 32971, [12135] = 32971, [12139] = 32971,
}

-- Quests in the log that the guide does not list (Fire Brigade Practice, a Hallow's End quest), shown below
-- the guide quests with their objectives, kill button and item button. The guide has no coordinates for them,
-- so they get no arrow. `tasks` are the guide tasks the tracker looked at: every guide quest in the log.
-- A quest of any guide, by quest ID: the dungeon guides' (Badlands Reagent Run II, Uldaman's) and other steps'.
-- Built once; the guides do not change after loading.
local taskByQuestId
local function findGuideTask(questId)
	if not taskByQuestId then
		taskByQuestId = {}
		for _, guide in pairs(addon.guides or {}) do
			for _, guideStep in ipairs(guide.steps or {}) do
				for _, task in ipairs(guideStep.tasks or {}) do
					if type(task) == "table" and task.questId and not taskByQuestId[task.questId] then
						taskByQuestId[task.questId] = {task = task, guide = guide}
					end
				end
			end
		end
	end
	return taskByQuestId[questId]
end

local function collectOtherQuestItems(questLog, tasks, compactMode)
	local guideQuestIds = {}
	for _, taskEntry in ipairs(tasks) do
		local task = taskEntry.task
		guideQuestIds[task.questId or 0] = true
		for _, questId in ipairs(task.questIds or {}) do
			guideQuestIds[questId] = true
		end
	end
	local others = {}
	for questId, logged in pairs(questLog) do
		if not guideQuestIds[questId] then
			others[#others + 1] = {questId = questId, title = logged.title, index = logged.index}
		end
	end
	table.sort(others, function(left, right) return left.index < right.index end)
	local items = {}
	for _, other in ipairs(others) do
		-- In another guide or step (a dungeon guide's quest done out in the world), the quest keeps its waypoint;
		-- left out of this guide (it goes on in Kalimdor), it says so.
		local found = findGuideTask(other.questId)
		local dropped = state.activeGuide and state.activeGuide.droppedQuestIds
			and state.activeGuide.droppedQuestIds[other.questId]
		local task = found and not dropped and found.task
			or {questId = other.questId, text = other.title, useItemId = OTHER_QUEST_ITEMS[other.questId]}
		local status, objectives, targetName, byPrefix, alternates = getQuestTaskState(task)
		if status == "active" or status == "turnin" then
			local useItem, itemName, itemId = getQuestTrackerItemButton(task, status)
			local current, maximum = summarizeObjectives(objectives)
			local waypoint = found and not dropped and addon.Waypoints.getTaskWaypoint(task, status, objectives)
			local destination = addon.Waypoints.getAutoDestination and addon.Waypoints.getAutoDestination()
			local arrowTarget = destination and destination.questId == other.questId
			local headline = TRACKER_ICONS[status] .. (waypoint and "|cffffffff" or "|cff9aa3ab") .. other.title .. "|r"
			local details = {}
			if dropped then
				details[1] = "|cff8b9299Left out of this guide: it goes on in Kalimdor. Abandon it.|r"
			elseif waypoint then
				details[1] = ("|cff8b9299From %s.|r"):format(found.guide.title or "another guide")
				if task.notice then
					details[2] = "|cffd9c27a" .. task.notice .. "|r"
				end
			else
				details[1] = "|cff8b9299Not in the guide, so no waypoint.|r"
			end
			for _, objective in ipairs(objectives or {}) do
				table.insert(details, colorObjective(objective))
			end
			local item = {
				detailTitle = other.title,
				waypoint = waypoint or nil,
				questIds = {other.questId},
				arrowTarget = arrowTarget,
				status = status,
				markTarget = status == "active" and targetName or nil,
				markByPrefix = byPrefix,
				markAlternates = alternates,
				useItem = useItem,
				itemName = itemName,
				startItem = useItem and itemName,
				startItemId = useItem and itemId,
			}
			if compactMode and not arrowTarget then
				item.text = headline .. (status ~= "turnin" and maximum > 0 and ("  " .. colorProgress(current, maximum)) or "")
				item.detailLines = details
			else
				item.text = headline .. "\n    " .. table.concat(details, "\n    ")
			end
			table.insert(items, item)
		end
	end
	return items
end

-- The arrow's quest from another guide (Badlands Reagent Run II, Uldaman's) goes first, as the step's would.
local function appendOtherQuestItems(items, others)
	for _, other in ipairs(others) do
		if other.arrowTarget then
			table.insert(items, 1, other)
		else
			table.insert(items, other)
		end
	end
end

-- The tasks the tracker looks at: every task of the current step, and of other steps only those in the quest log
-- (active or ready to hand in), so a refresh works out their state and the current step's, not all 2700 guide tasks.
local function collectTrackerTasks(step)
	local tasks = {}
	local stepHasQuests, stepHasEligibleQuests = false, false
	local questLog = addon.QuestState.scanQuestLog()
	for stepIndex, guideStep in ipairs(state.activeGuide.steps) do
		if stepIsRaceAvailable(guideStep) then
			for taskIndex, task in ipairs(guideStep.tasks or {}) do
				if type(task) == "table" then
					if guideStep == step then
						stepHasQuests = true
					end
					if taskIsPlayerRaceAvailable(task) and (guideStep == step or isTaskInQuestLog(task, questLog)) then
						if guideStep == step then
							stepHasEligibleQuests = true
						end
						table.insert(tasks, {
							task = task,
							order = stepIndex * 1000 + taskIndex,
							currentStep = guideStep == step,
						})
					end
				end
			end
		end
	end
	return tasks, stepHasQuests, stepHasEligibleQuests, questLog
end

-- One entry per quest to show, with its state, objectives and waypoint, and the current step's counts.
local function buildTrackerEntries(tasks)
	local entries, pickups, questCount, doneCount, skippedCount = {}, {}, 0, 0, 0
	local seenQuestIds = {}
	for _, taskEntry in ipairs(tasks) do
		local index, task = taskEntry.order, taskEntry.task
		if type(task) == "table" then
			local questId = task.questId or (task.questIds and task.questIds[1])
			if not questId or not seenQuestIds[questId] then
				if questId then
					seenQuestIds[questId] = true
				end
				local status, objectives, monsterTargetName, monsterTargetByPrefix, monsterTargetAlternates =
					getQuestTaskState(task)
				if taskEntry.currentStep then
					questCount = questCount + 1
					if status == "done" or status == "skipped" then
						doneCount = doneCount + 1
						if status == "skipped" then
							skippedCount = skippedCount + 1
						end
					end
				end
				if status == "pickup" and taskEntry.currentStep then
					table.insert(pickups, task)
				end
				-- A random drop shows up once its item is looted (with a button to use it), not before.
				if isQuestTrackerStatusActive(status)
					and not (status == "pickup" and addon.QuestState.isRandomDropPending(task)) then
					table.insert(entries, {
						task = task,
						status = status,
						-- Still red: listed last with the level it opens at, and the arrow skips it.
						tooHigh = addon.QuestState.getWaitLevel(task, status),
						objectives = objectives,
						markTarget = status == "active" and monsterTargetName or nil,
						markByPrefix = monsterTargetByPrefix,
						markAlternates = monsterTargetAlternates,
						order = index,
						currentStep = taskEntry.currentStep,
						waypoint = withPurpose(getTaskWaypoint(task, status, objectives), status, task),
					})
				end
			end
		end
	end
	return entries, pickups, questCount, doneCount, skippedCount
end

-- Sorted by distance and the planned route, the arrow's target first. Returns whether the player is in combat.
local function sortTrackerEntries(tracker, entries)
	local playerContinent, playerZone, playerX, playerY = getPlayerZonePosition()
	tracker.lastSortPosition = playerContinent
		and {continent = playerContinent, zone = playerZone, x = playerX, y = playerY} or nil
	for _, entry in ipairs(entries) do
		local waypoint = entry.waypoint
		if playerContinent and waypoint and waypoint.continent == playerContinent
			and findZoneIndex(waypoint.continent, waypoint.mapZone) == playerZone then
			local dx, dy = (waypoint.x - playerX) * 1.5, waypoint.y - playerY
			entry.distance = dx * dx + dy * dy
		end
	end
	-- Keep final tasks at the bottom while sorting logged quests by waypoint distance.
	table.sort(entries, trackerEntryComesBefore)
	sortByRoute(entries)
	putArrowTargetFirst(entries)
	-- In combat a row holding a secure button (kill or item button) cannot be moved, shown or hidden.
	-- Re-sorting by distance as you reached the mobs put another quest's text on a frozen row and hid
	-- Costly Menace, so in combat the rows keep their order from before the fight.
	local inCombat = InCombatLockdown and InCombatLockdown()
	if inCombat and tracker.layoutOrder then
		local layoutOrder = tracker.layoutOrder
		for position, entry in ipairs(entries) do
			entry.sortPosition = position
		end
		table.sort(entries, function(left, right)
			local leftOrder = layoutOrder[left.task] or (1000 + left.sortPosition)
			local rightOrder = layoutOrder[right.task] or (1000 + right.sortPosition)
			return leftOrder < rightOrder
		end)
	elseif not inCombat then
		tracker.layoutOrder = {}
		for position, entry in ipairs(entries) do
			tracker.layoutOrder[entry.task] = position
		end
	end
	return inCombat
end

-- The row for one entry: in full for the quest to do next (or everything with /aq tracker full), else one line
-- with the rest in its tooltip.
local function buildTrackerItem(entry, entryIndex, compactMode, currentZoneName, spotGroups)
	local task, status = entry.task, entry.status
	local title = task.text:gsub("%s*%(%d+%)%s*$", "")
	local waypoint = entry.waypoint
	local elsewhere = waypoint and currentZoneName and waypoint.mapZone ~= currentZoneName
	local titleColor = TRACKER_TITLE_COLORS[status] or "ffffff"
	if (elsewhere and status ~= "turnin") or (entry.tooHigh and not entry.arrowTarget) then
		titleColor = "9aa3ab"
	end
	-- The quest's place on the planned route (Route.lua): "1." is where the arrow goes now.
	local routeNumber = entry.routeRank and ("|cffffd100%d.|r "):format(entry.routeRank) or ""
	local headline = TRACKER_ICONS[status] .. routeNumber .. "|cff" .. titleColor .. title .. "|r"
	-- A running quest timer (MacKreel's Moonshine): the row counts it down every second.
	local timerQuestId = task.timeLimit and (status == "active" or status == "turnin") and task.questId
		and addon.QuestState.getQuestTimeLeft(task.questId) and task.questId or nil
	if timerQuestId then
		headline = headline .. " " .. TIMER_PLACEHOLDER
	end

	local details = {}
	local waypointHint = getTrackerWaypointHint(status, waypoint)
	if waypointHint then
		table.insert(details, "|cff8b9299" .. waypointHint .. "|r")
	end
	if status == "pickup" and task.pickupHint then
		table.insert(details, "|cff8b9299" .. task.pickupHint .. "|r")
	end
	appendChainHint(details, task)
	if entry.tooHigh and entry.arrowTarget then
		table.insert(details, ("|cffff8060Above your quest level setting (level %d), but nothing else is left nearby.|r")
			:format(entry.tooHigh))
	elseif entry.tooHigh then
		table.insert(details, ("|cffff8060Too high for now: come back at level %d.|r"):format(entry.tooHigh))
	end
	local notice = task.notice or (status == "done" and task.noticeAfterComplete)
	if notice then
		table.insert(details, "|cff8b9299" .. notice .. "|r")
	end
	local group = entry.spotKey and spotGroups[entry.spotKey]
	if group and #group > 1 then
		local others = {}
		for _, other in ipairs(group) do
			if other ~= entry then
				table.insert(others, (other.task.text:gsub("%s*%(%d+%)%s*$", "")))
			end
		end
		table.insert(details, "|cff67d391Same spot:|r |cff8b9299" .. table.concat(others, ", ") .. "|r")
	end
	for _, objective in ipairs(entry.objectives) do
		table.insert(details, colorObjective(objective))
	end
	-- Party members without the quest (Group.lua); shift-click shares it.
	local missing = (status == "active" or status == "turnin") and addon.Group
		and addon.Group.membersWithout(task.questId) or {}
	if #missing > 0 then
		table.insert(details, ("|cffd9c27aNot in log: %s (shift-click to share)|r"):format(table.concat(missing, ", ")))
	end

	local text, detailLines
	-- The first quest is shown in full as the one to do next, unless it is for later or for another zone.
	local focus = entryIndex == 1 and (not entry.tooHigh or entry.arrowTarget) and not isAwayFromStep(entry)
	if not compactMode or focus then
		local lines = {headline}
		for _, line in ipairs(details) do
			table.insert(lines, "    " .. line)
		end
		text = table.concat(lines, "\n")
	else
		local suffix
		local current, maximum = summarizeObjectives(entry.objectives)
		if elsewhere then
			suffix = "|cff8b9299> " .. waypoint.mapZone .. "|r"
		elseif status == "turnin" and waypoint then
			suffix = "|cff8b9299" .. stripWaypointTag(waypoint.text) .. "|r"
		elseif maximum > 0 then
			suffix = colorProgress(current, maximum)
		elseif waypoint then
			suffix = "|cff8b9299" .. stripWaypointTag(waypoint.text) .. "|r"
		end
		text = headline .. (suffix and ("  " .. suffix) or "")
		detailLines = details
	end

	local useItem, startItem, startItemId = getQuestTrackerItemButton(task, status)
	return {
		text = text,
		detailLines = detailLines,
		detailTitle = title,
		focus = focus,
		status = status,
		waypoint = waypoint,
		questIds = task.questIds or (task.questId and {task.questId}),
		markTarget = entry.markTarget,
		markByPrefix = entry.markByPrefix,
		markAlternates = entry.markAlternates,
		startItem = startItem,
		startItemId = startItemId,
		itemName = startItem,
		useItem = useItem,
		timerQuestId = timerQuestId,
	}
end

updateTracker = function()
	local tracker = createTracker()
	local frozen = isTrackerFrozen(tracker)
	if not trackerEnabled or not state.activeGuide then
		if not frozen then
			tracker:Hide()
		end
		return
	end
	local step = findCurrentStep()
	if not step then
		if not frozen then
			tracker:Hide()
		end
		return
	end

	local tasks, stepHasQuests, stepHasEligibleQuests, questLog = collectTrackerTasks(step)
	local entries, pickups, questCount, doneCount, skippedCount = buildTrackerEntries(tasks)
	local inCombat = sortTrackerEntries(tracker, entries)

	local spotGroups = groupSameSpots(entries)
	local readyCount, activeCount, partialProgress = 0, 0, 0
	for _, entry in ipairs(entries) do
		if entry.status == "turnin" then
			readyCount = readyCount + 1
		else
			activeCount = activeCount + 1
		end
		-- partial credit for the bar: quests in the step that are ready or part-way done
		if entry.currentStep then
			if entry.status == "turnin" then
				partialProgress = partialProgress + 0.9
			else
				local current, maximum = summarizeObjectives(entry.objectives)
				if maximum > 0 then
					partialProgress = partialProgress + 0.85 * math.min(current / maximum, 1)
				end
			end
		end
	end
	tracker.stats = {ready = readyCount, active = activeCount, done = doneCount, total = questCount}

	-- Header: zone, step counter and progress bar for the quests in this step
	local header = tracker.header
	local collapsed = state.db and state.db.trackerCollapsed
	header.title:SetText(getTrackerHeaderZone(step) .. (collapsed and "  |cff8b9299[+]|r" or ""))
	header.count:SetText(("%d / %d"):format(state.currentStep, #state.activeGuide.steps))
	local ratio = questCount > 0 and math.min((doneCount + partialProgress) / questCount, 1) or 0
	if ratio > 0 then
		tracker.barFill:SetWidth(math.max(1, tracker.barWidth * ratio))
		tracker.barFill:Show()
	else
		tracker.barFill:Hide()
	end

	if collapsed then
		if frozen then
			return
		end
		tracker.talentHint:Hide()
		for _, row in ipairs(tracker.rows) do
			row:Hide()
		end
		tracker:SetHeight(TRACKER_HEADER_HEIGHT)
		tracker:Show()
		return
	end

	-- Build the row contents
	local talentHint = addon.aqTalents and addon.aqTalents.GetHelperText()
	local offset = TRACKER_HEADER_HEIGHT
	if talentHint then
		tracker.talentHint:SetText(talentHint)
		tracker.talentHint:Show()
		offset = offset + tracker.talentHint:GetStringHeight() + 8
	else
		tracker.talentHint:Hide()
	end
	local items = {}
	-- Compact view (default): the first quest - the one to do next - is shown in
	-- full, every other quest is one line with the rest in its hover tooltip.
	-- Shift+right-click the header or /aq tracker full to see everything.
	local compactMode = not (state.db and state.db.trackerFull)
	local currentZoneName = GetRealZoneText and GetRealZoneText()
	-- Quests in the log still too high for now take one line together in the compact view: a level 21 with
	-- Redridge and Duskwood quests taken early had a dozen grey rows under the ones to do now.
	local listedEntries, laterItem = splitLaterQuests(entries, compactMode)
	for entryIndex, entry in ipairs(listedEntries) do
		table.insert(items, buildTrackerItem(entry, entryIndex, compactMode, currentZoneName, spotGroups))
	end
	if #items == 0 and not laterItem then
		items[1] = {text = getEmptyStepMessage(step, stepHasQuests and not stepHasEligibleQuests, questCount,
			doneCount, skippedCount)}
	end
	if laterItem then
		table.insert(items, laterItem)
	end
	appendItems(items, collectPickupItems(pickups, currentZoneName))
	appendOtherQuestItems(items, collectOtherQuestItems(questLog, tasks, compactMode))
	-- Flight path and hearthstone reminders, until learned or bound; click one for its waypoint.
	for _, reminder in ipairs(addon.Steps.getStepReminders(step)) do
		table.insert(items, {
			text = REMINDER_ICONS[reminder.kind] .. "|cffd9c27a" .. reminder.text .. "|r",
			waypoint = reminder.waypoint,
			-- A button to use the item the reminder is about (the hearthstone, a satchel to open).
			useItem = reminder.useItem,
			itemName = reminder.useItem and (reminder.itemName or "Hearthstone"),
			startItem = reminder.useItem and (reminder.itemName or "Hearthstone"),
			startItemId = reminder.itemId,
		})
	end

	for index, item in ipairs(items) do
		offset = layoutTrackerRow(tracker, index, item, offset)
	end
	for index = #items + 1, #tracker.rows do
		local row = tracker.rows[index]
		if inCombat and (row.markButton or row.itemButton) then
			row.text:SetText("")
		else
			row:Hide()
		end
	end
	if not frozen then
		tracker:SetHeight(offset + TRACKER_PADDING - TRACKER_ROW_GAP)
		tracker:Show()
	end
end

Tracker.update = updateTracker

function Tracker.isEnabled()
	return trackerEnabled
end

function Tracker.setEnabled(enabled)
	trackerEnabled = enabled and true or false
	Tracker.update()
end

Tracker.getTrackerHeaderZone = getTrackerHeaderZone
Tracker.getQuestTrackerItemButton = getQuestTrackerItemButton
Tracker.isQuestTrackerStatusActive = isQuestTrackerStatusActive
Tracker.trackerEntryComesBefore = trackerEntryComesBefore
Tracker.putArrowTargetFirst = putArrowTargetFirst
Tracker.collectOtherQuestItems = collectOtherQuestItems
Tracker.buildLaterQuestsItem = buildLaterQuestsItem
Tracker.getTrackerWaypointHint = getTrackerWaypointHint
Tracker.formatTimeLeft = formatTimeLeft
Tracker.formatTimerText = formatTimerText
Tracker.createTrackerMarkButton = createTrackerMarkButton
Tracker.buildMarkTargetMacro = buildMarkTargetMacro
Tracker.createTrackerItemButton = createTrackerItemButton
Tracker.getTrackerRow = getTrackerRow
Tracker.createTracker = createTracker
