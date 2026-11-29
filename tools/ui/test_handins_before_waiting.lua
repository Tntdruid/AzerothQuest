-- In Ashenvale at 17 the Darkshore step's last quest, The Tower of Althalaxx (level 18), was above the lead, and the
-- arrow went to it; A Lost Master, ready for Volcor in Darkshore, was never handed in. Quests ready to hand in
-- elsewhere come before a quest of the step above the lead.
unpack = unpack or table.unpack
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.state.db = {questLevelLead = 3, completedQuests = {[986] = true, [967] = true}, completedOnceQuests = {},
	skippedQuests = {}, guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
addon:FinalizeGuides()
addon.state.activeGuide = addon.guides.kalimdor
addon.state.activeGuideId = "kalimdor"
UnitLevel = function() return 17 end
UnitRace = function() return "NightElf", "NightElf" end
UnitClass = function() return "Druid", "DRUID" end
GetRealZoneText = function() return "Ashenvale" end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.35, 0.49 end
GetCurrentMapContinent = function() return 1 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Ashenvale" end
local log = {
	{"A Lost Master", 993, "Find Volcor in Darkshore and give him the Enchanted Moonstalker Cloak.", true},
	{"The Tower of Althalaxx", 970, "Glowing Soul Gem: 0/1", nil},
}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(i) return log[i][1], 20, nil, 0, nil, nil, log[i][4] and 1 or nil, nil, log[i][2] end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function(_, i) return log[i][3], "item", log[i][4] or false end
-- Everything else of the guide is done.
for _, guide in pairs(addon.guides) do
	for _, guideStep in ipairs(guide.steps) do
		for _, task in ipairs(guideStep.tasks or {}) do
			for _, questId in ipairs(type(task) == "table" and (task.questIds or {task.questId}) or {}) do
				if questId ~= 993 and questId ~= 970 then addon.state.db.completedQuests[questId] = true end
			end
		end
	end
end
addon.QuestState.invalidateFrameCache()
local step
for _, guideStep in ipairs(addon.guides.kalimdor.steps) do
	if guideStep.zone == "Darkshore: Auberdine to Ashenvale" then step = guideStep end
end
local entries = addon.Waypoints.collectActionableWaypoints(step)
assert(#entries >= 1, "somewhere to go")
for _, entry in ipairs(entries) do
	assert(entry.status == "turnin" and entry.waypoint.text == "Volcor", "Volcor first, not " .. tostring(entry.waypoint.text))
end
print("PASS: quests ready to hand in elsewhere come before the step's quest above the lead")
