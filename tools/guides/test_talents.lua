local scriptPath = debug.getinfo(1, "S").source:sub(2)
local scriptDirectory = scriptPath:match("^(.*)[/\\]") or "."
local root = arg[1] or scriptDirectory .. "/../.."
local reference = dofile(root .. "/tools/talents/talent_reference.lua")

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.db = {char = {}}
assert(loadfile(root .. "/TalentBuilds.lua"))()
local talentsChunk = assert(loadfile(root .. "/Talents.lua"))

local CLASS_NAMES = {
	WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
	DEATHKNIGHT = "Death Knight", SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}
local LEVEL_80_TALENT_POINTS = 71

-- Fake talent API backed by the real 3.3.5a trees in talent_reference.lua.
local trees, ranks, unspent
local function rankOf(name)
	return ranks[name] or 0
end
local function pointsInTree(tree)
	local total = 0
	for _, talent in ipairs(trees[tree].talents) do
		total = total + rankOf(talent.name)
	end
	return total
end
GetUnspentTalentPoints = function() return unspent end
GetNumTalentTabs = function() return #trees end
GetNumTalents = function(tree) return #trees[tree].talents end
GetTalentTabInfo = function(tree) return trees[tree].name, nil, pointsInTree(tree) end
GetTalentInfo = function(tree, index)
	local talent = trees[tree] and trees[tree].talents[index]
	if not talent then return nil end
	local meetsPrerequisite = not talent.prereq or rankOf(talent.prereq) >= talent.prereqRank
	return talent.name, nil, talent.tier, 1, rankOf(talent.name), talent.maxRank, false, meetsPrerequisite
end
UnitLevel = function() return 80 end

local classCount = 0
for classToken, classTrees in pairs(reference) do
	classCount = classCount + 1
	trees, ranks, unspent = classTrees, {}, 0
	UnitClass = function() return CLASS_NAMES[classToken], classToken end
	addon.db.char = {}
	talentsChunk()
	local talents = addon.aqTalents

	local builds = talents.GetAvailableBuilds()
	assert(#builds == 3, classToken .. " should have a leveling build for each tree")
	for buildIndex, build in ipairs(builds) do
	ranks, unspent = {}, 0
	addon.db.char = {}
	assert(buildIndex > 1 or talents.GetSelectedBuildTitle() == build.title, classToken .. " build should be selected by default")
	assert(talents.SetSelectedBuildTitle(build.title), classToken .. " build should be selectable")
	assert(addon.db.char.talentBuild == build.title, "selected build should be saved per character")
	assert(not talents.SetSelectedBuildTitle("Unknown Build"), "unknown builds must not be selectable")
	assert(talents.GetHelperText() == nil, "no hint should show without unspent points")

	-- Expand the build into single points and spend them one at a time, as the helper suggests.
	local expectedPoints = {}
	local plannedRanks = {}
	for _, entry in ipairs(build.talents) do
		local name, rank = entry[1], entry[2]
		assert(rank > (plannedRanks[name] or 0), ("%s %s: ranks must only increase"):format(classToken, name))
		for nextRank = (plannedRanks[name] or 0) + 1, rank do
			expectedPoints[#expectedPoints + 1] = {name = name, rank = nextRank}
		end
		plannedRanks[name] = rank
	end
	assert(#expectedPoints == LEVEL_80_TALENT_POINTS,
		("%s build spends %d points, expected %d"):format(classToken, #expectedPoints, LEVEL_80_TALENT_POINTS))

	unspent = 1
	for pointIndex, expected in ipairs(expectedPoints) do
		local hint = talents.GetHelperText()
		local suggestedName, suggestedRank = hint:match("Spend next point: (.-) %((%d+)/%d+%)")
		assert(suggestedName == expected.name and tonumber(suggestedRank) == expected.rank,
			("%s point %d: build wants %s (%d), helper suggested: %s"):format(
				classToken, pointIndex, expected.name, expected.rank, hint))
		ranks[expected.name] = expected.rank
	end
	local finished = talents.GetHelperText()
	assert(finished:find(CLASS_NAMES[classToken] .. " • " .. build.title, 1, true), "hint should name class and build")
	assert(finished:find("Level-80 build reached.", 1, true), classToken .. " should finish its build")
	end
end
assert(classCount == 10, "the talent reference should cover all 10 classes")

print("PASS: leveling talent builds for all classes follow the 3.3.5a talent trees")
