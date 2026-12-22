local addonName = ...
local addon = LibStub("AceAddon-3.0"):NewAddon(addonName, "AceEvent-3.0", "AceConsole-3.0")
AzerothQuest = addon
addon.guides = addon.guides or {}

-- AzerothQuest is split into modules, loaded in this order by AzerothQuest.toc:
--   Core.lua        addon object, shared state, guide registry, events, quest auto-accept
--   QuestState.lua  completed/skipped/logged quests and each task's status
--   Steps.lua       current step selection, race/level gates, zone matching
--   Waypoints.lua   positions, distances, TomTom, automatic waypoints, flight paths
--   QuestItems.lua  looted quest-starter items and quest item buttons
--   Tracker.lua     on-screen quest tracker
--   GuideFrame.lua  guide window and guide selector
--   Options.lua     options panel and /aq commands
-- Each module publishes its functions on addon.<Module>. Core's event handlers reach the
-- modules at runtime because they load after this file.

-- State shared by the modules:
--   db             the character's saved variables (AceDB char table)
--   activeGuide    the selected guide table, activeGuideId its key
--   currentStep    index of the current step in activeGuide.steps
local state = {currentStep = 1}
addon.state = state

addon.RACE_FACTIONS = {
	BloodElf = "Horde",
	Draenei = "Alliance",
	Dwarf = "Alliance",
	Gnome = "Alliance",
	Human = "Alliance",
	NightElf = "Alliance",
	Orc = "Horde",
	Scourge = "Horde",
	Tauren = "Horde",
	Troll = "Horde",
}

-- A quest more than this many levels above the player is too hard to take on. 5 (user, 2026-10-16) opens
-- a level 36 quest such as Hints of a New Plague? (657) at level 31, while the server offers it from 30.
-- Players can change it in the options (questLevelLead, 1-10); FinalizeGuides applies it.
addon.DEFAULT_QUEST_LEVEL_LEAD = 5
addon.QUEST_LEVEL_LEAD = addon.DEFAULT_QUEST_LEVEL_LEAD

-- The server lets a level 30 character take Baron's Demise (level 40), so a task's minLevel can be far
-- below its quest level. Raise it to the quest level less QUEST_LEVEL_LEAD (QuestLevels.lua), so the
-- guide offers the quest once it is orange rather than red.
-- A quest with no fight in it (QUEST_DELIVERIES: speak to someone, as Mountaineer Stormpike's Task, level 15,
-- taken at 9) keeps the server's minimum level: the lead is for quests that are hard to do.
local function raiseTaskLevels(steps)
	local questLevels = addon.QUEST_LEVELS or {}
	local deliveries = addon.QUEST_DELIVERIES or {}
	local fightLevels = addon.QUEST_FIGHT_LEVELS or {}
	for _, step in ipairs(steps or {}) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and not task.levelRaised then
				local questId = task.questId or (task.questIds and task.questIds[1])
				-- `fightLevel`: the level of what the quest fights, where the quest level overstates it. Suntara
				-- Stones is level 48, but its escort meets level 44 Dark Irons at most: done after Caught!, not at 46.
				-- QUEST_FIGHT_LEVELS: where a named creature stands among stronger ones, they count. Gor'tesh the Brute Lord
				-- is level 53, but Gor'tesh stands among level 55-57 Blackrock orcs: not at 50.
				local questLevel = task.fightLevel or questLevels[questId]
				if not task.fightLevel and questLevel and fightLevels[questId] and fightLevels[questId] > questLevel then
					questLevel = fightLevels[questId]
				end
				-- Mobs seen in play around its objective, 2 or more levels above it (LearnedSpots.mobLevelNear).
				if not task.fightLevel and questLevel and questLevel > 0 and addon.LearnedSpots then
					local spots = {task.objectiveWaypoint}
					for _, destination in ipairs(task.objectiveWaypoints or {}) do
						spots[#spots + 1] = destination.waypoint
					end
					for _, spot in pairs(spots) do
						local seen = addon.LearnedSpots.mobLevelNear(spot)
						if seen and seen >= questLevel + 2 then
							questLevel = seen
							task.learnedFightLevel = seen
						end
					end
				end
				-- The level the server opens it at, for "take it now for later" at its giver.
				task.serverMinLevel = task.serverMinLevel or task.minLevel
				-- A delivery keeps the server's level but remembers the lead's: it is taken in passing, and does
				-- not choose the next step (Encroaching Gnolls, level 16, took a level 11 to Redridge at +2).
				-- `noFight` marks one the server data cannot tell, such as Mist, a cub to walk back to Dolanaar.
				-- An explicit fightLevel says the quest does fight: Little Pamela is only a walk to Darrowshire, but through
				-- level 55 Eastern Plaguelands mobs, and it was offered at the server's level 50.
				local delivery = (deliveries[questId] and not task.fightLevel) or task.noFight
				if questLevel and questLevel > 0 and delivery then
					task.leadMinLevel = questLevel - addon.QUEST_LEVEL_LEAD
				end
				if questLevel and questLevel > 0 and not delivery then
					task.minLevel = math.max(task.minLevel or 1, questLevel - addon.QUEST_LEVEL_LEAD)
				end
				task.levelRaised = true
			end
		end
	end
end

-- Zones hand out quests for a later visit: Southshore gives Baron's Demise (level 40) to characters who
-- arrive at 28. A task unlocking RETURN_STEP_GAP levels after its step starts, and less than
-- RETURN_STEP_TAIL levels before the step's maxLevel (or after it), moves to a "Return to" step of
-- the same zone, along with the tasks that follow it in a chain. The return step goes before the
-- first later step for the same races that starts at its level or higher.
addon.RETURN_STEP_GAP = 6
local RETURN_STEP_TAIL = 4

local function taskQuestIds(task)
	return task.questIds or {task.questId}
end

local function racesOverlap(first, second)
	if not first or not second then
		return true
	end
	for _, race in ipairs(first) do
		for _, other in ipairs(second) do
			if race == other then
				return true
			end
		end
	end
	return false
end

-- The guides were written from quest lists that miss many of the server's links (QUEST_PREREQUISITES, from
-- QuestLevels.lua): Icecrown offered A Cold Front Approaches before Into The Wild Green Yonder, and the arrow
-- went to a giver who would not give it yet. A task gets what the server needs and it leaves out: required
-- quests, an "any of" list when it has none of its own, and active parents. Its own waits stay. A task can opt
-- out with ignoreServerPrerequisites.
local unpack = unpack or table.unpack

local function contains(list, value)
	for _, entry in ipairs(list or {}) do
		if entry == value then
			return true
		end
	end
	return false
end

local function addServerPrerequisites(steps)
	local server = addon.QUEST_PREREQUISITES or {}
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			local needs = type(task) == "table" and not task.serverPrerequisitesAdded
				and not task.ignoreServerPrerequisites and server[task.questId]
			if needs then
				task.serverPrerequisitesAdded = true
				local required = {}
				for _, questId in ipairs(task.prerequisiteQuestIds or {}) do
					required[#required + 1] = questId
				end
				for _, questId in ipairs(needs[1]) do
					if questId ~= task.questId and not contains(required, questId)
						and not contains(task.prerequisiteQuestAnyIds, questId) then
						required[#required + 1] = questId
					end
				end
				task.prerequisiteQuestIds = #required > 0 and required or nil
				local anyOf = needs[2]
				if #anyOf > 0 and not (task.prerequisiteQuestAnyIds and #task.prerequisiteQuestAnyIds > 0) then
					local covered = false
					for _, questId in ipairs(anyOf) do
						covered = covered or contains(required, questId)
					end
					if not covered then
						task.prerequisiteQuestAnyIds = {unpack(anyOf)}
					end
				end
				for _, questId in ipairs(needs[3]) do
					if not contains(task.activeParentQuestIds, questId) then
						local active = {unpack(task.activeParentQuestIds or {})}
						active[#active + 1] = questId
						task.activeParentQuestIds = active
					end
				end
			end
		end
	end
end

-- True when every race of `inner` is in `outer` (nil is every race).
local function racesCover(outer, inner)
	if not outer then
		return true
	end
	if not inner then
		return false
	end
	for _, race in ipairs(inner) do
		local found = false
		for _, other in ipairs(outer) do
			found = found or race == other
		end
		if not found then
			return false
		end
	end
	return true
end

-- A quest listed before the step that holds its prerequisite (The Story Thus Far... in Icecrown's step 29,
-- after 12806 in step 30) kept its step open until the later one was done, and the guide went back for it.
-- It moves to the step of its prerequisite: the latest of its required quests, the earliest of "any of".
-- Only steps for all of its races take it, and chains follow, as the loop runs until nothing moves.
local function moveFollowersAfterPrerequisites(steps)
	local changed = true
	while changed do
		changed = false
		local earliest = {}
		for index, step in ipairs(steps) do
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" then
					for _, questId in ipairs(taskQuestIds(task)) do
						earliest[questId] = earliest[questId] or {}
						table.insert(earliest[questId], {index = index, races = task.races or step.races})
					end
				end
			end
		end
		local function firstStep(questId, races)
			for _, entry in ipairs(earliest[questId] or {}) do
				if racesOverlap(entry.races, races) then
					return entry.index
				end
			end
		end
		for index, step in ipairs(steps) do
			for position, task in ipairs(step.tasks or {}) do
				local races = type(task) == "table" and (task.races or step.races)
				local target
				for _, questId in ipairs(type(task) == "table" and task.prerequisiteQuestIds or {}) do
					local found = firstStep(questId, races)
					target = found and math.max(target or found, found) or target
				end
				local anyTarget
				for _, questId in ipairs(type(task) == "table" and task.prerequisiteQuestAnyIds or {}) do
					local found = firstStep(questId, races)
					anyTarget = found and math.min(anyTarget or found, found) or anyTarget
				end
				target = anyTarget and math.max(target or anyTarget, anyTarget) or target
				local destination = target and steps[target]
				if target and target > index and not destination.factionNotice
					and racesCover(destination.races, races) then
					table.remove(step.tasks, position)
					destination.tasks = destination.tasks or {}
					table.insert(destination.tasks, task)
					for _, questId in ipairs(taskQuestIds(task)) do
						for listPosition, listed in ipairs(step.questIds or {}) do
							if listed == questId then
								table.remove(step.questIds, listPosition)
								if destination.questIds then
									table.insert(destination.questIds, questId)
								end
								break
							end
						end
					end
					changed = true
					break
				end
			end
			if changed then
				break
			end
		end
	end
end

local function splitReturnStep(step)
	if step.factionNotice or not step.tasks or not step.minLevel or not step.maxLevel then
		return nil
	end
	-- late: the tasks that unlock too late; moved: those plus their chain followers. Only late tasks set
	-- the return step's level, so splitting a return step again always starts higher and ends.
	local late, moved, movedQuestIds = {}, {}, {}
	local function move(task)
		moved[task] = true
		for _, questId in ipairs(taskQuestIds(task)) do
			movedQuestIds[questId] = true
		end
	end
	for _, task in ipairs(step.tasks) do
		if type(task) == "table" and task.minLevel and task.minLevel >= step.minLevel + addon.RETURN_STEP_GAP
			and task.minLevel > step.maxLevel - RETURN_STEP_TAIL then
			late[task] = true
			move(task)
		end
	end
	local changed = true
	while changed do
		changed = false
		for _, task in ipairs(step.tasks) do
			if type(task) == "table" and not moved[task] then
				for _, questId in ipairs(task.prerequisiteQuestIds or {}) do
					if movedQuestIds[questId] then
						move(task)
						changed = true
						break
					end
				end
			end
		end
	end
	local minLevel, hasRequired
	for task in pairs(moved) do
		hasRequired = hasRequired or not task.optional
	end
	for task in pairs(late) do
		minLevel = math.min(minLevel or task.minLevel, task.minLevel)
	end
	if not hasRequired then
		return nil
	end
	local kept, returnTasks = {}, {}
	for _, task in ipairs(step.tasks) do
		table.insert(moved[task] and returnTasks or kept, task)
	end
	step.tasks = kept
	local keptIds, returnIds
	if step.questIds then
		keptIds, returnIds = {}, {}
		for _, questId in ipairs(step.questIds) do
			table.insert(movedQuestIds[questId] and returnIds or keptIds, questId)
		end
		step.questIds = keptIds
	end
	return {
		returnStep = true,
		zone = step.zone,
		races = step.races,
		minLevel = minLevel,
		maxLevel = math.max(step.maxLevel, minLevel + RETURN_STEP_TAIL),
		questIds = returnIds,
		tasks = returnTasks,
		flightPaths = step.flightPaths,
		waypoints = step.waypoints,
		text = ("Return to %s: these quests were too high for you on your first visit."):format(step.zone or "this zone"),
	}
end

-- Splits the return steps out of every registered guide once all guide files have loaded.
-- Quests after a random-drop quest (Gnomeregan's Return of the Ring after Grime-Encrusted Ring) learn
-- which drop tasks they wait on, so steps do not wait for them either while the drop is not looted.
local function linkRandomDropPrerequisites(steps)
	local dropsByQuestId = {}
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.randomDrop and task.questId then
				dropsByQuestId[task.questId] = {task}
			end
		end
	end
	local changed = true
	while changed do
		changed = false
		for _, step in ipairs(steps) do
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and task.questId and not dropsByQuestId[task.questId] then
					for _, questId in ipairs(task.prerequisiteQuestIds or {}) do
						if dropsByQuestId[questId] then
							task.randomDropPrerequisites = dropsByQuestId[questId]
							dropsByQuestId[task.questId] = dropsByQuestId[questId]
							changed = true
							break
						end
					end
				end
			end
		end
	end
end

-- An optional breadcrumb whose giver is outside its step's zone (James Hyal 1301 from Stormwind, in the
-- Wetlands step) is not worth a trip of its own: it is only mentioned while the player is in the giver's
-- zone, and the quest it leads to closes it (addon.QUEST_BREADCRUMBS, from the server). A task can opt
-- out with onlyInPickupZone = false.
local function markPassingBreadcrumbs(steps)
	local breadcrumbs = addon.QUEST_BREADCRUMBS or {}
	for _, step in ipairs(steps) do
		local stepZones = {}
		for zone in tostring(step.zone or ""):gsub(":.*$", ""):gmatch("[^/]+") do
			stepZones[(zone:gsub("^%s+", ""):gsub("%s+$", ""))] = true
		end
		for _, task in ipairs(step.tasks or {}) do
			local target = type(task) == "table" and breadcrumbs[task.questId]
			if target and task.optional and task.onlyInPickupZone == nil and task.pickupWaypoint
				and not stepZones[task.pickupWaypoint.mapZone] then
				task.onlyInPickupZone = true
				task.breadcrumb = true
				local superseded = task.supersededByQuestIds or {}
				local listed = false
				for _, questId in ipairs(superseded) do
					listed = listed or questId == target
				end
				if not listed then
					superseded[#superseded + 1] = target
				end
				task.supersededByQuestIds = superseded
			end
		end
	end
end

-- A delivery whose next quest (Questie's nextQuestInChain, addon.QUEST_NEXT_IN_CHAIN) is taken or done has no point
-- left, even where the server does not call it a breadcrumb: Ziz Fizziks (1483) sends the player from Ratchet to Ziz
-- for Super Reaper 6000 (1093). With that chain taken without it, Gerenzo Wrenchwhistle in the log, the arrow still
-- went to Ratchet for Ziz Fizziks.
local function linkLeadIns(steps)
	local nextInChain = addon.QUEST_NEXT_IN_CHAIN or {}
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			local following = type(task) == "table" and task.questId and nextInChain[task.questId]
			if following then
				local superseded = task.supersededByQuestIds or {}
				local listed = false
				for _, other in ipairs(superseded) do
					listed = listed or other == following
				end
				if not listed then
					superseded[#superseded + 1] = following
				end
				task.supersededByQuestIds = superseded
			end
		end
	end
end

-- The same quest from several givers (addon.QUEST_ALTERNATIVES: one title, one reward item) is done once: with
-- Argent Dawn Commission done at Chillwind Camp (5401), the arrow went to Light's Hope for 5503.
local function linkAlternativeQuests(steps)
	local alternatives = addon.QUEST_ALTERNATIVES or {}
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			local others = type(task) == "table" and alternatives[task.questId]
			if others then
				local superseded = task.supersededByQuestIds or {}
				for _, other in ipairs(others) do
					local listed = false
					for _, questId in ipairs(superseded) do
						listed = listed or questId == other
					end
					if not listed then
						superseded[#superseded + 1] = other
					end
				end
				task.supersededByQuestIds = superseded
			end
		end
	end
end

-- Timed quests (MacKreel's Moonshine, 15 minutes) say so before they are taken, so the player can
-- set off when ready; the tracker counts down once they are in the log (addon.QUEST_TIME_LIMITS).
local function noteTimedQuests(steps)
	local limits = addon.QUEST_TIME_LIMITS or {}
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			local seconds = type(task) == "table" and limits[task.questId]
			if seconds and not task.timeLimit then
				task.timeLimit = seconds
				local minutes = math.floor(seconds / 60 + 0.5)
				local note = ("Timed quest: %d minutes from when you take it."):format(minutes)
				task.notice = task.notice and (task.notice .. " " .. note) or note
			end
		end
	end
end

local function addNotice(task, note)
	task.notice = task.notice and (task.notice .. " " .. note) or note
end

-- Quests that need an elite out in the world say so (addon.QUEST_ELITES, from the server): Colonel
-- Kurzen is a level 40 elite, which the quest level alone does not tell.
local function noteEliteQuests(steps)
	local elites = addon.QUEST_ELITES or {}
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			local elite = type(task) == "table" and elites[task.questId]
			if elite and not task.eliteNoted then
				task.eliteNoted = true
				addNotice(task, ("%s is a level %d elite: bring a group."):format(elite[1], elite[2]))
			end
			-- The server's suggested group (quest_template.SuggestedGroupNum, addon.QUEST_GROUP_SIZE): Big Game
			-- Hunter (King Bangalash) is made for 3 players.
			local players = type(task) == "table" and addon.QUEST_GROUP_SIZE and addon.QUEST_GROUP_SIZE[task.questId]
			if players and not task.groupNoted then
				task.groupNoted = true
				if not (task.notice and task.notice:lower():find("group", 1, true)) then
					addNotice(task, ("Group quest: %d players."):format(players))
				else
					addNotice(task, ("Made for %d players."):format(players))
				end
			end
		end
	end
end

-- Repeatable quests (addon.QUEST_REPEATABLE) never reach the server's list of completed quests: the guide offered
-- Rage of Ages again and again after it was handed in. Handed in once, they are done for the guide.
local function markRepeatableQuests(steps)
	local repeatable = addon.QUEST_REPEATABLE or {}
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and repeatable[task.questId] then
				task.completeOnce = true
			end
		end
	end
end

local REPUTATION_RANKS = {{42000, "Exalted"}, {21000, "Revered"}, {9000, "Honored"}, {3000, "Friendly"},
	{0, "Neutral"}, {-3000, "Unfriendly"}, {-6000, "Hostile"}, {-42000, "Hated"}}

local function reputationRank(value)
	for _, rank in ipairs(REPUTATION_RANKS) do
		if value >= rank[1] then
			return rank[2]
		end
	end
	return "Hated"
end

-- Quests that need a reputation say so (addon.QUEST_REPUTATION): "Needs Friendly with Timbermaw Hold.",
-- or "Only while below Neutral with Booty Bay." for Traitor to the Bloodsail.
local function noteReputationQuests(steps)
	local requirements = addon.QUEST_REPUTATION or {}
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			local requirement = type(task) == "table" and requirements[task.questId]
			if requirement and not task.reputationNoted then
				task.reputationNoted = true
				if requirement[1] then
					addNotice(task, ("Needs %s with %s."):format(reputationRank(requirement[2]), requirement[1]))
				end
				if requirement[3] then
					addNotice(task, ("Only while below %s with %s."):format(reputationRank(requirement[4]), requirement[3]))
				end
			end
		end
	end
end

-- A quest worth doing only together with another (doWithQuestId) waits until that one opens: The Hidden
-- Key's strongbox is in the cave Colonel Kurzen opens at 35, so going in for the key alone wastes a trip.
local function alignCompanionQuests(steps)
	local byQuestId = {}
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId then
				byQuestId[task.questId] = task
			end
		end
	end
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			local companion = type(task) == "table" and task.doWithQuestId and byQuestId[task.doWithQuestId]
			if companion and not task.companionAligned then
				task.companionAligned = true
				task.companionTask = companion
				task.minLevel = math.max(task.minLevel or 1, companion.minLevel or 1)
				addNotice(task, ("Do it together with %s: same place."):format(
					(companion.text:gsub("%s*%(%d+%)%s*$", ""))))
			end
		end
	end
end

-- Objective spots from the server's spawns (addon.QUEST_OBJECTIVE_SPOTS, tools/guides/objective_spots.py): a rare at
-- one of several places gets them all (Bhag'thera had three, the guide one), and objectives in different places get a
-- spot each where the guide had one for all (The Night Watch's Skeletal Fiends at Raven Hill, Horrors at Tranquil
-- Gardens). The guide's own spots for other objectives stay.
local function applyObjectiveSpots(steps)
	local spots = addon.QUEST_OBJECTIVE_SPOTS
	for _, step in ipairs(spots and steps or {}) do
		for _, task in ipairs(step.tasks or {}) do
			local list = type(task) == "table" and task.questId and spots[task.questId]
			if list and not task.objectiveSpotsApplied then
				task.objectiveSpotsApplied = true
				local function covers(text)
					for _, spot in ipairs(list) do
						if text and (spot[1]:find(text, 1, true) or text:find(spot[1], 1, true)) then
							return true
						end
					end
					return false
				end
				local waypoints, places = {}, {}
				for _, destination in ipairs(task.objectiveWaypoints or {}) do
					if not covers(destination.objectiveText) then
						waypoints[#waypoints + 1] = destination
					end
				end
				for _, spot in ipairs(list) do
					places[spot[1]] = (places[spot[1]] or 0) + 1
					waypoints[#waypoints + 1] = {objectiveText = spot[1],
						waypoint = {continent = spot[2], mapZone = spot[3], text = spot[1], x = spot[4], y = spot[5]}}
				end
				task.objectiveWaypoints = waypoints
				for text, count in pairs(places) do
					if count > 1 then
						addNotice(task, ("%s is found in %d places: the arrow takes the nearest."):format(text, count))
					end
				end
			end
		end
	end
end

-- What a quest asks for, fetched first (addon.QUEST_PREPARATIONS, from the server): a quest only handed in (Locked
-- Away's outhouse asks for a key) goes to where its items are found, then to the hand-in; a quest whose item is made
-- from another (Two Halves Become One) goes to where that one is found, and gets a button to use it. A task's own
-- preparation wins.
local function applyPreparations(steps)
	local data = addon.QUEST_PREPARATIONS
	for _, step in ipairs(data and steps or {}) do
		for _, task in ipairs(step.tasks or {}) do
			local entry = type(task) == "table" and task.questId and not task.preparation and data[task.questId]
			if entry then
				local handInOnly, items = entry[1], {}
				for _, wanted in ipairs(entry[2]) do
					for _, place in ipairs(wanted[2]) do
						items[#items + 1] = {itemId = wanted[1], waypoint = {continent = place[1], mapZone = place[2],
							x = place[3], y = place[4], text = place[5]}}
					end
				end
				task.preparation = {items = items, finish = handInOnly and (task.turninWaypoint or task.pickupWaypoint) or nil}
				if not handInOnly and not task.useItemId and #entry[2] == 1 then
					task.useItemId = entry[2][1][1]
				end
			end
		end
	end
end

-- An item a profession makes and nothing else gives well (addon.QUEST_CRAFTED_ITEMS): the quest says to buy or make
-- it, and the arrow no longer goes after the rare that drops it now and then. Chasing A-Me 01 sent the player from
-- Un'Goro Crater to Clunk in Searing Gorge, at 4%, for a Mithril Casing any Engineer makes.
local function noteCraftedItems(steps)
	local data = addon.QUEST_CRAFTED_ITEMS
	for _, step in ipairs(data and steps or {}) do
		for _, task in ipairs(step.tasks or {}) do
			local items = type(task) == "table" and task.questId and not task.craftedNoted and data[task.questId]
			if items then
				task.craftedNoted = true
				local names = {}
				for _, entry in ipairs(items) do
					local name, profession = entry[2], entry[3]
					names[name] = true
					addNotice(task, ("%s is made by %s: buy it at the Auction House, or have someone with %s make it.")
						:format(name, profession, profession))
				end
				if task.objectiveWaypoint and names[task.objectiveWaypoint.text] then
					task.objectiveWaypoint = nil
				end
				if task.objectiveWaypoints then
					local kept = {}
					for _, objective in ipairs(task.objectiveWaypoints) do
						if not (names[objective.objectiveText] or (objective.waypoint and names[objective.waypoint.text])) then
							kept[#kept + 1] = objective
						end
					end
					task.objectiveWaypoints = #kept > 0 and kept or nil
				end
			end
		end
	end
end

-- A quest NPC walking a long route says so (addon.QUEST_ROUTE_NOTES), unless the guide's notice names it already.
local function noteWalkingNpcs(steps)
	local notes = addon.QUEST_ROUTE_NOTES
	for _, step in ipairs(notes and steps or {}) do
		for _, task in ipairs(step.tasks or {}) do
			local route = type(task) == "table" and task.questId and notes[task.questId]
			if route and not task.routeNoted and not (task.notice and task.notice:find(route[1], 1, true)) then
				task.routeNoted = true
				addNotice(task, route[2])
			end
		end
	end
end

-- The Eastern Kingdoms guide keeps to its continent: quests sending the player to Kalimdor (Akiris by the Bundle to
-- Theramore, Cortello's Riddle to Dustwallow Marsh, the Kalimdor Kocktail, the New Frontier leads to Darnassus) made
-- too much trouble on the way. In the log they are listed as quests outside the guide.
local KALIMDOR = 1
local STAYS_OFF = {eastern_kingdoms = KALIMDOR}

-- Removed tasks are kept on the step (step.removedTasks, step.allTasks in their order), so a guide going on to that
-- continent can take back the ones it needs (restoreNeededTasks).
local function removeTasks(steps, drop)
	local dropped = {}
	for _, step in ipairs(steps) do
		local kept = {}
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId and drop(task) then
				dropped[task.questId] = true
				step.allTasks = step.allTasks or {(table.unpack or unpack)(step.tasks)}
				step.removedTasks = step.removedTasks or {}
				step.removedTasks[task] = true
			else
				kept[#kept + 1] = task
			end
		end
		if #kept < #(step.tasks or {}) then
			step.tasks = kept
			local questIds = {}
			for _, questId in ipairs(step.questIds or {}) do
				if not dropped[questId] then
					questIds[#questIds + 1] = questId
				end
			end
			step.questIds = step.questIds and questIds
		end
	end
	return dropped
end

-- Quests that wait for a dropped one would never open (Fool's Stout after Report Back to Fizzlebub in Thousand
-- Needles): they go too, once the server's prerequisites are on the tasks.
local function dropFollowersOfDropped(guide, steps)
	local dropped = guide.droppedQuestIds
	while dropped and next(dropped) do
		local more = removeTasks(steps, function(task)
			for _, questId in ipairs(task.prerequisiteQuestIds or {}) do
				if dropped[questId] then
					return true
				end
			end
			local anyOf = task.prerequisiteQuestAnyIds
			if anyOf and #anyOf > 0 then
				for _, questId in ipairs(anyOf) do
					if not dropped[questId] then
						return false
					end
				end
				return true
			end
			return false
		end)
		for questId in pairs(more) do
			guide.droppedQuestIds[questId] = true
		end
		dropped = more
	end
end

local function dropOtherContinentTasks(guide, guideId, steps)
	local away = STAYS_OFF[guideId]
	if not away then
		return
	end
	local function goesAway(task)
		-- Objectives the server has on the other continent, where the task has no waypoint for them: A Little Slime
		-- Goes a Long Way, given in Ironforge, fills its jars on oozes in Felwood.
		local continents = addon.QUEST_OBJECTIVE_CONTINENTS
		if continents and task.questId and continents[task.questId] == away then
			return true
		end
		for _, key in ipairs({"pickupWaypoint", "objectiveWaypoint", "turninWaypoint"}) do
			if task[key] and task[key].continent == away then
				return true
			end
		end
		for _, destination in ipairs(task.objectiveWaypoints or {}) do
			if destination.waypoint and destination.waypoint.continent == away then
				return true
			end
		end
		return false
	end
	guide.droppedQuestIds = removeTasks(steps, goesAway)
	for _, step in ipairs(steps) do
		for task in pairs(step.removedTasks or {}) do
			task.goesAway = guideId
		end
	end
	-- Quests only the other continent's guides have count as dropped too, so what waits for them goes:
	-- An OOX of Your Own waited for Rescue OOX-17/TN! (Tanaris) and OOX-22/FE! (Feralas), which the Eastern
	-- Kingdoms guide never had, and left the arrow with nothing but that wait.
	local here = {}
	for _, step in ipairs(steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId then
				here[task.questId] = true
			end
		end
	end
	for otherId, other in pairs(addon.guides or {}) do
		if otherId ~= guideId then
			for _, step in ipairs(other.steps or {}) do
				for _, task in ipairs(step.tasks or {}) do
					if type(task) == "table" and task.questId and not here[task.questId] and goesAway(task) then
						guide.droppedQuestIds[task.questId] = true
					end
				end
			end
		end
	end
end

-- The factions a task is for (its own races, else its step's): prerequisites count per faction, since Alliance and
-- Horde steps share quests (Rescue OOX-22/FE is in Camp Mojache's step only, so An OOX of Your Own never opens for
-- the Alliance).
local FACTIONS = {"Alliance", "Horde"}
local function taskFactions(step, task)
	local races = type(task) == "table" and task.races or step.races
	if not races then
		return {Alliance = true, Horde = true}
	end
	local factions = {}
	for _, race in ipairs(races) do
		local faction = addon.RACE_FACTIONS[race]
		if faction then factions[faction] = true end
	end
	return factions
end

-- Quests the steps hold, per faction (present[questId][faction]), and the prerequisites they miss (needed[questId][faction]).
local function questsByFaction(steps, include)
	local present, needed = {}, {}
	for index, step in ipairs(steps) do
		if not include or include(index) then
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and task.questId then
					present[task.questId] = present[task.questId] or {}
					for faction in pairs(taskFactions(step, task)) do present[task.questId][faction] = true end
				end
			end
		end
	end
	return present, needed
end

local function addNeeded(steps, include, present, needed)
	for index, step in ipairs(steps) do
		if not include or include(index) then
			for _, task in ipairs(step.tasks or {}) do
				for _, questId in ipairs(type(task) == "table" and task.prerequisiteQuestIds or {}) do
					for faction in pairs(taskFactions(step, task)) do
						if not (present[questId] and present[questId][faction]) then
							-- The lowest level a step waiting for it opens at.
							needed[questId] = needed[questId] or {}
							needed[questId][faction] = math.min(needed[questId][faction] or math.huge, step.minLevel or 0)
						end
					end
				end
			end
		end
	end
end

-- A task going to the other continent comes back only for a quest whose step opens no earlier than its own: Felnok
-- Steelspring (Burning Steppes) for Chillwind Horns in Winterspring, but not the Fragments of the Past chain, from
-- the Plaguelands at 53 back to Azshara for Remorseful Highborne, whose Winterspring step the guide has done by then.
local function opensFor(task, factions, present, needed, level)
	for faction in pairs(factions) do
		local neededAt = needed[task.questId] and needed[task.questId][faction]
		if neededAt and (not task.goesAway or (level or 0) <= neededAt) then
			return true
		end
	end
	if task.goesAway then
		return false
	end
	for faction in pairs(factions) do
		for _, questId in ipairs(task.prerequisiteQuestIds or {}) do
			if not (present[questId] and present[questId][faction]) then
				return false
			end
		end
		local anyOf, found = task.prerequisiteQuestAnyIds, false
		for _, questId in ipairs(anyOf or {}) do
			found = found or (present[questId] and present[questId][faction]) or false
		end
		if anyOf and #anyOf > 0 and not found then
			return false
		end
	end
	return true
end

-- A guide going on to the other continent takes back the tasks removed for going there that its quests need, and
-- the ones removed for waiting on those: Loramus in Azshara waits for The Demon Hunter, which Eastern Kingdoms had
-- left out for its hand-in in Azshara, and neither guide had it, so the Azshara chain never opened. Steps are shared
-- between the guides, so a step's tasks come back for every guide that has it.
local function restoreNeededTasks(guides)
	local changed = true
	while changed do
		changed = false
		-- A task comes back only if it opens in every guide with its step: Dream Dust in the Swamp waits for a
		-- Thousand Needles quest Kalimdor has and Eastern Kingdoms does not.
		local verdict, steps = {}, {}
		for guideId, guide in pairs(guides) do
			local guideSteps = guide.continuesInto and guide.steps or {}
			local present, needed = questsByFaction(guideSteps)
			addNeeded(guideSteps, nil, present, needed)
			for _, step in ipairs(guideSteps) do
				for task in pairs(step.removedTasks or {}) do
					-- Only where the guide that left it out goes over anyway: The Demon Hunter, from the Blasted Lands at
					-- 45, took a level 46 to Azshara before Eastern Kingdoms crosses at 47.
					local open = opensFor(task, taskFactions(step, task), present, needed, step.minLevel)
						and not (task.goesAway == guideId and step.minLevel < (guide.continuesInto.fromLevel or 0))
					if verdict[task] == nil then
						verdict[task], steps[#steps + 1] = open, step
					else
						verdict[task] = verdict[task] and open
					end
				end
			end
		end
		local seen = {}
		for _, step in ipairs(steps) do
			local back = {}
			for task in pairs(not seen[step] and step.removedTasks or {}) do
				if verdict[task] then back[task] = true end
			end
			seen[step] = true
			if next(back) then
				changed = true
				-- Each goes back after the task it followed, into the tasks as they are now: tasks moved since (to a
				-- return step, after their prerequisites) stay where they went.
				for position, task in ipairs(step.allTasks) do
					if back[task] then
						step.removedTasks[task] = nil
						local at = 1
						for earlier = position - 1, 1, -1 do
							local found
							for index, other in ipairs(step.tasks) do
								if other == step.allTasks[earlier] then found = index break end
							end
							if found then at = found + 1 break end
						end
						table.insert(step.tasks, at, task)
						if step.questIds then step.questIds[#step.questIds + 1] = task.questId end
					end
				end
				for task in pairs(back) do
					for _, guide in pairs(guides) do
						if guide.droppedQuestIds then guide.droppedQuestIds[task.questId] = nil end
					end
				end
			end
		end
	end
end

function addon:FinalizeGuides()
	-- The levels quests open at come from the character's setting, which is only loaded by now.
	local lead = tonumber(state.db and state.db.questLevelLead)
	self.QUEST_LEVEL_LEAD = lead and math.max(1, math.min(10, math.floor(lead))) or self.DEFAULT_QUEST_LEVEL_LEAD
	for guideId, guide in pairs(self.guides or {}) do
		if not guide.finalized and guide.steps then
			guide.finalized = true
			local steps = guide.steps
			raiseTaskLevels(steps)
			linkRandomDropPrerequisites(steps)
			markPassingBreadcrumbs(steps)
			linkLeadIns(steps)
			linkAlternativeQuests(steps)
			noteTimedQuests(steps)
			noteEliteQuests(steps)
			markRepeatableQuests(steps)
			noteReputationQuests(steps)
			alignCompanionQuests(steps)
			applyObjectiveSpots(steps)
			applyPreparations(steps)
			noteCraftedItems(steps)
			noteWalkingNpcs(steps)
			addServerPrerequisites(steps)
			-- Removed only now, so the tasks a continuing guide takes back (restoreNeededTasks) are finished like the rest.
			dropOtherContinentTasks(guide, guideId, steps)
			dropFollowersOfDropped(guide, steps)
			moveFollowersAfterPrerequisites(steps)
			local index = 1
			while index <= #steps do
				local returnStep = splitReturnStep(steps[index])
				if returnStep then
					local insertAt = #steps + 1
					for later = index + 1, #steps do
						local step = steps[later]
						if step.minLevel and step.minLevel >= returnStep.minLevel and not step.factionNotice
							and racesOverlap(step.races, returnStep.races) then
							insertAt = later
							break
						end
					end
					table.insert(steps, insertAt, returnStep)
				end
				index = index + 1
			end
			-- Again for prerequisites a return step took: Theldurin the Lost follows Myzrael's Allies there.
			moveFollowersAfterPrerequisites(steps)
		end
	end
	-- A guide that continues into another (guide.continuesInto = {guide = id, fromLevel = n}) gets that guide's
	-- steps from that level after its own, finished as they are there: Eastern Kingdoms ends with the Plaguelands'
	-- quests at 57, and a level 56 had nothing left, while Un'Goro Crater, Felwood and Winterspring had plenty.
	-- Appended, so the saved step numbers stay; the step order already moves on from a step waiting for its level.
	-- Only the other guide's own steps: Kalimdor continues into Eastern Kingdoms too, and must not get its own
	-- steps back from there.
	for _, guide in pairs(self.guides or {}) do
		guide.ownStepCount = guide.ownStepCount or #(guide.steps or {})
	end
	for _, guide in pairs(self.guides or {}) do
		local continues = guide.continuesInto
		local other = continues and self.guides[continues.guide]
		if other and not guide.continued and guide.steps then
			guide.continued = true
			local taken = {}
			for index = 1, other.ownStepCount or 0 do
				local step = other.steps[index]
				taken[index] = not step.factionNotice and step.minLevel and step.minLevel >= (continues.fromLevel or 0)
			end
			-- And the earlier steps with the quests those need first: Kalimdor took Duskwood's level 20 step from 18, but
			-- not the level 17 one with Raven Hill and The Hermit, so Jitters' Growling Gut and Supplies from Darkshire
			-- never opened and eleven quests were left. Repeated, for prerequisites of the steps pulled in.
			local changed = true
			while changed do
				changed = false
				local function isTaken(index) return taken[index] end
				local present, needed = questsByFaction(guide.steps)
				local more = questsByFaction(other.steps, isTaken)
				for questId, factions in pairs(more) do
					present[questId] = present[questId] or {}
					for faction in pairs(factions) do present[questId][faction] = true end
				end
				addNeeded(other.steps, isTaken, present, needed)
				for index = 1, other.ownStepCount or 0 do
					local step = other.steps[index]
					if not taken[index] and not step.factionNotice and step.minLevel then
						for _, task in ipairs(step.tasks or {}) do
							local wanted = type(task) == "table" and needed[task.questId]
							for faction in pairs(wanted and taskFactions(step, task) or {}) do
								if wanted[faction] then
									taken[index], changed = true, true
								end
							end
						end
					end
				end
			end
			for index = 1, other.ownStepCount or 0 do
				local step = other.steps[index]
				if taken[index] then
					-- A step taken for its prerequisites opens from the level the guide continues at too, through a view
					-- of it: else a level 16 Night Elf went to Redridge for the Elwynn errands. Writes reach the step.
					local fromLevel = continues.fromLevel or 0
					if step.minLevel < fromLevel then
						step = setmetatable({}, {
							__index = function(_, key)
								if key == "minLevel" then return fromLevel end
								if key == "sourceStep" then return other.steps[index] end
								return other.steps[index][key]
							end,
							__newindex = other.steps[index],
						})
					end
					table.insert(guide.steps, step)
					-- A quest the guide dropped for leading to Kalimdor is no longer one to abandon once a
					-- continued step has it.
					for _, task in ipairs(step.tasks or {}) do
						if type(task) == "table" and task.questId and guide.droppedQuestIds then
							guide.droppedQuestIds[task.questId] = nil
						end
					end
				end
			end
		end
	end
	restoreNeededTasks(self.guides or {})
end

function addon:RegisterGuide(guide)
	self.guides = self.guides or {}
	self.guides[guide.id] = guide
end

local KALIMDOR_START_RACES = {NightElf = true, Draenei = true, Orc = true, Troll = true, Tauren = true}

-- The guide a new character starts with: its race's starting continent. Death Knights start at level
-- 55 in Acherus, beyond the Kalimdor route, so they get Eastern Kingdoms and its Plaguelands steps.
function addon:GetDefaultGuideId()
	local playerClass = UnitClass and select(2, UnitClass("player"))
	if playerClass == "DEATHKNIGHT" then
		return "eastern_kingdoms"
	end
	local playerRace = UnitRace and select(2, UnitRace("player"))
	return KALIMDOR_START_RACES[playerRace] and "kalimdor" or "eastern_kingdoms"
end

-- Guide IDs in display order: guide.order first (leveling guides have none, so they come before the
-- dungeon guides), then by title. Guides limited by `races` to the other faction are left out.
function addon:GetGuideIds()
	local playerRace
	if UnitRace then
		playerRace = select(2, UnitRace("player"))
	end
	local playerFaction = addon.RACE_FACTIONS[playerRace]
	local guideIds = {}
	for guideId, guide in pairs(self.guides or {}) do
		local visible = not guide.races or not playerFaction
		for _, race in ipairs(guide.races or {}) do
			visible = visible or addon.RACE_FACTIONS[race] == playerFaction
		end
		if visible then
			table.insert(guideIds, guideId)
		end
	end
	table.sort(guideIds, function(left, right)
		local leftGuide, rightGuide = self.guides[left], self.guides[right]
		if (leftGuide.order or 0) ~= (rightGuide.order or 0) then
			return (leftGuide.order or 0) < (rightGuide.order or 0)
		end
		return (leftGuide.title or left):lower() < (rightGuide.title or right):lower()
	end)
	return guideIds
end

-- Adds tasks to an existing step, found by its zone text and the faction its races belong to ("Alliance",
-- "Horde", or nil for a step open to all). Quests found missing later (Western Plaguelands' Scholomance
-- errands) go into the step they belong to without editing that zone's generated file. Fails loudly when
-- the step is not there, so a renamed step shows up in the tests.
function addon:AddTasksToStep(guideId, zone, faction, tasks)
	local guide = self.guides and self.guides[guideId]
	assert(guide, "Register the guide before adding tasks to it: " .. guideId)
	for _, step in ipairs(guide.steps) do
		local stepFaction = step.races and addon.RACE_FACTIONS[step.races[1]]
		if step.zone == zone and stepFaction == faction then
			step.tasks = step.tasks or {}
			step.questIds = step.questIds or {}
			for _, task in ipairs(tasks) do
				table.insert(step.tasks, task)
				if type(task) == "table" and task.questId then
					table.insert(step.questIds, task.questId)
				end
			end
			return step
		end
	end
	error(("No %s step %q in guide %s"):format(faction or "shared", zone, guideId))
end

function addon:RegisterGuideSection(guideId, steps)
	local guide = self.guides and self.guides[guideId]
	assert(guide, "Register the guide before its sections: " .. guideId)
	for _, step in ipairs(steps) do
		table.insert(guide.steps, step)
	end
end

-- Redraws the tracker and, when it is open, the guide window. Unless keepWaypoint is set,
-- the automatic waypoint is picked again as well.
function addon:RefreshGuide(keepWaypoint)
	self.Tracker.update()
	self.GuideFrame.refreshIfShown()
	if not keepWaypoint then
		self:AutoWaypoint()
	end
end

local function scanQuestStarterItems()
	return addon.QuestItems.Scan()
end

-- Bursts of events are handled once: in a dungeon a loot spree fires BAG_UPDATE for every bag slot, plus
-- CHAT_MSG_LOOT, QUEST_LOG_UPDATE and party members' UNIT_QUEST_LOG_CHANGED, and each one scanned the bags'
-- tooltips, re-rated gear and rebuilt the tracker and the arrow: lag spikes, and addon memory past 50 MB.
-- The work they ask for is gathered and done once, REFRESH_DELAY seconds after the first of them.
local REFRESH_DELAY = 0.3
local pendingWork = {}
local refreshFrame

local function runPendingWork()
	local work = pendingWork
	pendingWork = {}
	addon.QuestState.invalidateFrameCache()
	if work.scan then
		scanQuestStarterItems()
	end
	if work.gear and addon.GearUpgrades then
		addon.GearUpgrades:Refresh()
	end
	if work.refresh then
		addon:RefreshGuide(not work.waypoint)
	end
end

-- work: scan (quest starter items in the bags), gear (the upgrade advisor), refresh (tracker and guide window),
-- waypoint (the automatic arrow too).
function addon:ScheduleRefresh(work)
	for key, wanted in pairs(work) do
		if wanted then
			pendingWork[key] = true
		end
	end
	if not CreateFrame then
		runPendingWork()
		return
	end
	if not refreshFrame then
		refreshFrame = CreateFrame("Frame")
		refreshFrame:Hide()
		refreshFrame:SetScript("OnUpdate", function(frame, elapsed)
			frame.wait = frame.wait - elapsed
			if frame.wait <= 0 then
				frame:Hide()
				runPendingWork()
			end
		end)
	end
	if not refreshFrame:IsShown() then
		refreshFrame.wait = REFRESH_DELAY
		refreshFrame:Show()
	end
end

-- Runs what is waiting now (tests, and before reading the tracker in a report).
function addon:FlushRefresh()
	if refreshFrame then
		refreshFrame:Hide()
	end
	if next(pendingWork) then
		runPendingWork()
	end
end

local function normalizeQuestTitle(title)
	local normalizedTitle = title:lower()
	local previousTitle
	repeat
		previousTitle = normalizedTitle
		normalizedTitle = normalizedTitle:gsub("%s*%(%d+%)%s*$", "")
	until normalizedTitle == previousTitle
	return normalizedTitle
end

local function taskMatchesQuestTitle(taskTitle, questTitle)
	local normalizedTaskTitle = normalizeQuestTitle(taskTitle)
	local normalizedQuestTitle = normalizeQuestTitle(questTitle)
	return normalizedTaskTitle == normalizedQuestTitle
		or normalizedTaskTitle:sub(1, #normalizedQuestTitle + 1) == normalizedQuestTitle .. ":"
end

-- The guide task for a quest title that is in the wanted state: "pickup" to accept it,
-- "turnin" to hand it in. Player choices between alternative quests are never picked up.
-- A quest the level lead holds back although the server offers it (Filthy Paws, level 15, at 11 with +2): the
-- tracker says to take it now for later, so it is accepted like a quest to pick up.
local function isHeldBackByLead(task)
	local level = UnitLevel and UnitLevel("player") or 1
	return task.serverMinLevel and task.minLevel and level >= task.serverMinLevel and level < task.minLevel
		and addon.QuestState.getQuestTaskState(task) == "locked" and addon.QuestState.areTaskPrerequisitesMet(task)
		and addon.QuestState.hasRoomForLater()
end

local function findGuideQuestTask(questTitle, wantedStatus)
	wantedStatus = wantedStatus or "pickup"
	if not state.activeGuide or not questTitle or questTitle == "" then
		return nil
	end
	for _, step in ipairs(state.activeGuide.steps) do
		if addon.Steps.stepIsRaceAvailable(step) then
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table"
					and addon.QuestState.taskIsPlayerRaceAvailable(task)
					and not (wantedStatus == "pickup" and task.manualChoice)
					and task.text
					and (task.questId or task.questIds)
					and taskMatchesQuestTitle(task.text, questTitle)
					and (addon.QuestState.getQuestTaskState(task) == wantedStatus
						or wantedStatus == "pickup" and isHeldBackByLead(task)) then
					return task
				end
			end
		end
	end
end

-- The quest titles of a gossip quest list. The number of values per quest differs between
-- client builds, so take the strings in order instead of assuming a fixed stride.
local function gossipQuestTitles(...)
	local titles = {}
	for index = 1, select("#", ...) do
		local value = select(index, ...)
		if type(value) == "string" then
			titles[#titles + 1] = value
		end
	end
	return titles
end

-- The quest giver's window lists what the server offers. A guide quest to pick up there that is missing from it
-- cannot be taken: Argent Officer Pureheart offered only the Scourgestone quests, not Argent Dawn Commission, and the
-- arrow kept pointing at him. The guide skips such a quest and says so; /aq restore brings it back. Only quests the
-- player is level enough for by the server's own minimum, and not grey, so nothing the server merely hides is lost.
local outgrownNoted = {}
-- A quest whose prerequisite was handed in this session may not be in the giver's window yet: the window can still
-- show the list from before the hand-in (Prospector Remtravel and The Absent Minded Prospector's escort).
local function handedInJustNow(task)
	for _, prerequisite in ipairs(task.prerequisiteQuestIds or {}) do
		if addon.QuestState.wasHandedInThisSession(prerequisite) then
			return true
		end
	end
	return false
end
local function skipQuestsNotOffered(titles)
	local npcName = UnitName and UnitName("npc")
	if not npcName or not state.activeGuide or not state.db or not state.db.skippedQuests then
		return
	end
	local level = UnitLevel and UnitLevel("player") or 1
	local QuestState = addon.QuestState
	for _, step in ipairs(state.activeGuide.steps) do
		for _, task in ipairs(addon.Steps.stepIsRaceAvailable(step) and step.tasks or {}) do
			local questId = type(task) == "table" and task.questId
			local giver = questId and task.pickupWaypoint and (task.pickupWaypoint.title or task.pickupWaypoint.text)
			-- A quest the player has outgrown (above its MaxLevel) says so, once a session, instead of "does not offer":
			-- Gryphon Master Talonaxe's Witherbark Cruelty stops at 49.
			local maxLevel = giver == npcName and addon.QUEST_MAX_LEVELS and addon.QUEST_MAX_LEVELS[questId]
			if maxLevel and level > maxLevel and task.text and not outgrownNoted[questId]
				and not QuestState.isQuestCompleted(questId) and not QuestState.findQuestLogEntry(questId) then
				outgrownNoted[questId] = true
				addon:Print(("%s is for levels up to %d: at %d you have outgrown it, and the guide leaves it out."):format(
					(task.text:gsub("%s*%(%d+%)$", "")), maxLevel, level))
			end
			if giver == npcName and task.text and QuestState.taskIsPlayerRaceAvailable(task)
				and (task.serverMinLevel or task.minLevel or 1) <= level and not QuestState.isQuestTrivial(questId)
				and QuestState.getQuestTaskState(task) == "pickup" and not state.db.skippedQuests[questId]
				and not handedInJustNow(task) then
				local offered = false
				for _, title in ipairs(titles) do
					offered = offered or taskMatchesQuestTitle(task.text, title)
				end
				if not offered then
					state.db.skippedQuests[questId] = true
					addon:Print(("%s does not offer %s: skipped. /aq restore %d brings it back."):format(npcName,
						(task.text:gsub("%s*%(%d+%)$", "")), questId))
					if addon.RefreshGuide then
						addon:RefreshGuide()
					end
				end
			end
		end
	end
end
addon.skipQuestsNotOffered = skipQuestsNotOffered

local function isAutoAcceptEnabled()
	return state.db and state.db.autoAcceptQuests and state.activeGuide
end

local function isAutoTurnInEnabled()
	return state.db and state.db.autoTurnInQuests and state.activeGuide
end

-- Quest greeting (several quests at one NPC): hand in ready guide quests first, then accept.
function addon:OnQuestGreeting()
	if GetNumAvailableQuests and GetAvailableTitle and GetNumActiveQuests and GetActiveTitle then
		local titles = {}
		for questIndex = 1, GetNumAvailableQuests() do titles[#titles + 1] = GetAvailableTitle(questIndex) end
		for questIndex = 1, GetNumActiveQuests() do titles[#titles + 1] = GetActiveTitle(questIndex) end
		skipQuestsNotOffered(titles)
	end
	if isAutoTurnInEnabled() and GetNumActiveQuests and GetActiveTitle and SelectActiveQuest then
		for questIndex = 1, GetNumActiveQuests() do
			if findGuideQuestTask(GetActiveTitle(questIndex), "turnin") then
				SelectActiveQuest(questIndex)
				return
			end
		end
	end
	if not isAutoAcceptEnabled() or not GetNumAvailableQuests or not GetAvailableTitle or not SelectAvailableQuest then
		return
	end
	for questIndex = 1, GetNumAvailableQuests() do
		if findGuideQuestTask(GetAvailableTitle(questIndex), "pickup") then
			SelectAvailableQuest(questIndex)
			return
		end
	end
end

-- Gossip window: hand in ready guide quests first, then accept new ones.
function addon:OnGossipShow()
	if GetGossipAvailableQuests and GetGossipActiveQuests then
		local titles = gossipQuestTitles(GetGossipAvailableQuests())
		for _, title in ipairs(gossipQuestTitles(GetGossipActiveQuests())) do titles[#titles + 1] = title end
		skipQuestsNotOffered(titles)
	end
	if isAutoTurnInEnabled() and GetGossipActiveQuests and SelectGossipActiveQuest then
		for questIndex, questTitle in ipairs(gossipQuestTitles(GetGossipActiveQuests())) do
			if findGuideQuestTask(questTitle, "turnin") then
				SelectGossipActiveQuest(questIndex)
				return
			end
		end
	end
	if not isAutoAcceptEnabled() or not GetGossipAvailableQuests or not SelectGossipAvailableQuest then
		return
	end
	for questIndex, questTitle in ipairs(gossipQuestTitles(GetGossipAvailableQuests())) do
		if findGuideQuestTask(questTitle, "pickup") then
			SelectGossipAvailableQuest(questIndex)
			return
		end
	end
end

function addon:OnQuestDetail()
	if not isAutoAcceptEnabled() or not GetTitleText or not QuestDetailAcceptButton_OnClick then
		return
	end
	local questTitle = GetTitleText()
	if findGuideQuestTask(questTitle, "pickup") then
		QuestDetailAcceptButton_OnClick()
		self:Print(("Accepting guide quest: %s"):format(questTitle))
	end
end

-- The "Continue" page of a quest hand-in.
function addon:OnQuestProgress()
	if not isAutoTurnInEnabled() or not GetTitleText or not IsQuestCompletable or not CompleteQuest then
		return
	end
	if IsQuestCompletable() and findGuideQuestTask(GetTitleText(), "turnin") then
		CompleteQuest()
	end
end

-- The reward page. Guide quests with at most one reward choice are completed automatically;
-- a real choice is left to the player. Quests without any item reward are completed when the
-- separate item-free setting is on.
function addon:OnQuestComplete()
	if self.GearUpgrades then
		self.GearUpgrades:Refresh()
	end
	if not state.db or not GetNumQuestChoices or not GetNumQuestRewards or not GetQuestReward then
		return
	end
	local choices = GetNumQuestChoices()
	local guideQuest = isAutoTurnInEnabled() and GetTitleText and findGuideQuestTask(GetTitleText(), "turnin")
	if guideQuest then
		if choices > 1 then
			self:Print("Choose your reward to finish " .. GetTitleText() .. ".")
		else
			GetQuestReward(choices == 1 and 1 or nil)
		end
	elseif state.db.autoTurnInNoItems and choices == 0 and GetNumQuestRewards() == 0 then
		GetQuestReward()
	end
end

function addon:OnQuestAccepted()
	self:OnQuestGreeting()
	self:OnGossipShow()
end

function addon:OnPartyQuestsChanged()
	addon:ScheduleRefresh({refresh = true})
end

function addon:OnQuestLogUpdate()
	addon.QuestState.invalidateFrameCache()
	-- Where an objective counted up is remembered for the arrow (LearnedSpots.lua).
	addon.LearnedSpots.recordProgress()
	if addon.QuestState.trackQuestLogChanges() then
		addon.QuestState.requestCompletedQuests()
	end
	-- Quest progress decides which equipped quest tools the gear advisor must leave alone.
	addon:ScheduleRefresh({scan = true, gear = true, refresh = true, waypoint = true})
end

-- Item objectives count what is in the bags, and the bags can update after the quest log: looting
-- Felix's Chest left the arrow on the chest until /reload. A bag update reads the log again and picks the
-- waypoint again too.
function addon:OnBagUpdate()
	addon.QuestState.invalidateFrameCache()
	addon:ScheduleRefresh({scan = true, gear = true, refresh = true, waypoint = true})
end

function addon:OnGearStateChanged()
	if self.GearUpgrades then
		self.GearUpgrades:Refresh()
	end
end

-- Binding at an inn: learn which town the bind location names, and drop the hearthstone reminder.
-- "<quest> completed." for a quest handed in without ever being in the log (Locked Away: the outhouse and the
-- cabinet only ask for a key). Leaving the log is how the guide sees other quests done, so these stayed open and
-- the arrow came back. The guide task of that title not in the log is done; of several (both are Locked Away),
-- the one handed in nearest. A repeatable one counts once; the server's list confirms the rest.
local function noteHandedIn(message)
	local pattern = ERR_QUEST_COMPLETE_S and "^" .. ERR_QUEST_COMPLETE_S:gsub("([%(%)%.%-%+%*%?%[%]%^%$])", "%%%1")
		:gsub("%%s", "(.+)") .. "$"
	local title = pattern and message and message:match(pattern)
	if not title or not state.activeGuide or not state.db then
		return false
	end
	local QuestState = addon.QuestState
	local candidates, byWaypoint = {}, {}
	for _, step in ipairs(state.activeGuide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			local questId = type(task) == "table" and task.questId
			local place = questId and (task.turninWaypoint or task.pickupWaypoint)
			if place and task.text and taskMatchesQuestTitle(task.text, title) and not byWaypoint[place]
				and not QuestState.findQuestLogEntry(questId) and not QuestState.isQuestCompleted(questId) then
				candidates[#candidates + 1] = place
				byWaypoint[place] = questId
			end
		end
	end
	local nearest = addon.Waypoints and addon.Waypoints.chooseNearestWaypoint(candidates) or candidates[1]
	local questId = nearest and byWaypoint[nearest]
	if not questId then
		return false
	end
	state.db.completedQuests = state.db.completedQuests or {}
	state.db.completedQuests[questId] = true
	if addon.QUEST_REPEATABLE and addon.QUEST_REPEATABLE[questId] then
		state.db.completedOnceQuests = state.db.completedOnceQuests or {}
		state.db.completedOnceQuests[questId] = true
	end
	QuestState.noteHandedInThisSession(questId)
	QuestState.requestCompletedQuests()
	return true
end
addon.noteHandedIn = noteHandedIn

-- A hostile mob targeted nearby: its level is learned where the player stands (LearnedSpots.recordMob).
function addon:OnTargetChanged()
	if self.LearnedSpots then
		self.LearnedSpots.recordMob("target")
	end
end

function addon:OnSystemMessage(_, message)
	if self.Steps.learnBindLocation(message) then
		self:RefreshGuide(true)
	elseif noteHandedIn(message) then
		self:RefreshGuide()
	end
end

function addon:OnQuestItemLoot(_, message)
	if not message
		or (message:find("You receive ", 1, true) ~= 1 and message:find("You create", 1, true) ~= 1)
		or not message:find("item:(%d+)") then
		return
	end
	self:OnBagUpdate()
end

function addon:OnRegenEnabled()
	self:OnBagUpdate()
end

function addon:OnLevelUp(_, newLevel)
	if self.GearUpgrades then
		self.GearUpgrades:Refresh()
	end
	-- Level 10 brings the first talent point: pick a leveling build (Talents.lua).
	if self.aqTalents and self.aqTalents.OfferChoice then
		self.aqTalents.OfferChoice(tonumber(newLevel))
	end
	addon:RefreshGuide()
end

function addon:OnTalentUpdate()
	if self.GearUpgrades then
		self.GearUpgrades:Refresh()
	end
	addon:RefreshGuide(true)
end

function addon:OnSkillsChanged()
	addon.QuestState.invalidateSkills()
	addon:ScheduleRefresh({refresh = true, waypoint = true})
end

function addon:OnZoneChanged()
	addon:ScheduleRefresh({refresh = true, waypoint = true})
end

function addon:OnQuestQueryComplete()
	addon.QuestState.refreshCompletedCache()
	addon.QuestState.reconcileCompletedQuests()
	addon:RefreshGuide()
	addon.ProgressionTab.update()
end

function addon:OnTaxiMapOpened()
	addon.Waypoints.installFlightHooks()
	addon.Waypoints.markPlannedFlight()
	local foundFlightPath = addon.Waypoints.recordFlightPathsFromTaxiMap()
	if not addon.Waypoints.recordFlightPathsNearPlayer(1.5) and not foundFlightPath then
		return
	end
	addon:RefreshGuide()
end

function addon:OnControlGained()
	addon.Waypoints.finishFlight()
end

function addon:OnControlLost()
	addon.Waypoints.markFlightDeparted()
end

function addon:OnFlightPathMessage(_, messageType, message)
	if message == ERR_NEWTAXIPATH or messageType == ERR_NEWTAXIPATH then
		local foundFlightPath = addon.Waypoints.recordFlightPathsFromTaxiMap()
		if not addon.Waypoints.recordFlightPathsNearPlayer(3) and not foundFlightPath then
			return
		end
		addon:RefreshGuide()
	end
end

function addon:OnPlayerEnteringWorld()
	if self.aqTalents and self.aqTalents.OfferChoice then
		self.aqTalents.OfferChoice()
	end
	addon.QuestState.requestCompletedQuests()
	addon.QuestState.trackQuestLogChanges()
	scanQuestStarterItems()
	if state.db and state.db.gearUpgradeAdvisor and self.GearUpgrades then
		self.GearUpgrades:SetEnabled(true)
	end
	if addon.Steps.loadActiveGuide() then
		addon.Tracker.update()
	end
end

-- The client reads the TOC's file list only at start-up, so files added in an update load only
-- after World of Warcraft is restarted; /reload is not enough.
local REQUIRED_MODULES = {"QuestState", "Steps", "Waypoints", "QuestItems", "Tracker", "GuideFrame", "Options", "GearPopup",
	"ProgressionTab", "Report", "Group", "LearnedSpots"}

local function findMissingModules()
	local missing = {}
	for _, name in ipairs(REQUIRED_MODULES) do
		if type(addon[name]) ~= "table" then
			missing[#missing + 1] = name
		end
	end
	return missing
end

function addon:OnInitialize()
	local missing = findMissingModules()
	if #missing > 0 then
		self.loadFailed = true
		print(("|cffff6060AzerothQuest could not load %s. Exit World of Warcraft completely and start it again: "
			.. "/reload does not load new addon files.|r"):format(table.concat(missing, ", ")))
		return
	end
	local savedVariables = AzerothQuestDB
	local savedStep = type(savedVariables) == "table" and savedVariables.step
	local defaultGuideId = self:GetDefaultGuideId()
	self.db = LibStub("AceDB-3.0"):New("AzerothQuestDB", {
		profile = {
			pathfinding = true,
			travel_do_full_linking_at_startup = true,
			pathfinding_speed = 1,
			pathfinding_comfort = 1,
			travelusehs = false,
			traveluseghs = false,
			travelusedhs = false,
			traveluseitems = false,
			travelusewhistle = false,
			travelusespells = false,
		},
		char = {
			guideId = defaultGuideId,
			guideSteps = {},
			guideRaces = {},
			completedQuests = {},
			completedOnceQuests = {},
			skippedQuests = {},
			knownFlightPaths = {},
			autoWaypoint = true,
			worldMarker = true,
			questTargets = true,
			instanceArrow = true,
			instancePins = true,
			autoAcceptQuests = false,
			autoTurnInNoItems = false,
			autoTurnInQuests = false,
			gearUpgradeAdvisor = false,
			gearUpgradePopup = true,
			questLevelLead = 3,
			flightTimerBar = true,
			learnedWaypoints = true,
			declinedUpgrades = {},
			window = {width = 460, height = 420},
			trackerPosition = {"TOPRIGHT", "TOPRIGHT", -24, -90},
			navigationPosition = {"TOP", "TOP", 0, -80},
		},
		global = {
			flightTimes = {},
			learnedSpots = {},
		},
	})
	state.db = self.db.char
	if type(savedStep) == "number" and savedStep >= 1 then
		state.db.guideSteps.eastern_kingdoms = savedStep
		savedVariables.step = nil
	end
	if type(state.db.step) == "number" and state.db.step >= 1 then
		state.db.guideSteps.eastern_kingdoms = state.db.step
		state.db.step = nil
	end
	if next(self.guides) and not self.guides[state.db.guideId] then
		state.db.guideId = self.guides.eastern_kingdoms and "eastern_kingdoms" or next(self.guides)
	end
	addon.Options.createOptionsPanel()
	if self.GearUpgrades then
		self.GearUpgrades:SetEnabled(state.db.gearUpgradeAdvisor)
	end
	self:RegisterChatCommand("aq", "SlashCommand")
end

-- The guides know zones and quests by their English names, so on a client in another language they may not find
-- the player's zone. Said once at login; nil on an English client.
function addon:GetLocaleNotice()
	local locale = GetLocale and GetLocale()
	if not locale or locale == "enUS" or locale == "enGB" then
		return nil
	end
	return ("AzerothQuest is made for an English client. Your client is %s: the guides know zones by their English "
		.. "names, so the step and the arrow may not find your zone. Item icons and gear upgrades work."):format(locale)
end

function addon:OnEnable()
	if self.loadFailed then
		return
	end
	local localeNotice = self:GetLocaleNotice()
	if localeNotice and not self.localeNoticeShown then
		self.localeNoticeShown = true
		self:Print(localeNotice)
	end
	addon.ProgressionTab.attach()
	if not self.autoWaypointFrame then
		self.autoWaypointFrame = CreateFrame("Frame")
		local loginDataSeen = false
		self.autoWaypointFrame:SetScript("OnUpdate", function(_, elapsed)
			addon.Waypoints.updateAutoWaypointPosition(elapsed)
			addon.Waypoints.updateFlightPathTracking(elapsed)
			if addon.Paths then
				addon.Paths.update(elapsed)
			end
			-- The step is chosen once what the server knows is in (or the wait for it is over).
			if not loginDataSeen and addon.QuestState.isLoginDataReady() then
				loginDataSeen = true
				addon:RefreshGuide()
			end
		end)
	end
	self:RegisterEvent("QUEST_LOG_UPDATE", "OnQuestLogUpdate")
	self:RegisterEvent("PLAYER_TALENT_UPDATE", "OnTalentUpdate")
	self:RegisterEvent("CHARACTER_POINTS_CHANGED", "OnTalentUpdate")
	self:RegisterEvent("QUEST_GREETING", "OnQuestGreeting")
	self:RegisterEvent("GOSSIP_SHOW", "OnGossipShow")
	self:RegisterEvent("QUEST_DETAIL", "OnQuestDetail")
	self:RegisterEvent("QUEST_ACCEPTED", "OnQuestAccepted")
	self:RegisterEvent("QUEST_PROGRESS", "OnQuestProgress")
	self:RegisterEvent("QUEST_COMPLETE", "OnQuestComplete")
	-- Whoever takes the reward (the player or auto-turn-in), the chain's next quest may open at once.
	if hooksecurefunc and GetQuestReward and not self.questRewardHooked then
		hooksecurefunc("GetQuestReward", function()
			addon.QuestState.recordTurnIn(GetTitleText and GetTitleText())
		end)
		self.questRewardHooked = true
	end
	self:RegisterEvent("PLAYER_LEVEL_UP", "OnLevelUp")
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnPlayerEnteringWorld")
	self:RegisterEvent("BAG_UPDATE", "OnBagUpdate")
	self:RegisterEvent("SKILL_LINES_CHANGED", "OnSkillsChanged")
	self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", "OnGearStateChanged")
	self:RegisterEvent("GET_ITEM_INFO_RECEIVED", "OnGearStateChanged")
	self:RegisterEvent("CHAT_MSG_LOOT", "OnQuestItemLoot")
	self:RegisterEvent("CHAT_MSG_SYSTEM", "OnSystemMessage")
	self:RegisterEvent("PLAYER_TARGET_CHANGED", "OnTargetChanged")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnRegenEnabled")
	self:RegisterEvent("ZONE_CHANGED", "OnZoneChanged")
	self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "OnZoneChanged")
	self:RegisterEvent("QUEST_QUERY_COMPLETE", "OnQuestQueryComplete")
	self:RegisterEvent("TAXIMAP_OPENED", "OnTaxiMapOpened")
	self:RegisterEvent("PLAYER_CONTROL_GAINED", "OnControlGained")
	self:RegisterEvent("PLAYER_CONTROL_LOST", "OnControlLost")
	self:RegisterEvent("UI_INFO_MESSAGE", "OnFlightPathMessage")
	-- Who in the party lacks a quest (Group.lua) changes with the party and with their quest logs.
	self:RegisterEvent("PARTY_MEMBERS_CHANGED", "OnPartyQuestsChanged")
	self:RegisterEvent("UNIT_QUEST_LOG_CHANGED", "OnPartyQuestsChanged")
	addon.QuestState.requestCompletedQuests()
	if addon.Steps.loadActiveGuide() then
		addon.Tracker.update()
	end
end
