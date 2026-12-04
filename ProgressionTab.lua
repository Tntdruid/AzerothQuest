local addon = AzerothQuest
if not addon then return end

-- A Progression tab on the spellbook for mod-individual-progression. The module keeps a character's
-- stage as hidden rewarded quests 66000 + stage (IndividualProgression::GetPlayerProgressionFromQuests),
-- so the client's completed-quest list (QueryQuestsCompleted) tells the stage without a GM command.
-- The tab is a side button like the spellbook's skill line tabs; its panel covers the spell pages
-- without touching the (secure) spell buttons.
local ProgressionTab = {}
addon.ProgressionTab = ProgressionTab

local MARKER_QUEST_BASE = 66000
local LAST_STAGE = 18
local TAB_ICON = "Interface\\Icons\\INV_Misc_Book_11"

-- stage = {name, what reaching it took, what it opens}; 11 (Zul'Aman) is unused by the module.
local STAGES = {
	[0] = {"Start", "", "Molten Core and Onyxia's Lair"},
	{"Molten Core", "Kill Ragnaros in Molten Core", "Onyxia's Lair"},
	{"Onyxia", "Kill Onyxia", "Blackwing Lair"},
	{"Blackwing Lair", "Kill Nefarian in Blackwing Lair", "Zul'Gurub, the AQ war effort and the Scarab Lord chain"},
	{"Gates of Ahn'Qiraj", "Bang the Scarab Gong (Simply Bang a Gong!)", "The gates of Ahn'Qiraj"},
	{"War for Ahn'Qiraj", "Turn in Chaos and Destruction", "The Ahn'Qiraj raids, Field Duty and Cenarion Hold"},
	{"Ahn'Qiraj", "Kill C'Thun", "Naxxramas and the Scourge Invasion"},
	{"Naxxramas", "Kill Kel'Thuzad in Naxxramas", "Into the Breach at the Dark Portal"},
	{"The Dark Portal", "Turn in Into the Breach", "Outland, Karazhan, Gruul's Lair and Magtheridon's Lair"},
	{"Karazhan", "Kill Prince Malchezaar in Karazhan", "Serpentshrine Cavern and Tempest Keep"},
	{"Tempest Keep", "Kill Kael'thas in Tempest Keep", "Hyjal Summit and the Black Temple"},
	nil,
	{"Black Temple", "Kill Illidan in the Black Temple", "The Sunwell Plateau"},
	{"Sunwell Plateau", "Kill Kil'jaeden in the Sunwell Plateau", "Naxxramas, the Eye of Eternity and the Obsidian Sanctum"},
	{"Naxxramas (WotLK)", "Kill Kel'Thuzad", "Ulduar"},
	{"Ulduar", "Kill Yogg-Saron", "Trial of the Crusader"},
	{"Trial of the Crusader", "Kill Anub'arak", "Icecrown Citadel"},
	{"Icecrown Citadel", "Kill the Lich King", "The Ruby Sanctum"},
	{"Ruby Sanctum", "Kill Halion", "Everything: progression is complete"},
}
ProgressionTab.STAGES = STAGES

local tab, panel

-- The highest stage whose marker quest is rewarded; 0 before Molten Core or without the module.
local function getStage()
	local isServerCompleted = addon.QuestState.isServerCompleted
	local stage = 0
	for index = 1, LAST_STAGE do
		if STAGES[index] and isServerCompleted(MARKER_QUEST_BASE + index) then
			stage = index
		end
	end
	return stage
end
ProgressionTab.getStage = getStage

-- The level mod-individual-progression lets the character reach at its stage: 60 before the Dark Portal (stage 8),
-- 70 before the Sunwell is done (stage 13), then the client's own cap. The turn-in reminder said a level 60 at stage
-- 0 had "enough for level 61".
local PRE_TBC, TBC_DONE = 8, 13
-- Whether the character's stage has opened a continent: Outland (3) at the Dark Portal (stage 8), Northrend (4) once
-- the Sunwell is done (stage 13). The tracker suggested Hellfire Peninsula to a level 60 at stage 0.
function ProgressionTab.isContinentOpen(continent)
	if continent == 3 then
		return ProgressionTab.getStage() >= PRE_TBC
	elseif continent == 4 then
		return ProgressionTab.getStage() >= TBC_DONE
	end
	return true
end

function ProgressionTab.getLevelCap()
	local clientCap = GetMaxPlayerLevel and GetMaxPlayerLevel() or 80
	local stage = ProgressionTab.getStage()
	if stage < PRE_TBC then
		return math.min(60, clientCap)
	elseif stage < TBC_DONE then
		return math.min(70, clientCap)
	end
	return clientCap
end

local function nextStage(stage)
	for index = stage + 1, LAST_STAGE do
		if STAGES[index] then
			return index
		end
	end
end
ProgressionTab.nextStage = nextStage

-- The lines shown in the panel: current stage, what is open, the next step, and every stage.
local function statusLines(stage)
	local lines = {}
	local current = STAGES[stage]
	lines[#lines + 1] = ("|cffffd100Stage %d: %s|r"):format(stage, current[1])
	lines[#lines + 1] = "|cffb0b0b0Open to you:|r " .. current[3]
	local nextIndex = nextStage(stage)
	if nextIndex then
		lines[#lines + 1] = ("|cff67d391Next (stage %d):|r %s"):format(nextIndex, STAGES[nextIndex][2])
	end
	lines[#lines + 1] = " "
	for index = 1, LAST_STAGE do
		local entry = STAGES[index]
		if entry then
			local color = index <= stage and "|cff67d391" or (index == nextIndex and "|cffffd100" or "|cff8b9299")
			local mark = index <= stage and "+" or (index == nextIndex and ">" or " ")
			lines[#lines + 1] = ("%s%s %2d  %s|r"):format(color, mark, index, entry[1])
		end
	end
	return lines
end
ProgressionTab.statusLines = statusLines

local function update()
	if panel and panel:IsShown() then
		panel.text:SetText(table.concat(statusLines(getStage()), "\n"))
	end
end
ProgressionTab.update = update

local function openGuide()
	if addon.guides and addon.guides.progression then
		addon.GuideFrame.showGuide("progression")
		addon:RefreshGuide()
	end
end

local function createPanel()
	panel = CreateFrame("Frame", "AzerothQuestProgressionPanel", SpellBookFrame)
	panel:SetPoint("TOPLEFT", SpellBookFrame, "TOPLEFT", 20, -74)
	panel:SetPoint("BOTTOMRIGHT", SpellBookFrame, "BOTTOMRIGHT", -40, 80)
	panel:SetFrameLevel(SpellBookFrame:GetFrameLevel() + 20)
	panel:EnableMouse(true)  -- keeps clicks off the spell buttons underneath
	panel.background = panel:CreateTexture(nil, "BACKGROUND")
	panel.background:SetAllPoints()
	panel.background:SetTexture(0.06, 0.05, 0.03, 0.96)
	panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	panel.title:SetPoint("TOPLEFT", 12, -10)
	panel.title:SetText("Progression")
	panel.text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	panel.text:SetPoint("TOPLEFT", 12, -36)
	panel.text:SetPoint("RIGHT", -12, 0)
	panel.text:SetJustifyH("LEFT")
	panel.text:SetSpacing(2)
	panel.button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	panel.button:SetSize(170, 22)
	panel.button:SetPoint("BOTTOM", 0, 10)
	panel.button:SetText("Open Progression guide")
	panel.button:SetScript("OnClick", openGuide)
	panel:Hide()
end

-- The spell tab that was selected when the panel opened: unchecked while the panel shows, so only the
-- Progression tab is highlighted, and checked again when the panel closes on its own.
local coveredSkillTab

local function uncheckSkillTabs()
	for index = 1, MAX_SKILLLINE_TABS or 8 do
		local skillTab = _G["SpellBookSkillLineTab" .. index]
		if skillTab and skillTab:GetChecked() then
			coveredSkillTab = skillTab
			skillTab:SetChecked(nil)
		end
	end
end

-- Spell page controls that belong to the spell pages, not the panel: hidden while it shows.
local PAGE_CONTROLS = {"ShowAllSpellRanksCheckBox", "SpellBookPrevPageButton", "SpellBookNextPageButton", "SpellBookPageText"}
local hiddenControls = {}

local function hidePageControls()
	for _, name in ipairs(PAGE_CONTROLS) do
		local control = _G[name]
		if control and control:IsShown() then
			hiddenControls[#hiddenControls + 1] = control
			control:Hide()
		end
	end
end

local function restorePageControls()
	for index = #hiddenControls, 1, -1 do
		hiddenControls[index]:Show()
		hiddenControls[index] = nil
	end
end

-- keepSkillTabs: another spell tab was clicked, and Blizzard has already checked it.
local function showPanel(shown, keepSkillTabs)
	if not panel then
		createPanel()
	end
	if shown then
		panel:Show()
		uncheckSkillTabs()
		hidePageControls()
		addon.QuestState.requestCompletedQuests()  -- the marker quests can change without a quest log event
		update()
	else
		panel:Hide()
		restorePageControls()
		if coveredSkillTab and not keepSkillTabs then
			coveredSkillTab:SetChecked(true)
		end
		coveredSkillTab = nil
	end
	tab:SetChecked(shown and true or nil)
end
ProgressionTab.showPanel = showPanel

-- Below the last skill line tab the character has (GetNumSpellTabs).
local function placeTab()
	local count = GetNumSpellTabs and GetNumSpellTabs() or 0
	local anchor = count > 0 and _G["SpellBookSkillLineTab" .. count]
	tab:ClearAllPoints()
	if anchor then
		tab:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -17)
	else
		tab:SetPoint("TOPLEFT", SpellBookFrame, "TOPRIGHT", -32, -65)
	end
end

local function createTab()
	tab = CreateFrame("CheckButton", "AzerothQuestProgressionTab", SpellBookFrame, "SpellBookSkillLineTabTemplate")
	tab:SetNormalTexture(TAB_ICON)
	tab.tooltip = "Progression"
	tab:SetScript("OnClick", function()
		showPanel(not (panel and panel:IsShown()))
	end)
	tab:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Progression")
		GameTooltip:AddLine(("Stage %d: %s"):format(getStage(), STAGES[getStage()][1]), 1, 1, 1)
		GameTooltip:Show()
	end)
	tab:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	tab:Show()
end

-- Built on the first spellbook open; another skill tab or closing the book hides the panel.
function ProgressionTab.attach()
	if tab or not SpellBookFrame then
		return
	end
	createTab()
	placeTab()
	SpellBookFrame:HookScript("OnShow", placeTab)
	SpellBookFrame:HookScript("OnHide", function()
		showPanel(false)
	end)
	if hooksecurefunc and SpellBookSkillLineTab_OnClick then
		hooksecurefunc("SpellBookSkillLineTab_OnClick", function()
			if panel and panel:IsShown() then
				showPanel(false, true)
			end
		end)
	end
end
