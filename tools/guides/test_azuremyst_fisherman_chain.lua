local root = assert(arg[1], "addon root required")

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.guides = {kalimdor = {steps = {}}, eastern_kingdoms = {steps = {}}}
assert(loadfile(root .. "/Guides/StartingZones.lua"))()
assert(loadfile(root .. "/Guides/StarterZones.lua"))()
assert(loadfile(root .. "/Guides/BloodmystIsle.lua"))()

local handoffZones = {
	eastern_kingdoms = {"Tirisfal Glades / Eversong Woods: Horde handoff"},
	kalimdor = {"Teldrassil / Azuremyst Isle", "Durotar / Mulgore: Horde handoff"},
}
for guideId, zones in pairs(handoffZones) do
	for _, zoneName in ipairs(zones) do
		local handoffStep
		for _, step in ipairs(addon.guides[guideId].steps) do
			if step.zone == zoneName then
				handoffStep = step
				break
			end
		end
		assert(handoffStep and handoffStep.autoAdvance, zoneName .. " should auto-advance to the next route")
	end
end

-- Goldshire and Kharanos are real quest steps, gated per race so each race can finish them.
local goldshireStep
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	if step.zone == "Elwynn Forest / Dun Morogh" then goldshireStep = step end
end
assert(goldshireStep and not goldshireStep.autoAdvance and #goldshireStep.questIds > 40,
	"Elwynn Forest / Dun Morogh should hold the Goldshire and Kharanos quests")
local raceZones = {Human = "Elwynn Forest", Dwarf = "Dun Morogh"}
for _, task in ipairs(goldshireStep.tasks) do
	if type(task) == "table" then
		local zone = (task.pickupWaypoint or task.turninWaypoint).mapZone
		local race = task.races and task.races[1]
		assert(race and (raceZones[race] == zone or zone == "Stormwind City" or zone == "Ironforge"),
			("%s must be gated to the race that starts in its zone"):format(task.text))
	end
end

local tasksByQuestId = {}
local stepByQuestId = {}
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId then
				tasksByQuestId[task.questId] = task
				stepByQuestId[task.questId] = step
			end
		end
	end
end

local missingFisherman = assert(tasksByQuestId[10428], "The Missing Fisherman should be in the guide")
local cryForHelp = assert(tasksByQuestId[9528], "A Cry For Help should route to Cowlen")
local allThatRemains = assert(tasksByQuestId[9527], "All That Remains should follow The Missing Fisherman")
local murlocs = assert(tasksByQuestId[9562], "Murlocs... Why Here? Why Now? should be in the guide")
local chieftain = assert(tasksByQuestId[9573], "Chieftain Oomooroo should be in the guide")
assert(missingFisherman.pickupWaypoint.text == "Dulvi", "The Missing Fisherman should start at Dulvi")
assert(missingFisherman.turninWaypoint.text == "Cowlen", "The Missing Fisherman should turn in to Cowlen")
assert(cryForHelp.objectiveWaypoint.text == "Cowlen", "A Cry For Help should route the escort to Cowlen")
assert(allThatRemains.prerequisiteQuestIds[1] == 10428,
	"All That Remains should require The Missing Fisherman")
assert(allThatRemains.objectiveWaypoint.text == "Raving Owlbeasts",
	"All That Remains should route to the family remains objective")
assert(stepByQuestId[10428] == stepByQuestId[9528] and stepByQuestId[9528] == stepByQuestId[9527],
	"the linked Azuremyst quests should remain in one route step")
assert(murlocs.objectiveWaypoint.x == 33.8 and murlocs.objectiveWaypoint.y == 25.7,
	"Murlocs... Why Here? Why Now? should route to the Siltfin and Stillpine Grain camp")
assert(chieftain.prerequisiteQuestIds[1] == 9562
	and chieftain.pickupWaypoint.text == "Stillpine the Younger"
	and chieftain.turninWaypoint.text == "Stillpine the Younger"
	and #chieftain.objectiveWaypoints == 2
	and chieftain.objectiveWaypoints[1].objectiveText == "Chieftain Oomooroo"
	and chieftain.objectiveWaypoints[2].objectiveText == "Crazed Wildkin",
	"Chieftain Oomooroo should follow Murlocs and track both cave objectives in order")

local searchStillpine = assert(tasksByQuestId[9565], "Search Stillpine Hold should be in the guide")
local bloodCrystals = assert(tasksByQuestId[9566], "Blood Crystals should be in the guide")
local gurfsDignity = assert(tasksByQuestId[9564], "Gurf's Dignity should be in the guide")
local kurken = assert(tasksByQuestId[9570], "The Kurken is Lurkin' should be in the guide")
local kurkenHide = assert(tasksByQuestId[9571], "The Kurken's Hide should be in the guide")
local warnYourPeople = assert(tasksByQuestId[9622], "Warn Your People should be in the guide")
local elekksAreSeriousBusiness = assert(tasksByQuestId[9625], "Elekks Are Serious Business should be in the guide")
assert(elekksAreSeriousBusiness.prerequisiteQuestIds[1] == 9623
	and elekksAreSeriousBusiness.pickupWaypoint.mapZone == "The Exodar"
	and elekksAreSeriousBusiness.pickupWaypoint.text == "Torallius the Pack Handler"
	and elekksAreSeriousBusiness.turninWaypoint.mapZone == "Bloodmyst Isle"
	and elekksAreSeriousBusiness.turninWaypoint.text == "Vorkhan the Elekk Herder",
	"Elekks Are Serious Business should route from Torallius to Vorkhan after Coming of Age")
-- The server unlocks it after either quest (both point to it with NextQuestID, ExclusiveGroup 0).
assert(not searchStillpine.prerequisiteQuestIds and searchStillpine.prerequisiteQuestAnyIds[1] == 9559
	and searchStillpine.prerequisiteQuestAnyIds[2] == 9560,
	"Search Stillpine Hold should unlock after Stillpine Hold or Beasts of the Apocalypse!")
assert(searchStillpine.objectiveWaypoint.x == 50.58 and searchStillpine.objectiveWaypoint.y == 11.57,
	"Search Stillpine Hold should route to the Blood Crystal")
assert(bloodCrystals.prerequisiteQuestIds[1] == 9565 and bloodCrystals.turninWaypoint.text == "High Chief Stillpine",
	"Blood Crystals should follow Search Stillpine Hold and turn in to High Chief Stillpine")
assert(gurfsDignity.prerequisiteQuestIds == nil
	and gurfsDignity.startItemId == 23850
	and gurfsDignity.pickupWaypoint.text == "Murgurgula"
	and gurfsDignity.turninWaypoint.text == "Gurf"
	and gurfsDignity.navigateToTurnin,
	"Gurf's Dignity should be tracked as an item-start quest from Murgurgula to Gurf")
assert(stepByQuestId[9565] == stepByQuestId[9566],
	"the Stillpine quest chain should remain in one route step")
assert(kurken.prerequisiteQuestIds[1] == 9565 and kurken.objectiveWaypoint.text == "The Kurken",
	"The Kurken is Lurkin' should follow Search Stillpine Hold and route to the Kurken")
assert(kurkenHide.prerequisiteQuestIds[1] == 9570 and kurkenHide.turninWaypoint.text == "Moordo",
	"The Kurken's Hide should follow The Kurken is Lurkin' and turn in to Moordo")
assert(warnYourPeople.prerequisiteQuestIds[1] == 9570
	and warnYourPeople.pickupWaypoint.text == "High Chief Stillpine"
	and warnYourPeople.turninWaypoint.text == "Exarch Menelaous"
	and warnYourPeople.navigateToTurnin,
	"Warn Your People should follow The Kurken is Lurkin' and turn in to Exarch Menelaous")
assert(stepByQuestId[9570] == stepByQuestId[9571] and stepByQuestId[9565] == stepByQuestId[9570],
	"the Stillpine and Kurken quest chains should remain in one route step")

print("PASS: Azuremyst quest chains and the Elekks Are Serious Business handoff")