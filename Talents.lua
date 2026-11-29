local addon = AzerothQuest
if not addon then return end

local aqTalents = {}
addon.aqTalents = aqTalents

-- Talent name -> {tree, index}. The layout never changes for a character, so the
-- first complete scan is reused.
local talentLocations

local function getTalentLocations()
	if talentLocations then
		return talentLocations
	end
	if not GetNumTalentTabs or not GetNumTalents or not GetTalentInfo then
		return nil
	end
	local locations = {}
	local found = false
	for tree = 1, GetNumTalentTabs() do
		for index = 1, GetNumTalents(tree) do
			local name = GetTalentInfo(tree, index)
			if name then
				locations[name] = {tree = tree, index = index}
				found = true
			end
		end
	end
	if found then
		talentLocations = locations
	end
	return found and locations or nil
end

function aqTalents.GetAvailableBuilds()
	local _, classToken = UnitClass("player")
	return classToken and addon.TalentBuilds and addon.TalentBuilds[classToken] or {}
end

local function findBuild(title)
	for _, build in ipairs(aqTalents.GetAvailableBuilds()) do
		if build.title == title then
			return build
		end
	end
end

function aqTalents.GetSelectedBuildTitle()
	local characterDatabase = addon.db and addon.db.char
	local selectedTitle = characterDatabase and characterDatabase.talentBuild
	if selectedTitle and findBuild(selectedTitle) then
		return selectedTitle
	end
	local builds = aqTalents.GetAvailableBuilds()
	return builds[1] and builds[1].title
end

function aqTalents.SetSelectedBuildTitle(title)
	if not findBuild(title) then
		return false
	end
	local characterDatabase = addon.db and addon.db.char
	if not characterDatabase then
		return false
	end
	characterDatabase.talentBuild = title
	return true
end

function aqTalents.GetHelperText()
	local unspentTalentPoints = GetUnspentTalentPoints and GetUnspentTalentPoints() or 0
	if unspentTalentPoints <= 0 then
		return nil
	end

	local selectedTitle = aqTalents.GetSelectedBuildTitle()
	local build = selectedTitle and findBuild(selectedTitle)
	if not build then
		return nil
	end

	local header = ("|cff9fc7ff%s • %s|r"):format(UnitClass("player") or "Talents", build.title)
	local locations = getTalentLocations()
	if not locations or not GetTalentTabInfo then
		return header .. "\nTalent data is unavailable."
	end

	-- Recommend the first planned point the character can spend right now; this also
	-- keeps the hint useful when points were spent outside the build.
	for _, point in ipairs(build.talents) do
		local talentName, plannedRank = point[1], point[2]
		local location = locations[talentName]
		if not location then
			return header .. "\nUnknown talent in build: " .. talentName
		end
		local _, _, tier, _, rank, maxRank, _, meetsPrerequisite = GetTalentInfo(location.tree, location.index)
		local _, _, pointsSpent = GetTalentTabInfo(location.tree)
		if rank and rank < plannedRank and rank < maxRank
			and (pointsSpent or 0) >= ((tier or 1) - 1) * 5
			and meetsPrerequisite ~= false then
			return ("%s\nSpend next point: %s (%d/%d)"):format(header, talentName, rank + 1, maxRank)
		end
	end

	return header .. "\nLevel-80 build reached."
end

-- At level 10, with its first talent point, the player picks a leveling build: one per talent tree, in a popup
-- like the gear advisor's. The choice is kept per character (talentBuild); "Later" asks again next session, and
-- the options panel can change it any time. Until a build is chosen, the first one (the class's usual leveling
-- tree) stands.
local CHOICE_LEVEL = 10
local choiceFrame
local askedThisSession = false

local function buildTree(build)
	local locations = getTalentLocations()
	local first = build.talents[1] and locations and locations[build.talents[1][1]]
	return first and first.tree
end

function aqTalents.ShouldOfferChoice(newLevel)
	local characterDatabase = addon.db and addon.db.char
	local level = newLevel or UnitLevel and UnitLevel("player") or 0
	return characterDatabase ~= nil and not characterDatabase.talentBuild and not askedThisSession
		and level >= CHOICE_LEVEL and #aqTalents.GetAvailableBuilds() > 1
end

local function choose(build)
	aqTalents.SetSelectedBuildTitle(build.title)
	if choiceFrame then
		choiceFrame:Hide()
	end
	addon:Print(("Talents: %s. The tracker shows where each point goes; change it in the options."):format(build.title))
	if addon.Tracker and addon.Tracker.update then
		addon.Tracker.update()
	end
end

local function createChoiceFrame()
	local frame = CreateFrame("Frame", "AzerothQuestTalentChoice", UIParent)
	frame:SetWidth(300)
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:SetPoint("TOP", UIParent, "TOP", 0, -140)
	frame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = {left = 4, right = 4, top = 4, bottom = 4},
	})
	frame:SetBackdropColor(0.05, 0.07, 0.1, 0.95)
	frame:SetBackdropBorderColor(0.4, 0.82, 0.45, 1)
	frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -12)
	frame.title:SetText("Choose your leveling talents")
	frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.text:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -6)
	frame.text:SetWidth(272)
	frame.text:SetJustifyH("LEFT")
	frame.text:SetText("The tracker then shows where each talent point goes, up to level 80.")
	frame.close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
	frame.close:SetScript("OnClick", function() frame:Hide() end)
	frame.buttons = {}
	frame.later = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.later:SetWidth(90)
	frame.later:SetHeight(22)
	frame.later:SetText("Later")
	frame.later:SetScript("OnClick", function() frame:Hide() end)
	return frame
end

function aqTalents.ShowChoice()
	local builds = aqTalents.GetAvailableBuilds()
	if #builds < 2 or not CreateFrame then
		return false
	end
	askedThisSession = true
	choiceFrame = choiceFrame or createChoiceFrame()
	local previous = choiceFrame.text
	for index, build in ipairs(builds) do
		local button = choiceFrame.buttons[index]
		if not button then
			button = CreateFrame("Button", nil, choiceFrame, "UIPanelButtonTemplate")
			button:SetWidth(240)
			button:SetHeight(26)
			button.icon = button:CreateTexture(nil, "OVERLAY")
			button.icon:SetWidth(20)
			button.icon:SetHeight(20)
			button.icon:SetPoint("LEFT", button, "LEFT", 4, 0)
			choiceFrame.buttons[index] = button
		end
		button:ClearAllPoints()
		button:SetPoint("TOP", previous, "BOTTOM", 0, -10)
		if index == 1 then
			button:SetPoint("LEFT", choiceFrame, "LEFT", 30, 0)
		end
		button:SetText(build.title:gsub(" Leveling$", "") .. (index == 1 and " (default)" or ""))
		local tree = buildTree(build)
		local _, icon = tree and GetTalentTabInfo and GetTalentTabInfo(tree)
		button.icon:SetTexture(icon)
		button:SetScript("OnClick", function() choose(build) end)
		button:Show()
		previous = button
	end
	for index = #builds + 1, #choiceFrame.buttons do
		choiceFrame.buttons[index]:Hide()
	end
	choiceFrame.later:ClearAllPoints()
	choiceFrame.later:SetPoint("TOP", previous, "BOTTOM", 0, -10)
	choiceFrame:SetHeight(70 + #builds * 36 + 34)
	choiceFrame:Show()
	return true
end

-- `newLevel`: the level PLAYER_LEVEL_UP brings, as UnitLevel still has the old one when it fires.
function aqTalents.OfferChoice(newLevel)
	if aqTalents.ShouldOfferChoice(newLevel) then
		return aqTalents.ShowChoice()
	end
	return false
end
