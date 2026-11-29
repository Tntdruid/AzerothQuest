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

local wordFromAzureWatch
local totemChainQuests = {}
local totemChainQuestIds = {[9538] = true, [9539] = true, [9540] = true, [9541] = true,
	[9542] = true, [9544] = true, [9559] = true}
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId == 9314 then
				wordFromAzureWatch = task
			elseif type(task) == "table" and totemChainQuestIds[task.questId] then
				totemChainQuests[task.questId] = task
			end
		end
	end
end
assert(wordFromAzureWatch and wordFromAzureWatch.trackerLast,
	"Word from Azure Watch should be marked as the final tracker quest")
for questId in pairs(totemChainQuestIds) do
	assert(totemChainQuests[questId] and totemChainQuests[questId].waypointPriority,
		("Azuremyst totem-chain quest %d should receive waypoint priority"):format(questId))
end

local updateTracker = addon.Tracker.update
local trackerEntryComesBefore = addon.Tracker.trackerEntryComesBefore
local isQuestTrackerStatusActive = addon.Tracker.isQuestTrackerStatusActive
local getTrackerWaypointHint = addon.Tracker.getTrackerWaypointHint
assert(isQuestTrackerStatusActive("active"), "accepted quests should count as active in the tracker")
assert(isQuestTrackerStatusActive("turnin"), "completed quests still in the log should count as active for turn-in")
assert(not isQuestTrackerStatusActive("pickup"), "available pickups are not in the quest log yet")
assert(not isQuestTrackerStatusActive("locked"), "locked quests outside the quest log are not active")
assert(getTrackerWaypointHint("pickup", {text = "Questgiver"}) == "Start at: Questgiver",
	"pickup quests should show where to start")
assert(getTrackerWaypointHint("active", {text = "Quest objective"}) == "Next: Quest objective",
	"active quests should show the guide's next objective destination")
assert(getTrackerWaypointHint("turnin", {text = "Quest finisher"}) == "Turn in to: Quest finisher",
	"completed quests should show where to turn in")
local finalTaskEntry = {
	task = wordFromAzureWatch,
	distance = 1,
	status = "pickup",
	order = 2001,
}
local nearbyObjectiveEntry = {
	task = {questId = 9305},
	distance = 100,
	status = "active",
	order = 1,
}
assert(trackerEntryComesBefore(nearbyObjectiveEntry, finalTaskEntry),
	"regular quests should remain before the final tracker quest")
assert(not trackerEntryComesBefore(finalTaskEntry, nearbyObjectiveEntry),
	"the final tracker quest must not sort ahead even when it is closer")

print("PASS: Word from Azure Watch remains last in tracker order")