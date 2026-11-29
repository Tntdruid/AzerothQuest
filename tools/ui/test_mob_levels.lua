-- Mob levels learned in play: hostile mobs the player targets are kept by where they stood, and a quest whose
-- objective lies among mobs seen two or more levels above it waits for theirs. The server data put several camps
-- too low (Terrordale, Gor'tesh's camp, the termites' Scourge camp).
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon.db = {global = {}}
addon.state.db = {questLevelLead = 3, completedQuests = {}, completedOnceQuests = {}, skippedQuests = {},
	guideRaces = {}, guideSteps = {}, knownFlightPaths = {}}
-- Standing at the Tablet of the Seven (Burning Steppes 54.12, 40.76), targeting level 56 mobs five times.
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Burning Steppes" end
GetRealZoneText = function() return "Burning Steppes" end
GetPlayerMapPosition = function() return 0.5412, 0.4076 end
UnitExists = function() return true end
UnitIsPlayer = function() return false end
UnitCanAttack = function() return true end
UnitClassification = function() return "normal" end
UnitPlayerControlled = function() return false end
CheckInteractDistance = function() return true end
UnitLevel = function(unit) return unit == "target" and 56 or 50 end
for _ = 1, 5 do addon.LearnedSpots.recordMob("target") end
assert(addon.LearnedSpots.mobLevelNear({mapZone = "Burning Steppes", x = 54.12, y = 40.76}) == 56, "learned there")
assert(not addon.LearnedSpots.mobLevelNear({mapZone = "Burning Steppes", x = 20, y = 20}), "nothing seen elsewhere")
-- A friendly or elite target is not counted.
UnitCanAttack = function() return false end
addon.LearnedSpots.recordMob("target")
addon:FinalizeGuides()
local tablet
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 4296 then tablet = task end
	end
end
assert(tablet.learnedFightLevel == 56 and tablet.minLevel == 53,
	"Tablet of the Seven (level 50) waits for the level 56 mobs seen there: " .. tostring(tablet.minLevel))
print("PASS: mob levels seen in play raise the quests among them")
