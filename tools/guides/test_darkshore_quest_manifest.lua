local root = arg[1] or "."
local steps = {}
LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
AzerothQuest = addon
AzerothQuest.RegisterGuideSection = function(_, guideId, sections)
	assert(guideId == "kalimdor", "Darkshore must remain in the shared Kalimdor guide")
	for _, step in ipairs(sections) do
		steps[#steps + 1] = step
	end
end

assert(loadfile(root .. "/Guides/Darkshore.lua"))()
local updateFrame = addon.GuideFrame.update
local canToggleTaskSkip = addon.Steps.canToggleTaskSkip
local collectActionableWaypoints = addon.Waypoints.collectActionableWaypoints
local getTaskWaypoint = addon.Waypoints.getTaskWaypoint
assert(canToggleTaskSkip, "Guide UI should expose the skip policy helper")
-- An optional quest can be skipped too: The Green Hills of Stranglethorn kept the arrow with no way to drop it.
assert(canToggleTaskSkip({optional = true}, "pickup", false), "optional tasks can be skipped by hand")
assert(canToggleTaskSkip({optional = false}, "pickup", false),
	"required tasks should still allow manual skip toggles")

local expectedQuestIds = {
	729, 730, 731, 741, 942, 943, 944, 945, 947, 948, 949, 950, 951, 953, 954, 955, 956, 957, 958, 963,
	965, 966, 967, 968, 970, 973, 976, 981, 982, 983, 984, 985, 986, 993, 994, 995, 1001, 1002, 1003,
	1138, 1140, 1141, 1143, 1167, 2078, 2098, 2118, 2138, 2139, 3524, 4681, 4722, 4723,
	4725, 4727, 4728, 4730, 4731, 4732, 4733, 4740, 4761, 4762, 4763, 4811, 4812, 4813, 5321,
	5713, 6341, 6342, 6343, 6344,
}
local expectedSet = {}
for _, questId in ipairs(expectedQuestIds) do
	expectedSet[questId] = true
end
local crossZoneQuestIds = {990, 10752}
for _, questId in ipairs(crossZoneQuestIds) do
	expectedSet[questId] = true
end
-- 1132 Fiora Longears and 1133 Journey to Astranaar have no quest giver on AzerothCore.
local bashalPrerequisites = {[955] = 954, [956] = 955, [957] = 956}
local lostMasterQuestIds = {[984] = true, [985] = true, [986] = true, [993] = true, [994] = true, [995] = true}
local lostMasterPrerequisites = {[985] = 984, [986] = 985, [993] = 986, [994] = 993, [995] = 993}
local tharnariunQuestIds = {[2118] = true, [2138] = true, [2139] = true}
local tharnariunPrerequisites = {[2138] = 2118, [2139] = 2138}
local redCrystalQuestIds = {[4811] = true, [4812] = true, [4813] = true}
local redCrystalPrerequisites = {[4812] = 4811, [4813] = 4812}
local onuQuestIds = {[947] = true, [948] = true, [944] = true, [949] = true, [950] = true, [951] = true}
local onuPrerequisites = {[948] = 947, [944] = 948, [949] = 944, [950] = 949, [951] = 950}
local althalaxxQuestIds = {[965] = true, [966] = true, [967] = true, [970] = true, [973] = true, [976] = true}
local althalaxxPrerequisites = {[966] = 965, [967] = 966, [970] = 967, [973] = 970, [976] = 973}
local prospectorQuestIds = {[729] = true, [730] = true, [731] = true, [741] = true, [942] = true, [943] = true}
local prospectorPrerequisites = {[731] = 729, [741] = 731, [942] = 741, [943] = 942}
local buzzboxQuestIds = {[983] = true, [1001] = true, [1002] = true, [1003] = true}
local buzzboxPrerequisites = {[1001] = 983, [1002] = 1001, [1003] = 1002}
local beachedFollowupQuestIds = {[4722] = true, [4723] = true, [4725] = true, [4727] = true,
	[4728] = true, [4730] = true, [4731] = true, [4732] = true, [4733] = true}

assert(#steps == 4, "Darkshore should append exactly four guide steps")
assert(steps[1].text:find("Washed Ashore", 1, true),
	"The Auberdine step should direct players to pick up and search for Washed Ashore")
local seen = {}
local validZones = {
	Darkshore = true,
	Ashenvale = true,
	Darnassus = true,
	Ironforge = true,
	Orgrimmar = true,
	["The Barrens"] = true,
	Teldrassil = true,
	Wetlands = true,
}
local function assertWaypoint(waypoint, questId)
	assert(waypoint and validZones[waypoint.mapZone],
		("Darkshore quest %d has an unresolved map zone"):format(questId))
	assert((waypoint.continent == 1 or waypoint.continent == 2)
		and type(waypoint.x) == "number" and waypoint.x >= 0 and waypoint.x <= 100
		and type(waypoint.y) == "number" and waypoint.y >= 0 and waypoint.y <= 100,
		("Darkshore quest %d has invalid waypoint coordinates"):format(questId))
end
for stepIndex, step in ipairs(steps) do
	assert(step.races and #step.races == 5, ("Darkshore step %d must be Alliance-gated"):format(stepIndex))
	assert(not step.pickupFirst, ("Darkshore step %d should use nearest-waypoint routing"):format(stepIndex))
	local gated = {}
	for _, questId in ipairs(step.questIds or {}) do
		gated[questId] = true
	end
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId then
			assert(expectedSet[task.questId], ("unexpected Darkshore quest task %d"):format(task.questId))
			assert(not seen[task.questId], ("Darkshore quest %d appears more than once"):format(task.questId))
			assert(gated[task.questId], ("Darkshore quest %d is missing from its step questIds"):format(task.questId))
			assert(task.turninWaypoint, ("Darkshore quest %d needs a turn-in waypoint"):format(task.questId))
			if task.questId == 951 then
				assert(task.objectiveWaypoint and task.objectiveWaypoint.text == "Mathystra ruins"
					and task.objectiveWaypoint.mapZone == "Darkshore"
					and task.objectiveWaypoint.x == 59.0 and task.objectiveWaypoint.y == 22.0,
					"Mathystra Relics should point into the verified relic spawn area")
			end
			if task.questId == 1138 then
				local expectedCrabWaypoints = {
					{"Northern Reef Crawlers", 35.7, 74.5},
					{"Northern Encrusted Tide Crawlers", 32.3, 82.0},
					{"Southern crab coast", 50.0, 21.0},
				}
				assert(#(task.objectiveWaypoints or {}) == #expectedCrabWaypoints,
					"Fruit of the Sea should target the verified crab spawn areas")
				for index, expected in ipairs(expectedCrabWaypoints) do
					local objective = task.objectiveWaypoints[index]
					assert(objective.objectiveText == "Fine Crab Chunks"
						and objective.waypoint.text == expected[1]
						and objective.waypoint.x == expected[2] and objective.waypoint.y == expected[3],
						"Fruit of the Sea should use its verified Reef Crawler spawn areas")
				end
			end
			if task.questId == 963 then
				assert(not task.waypointPriority,
					"For Love Eternal should not override closer regular pickups such as Buzzbox 827")
			elseif buzzboxQuestIds[task.questId] then
				local predecessorId = buzzboxPrerequisites[task.questId]
				if predecessorId then
					assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == predecessorId,
						("Buzzbox quest %d should follow quest %d"):format(task.questId, predecessorId))
				elseif task.questId == 983 then
					assert(task.trackerAlwaysShow,
						"Buzzbox 827 should remain visible beyond the nearby pickup radius")
				elseif task.questId == 945 then
					assert(task.objectiveWaypoint and task.objectiveWaypoint.mapZone == "Darkshore"
						and task.objectiveWaypoint.x == 40.89 and task.objectiveWaypoint.y == 88.56,
						"Therylune's Escape should route along her verified escape path")
					assert(task.turninWaypoint and task.turninWaypoint.mapZone == "Ashenvale"
						and task.turninWaypoint.x == 22.64 and task.turninWaypoint.y == 51.92,
						"Therylune's Escape should turn in to Therysil")
				elseif task.questId == 5321 then
					assert(task.objectiveWaypoint and task.objectiveWaypoint.mapZone == "Ashenvale"
						and task.objectiveWaypoint.x == 27.26 and task.objectiveWaypoint.y == 35.58,
						"The Sleeper Has Awakened should route the active escort to Liladris")
				elseif task.questId == 968 then
					assert(task.optional and task.startItemId == 5352
						and not task.pickupWaypoint and not task.objectiveWaypoint,
						"The Powers Below should not route to its optional item farm before the book is found")
					assert(getTaskWaypoint(task, "pickup", {}) == nil,
						"The Powers Below should not create a waypoint before the quest is accepted")
					assert(getTaskWaypoint(task, "active", {}) == task.turninWaypoint,
						"The Powers Below should route an accepted quest to Gerrig")
					assert(task.turninWaypoint and task.turninWaypoint.mapZone == "Ironforge"
						and task.turninWaypoint.x == 50.83 and task.turninWaypoint.y == 5.62,
						"The Powers Below should turn in to Gerrig's verified Ironforge location")
				elseif task.questId == 5713 then
					assert(not task.pickupWaypoint and not task.objectiveWaypoint
						and getTaskWaypoint(task, "pickup", {}) == nil
						and getTaskWaypoint(task, "active", {}) == nil,
						"One Shot. One Kill. should not route to Sentinel Aynasha's inaccessible spawn")
					assert(task.turninWaypoint and task.turninWaypoint.mapZone == "Ashenvale",
						"One Shot. One Kill. should retain its Onaeya turn-in waypoint")
				elseif task.questId == 4725 then
					assert(not task.pickupWaypoint and getTaskWaypoint(task, "pickup", {}) == nil,
						"Beached Sea Turtle 4725 should not route to its unverified pickup spawn")
					assert(task.turninWaypoint and task.turninWaypoint.text == "Gwennyth Bly'Leggonde"
						and getTaskWaypoint(task, "active", {}) == task.turninWaypoint,
						"accepted Beached Sea Turtle 4725 should still route to Gwennyth")
				elseif task.questId == 4727 then
					assert(not task.pickupWaypoint and getTaskWaypoint(task, "pickup", {}) == nil,
						"Beached Sea Turtle 4727 should not route to its unspawned pickup object")
					assert(task.turninWaypoint and task.turninWaypoint.text == "Gwennyth Bly'Leggonde"
						and getTaskWaypoint(task, "active", {}) == task.turninWaypoint,
						"accepted Beached Sea Turtle 4727 should still route to Gwennyth")
				elseif task.questId == 990 then
					assert(task.optional and task.prerequisiteQuestAnyIds
						and task.prerequisiteQuestAnyIds[1] == 994 and task.prerequisiteQuestAnyIds[2] == 995,
						"Trek to Ashenvale should follow either completed escape branch without blocking Darkshore")
					assert(task.pickupWaypoint and task.pickupWaypoint.text == "Sentinel Selarin"
						and task.pickupWaypoint.x == 39.28 and task.pickupWaypoint.y == 43.46
						and getTaskWaypoint(task, "pickup", {}) == task.pickupWaypoint,
						"Trek to Ashenvale should start at Sentinel Selarin's corrected Darkshore spawn")
					assert(task.turninWaypoint and task.turninWaypoint.text == "Raene Wolfrunner"
						and task.turninWaypoint.mapZone == "Ashenvale" and task.turninWaypoint.x == 36.62
						and task.turninWaypoint.y == 49.58 and task.navigateToTurnin
						and getTaskWaypoint(task, "active", {}) == task.turninWaypoint,
						"Trek to Ashenvale should route its report to Raene")
				elseif task.questId == 10752 then
					assert(task.optional and task.pickupWaypoint and task.pickupWaypoint.text == "Thundris Windweaver"
						and task.pickupWaypoint.x == 37.4 and task.pickupWaypoint.y == 40.13
						and getTaskWaypoint(task, "pickup", {}) == task.pickupWaypoint,
						"Onward to Ashenvale should start at Thundris in Auberdine")
					assert(task.turninWaypoint and task.turninWaypoint.text == "Raene Wolfrunner"
						and task.turninWaypoint.mapZone == "Ashenvale" and task.turninWaypoint.x == 36.62
						and task.turninWaypoint.y == 49.58 and task.navigateToTurnin
						and getTaskWaypoint(task, "active", {}) == task.turninWaypoint
						and not task.prerequisiteQuestIds and not task.prerequisiteQuestAnyIds,
						"Onward to Ashenvale should route to Raene without an unsupported prerequisite")
				elseif task.questId == 4811 then
					assert(task.pickupWaypoint and task.pickupWaypoint.mapZone == "Darkshore"
						and task.pickupWaypoint.x == 37.71 and task.pickupWaypoint.y == 43.39,
						"The Red Crystal should start at Glynda's verified location")
				elseif task.questId == 6341 then
					assert(task.pickupWaypoint and task.pickupWaypoint.mapZone == "Teldrassil"
						and task.pickupWaypoint.x == 56.26 and task.pickupWaypoint.y == 92.44,
						"The Bounty of Teldrassil should use Nessa's verified location")
				elseif task.questId == 4763 then
					local expectedSampleWaypoints = {
						{"Blackwood Fruit", "Blackwood Fruit Stores", 52.86, 33.42},
						{"Blackwood Nut", "Blackwood Nut Stores", 51.83, 33.5},
						{"Blackwood Grain", "Blackwood Grain Stores", 50.66, 34.94},
					}
					assert(#(task.objectiveWaypoints or {}) == #expectedSampleWaypoints,
						"The Blackwood Corrupted should route to all three sample caches")
					for index, expected in ipairs(expectedSampleWaypoints) do
						local objective = task.objectiveWaypoints[index]
						assert(objective.objectiveText == expected[1]
							and objective.waypoint.text == expected[2]
							and objective.waypoint.mapZone == "Darkshore"
							and objective.waypoint.x == expected[3] and objective.waypoint.y == expected[4],
							"The Blackwood Corrupted should use the verified sample cache waypoint")
					end
					assert(task.objectiveWaypoint and task.objectiveWaypoint.text == "Blackwood Furbolg North Bonfire"
						and task.objectiveWaypoint.x == 52.39 and task.objectiveWaypoint.y == 33.41,
						"The Blackwood Corrupted should route to the northern bonfire after collecting samples")
				elseif task.questId == 1140 then
					local expectedSoulWaypoints = {
						{"Free the Highborne soul in Night Run", "Night Run Circle of Imprisonment", 66.62, 57.0},
						{"Free the Highborne soul in Satyrnaar", "Satyrnaar Circle of Imprisonment", 81.6, 48.57},
					}
					assert(#(task.objectiveWaypoints or {}) == #expectedSoulWaypoints,
						"The Tower of Althalaxx should route to both Highborne soul circles")
					for index, expected in ipairs(expectedSoulWaypoints) do
						local objective = task.objectiveWaypoints[index]
						assert(objective.objectiveText == expected[1]
							and objective.waypoint.text == expected[2]
							and objective.waypoint.mapZone == "Ashenvale"
							and objective.waypoint.x == expected[3] and objective.waypoint.y == expected[4],
							"The Tower of Althalaxx should use the verified Circle of Imprisonment waypoint")
					end
				elseif task.questId == 973 then
					assert(task.objectiveWaypoint and task.objectiveWaypoint.text == "Ilkrud Magthrull at Fire Scar Shrine"
						and task.objectiveWaypoint.mapZone == "Ashenvale"
						and task.objectiveWaypoint.x == 26.0 and task.objectiveWaypoint.y == 64.0,
						"The Tower of Althalaxx (5) should route to Ilkrud Magthrull at Fire Scar Shrine")
				elseif task.questId == 970 then
					assert(task.objectiveWaypoint and task.objectiveWaypoint.text == "Dark Strand cultists at Night Run"
						and task.objectiveWaypoint.mapZone == "Ashenvale"
						and task.objectiveWaypoint.x == 31.46 and task.objectiveWaypoint.y == 30.14,
						"The Tower of Althalaxx (4) should route to the Glowing Soul Gem drop area at Night Run")
				end
				assert(task.waypointPriority and task.turninPriority,
					("Buzzbox quest %d should retain chain waypoint priority"):format(task.questId))
			elseif task.questId == 3524 then
				assert(task.objectiveWaypoint and task.objectiveWaypoint.mapZone == "Darkshore"
					and task.objectiveWaypoint.x == 36.37 and task.objectiveWaypoint.y == 50.92,
					"Washed Ashore should route to the one Beached Sea Creature that holds the bones (server spawn)")
			elseif task.questId == 4681 then
				assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == 3524,
					"Washed Ashore (2) should follow Washed Ashore")
			elseif beachedFollowupQuestIds[task.questId] then
				assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == 4681,
					("Beached follow-up quest %d should follow Washed Ashore (2)"):format(task.questId))
			elseif task.questId >= 954 and task.questId <= 957 then
				local predecessorId = bashalPrerequisites[task.questId]
				if predecessorId then
					assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == predecessorId,
						("Bashal'Aran quest %d should follow quest %d"):format(task.questId, predecessorId))
				end
				assert(task.waypointPriority and task.turninPriority,
					("Bashal'Aran quest %d should retain chain waypoint priority"):format(task.questId))
			elseif lostMasterQuestIds[task.questId] then
				local predecessorId = lostMasterPrerequisites[task.questId]
				if predecessorId then
					assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == predecessorId,
						("Lost Master quest %d should follow quest %d"):format(task.questId, predecessorId))
				end
				assert(task.waypointPriority and task.turninPriority,
					("Lost Master quest %d should retain chain waypoint priority"):format(task.questId))
				if task.questId == 986 then
					local expectedPeltWaypoints = {
						{"Southern Moonstalker Sires and Matriarchs", 43.03, 90.77},
						{"Northern Moonstalker Sires and Matriarchs", 60.92, 13.41},
					}
					assert(#(task.objectiveWaypoints or {}) == #expectedPeltWaypoints,
						"A Lost Master should target both verified Fine Moonstalker Pelt drop areas")
					for index, expected in ipairs(expectedPeltWaypoints) do
						local objective = task.objectiveWaypoints[index]
						assert(objective.objectiveText == "Fine Moonstalker Pelts"
							and objective.waypoint.text == expected[1]
							and objective.waypoint.mapZone == "Darkshore"
							and objective.waypoint.x == expected[2] and objective.waypoint.y == expected[3],
							"A Lost Master should use verified Moonstalker Sire/Matriarch spawn waypoints")
					end
					assert(task.objectiveWaypoint and task.objectiveWaypoint.x == 43.03
						and task.objectiveWaypoint.y == 90.77,
						"A Lost Master should no longer point to ordinary Moonstalkers")
				elseif task.questId == 994 then
					assert(task.supersededByQuestIds and task.supersededByQuestIds[1] == 995,
						"Escape Through Force should be superseded by Escape Through Stealth")
					assert(task.manualChoice, "Escape Through Force must wait for the player's choice")
				elseif task.questId == 995 then
					assert(task.supersededByQuestIds and task.supersededByQuestIds[1] == 994,
						"Escape Through Stealth should be superseded by Escape Through Force")
					assert(task.manualChoice, "Escape Through Stealth must wait for the player's choice")
				end
			elseif tharnariunQuestIds[task.questId] then
				local predecessorId = tharnariunPrerequisites[task.questId]
				if predecessorId then
					assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == predecessorId,
						("Tharnariun quest %d should follow quest %d"):format(task.questId, predecessorId))
				end
				assert(task.waypointPriority and task.turninPriority,
					("Tharnariun quest %d should retain chain waypoint priority"):format(task.questId))
			elseif redCrystalQuestIds[task.questId] then
				local predecessorId = redCrystalPrerequisites[task.questId]
				if predecessorId then
					assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == predecessorId,
						("Red Crystal quest %d should follow quest %d"):format(task.questId, predecessorId))
				end
				assert(task.waypointPriority and task.turninPriority,
					("Red Crystal quest %d should retain chain waypoint priority"):format(task.questId))
				if task.questId == 4812 then
					assert(task.objectiveWaypoint and task.objectiveWaypoint.mapZone == "Darkshore"
						and task.objectiveWaypoint.x == 37.78 and task.objectiveWaypoint.y == 44.03,
						"As Water Cascades should route to the Auberdine Moonwell while active")
					assert(task.turninWaypoint and task.turninWaypoint.mapZone == "Darkshore"
						and task.turninWaypoint.x == 47.32 and task.turninWaypoint.y == 48.68,
						"As Water Cascades should retain the red crystal completion waypoint")
				elseif task.questId == 4813 then
					assert(task.navigateToTurnin,
						"The Fragments Within should navigate to its report turn-in")
				end
			elseif onuQuestIds[task.questId] then
				local predecessorId = onuPrerequisites[task.questId]
				if predecessorId then
					assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == predecessorId,
						("Onu quest %d should follow quest %d"):format(task.questId, predecessorId))
				end
				assert(task.waypointPriority and task.turninPriority,
					("Onu quest %d should retain chain waypoint priority"):format(task.questId))
			elseif althalaxxQuestIds[task.questId] then
				local predecessorId = althalaxxPrerequisites[task.questId]
				if predecessorId then
					assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == predecessorId,
						("Tower of Althalaxx quest %d should follow quest %d"):format(task.questId, predecessorId))
				end
				assert(task.waypointPriority and task.turninPriority,
					("Tower of Althalaxx quest %d should retain chain waypoint priority"):format(task.questId))
				if task.questId == 976 then
					assert(not task.optional and task.minLevel == 19,
						"Supplies to Auberdine should be required and level-gated")
					assert(step.minLevel == 19 and step.maxLevel == 24
						and step.prerequisiteQuestIds and step.prerequisiteQuestIds[1] == 973,
						"Supplies to Auberdine should have its own level 19-24 step after quest 973")
					assert(not task.navigateToTurnin,
						"Supplies to Auberdine should route to Feero's escort objective while active")
					assert(task.objectiveWaypoint and task.objectiveWaypoint.mapZone == "Darkshore"
						and task.objectiveWaypoint.x == 43.54 and task.objectiveWaypoint.y == 94.39,
						"Supplies to Auberdine should use Feero's verified escort destination")
				end
			elseif prospectorQuestIds[task.questId] then
				local predecessorId = prospectorPrerequisites[task.questId]
				if predecessorId then
					assert(task.prerequisiteQuestIds and task.prerequisiteQuestIds[1] == predecessorId,
						("Absent Minded Prospector quest %d should follow quest %d"):format(task.questId, predecessorId))
				end
				assert(task.waypointPriority and task.turninPriority,
					("Absent Minded Prospector quest %d should retain chain waypoint priority"):format(task.questId))
				if task.questId == 730 then
					assert(task.optional and task.minLevel == 14 and task.navigateToTurnin,
						"Trouble In Darkshore? should remain an optional breadcrumb report quest")
					assert(task.pickupWaypoint and task.pickupWaypoint.mapZone == "Darnassus"
						and task.pickupWaypoint.x == 31.24 and task.pickupWaypoint.y == 84.51,
						"Trouble In Darkshore? should start from Greywhisker in Darnassus")
					assert(task.turninWaypoint and task.turninWaypoint.mapZone == "Darkshore"
						and task.turninWaypoint.x == 37.44 and task.turninWaypoint.y == 41.84,
						"Trouble In Darkshore? should report to Hollee in Auberdine")
				elseif task.questId == 729 then
					assert(not task.prerequisiteQuestIds,
						"The optional breadcrumb should not become a hard prerequisite for The Absent Minded Prospector")
					assert(task.notice and task.notice:find("730", 1, true) and task.notice:find("490 XP", 1, true),
						"The Absent Minded Prospector should recommend its 490 XP breadcrumb")
				elseif task.questId == 943 then
					assert(not task.objectiveWaypoint and not task.navigateToTurnin
						and task.notice and task.notice:find("Uldaman", 1, true),
						"Uldaman objectives should remain un-routed until a verified instance waypoint exists")
				end
			end
			for _, field in ipairs({"pickupWaypoint", "objectiveWaypoint", "turninWaypoint"}) do
				if task[field] then assertWaypoint(task[field], task.questId) end
			end
			for _, destination in ipairs(task.objectiveWaypoints or {}) do
				assertWaypoint(destination.waypoint, task.questId)
			end
			seen[task.questId] = true
		end
	end
end

for _, questId in ipairs(expectedQuestIds) do
	assert(seen[questId], ("Darkshore quest %d is missing from the route"):format(questId))
end
for _, questId in ipairs(crossZoneQuestIds) do
	assert(seen[questId], ("Darkshore handoff quest %d is missing from the route"):format(questId))
end
assert(not seen[1132] and not seen[1133], "Fiora Longears quests have no server quest giver and must stay out of the route")
assert(not seen[960] and not seen[961], "Onu's internal meditation quests must stay out of the tracker")

local nightElfRouteTasks = {}
local nightElfRouteOrder = {}
local routeTaskOrder = 0
for _, step in ipairs(steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId and task.questId >= 6341 and task.questId <= 6344 then
			routeTaskOrder = routeTaskOrder + 1
			nightElfRouteTasks[task.questId] = task
			nightElfRouteOrder[task.questId] = routeTaskOrder
		end
	end
end
for _, questId in ipairs({6341, 6342, 6343, 6344}) do
	assert(nightElfRouteTasks[questId].races[1] == "NightElf",
		("Darkshore hippogryph quest %d must be Night Elf-only"):format(questId))
end
assert(nightElfRouteTasks[6344].optional and nightElfRouteTasks[6344].navigateToTurnin,
	"Nessa Shadowsong should remain an optional, navigable breadcrumb quest")
assert(nightElfRouteTasks[6344].pickupWaypoint.mapZone == "Darnassus"
	and nightElfRouteTasks[6344].pickupWaypoint.x == 70.68 and nightElfRouteTasks[6344].pickupWaypoint.y == 45.38,
	"Nessa Shadowsong should start at Mydrannul's verified Darnassus location")
assert(nightElfRouteTasks[6344].turninWaypoint.mapZone == "Teldrassil"
	and nightElfRouteTasks[6344].turninWaypoint.x == 56.26 and nightElfRouteTasks[6344].turninWaypoint.y == 92.44,
	"Nessa Shadowsong should turn in at Nessa's verified Teldrassil location")
assert(nightElfRouteOrder[6344] < nightElfRouteOrder[6341]
	and nightElfRouteTasks[6341].prerequisiteQuestIds[1] == 6344,
	"Nessa Shadowsong should precede and unlock The Bounty of Teldrassil")

print("PASS: Darkshore quest manifest, step gates, turn-ins, and Night Elf branch")