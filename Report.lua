local addon = AzerothQuest
if not addon then return end

local state = addon.state
local AceGUI = LibStub("AceGUI-3.0")
local Report = {}
addon.Report = Report

-- /aq report: what a bug report needs, as text to copy. A screenshot of the arrow showed where it pointed but
-- not the quest, the step, the exact position or why: the report has the character, guide step, position, the
-- arrow's reasoning (as /aq arrow), and the quest log with every objective's progress.
local function buildLines()
	local lines = {}
	local function add(line)
		-- Without chat colours: /aq arrow marks its pick "|cff67d391>|r", which would be copied as is.
		lines[#lines + 1] = (line:gsub("|c%x%x%x%x%x%x%x%x(.-)|r", "%1"))
	end
	local version = GetAddOnMetadata and GetAddOnMetadata("AzerothQuest", "Version")
	add(("AzerothQuest report %s, version %s"):format(date and date("%Y-%m-%d %H:%M") or "?", version or "?"))

	local race = UnitRace and select(2, UnitRace("player"))
	local class = UnitClass and select(2, UnitClass("player"))
	local faction = UnitFactionGroup and UnitFactionGroup("player")
	add(("Character: %s %s %s, level %d"):format(faction or "?", race or "?", class or "?",
		UnitLevel and UnitLevel("player") or 0))

	local step = state.activeGuide and state.activeGuide.steps[state.currentStep]
	add(("Guide: %s, step %d of %d: %s (levels %s-%s)%s"):format(state.activeGuideId or "none",
		state.currentStep or 0, state.activeGuide and #state.activeGuide.steps or 0,
		step and step.zone or "?", step and tostring(step.minLevel) or "?", step and tostring(step.maxLevel) or "?",
		step and step.returnStep and ", return step" or ""))

	local zone = GetRealZoneText and GetRealZoneText()
	-- On a map the client adds (Northshire Valley), the zone the guide uses too: "Northshire Valley (Elwynn Forest)".
	local guideZone = addon.Steps.getCurrentZoneName and addon.Steps.getCurrentZoneName()
	if zone and guideZone and guideZone ~= zone then
		zone = ("%s (%s)"):format(zone, guideZone)
	end
	local subzone = GetSubZoneText and GetSubZoneText()
	local _, _, x, y = addon.Waypoints.getPlayerZonePosition()
	add(("Position: %s%s, %s"):format(zone or "?", (subzone and subzone ~= "") and (" / " .. subzone) or "",
		x and ("%.2f, %.2f"):format(x, y) or "unreadable"))
	add(("Hearthstone: %s"):format(GetBindLocation and GetBindLocation() or "?"))
	local db = state.db or {}
	add(("Settings: quest level lead %s, auto waypoint %s, auto-accept %s"):format(
		tostring(addon.QUEST_LEVEL_LEAD), tostring(db.autoWaypoint), tostring(db.autoAcceptQuests)))
	if addon.InstanceArrow and addon.InstanceArrow.describeServer then
		add("mod-coordinates: " .. addon.InstanceArrow.describeServer())
	end

	addon.Waypoints.describeArrow(add)

	add("Quest log:")
	local entries = GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
	local listed = 0
	for index = 1, entries do
		local title, level, _, _, isHeader, _, isComplete, _, questId = GetQuestLogTitle(index)
		if title and not isHeader then
			listed = listed + 1
			add(("  %s (%s), level %s%s"):format(title, tostring(questId or "?"), tostring(level or "?"),
				(isComplete == 1 or isComplete == true) and ", complete" or (isComplete == -1 and ", failed" or "")))
			for objective = 1, (GetNumQuestLeaderBoards and GetNumQuestLeaderBoards(index) or 0) do
				local text, _, done = GetQuestLogLeaderBoard(objective, index)
				if text and text ~= "" then
					add(("    - %s%s"):format(text, done and " (done)" or ""))
				end
			end
		end
	end
	if listed == 0 then
		add("  (empty)")
	end
	return lines
end

local window
local function showReport()
	local text = table.concat(buildLines(), "\n")
	-- Kept in SavedVariables too (WTF\Account\...\SavedVariables\AzerothQuest.lua), in case copying fails.
	if state.db then
		state.db.lastReport = text
	end
	if not window then
		window = AceGUI:Create("Window")
		window:SetTitle("AzerothQuest report: press Ctrl+C to copy")
		window:SetLayout("Fill")
		window:SetWidth(620)
		window:SetHeight(420)
		window:SetCallback("OnClose", function(widget)
			AceGUI:Release(widget)
			window = nil
		end)
		local box = AceGUI:Create("MultiLineEditBox")
		box:SetLabel("Copy this and paste it to whoever fixes the guide.")
		box:DisableButton(true)
		window:AddChild(box)
		window.box = box
	end
	window.box:SetText(text)
	window.box.editBox:SetFocus()
	window.box.editBox:HighlightText()
	window:Show()
end

Report.buildLines = buildLines

function addon:ShowReport()
	showReport()
end
