local addon = AzerothQuest
if not addon then return end
local state = addon.state
local getQuestTaskState = addon.QuestState.getQuestTaskState
local isQuestSkipped = addon.QuestState.isQuestSkipped
local taskIsPlayerRaceAvailable = addon.QuestState.taskIsPlayerRaceAvailable
local findRaceAvailableStepIndex = addon.Steps.findRaceAvailableStepIndex
local saveCurrentStep = addon.Steps.saveCurrentStep
local stepIsRaceAvailable = addon.Steps.stepIsRaceAvailable
local showGuide = addon.GuideFrame.showGuide
local showGuideSelector = addon.GuideFrame.showGuideSelector
local Tracker = addon.Tracker
local updateTracker = Tracker.update
local updateFrame = addon.GuideFrame.update

-- The Interface Options panel and the /aq slash commands.
local Options = {}
addon.Options = Options

local optionsPanel

function addon:ListGuides()
	local guideIds = self:GetGuideIds()
	if #guideIds == 0 then
		self:Print("No guides are loaded.")
		return
	end
	self:Print("Available guides:")
	for _, guideId in ipairs(guideIds) do
		self:Print(("%s - %s"):format(guideId, self.guides[guideId].title))
	end
end

-- Guide tasks in the active guide matching a quest ID or (part of) a quest name. Returns the
-- single match, or nil after printing why there is none.
local function findCommandQuestTask(query, usage)
	query = (query or ""):match("^%s*(.-)%s*$")
	if query == "" then
		addon:Print(usage)
		return nil
	end
	if not state.activeGuide then
		addon:Print("No guide is loaded. Use /aq guides to list available guides.")
		return nil
	end

	local questId = tonumber(query)
	local candidates, exactMatches, seenTasks = {}, {}, {}
	for _, step in ipairs(state.activeGuide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if stepIsRaceAvailable(step) and type(task) == "table"
				and taskIsPlayerRaceAvailable(task) then
				local questIds = task.questIds or (task.questId and {task.questId}) or {}
				local taskKey = table.concat(questIds, ",")
				if #questIds > 0 and not seenTasks[taskKey] then
					local taskName = (task.text or ""):lower():gsub("%s*%(%d+%)%s*$", "")
					local matches = false
					if questId then
						for _, id in ipairs(questIds) do
							if id == questId then
								matches = true
								break
							end
						end
					else
						matches = taskName:find(query, 1, true) ~= nil
					end
					if matches then
						seenTasks[taskKey] = true
						local candidate = {task = task, questIds = questIds, exact = taskName == query}
						table.insert(candidates, candidate)
						if candidate.exact then
							table.insert(exactMatches, candidate)
						end
					end
				end
			end
		end
	end
	if #exactMatches > 0 then
		candidates = exactMatches
	end
	if #candidates == 0 then
		addon:Print(("No quest matching '%s' in the current guide."):format(query))
		return nil
	elseif #candidates > 1 then
		local matches = {}
		for _, candidate in ipairs(candidates) do
			table.insert(matches, ("%s [%s]"):format(candidate.task.text, table.concat(candidate.questIds, ", ")))
		end
		addon:Print(("Quest name '%s' is ambiguous. Use an ID: %s"):format(query, table.concat(matches, "; ")))
		return nil
	end
	return candidates[1]
end

-- /aq quest: what the guide knows about a quest and why it shows the status it does.
local function showQuestStatus(query)
	local candidate = findCommandQuestTask(query, "Usage: /aq quest <quest name or ID>")
	if not candidate then
		return
	end
	local task = candidate.task
	local yes = function(value) return value and "|cff67d391yes|r" or "|cffb0b0b0no|r" end
	addon:Print(("%s: %s%s"):format(task.text, getQuestTaskState(task),
		task.optional and " (optional)" or task.breadcrumb and " (breadcrumb)" or ""))
	for _, questId in ipairs(candidate.questIds) do
		local known = addon.QuestState.describeQuest(questId)
		addon:Print(("  %d - in quest log: %s, server completed list: %s, recorded turn-in: %s, skipped: %s"):format(
			questId, yes(known.inQuestLog),
			known.serverListReceived and yes(known.serverCompleted) or "|cffff6060not received yet|r",
			yes(known.recordedTurnIn or known.completedOnce), yes(known.skipped)))
	end
	local waiting = {}
	for _, questId in ipairs(task.prerequisiteQuestIds or {}) do
		if not addon.QuestState.isQuestCompleted(questId) then
			waiting[#waiting + 1] = tostring(questId)
		end
	end
	if #waiting > 0 then
		addon:Print("  Waiting for: " .. table.concat(waiting, ", "))
	end
	local level = UnitLevel("player") or 1
	if task.minLevel and level < task.minLevel then
		local questLevel = addon.QUEST_LEVELS and addon.QUEST_LEVELS[candidate.questIds[1]]
		addon:Print(("  Unlocks at level %d (you are %d)%s"):format(task.minLevel, level,
			questLevel and (": a level %d quest opens %d levels early"):format(questLevel, addon.QUEST_LEVEL_LEAD) or ""))
	end
end

-- /aq chain: the series a quest belongs to; without a quest, the one the arrow goes to.
local function showQuestChain(query)
	if not addon.QuestChains then
		addon:Print("Restart World of Warcraft to load quest chains: /reload does not load new addon files.")
		return
	end
	local destination = addon.Waypoints.getAutoDestination()
	if (query or ""):match("^%s*$") and destination and destination.questId then
		addon.QuestChains.show(destination.questId)
		return
	end
	local candidate = findCommandQuestTask(query, "Usage: /aq chain <quest name or ID>")
	if candidate then
		addon.QuestChains.show(candidate.questIds[1])
	end
end

local function setQuestSkipFromCommand(query, shouldSkip)
	local candidate = findCommandQuestTask(query,
		("Usage: /aq %s <quest name or ID>"):format(shouldSkip and "skip" or "restore"))
	if not candidate then
		return
	end

	local skippedCount = 0
	for _, id in ipairs(candidate.questIds) do
		if isQuestSkipped(id) then
			skippedCount = skippedCount + 1
		end
	end
	if shouldSkip and getQuestTaskState(candidate.task) == "done" then
		addon:Print(("%s is already completed in-game."):format(candidate.task.text))
		return
	elseif shouldSkip and skippedCount == #candidate.questIds then
		addon:Print(("%s is already skipped."):format(candidate.task.text))
		return
	elseif not shouldSkip and skippedCount == 0 then
		addon:Print(("%s is not skipped."):format(candidate.task.text))
		return
	end

	for _, id in ipairs(candidate.questIds) do
		state.db.skippedQuests[id] = shouldSkip and true or nil
	end
	addon:RefreshGuide()
	addon:Print(("%s %s."):format(shouldSkip and "Skipped" or "Restored", candidate.task.text))
end

local optionsPanel

local function refreshOptionsPanel()
	if not optionsPanel then
		return
	end
	for _, option in ipairs(optionsPanel.options) do
		local value = option.key == "trackerEnabled" and Tracker.isEnabled() or state.db[option.key]
		option.checkbox:SetChecked(value and true or false)
	end
	if addon.aqTalents and addon.aqTalents.GetSelectedBuildTitle then
		UIDropDownMenu_SetSelectedValue(optionsPanel.talentBuildDropdown,
			addon.aqTalents.GetSelectedBuildTitle())
	end
	if optionsPanel.levelLeadSlider then
		optionsPanel.levelLeadSlider:SetValue(state.db.questLevelLead or addon.DEFAULT_QUEST_LEVEL_LEAD)
	end
end

-- How far above the player's level guide quests open (questLevelLead). The guide's steps are worked out
-- from it when it loads, so a change applies after /reload.
local function levelLeadText(lead)
	return ("Guide quests open up to %d level%s above you"):format(lead, lead == 1 and "" or "s")
end

local function createLevelLeadSlider(panel, top)
	local slider = CreateFrame("Slider", "AzerothQuestLevelLeadSlider", panel, "OptionsSliderTemplate")
	slider:SetPoint("TOPLEFT", 20, top)
	slider:SetWidth(240)
	slider:SetMinMaxValues(1, 10)
	slider:SetValueStep(1)
	_G[slider:GetName() .. "Low"]:SetText("1")
	_G[slider:GetName() .. "High"]:SetText("10")
	local note = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	note:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -14)
	note:SetText("Lower is safer, higher gets more quests earlier. Applies after /reload.")
	local reload = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	reload:SetSize(90, 22)
	reload:SetPoint("LEFT", slider, "RIGHT", 24, 0)
	reload:SetText("Reload UI")
	reload:SetScript("OnClick", function() ReloadUI() end)
	slider:SetScript("OnValueChanged", function(self, value)
		local lead = math.floor(value + 0.5)
		_G[self:GetName() .. "Text"]:SetText(levelLeadText(lead))
		if state.db and state.db.questLevelLead ~= lead then
			state.db.questLevelLead = lead
		end
	end)
	return slider
end

function addon:SetGearUpgradeAdvisorEnabled(enabled)
	if not state.db then
		return
	end
	state.db.gearUpgradeAdvisor = enabled and true or false
	if self.GearUpgrades then
		self.GearUpgrades:SetEnabled(state.db.gearUpgradeAdvisor)
	end
	refreshOptionsPanel()
end

function addon:SetGearUpgradePopupEnabled(enabled)
	if not state.db then
		return
	end
	state.db.gearUpgradePopup = enabled and true or false
	if self.GearPopup and not enabled then
		self.GearPopup.hide()
	elseif self.GearUpgrades then
		self.GearUpgrades:Refresh()
	end
	refreshOptionsPanel()
end

local function createOptionsPanel()
	if optionsPanel then
		return
	end
	optionsPanel = CreateFrame("Frame", "AzerothQuestOptionsPanel", InterfaceOptionsFramePanelContainer)
	optionsPanel.name = "AzerothQuest"
	optionsPanel:SetSize(600, 470)
	optionsPanel:SetPoint("TOPLEFT", 16, -16)
	optionsPanel:SetScript("OnShow", refreshOptionsPanel)
	optionsPanel:Hide()

	local title = optionsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("AzerothQuest Options")

	optionsPanel.options = {
		{key = "trackerEnabled", label = "Show quest tracker"},
		{key = "autoWaypoint", label = "Automatically set waypoints"},
		{key = "autoAcceptQuests", label = "Automatically accept guide quests"},
		{key = "autoTurnInQuests", label = "Automatically turn in guide quests (you still pick rewards)"},
		{key = "autoTurnInNoItems", label = "Automatically turn in quests with no rewards"},
		{key = "gearUpgradeAdvisor", label = "Show gear upgrade advisor"},
		{key = "gearUpgradePopup", label = "Pop up a window when a bag item is a gear upgrade"},
		{key = "flightTimerBar", label = "Show a flight timer bar while flying"},
	}
	for index, option in ipairs(optionsPanel.options) do
		local currentOption = option
		local checkbox = CreateFrame("CheckButton", nil, optionsPanel, "UICheckButtonTemplate")
		checkbox:SetPoint("TOPLEFT", 12, -42 - (index - 1) * 31)
		checkbox:SetSize(24, 24)
		checkbox:SetScript("OnClick", function(self)
			if currentOption.key == "trackerEnabled" then
				Tracker.setEnabled(self:GetChecked())
			elseif currentOption.key == "gearUpgradeAdvisor" then
				addon:SetGearUpgradeAdvisorEnabled(self:GetChecked())
			elseif currentOption.key == "gearUpgradePopup" then
				addon:SetGearUpgradePopupEnabled(self:GetChecked())
			else
				state.db[currentOption.key] = self:GetChecked()
				if currentOption.key == "autoWaypoint" then
					addon.Waypoints.resetAutoSignature()
					addon:AutoWaypoint()
				end
			end
			refreshOptionsPanel()
		end)
		local label = optionsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		label:SetPoint("LEFT", checkbox, "RIGHT", 2, 0)
		label:SetText(option.label)
		option.checkbox = checkbox
	end
	local talentBuildLabel = optionsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	talentBuildLabel:SetPoint("TOPLEFT", 16, -303)
	talentBuildLabel:SetText("Leveling talent build")
	optionsPanel.talentBuildDropdown = CreateFrame("Frame", "AzerothQuestTalentBuildDropdown",
		optionsPanel, "UIDropDownMenuTemplate")
	optionsPanel.talentBuildDropdown:SetPoint("TOPLEFT", 4, -315)
	UIDropDownMenu_SetWidth(optionsPanel.talentBuildDropdown, 240)
	UIDropDownMenu_Initialize(optionsPanel.talentBuildDropdown, function(self, level)
		if not addon.aqTalents or not addon.aqTalents.GetAvailableBuilds then
			return
		end
		for _, build in ipairs(addon.aqTalents.GetAvailableBuilds()) do
			local info = UIDropDownMenu_CreateInfo()
			info.text = build.title
			info.value = build.title
			info.checked = addon.aqTalents.GetSelectedBuildTitle() == build.title
			info.func = function()
				addon.aqTalents.SetSelectedBuildTitle(build.title)
				UIDropDownMenu_SetSelectedValue(optionsPanel.talentBuildDropdown, build.title)
				updateTracker()
			end
			UIDropDownMenu_AddButton(info, level)
		end
	end)
	optionsPanel.levelLeadSlider = createLevelLeadSlider(optionsPanel, -371)
	InterfaceOptions_AddCategory(optionsPanel)
end

local function openOptionsPanel()
	InterfaceOptionsFrame_OpenToCategory(optionsPanel.name)
end

function addon:SlashCommand(message)
	local command, argument = (message or ""):match("^(%S+)%s*(.-)$")
	command = (command or ""):lower()
	argument = (argument or ""):lower()
	if command == "skip" then
		setQuestSkipFromCommand(argument, true)
	elseif command == "restore" then
		setQuestSkipFromCommand(argument, false)
	elseif command == "next" and state.activeGuide then
		local nextStep = findRaceAvailableStepIndex(state.currentStep + 1, 1)
		if nextStep then
			state.currentStep = nextStep
			saveCurrentStep()
			updateFrame()
		end
	elseif command == "back" and state.activeGuide then
		local previousStep = findRaceAvailableStepIndex(state.currentStep - 1, -1)
		if previousStep then
			state.currentStep = previousStep
			saveCurrentStep()
			updateFrame()
		end
	elseif command == "reset" then
		state.currentStep = 1
		saveCurrentStep()
		showGuide()
	elseif command == "options" or command == "settings" then
		openOptionsPanel()
	elseif command == "select" or command == "guides" or (command == "guide" and argument == "") then
		showGuideSelector()
	elseif command == "list" then
		self:ListGuides()
	elseif command == "tracker" or command == "track" then
		if argument == "full" or argument == "compact" then
			state.db.trackerFull = argument == "full"
			Tracker.setEnabled(true)
			refreshOptionsPanel()
			self:Print("Tracker view: " .. (state.db.trackerFull and "full detail."
				or "compact (next quest in detail, hover the others)."))
		else
			Tracker.setEnabled(not Tracker.isEnabled())
			refreshOptionsPanel()
			self:Print("On-screen tracker " .. (Tracker.isEnabled() and "enabled." or "disabled."))
		end
	elseif command == "gear" then
		if argument == "popup" then
			self:SetGearUpgradePopupEnabled(state.db.gearUpgradePopup == false)
			self:Print("Gear upgrade popup " .. (state.db.gearUpgradePopup and "enabled." or "disabled."))
			return
		elseif argument == "reset" then
			if self.GearPopup then
				self.GearPopup.resetDeclined()
			end
			self:Print("Skipped gear upgrades will be offered again.")
			return
		end
		if argument == "status" then
			local panelState = self.GearUpgrades and self.GearUpgrades:GetPanelStatus() or "module missing"
			self:Print(("Gear upgrade advisor %s; panel %s."):format(
				state.db.gearUpgradeAdvisor and "enabled" or "disabled", panelState))
			return
		end
		local enabled = argument == "show" or argument == "on" or (argument ~= "hide" and argument ~= "off" and not state.db.gearUpgradeAdvisor)
		self:SetGearUpgradeAdvisorEnabled(enabled)
		local panelState = self.GearUpgrades and self.GearUpgrades:GetPanelStatus() or "module missing"
		self:Print(("Gear upgrade advisor %s; panel %s."):format(
			state.db.gearUpgradeAdvisor and "enabled" or "disabled", panelState))
	elseif command == "autoaccept" then
		state.db.autoAcceptQuests = not state.db.autoAcceptQuests
		refreshOptionsPanel()
		self:Print("Guide quest auto-accept " .. (state.db.autoAcceptQuests and "enabled." or "disabled."))
	elseif command == "turnin" then
		state.db.autoTurnInQuests = not state.db.autoTurnInQuests
		refreshOptionsPanel()
		self:Print("Guide quest auto-turn-in " .. (state.db.autoTurnInQuests and "enabled." or "disabled."))
	elseif command == "autoturnin" then
		state.db.autoTurnInNoItems = not state.db.autoTurnInNoItems
		refreshOptionsPanel()
		self:Print("Item-free quest auto-turn-in " .. (state.db.autoTurnInNoItems and "enabled." or "disabled."))
	elseif command == "quest" then
		showQuestStatus(argument)
	elseif command == "debug" then
		addon.QuestItems.Scan()
		addon:RefreshGuide(true)
		local cached = addon.QuestState.countServerCompleted()
		local saved = 0
		for _ in pairs(state.db.completedQuests) do
			saved = saved + 1
		end
		self:Print(("IsQuestFlaggedCompleted: %s"):format(IsQuestFlaggedCompleted and "yes" or "NO"))
		self:Print(("GetQuestsCompleted: %s, server list size: %d"):format(GetQuestsCompleted and "yes" or "NO", cached))
		self:Print(("Locally recorded turn-ins: %d"):format(saved))
		local questStarterScanDetails = addon.QuestItems.GetScanDetails()
		local questStarterItems = addon.QuestItems.GetLootedQuestStarterItems()
		self:Print(("Quest item scan: %d bag item(s), %d Questie match(es), %d tooltip fallback(s), Questie query: %s"):format(
			questStarterScanDetails.bagItems,
			questStarterScanDetails.questieMatches,
			questStarterScanDetails.tooltipMatches,
			questStarterScanDetails.questieQuery and "ready" or "unavailable"))
		self:Print(("Tracker: %s, guide: %s, quest starter rows: %d"):format(
			Tracker.isEnabled() and "enabled" or "disabled",
			state.activeGuideId or "none",
			#questStarterItems))
		for _, starter in ipairs(questStarterItems) do
			self:Print(("Quest starter: %s (item %d, quest %s)"):format(
				starter.itemName,
				starter.itemId,
				starter.questId and tostring(starter.questId) or "unknown"))
		end
	elseif command == "auto" then
		state.db.autoWaypoint = not state.db.autoWaypoint
		addon.Waypoints.resetAutoSignature()
		refreshOptionsPanel()
		self:Print("Auto waypoint " .. (state.db.autoWaypoint and "enabled." or "disabled."))
		self:AutoWaypoint()
	elseif command == "beam" then
		self:SetWorldMarkerEnabled(not state.db.worldMarker)
		self:Print("Beam of light at the waypoint " .. (state.db.worldMarker and "enabled" or "disabled")
			.. " (needs mod-drawestuff on the server).")
	elseif command == "targets" then
		self:SetQuestTargetsEnabled(not state.db.questTargets)
		self:Print("Beams on quest mobs and objects " .. (state.db.questTargets and "enabled" or "disabled")
			.. " (needs mod-drawestuff on the server).")
	elseif command == "dungeon" then
		if argument == "status" then
			self:ExplainInstanceArrow()
		elseif argument == "next" then
			self:NextInstanceBoss()
		elseif argument == "pins" then
			self:SetInstancePinsEnabled(state.db.instancePins == false)
			self:Print("Boss pins on dungeon maps " .. (state.db.instancePins and "enabled" or "disabled")
				.. " (needs mod-coordinates with dungeon maps on the server, and a client with the map).")
		else
			self:SetInstanceArrowEnabled(state.db.instanceArrow == false)
			self:Print("Arrow to the bosses in dungeons and raids " .. (state.db.instanceArrow and "enabled" or "disabled")
				.. " (needs mod-coordinates on the server).")
		end
	elseif command == "nearest" or command == "near" then
		self:SetNearestWaypoint()
	elseif command == "arrow" then
		self:ExplainArrow()
	elseif command == "chain" then
		showQuestChain(argument)
	elseif command == "flight" then
		self:ExplainFlight()
	elseif command == "share" then
		local shared = self.Group and self.Group.shareMissing() or {}
		self:Print(#shared > 0 and ("Shared with the party: " .. table.concat(shared, ", "))
			or "Nothing to share: everyone in the party has your quests, or you are not in a party.")
	elseif command == "path" then
		if not self.Paths then
			self:Print("Restart World of Warcraft to load paths: /reload does not load new addon files.")
			return
		end
		local action, name = (argument or ""):match("^%s*(%S*)%s*(.-)%s*$")
		if action == "start" then
			self.Paths.start(name)
		elseif action == "stop" then
			self.Paths.stop()
		elseif action == "delete" then
			self.Paths.delete(name)
		else
			self.Paths.list()
			self:Print("/aq path start <name> records the way you walk, /aq path stop saves it, /aq path delete <name>.")
		end
	elseif command == "route" then
		-- The planned route's markers on the world map and the minimap (RouteMap.lua), on or off.
		local enabled = state.db.routeMap == false
		if self.SetRouteMapEnabled then
			self:SetRouteMapEnabled(enabled)
		else
			state.db.routeMap = enabled
		end
		self:Print("Route markers on the maps " .. (enabled and "enabled." or "disabled."))
	elseif command == "learn" then
		state.db.learnedWaypoints = state.db.learnedWaypoints == false
		addon:RefreshGuide()
		self:Print("Waypoints from where you found quest targets " .. (state.db.learnedWaypoints and "enabled." or "disabled."))
	elseif command == "report" then
		if self.ShowReport then
			self:ShowReport()
		else
			self:Print("Restart World of Warcraft to load the report: /reload does not load new addon files.")
		end
	elseif command == "guide" then
		showGuide(argument)
	else
		showGuide()
	end
end

Options.refreshOptionsPanel = refreshOptionsPanel
Options.createOptionsPanel = createOptionsPanel
Options.openOptionsPanel = openOptionsPanel
Options.setQuestSkipFromCommand = setQuestSkipFromCommand
Options.showQuestStatus = showQuestStatus
