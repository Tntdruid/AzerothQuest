-- James Hyal (1301) is a breadcrumb from Stormwind to Vincent Hyal in Menethil, who gives 1302. A trip to
-- Stormwind for it is not worth it, so the guide only mentions it while the player is in Stormwind: a
-- tracker reminder there, never an arrow from elsewhere, and nothing once 1302 is taken.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()

local guide = addon.guides.eastern_kingdoms
local breadcrumb, wetlands
for _, step in ipairs(guide.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 1301 then
			breadcrumb, wetlands = task, step
		end
	end
end
assert(breadcrumb and breadcrumb.onlyInPickupZone and breadcrumb.optional, "James Hyal (1301) is an in-passing breadcrumb")
assert(breadcrumb.supersededByQuestIds and breadcrumb.supersededByQuestIds[1] == 1302, "taking 1302 closes 1301")

-- The rule comes from the server's breadcrumb list, so other optional breadcrumbs given outside their
-- step's zone get it too, and breadcrumbs the route needs keep sending the arrow.
local function findTask(questId)
	for _, someGuide in pairs(addon.guides) do
		for _, step in ipairs(someGuide.steps) do
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and task.questId == questId then
					return task
				end
			end
		end
	end
end
assert(findTask(2923).onlyInPickupZone, "Tinkmaster Overspark (Stormwind, for Gnomeregan) is mentioned in Stormwind only")
assert(findTask(690).onlyInPickupZone, "Malin's Request (Stormwind, for Arathi) is mentioned in Stormwind only")
assert(not findTask(2039).onlyInPickupZone, "Find Bingles, which the Loch Modan route takes in Ironforge, keeps its arrow")

UnitLevel = function() return 31 end
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
local log = {}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(index) return log[index][1], 31, nil, 0, nil, nil, nil, nil, log[index][2] end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}}
state.activeGuideId, state.activeGuide = "eastern_kingdoms", guide

local zone
GetRealZoneText = function() return zone end
local function reminder()
	for _, entry in ipairs(addon.Steps.getStepReminders(wetlands)) do
		if entry.kind == "breadcrumb" and entry.text:find("James Hyal", 1, true) then
			return entry
		end
	end
end
local function arrowTargets()
	for _, candidate in ipairs(addon.Waypoints.collectActionableWaypoints(wetlands)) do
		if candidate.waypoint.text:find("Connor Rivers", 1, true) then
			return true
		end
	end
	return false
end

zone = "Wetlands"
assert(not reminder() and not arrowTargets(), "in the Wetlands the guide does not send the player back to Stormwind")
zone = "Stormwind City"
local entry = reminder()
assert(entry and entry.waypoint.text == "Connor Rivers", "in Stormwind a reminder points to Connor Rivers")
log = {{"James Hyal", 1302}}
assert(not reminder(), "once 1302 is taken the breadcrumb is closed")

print("PASS: an in-passing breadcrumb is mentioned only in its giver's zone")
