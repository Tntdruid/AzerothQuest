local addon = AzerothQuest
if not addon then return end
local state = addon.state
local unpack = unpack or table.unpack
local getQuestTaskState = addon.QuestState.getQuestTaskState
local isQuestReadyToTurnIn = addon.QuestState.isQuestReadyToTurnIn
local isQuestSatisfied = addon.QuestState.isQuestSatisfied
local taskIsPlayerRaceAvailable = addon.QuestState.taskIsPlayerRaceAvailable
local findCurrentStep = addon.Steps.findCurrentStep
local getCurrentZoneName = addon.Steps.getCurrentZoneName
local stepIsRaceAvailable = addon.Steps.stepIsRaceAvailable
local taskHasWaypointInZone = addon.Steps.taskHasWaypointInZone
local TRACKER_PRIORITY = addon.QuestState.STATUS_PRIORITY

-- Waypoints: player position, map distances, task destinations, TomTom, the automatic
-- nearest-quest waypoint, and flight paths learned on the way.
local Waypoints = {}
addon.Waypoints = Waypoints

-- Assigned further down; declared here so getTaskWaypoint can use them to
-- pick the objective nearest to the player.
local getPlayerZonePosition
local isInsideInstance
local findZoneIndex
local getWaypointDistance
-- Assigned with the route help; pickNearestWaypoint weighs a flown target by its trip.
local getTravelDistance
-- Assigned with the distances; isObjectiveNearby needs Astrolabe for yards.
local getAstrolabe

-- Player position, cached briefly: getPlayerZonePosition() asks the map API
-- every time and getTaskWaypoint runs once per quest on every refresh.
local cachedPlayerPosition, cachedPlayerPositionAt
local function getCachedPlayerPosition()
	local now = GetTime and GetTime() or 0
	if not (cachedPlayerPositionAt and now - cachedPlayerPositionAt < 0.5) then
		cachedPlayerPosition = getPlayerZonePosition and {getPlayerZonePosition()} or {}
		cachedPlayerPositionAt = now
	end
	return unpack(cachedPlayerPosition)
end

-- Of several waypoints, the one closest to the player.
-- Falls back to the first one when no comparable position is available.
local function chooseNearestWaypoint(candidates)
	if #candidates <= 1 then
		return candidates[1]
	end
	local continent, zone, playerX, playerY = getCachedPlayerPosition()
	if not continent then
		return candidates[1]
	end
	local best, bestDistance
	for _, waypoint in ipairs(candidates) do
		local distance = getWaypointDistance(continent, zone, playerX, playerY, waypoint)
		if distance and (not bestDistance or distance < bestDistance) then
			best, bestDistance = waypoint, distance
		end
	end
	return best or candidates[1]
end

-- A quest in the log whose objectives only appear after another quest (task.activeAfterQuestIds): Blacklash and
-- Hematus of Tremors of the Earth are freed by placing three runestones in the Seal of the Earth (779), and the arrow
-- stood at the seal for them before the runestones were found. Until those quests are done, the arrow goes to the
-- quest's preparation (task.preparation): the nearest place for an item still missing from the bags (the Pillars of
-- Diamond, Opal and Amethyst), then its `finish` (the seal), or nowhere without one.
local function waitsForOtherQuests(task, status)
	if status ~= "active" or not task.activeAfterQuestIds then
		return false
	end
	for _, questId in ipairs(task.activeAfterQuestIds) do
		if not addon.QuestState.isQuestCompleted(questId) then
			return true
		end
	end
	return false
end
Waypoints.waitsForOtherQuests = waitsForOtherQuests

local function getPreparationWaypoint(task)
	local preparation = task.preparation
	if not preparation then
		return nil
	end
	local missing = {}
	for _, item in ipairs(preparation.items or {}) do
		if not (GetItemCount and GetItemCount(item.itemId) > 0) then
			missing[#missing + 1] = item.waypoint
		end
	end
	if #missing > 0 then
		return chooseNearestWaypoint(missing)
	end
	return preparation.finish
end

-- An objective's name in the quest log and a guide text name the same thing when the words of one are all in the
-- other, plurals and status words ("Freed", "marked", "slain") aside: "Servants of Grol Freed" and "Servant of
-- Grol", "Tower One marked" and "Andorhal Tower One".
local STATUS_WORDS = {marked = true, slain = true, killed = true, freed = true, destroyed = true, used = true,
	collected = true, burned = true, found = true, rescued = true, saved = true, placed = true}
local function nameWords(text)
	local words, count = {}, 0
	for word in text:lower():gmatch("[%a']+") do
		if not STATUS_WORDS[word] then
			if #word > 3 then
				word = word:gsub("s$", "")
			end
			if not words[word] then
				words[word] = true
				count = count + 1
			end
		end
	end
	return words, count
end

local function namesMatch(objectiveName, guideText)
	local objectiveWords, objectiveCount = nameWords(objectiveName)
	local guideWords, guideCount = nameWords(guideText)
	if objectiveCount == 0 or guideCount == 0 then
		return false
	end
	local function within(part, whole)
		for word in pairs(part) do
			if not whole[word] then
				return false
			end
		end
		return true
	end
	return within(guideWords, objectiveWords) or within(objectiveWords, guideWords)
end
Waypoints.namesMatch = namesMatch

local function getTaskWaypoint(task, status, objectives)
	if waitsForOtherQuests(task, status) then
		return getPreparationWaypoint(task)
	end
	if status == "turnin" then
		for _, questId in ipairs(task.turninAfterQuestIds or {}) do
			if not isQuestReadyToTurnIn(questId) then
				return nil
			end
		end
		if task.turninTravelWaypoint and GetRealZoneText
			and GetRealZoneText() == task.turninTravelWaypoint.mapZone then
			return task.turninTravelWaypoint
		end
		return task.turninWaypoint
	elseif status == "pickup" then
		-- A quest that is only handed in (never in the log) with what it asks for: the places for what is still missing,
		-- then the hand-in. Locked Away's cabinet only asks for the key Farmer Dalson drops.
		if task.preparation and not task.activeAfterQuestIds then
			return getPreparationWaypoint(task) or task.pickupWaypoint
		end
		return task.pickupWaypoint
	elseif status ~= "active" or task.noActiveWaypoint then
		return nil
	end
	-- A quest in the log whose objective is made from parts (Pamela's Doll, from its head and sides): the nearest
	-- place for a part still missing, then the finish.
	if task.preparation and not task.activeAfterQuestIds then
		local prepared = getPreparationWaypoint(task)
		if prepared then
			return prepared
		end
	end

	local firstObjectiveWaypoint
	local matchedObjective = false
	local unfinished, seenUnfinished = {}, {}
	for _, destination in ipairs(task.objectiveWaypoints or {}) do
		local waypoint = destination.waypoint
		firstObjectiveWaypoint = firstObjectiveWaypoint or waypoint
		-- The log's wording can differ from the guide's: "Tower One marked" for "Andorhal Tower One", "Servants of
		-- Grol Freed" for "Servant of Grol". Where the guide's text is in no objective, the words count (namesMatch).
		local byName = true
		for _, objective in ipairs(objectives or {}) do
			byName = byName and not objective:find(destination.objectiveText, 1, true)
		end
		for _, objective in ipairs(objectives or {}) do
			local name = byName and objective:match("^(.-):")
			if objective:find(destination.objectiveText, 1, true) or name and namesMatch(name, destination.objectiveText) then
				matchedObjective = true
				local current, maximum = objective:match("(%d+)%s*/%s*(%d+)")
				local unfinishedHere = current and tonumber(current) < tonumber(maximum)
					or not current and not (objectives.done and objectives.done[objective])
				if unfinishedHere and not seenUnfinished[waypoint] then
					seenUnfinished[waypoint] = true
					-- Where this objective was found before, when known (LearnedSpots.lua).
					table.insert(unfinished, addon.LearnedSpots
						and addon.LearnedSpots.waypointFor(task.questId, objectives, waypoint, destination.objectiveText)
						or waypoint)
				end
			end
		end
	end
	if #unfinished > 0 then
		-- Several places for an objective the log only counts: not those already done this session.
		if #unfinished > 1 and addon.LearnedSpots and addon.LearnedSpots.notVisited then
			unfinished = addon.LearnedSpots.notVisited(task.questId, unfinished)
		end
		return chooseNearestWaypoint(unfinished)
	end
	if matchedObjective then
		return task.objectiveWaypoint
	end
	-- Objectives not read yet (just accepted): the nearest of them, not a spot between them. Westfall Stew's
	-- "Westfall gathering area" sat in the middle of the zone while the Murloc Eyes were on the coast.
	if task.objectiveWaypoints and #task.objectiveWaypoints > 0 then
		local all = {}
		for _, destination in ipairs(task.objectiveWaypoints) do
			all[#all + 1] = destination.waypoint
		end
		return chooseNearestWaypoint(all)
	end
	local learned = task.objectiveWaypoint and addon.LearnedSpots
		and addon.LearnedSpots.waypointFor(task.questId, objectives, task.objectiveWaypoint)
	-- A quest in the log with no objectives at all goes on to its finisher, not back to where it began: Cortello's
	-- Riddle sent the player to the scroll on Stranglethorn's shore instead of the next one in Swamp of Sorrows.
	local nothingToDo = objectives and #objectives == 0 and not task.objectiveWaypoints
	return learned or task.objectiveWaypoint or firstObjectiveWaypoint
		or ((task.navigateToTurnin or nothingToDo) and task.turninWaypoint)
		or task.pickupWaypoint
end

findZoneIndex = function(continent, zoneName)
	if not GetMapZones then
		return nil
	end
	local zones = {GetMapZones(continent)}
	for index, name in ipairs(zones) do
		if name == zoneName then
			if type(zones[index - 1]) == "number" then
				return zones[index - 1]
			end
			return index
		end
	end
end

-- TomTom's 3.3.5 API uses the classic continent and zone indexes.
function addon:FindZoneIndex(continent, zoneName)
	return findZoneIndex(continent, zoneName)
end

local PURPOSE_LABELS = {pickup = "Pick up", active = "Quest", turnin = "Turn in", locked = "Later"}

-- A copy of a task's waypoint whose title also says why to go there, such as
-- "Piznik - Pick up: Gerenzo's Orders". Waypoint tables are shared between tasks, so the
-- original is left untouched.
local function withPurpose(waypoint, status, task)
	if not waypoint or not task or not task.text then
		return waypoint
	end
	local copy = {}
	for key, value in pairs(waypoint) do
		copy[key] = value
	end
	local questTitle = task.text:gsub("%s*%(%d+%)%s*$", "")
	copy.title = ("%s - %s: %s"):format(waypoint.text, PURPOSE_LABELS[status] or "Quest", questTitle)
	copy.questId = task.questId
	return copy
end

local function setTomTomWaypoint(self, waypoint, silent)
	if not waypoint then return false end
	local succeeded = false
	local title = waypoint.title or waypoint.text
	local zone = waypoint.zoneIndex or (self.FindZoneIndex and self:FindZoneIndex(waypoint.continent, waypoint.mapZone))
	local failure
	if TomTom and TomTom.AddZWaypoint and zone then
		local function add()
			return pcall(TomTom.AddZWaypoint, TomTom, waypoint.continent, zone,
				waypoint.x, waypoint.y, title, false, true, true, nil, true, true)
		end
		local ok, tomTomWaypoint = add()
		if not (ok and tomTomWaypoint) and self.tomTomWaypoint and TomTom.RemoveWaypoint then
			-- Clear the previous waypoint first and try once more.
			failure = not ok and tomTomWaypoint or nil
			pcall(TomTom.RemoveWaypoint, TomTom, self.tomTomWaypoint)
			self.tomTomWaypoint = nil
			ok, tomTomWaypoint = add()
		end
		if ok and tomTomWaypoint then
			-- TomTom hands back the existing uid for a duplicate (same title and spot): keep that one.
			if self.tomTomWaypoint and self.tomTomWaypoint ~= tomTomWaypoint and TomTom.RemoveWaypoint then
				pcall(TomTom.RemoveWaypoint, TomTom, self.tomTomWaypoint)
			end
			self.tomTomWaypoint = tomTomWaypoint
			succeeded = true
		else
			failure = not ok and tomTomWaypoint or failure
		end
	elseif not (TomTom and TomTom.AddZWaypoint) then
		failure = "TomTom is not loaded"
	else
		failure = ("no map zone %s on continent %s"):format(tostring(waypoint.mapZone), tostring(waypoint.continent))
	end
	if not silent then
		if succeeded then
			self:Print(("Waypoint set: %s (%s, %.1f, %.1f)"):format(
				title, waypoint.mapZone, waypoint.x, waypoint.y))
		else
			self:Print(("Could not set a waypoint for %s (%s, %.1f, %.1f)%s"):format(title or "?",
				tostring(waypoint.mapZone), waypoint.x or 0, waypoint.y or 0,
				failure and (": " .. tostring(failure)) or ""))
		end
	end
	return succeeded
end

-- The beam of light at the arrow's target, drawn by the server module mod-drawestuff and seen only by
-- this player. The request is an addon message whispered to oneself: the module takes it, and a server
-- without the module just hands it back unseen. Only a changed target is sent.
local WORLD_MARKER_PREFIX = "AQDRAW"
local lastWorldMarker
local lastQuestTargets

local function sendMarkerMessage(message)
	if not SendAddonMessage or not UnitName then
		return false
	end
	SendAddonMessage(WORLD_MARKER_PREFIX, message, "WHISPER", UnitName("player"))
	return true
end

-- The module also puts slim beams on the nearest mobs and objects a quest in the log still needs.
-- The server forgets this at logout, so it is sent again with the first marker of each session.
local function sendQuestTargets()
	local message = (state.db and state.db.questTargets) and "TARGETS ON" or "TARGETS OFF"
	if message ~= lastQuestTargets and sendMarkerMessage(message) then
		lastQuestTargets = message
	end
end

local function sendWorldMarker(waypoint)
	sendQuestTargets()
	local message = "CLEAR"
	if waypoint and waypoint.mapZone and waypoint.x and waypoint.y and state.db and state.db.worldMarker then
		message = ("SET %.2f %.2f %s"):format(waypoint.x, waypoint.y, waypoint.mapZone)
	end
	if message ~= lastWorldMarker and sendMarkerMessage(message) then
		lastWorldMarker = message
	end
end

-- `/aq targets`: beams on quest mobs and objects, or none.
function addon:SetQuestTargetsEnabled(enabled)
	state.db.questTargets = enabled
	sendQuestTargets()
end

-- `/aq beam`: the marker follows the arrow again, or is taken away.
function addon:SetWorldMarkerEnabled(enabled)
	state.db.worldMarker = enabled
	lastWorldMarker = nil
	sendWorldMarker(enabled and self.worldMarkerWaypoint or nil)
end

local manualWaypoint
local manualWaypointQuestIds
local MANUAL_WAYPOINT_ARRIVAL_DISTANCE = 3

function addon:SetWaypoint(waypoint, silent, questIds)
	if not waypoint then return false end
	self.worldMarkerWaypoint = waypoint
	sendWorldMarker(waypoint)
	local succeeded = setTomTomWaypoint(self, waypoint, silent)
	if succeeded and not silent then
		manualWaypoint = waypoint
		manualWaypointQuestIds = questIds
	end
	return succeeded
end

-- A quest that leads out of its step (task.leavesStep: Senir's Observations out of Coldridge Valley) waits
-- while another quest of that step is still in the log, so the arrow finishes Bring Back the Mug and
-- A Refugee's Quandary before sending the player on. leavesStep can name the step left instead (its zone
-- text): Supplies to Tannok belongs to the Kharanos step but is taken at the Coldridge tunnel, so it waits
-- for the valley. Red quests in the log do not hold it back.
local function stepHasOtherQuestInLog(step, task)
	for _, other in ipairs(step.tasks or {}) do
		if type(other) == "table" and other ~= task and taskIsPlayerRaceAvailable(other) then
			local otherStatus = getQuestTaskState(other)
			if (otherStatus == "active" or otherStatus == "turnin")
				and not addon.QuestState.getWaitLevel(other, otherStatus) then
				return true
			end
		end
	end
	return false
end

local function waitsToLeaveStep(task, status, ownStep)
	if not task.leavesStep or (status ~= "active" and status ~= "turnin") then
		return false
	end
	if type(task.leavesStep) ~= "string" then
		return stepHasOtherQuestInLog(ownStep, task)
	end
	for _, guideStep in ipairs(state.activeGuide and state.activeGuide.steps or {}) do
		if guideStep.zone == task.leavesStep and stepIsRaceAvailable(guideStep)
			and stepHasOtherQuestInLog(guideStep, task) then
			return true
		end
	end
	return false
end

-- The guide's quests that follow a quest (they list it as a prerequisite), by quest ID, built once per guide.
local followUpGuide, followUpTasks
local function getFollowUpTasks(questId)
	if not followUpTasks or followUpGuide ~= state.activeGuide then
		followUpGuide, followUpTasks = state.activeGuide, {}
		for _, guideStep in ipairs(state.activeGuide and state.activeGuide.steps or {}) do
			for _, task in ipairs(guideStep.tasks or {}) do
				for _, prerequisite in ipairs(type(task) == "table" and task.prerequisiteQuestIds or {}) do
					followUpTasks[prerequisite] = followUpTasks[prerequisite] or {}
					table.insert(followUpTasks[prerequisite], task)
				end
			end
		end
	end
	return followUpTasks[questId]
end

-- Collects waypoints for all currently actionable quests in the step, tagged with their status
-- Red in the quest log: five or more levels above the player.
local function isQuestRed(questId, level)
	local questLevel = questId and addon.QUEST_LEVELS and addon.QUEST_LEVELS[questId]
	return questLevel and questLevel > 0 and questLevel - level >= 5 or false
end

-- A quest in the log above the level lead whose objective is right here is done now, unless red: at 52 with the lead
-- at 3, Demon Dogs, Carrion Grubbage and Blood Tinged Skies (level 56) waited while their mobs stood around the
-- player, and the arrow went 1000 yards to the termites.
local NEARBY_OBJECTIVE_YARDS = 300
local RECENT_PROGRESS_SECONDS = 600
local function isObjectiveNearby(task, status, objectives, questId, level)
	-- Yards need Astrolabe's map sizes; without it nothing counts as close.
	if status ~= "active" or isQuestRed(questId, level) or not getAstrolabe() then
		return false
	end
	local continent, zone, px, py = getPlayerZonePosition()
	if not continent then
		return false
	end
	-- The guide's spot for the objective, or where it last counted up in the past ten minutes: Plaguehound Runts are
	-- all over the zone, and the player had killed two by Thondroril River, 1000 yards from the guide's spot.
	for _, waypoint in ipairs({getTaskWaypoint(task, status, objectives) or false,
		addon.LearnedSpots and addon.LearnedSpots.recentProgress(questId, RECENT_PROGRESS_SECONDS) or false}) do
		local distance = waypoint and getTravelDistance(continent, zone, px, py, waypoint)
		if distance and distance <= NEARBY_OBJECTIVE_YARDS then
			return true
		end
	end
	return false
end

-- A quest with its timer running comes before everything, in any step or zone: with A Meal Served Cold (30 minutes)
-- in the log, the arrow went on to the Arathi step while the haunch was waiting in Stranglethorn.
local function collectRunningTimers()
	local limits, running = addon.QUEST_TIME_LIMITS, nil
	for questId in pairs(limits and addon.QuestState.scanQuestLog() or {}) do
		local left = limits[questId] and addon.QuestState.getQuestTimeLeft(questId)
		if left then
			running = running or {}
			running[questId] = left
		end
	end
	-- With several timers running, the guide's quest with the least time left.
	local best, bestLeft = {}, nil
	for _, guideStep in ipairs(running and state.activeGuide and state.activeGuide.steps or {}) do
		for _, task in ipairs(guideStep.tasks or {}) do
			local left = type(task) == "table" and running[task.questId]
			if left then
				running[task.questId] = nil
				local status, objectives = getQuestTaskState(task)
				local waypoint = (status == "active" or status == "turnin")
					and withPurpose(getTaskWaypoint(task, status, objectives), status, task)
				if waypoint and (not bestLeft or left < bestLeft) then
					best, bestLeft = {{waypoint = waypoint, status = status, currentStep = true, timed = true}}, left
				end
			end
		end
	end
	return best
end

-- With nothing to do in the step, nothing in the log and the next step not open yet, a quest of the guide that can be
-- taken now, the nearest on this continent: at 49 with the Blasted Lands done and Burning Steppes opening at 50, the
-- arrow had nothing, while Extinguish the Firegut (Burning Steppes, from 49) and the quest pack's quests in the
-- Badlands, Swamp of Sorrows and the Hinterlands could be taken. The later steps' quests first: the earlier ones are
-- mostly quests left out on purpose, and Westfall, Alterac and Arathi came up before the Burning Steppes.
local function collectOpenPickups(step, currentZone, playerContinent)
	local result, later, seen = {}, {}, {}
	local passed = false
	if addon.QuestState.isQuestLogFull() then
		return result
	end
	for _, otherStep in ipairs(state.activeGuide.steps) do
		passed = passed or otherStep == step
		for _, task in ipairs(stepIsRaceAvailable(otherStep) and not addon.Steps.isClosedProgressionStep(otherStep)
			and otherStep.tasks or {}) do
			local questId = type(task) == "table" and task.questId
			if questId and not seen[questId] and taskIsPlayerRaceAvailable(task) then
				seen[questId] = true
				local status, objectives = getQuestTaskState(task)
				local waypoint = status == "pickup" and not addon.QuestState.isQuestTrivial(questId)
					and not addon.QuestState.isRandomDropPending(task) and not addon.QuestState.isReputationBlocked(task)
					and not (task.onlyInPickupZone and task.pickupWaypoint and task.pickupWaypoint.mapZone ~= currentZone)
					and not waitsToLeaveStep(task, status, otherStep)
					and withPurpose(getTaskWaypoint(task, status, objectives), status, task)
				if waypoint and (not playerContinent or playerContinent < 1 or waypoint.continent == playerContinent) then
					local target = passed and otherStep ~= step and later or result
					target[#target + 1] = {waypoint = waypoint, status = status, openElsewhere = true}
				end
			end
		end
	end
	return #later > 0 and later or result
end

-- Quests in the log from any step of the guide, and the dungeon guides' hand-ins, that can be done or handed in on
-- the player's continent now. seenElsewhere collects their quest IDs.
local function collectLoggedQuestsElsewhere(playerContinent, seenElsewhere)
	local result = {}
	-- The dungeon guides' quests too, once ready to hand in: in Ironforge with the Hinterlands step waiting,
	-- Bring the Light (Razorfen Downs) was ready for Archbishop Benedictus in Stormwind and the arrow had nothing.
	local searched = {}
	for _, otherStep in ipairs(state.activeGuide.steps) do
		searched[#searched + 1] = {step = otherStep}
	end
	for guideId, guide in pairs(addon.guides or {}) do
		if guide ~= state.activeGuide and guideId:find("^dungeon_") then
			for _, otherStep in ipairs(guide.steps or {}) do
				searched[#searched + 1] = {step = otherStep, turninOnly = true}
			end
		end
	end
	for _, entry in ipairs(searched) do
		local otherStep = entry.step
		for _, task in ipairs(stepIsRaceAvailable(otherStep) and otherStep.tasks or {}) do
			local questId = type(task) == "table" and task.questId
			if questId and not seenElsewhere[questId] and taskIsPlayerRaceAvailable(task)
				and addon.QuestState.findQuestLogEntry(questId) then
				seenElsewhere[questId] = true
				local status, objectives = getQuestTaskState(task)
				local waypoint = (status == "turnin" or status == "active")
					and not addon.QuestState.getWaitLevel(task, status)
					and not waitsToLeaveStep(task, status, otherStep)
					and withPurpose(getTaskWaypoint(task, status, objectives), status, task)
				-- A dungeon quest in progress only where its objective is out in the world: Agmond's Fate's
				-- urns, Solution to Doom's tablet and Krom Stoutarm's chest lie outside Uldaman, and with the
				-- Searing Gorge step waiting at 44 the arrow had nothing. Not to an entrance for work inside.
				if waypoint and entry.turninOnly and status == "active" and isInsideInstance(waypoint) then
					waypoint = nil
				end
				if waypoint and (not playerContinent or playerContinent < 1
					or waypoint.continent == playerContinent) then
					table.insert(result, {waypoint = waypoint, status = status, elsewhere = true,
						turninPriority = task.turninPriority})
				end
			end
		end
	end
	return result
end

local MIN_CROSSING_PICKUPS = 3

local function collectActionableWaypoints(step)
	local timed = collectRunningTimers()
	if #timed > 0 then
		return timed
	end
	local result = {}
	local level = UnitLevel("player") or 1
	local currentZone = getCurrentZoneName()
	local tasks = {}
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and taskIsPlayerRaceAvailable(task) then
			table.insert(tasks, {task = task, step = step, currentStep = true})
		end
	end
	if currentZone and state.activeGuide then
		for _, nearbyStep in ipairs(state.activeGuide.steps) do
			if nearbyStep ~= step and stepIsRaceAvailable(nearbyStep)
				and not addon.Steps.isClosedProgressionStep(nearbyStep) then
				for _, task in ipairs(nearbyStep.tasks or {}) do
					if type(task) == "table" and taskIsPlayerRaceAvailable(task)
						and taskHasWaypointInZone(task, currentZone) then
						table.insert(tasks, {task = task, step = nearbyStep})
					end
				end
			end
		end
	end
	local seenQuestIds = {}
	local waitingFallbacks = {}
	for _, taskEntry in ipairs(tasks) do
		local task = taskEntry.task
		if type(task) == "table" then
			local questId = task.questId or (task.questIds and task.questIds[1])
			if not questId or not seenQuestIds[questId] then
				if questId then
					seenQuestIds[questId] = true
				end
				local status, objectives = getQuestTaskState(task)
				-- One level short a step opens early (Steps.findCurrentStep) for the quests the player can take:
				-- Thelsamar Blood Sausages at level 9 for Loch Modan's level 10 step.
				local stepLocked = taskEntry.step == step and step.minLevel and level < step.minLevel
					and (level < step.minLevel - 1 or (task.minLevel and level < task.minLevel))
				if stepLocked and status == "pickup" then
					status = "locked"
				end
				-- Passing through a zone: grey quests from other steps are not worth a detour to pick up.
				local passingGreyPickup = not taskEntry.currentStep and status == "pickup" and questId
					and addon.QuestState.isQuestTrivial(questId)
				-- A quest in the log that is still red (Crushridge Warmongers, level 40, at level 30) waits
				-- until its minLevel instead of pulling the arrow away from the quests the player can do.
				local tooHigh = addon.QuestState.getWaitLevel(task, status) and not isObjectiveNearby(task, status, objectives, questId, level)
				-- A random drop not looted yet (Pendant of Myzrael) is not something to walk to.
				-- A random drop not looted yet, or a quest the player's reputation does not open yet.
				-- Or one done after another quest in the log at the same place, whatever its status: A-Me 01 in
				-- U'cha's cave, whose hand-in (counted at half its distance) beat U'cha's Pelt nearer by.
				local dropPending = status == "pickup" and (addon.QuestState.isRandomDropPending(task)
					or addon.QuestState.isReputationBlocked(task))
					or addon.QuestState.isWaitingForOtherQuest(task)
				-- A breadcrumb taken only in passing (James Hyal 1301 in Stormwind) never pulls the arrow there.
				local elsewhere = status == "pickup" and task.onlyInPickupZone
					and task.pickupWaypoint and task.pickupWaypoint.mapZone ~= currentZone
				-- The item that starts it is in the bags (Glowing Shadowhide Pendant): it is used, not walked to.
				-- The arrow sent the player back to the Shadowhide gnolls with "Pick up: Theocritus' Retrieval".
				local starterInBags = status == "pickup" and addon.QuestItems
					and addon.QuestItems.GetTrackerItemButton(task, "pickup")
				-- A full quest log takes no new quest: hand in or abandon first (the tracker says which).
				local logFull = status == "pickup" and addon.QuestState.isQuestLogFull()
				local waypoint = not passingGreyPickup and not tooHigh and not dropPending and not elsewhere
					and not starterInBags and not logFull
					and not waitsToLeaveStep(task, status, taskEntry.step)
					and withPurpose(getTaskWaypoint(task, status, objectives), status, task)
				-- Another step's quest is here because one of its waypoints is in this zone; it only pulls the
				-- arrow to a destination in this zone. Stormpike's Delivery, picked up from Grimand Elmore in
				-- Stormwind, sent the player on the way to Redridge 4900 yards back to Loch Modan to hand it in.
				if waypoint and not taskEntry.currentStep and currentZone and waypoint.mapZone ~= currentZone then
					waypoint = nil
				end
				-- A quest taken above the level lead (A Baying of Gnolls, level 20, at 17 with the lead at +2)
				-- still waits, but when nothing else is left to do it is better than no arrow at all, unless red.
				-- A hand-in waiting for its level (Return to Chromie, level 60, at 56) too: with nothing else left the arrow
				-- had nothing at all.
				if tooHigh and (status == "active" or status == "turnin") and not isQuestRed(questId, level) then
					local fallback = withPurpose(getTaskWaypoint(task, status, objectives), status, task)
					if fallback and (taskEntry.currentStep or fallback.mapZone == currentZone) then
						table.insert(waitingFallbacks, {waypoint = fallback, status = status,
							currentStep = taskEntry.currentStep, waitingFallback = true})
					end
				end
				if waypoint then
					table.insert(result, {
						waypointPriority = task.waypointPriority,
						turninPriority = task.turninPriority,
						waypoint = waypoint,
						status = status,
						currentStep = taskEntry.currentStep,
						-- The quest and its progress, for the route's later stops (Route.lua).
						task = task,
						questId = questId,
						-- Where an active quest ends, to hand in nearby quests on the same trip.
						finishWaypoint = status == "active" and task.turninWaypoint or nil,
						followUps = status == "turnin" and questId and getFollowUpTasks(questId) or nil,
					})
				end
			end
		end
	end
	-- Quests to pick up on another continent are worth the boat for MIN_CROSSING_PICKUPS of them, not fewer: at 59 in
	-- Stormwind the arrow went to Duke Hydraxis' island in Azshara for Poisoned Water and Stormers and Rumblers.
	local crossingContinent = GetCurrentMapContinent and GetCurrentMapContinent()
	if crossingContinent and crossingContinent >= 1 then
		local across = 0
		for _, entry in ipairs(result) do
			if entry.status == "pickup" and entry.waypoint.continent ~= crossingContinent then
				across = across + 1
			end
		end
		if across > 0 and across < MIN_CROSSING_PICKUPS then
			local kept = {}
			for _, entry in ipairs(result) do
				if not (entry.status == "pickup" and entry.waypoint.continent ~= crossingContinent) then
					kept[#kept + 1] = entry
				end
			end
			result = kept
		end
	end
	-- With work on this continent, what lies across the sea waits until it is done: at 19 on the Zoram Strand the
	-- route sailed to Stormwind and Ironforge for Stonetalon's deliveries, to come back for Sputtervalve in Ratchet and
	-- the rest of Kalimdor up to 26. The guide's own steps cross when they move there; the quests in the log go along.
	if crossingContinent and crossingContinent >= 1 then
		local here = {}
		for _, entry in ipairs(result) do
			if entry.waypoint.continent == nil or entry.waypoint.continent == crossingContinent then
				here[#here + 1] = entry
			end
		end
		if #here > 0 and #here < #result then
			result = here
		end
	end
	-- All the step has left lies across the sea, while quests in the log are ready to hand in on this continent: they
	-- come first. At 25 in Lakeshire with the Ashenvale step current, the arrow pointed 30,400 yards to Ashenvale past
	-- Rethban Ore for Brother Paxton in Elwynn and The Absent Minded Prospector for Menethil, the boat's own harbour.
	local hereContinent = GetCurrentMapContinent and GetCurrentMapContinent()
	if #result > 0 and hereContinent and hereContinent >= 1 and state.activeGuide then
		local allAcross = true
		for _, entry in ipairs(result) do
			allAcross = allAcross and entry.waypoint.continent ~= nil and entry.waypoint.continent ~= hereContinent
		end
		if allAcross then
			local handIns = {}
			for _, entry in ipairs(collectLoggedQuestsElsewhere(hereContinent, {})) do
				if entry.status == "turnin" then
					handIns[#handIns + 1] = entry
				end
			end
			if #handIns > 0 then
				return handIns
			end
		end
	end
	-- Nothing to do in this step or this zone, while quests in the log can be done elsewhere: at level 21 in
	-- Menethil the Wetlands step waited for The Third Fleet, and Shadow Magic and Solomon's Law in Redridge and
	-- Stonegear's Search in Dun Morogh were left without an arrow. The nearest of them is better than none.
	-- Before a quest above the level lead in the step (Tremors of the Earth, level 50, at 46 by Garek), a quest in
	-- the log that can be done now in this zone (Badlands Reagent Run II's whelps): the step's wait comes next,
	-- and quests in other zones last.
	if #result == 0 and state.activeGuide then
		-- A progression stage with its quests done and only the boss left: its raid's entrance, among the quests in the
		-- log below. At stage 0 with Attunement to the Core done the arrow had only other quests, never Molten Core.
		local entrance = step.zone and step.zone:find("^Progression %d+:") and step.waypoints and step.waypoints[1]
		if entrance and entrance.x then
			local copy = {}
			for key, value in pairs(entrance) do
				copy[key] = value
			end
			copy.title = ("%s - %s"):format(entrance.text or "Entrance", step.zone:gsub("^Progression %d+:%s*", ""))
			table.insert(result, {waypoint = copy, status = "active", currentStep = true})
		end
		-- On this continent only: Fiora Longears in Dustwallow Marsh took the arrow 22,000 yards from Westfall
		-- past The Legend of Stalvan in Duskwood.
		local playerContinent = GetCurrentMapContinent and GetCurrentMapContinent()
		local seenElsewhere = {}
		for _, entry in ipairs(collectLoggedQuestsElsewhere(playerContinent, seenElsewhere)) do
			table.insert(result, entry)
		end
		-- The next quest of a chain handed in this session, wherever its step: after The Absent Minded Prospector at
		-- Prospector Remtravel, its escort was never offered from Ashenvale, as its step lay behind.
		for _, otherStep in ipairs(state.activeGuide.steps) do
			for _, task in ipairs(stepIsRaceAvailable(otherStep) and not addon.Steps.isClosedProgressionStep(otherStep)
			and otherStep.tasks or {}) do
				local next = type(task) == "table" and task.questId and not seenElsewhere[task.questId] and task.pickupWaypoint
				local continues = false
				for _, prerequisite in ipairs(next and task.prerequisiteQuestIds or {}) do
					continues = continues or addon.QuestState.wasHandedInThisSession(prerequisite)
				end
				if continues and taskIsPlayerRaceAvailable(task) and getQuestTaskState(task) == "pickup"
					and not addon.QuestState.isQuestTrivial(task.questId)
					and (not playerContinent or playerContinent < 1 or next.continent == playerContinent) then
					seenElsewhere[task.questId] = true
					table.insert(result, {waypoint = withPurpose(next, "pickup", task), status = "turnin",
						elsewhere = true, chainNext = true})
				end
			end
		end
		if #waitingFallbacks == 0 then
			return #result > 0 and result or collectOpenPickups(step, currentZone, playerContinent)
		end
		-- Then quests ready to hand in elsewhere, before the step's quest above the lead: in Ashenvale at 17, A Lost
		-- Master and The Absent Minded Prospector were ready in Darkshore, and the arrow went to The Tower of
		-- Althalaxx (level 18) instead, so they were never handed in.
		local here, handIns = {}, {}
		for _, entry in ipairs(result) do
			if entry.waypoint.mapZone == currentZone then
				here[#here + 1] = entry
			elseif entry.status == "turnin" then
				handIns[#handIns + 1] = entry
			end
		end
		return #here > 0 and here or #handIns > 0 and handIns or waitingFallbacks
	end
	if #result == 0 then
		return waitingFallbacks
	end
	return result
end

-- A waypoint standing for a place inside an instance: the dungeon guides point work inside at the entrance
-- ("Uldaman entrance", "Udalo (inside Tempest Keep: The Arcatraz)").
isInsideInstance = function(waypoint)
	local text = (waypoint.text or "") .. " " .. (waypoint.title or "")
	return text:find(" entrance", 1, true) ~= nil or text:find("(inside ", 1, true) ~= nil
end

-- Player position in the current zone, or nil if it cannot be read
-- A zone map Astrolabe has no size for: a client with an added map (Northshire Valley as a map of its own, zone 35 of
-- Eastern Kingdoms) gave positions on it, Astrolabe placed them in the continent's corner, and Theocritus in Elwynn
-- Forest was 28,000 yards from Northshire. Such a map is measured as size 0.
local function isUnknownZone(continent, zone)
	local Astrolabe = getAstrolabe and getAstrolabe()
	if not (Astrolabe and zone and zone > 0) then
		return false
	end
	local ok, distance = pcall(Astrolabe.ComputeDistance, Astrolabe, continent, zone, 0, 0, continent, zone, 1, 1)
	return not ok or not distance or distance == 0
end

-- The real zone under the player on such a map (the guide's zone, Elwynn Forest), from the continent's map:
-- (zone index, x, y, zone name), or nil. The zone where the point lies most centrally wins.
local resolvedZone

-- The zone names the guides' places use (Elwynn Forest, Stormwind City...), gathered once. A map that is none of them
-- (Northshire Valley, even with Astrolabe knowing its size from the WDM patch) is placed on the guide's zone under it:
-- Brother Paxton's hand-in, in another step, got no arrow, as the zone did not match.
local guideZoneNames
local function isGuideZone(name)
	-- Built again while empty: the guides register after this file, and a call before them found none.
	if not guideZoneNames or not next(guideZoneNames) then
		guideZoneNames = {}
		local function add(waypoint)
			if type(waypoint) == "table" and waypoint.mapZone then
				guideZoneNames[waypoint.mapZone] = true
			end
		end
		for _, guide in pairs(addon.guides or {}) do
			for _, step in ipairs(guide.steps or {}) do
				for _, task in ipairs(step.tasks or {}) do
					if type(task) == "table" then
						add(task.pickupWaypoint)
						add(task.turninWaypoint)
						add(task.objectiveWaypoint)
						for _, objective in ipairs(task.objectiveWaypoints or {}) do
							add(objective.waypoint)
						end
					end
				end
			end
		end
	end
	return name and guideZoneNames[name] or false
end

local function zoneNameOf(continent, zone)
	for _, name in ipairs((GetMapZones and {GetMapZones(continent)} or {})) do
		if type(name) == "string" and findZoneIndex(continent, name) == zone then
			return name
		end
	end
end

local function placeOnKnownZone(continent)
	local Astrolabe = getAstrolabe and getAstrolabe()
	if not (Astrolabe and SetMapZoom and GetMapZones) then
		return nil
	end
	SetMapZoom(continent)
	local cx, cy = GetPlayerMapPosition("player")
	SetMapToCurrentZone()
	if not cx or (cx == 0 and cy == 0) then
		return nil
	end
	local best
	for _, name in ipairs({GetMapZones(continent)}) do
		local zone = type(name) == "string" and findZoneIndex(continent, name)
		if zone and not isUnknownZone(continent, zone) and (isGuideZone(name) or not next(guideZoneNames or {})) then
			local ok, x, y = pcall(Astrolabe.TranslateWorldMapPosition, Astrolabe, continent, 0, cx, cy, continent, zone)
			if ok and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
				local edge = math.max(math.abs(x - 0.5), math.abs(y - 0.5))
				if not best or edge < best.edge then
					best = {zone = zone, x = x * 100, y = y * 100, name = name, edge = edge}
				end
			end
		end
	end
	return best
end

local readPlayerZonePosition

-- Read once per frame: GetTime() only changes between frames in WoW, and the tracker, the steps, the route and the
-- arrows all ask during one update. Each read moves the map to the player's zone, which other addons see too.
local frameReadAt, frameRead
getPlayerZonePosition = function()
	-- Do not change the map while the player has the world map open
	if WorldMapFrame and WorldMapFrame:IsShown() or not SetMapToCurrentZone or not GetPlayerMapPosition then
		return nil
	end
	local now = GetTime and GetTime()
	if now and now == frameReadAt then
		return unpack(frameRead)
	end
	frameRead = {readPlayerZonePosition()}
	frameReadAt = now
	return unpack(frameRead)
end

-- A test or a teleport within one frame can ask for a fresh read.
function Waypoints.forgetPlayerPosition()
	frameReadAt, frameRead = nil, nil
	cachedPlayerPositionAt = nil
end

readPlayerZonePosition = function()
	SetMapToCurrentZone()
	local x, y = GetPlayerMapPosition("player")
	if not x or (x == 0 and y == 0) then
		return nil
	end
	local continent, zone = GetCurrentMapContinent(), GetCurrentMapZone()
	-- Or a cave's floor map (the WDM patch's The Grizzled Den in Dun Morogh): the position is on the cave's map while
	-- the zone says Dun Morogh.
	local onFloor = GetCurrentMapDungeonLevel and (GetCurrentMapDungeonLevel() or 0) > 0
	local mapName = continent and continent >= 1 and zoneNameOf(continent, zone)
	local addedMap = mapName and addon.guides and next(addon.guides) and not isGuideZone(mapName)
	if continent and continent >= 1 and (onFloor or addedMap or isUnknownZone(continent, zone)) then
		local known = placeOnKnownZone(continent)
		if known then
			resolvedZone = {real = GetRealZoneText and GetRealZoneText(), name = known.name}
			return continent, known.zone, known.x, known.y
		end
	end
	resolvedZone = nil
	return continent, zone, x * 100, y * 100
end

-- The zone name to compare with the guide's zones: the real zone under an added map (Steps.getCurrentZoneName).
function Waypoints.getResolvedZoneName(realZoneName)
	return resolvedZone and resolvedZone.real == realZoneName and resolvedZone.name or nil
end

local function recordFlightPathsNearPlayer(maxDistance)
	if not state.db or not GetCurrentMapContinent or not GetCurrentMapZone then
		return false
	end
	local continent, zone, playerX, playerY = getPlayerZonePosition()
	if not continent then
		return false
	end
	state.db.knownFlightPaths = state.db.knownFlightPaths or {}
	local foundFlightPath = false
	for _, guide in pairs(addon.guides or {}) do
		for _, step in ipairs(guide.steps or {}) do
			for _, waypoint in ipairs(step.waypoints or {}) do
				local flightPathId = type(waypoint) == "table" and waypoint.flightPathId
				if flightPathId and not state.db.knownFlightPaths[flightPathId]
					and waypoint.continent == continent
					and findZoneIndex(waypoint.continent, waypoint.mapZone) == zone then
					local dx = (waypoint.x - playerX) * 1.5
					local dy = waypoint.y - playerY
					if dx * dx + dy * dy <= maxDistance * maxDistance then
						state.db.knownFlightPaths[flightPathId] = true
						foundFlightPath = true
					end
				end
			end
		end
	end
	return foundFlightPath
end

-- Use map-scale distance when Astrolabe is available, with a same-zone fallback.
-- The installed !Astrolabe registers itself with DongleStub ("Astrolabe-0.4", as TomTom loads it) and
-- leaves no Astrolabe global, so without this lookup no distance across zones was ever measured: the
-- arrow passed Rhag Garmason in the Wetlands, 400 yards away, for trolls in Arathi.
local astrolabe
getAstrolabe = function()
	if Astrolabe and Astrolabe.ComputeDistance then
		return Astrolabe
	end
	if not astrolabe and DongleStub then
		local found, library = pcall(DongleStub, "Astrolabe-0.4")
		astrolabe = found and library and library.ComputeDistance and library or false
	end
	return astrolabe or nil
end

getWaypointDistance = function(continent, zone, playerX, playerY, waypoint)
	local waypointZone = findZoneIndex(waypoint.continent, waypoint.mapZone)
	if not waypointZone then
		return nil
	end
	local Astrolabe = getAstrolabe()
	if Astrolabe then
		local succeeded, distance = pcall(Astrolabe.ComputeDistance, Astrolabe,
			continent, zone, playerX / 100, playerY / 100,
			waypoint.continent, waypointZone, waypoint.x / 100, waypoint.y / 100)
		if succeeded then
			return distance
		end
		return nil
	end
	if waypoint.continent == continent and waypointZone == zone then
		local dx, dy = (waypoint.x - playerX) * 1.5, waypoint.y - playerY
		return math.sqrt(dx * dx + dy * dy)
	end
end

-- A quest ready to hand in counts as this much of its distance: the arrow goes to the turn-in unless it
-- is more than twice as far as the next objective. After blowing up the Thandol Span (633) the arrow sent
-- the player to the Witherbark trolls (691, ~650 yards) past Rhag Garmason across the bridge (~800).
local TURNIN_DISTANCE_FACTOR = 0.5
-- But never more than this many yards less: Delgren the Purifier in Ashenvale (2241 yards, counted 1121) took a level
-- 16 out of Darkshore past four quests to do there (1534 yards and more) and two to hand in at Auberdine.
local TURNIN_MAX_BONUS = 500

local function countedTurninDistance(distance)
	return math.max(distance * TURNIN_DISTANCE_FACTOR, distance - TURNIN_MAX_BONUS)
end
-- A hand-in this close is done in passing; one within SAME_TRIP_YARDS of where an active quest ends waits for it.
local SAME_TRIP_PASSING = 100
local SAME_TRIP_YARDS = 250

-- True when two waypoints are within `yards` of each other. Needs Astrolabe's map sizes; without it
-- nothing counts as close.
local function areWaypointsClose(first, second, yards)
	local firstZone = getAstrolabe() and findZoneIndex(first.continent, first.mapZone)
	local distance = firstZone and getWaypointDistance(first.continent, firstZone, first.x, first.y, second)
	return distance ~= nil and distance <= yards
end
Waypoints.areWaypointsClose = areWaypointsClose

local function pickNearestWaypoint(entries)
	local continent, zone, px, py = getPlayerZonePosition()
	local deferTurnins = false
	for _, entry in ipairs(entries) do
		if entry.currentStep and entry.status == "active" then
			deferTurnins = true
			break
		end
	end
	local function isEligible(entry)
		return not deferTurnins or entry.status ~= "turnin" or entry.turninPriority
	end
	local function hasWaypointPriority(entry)
		return entry.waypointPriority or (entry.status == "turnin" and entry.turninPriority)
	end
	local hasPriorityWaypoint = false
	for _, entry in ipairs(entries) do
		if isEligible(entry) and hasWaypointPriority(entry) then
			hasPriorityWaypoint = true
			break
		end
	end
	-- A hand-in near where an active quest of the step ends waits for it, unless it is close by: with Blackrock
	-- Champions 300 yards north of Lakeshire, the arrow sent the player 300 yards south to Verner Osgood and back,
	-- while Blackrock Bounty is handed in to Guard Howe in Lakeshire as well. One trip does both.
	local function handedInOnTheSameTrip(entry, distance)
		if entry.status ~= "turnin" or entry.turninPriority or not distance or distance <= SAME_TRIP_PASSING then
			return false
		end
		-- Unless handing it in leads away: Gather Rot Blossoms, ready for Tavernkeep Smitts in Darkshire where The
		-- Night Watch ends too, gives Juice Delivery for Abercrombie in the west. Smitts first, then one trip west.
		for _, followUp in ipairs(entry.followUps or {}) do
			local nextSpot = followUp.objectiveWaypoint or followUp.turninWaypoint
			local nextZone = nextSpot and findZoneIndex(nextSpot.continent, nextSpot.mapZone)
			local gone = nextZone and getWaypointDistance(nextSpot.continent, nextZone, nextSpot.x, nextSpot.y,
				entry.waypoint)
			if nextSpot and (nextSpot.mapZone ~= entry.waypoint.mapZone or gone and gone > SAME_TRIP_YARDS) then
				return false
			end
		end
		for _, other in ipairs(entries) do
			local finish = other.currentStep and other.finishWaypoint
			local finishZone = finish and findZoneIndex(finish.continent, finish.mapZone)
			local apart = finishZone and getWaypointDistance(finish.continent, finishZone, finish.x, finish.y,
				entry.waypoint)
			if apart and apart <= SAME_TRIP_YARDS then
				return true
			end
		end
		return false
	end
	if continent then
		local best, bestDistance, bestWaypointPriority, bestStatusPriority
		for _, entry in ipairs(entries) do
			local waypoint = entry.waypoint
			local distance = getTravelDistance(continent, zone, px, py, waypoint)
			if handedInOnTheSameTrip(entry, distance) then
				distance = nil
			end
			if distance and entry.status == "turnin" then
				distance = countedTurninDistance(distance)
			end
			if distance then
				local waypointPriority = hasWaypointPriority(entry) and 1 or 2
				local statusPriority = TRACKER_PRIORITY[entry.status] or 5
				if not best or distance < bestDistance
					or (distance == bestDistance and (waypointPriority < bestWaypointPriority
						or (waypointPriority == bestWaypointPriority and statusPriority < bestStatusPriority))) then
					best, bestDistance = waypoint, distance
					bestWaypointPriority, bestStatusPriority = waypointPriority, statusPriority
				end
			end
		end
		if best then
			return best
		end
	end
	-- Fallback: player is in another zone (or position unreadable), so distance
	-- can't be compared - fall back to priority order (turn-in first).
	local bestPriority
	for _, entry in ipairs(entries) do
		if isEligible(entry) and (not hasPriorityWaypoint or hasWaypointPriority(entry)) then
			local priority = TRACKER_PRIORITY[entry.status] or 5
			if not bestPriority or priority < bestPriority then
				bestPriority = priority
			end
		end
	end
	for _, entry in ipairs(entries) do
		if isEligible(entry) and (not hasPriorityWaypoint or hasWaypointPriority(entry))
			and (TRACKER_PRIORITY[entry.status] or 5) == bestPriority then
			return entry.waypoint
		end
	end
end

-- The arrow's destination: the first stop of the planned route (Route.lua), or, with the position unreadable, the
-- nearest by the older rules.
local function pickDestination(entries)
	return addon.Route and addon.Route.pick(entries) or pickNearestWaypoint(entries)
end

-- /aq arrow: every destination the automatic arrow weighs, with its status and distance.
-- With no waypoint to show, what the step still waits for and why: in Dun Morogh at level 10 the arrow had
-- nothing and the Kharanos step would not finish, with no way to see which quest held it.
local function explainWaitingStep(out, step)
	local QuestState = addon.QuestState
	local shown = 0
	for _, task in ipairs(step.tasks or {}) do
		local questId = type(task) == "table" and (task.questId or (task.questIds and task.questIds[1]))
		if questId and taskIsPlayerRaceAvailable(task) and QuestState.isTaskRequired(task)
			and not isQuestSatisfied(questId) and not QuestState.isTaskSuperseded(task)
			and not QuestState.isPrerequisiteSkipped(task) then
			local status = getQuestTaskState(task)
			local reasons = {}
			local waitLevel = QuestState.getWaitLevel(task, status)
			if waitLevel or (status == "locked" and task.minLevel and (UnitLevel("player") or 1) < task.minLevel) then
				reasons[#reasons + 1] = ("level %d"):format(waitLevel or task.minLevel)
			end
			for _, prerequisite in ipairs(task.prerequisiteQuestIds or {}) do
				if not isQuestSatisfied(prerequisite) then
					reasons[#reasons + 1] = ("after quest %d"):format(prerequisite)
				end
			end
			if task.onlyInPickupZone and task.pickupWaypoint then
				reasons[#reasons + 1] = "only in " .. task.pickupWaypoint.mapZone
			end
			for _, parent in ipairs(task.activeParentQuestIds or {}) do
				reasons[#reasons + 1] = ("only while quest %d is in the log"):format(parent)
			end
			out(("  waiting: %s [%s]%s"):format(task.text or tostring(questId), status,
				#reasons > 0 and (" " .. table.concat(reasons, ", ")) or ""))
			shown = shown + 1
		end
	end
	if shown == 0 then
		out("  This step has nothing left to do.")
		-- Why the guide does not go on: the next steps for this character and what holds each.
		local listed = 0
		for index = (state.currentStep or 0) + 1, #state.activeGuide.steps do
			local later = state.activeGuide.steps[index]
			if listed < 4 and (later.questId or later.questIds) and addon.Steps.stepIsRaceAvailable(later) then
				listed = listed + 1
				out(("  next: step %d (%s) levels %s-%s, open %s, something to do %s"):format(index,
					later.zone or "?", tostring(later.minLevel), tostring(later.maxLevel),
					addon.Steps.stepIsAvailable(later) and "yes" or "no",
					addon.Steps.stepHasActionableQuest(later) and "yes" or "no"))
			end
		end
	end
end

-- The arrow's reasoning, one line at a time to `out`: /aq arrow prints it, /aq report copies it.
local function describeArrow(out)
	local step = findCurrentStep()
	if not step then
		out("No active step.")
		return
	end
	local continent, zone, px, py = getPlayerZonePosition()
	out(("Arrow: step %d (%s), position %s, Astrolabe %s, world map %s"):format(
		state.currentStep or 0, step.zone or "?",
		continent and ("%d/%d %.1f, %.1f"):format(continent, zone, px, py) or "unreadable",
		getAstrolabe() and "yes" or "no",
		(WorldMapFrame and WorldMapFrame:IsShown()) and "open" or "closed"))
	local entries = collectActionableWaypoints(step)
	local picked = #entries > 0 and pickDestination(entries)
	if #entries == 0 or entries[1].waitingFallback or entries[1].elsewhere then
		explainWaitingStep(out, step)
	end
	for _, entry in ipairs(entries) do
		local distance = continent and getTravelDistance(continent, zone, px, py, entry.waypoint)
		out(("  %s %s [%s%s] %s, %.1f, %.1f: %s"):format(
			entry.waypoint == picked and "|cff67d391>|r" or " ",
			entry.waypoint.title or entry.waypoint.text, entry.status,
			(entry.currentStep and ", this step" or "") .. (entry.waitingFallback and ", above the level lead" or "")
				.. (entry.elsewhere and ", in the log elsewhere" or "") .. (entry.openElsewhere and ", open in another step" or "") .. (entry.timed and ", timer running" or ""),
			entry.waypoint.mapZone, entry.waypoint.x, entry.waypoint.y,
			distance and ("%.0f%s"):format(distance, entry.status == "turnin"
				and (" (counts %.0f)"):format(countedTurninDistance(distance)) or "") or "no distance"))
	end
	if manualWaypoint then
		out(("  set by hand: %s, %s %.1f, %.1f"):format(manualWaypoint.title or manualWaypoint.text or "?",
			manualWaypoint.mapZone or "?", manualWaypoint.x or 0, manualWaypoint.y or 0))
	end
end

function addon:ExplainArrow()
	describeArrow(function(line) self:Print(line) end)
end

function addon:SetNearestWaypoint()
	local step = findCurrentStep()
	if not step then
		self:Print("No active step.")
		return
	end
	local waypoints = collectActionableWaypoints(step)
	if #waypoints == 0 then
		self:Print("No quests with a waypoint right now.")
		return
	end
	self:SetWaypoint(pickDestination(waypoints))
end

-- Route help. A target in another zone is reached by air when the character knows a flight path in
-- the zone it stands in and one in the target zone (on the same continent): the arrow then points to
-- the local flight master first, with where to fly. Otherwise it points at the target and names its
-- zone. Flight masters come from FlightMasters.lua; known paths from the taxi map or the guide.
local function shortNodeName(entry)
	return entry.node:match("^([^,]+)") or entry.node
end

local function isFlightPathKnown(entry)
	local known = state.db and state.db.knownFlightPaths
	return known and (known[entry.node] or known[shortNodeName(entry)]) and true or false
end

-- The flight the arrow would take to a target in another zone: the flight masters at both ends and,
-- with Astrolabe, the walks to and from them. Nil when there is none or walking is shorter.
local function findFlight(target)
	local currentZone = getCurrentZoneName()
	if not target or not target.mapZone or not currentZone or currentZone == target.mapZone then
		return nil
	end
	local playerFaction = UnitRace and addon.RACE_FACTIONS[select(2, UnitRace("player"))]
	local continent, _, playerX, playerY = getPlayerZonePosition()
	local landing, landingDistance, departure, departureDistance
	for _, entry in ipairs(addon.FLIGHT_MASTERS or {}) do
		if (entry.faction == "both" or entry.faction == playerFaction) and isFlightPathKnown(entry) then
			if entry.mapZone == target.mapZone and entry.continent == target.continent then
				local distance = math.sqrt((entry.x - target.x) ^ 2 + (entry.y - target.y) ^ 2)
				if not landing or distance < landingDistance then
					landing, landingDistance = entry, distance
				end
			elseif entry.mapZone == currentZone and entry.continent == target.continent then
				local distance = playerX and math.sqrt((entry.x - playerX) ^ 2 + (entry.y - playerY) ^ 2) or 0
				if not departure or distance < departureDistance then
					departure, departureDistance = entry, distance
				end
			end
		end
	end
	-- No known flight path in the target's zone (Badlands has none for the Alliance): land at the known one
	-- nearest to the target on its continent. From Booty Bay the arrow pointed 8,400 yards on foot to Lotwil
	-- Veriatus in the Badlands; Thelsamar is a short walk from there.
	if not landing and departure and continent == target.continent then
		for _, entry in ipairs(addon.FLIGHT_MASTERS or {}) do
			if (entry.faction == "both" or entry.faction == playerFaction) and isFlightPathKnown(entry)
				and entry.continent == target.continent and entry.mapZone ~= currentZone then
				local entryZone = findZoneIndex(entry.continent, entry.mapZone)
				local distance = entryZone and getWaypointDistance(entry.continent, entryZone, entry.x, entry.y, target)
				if distance and (not landing or distance < landingDistance) then
					landing, landingDistance = entry, distance
				end
			end
		end
	end
	if not landing or not departure or (continent and continent ~= target.continent) then
		return nil
	end
	-- Walk when that is shorter than the walks to and from the flight masters: Rhag Garmason is 400 yards
	-- across the Thandol Span, but the arrow sent the player 1000 yards to Refuge Pointe to fly to Menethil.
	local flight = {departure = departure, landing = landing}
	if continent then
		local _, zone = getPlayerZonePosition()
		local direct = getWaypointDistance(continent, zone, playerX, playerY, target)
		local toDeparture = getWaypointDistance(continent, zone, playerX, playerY, departure)
		local landingZone = findZoneIndex(landing.continent, landing.mapZone)
		local fromLanding = landingZone and getWaypointDistance(landing.continent, landingZone, landing.x, landing.y, target)
		if direct and toDeparture and fromLanding and direct <= toDeparture + fromLanding then
			return nil
		end
		-- Landing outside the target's zone, the walk from there is a straight line on the map, over sea and
		-- mountains: only a landing at least twice as near the target as the player counts. From Astranaar and
		-- Auberdine the arrow flew the player to Ratchet for Duke Hydraxis' island in Azshara.
		if landing.mapZone ~= target.mapZone and direct and fromLanding and fromLanding * 2 > direct then
			return nil
		end
		local departureZone = findZoneIndex(departure.continent, departure.mapZone)
		flight.direct, flight.toDeparture, flight.fromLanding = direct, toDeparture, fromLanding
		flight.flown = departureZone and getWaypointDistance(departure.continent, departureZone, departure.x, departure.y, landing)
	end
	-- How long the flight takes when it is a direct one: the time flown before, or the estimate.
	local measured = addon.db and addon.db.global and addon.db.global.flightTimes
	flight.seconds = measured and measured[departure.node .. " > " .. landing.node]
		or addon.FLIGHT_TIMES and addon.FLIGHT_TIMES[departure.node] and addon.FLIGHT_TIMES[departure.node][landing.node]
	return flight
end

-- A flight's time counts as the yards run in that time (7 a second; flight paths fly 32), so the arrow
-- weighs a flown target by the trip it shows. In a straight line the crocolisks were closer to Thelsamar
-- than Prospector Stormpike in Ironforge: the arrow sent the player to the flight master, then away from it.
local RUN_SPEED, FLIGHT_SPEED = 7, 32
-- The destination the automatic arrow chose last (Waypoints.getAutoDestination).
local autoDestination

getTravelDistance = function(continent, zone, playerX, playerY, target)
	local direct = getWaypointDistance(continent, zone, playerX, playerY, target)
	local flight = direct and target.mapZone ~= getCurrentZoneName() and findFlight(target)
	if not flight or not flight.toDeparture or not flight.fromLanding then
		return direct
	end
	local flown = flight.seconds and flight.seconds * RUN_SPEED
		or flight.flown and flight.flown * RUN_SPEED / FLIGHT_SPEED
	return flown and math.min(direct, flight.toDeparture + flown + flight.fromLanding) or direct
end
Waypoints.getTravelDistance = getTravelDistance
function Waypoints.getAutoDestination()
	return autoDestination
end

-- The flight path the arrow last said to fly to, marked on the taxi map (markPlannedFlight).
local plannedLanding

local function planTravel(target)
	local flight = findFlight(target)
	if not flight then
		return nil
	end
	local departure, landing, seconds = flight.departure, flight.landing, flight.seconds
	plannedLanding = landing.node
	local duration = seconds and (" (about %d:%02d)"):format(math.floor(seconds / 60), seconds % 60) or ""
	return {
		continent = departure.continent, mapZone = departure.mapZone, x = departure.x, y = departure.y,
		text = departure.master,
		title = ("%s - Fly to %s%s: %s"):format(departure.master, shortNodeName(landing), duration,
			target.title or target.text),
	}
end

-- A copy of a target in another zone whose title also names that zone.
local function withZoneHint(target)
	local currentZone = getCurrentZoneName()
	if not target or not target.mapZone or not currentZone or currentZone == target.mapZone then
		return target
	end
	local copy = {}
	for key, value in pairs(target) do
		copy[key] = value
	end
	copy.title = ("%s (%s)"):format(target.title or target.text, target.mapZone)
	return copy
end

-- A target on another continent: the boat or zeppelin there (Crossings.lua) whose walk to its dock here and from
-- its dock there to the target is shortest, for the player's faction. From Ironforge the arrow pointed 25,000
-- yards across the sea at Liv Rizzlefix in Ratchet; it now goes to Booty Bay's boat to Ratchet, by air when a
-- flight path takes the player to the dock's zone. Nil on the same continent, or with no crossing known.
local function planCrossing(target)
	local continent, zone, playerX, playerY = getPlayerZonePosition()
	if not target or not target.continent or not continent or not zone or continent == target.continent then
		return nil
	end
	local playerFaction = UnitRace and addon.RACE_FACTIONS[select(2, UnitRace("player"))]
	local best, bestCost, bestHere, bestThere
	for _, crossing in ipairs(addon.CROSSINGS or {}) do
		if crossing.faction == "Neutral" or crossing.faction == playerFaction then
			for side = 1, 2 do
				local here, there = crossing.ends[side], crossing.ends[3 - side]
				if here.continent == continent and there.continent == target.continent then
					local toDock = getWaypointDistance(continent, zone, playerX, playerY, here)
					local thereZone = findZoneIndex(there.continent, there.mapZone)
					local fromDock = thereZone and getWaypointDistance(there.continent, thereZone, there.x, there.y, target)
					if toDock and fromDock and (not bestCost or toDock + fromDock < bestCost) then
						best, bestCost, bestHere, bestThere = crossing, toDock + fromDock, here, there
					end
				end
			end
		end
	end
	if not best then
		return nil
	end
	local dock = {
		continent = bestHere.continent, mapZone = bestHere.mapZone, x = bestHere.x, y = bestHere.y,
		text = ("%s to %s"):format(best.kind, bestThere.mapZone),
		-- Short, as a flight goes in front of it: "Boat to Dustwallow Marsh: Liv Rizzlefix".
		title = ("%s to %s: %s"):format(best.kind, bestThere.mapZone, target.text or target.title),
		crossing = best.name,
		questId = target.questId,
	}
	return planTravel(dock) or withZoneHint(dock)
end

Waypoints.planTravel = planTravel
Waypoints.withZoneHint = withZoneHint
Waypoints.planCrossing = planCrossing

-- Automatically sets the nearest waypoint when quests or player position change.
local lastAutoSignature
local autoWaypointUpdateElapsed = 0
local lastAutoWaypointPosition

local function updateAutoWaypointPosition(elapsed)
	if not state.db or not state.db.autoWaypoint then
		lastAutoWaypointPosition = nil
		autoWaypointUpdateElapsed = 0
		return
	end
	autoWaypointUpdateElapsed = autoWaypointUpdateElapsed + elapsed
	if autoWaypointUpdateElapsed < 0.5 then
		return
	end
	autoWaypointUpdateElapsed = 0
	local continent, zone, x, y = getPlayerZonePosition()
	if not continent then
		return
	end
	local position = ("%d:%d:%d:%d"):format(continent, zone, math.floor(x + 0.5), math.floor(y + 0.5))
	if position ~= lastAutoWaypointPosition then
		lastAutoWaypointPosition = position
		addon:AutoWaypoint()
	end
end

-- A waypoint clicked in the tracker for one objective (Felix's Bucket of Bolts) is let go once that
-- objective is done, so the arrow moves on to the next item instead of staying where it was looted.
local function manualObjectiveDone()
	local wanted = {}
	for _, questId in ipairs(manualWaypointQuestIds or {}) do
		wanted[questId] = true
	end
	for _, step in ipairs(state.activeGuide and state.activeGuide.steps or {}) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and wanted[task.questId] and task.objectiveWaypoints then
				local status, objectives = getQuestTaskState(task)
				for _, destination in ipairs(status == "active" and task.objectiveWaypoints or {}) do
					local spot = destination.waypoint
					if spot.mapZone == manualWaypoint.mapZone and spot.x == manualWaypoint.x
						and spot.y == manualWaypoint.y then
						for _, objective in ipairs(objectives or {}) do
							local current, maximum = objective:match("(%d+)%s*/%s*(%d+)")
							if objective:find(destination.objectiveText, 1, true)
								and (current and tonumber(current) >= tonumber(maximum)
									or not current and objectives.done and objectives.done[objective]) then
								return true
							end
						end
					end
				end
			end
		end
	end
	return false
end

function addon:AutoWaypoint()
	if not state.db or not state.db.autoWaypoint then
		return
	end
	if manualWaypoint then
		local manualQuestComplete = manualWaypointQuestIds and #manualWaypointQuestIds > 0
		if manualQuestComplete then
			for _, questId in ipairs(manualWaypointQuestIds) do
				if not isQuestSatisfied(questId) then
					manualQuestComplete = false
					break
				end
			end
		end
		if not manualQuestComplete and not manualObjectiveDone() then
			local continent, zone, playerX, playerY = getPlayerZonePosition()
			local waypointZone = manualWaypoint.zoneIndex
				or self:FindZoneIndex(manualWaypoint.continent, manualWaypoint.mapZone)
			if not waypointZone or continent ~= manualWaypoint.continent or zone ~= waypointZone then
				return
			end
			local dx = (manualWaypoint.x - playerX) * 1.5
			local dy = manualWaypoint.y - playerY
			if dx * dx + dy * dy > MANUAL_WAYPOINT_ARRIVAL_DISTANCE * MANUAL_WAYPOINT_ARRIVAL_DISTANCE then
				return
			end
		end
		manualWaypoint = nil
		manualWaypointQuestIds = nil
	end
	local step = findCurrentStep()
	if not step then
		lastAutoSignature = nil
		self.worldMarkerWaypoint = nil
		sendWorldMarker(nil)
		if self.tomTomWaypoint and TomTom and TomTom.RemoveWaypoint then
			pcall(TomTom.RemoveWaypoint, TomTom, self.tomTomWaypoint)
			self.tomTomWaypoint = nil
		end
		return
	end
	local waypoints = collectActionableWaypoints(step)
	-- With the world map open the position cannot be read, and the distance-free fallback picked another
	-- quest: the arrow left Rhag Garmason (The Thandol Span) for the Witherbark trolls while the player
	-- looked at the map. Keep the current target until the map closes (instances, where the position is
	-- never readable, still use the fallback).
	if self.tomTomWaypoint and lastAutoSignature and #waypoints > 0
		and WorldMapFrame and WorldMapFrame:IsShown() then
		return
	end
	local destinationWaypoint = #waypoints > 0 and pickDestination(waypoints)
	-- The tracker puts the quest the arrow goes to first, so both show the same next step.
	autoDestination = destinationWaypoint or nil
	-- Inside a dungeon or raid with mod-coordinates the dungeon arrow takes over: the world arrow only pointed at the
	-- entrance, with no distance. The guide's destination goes to the dungeon arrow, which finds it by name there.
	if addon.InstanceArrow and addon.InstanceArrow.isActive and addon.InstanceArrow.isActive() then
		addon.InstanceArrow.setGuideDestination(destinationWaypoint or nil)
		sendWorldMarker(nil)
		if self.tomTomWaypoint and TomTom and TomTom.RemoveWaypoint then
			pcall(TomTom.RemoveWaypoint, TomTom, self.tomTomWaypoint)
			self.tomTomWaypoint = nil
		end
		lastAutoSignature = nil
		return
	end
	plannedLanding = nil
	-- Along a recorded path when the target lies at its end (Paths.lua): the way down to Faldir's Cove.
	local alongPath = destinationWaypoint and addon.Paths and addon.Paths.steer(destinationWaypoint)
	local waypoint = destinationWaypoint
		and (alongPath or planCrossing(destinationWaypoint) or planTravel(destinationWaypoint)
			or withZoneHint(destinationWaypoint))
	-- Which stop of the planned route this is, before the arrow's text: "1/5 Gaxim Rustfizzle - Pick up: ...".
	local stops = addon.Route and addon.Route.getLastStops()
	if waypoint and stops and #stops > 1 and stops[1].entry.waypoint == destinationWaypoint then
		local numbered = {}
		for key, value in pairs(waypoint) do
			numbered[key] = value
		end
		numbered.title = ("1/%d %s"):format(#stops, waypoint.title or waypoint.text or "")
		waypoint = numbered
	end
	if addon.RouteMap then
		addon.RouteMap.refresh()
	end
	local destination = waypoint and ("%s@%s:%s:%s:%s"):format(
		waypoint.title or waypoint.text, waypoint.continent, waypoint.mapZone, waypoint.x, waypoint.y) or ""
	local signature = ("%s:%d:%s|%s"):format(
		state.activeGuideId or "",
		state.currentStep,
		getCurrentZoneName() or "",
		destination
	)
	if signature == lastAutoSignature then
		if not waypoint or not TomTom or not TomTom.WaypointExists then
			return
		end
		local zone = self.FindZoneIndex and self:FindZoneIndex(waypoint.continent, waypoint.mapZone)
		if not zone then
			return
		end
		local succeeded, exists = pcall(TomTom.WaypointExists, TomTom,
			waypoint.continent, zone, waypoint.x, waypoint.y, waypoint.title or waypoint.text)
		if succeeded and exists then
			return
		end
	end
	lastAutoSignature = signature
	if destinationWaypoint then
		self:SetWaypoint(waypoint, true)
	else
		self.worldMarkerWaypoint = nil
		sendWorldMarker(nil)
		if self.tomTomWaypoint and TomTom and TomTom.RemoveWaypoint then
			pcall(TomTom.RemoveWaypoint, TomTom, self.tomTomWaypoint)
			self.tomTomWaypoint = nil
		end
	end
end

local function refreshFlightPathProgress(maxDistance)
	if recordFlightPathsNearPlayer(maxDistance) then
		addon:RefreshGuide()
	end
end

-- Flight times on the taxi map. FLIGHT_TIMES (FlightTimes.lua) estimates every direct flight from the server's
-- paths; a route of several hops adds up its hops. A flight the player has made is timed and remembered for all
-- characters (AceDB global), and that time wins over the estimate.
local pendingFlight

local function formatFlightTime(seconds)
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function getCurrentTaxiNode()
	for index = 1, (NumTaxiNodes and NumTaxiNodes() or 0) do
		if TaxiNodeGetType(index) == "CURRENT" then
			return TaxiNodeName(index)
		end
	end
end

local function getMeasuredFlights()
	local global = addon.db and addon.db.global
	if global then
		global.flightTimes = global.flightTimes or {}
		return global.flightTimes
	end
end

local function getHopTime(from, to)
	local measured = getMeasuredFlights()
	if measured and measured[from .. " > " .. to] then
		return measured[from .. " > " .. to], true
	end
	local direct = addon.FLIGHT_TIMES and addon.FLIGHT_TIMES[from]
	return direct and direct[to], false
end

-- The taxi map node nearest a hop's end (TaxiGetSrcX / TaxiGetDestX give positions, not nodes).
local function findTaxiNodeAt(x, y)
	local best, bestDistance
	for index = 1, NumTaxiNodes() do
		local nodeX, nodeY = TaxiNodePosition(index)
		local distance = (nodeX - x) ^ 2 + (nodeY - y) ^ 2
		if not bestDistance or distance < bestDistance then
			best, bestDistance = TaxiNodeName(index), distance
		end
	end
	return best
end

-- Seconds to fly to a taxi map slot, and whether that time was measured; nil when a hop is unknown.
local function getFlightTime(slot)
	local from, to = getCurrentTaxiNode(), TaxiNodeName(slot)
	if not from or not to then
		return nil
	end
	local seconds, measured = getHopTime(from, to)
	local routes = GetNumRoutes and GetNumRoutes(slot) or 1
	if measured or routes <= 1 then
		return seconds, measured
	end
	local total, allMeasured = 0, true
	for route = 1, routes do
		local hopFrom = findTaxiNodeAt(TaxiGetSrcX(slot, route), TaxiGetSrcY(slot, route))
		local hopTo = findTaxiNodeAt(TaxiGetDestX(slot, route), TaxiGetDestY(slot, route))
		local hop, hopMeasured = getHopTime(hopFrom, hopTo)
		if not hop then
			return nil
		end
		total, allMeasured = total + hop, allMeasured and hopMeasured
	end
	return total, allMeasured
end

-- FlightMap, when installed, adds its own "Flight time" line to the same tooltip.
local function showFlightTime(button)
	local slot = button and button.GetID and button:GetID()
	if not slot or FLIGHTMAP_FLIGHTS or TaxiNodeGetType(slot) ~= "REACHABLE" then
		return
	end
	local seconds, measured = getFlightTime(slot)
	if seconds then
		GameTooltip:AddLine(("Flight time: %s%s"):format(formatFlightTime(seconds), measured and "" or " (estimate)"),
			0.4, 0.82, 0.57)
		GameTooltip:Show()
	end
end

local flightWatcher
local function startFlightTimer(slot)
	-- The time is worked out while the taxi map is still open; the bar starts when the flight leaves.
	pendingFlight = {from = getCurrentTaxiNode(), to = TaxiNodeName(slot), started = GetTime(),
		expected = getFlightTime(slot)}
	-- Leaving and landing are also seen on UnitOnTaxi, in case the control events do not come.
	if not flightWatcher and CreateFrame and UnitOnTaxi then
		flightWatcher = CreateFrame("Frame")
		flightWatcher:SetScript("OnUpdate", function(self)
			local flight = pendingFlight
			if not flight then
				self:Hide()
			elseif UnitOnTaxi("player") then
				if not flight.departed then
					Waypoints.markFlightDeparted()
				end
			elseif flight.departed then
				Waypoints.finishFlight()
			elseif GetTime() - flight.started > 15 then
				pendingFlight = nil
			end
		end)
	end
	if flightWatcher then
		flightWatcher:Show()
	end
end

local flightHooksInstalled = false
local function installFlightHooks()
	if flightHooksInstalled or not hooksecurefunc then
		return
	end
	if TaxiNodeOnButtonEnter then
		hooksecurefunc("TaxiNodeOnButtonEnter", showFlightTime)
	end
	if TakeTaxiNode then
		hooksecurefunc("TakeTaxiNode", startFlightTimer)
	end
	flightHooksInstalled = true
end

-- A bar counting down the flight while flying (option flightTimerBar, on by default); drag it to move it.
local flightBar
local function getFlightBar()
	if flightBar then
		return flightBar
	end
	flightBar = CreateFrame("StatusBar", "AzerothQuestFlightTimer", UIParent)
	flightBar:SetSize(220, 16)
	local position = state.db and state.db.flightTimerPosition
	if position then
		flightBar:SetPoint(position[1], UIParent, position[2], position[3], position[4])
	else
		flightBar:SetPoint("TOP", UIParent, "TOP", 0, -150)
	end
	flightBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	flightBar:SetStatusBarColor(0.4, 0.82, 0.57)
	flightBar:SetMinMaxValues(0, 1)
	flightBar.background = flightBar:CreateTexture(nil, "BACKGROUND")
	flightBar.background:SetAllPoints()
	flightBar.background:SetTexture(0, 0, 0, 0.55)
	flightBar.text = flightBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	flightBar.text:SetPoint("CENTER")
	flightBar:SetMovable(true)
	flightBar:EnableMouse(true)
	flightBar:RegisterForDrag("LeftButton")
	flightBar:SetScript("OnDragStart", flightBar.StartMoving)
	flightBar:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relativePoint, x, y = self:GetPoint()
		if state.db then
			state.db.flightTimerPosition = {point, relativePoint, x, y}
		end
	end)
	flightBar:SetScript("OnUpdate", function(self)
		local flight = self.flight
		if not flight then
			self:Hide()
			return
		end
		local elapsed = GetTime() - flight.started
		-- With no time known for the route the bar counts up instead of down.
		local shown = flight.expected and math.max(flight.expected - elapsed, 0) or elapsed
		self:SetValue(flight.expected and math.min(elapsed / flight.expected, 1) or 0)
		self.text:SetText(("%s  %s%d:%02d"):format(flight.to:match("^([^,]+)") or flight.to,
			flight.expected and "" or "+", math.floor(shown / 60), math.floor(shown % 60)))
	end)
	flightBar:Hide()
	return flightBar
end

local function showFlightBar(flight)
	if not flight.to or not state.db or state.db.flightTimerBar == false then
		return
	end
	local barFrame = getFlightBar()
	barFrame.flight = flight
	barFrame:Show()
end

local function hideFlightBar()
	if flightBar then
		flightBar.flight = nil
		flightBar:Hide()
	end
end

-- Control goes when the flight leaves and comes back on landing: the flight's time is kept for that route. A
-- click that did not take off (too little money) lost no control and is not timed.
local function markFlightDeparted()
	if pendingFlight then
		pendingFlight.departed = true
		pendingFlight.started = GetTime()
		showFlightBar(pendingFlight)
	end
end

local function finishFlight()
	local flight = pendingFlight
	pendingFlight = nil
	hideFlightBar()
	local measured = getMeasuredFlights()
	if not flight or not flight.departed or not flight.from or not flight.to or not measured
		or (UnitOnTaxi and UnitOnTaxi("player")) then
		return
	end
	local seconds = math.floor(GetTime() - flight.started + 0.5)
	if seconds >= 10 and seconds <= 3600 then
		measured[flight.from .. " > " .. flight.to] = seconds
	end
end

local function recordFlightPathsFromTaxiMap()
	if not state.db or not NumTaxiNodes or not TaxiNodeName or not TaxiNodeGetType then
		return false
	end
	state.db.knownFlightPaths = state.db.knownFlightPaths or {}
	local foundFlightPath = false
	for nodeIndex = 1, NumTaxiNodes() do
		local nodeName = TaxiNodeName(nodeIndex)
		local nodeType = TaxiNodeGetType(nodeIndex)
		if nodeName and (nodeType == "CURRENT" or nodeType == "REACHABLE")
			and not state.db.knownFlightPaths[nodeName] then
			state.db.knownFlightPaths[nodeName] = true
			foundFlightPath = true
		end
	end
	return foundFlightPath
end

local flightPathTrackingElapsed = 0
local function updateFlightPathTracking(elapsed)
	flightPathTrackingElapsed = flightPathTrackingElapsed + elapsed
	if flightPathTrackingElapsed < 1 then
		return
	end
	flightPathTrackingElapsed = 0
	refreshFlightPathProgress(1.5)
end

-- Makes the next automatic update set its waypoint again (after the option changes).
function Waypoints.resetAutoSignature()
	lastAutoSignature = nil
end

Waypoints.getPlayerZonePosition = getPlayerZonePosition
Waypoints.getAstrolabe = function() return getAstrolabe() end
Waypoints.findZoneIndex = findZoneIndex
Waypoints.getWaypointDistance = getWaypointDistance
Waypoints.chooseNearestWaypoint = chooseNearestWaypoint
Waypoints.describeArrow = describeArrow
Waypoints.getTaskWaypoint = getTaskWaypoint
Waypoints.collectActionableWaypoints = collectActionableWaypoints
Waypoints.recordFlightPathsNearPlayer = recordFlightPathsNearPlayer
Waypoints.pickNearestWaypoint = pickNearestWaypoint
Waypoints.updateAutoWaypointPosition = updateAutoWaypointPosition
Waypoints.refreshFlightPathProgress = refreshFlightPathProgress
Waypoints.recordFlightPathsFromTaxiMap = recordFlightPathsFromTaxiMap
Waypoints.installFlightHooks = installFlightHooks

-- On the taxi map, the flight path the arrow said to fly to gets a pulsing ring and "Fly here": at Gryth Thurden
-- the arrow said "Fly to Thelsamar" and the map showed a dozen flight paths alike.
local flightMarker
function Waypoints.markPlannedFlight()
	if flightMarker then
		flightMarker:Hide()
	end
	if not plannedLanding or not NumTaxiNodes or not TaxiNodeName or not TaxiFrame or not CreateFrame then
		return nil
	end
	for index = 1, NumTaxiNodes() do
		local button = _G["TaxiButton" .. index]
		if button and TaxiNodeName(index) == plannedLanding
			and not (TaxiNodeGetType and TaxiNodeGetType(index) == "CURRENT") then
			if not flightMarker then
				flightMarker = CreateFrame("Frame", nil, TaxiFrame)
				flightMarker:SetSize(40, 40)
				flightMarker:SetFrameLevel(TaxiFrame:GetFrameLevel() + 10)
				local ring = flightMarker:CreateTexture(nil, "OVERLAY")
				ring:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
				ring:SetBlendMode("ADD")
				ring:SetVertexColor(0.4, 1, 0.5)
				ring:SetAllPoints()
				local label = flightMarker:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				label:SetPoint("BOTTOM", flightMarker, "TOP", 0, -6)
				label:SetText("Fly here")
				label:SetTextColor(0.4, 1, 0.5)
				flightMarker.elapsed = 0
				flightMarker:SetScript("OnUpdate", function(self, elapsed)
					self.elapsed = self.elapsed + elapsed
					self:SetAlpha(0.6 + 0.4 * math.abs(math.sin(self.elapsed * 3)))
				end)
			end
			flightMarker:ClearAllPoints()
			flightMarker:SetPoint("CENTER", button, "CENTER")
			flightMarker:Show()
			return index
		end
	end
	return nil
end
Waypoints.finishFlight = finishFlight
Waypoints.markFlightDeparted = markFlightDeparted
-- /aq flight: what the addon knows about flights, to see why a time or the bar is missing.
function addon:ExplainFlight()
	local flight = pendingFlight
	local measured = getMeasuredFlights()
	local count = 0
	for _ in pairs(measured or {}) do
		count = count + 1
	end
	self:Print(("Flight: times file %s, hooks %s, timer bar %s, %d flights timed"):format(
		addon.FLIGHT_TIMES and "loaded" or "missing (restart WoW)", flightHooksInstalled and "on" or "off (open a taxi map)",
		state.db and state.db.flightTimerBar == false and "off" or "on", count))
	if flight then
		self:Print(("  current: %s > %s, %s, expected %s"):format(tostring(flight.from), tostring(flight.to),
			flight.departed and "flying" or "not left yet", flight.expected and formatFlightTime(flight.expected) or "unknown"))
	end
end
Waypoints.getFlightBarForTest = function() return flightBar end
Waypoints.getFlightTime = getFlightTime
Waypoints.formatFlightTime = formatFlightTime
Waypoints.updateFlightPathTracking = updateFlightPathTracking
Waypoints.withPurpose = withPurpose
