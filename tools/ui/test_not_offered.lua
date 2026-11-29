-- Argent Officer Pureheart offered only the Scourgestone quests, not Argent Dawn Commission, and the arrow kept
-- pointing at him. A guide quest to pick up that its giver's window does not list cannot be taken: it is skipped.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 3, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
addon:FinalizeGuides()
addon.state.activeGuide = addon.guides.eastern_kingdoms
addon.state.activeGuideId = "eastern_kingdoms"
addon.RefreshGuide = function() end
local printed = {}
addon.Print = function(_, text) printed[#printed + 1] = text end
local level = 50
UnitLevel = function() return level end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitName = function(unit) return unit == "npc" and "Argent Officer Pureheart" or "Tnthunter" end
GetNumQuestLogEntries = function() return 0 end
GetQuestLogTitle = function() return nil end
GetGossipActiveQuests = function() end
local offered = {"Corruptor's Scourgestones", 55, false, "Invader's Scourgestones", 55, false,
	"Minion's Scourgestones", 55, false}
GetGossipAvailableQuests = function() return unpack(offered) end
addon.QuestState.invalidateFrameCache()

-- Offered: nothing happens.
table.insert(offered, "Argent Dawn Commission")
addon:OnGossipShow()
assert(not addon.state.db.skippedQuests[5401], "offered, so not skipped")
-- Too low for the server's minimum level: the server may only be hiding it.
offered = {"Minion's Scourgestones", 55, false}
level = 49
addon:OnGossipShow()
assert(not addon.state.db.skippedQuests[5401], "below the server's level 50: not skipped")
-- Level enough and not listed: skipped, and said so.
level = 50
addon:OnGossipShow()
assert(addon.state.db.skippedQuests[5401], "not offered: skipped")
assert(printed[1] and printed[1]:find("Argent Officer Pureheart does not offer Argent Dawn Commission", 1, true),
	tostring(printed[1]))
-- Another giver's window leaves it alone.
addon.state.db.skippedQuests[5401] = nil
UnitName = function(unit) return unit == "npc" and "Someone Else" or "Tnthunter" end
addon:OnGossipShow()
assert(not addon.state.db.skippedQuests[5401], "only its own giver counts")
-- A quest outgrown (above its MaxLevel) says so instead: Witherbark Cruelty stops at 49.
UnitName = function(unit) return unit == "npc" and "Gryphon Master Talonaxe" or "Tnthunter" end
GetItemInfo = function() return "x" end
level = 51
offered = {}
printed = {}
local function outgrownNotes()
	local count = 0
	for _, line in ipairs(printed) do
		if line:find("Witherbark Cruelty is for levels up to 49: at 51 you have outgrown it", 1, true) then count = count + 1 end
	end
	return count
end
addon:OnGossipShow()
assert(outgrownNotes() == 1, "the outgrown quest says why")
assert(not addon.state.db.skippedQuests[900051], "outgrown, not skipped")
addon:OnGossipShow()
assert(outgrownNotes() == 1, "said once")
-- A quest whose prerequisite was handed in this session is not skipped: the giver's window may still be the old one.
UnitName = function(unit) return unit == "npc" and "Argent Officer Pureheart" or "Tnthunter" end
addon.state.db.skippedQuests[5401] = nil
level = 50
offered = {"Minion's Scourgestones", 55, false}
local commission
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 5401 then commission = task end
	end
end
commission.prerequisiteQuestIds = {123456}
addon.QuestState.noteHandedInThisSession(123456)
addon.state.db.completedQuests[123456] = true
addon:OnGossipShow()
assert(not addon.state.db.skippedQuests[5401], "its prerequisite just handed in: not skipped")
commission.prerequisiteQuestIds = nil
-- And a skipped quest that is in the log is no longer skipped.
addon.state.db.skippedQuests[5401] = true
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "Argent Dawn Commission", 55, nil, 0, nil, nil, nil, nil, 5401 end
addon.QuestState.invalidateFrameCache()
addon.QuestState.trackQuestLogChanges()
assert(not addon.state.db.skippedQuests[5401], "in the log: not skipped")
print("PASS: a guide quest its giver does not offer is skipped")
