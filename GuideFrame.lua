local addon = AzerothQuest
if not addon then return end
local state = addon.state
local AceGUI = LibStub("AceGUI-3.0")
local getQuestTaskState = addon.QuestState.getQuestTaskState
local isQuestSkipped = addon.QuestState.isQuestSkipped
local canToggleTaskSkip = addon.Steps.canToggleTaskSkip
local findCurrentStep = addon.Steps.findCurrentStep
local findRaceAvailableStepIndex = addon.Steps.findRaceAvailableStepIndex
local getStepTasks = addon.Steps.getStepTasks
local getStepText = addon.Steps.getStepText
local getVisibleRouteWaypoints = addon.Steps.getVisibleRouteWaypoints
local loadActiveGuide = addon.Steps.loadActiveGuide
local saveCurrentStep = addon.Steps.saveCurrentStep
local getTaskWaypoint = addon.Waypoints.getTaskWaypoint
local withPurpose = addon.Waypoints.withPurpose
local updateTracker = addon.Tracker.update

-- The guide window (current step, its quests, notes and route) and the guide selector.
local GuideFrame = {}
addon.GuideFrame = GuideFrame

local frame
local guideSelector

local function getProgressText()
	local total = #state.activeGuide.steps
	local ratio = total > 0 and state.currentStep / total or 0
	local filled = math.floor(ratio * 10 + 0.5)
	-- A bar character is "||": a single "|" starts an escape sequence, and the bar showed as "|r|||||r".
	local bar = "|cff67d391" .. string.rep("||", filled) .. "|r"
		.. "|cff56616d" .. string.rep("||", 10 - filled) .. "|r"
	return ("PROGRESS  %d%%  %s"):format(math.floor(ratio * 100), bar)
end

-- Flat, dark theme matching the tracker and navigation box, instead of the
-- default AceGUI/Blizzard window and button skin. Buttons are skinned the
-- same way MyAutoVendor does it: tint the Normal/Pushed/Highlight/Disabled
-- textures directly rather than layering a separate backdrop frame on top,
-- since that's simpler and doesn't fight with AceGUI's own layout passes.
local function skinPanel(panel, alpha)
	if not panel or panel.aqSkinned then
		return
	end
	panel.aqSkinned = true
	panel:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
		insets = {left = 1, right = 1, top = 1, bottom = 1},
	})
	panel:SetBackdropColor(0.04, 0.05, 0.07, alpha or 0.94)
	panel:SetBackdropBorderColor(0.2, 0.28, 0.33, 1)
end

local function skinButton(widget, r, g, b)
	local btn = widget and widget.frame
	if not btn then
		return
	end
	btn:SetNormalTexture("Interface\\Buttons\\WHITE8X8")
	btn:SetPushedTexture("Interface\\Buttons\\WHITE8X8")
	btn:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
	btn:SetDisabledTexture("Interface\\Buttons\\WHITE8X8")

	local function apply()
		local disabled = btn:IsEnabled() == false
		if btn:GetNormalTexture() then
			btn:GetNormalTexture():SetVertexColor(r * 0.22, g * 0.22, b * 0.22, 0.9)
		end
		if btn:GetPushedTexture() then
			btn:GetPushedTexture():SetVertexColor(r * 0.35, g * 0.35, b * 0.35, 1)
		end
		if btn:GetHighlightTexture() then
			btn:GetHighlightTexture():SetVertexColor(r, g, b, 0.35)
		end
		if btn:GetDisabledTexture() then
			btn:GetDisabledTexture():SetVertexColor(r * 0.2, g * 0.2, b * 0.2, 0.5)
		end
		if widget.text then
			widget.text:SetTextColor(r, g, b, disabled and 0.5 or 1)
		end
	end

	apply()
	-- AceGUI recycles Button widgets between updateFrame() calls, and can
	-- call SetDisabled at any point after this - re-apply whenever it does,
	-- rather than trusting IsEnabled() at creation time.
	if not btn.aqDisableHooked then
		btn.aqDisableHooked = true
		hooksecurefunc(widget, "SetDisabled", apply)
	end
end

local function updateFrame()
	if not frame then
		return
	end
	local step = findCurrentStep()
	if not step then
		frame.scroll:ReleaseChildren()
		frame.text = AceGUI:Create("Label")
		frame.text:SetFullWidth(true)
		frame.text:SetText("No guide step available.")
		frame.scroll:AddChild(frame.text)
		frame.scroll:DoLayout()
		return
	end
	frame:SetTitle(state.activeGuide.title)
	frame.zone:SetText(step.factionNotice and step.zone
		or ((step.zone or "Eastern Kingdoms") .. "  (" .. (step.minLevel or 1) .. "-" .. (step.maxLevel or 80) .. ")"))
	frame.stepMeta:SetText(step.factionNotice and "ZONE NOTICE"
		or ("Step %d / %d"):format(state.currentStep, #state.activeGuide.steps))
	frame.scroll:ReleaseChildren()
	local stepLevelLocked = step.minLevel and (UnitLevel("player") or 1) < step.minLevel
	if not step.factionNotice then
		local stepHeading = AceGUI:Create("Label")
		stepHeading:SetFullWidth(true)
		stepHeading:SetColor(stepLevelLocked and 0.65 or 1, stepLevelLocked and 0.68 or 0.82, stepLevelLocked and 0.72 or 0.25)
		stepHeading:SetText(("Level %s-%s%s"):format(
			step.minLevel or "1",
			step.maxLevel or "80",
			stepLevelLocked and "   LOCKED" or ""
		))
		frame.scroll:AddChild(stepHeading)
	end
	if stepLevelLocked then
		local levelHint = AceGUI:Create("Label")
		levelHint:SetFullWidth(true)
		levelHint:SetColor(0.68, 0.72, 0.78)
		levelHint:SetText(("Unlocks at level %d."):format(step.minLevel))
		frame.scroll:AddChild(levelHint)
	end

	frame.text = AceGUI:Create("Label")
	frame.text:SetText(getStepText(step))
	frame.text:SetFullWidth(true)
	frame.text:SetColor(0.92, 0.93, 0.95)
	frame.scroll:AddChild(frame.text)

	local questTasks, notes = getStepTasks(step)
	if #questTasks > 0 then
		local heading = AceGUI:Create("Label")
		heading:SetFullWidth(true)
		heading:SetColor(1, 0.82, 0.25)
		heading:SetText(("Quests (%d)"):format(#questTasks))
		frame.scroll:AddChild(heading)
		for _, task in ipairs(questTasks) do
			local status, objectives = getQuestTaskState(task)
			if stepLevelLocked and status == "pickup" then
				status = "locked"
			end
			local statusText = {
				locked = "LOCKED",
				pickup = "PICK UP",
				active = "IN PROGRESS",
				turnin = "TURN IN",
				done = "DONE",
				skipped = "SKIPPED",
			}
			local statusColor = {
				locked = {0.55, 0.58, 0.62},
				pickup = {0.68, 0.82, 1},
				active = {0.92, 0.94, 0.97},
				turnin = {1, 0.78, 0.3},
				done = {0.42, 0.82, 0.55},
				skipped = {0.58, 0.62, 0.68},
			}
			local details = {statusText[status]}
			if status == "pickup" and task.pickupHint then
				details[1] = "LOOT ITEM"
				table.insert(details, task.pickupHint)
			end
			local notice = task.notice or (status == "done" and task.noticeAfterComplete)
			if notice then
				table.insert(details, notice)
			end
			for _, objective in ipairs(objectives) do
				table.insert(details, objective)
			end
			local waypoint = withPurpose(getTaskWaypoint(task, status, objectives), status, task)
			local taskLabel = AceGUI:Create("Label")
			local questIds = task.questIds or (task.questId and {task.questId}) or {}
			local taskSkipped = #questIds > 0
			for _, questId in ipairs(questIds) do
				if not isQuestSkipped(questId) then
					taskSkipped = false
					break
				end
			end
			local canToggleSkip = canToggleTaskSkip(task, status, taskSkipped)
			taskLabel:SetRelativeWidth((waypoint or canToggleSkip) and 0.5 or 1)
			taskLabel:SetColor(unpack(statusColor[status]))
			taskLabel:SetText(("|cffd9d9d9•|r %s\n  %s"):format(task.text, table.concat(details, "\n  ")))
			frame.scroll:AddChild(taskLabel)
			if waypoint then
				local actionButton = AceGUI:Create("Button")
				actionButton:SetRelativeWidth(canToggleSkip and 0.25 or 0.32)
				local actionText = status == "turnin" and "Turn in"
					or status == "active" and "Navigate"
					or task.pickupHint and "Locate item"
					or "Pick up"
				actionButton:SetText(actionText)
				actionButton:SetCallback("OnClick", function()
					addon:SetWaypoint(waypoint, nil, task.questIds or (task.questId and {task.questId}))
				end)
				frame.scroll:AddChild(actionButton)
				actionButton:SetDisabled(false)
				local actionColor = status == "turnin" and {1, 0.82, 0.35} or {0.4, 0.82, 0.57}
				skinButton(actionButton, unpack(actionColor))
			end
			if canToggleSkip then
				local skipButton = AceGUI:Create("Button")
				skipButton:SetRelativeWidth(waypoint and 0.25 or 0.32)
				skipButton:SetText(taskSkipped and "Restore" or "Skip")
				skipButton:SetCallback("OnClick", function()
					local shouldSkip = not taskSkipped
					for _, questId in ipairs(questIds) do
						if shouldSkip then
							state.db.skippedQuests[questId] = true
						else
							state.db.skippedQuests[questId] = nil
						end
					end
					addon:RefreshGuide()
				end)
				frame.scroll:AddChild(skipButton)
				skipButton:SetDisabled(false)
				if taskSkipped then
					skinButton(skipButton, 0.4, 0.82, 0.57)
				else
					skinButton(skipButton, 0.55, 0.58, 0.62)
				end
			end
		end
	end
	if #notes > 0 then
		local heading = AceGUI:Create("Label")
		heading:SetFullWidth(true)
		heading:SetColor(1, 0.82, 0.25)
		heading:SetText("GUIDE NOTES")
		frame.scroll:AddChild(heading)
		for _, note in ipairs(notes) do
			local noteLabel = AceGUI:Create("Label")
			noteLabel:SetFullWidth(true)
			noteLabel:SetColor(0.86, 0.9, 0.94)
			noteLabel:SetText("  >  " .. note)
			frame.scroll:AddChild(noteLabel)
		end
	end

	local routeWaypoints = getVisibleRouteWaypoints(step)
	if #routeWaypoints > 0 then
		local heading = AceGUI:Create("Label")
		heading:SetFullWidth(true)
		heading:SetColor(1, 0.82, 0.25)
		heading:SetText(("ROUTE (%d)"):format(#routeWaypoints))
		frame.scroll:AddChild(heading)
		for _, waypoint in ipairs(routeWaypoints) do
			if type(waypoint) == "table" then
				local locationLabel = AceGUI:Create("Label")
				locationLabel:SetRelativeWidth(0.68)
				locationLabel:SetText(("%s\n%s  %.1f, %.1f"):format(
					waypoint.text,
					waypoint.mapZone,
					waypoint.x,
					waypoint.y
				))
				locationLabel:SetColor(0.86, 0.9, 0.94)
				frame.scroll:AddChild(locationLabel)

				local selectedWaypoint = waypoint
				local waypointButton = AceGUI:Create("Button")
				waypointButton:SetRelativeWidth(0.32)
				waypointButton:SetText("Navigate")
				waypointButton:SetCallback("OnClick", function()
					addon:SetWaypoint(selectedWaypoint)
				end)
				frame.scroll:AddChild(waypointButton)
				waypointButton:SetDisabled(false)
				skinButton(waypointButton, 0.4, 0.82, 0.57)
			else
				local routeLabel = AceGUI:Create("Label")
				routeLabel:SetFullWidth(true)
				routeLabel:SetColor(0.86, 0.9, 0.94)
				routeLabel:SetText("  >  " .. waypoint)
				frame.scroll:AddChild(routeLabel)
			end
		end
	end

	frame.scroll:DoLayout()
	frame.progress:SetText(getProgressText())
	frame.progress:SetColor(0.86, 0.9, 0.94)
	frame.navPrevious:SetDisabled(step.factionNotice or not findRaceAvailableStepIndex(state.currentStep - 1, -1))
	frame.navNext:SetDisabled(step.factionNotice or not findRaceAvailableStepIndex(state.currentStep + 1, 1) or stepLevelLocked)
	frame:DoLayout()
	updateTracker()
end

local function createFrame()
	if frame then
		return
	end
	frame = AceGUI:Create("Window")
	frame:SetStatusTable(state.db.window)
	frame:SetLayout("Flow")
	frame:SetCallback("OnClose", function(window)
		AceGUI:Release(window)
		frame = nil
	end)
	if frame.frame then
		skinPanel(frame.frame, 0.95)
	end
	if frame.titletext then
		frame.titletext:SetTextColor(1, 0.82, 0.35)
	end

	frame.zone = AceGUI:Create("Label")
	frame.zone:SetFullWidth(true)
	frame.zone:SetColor(0.88, 0.88, 0.88)
	frame:AddChild(frame.zone)

	frame.navPrevious = AceGUI:Create("Button")
	frame.navPrevious:SetRelativeWidth(0.16)
	frame.navPrevious:SetText("<")
	frame.navPrevious:SetCallback("OnClick", function()
		local previousStep = findRaceAvailableStepIndex(state.currentStep - 1, -1)
		if previousStep then
			state.currentStep = previousStep
			saveCurrentStep()
			updateFrame()
		end
	end)
	frame:AddChild(frame.navPrevious)
	skinButton(frame.navPrevious, 0.55, 0.6, 0.66)

	frame.stepMeta = AceGUI:Create("Label")
	frame.stepMeta:SetRelativeWidth(0.48)
	frame.stepMeta:SetColor(0.86, 0.86, 0.86)
	frame:AddChild(frame.stepMeta)

	frame.navNext = AceGUI:Create("Button")
	frame.navNext:SetRelativeWidth(0.16)
	frame.navNext:SetText(">")
	frame.navNext:SetCallback("OnClick", function()
		local nextStep = findRaceAvailableStepIndex(state.currentStep + 1, 1)
		if nextStep then
			state.currentStep = nextStep
			saveCurrentStep()
			updateFrame()
		end
	end)
	frame:AddChild(frame.navNext)
	skinButton(frame.navNext, 0.55, 0.6, 0.66)

	frame.scroll = AceGUI:Create("ScrollFrame")
	frame.scroll:SetLayout("Flow")
	frame.scroll:SetFullWidth(true)
	frame.scroll:SetHeight(270)
	frame:AddChild(frame.scroll)

	frame.progress = AceGUI:Create("Label")
	frame.progress:SetFullWidth(true)
	frame:AddChild(frame.progress)

end

local function showGuide(guideId, startIndex, selectedRace)
	if guideId and guideId ~= "" then
		if not addon.guides or not addon.guides[guideId] then
			addon:Print(("Unknown guide '%s'. Use /aq guides to select a guide."):format(guideId))
			return
		end
		saveCurrentStep()
		state.db.guideId = guideId
		if startIndex then
			state.db.guideSteps[guideId] = startIndex
			state.db.guideRaces[guideId] = selectedRace
		else
			state.db.guideRaces[guideId] = nil
		end
	end
	if not loadActiveGuide() then
		addon:Print("No guide is loaded. Use /aq guides to list available guides.")
		return
	end
	createFrame()
	frame:Show()
	updateFrame()
end

local function createGuideSelector()
	if guideSelector then
		return guideSelector
	end
	guideSelector = CreateFrame("Frame", "AzerothQuestGuideSelector", UIParent)
	guideSelector:SetSize(390, 390)
	guideSelector:SetPoint("CENTER")
	guideSelector:SetFrameStrata("DIALOG")
	guideSelector:SetMovable(true)
	guideSelector:EnableMouse(true)
	guideSelector:RegisterForDrag("LeftButton")
	guideSelector:SetScript("OnDragStart", guideSelector.StartMoving)
	guideSelector:SetScript("OnDragStop", guideSelector.StopMovingOrSizing)
	guideSelector:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
		insets = {left = 1, right = 1, top = 1, bottom = 1},
	})
	guideSelector:SetBackdropColor(0.04, 0.05, 0.07, 0.96)
	guideSelector:SetBackdropBorderColor(0.2, 0.28, 0.33, 1)

	local header = guideSelector:CreateTexture(nil, "ARTWORK")
	header:SetPoint("TOPLEFT", 1, -1)
	header:SetPoint("TOPRIGHT", -1, -1)
	header:SetHeight(32)
	header:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Title-Background")

	local title = guideSelector:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	title:SetPoint("TOP", 0, -6)
	title:SetText("Select a guide")

	local close = CreateFrame("Button", nil, guideSelector, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -3, -3)

	local description = guideSelector:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	description:SetPoint("TOPLEFT", 16, -48)
	description:SetText("Choose a leveling route to continue.")
	description:SetTextColor(0.72, 0.77, 0.82)

	local scroll = CreateFrame("ScrollFrame", "AzerothQuestGuideSelectorScroll", guideSelector, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 16, -72)
	scroll:SetPoint("BOTTOMRIGHT", -34, 16)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(326, 1)
	scroll:SetScrollChild(content)
	guideSelector.content = content
	guideSelector.rows = {}
	guideSelector.emptyText = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	guideSelector.emptyText:SetPoint("TOPLEFT", 8, -12)
	guideSelector.emptyText:SetText("No guides are loaded.")
	guideSelector.emptyText:SetTextColor(0.72, 0.77, 0.82)
	guideSelector.emptyText:Hide()
	return guideSelector
end

local raceLabels = {
	BloodElf = "Blood Elf",
	NightElf = "Night Elf",
	Scourge = "Undead",
}

local function getStartRouteLabel(step)
	local labels = {}
	for _, race in ipairs(step.races) do
		table.insert(labels, raceLabels[race] or race)
	end
	return table.concat(labels, " / ")
end

local function showGuideSelector()
	local selector = createGuideSelector()
	local _, playerRace = UnitRace("player")
	local playerFaction = addon.RACE_FACTIONS[playerRace]
	local guideIds = addon:GetGuideIds()
	local entries = {}
	for _, guideId in ipairs(guideIds) do
		local guide = addon.guides[guideId]
		local guideRoutes = {}
		for stepIndex, step in ipairs(guide.steps) do
			local routeFaction = step.races and addon.RACE_FACTIONS[step.races[1]]
			if step.selectableStart and routeFaction == playerFaction then
				table.insert(guideRoutes, {
					guideId = guideId,
					isStartRoute = true,
					race = step.races[1],
					title = getStartRouteLabel(step),
					step = step,
					stepIndex = stepIndex,
				})
			end
		end
		table.sort(guideRoutes, function(left, right)
			return left.title:lower() < right.title:lower()
		end)
		if #guideRoutes == 0 then
			table.insert(entries, {guideId = guideId})
		else
			table.insert(entries, {guideId = guideId})
			for _, route in ipairs(guideRoutes) do
				table.insert(entries, route)
			end
		end
	end
	if #guideIds == 0 then
		selector.emptyText:Show()
	else
		selector.emptyText:Hide()
	end
	for index, entry in ipairs(entries) do
		local row = selector.rows[index]
		if not row then
			row = CreateFrame("Button", nil, selector.content)
			row:SetSize(326, 38)
			row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
			row.background = row:CreateTexture(nil, "BACKGROUND")
			row.background:SetAllPoints()
			row.background:SetTexture("Interface\\Buttons\\WHITE8X8")
			row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			row.title:SetPoint("TOPLEFT", 12, -5)
			row.title:SetPoint("RIGHT", -68, 0)
			row.title:SetJustifyH("LEFT")
			row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			row.meta:SetPoint("BOTTOMLEFT", row.title, "BOTTOMLEFT", 0, -12)
			row.selected = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			row.selected:SetPoint("RIGHT", -10, 0)
			row.selected:SetText("ACTIVE")
			row.selected:SetTextColor(0.4, 0.85, 0.58)
			selector.rows[index] = row
		end
		local guideId = entry.guideId
		local guide = addon.guides[guideId]
		local isActive = guideId == state.activeGuideId and not entry.isStartRoute
		if entry.isStartRoute and guideId == state.activeGuideId then
			local selectedRace = state.db.guideRaces[guideId]
			if not selectedRace then
				local _, playerRace = UnitRace("player")
				selectedRace = playerRace
			end
			for _, race in ipairs(entry.step.races) do
				if race == selectedRace then
					isActive = true
					break
				end
			end
		end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -((index - 1) * 40))
		row.title:ClearAllPoints()
		row.title:SetPoint("TOPLEFT", entry.isStartRoute and 24 or 12, -5)
		row.title:SetPoint("RIGHT", -68, 0)
		if entry.isStartRoute then
			row.title:SetText(entry.title)
			row.meta:SetText(("%s  |  Level %d-%d"):format(
				entry.step.zone, entry.step.minLevel, entry.step.maxLevel))
		else
			row.title:SetText(guide.title or guideId)
			row.meta:SetText(("%s  |  %d steps"):format(guideId, #guide.steps))
		end
		row.background:SetVertexColor(0.1, 0.12, 0.14,
			entry.isStartRoute and 0.38 or index % 2 == 0 and 0.8 or 0.55)
		row.title:SetTextColor(isActive and 0.55 or 1, isActive and 0.9 or 1, isActive and 0.68 or 1)
		if isActive then
			row.selected:Show()
		else
			row.selected:Hide()
		end
		local selectedEntry = entry
		row:SetScript("OnClick", function()
			if selectedEntry.isStartRoute then
				showGuide(selectedEntry.guideId, selectedEntry.stepIndex, selectedEntry.race)
			else
				showGuide(selectedEntry.guideId)
			end
			selector:Hide()
		end)
		row:Show()
	end
	for index = #entries + 1, #selector.rows do
		selector.rows[index]:Hide()
	end
	selector.content:SetHeight(math.max(1, #entries * 40))
	selector:Show()
	selector:Raise()
end

GuideFrame.update = updateFrame

function GuideFrame.isShown()
	return frame ~= nil and frame:IsShown()
end

function GuideFrame.refreshIfShown()
	if frame and frame:IsShown() then
		updateFrame()
	end
end

GuideFrame.skinPanel = skinPanel
GuideFrame.skinButton = skinButton
GuideFrame.createFrame = createFrame
GuideFrame.showGuide = showGuide
GuideFrame.showGuideSelector = showGuideSelector
