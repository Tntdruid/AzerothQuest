local root = assert(arg[1], "addon root required")
unpack = unpack or table.unpack

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
assert(type(addon.guides) == "table", "Core should initialize the guide registry before guide modules load")
local bloodmystSteps
local originalRegisterGuideSection = addon.RegisterGuideSection
addon.RegisterGuideSection = function(_, guideId, steps)
	if guideId == "kalimdor" then bloodmystSteps = steps end
end
assert(loadfile(root .. "/Guides/BloodmystIsle.lua"))()
addon.RegisterGuideSection = originalRegisterGuideSection

local expectedBloodmystQuestIds = {
	9625, 9634, 9624, 9663, 9666, 9668, 9667,
	9648, 9567, 9569, 9594, 9646, 9581, 9620, 9628, 9584, 9585, 9641, 9693, 9694, 9779,
	9696, 9698, 9699, 9548, 9549, 9550, 9557, 9561, 9574, 9576, 9578, 9579, 9580, 9603, 9604,
	9605, 9606, 9629, 9632, 9633, 9642, 9643, 9647, 9649, 10063,
	9700, 9703, 9748, 9746, 9740, 9753, 9756, 9760, 9761, 9759, 9762, 9669, 9670, 9671, 9672,
	9751, 9674, 9682, 9683, 9687, 9688, 9689, 9706, 9711, 9741, 10064, 10065, 10066, 10067,
}
local gatedQuestIds = {}
local bloodmystQuestTasks = {}
for _, step in ipairs(bloodmystSteps or {}) do
	for _, questId in ipairs(step.questIds or {}) do
		gatedQuestIds[questId] = true
	end
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId then bloodmystQuestTasks[task.questId] = task end
	end
end
for _, questId in ipairs(expectedBloodmystQuestIds) do
	assert(gatedQuestIds[questId] and bloodmystQuestTasks[questId],
		("Questie Bloodmyst quest %d should have a task and step gate"):format(questId))
end
assert(bloodmystQuestTasks[9642].optional and bloodmystQuestTasks[9642].completeOnce,
	"More Irradiated Crystal Shards should stay optional and only be tracked once")
assert(not gatedQuestIds[9749] and not gatedQuestIds[9750],
	"obsolete quest variants must not be added to the Bloodmyst route")
assert(bloodmystQuestTasks[9748].prerequisiteQuestIds[1] == 9703,
	"Don't Drink the Water should stay locked until The Cryo-Core is complete")
assert(bloodmystQuestTasks[9746].prerequisiteQuestIds[1] == 9748,
	"Limits of Physical Exhaustion should stay locked until Don't Drink the Water is complete")
assert(bloodmystQuestTasks[9740].prerequisiteQuestIds[1] == 9746,
	"The Sun Gate should stay locked until Limits of Physical Exhaustion is complete")
assert(bloodmystQuestTasks[9740].pickupWaypoint.x == 55.55
	and bloodmystQuestTasks[9740].pickupWaypoint.y == 55.41,
	"The Sun Gate should route to Vindicator Aesom's verified Blood Watch location")

local kesselChainTasks = {}
for _, step in ipairs(bloodmystSteps or {}) do
	for _, task in ipairs(step.tasks or {}) do
		if task.questId == 9663 or task.questId == 9666 or task.questId == 9668 then
			kesselChainTasks[task.questId] = task
		end
	end
end
for _, questId in ipairs({9663, 9666, 9668}) do
	assert(kesselChainTasks[questId] and kesselChainTasks[questId].waypointPriority,
		("Kessel quest-chain task %d should receive waypoint priority"):format(questId))
end
assert(kesselChainTasks[9666].turninWaypoint.text == "Kessel",
	"Declaration of Power should turn in at Kessel before continuing to Blood Watch")
assert(kesselChainTasks[9668].prerequisiteQuestIds[1] == 9666,
	"Report to Exarch Admetius should remain locked until Declaration of Power is turned in")

local sunhawkChainQuestIds = {9698, 9699, 9700, 9703}
for _, questId in ipairs(sunhawkChainQuestIds) do
	assert(bloodmystQuestTasks[questId].waypointPriority,
		("Sunhawk quest-chain task %d should receive waypoint priority"):format(questId))
end

for _, questId in ipairs({9687, 9688, 9689}) do
	assert(bloodmystQuestTasks[questId].waypointPriority,
		("Bloodmyst dragon quest-chain task %d should have waypoint priority"):format(questId))
end
local expectedMinimumLevels = {
	[9634] = 8,
	[9567] = 13,
	[9569] = 13,
	[9694] = 10,
	[9700] = 14,
	[9703] = 15,
}
local auditedTasks = {}
for _, step in ipairs(bloodmystSteps or {}) do
	for _, task in ipairs(step.tasks or {}) do
		if expectedMinimumLevels[task.questId] then auditedTasks[task.questId] = task end
	end
end
for questId, expectedLevel in pairs(expectedMinimumLevels) do
	assert(auditedTasks[questId] and auditedTasks[questId].minLevel == expectedLevel,
		("Bloodmyst quest %d should require level %d"):format(questId, expectedLevel))
end

local mushroomQuest
for _, step in ipairs(bloodmystSteps or {}) do
	for _, questId in ipairs(step.questIds or {}) do
		if questId == 9648 then
			for _, task in ipairs(step.tasks or {}) do
				if task.questId == questId then mushroomQuest = task end
			end
		end
	end
end
assert(mushroomQuest and #mushroomQuest.objectiveWaypoints == 4,
	"Mac'Aree Mushroom Menagerie should be tracked with all four mushroom objectives")
assert(mushroomQuest.pickupWaypoint.text == "Jessera of Mac'Aree"
	and mushroomQuest.turninWaypoint.text == "Jessera of Mac'Aree",
	"Mac'Aree Mushroom Menagerie should start and turn in with Jessera")

local signsOfTheLegion
for _, step in ipairs(bloodmystSteps or {}) do
	for _, task in ipairs(step.tasks or {}) do
		if task.questId == 9594 then signsOfTheLegion = task end
	end
end
assert(signsOfTheLegion and signsOfTheLegion.startItemId == 23900
	and signsOfTheLegion.startItem == "Tzerak's Armor Plate",
	"Signs of the Legion should use Tzerak's Armor Plate as its quest starter")
assert(signsOfTheLegion.pickupWaypoint.text == "Tzerak"
	and signsOfTheLegion.pickupWaypoint.x == 36.51
	and signsOfTheLegion.pickupWaypoint.y == 71.61,
	"Signs of the Legion should route to Tzerak for its starter item")

local function getUpvalue(fn, targetName)
	for index = 1, 100 do
		local name, value = debug.getupvalue(fn, index)
		if not name then break end
		if name == targetName then return value end
	end
	error("missing upvalue: " .. targetName)
end

local function setUpvalue(fn, targetName, value)
	for index = 1, 100 do
		local name = debug.getupvalue(fn, index)
		if not name then break end
		if name == targetName then
			debug.setupvalue(fn, index, value)
			return
		end
	end
	error("missing upvalue: " .. targetName)
end

local getTaskWaypoint = addon.GuideFrame.update
getTaskWaypoint = getUpvalue(getTaskWaypoint, "getTaskWaypoint")
local audienceWithTheProphet = bloodmystQuestTasks[9698]
local wayToAuberdine = bloodmystQuestTasks[9633]
assert(wayToAuberdine.objectiveWaypoint.mapZone == "Azuremyst Isle"
	and wayToAuberdine.objectiveWaypoint.text == "Valaar's Berth boat to Auberdine"
	and wayToAuberdine.objectiveWaypoint.x == 48.23
	and wayToAuberdine.objectiveWaypoint.y == 55.63,
	"The Way to Auberdine should point to the verified boat dock in Azuremyst Isle")
assert(getTaskWaypoint(wayToAuberdine, "active", {}) == wayToAuberdine.objectiveWaypoint,
	"an active The Way to Auberdine quest should navigate to the boat dock")
assert(audienceWithTheProphet.turninTravelWaypoint.text == "Blood Watch flight master"
	and audienceWithTheProphet.turninTravelWaypoint.x == 57.68
	and audienceWithTheProphet.turninTravelWaypoint.y == 53.88,
	"Audience with the Prophet should route to the Blood Watch flight master from Bloodmyst")
assert(audienceWithTheProphet.turninWaypoint.mapZone == "The Exodar"
	and audienceWithTheProphet.turninWaypoint.x == 32.87
	and audienceWithTheProphet.turninWaypoint.y == 54.5,
	"Prophet Velen's turn-in waypoint should use his verified Exodar location")
assert(bloodmystQuestTasks[9699].pickupWaypoint.mapZone == "The Exodar"
	and bloodmystQuestTasks[9762].pickupWaypoint.mapZone == "The Exodar"
	and bloodmystQuestTasks[9762].turninWaypoint.mapZone == "The Exodar",
	"all Prophet Velen quest waypoints should target The Exodar map")
	assert(bloodmystQuestTasks[9670].turninPriority
		and bloodmystQuestTasks[9670].turninWaypoint.text == "Researcher Cornelius",
		"They're Alive! Maybe... should prioritize its turn-in at Researcher Cornelius")
	for _, waypointEntry in ipairs({
		{9760, "turninWaypoint"},
		{9761, "pickupWaypoint"},
		{9761, "turninWaypoint"},
		{9759, "pickupWaypoint"},
		{10066, "pickupWaypoint"},
		{10066, "turninWaypoint"},
		{10067, "pickupWaypoint"},
		{10067, "turninWaypoint"},
	}) do
		local questTask = bloodmystQuestTasks[waypointEntry[1]]
		local questWaypoint = questTask[waypointEntry[2]]
		assert(questWaypoint and questWaypoint.text == "Vindicator Corin"
			and questWaypoint.mapZone == "Bloodmyst Isle"
			and questWaypoint.x == 30.75 and questWaypoint.y == 46.85,
			("quest %d %s should route to Vindicator Corin at Vindicator's Rest")
				:format(waypointEntry[1], waypointEntry[2]))
	end
	assert(bloodmystQuestTasks[10066].turninPriority
		and bloodmystQuestTasks[10066].turninWaypoint.text == "Vindicator Corin",
		"Oh, the Tangled Webs They Weave should prioritize its turn-in at Vindicator Corin")
	for _, questId in ipairs({9672, 9751}) do
		assert(bloodmystQuestTasks[questId].turninPriority
			and bloodmystQuestTasks[questId].turninWaypoint.text == "Captain Edward Hanes",
			("The Bloodcurse Legacy (%d) should prioritize its turn-in at Captain Edward Hanes"):format(questId))
	end
	assert(bloodmystQuestTasks[9674].turninPriority
		and bloodmystQuestTasks[9674].turninWaypoint.text == "Captain Edward Hanes",
		"The Bloodcursed Naga should prioritize its turn-in at Captain Edward Hanes")
	for _, questId in ipairs({9674, 9682, 9683}) do
		assert(bloodmystQuestTasks[questId].waypointPriority
			and bloodmystQuestTasks[questId].turninPriority
			and bloodmystQuestTasks[questId].turninWaypoint.text == "Captain Edward Hanes",
			("Bloodcurse quest-chain leg %d should prioritize its objective and turn-in"):format(questId))
	end
	assert(bloodmystQuestTasks[9682].prerequisiteQuestIds[1] == 9674
		and bloodmystQuestTasks[9683].prerequisiteQuestIds[1] == 9682,
		"the Bloodcurse Naga chain should remain ordered through Ending the Bloodcurse")
	assert(bloodmystQuestTasks[9751].prerequisiteQuestIds == nil,
		"The Bloodcurse Legacy (9751) has no server PrevQuestID, so the guide must not lock it")
	assert(bloodmystQuestTasks[9751].pickupWaypoint.mapZone == "Azuremyst Isle"
		and bloodmystQuestTasks[9751].pickupWaypoint.text == "Admiral Odesyus",
		"The Bloodcurse Legacy (9751) should point to its server quest giver, Admiral Odesyus")
	assert(bloodmystQuestTasks[9672].supersededByQuestIds[1] == 9751
		and bloodmystQuestTasks[9751].supersededByQuestIds[1] == 9672,
		"completing either Bloodcurse Legacy variant should hide the alternative pickup")
	assert(bloodmystQuestTasks[9672].manualChoice and bloodmystQuestTasks[9751].manualChoice,
		"the player should choose between the mutually exclusive Bloodcurse Legacy variants")
GetRealZoneText = function() return "Bloodmyst Isle" end
assert(getTaskWaypoint(audienceWithTheProphet, "turnin", {}) == audienceWithTheProphet.turninTravelWaypoint,
	"Audience with the Prophet should route to the flight master while in Bloodmyst Isle")
GetRealZoneText = function() return "The Exodar" end
assert(getTaskWaypoint(audienceWithTheProphet, "turnin", {}) == audienceWithTheProphet.turninWaypoint,
	"Audience with the Prophet should route to Prophet Velen after reaching the Exodar")

local collectActionableWaypoints = addon.Waypoints.collectActionableWaypoints
local pickNearestWaypoint = addon.Waypoints.pickNearestWaypoint
setUpvalue(collectActionableWaypoints, "getQuestTaskState", function(task)
	return task.status, {}
end)
GetRealZoneText = function() return "Westfall" end
UnitLevel = function() return 28 end
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.5667, 0.4735 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function(continent)
	if continent == 2 then return "Westfall", "Duskwood" end
end
Astrolabe = {
	ComputeDistance = function(_, continent1, zone1, x1, y1, continent2, zone2, x2, y2)
		if continent1 ~= continent2 then return nil end
		local zoneOffsets = {[1] = 0, [2] = 0.4}
		if zoneOffsets[zone1] == nil or zoneOffsets[zone2] == nil then return nil end
		local dx = x2 + zoneOffsets[zone2] - x1 - zoneOffsets[zone1]
		local dy = y2 - y1
		return math.sqrt(dx * dx + dy * dy)
	end,
}

local schoolhouse = {
	continent = 2,
	mapZone = "Westfall",
	text = "Moonbrook Schoolhouse",
	x = 41.5,
	y = 66.7,
}
local scoutRiell = {
	continent = 2,
	mapZone = "Westfall",
	text = "Scout Riell",
	x = 56.67,
	y = 47.35,
}
local currentStep = {
	pickupFirst = true,
	tasks = {{
		classes = {"WARLOCK"},
		questId = 67,
		status = "active",
		objectiveWaypoint = schoolhouse,
	}},
}
local nearbyStep = {
	tasks = {{questId = 214, status = "turnin", turninWaypoint = scoutRiell}},
}
state.activeGuide = {steps = {currentStep, nearbyStep}}
local waypoints = collectActionableWaypoints(currentStep)
assert(pickNearestWaypoint(waypoints) == scoutRiell,
	"a class-incompatible task must not provide a current-step waypoint")

UnitClass = function() return "Warlock", "WARLOCK" end
waypoints = collectActionableWaypoints(currentStep)
assert(not waypoints[1].pickupFirst, "pickup-first flags should not be forwarded to waypoint selection")
assert(pickNearestWaypoint(waypoints) == scoutRiell,
	"the nearest waypoint should win regardless of quest status")

GetPlayerMapPosition = function() return 0.5, 0.5 end
local closestObjective = {continent = 2, mapZone = "Westfall", text = "Closest objective", x = 50, y = 50}
local nearbyObjective = {continent = 2, mapZone = "Westfall", text = "Nearby objective", x = 50, y = 54}
local chainedTurnin = {continent = 2, mapZone = "Westfall", text = "Chained turn-in", x = 50, y = 58}
local candidates = {
	{waypoint = closestObjective, status = "active"},
	{waypoint = nearbyObjective, status = "active"},
	{waypoint = chainedTurnin, status = "turnin"},
}
assert(pickNearestWaypoint(candidates) == closestObjective,
	"the nearest destination must win even when a farther quest has higher status priority")
assert(pickNearestWaypoint({candidates[3], candidates[2], candidates[1]}) == closestObjective,
	"nearest waypoint selection must not depend on candidate order")
local hubQuestgiverWaypoint = {continent = 2, mapZone = "Westfall", text = "Hub quest giver", x = 50, y = 53}
local outboundChainWaypoint = {continent = 2, mapZone = "Duskwood", text = "Chain objective", x = 72, y = 47}
assert(pickNearestWaypoint({
	{waypoint = outboundChainWaypoint, status = "active", currentStep = true, waypointPriority = true},
	{waypoint = hubQuestgiverWaypoint, status = "pickup"},
}) == hubQuestgiverWaypoint,
	"the nearer quest giver should beat a farther outbound objective")
local sunhawkChainWaypoint = {continent = 2, mapZone = "Westfall", text = "Void Anomalies", x = 50, y = 58}
local unrelatedTurninWaypoint = {continent = 2, mapZone = "Westfall", text = "Tracker Lyceon", x = 50, y = 50}
local localChainWaypoint = {continent = 2, mapZone = "Westfall", text = "Local chain objective", x = 50, y = 58}
assert(pickNearestWaypoint({
	{waypoint = localChainWaypoint, status = "active", currentStep = true, waypointPriority = true},
	{waypoint = hubQuestgiverWaypoint, status = "pickup"},
}) == hubQuestgiverWaypoint,
	"the nearer quest pickup should beat a farther active objective")
assert(pickNearestWaypoint({
	{waypoint = localChainWaypoint, status = "active", waypointPriority = true},
	{waypoint = hubQuestgiverWaypoint, status = "pickup"},
}) == hubQuestgiverWaypoint,
	"distance should decide between nearby-step objectives and local pickups")
assert(pickNearestWaypoint({
	{waypoint = localChainWaypoint, status = "active", waypointPriority = true, pickupFirst = true},
	{waypoint = hubQuestgiverWaypoint, status = "pickup", pickupFirst = true},
}) == hubQuestgiverWaypoint,
	"pickup-first flags should not override the nearest quest")
local priorityChainTurnin = {continent = 2, mapZone = "Westfall", text = "Priority chain turn-in", x = 50, y = 57}
assert(pickNearestWaypoint({
	{waypoint = priorityChainTurnin, status = "turnin", waypointPriority = true},
	{waypoint = hubQuestgiverWaypoint, status = "pickup"},
}) == hubQuestgiverWaypoint,
	"a farther prioritized chain turn-in should not override a nearer pickup")
	local priorityQuestTurnin = {continent = 2, mapZone = "Westfall", text = "Researcher Cornelius", x = 50, y = 57}
		local priorityQuestTurnin = {continent = 2, mapZone = "Westfall", text = "Researcher Cornelius", x = 50, y = 30}
	assert(pickNearestWaypoint({
		{waypoint = priorityQuestTurnin, status = "turnin", currentStep = true, turninPriority = true},
		{waypoint = sunhawkChainWaypoint, status = "active", currentStep = true, waypointPriority = true},
	}) == sunhawkChainWaypoint,
		"a closer active objective should beat a prioritized turn-in")
assert(pickNearestWaypoint({
	{waypoint = unrelatedTurninWaypoint, status = "turnin"},
	{waypoint = sunhawkChainWaypoint, status = "active", currentStep = true},
}) == unrelatedTurninWaypoint,
	"the nearest turn-in should beat a farther active objective")
assert(pickNearestWaypoint({
	{waypoint = unrelatedTurninWaypoint, status = "turnin", currentStep = true},
}) == unrelatedTurninWaypoint,
	"turn-ins should become available when no active objective remains in the current step")
local unrelatedWaypoint = {continent = 2, mapZone = "Westfall", text = "Unrelated quest", x = 50, y = 50}
local questChainWaypoint = {continent = 2, mapZone = "Westfall", text = "Next chain quest", x = 50, y = 58}
assert(pickNearestWaypoint({
	{waypoint = unrelatedWaypoint, status = "active"},
	{waypoint = questChainWaypoint, status = "pickup", waypointPriority = true},
}) == unrelatedWaypoint, "a farther chain priority must not beat the nearest quest")
assert(pickNearestWaypoint({
	{waypoint = unrelatedWaypoint, status = "active"},
}) == unrelatedWaypoint, "the nearest quest remains selectable without a chain candidate")
local crossZoneClosest = {continent = 2, mapZone = "Duskwood", text = "Nearby cross-zone quest", x = 12, y = 50}
local sameZoneFarther = {continent = 2, mapZone = "Westfall", text = "Farther local quest", x = 53, y = 50}
assert(pickNearestWaypoint({
	{waypoint = sameZoneFarther, status = "active"},
	{waypoint = crossZoneClosest, status = "pickup"},
}) == crossZoneClosest, "map-scale distance should select the nearest quest across zones")
local multiObjectiveTask = {objectiveWaypoints = {
	{objectiveText = "Far objective", waypoint = outboundChainWaypoint},
	{objectiveText = "Near objective", waypoint = crossZoneClosest},
}}
assert(getTaskWaypoint(multiObjectiveTask, "active", {"Far objective 0/1", "Near objective 0/1"})
	== crossZoneClosest, "multi-objective quests should choose the nearest objective across zones")
local murkdeepTask = {
	questId = 4740,
	pickupWaypoint = {continent = 1, mapZone = "Darkshore", text = "WANTED: Murkdeep!", x = 37.22, y = 44.22},
}
assert(getTaskWaypoint(murkdeepTask, "active", {}) == murkdeepTask.pickupWaypoint,
	"Murkdeep should keep a valid active waypoint even without an objective route")
local originalAstrolabe = Astrolabe
Astrolabe = nil
assert(pickNearestWaypoint({
	{waypoint = closestObjective, status = "active"},
	{waypoint = nearbyObjective, status = "pickup"},
}) == closestObjective, "same-zone nearest selection should work without optional Astrolabe")
Astrolabe = originalAstrolabe
GetPlayerMapPosition = function() return 0.5667, 0.4735 end

local updateAutoWaypointPosition = addon.Waypoints.updateAutoWaypointPosition
state.db = {autoWaypoint = true}
local autoWaypointCalls = 0
local originalAutoWaypoint = addon.AutoWaypoint
addon.AutoWaypoint = function() autoWaypointCalls = autoWaypointCalls + 1 end
updateAutoWaypointPosition(0.5)
updateAutoWaypointPosition(0.5)
assert(autoWaypointCalls == 1, "auto-waypoint should not recalculate repeatedly without movement")
GetPlayerMapPosition = function() return 0.6, 0.5 end
updateAutoWaypointPosition(0.5)
assert(autoWaypointCalls == 2, "auto-waypoint should recalculate when the player moves to a new map area")
addon.AutoWaypoint = originalAutoWaypoint
GetPlayerMapPosition = function() return 0.5667, 0.4735 end

local autoWaypoint = addon.AutoWaypoint
local originalCollector = getUpvalue(autoWaypoint, "collectActionableWaypoints")
local originalFindCurrentStep = getUpvalue(autoWaypoint, "findCurrentStep")
local originalSetWaypoint = addon.SetWaypoint
local selectedWaypoints = {}
setUpvalue(autoWaypoint, "collectActionableWaypoints", function() return candidates end)
setUpvalue(autoWaypoint, "findCurrentStep", function() return currentStep end)
state.db = {autoWaypoint = true}
addon.SetWaypoint = function(_, waypoint) table.insert(selectedWaypoints, waypoint) end
GetPlayerMapPosition = function() return 0.5, 0.5 end
addon:AutoWaypoint()
GetPlayerMapPosition = function() return 0.5, 0.58 end
addon:AutoWaypoint()
-- The planned route (Route.lua) keeps its first stop while the quests stay the same: the arrow no longer flips
-- between targets as the player moves a little.
assert(selectedWaypoints[1] and selectedWaypoints[1].x == closestObjective.x and selectedWaypoints[1].y == closestObjective.y
	and #selectedWaypoints == 1,
	"auto-waypoint keeps the route's first stop as the player moves without quest-list changes")

local originalTomTomForManualWaypoint = TomTom
local originalPrintForManualWaypoint = addon.Print
TomTom = {AddZWaypoint = function() return {} end}
addon.Print = function() end
local manualWaypoint = {continent = 2, mapZone = "Westfall", text = "Manual destination", x = 60, y = 60}
originalSetWaypoint(addon, manualWaypoint)
local selectedCountBeforeManualMove = #selectedWaypoints
GetPlayerMapPosition = function() return 0.5, 0.5 end
addon:AutoWaypoint()
assert(#selectedWaypoints == selectedCountBeforeManualMove,
	"automatic routing must not replace a manually selected waypoint while it is still far away")
GetPlayerMapPosition = function() return 0.6, 0.6 end
setUpvalue(autoWaypoint, "lastAutoSignature", nil)
addon:AutoWaypoint()
assert(#selectedWaypoints == selectedCountBeforeManualMove + 1,
	"automatic routing should resume after the player reaches the manually selected waypoint")

local originalIsQuestSatisfied = getUpvalue(autoWaypoint, "isQuestSatisfied")
setUpvalue(autoWaypoint, "isQuestSatisfied", function(questId) return questId == 4722 end)
local completedQuestWaypoint = {
	continent = 2,
	mapZone = "Westfall",
	text = "Completed quest destination",
	x = 60,
	y = 60,
}
originalSetWaypoint(addon, completedQuestWaypoint, false, {4722})
local selectedCountBeforeQuestCompletion = #selectedWaypoints
GetPlayerMapPosition = function() return 0.5, 0.5 end
setUpvalue(autoWaypoint, "lastAutoSignature", nil)
addon:AutoWaypoint()
assert(#selectedWaypoints == selectedCountBeforeQuestCompletion + 1
	and selectedWaypoints[#selectedWaypoints].x == closestObjective.x
	and selectedWaypoints[#selectedWaypoints].y == closestObjective.y,
	"automatic routing should replace a manually selected quest waypoint after that quest is completed")
setUpvalue(autoWaypoint, "isQuestSatisfied", originalIsQuestSatisfied)

TomTom = originalTomTomForManualWaypoint
addon.Print = originalPrintForManualWaypoint

local markerExists = true
local waypointSetsAfterAutoClear = 0
local originalTomTom = TomTom
local originalLastAutoSignature = getUpvalue(autoWaypoint, "lastAutoSignature")
TomTom = {WaypointExists = function() return markerExists end}
setUpvalue(autoWaypoint, "lastAutoSignature", nil)
addon.SetWaypoint = function() waypointSetsAfterAutoClear = waypointSetsAfterAutoClear + 1 end
GetPlayerMapPosition = function() return 0.5, 0.5 end
addon:AutoWaypoint()
addon:AutoWaypoint()
assert(waypointSetsAfterAutoClear == 1, "an existing TomTom waypoint should not be duplicated")
markerExists = false
addon:AutoWaypoint()
assert(waypointSetsAfterAutoClear == 2, "auto-waypoint should be restored after TomTom clears it")
TomTom = originalTomTom
setUpvalue(autoWaypoint, "lastAutoSignature", originalLastAutoSignature)

setUpvalue(autoWaypoint, "collectActionableWaypoints", originalCollector)
setUpvalue(autoWaypoint, "findCurrentStep", originalFindCurrentStep)
addon.SetWaypoint = originalSetWaypoint
GetPlayerMapPosition = function() return 0.5667, 0.4735 end

local findCurrentStep = addon.Steps.findCurrentStep
local stepIsAvailable = getUpvalue(findCurrentStep, "stepIsAvailable")
local isCompleted = getUpvalue(stepIsAvailable, "isCompleted")
setUpvalue(isCompleted, "isQuestSatisfied", function(questId) return questId == 214 end)
local classStep = {
	questIds = {67, 214},
	tasks = {
		{questId = 67, classes = {"WARLOCK"}},
		{questId = 214, classes = {"WARRIOR"}},
	},
}
UnitClass = function() return "Warrior", "WARRIOR" end
assert(isCompleted(classStep), "another class's uncompleted task must not block guide progress")
UnitClass = function() return "Warlock", "WARLOCK" end
assert(not isCompleted(classStep), "the player's own uncompleted class quest must keep the step active")

local optionalDailyStep = {
	questIds = {67, 214},
	tasks = {
		{questId = 67, classes = {"WARLOCK"}},
		{questId = 214, optional = true},
	},
}
local originalIsQuestSatisfied = getUpvalue(isCompleted, "isQuestSatisfied")
setUpvalue(isCompleted, "isQuestSatisfied", function(questId) return questId == 67 end)
assert(isCompleted(optionalDailyStep),
	"optional side quests must not keep a completed route step active")
setUpvalue(isCompleted, "isQuestSatisfied", originalIsQuestSatisfied)

local originalActiveGuide = state.activeGuide
local originalCurrentStep = state.currentStep
local originalActiveGuideId = state.activeGuideId
local originalStepDb = state.db
local originalZoneText = GetRealZoneText
local originalUnitLevel = UnitLevel
local transitionGuide = {steps = {
	{zone = "Azuremyst Isle", questIds = {999}, tasks = {{
		questId = 999,
		objectiveWaypoint = {mapZone = "Azuremyst Isle"},
	}}},
	{autoAdvance = true, zone = "Teldrassil / Azuremyst Isle", tasks = {"Continue to Bloodmyst Isle."}},
	{zone = "Bloodmyst Isle", tasks = {{
		questId = 1000,
		pickupWaypoint = {mapZone = "Bloodmyst Isle"},
	}}},
}}
state.activeGuide = transitionGuide
state.currentStep = 1
state.activeGuideId = "transition_test"
state.db = {guideRaces = {}, guideSteps = {}}
setUpvalue(isCompleted, "isQuestSatisfied", function(questId) return questId == 999 end)
GetRealZoneText = function() return "The Veiled Sea" end
UnitLevel = function(unit)
	assert(unit == "player", "guide zone selection must pass the player token to UnitLevel")
	return 10
end
GetRealZoneText = function() return "Azuremyst Isle" end
assert(findCurrentStep() == transitionGuide.steps[3],
	"a completed step in its own zone must advance to the next available route step")
state.currentStep = 1
GetRealZoneText = function() return "The Veiled Sea" end
assert(findCurrentStep() == transitionGuide.steps[1],
	"an untracked transition zone must not advance the guide to its next route zone")
state.currentStep = 2
assert(findCurrentStep() == transitionGuide.steps[3],
	"an explicit handoff step must auto-advance to its next quest route")
GetRealZoneText = function() return "Bloodmyst Isle" end
assert(findCurrentStep() == transitionGuide.steps[3],
	"entering a zone with a guide step must select that step")
setUpvalue(isCompleted, "isQuestSatisfied", originalIsQuestSatisfied)
state.activeGuide = originalActiveGuide
state.currentStep = originalCurrentStep
state.activeGuideId = originalActiveGuideId
state.db = originalStepDb
GetRealZoneText = originalZoneText
UnitLevel = originalUnitLevel

local duplicateClassStep = {
	questIds = {67},
	tasks = {
		{questId = 67, classes = {"WARLOCK"}},
		{questId = 67, classes = {"WARRIOR"}},
	},
}
assert(not isCompleted(duplicateClassStep),
	"an eligible task variant must keep the quest required despite a later ineligible duplicate")

currentStep.tasks[1].objectiveWaypoint = {
	continent = 2,
	mapZone = "Duskwood",
	text = "Clerk Daltry",
	x = 72.54,
	y = 46.87,
}
waypoints = collectActionableWaypoints(currentStep)
assert(pickNearestWaypoint(waypoints) == scoutRiell,
	"the nearest comparable waypoint should win across zones regardless of status")

assert(loadfile(root .. "/Guides/EasternKingdoms.lua"))()
assert(loadfile(root .. "/Guides/DuskwoodWetlands.lua"))()
local easternGuide = assert(addon.guides.eastern_kingdoms)
state.activeGuide = easternGuide
state.activeGuideId = "eastern_kingdoms"
state.currentStep = 1
state.db = {
	guideRaces = {eastern_kingdoms = "Human"},
	guideSteps = {},
}
GetRealZoneText = function() return "Duskwood" end
UnitRace = function() return "Human", "Human" end
UnitLevel = function() return 24 end
assert(findCurrentStep() == easternGuide.steps[1], "Duskwood should remain available below the Wetlands handoff level")

UnitLevel = function() return 25 end
for index = 1, 5 do
	assert(not stepIsAvailable(easternGuide.steps[index]),
		("early Duskwood step %d should hand off to Wetlands at level 25"):format(index))
end
-- Step 6 (Sven's journal in Wetlands) and step 12, the Duskwood return after Wetlands (worgen,
-- Ladimore and Ello chains), run to level 30, so they must not expire at the handoff.
local duskwoodReturn = easternGuide.steps[12]
assert(duskwoodReturn.zone == "Duskwood" and easternGuide.steps[11].zone == "Wetlands",
	"the Duskwood return step follows the Wetlands steps")
assert(not easternGuide.steps[6].expiresAtLevel and not duskwoodReturn.expiresAtLevel,
	"the later steps should not expire at the Wetlands handoff")
assert(not stepIsAvailable(duskwoodReturn), "the Duskwood return step starts at level 26")
assert(stepIsAvailable(easternGuide.steps[7]), "the first Menethil Harbor step should be available at level 25")
local stepAt25 = findCurrentStep()
local stepIndexAt25
for index, step in ipairs(easternGuide.steps) do
	if step == stepAt25 then stepIndexAt25 = index end
end
assert(stepAt25 and stepAt25.zone == "Wetlands",
	("the guide should move to Wetlands at level 25; selected step %s in %s (faction notice: %s)"):format(
		tostring(stepIndexAt25), tostring(stepAt25 and stepAt25.zone), tostring(stepAt25 and stepAt25.factionNotice)))
UnitLevel = function() return 27 end
assert(stepIsAvailable(duskwoodReturn), "the Duskwood return step is open at level 27")

local kalimdorGateGuide = {steps = {
	{zone = "Darkshore: Auberdine", questIds = {2001}, tasks = {{
		questId = 2001,
		objectiveWaypoint = {mapZone = "Darkshore"},
	}}},
	{zone = "Ashenvale: Astranaar", questIds = {2002}, prerequisiteQuestIds = {2001, 2003}, tasks = {{
		questId = 2002,
		pickupWaypoint = {mapZone = "Ashenvale"},
	}}},
	{zone = "Bloodmyst Isle: Sunhawk operations", questIds = {2004}, tasks = {{
		questId = 2004,
		pickupWaypoint = {mapZone = "Bloodmyst Isle"},
	}}},
}}
local fallbackGuide = {steps = {
	{zone = "Darkshore", races = {"NightElf"}, questIds = {3001}, tasks = {{questId = 3001}}},
	{zone = "Ashenvale", races = {"NightElf"}, questIds = {3002}, tasks = {{questId = 3002}}},
}}
state.activeGuide = fallbackGuide
state.currentStep = 2
state.db = {guideRaces = {fallback_test = "Draenei"}, guideSteps = {}}
UnitRace = function() return "Night Elf", "NightElf" end
assert(findCurrentStep() == fallbackGuide.steps[2],
	"the last selected step should remain visible even when no matching step is currently available")
local guideBeforeKalimdorGate = state.activeGuide
local stepBeforeKalimdorGate = state.currentStep
local guideIdBeforeKalimdorGate = state.activeGuideId
local dbBeforeKalimdorGate = state.db
local zoneBeforeKalimdorGate = GetRealZoneText
local levelBeforeKalimdorGate = UnitLevel
local raceBeforeKalimdorGate = UnitRace
local satisfiedBeforeKalimdorGate = getUpvalue(isCompleted, "isQuestSatisfied")
local completedPrerequisites = {}
state.activeGuide = kalimdorGateGuide
state.currentStep = 2
state.activeGuideId = "kalimdor_gate_test"
state.db = {guideRaces = {kalimdor_gate_test = "NightElf"}, guideSteps = {}}
setUpvalue(isCompleted, "isQuestSatisfied", function(questId) return completedPrerequisites[questId] == true end)
GetRealZoneText = function() return "Ashenvale" end
UnitLevel = function() return 20 end
UnitRace = function() return "Night Elf", "NightElf" end
assert(findCurrentStep() == kalimdorGateGuide.steps[1],
	"an incomplete Darkshore route should keep the player on its earlier step in Ashenvale")
local trackerUpdate = addon.Tracker.update
local getTrackerHeaderZone = addon.Tracker.getTrackerHeaderZone
assert(getTrackerHeaderZone(kalimdorGateGuide.steps[3]) == "Ashenvale",
	"the tracker header should show the player's current zone when the selected step belongs elsewhere")
completedPrerequisites[2001] = true
state.currentStep = 3
assert(findCurrentStep() == kalimdorGateGuide.steps[2],
	"a stale saved step in another zone must not replace the locked step in the player's current zone")
assert(state.currentStep == 2,
	"the saved step index should move to the current zone when its route is still locked")
completedPrerequisites[2001] = true
completedPrerequisites[2003] = true
assert(findCurrentStep() == kalimdorGateGuide.steps[2],
	"Ashenvale should unlock after all required Darkshore quests are complete")
completedPrerequisites[2001] = true
completedPrerequisites[2003] = nil
state.currentStep = 2
state.db = {guideRaces = {kalimdor_gate_test = "NightElf"}, guideSteps = {}}
assert(findCurrentStep() == kalimdorGateGuide.steps[2],
	"a locked local step must keep the selected step visible instead of hiding the tracker")
setUpvalue(isCompleted, "isQuestSatisfied", satisfiedBeforeKalimdorGate)
state.activeGuide = guideBeforeKalimdorGate
state.currentStep = stepBeforeKalimdorGate
state.activeGuideId = guideIdBeforeKalimdorGate
state.db = dbBeforeKalimdorGate
GetRealZoneText = zoneBeforeKalimdorGate
UnitLevel = levelBeforeKalimdorGate
UnitRace = raceBeforeKalimdorGate
print("PASS: auto-waypoints and the level-25 Wetlands handoff")