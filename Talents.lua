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
