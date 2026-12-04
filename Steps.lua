local addon = AzerothQuest
if not addon then return end
local state = addon.state
local areTaskPrerequisitesMet = addon.QuestState.areTaskPrerequisitesMet
local isQuestSatisfied = addon.QuestState.isQuestSatisfied
local isTaskCompleted = addon.QuestState.isTaskCompleted
local isTaskRequired = addon.QuestState.isTaskRequired
local isTaskSuperseded = addon.QuestState.isTaskSuperseded
local scanQuestLog = addon.QuestState.scanQuestLog
local taskIsPlayerRaceAvailable = addon.QuestState.taskIsPlayerRaceAvailable
local raceFactions = addon.RACE_FACTIONS

-- Guide steps: which step is current, race and level gates, zone matching and step navigation.
local Steps = {}
addon.Steps = Steps

local findCurrentStep

local function saveCurrentStep()
	if state.activeGuideId then
		state.db.guideSteps[state.activeGuideId] = state.currentStep
	end
end

local function normalizeStepIndex(value, stepCount)
	local index = math.floor(tonumber(value) or 1)
	if index < 1 then
		return 1
	end
	if stepCount > 0 and index > stepCount then
		return stepCount
	end
	return index
end

-- A breadcrumb only has to be picked up in its step; it is handed in on the way to the next area.
local function isBreadcrumbTaken(task)
	return task and task.breadcrumb and scanQuestLog()[task.questId] and true or false
end

local function isCompleted(step)
	local questIds = step.questIds or (step.questId and {step.questId})
	if not questIds then
		return false
	end
	local taskAvailability = {}
	local tasksByQuestId = {}
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" then
			local taskQuestIds = task.questIds or (task.questId and {task.questId})
			for _, questId in ipairs(taskQuestIds or {}) do
				local available = taskIsPlayerRaceAvailable(task)
				taskAvailability[questId] = taskAvailability[questId] or available
				tasksByQuestId[questId] = task
			end
		end
	end
	for _, questId in ipairs(questIds) do
		local task = tasksByQuestId[questId]
		if isTaskRequired(task) and taskAvailability[questId] ~= false and not isQuestSatisfied(questId)
			and not (task and isTaskSuperseded(task)) and not isBreadcrumbTaken(task) then
			return false
		end
	end
	return true
end

local function areStepPrerequisitesMet(step)
	for _, prerequisiteQuestId in ipairs(step.prerequisiteQuestIds or {}) do
		if not isQuestSatisfied(prerequisiteQuestId) then
			return false
		end
	end
	return true
end

local function stepIsRaceAvailable(step)
	if not step then
		return false
	end
	if step.races then
		local _, playerRace = UnitRace("player")
		local selectedRace = state.db and state.db.guideRaces and state.db.guideRaces[state.activeGuideId]
		local raceMatches = false
		for _, race in ipairs(step.races) do
			if race == (selectedRace or playerRace) then
				raceMatches = true
				break
			end
		end
		if not raceMatches then
			return false
		end
	end
	return true
end

local function findRaceAvailableStepIndex(startIndex, direction)
	if not state.activeGuide then
		return nil
	end
	while startIndex >= 1 and startIndex <= #state.activeGuide.steps do
		if not state.activeGuide.steps[startIndex].factionNotice and stepIsRaceAvailable(state.activeGuide.steps[startIndex]) then
			return startIndex
		end
		startIndex = startIndex + direction
	end
end

local function stepIsAvailable(step)
	-- The progression guide's steps are mod-individual-progression's stages: only the next one is open, also with its
	-- quests done and only the boss left. A level 60 at stage 0 was sent to stage 7 (Naxxramas and the Scourge
	-- Invasion), whose event quests need nothing before them, among mobs of a later stage.
	local progressionStage = step and step.zone and tonumber(step.zone:match("^Progression (%d+):"))
	if progressionStage and addon.ProgressionTab and addon.ProgressionTab.getStage then
		local stage = addon.ProgressionTab.getStage()
		local nextStage = addon.ProgressionTab.nextStage and addon.ProgressionTab.nextStage(stage) or stage + 1
		return progressionStage == nextStage and stepIsRaceAvailable(step)
	end
	if not step or step.factionNotice or step.autoAdvance then
		return false
	end
	local level = UnitLevel("player") or 1
	local selectedRace = state.db and state.db.guideRaces and state.db.guideRaces[state.activeGuideId]
	local hasQuestGate = step.questId or step.questIds
	if not stepIsRaceAvailable(step) then
		return false
	end
	return (not step.minLevel or level >= step.minLevel)
		and (not step.expiresAtLevel or level < step.expiresAtLevel)
		and (selectedRace or not step.maxLevel or level <= step.maxLevel)
		and areStepPrerequisitesMet(step)
		and (not hasQuestGate or not isCompleted(step))
end

-- A step of the progression guide for another stage than the next one: its quests are not offered from other steps
-- either. In Ironforge at stage 0 the arrow went to the Argent Recruiter for Light's Hope Chapel, a stage 7 quest.
local function isClosedProgressionStep(step)
	return step and step.zone and step.zone:find("^Progression %d+:") and not stepIsAvailable(step) or false
end

local function getStepText(step)
	return step.text
end

local function isFlightPathKnown(flightPathId)
	return flightPathId and state.db and state.db.knownFlightPaths and state.db.knownFlightPaths[flightPathId] or false
end

local function getStepTasks(step)
	local questTasks, notes = {}, {}
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" then
			if taskIsPlayerRaceAvailable(task) then
				table.insert(questTasks, task)
			end
		else
			table.insert(notes, task)
		end
	end
	for _, flightPath in ipairs(step.flightPaths or {}) do
		if not isFlightPathKnown(flightPath.id) then
			table.insert(notes, flightPath.text)
		end
	end
	return questTasks, notes
end

-- Reminders the tracker shows with the quests: a step flight path not learned yet, and a "Set your
-- hearthstone" note while the character is not bound at an inn the note names (Innkeepers.lua; the
-- note names the town as GetBindLocation() returns it). Each has a waypoint to click.
local function isHearthstoneNote(note)
	local lower = note:lower()
	return lower:find("set your hearthstone", 1, true) or lower:find("as your hearthstone", 1, true)
end

-- The inns a hearthstone note names for the player's faction ("Goldshire or Kharanos"), in any case: the
-- Crossroads note says "in the Crossroads", and The Crossroads was never found.
local function findNoteInnkeepers(note)
	local playerRace = UnitRace and select(2, UnitRace("player"))
	local playerFaction = raceFactions[playerRace]
	local matches = {}
	local lowerNote = note:lower()
	for _, entry in ipairs(addon.INNKEEPERS or {}) do
		-- Not an innkeeper the progression module hides at the player's stage (Jessica Chambers, Light's Hope Chapel).
		if (entry.faction == "both" or entry.faction == playerFaction) and lowerNote:find(entry.town:lower(), 1, true)
			and not addon.QuestState.isNpcHidden(entry.innkeeper) then
			matches[#matches + 1] = entry
		end
	end
	return matches
end

-- GetBindLocation() names the town, the inn's subzone (entry.bindLocation: "Thunderbrew Distillery" for
-- Kharanos), or a subzone learned when the player bound there (state.db.bindLocations).
local function isBoundAt(entry)
	local bindLocation = GetBindLocation and GetBindLocation()
	if not bindLocation then
		return false
	end
	local learned = state.db and state.db.bindLocations and state.db.bindLocations[bindLocation]
	return bindLocation == entry.town or bindLocation:find(entry.town, 1, true) ~= nil
		or bindLocation == entry.bindLocation or learned == entry.town
end

-- The inn a hearthstone note reminds of, or nil once bound at any inn it names. A dwarf in Ironforge was
-- told to bind in Goldshire for "Goldshire or Kharanos" while bound in Kharanos: the first inn listed won. Now
-- the inn in the player's zone wins, then the one in the zone holding most of the step's quests for them.
local RACE_CAPITALS = {Human = "Stormwind", Dwarf = "Ironforge", Gnome = "Ironforge", NightElf = "Darnassus",
	Draenei = "The Exodar", Orc = "Orgrimmar", Troll = "Orgrimmar", Tauren = "Thunder Bluff", Scourge = "Undercity",
	BloodElf = "Silvermoon City"}

local function findReminderInnkeeper(note, step)
	local matches = findNoteInnkeepers(note)
	local playerRace = UnitRace and select(2, UnitRace("player"))
	for _, entry in ipairs(matches) do
		if isBoundAt(entry) then
			return nil
		end
	end
	local currentZone = GetRealZoneText and GetRealZoneText() or (GetZoneText and GetZoneText())
	local best, bestCount
	for _, entry in ipairs(matches) do
		if entry.mapZone == currentZone then
			return entry
		end
		local count = 0
		for _, task in ipairs(step.tasks or {}) do
			local waypoint = type(task) == "table" and task.pickupWaypoint
			if waypoint and waypoint.mapZone == entry.mapZone and taskIsPlayerRaceAvailable(task) then
				count = count + 1
			end
		end
		-- Equal (a step of notes only): the inn of the player's race's capital, Ironforge for a dwarf.
		local home = RACE_CAPITALS[playerRace] == entry.town
		if not bestCount or count > bestCount or (count == bestCount and home) then
			best, bestCount = entry, count
		end
	end
	return best
end

-- "<place> is now your home.": the innkeeper the player stands at tells which town that place belongs to.
-- Returns the town, true for a bind message away from a known inn, or nil for any other message.
local BIND_DISTANCE = 4
local function learnBindLocation(message)
	local template = ERR_DEATHBIND_SUCCESS_S or "%s is now your home."
	local pattern = "^" .. template:gsub("([%(%)%.%-%+%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
	local place = message and message:match(pattern)
	local currentZone = GetRealZoneText and GetRealZoneText()
	local continent, _, x, y = addon.Waypoints.getPlayerZonePosition()
	if not place or not continent or not state.db then
		return nil
	end
	for _, entry in ipairs(addon.INNKEEPERS or {}) do
		if entry.mapZone == currentZone and math.abs(entry.x - x) <= BIND_DISTANCE
			and math.abs(entry.y - y) <= BIND_DISTANCE then
			state.db.bindLocations = state.db.bindLocations or {}
			state.db.bindLocations[place] = entry.town
			return entry.town
		end
	end
	return true
end

-- Quests worth taking only when passing their giver's zone (James Hyal 1301 in Stormwind on the way to
-- Menethil, and the capital cities' quests): reminders while the player is in that zone, from any step of the
-- guide for the player's faction. Grey quests are left out, and only a few are listed, the current step's
-- first and then the nearest: a capital holds dozens of them.
local MAX_PASSING_REMINDERS = 3
local function getPassingPickupReminders(currentStep)
	local zoneName = GetRealZoneText and GetRealZoneText()
	local candidates, seen = {}, {}
	for _, guideStep in ipairs(zoneName and state.activeGuide and state.activeGuide.steps or {}) do
		if stepIsRaceAvailable(guideStep) then
			for _, task in ipairs(guideStep.tasks or {}) do
				if type(task) == "table" and task.onlyInPickupZone and task.pickupWaypoint
					and task.pickupWaypoint.mapZone == zoneName and not seen[task.questId or task]
					and taskIsPlayerRaceAvailable(task) and not addon.QuestState.isQuestTrivial(task.questId)
					and addon.QuestState.getQuestTaskState(task) == "pickup" then
					seen[task.questId or task] = true
					candidates[#candidates + 1] = {task = task, current = guideStep == currentStep}
				end
			end
		end
	end
	local playerX, playerY
	if SetMapToCurrentZone and GetPlayerMapPosition and addon.Waypoints then
		local _
		_, _, playerX, playerY = addon.Waypoints.getPlayerZonePosition()
	end
	local function distance(candidate)
		local waypoint = candidate.task.pickupWaypoint
		return playerX and ((waypoint.x - playerX) * 1.5) ^ 2 + (waypoint.y - playerY) ^ 2 or 0
	end
	-- The current step's own breadcrumbs first (James Hyal on the way to the Wetlands), then the nearest.
	table.sort(candidates, function(left, right)
		if left.current ~= right.current then
			return left.current
		end
		return distance(left) < distance(right)
	end)
	local reminders = {}
	for index = 1, math.min(MAX_PASSING_REMINDERS, #candidates) do
		local task = candidates[index].task
		reminders[index] = {kind = "breadcrumb", waypoint = task.pickupWaypoint,
			text = ("In %s: pick up %s from %s"):format(zoneName, (task.text:gsub("%s*%(%d+%)%s*$", "")),
				task.pickupWaypoint.text)}
	end
	return reminders
end

-- Class quests (Taming the Beast) sit in one step of their own, so a hunter reaching level 10 in Loch Modan heard
-- nothing of them: the ones the player can take now are reminded of from anywhere (two at most).
-- And at a quest giver, a quest the server offers but the level lead holds back (Filthy Paws, level 15, at 10) is
-- worth taking now for later instead of walking back: it is reminded of there.
local MAX_CLASS_REMINDERS = 2
local FOR_LATER_DISTANCE = 2
local function addQuestReminders(reminders)
	local level = UnitLevel and UnitLevel("player") or 1
	local zoneName = GetRealZoneText and GetRealZoneText()
	local playerX, playerY
	if SetMapToCurrentZone and GetPlayerMapPosition and addon.Waypoints then
		local _
		_, _, playerX, playerY = addon.Waypoints.getPlayerZonePosition()
	end
	local classTasks, seen = {}, {}
	for _, guideStep in ipairs(state.activeGuide and state.activeGuide.steps or {}) do
		for _, task in ipairs(stepIsRaceAvailable(guideStep) and guideStep.tasks or {}) do
			local questId = type(task) == "table" and task.questId
			local pickup = questId and task.pickupWaypoint
			-- Cheap tests first: this looks at every task of the guide on each tracker refresh.
			local nearLocked = pickup and task.serverMinLevel and task.minLevel and level >= task.serverMinLevel
				and level < task.minLevel and pickup.mapZone == zoneName and playerX
				and ((pickup.x - playerX) * 1.5) ^ 2 + (pickup.y - playerY) ^ 2 <= FOR_LATER_DISTANCE ^ 2
			if pickup and (task.classes or nearLocked) and not seen[questId] and taskIsPlayerRaceAvailable(task) then
				seen[questId] = true
				local status = addon.QuestState.getQuestTaskState(task)
				if task.classes and status == "pickup" and not addon.QuestState.isQuestTrivial(questId) then
					classTasks[#classTasks + 1] = task
				elseif nearLocked and status == "locked" and addon.QuestState.areTaskPrerequisitesMet(task)
					and addon.QuestState.hasRoomForLater() then
					reminders[#reminders + 1] = {kind = "forLater", waypoint = pickup,
						text = ("Take %s from %s now for later (level %d)"):format(
							(task.text:gsub("%s*%(%d+%)%s*$", "")), pickup.text, task.minLevel)}
				end
			end
		end
	end
	for index = 1, math.min(MAX_CLASS_REMINDERS, #classTasks) do
		local task = classTasks[index]
		reminders[#reminders + 1] = {kind = "classQuest", waypoint = task.pickupWaypoint,
			text = ("Class quest: %s from %s (%s)"):format((task.text:gsub("%s*%(%d+%)%s*$", "")),
				task.pickupWaypoint.text, task.pickupWaypoint.mapZone)}
	end
end

-- A quest log at 25/25 all the time: from 23 the tracker says which quests to abandon to make room, those the
-- player will not do for long. A dungeon's quests first (The Defias Brotherhood, What Comes Around... for the
-- Stockade), then red ones (Southshore, level 38, at 26), quests the guide does not have, and quests that wait
-- three levels or more. Quests ready to hand in are never offered: they only need handing in.
local LOG_ALMOST_FULL = addon.QuestState.LOG_ALMOST_FULL
local MAX_ABANDON_REMINDERS = 2
local dungeonQuests
local function getDungeonQuests()
	if not dungeonQuests then
		dungeonQuests = {}
		for guideId, guide in pairs(addon.guides or {}) do
			if guideId:find("^dungeon_") then
				for _, guideStep in ipairs(guide.steps or {}) do
					for _, task in ipairs(guideStep.tasks or {}) do
						if type(task) == "table" and task.questId then
							dungeonQuests[task.questId] = {guideId = guideId, name = guideStep.zone or guide.title}
						end
					end
				end
			end
		end
	end
	return dungeonQuests
end

local function getAbandonCandidates()
	local level = UnitLevel and UnitLevel("player") or 1
	local guideTasks = {}
	for _, guideStep in ipairs(state.activeGuide and state.activeGuide.steps or {}) do
		for _, task in ipairs(guideStep.tasks or {}) do
			if type(task) == "table" and task.questId and not guideTasks[task.questId] then
				guideTasks[task.questId] = task
			end
		end
	end
	local candidates = {}
	for questId, logged in pairs(addon.QuestState.scanQuestLog()) do
		if not logged.complete then
			local dungeon = getDungeonQuests()[questId]
			local questLevel = addon.QUEST_LEVELS and addon.QUEST_LEVELS[questId]
			local task = guideTasks[questId]
			local waitLevel = task and addon.QuestState.getWaitLevel(task, "active")
			local reason, weight
			if dungeon and dungeon.guideId ~= state.activeGuideId then
				reason, weight = "for " .. dungeon.name, 3
			elseif questLevel and questLevel > 0 and questLevel - level >= 5 then
				reason, weight = ("level %d"):format(questLevel), 2 + (questLevel - level) / 100
			elseif not task then
				reason, weight = "not in the guide", 1
			elseif waitLevel and waitLevel - level >= 3 then
				reason, weight = ("waits for level %d"):format(waitLevel), 0.5 + (waitLevel - level) / 100
			end
			if reason then
				candidates[#candidates + 1] = {questId = questId, title = logged.title, reason = reason, weight = weight}
			end
		end
	end
	table.sort(candidates, function(left, right)
		if left.weight ~= right.weight then
			return left.weight > right.weight
		end
		return left.questId < right.questId
	end)
	return candidates
end
Steps.getAbandonCandidates = getAbandonCandidates

local function addQuestLogReminders(reminders)
	local count = addon.QuestState.getQuestLogCount()
	if count < LOG_ALMOST_FULL then
		return
	end
	local candidates = getAbandonCandidates()
	if #candidates == 0 then
		reminders[#reminders + 1] = {kind = "logFull",
			text = ("Quest log %d/%d: hand in quests before taking new ones"):format(count,
				addon.QuestState.MAX_LOGGED_QUESTS)}
		return
	end
	for index = 1, math.min(MAX_ABANDON_REMINDERS, #candidates) do
		local candidate = candidates[index]
		reminders[#reminders + 1] = {kind = "logFull",
			text = ("Quest log %d/%d: abandon %s (%s)"):format(count, addon.QuestState.MAX_LOGGED_QUESTS,
				candidate.title, candidate.reason)}
	end
end

-- Using the hearthstone: the guide said where to bind it, never when to use it. With it ready, and the inn it is
-- bound to much nearer the arrow's target than the player is, the tracker says so with a button to use it: in
-- Ironforge with the next quest in Stranglethorn, bound at Booty Bay.
local HEARTHSTONE = 6948
local HEARTH_CAST_YARDS = 70   -- the 10 second cast, as yards run
local HEARTH_SAVES = 800       -- yards the hearthstone must save
local HEARTH_SHARE = 0.6       -- and the way from the inn at most this share of the trip from here

local function isHearthstoneReady()
	if not (GetItemCount and GetItemCount(HEARTHSTONE) > 0) then
		return false
	end
	if not GetItemCooldown then
		return true
	end
	local start, duration = GetItemCooldown(HEARTHSTONE)
	return not start or start == 0 or (GetTime and start + (duration or 0) <= GetTime()) or false
end

local function addHearthstoneReminder(reminders)
	local target = addon.Waypoints.getAutoDestination and addon.Waypoints.getAutoDestination()
	if not target or not isHearthstoneReady() then
		return
	end
	local inn
	for _, entry in ipairs(addon.INNKEEPERS or {}) do
		if isBoundAt(entry) then
			inn = entry
			break
		end
	end
	local continent, zone, x, y = addon.Waypoints.getPlayerZonePosition()
	local innZone = inn and addon.Waypoints.findZoneIndex(inn.continent, inn.mapZone)
	-- Inside an instance the position reads as continent -1: that is no other continent. In Blackrock Depths the
	-- tracker said to hearth to Aerie Peak, 7670 yards from the Core Fragment inside.
	if not innZone or not continent or continent < 1 then
		return
	end
	local fromInn = addon.Waypoints.getWaypointDistance(inn.continent, innZone, inn.x, inn.y, target)
	if not fromInn then
		return
	end
	local otherContinent = continent ~= target.continent and inn.continent == target.continent
	local fromHere = not otherContinent and addon.Waypoints.getTravelDistance(continent, zone, x, y, target)
	local worth = otherContinent or fromHere and fromHere - fromInn - HEARTH_CAST_YARDS >= HEARTH_SAVES
		and fromInn + HEARTH_CAST_YARDS <= HEARTH_SHARE * fromHere
	if worth then
		reminders[#reminders + 1] = {kind = "hearthUse", useItem = "item:" .. HEARTHSTONE, itemId = HEARTHSTONE,
			text = ("Hearth to %s: %s is %d yards from there"):format(inn.town, ((target.text or "the target")
				:gsub("%s*%b()$", "")), math.floor(fromInn / 10 + 0.5) * 10)}
	end
end
Steps.addHearthstoneReminder = addHearthstoneReminder

-- The XP waiting in the log: the quests ready to hand in, what they give (QuestState.getQuestXP, as the server
-- works it out) and whether that is enough for the next level. Shown from two quests, or one that levels.
local function formatXP(xp)
	local text = tostring(math.floor(xp))
	repeat
		local changed
		text, changed = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
	until changed == 0
	return text
end

local function addTurnInXPReminder(reminders)
	local total, count = addon.QuestState.getReadyTurnInXP()
	local maxXP = UnitXPMax and UnitXPMax("player") or 0
	local maxLevel = addon.ProgressionTab and addon.ProgressionTab.getLevelCap and addon.ProgressionTab.getLevelCap()
		or GetMaxPlayerLevel and GetMaxPlayerLevel() or 80
	local level = UnitLevel and UnitLevel("player") or 1
	if count == 0 or maxXP <= 0 or level >= maxLevel then
		return
	end
	local missing = maxXP - (UnitXP and UnitXP("player") or 0)
	if count < 2 and total < missing then
		return
	end
	local outcome
	if total >= missing then
		outcome = ("enough for level %d"):format(level + 1)
	else
		outcome = ("%s short of level %d"):format(formatXP(missing - total), level + 1)
	end
	reminders[#reminders + 1] = {kind = "turninXP",
		text = ("Ready to hand in: %d quest%s, %s XP (%s)"):format(count, count == 1 and "" or "s", formatXP(total),
			outcome)}
end
Steps.addTurnInXPReminder = addTurnInXPReminder

-- The zone with the most to do now, when the step only waits for the player's level: quests to take (level and
-- prerequisites met, room in the log) by where they are taken, and quests in the log to do or hand in (not red,
-- not waiting) by where that is. Named from BEST_ZONE_LEAST quests, unless it is where the player is.
local BEST_ZONE_LEAST = 3

local function getActionableZone(task, questLog, level, logFull)
	local logged = questLog[task.questId]
	if logged then
		if task.breadcrumb or (task.minLevel and level < task.minLevel and not logged.complete) then
			return nil
		end
		local status = logged.complete and "turnin" or "active"
		if addon.QuestState.getWaitLevel(task, status) then
			return nil
		end
		local waypoint = logged.complete and task.turninWaypoint
			or task.objectiveWaypoint or (task.objectiveWaypoints and task.objectiveWaypoints[1]
				and task.objectiveWaypoints[1].waypoint) or task.turninWaypoint
		return waypoint and waypoint.mapZone
	end
	if logFull or (task.minLevel and level < task.minLevel) or (task.leadMinLevel and level < task.leadMinLevel)
		or not areTaskPrerequisitesMet(task) then
		return nil
	end
	-- Not on a continent the progression stage has not opened yet (Outland before the Dark Portal).
	local pickup = task.pickupWaypoint
	if pickup and addon.ProgressionTab and addon.ProgressionTab.isContinentOpen
		and not addon.ProgressionTab.isContinentOpen(pickup.continent) then
		return nil
	end
	return pickup and pickup.mapZone
end

local function countActionableByZone(steps)
	local questLog = scanQuestLog()
	local level = UnitLevel and UnitLevel("player") or 1
	local logFull = addon.QuestState.isQuestLogFull()
	local zones, seen = {}, {}
	for _, step in ipairs(steps) do
		-- Steps for other races (Eversong Woods for a dwarf) and grey quests (Dun Morogh at 42) are not counted.
		for _, task in ipairs(stepIsRaceAvailable(step) and step.tasks or {}) do
			if type(task) == "table" and task.questId and not seen[task.questId] and isTaskRequired(task)
				and taskIsPlayerRaceAvailable(task) and not isTaskCompleted(task)
				and (questLog[task.questId] or not addon.QuestState.isQuestTrivial(task.questId)) then
				local zone = getActionableZone(task, questLog, level, logFull)
				if zone then
					seen[task.questId] = true
					zones[zone] = (zones[zone] or 0) + 1
				end
			end
		end
	end
	return zones
end
Steps.countActionableByZone = countActionableByZone

local function addBestZoneReminder(reminders, step)
	local guide = state.activeGuide
	if not guide or next(countActionableByZone({step})) then
		return
	end
	local here = GetRealZoneText and GetRealZoneText()
	local function best(steps)
		local bestZone, bestCount
		for zone, count in pairs(countActionableByZone(steps)) do
			if not bestCount or count > bestCount or (count == bestCount and zone < bestZone) then
				bestZone, bestCount = zone, count
			end
		end
		return bestZone, bestCount or 0
	end
	local bestZone, bestCount = best(guide.steps)
	local otherGuide
	-- The guide used up (Eastern Kingdoms at 56, with Eastern Plaguelands' last quests at 57): the other leveling
	-- guides (those without an order: not the dungeons or progression) may have a zone with more, such as
	-- Kalimdor's Un'Goro Crater or Winterspring.
	if bestCount < BEST_ZONE_LEAST then
		for _, guideId in ipairs(addon.GetGuideIds and addon:GetGuideIds() or {}) do
			local other = addon.guides[guideId]
			if other ~= guide and not other.order then
				local zone, count = best(other.steps or {})
				if zone and count > bestCount then
					bestZone, bestCount, otherGuide = zone, count, other
				end
			end
		end
	end
	if bestZone and bestCount >= BEST_ZONE_LEAST and bestZone ~= here then
		reminders[#reminders + 1] = {kind = "bestZone",
			text = otherGuide and ("Most to do now: %s (%d quests, %s guide)"):format(bestZone, bestCount,
				otherGuide.title or "another")
				or ("Most to do now: %s (%d quests)"):format(bestZone, bestCount)}
	end
end
Steps.addBestZoneReminder = addBestZoneReminder

-- Bags holding something to open (Satchel of Helpful Goods): a reminder with a button that opens it.
local function addOpenItemReminders(reminders)
	local items = addon.QuestItems and addon.QuestItems.GetOpenableItems and addon.QuestItems.GetOpenableItems()
	for _, item in ipairs(items or {}) do
		reminders[#reminders + 1] = {kind = "openItem", useItem = "item:" .. item.itemId, itemId = item.itemId,
			itemName = item.name,
			text = item.count > 1 and ("Open: %s (%d)"):format(item.name, item.count) or ("Open: %s"):format(item.name)}
	end
end
Steps.addOpenItemReminders = addOpenItemReminders

local function getStepReminders(step)
	local reminders = {}
	for _, flightPath in ipairs(step.flightPaths or {}) do
		if not isFlightPathKnown(flightPath.id) then
			for _, waypoint in ipairs(step.waypoints or {}) do
				if type(waypoint) == "table" and waypoint.flightPathId == flightPath.id then
					reminders[#reminders + 1] = {kind = "flightPath", waypoint = waypoint,
						text = ("Learn the %s flight path: %s"):format(flightPath.id, (waypoint.text:gsub("%s*%b()$", "")))}
				end
			end
		end
	end
	for _, task in ipairs(step.tasks or {}) do
		local innkeeper = type(task) == "string" and isHearthstoneNote(task) and findReminderInnkeeper(task, step)
		if innkeeper then
			reminders[#reminders + 1] = {kind = "hearthstone",
				text = ("Set your hearthstone: %s (%s)"):format(innkeeper.innkeeper, innkeeper.town),
				waypoint = {continent = innkeeper.continent, mapZone = innkeeper.mapZone, x = innkeeper.x, y = innkeeper.y,
					text = innkeeper.innkeeper}}
		end
	end
	-- With the quest log full, nothing new can be taken: no pickups to remind of.
	if not addon.QuestState.isQuestLogFull() then
		for _, reminder in ipairs(getPassingPickupReminders(step)) do
			reminders[#reminders + 1] = reminder
		end
		addQuestReminders(reminders)
	end
	addQuestLogReminders(reminders)
	addHearthstoneReminder(reminders)
	addTurnInXPReminder(reminders)
	addOpenItemReminders(reminders)
	addBestZoneReminder(reminders, step)
	return reminders
end

local function getVisibleRouteWaypoints(step)
	local waypoints = {}
	for _, waypoint in ipairs(step.waypoints or {}) do
		if type(waypoint) ~= "table" or not isFlightPathKnown(waypoint.flightPathId) then
			table.insert(waypoints, waypoint)
		end
	end
	return waypoints
end

local function canToggleTaskSkip(_, status, taskSkipped)
	return status ~= "done" or taskSkipped
end

local function taskHasWaypointInZone(task, zoneName)
	if (task.pickupWaypoint and task.pickupWaypoint.mapZone == zoneName)
		or (task.objectiveWaypoint and task.objectiveWaypoint.mapZone == zoneName)
		or (task.turninWaypoint and task.turninWaypoint.mapZone == zoneName) then
		return true
	end
	for _, destination in ipairs(task.objectiveWaypoints or {}) do
		if destination.waypoint and destination.waypoint.mapZone == zoneName then
			return true
		end
	end
	return false
end

local function getCurrentZoneName()
	if GetRealZoneText then
		-- On a map the client adds (Northshire Valley), the zone the guide knows it by (Elwynn Forest).
		local real = GetRealZoneText()
		local resolved = addon.Waypoints and addon.Waypoints.getResolvedZoneName
			and addon.Waypoints.getResolvedZoneName(real)
		return resolved or real
	end
	if GetZoneText then
		return GetZoneText()
	end
end

local function stepHasQuestInZone(step, zoneName)
	if not zoneName then
		return false
	end
	local level = UnitLevel("player") or 1
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table"
			and taskIsPlayerRaceAvailable(task)
			and (isTaskRequired(task) or task.packItem)
			and taskHasWaypointInZone(task, zoneName)
			and not isTaskCompleted(task)
			and (not task.minLevel or level >= task.minLevel) then
			if areTaskPrerequisitesMet(task) then
				return true
			end
		end
	end
	if step.zone == zoneName then
		return true
	end
	return false
end

-- True when the step has a required quest the player can pick up, progress, or turn in now.
-- Steps whose remaining quests all wait on a later step's chain are not actionable.
-- A quest in the log that is not a reason to be in its step now: red (Wand over Fist, level 38, at 32) unless ready to
-- hand in; a walk above the level lead (Reclaiming the Charred Vale, level 27, to Falfindel at Thalanaar, at 23); or a
-- hand-in on the other continent (Retrieval for Mauren, for Collin Mauren in Stormwind, from Ashenvale). Those held the
-- Stonetalon step for a level 23 in Ashenvale, and the guide never went on. The arrow still takes them, on the way.
local function isLoggedOnlyForLater(task, logged, level)
	if task.breadcrumb then
		return true
	end
	if task.minLevel and level < task.minLevel and not logged.complete then
		return true
	end
	if task.leadMinLevel and level < task.leadMinLevel then
		return true
	end
	local continent = GetCurrentMapContinent and GetCurrentMapContinent()
	return logged.complete and task.turninWaypoint and continent and continent >= 1
		and task.turninWaypoint.continent ~= continent or false
end

local function stepHasActionableQuest(step)
	local questLog = scanQuestLog()
	local level = UnitLevel("player") or 1
	for _, task in ipairs(step.tasks or {}) do
		-- A delivery above the lead (see raiseTaskLevels) is done in passing, not a reason to pick the step.
		local passingOnly = type(task) == "table" and task.leadMinLevel and level < task.leadMinLevel
		-- The quest pack's quests are optional (they never hold a step) but are something to do now: without them
		-- counting, a level 23 in Ashenvale was sent on to Eastern Kingdoms past the pack's Astranaar quests.
		-- taskIsPlayerRaceAvailable leaves them out on a server without the pack.
		if type(task) == "table" and (isTaskRequired(task) or task.packItem) and taskIsPlayerRaceAvailable(task)
			and not isTaskCompleted(task) and not passingOnly then
			local logged = questLog[task.questId]
			if logged then
				if not isLoggedOnlyForLater(task, logged, level) then
					return true
				end
			elseif (not task.minLevel or level >= task.minLevel) and areTaskPrerequisitesMet(task) then
				return true
			end
		end
	end
	return false
end

-- True when the step has a required quest in the log to progress or hand in now. A step skipped with the
-- step arrows has none, so it stays skipped.
local function stepHasQuestInLog(step)
	local questLog = scanQuestLog()
	local level = UnitLevel("player") or 1
	for _, task in ipairs(step.tasks or {}) do
		local logged = type(task) == "table" and questLog[task.questId]
		if logged and isTaskRequired(task) and taskIsPlayerRaceAvailable(task) and not isTaskCompleted(task)
			and not isLoggedOnlyForLater(task, logged, level) then
			return true
		end
	end
	return false
end

-- True when a required quest of the step is left that only waits for the player's level.
local function stepWaitsForLevel(step)
	local level = UnitLevel("player") or 1
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and isTaskRequired(task) and taskIsPlayerRaceAvailable(task)
			and not isTaskCompleted(task) and task.minLevel and level < task.minLevel then
			return true
		end
	end
	return false
end

local function findOpposingFactionZoneNotice(zoneName)
	if not zoneName or not state.activeGuide or not UnitRace then
		return nil
	end
	local _, playerRace = UnitRace("player")
	local playerFaction = raceFactions and raceFactions[playerRace]
	if not playerFaction then
		return nil
	end
	local oppositeFaction = playerFaction == "Alliance" and "Horde" or "Alliance"
	local hasOpposingFactionRoute = false
	for _, step in ipairs(state.activeGuide.steps) do
		if step.races and #step.races > 0 then
			local stepFaction
			local factionSpecific = true
			for _, race in ipairs(step.races) do
				local faction = raceFactions[race]
				if not faction or (stepFaction and faction ~= stepFaction) then
					factionSpecific = false
					break
				end
				stepFaction = faction
			end
			if factionSpecific and stepFaction == oppositeFaction then
				for _, task in ipairs(step.tasks or {}) do
					if type(task) == "table" and taskHasWaypointInZone(task, zoneName) then
						hasOpposingFactionRoute = true
					end
				end
			elseif factionSpecific and stepFaction == playerFaction then
				for _, task in ipairs(step.tasks or {}) do
					if type(task) == "table" and taskHasWaypointInZone(task, zoneName) then
						return nil
					end
				end
			end
		end
	end
	if hasOpposingFactionRoute then
		return {
			factionNotice = true,
			text = ("%s is %s territory. %s characters have no local quest route here; return to your faction's leveling route.")
				:format(zoneName, oppositeFaction, playerFaction),
			zone = zoneName,
		}
	end
end

-- A step of notes only ("Train your level 10 class abilities" in Stormwind / Ironforge) has no quests to finish,
-- so it stayed the current step from level 10 to 12: skipping Tundra MacGrann's Stolen Stash finished Kharanos and
-- left the guide on those notes with Loch Modan open. It only holds the guide when no later open step has a quest
-- to do now.
local function hasLaterActionableStep(index)
	for laterIndex = index + 1, #state.activeGuide.steps do
		local later = state.activeGuide.steps[laterIndex]
		if (later.questId or later.questIds) and stepIsAvailable(later) and stepHasActionableQuest(later) then
			return true
		end
	end
	return false
end

-- A step one level away opens early when it has quests the player can take now (their own levels are lower):
-- at level 9 with Dun Morogh done the guide waited on Stormwind / Ironforge's notes while Loch Modan had quests
-- for a level 9. Of several, the one whose nearest quest giver is closest wins (Loch Modan for a dwarf in Dun
-- Morogh, not Westfall).
local function findEarlyStepIndex()
	local level = UnitLevel("player") or 1
	local continent, zone, playerX, playerY
	if SetMapToCurrentZone and GetPlayerMapPosition and addon.Waypoints then
		continent, zone, playerX, playerY = addon.Waypoints.getPlayerZonePosition()
	end
	local currentZone = getCurrentZoneName()
	local bestIndex, bestDistance, bestHere
	for index, step in ipairs(state.activeGuide.steps) do
		if (step.questId or step.questIds) and step.minLevel and level == step.minLevel - 1
			and not step.factionNotice and stepIsRaceAvailable(step) and stepHasActionableQuest(step) then
			local nearest
			for _, task in ipairs(step.tasks or {}) do
				local waypoint = type(task) == "table" and task.pickupWaypoint
				if waypoint and continent and taskIsPlayerRaceAvailable(task) and isTaskRequired(task)
					and not isTaskCompleted(task) and (not task.minLevel or level >= task.minLevel) then
					local distance = addon.Waypoints.getWaypointDistance(continent, zone, playerX, playerY, waypoint)
					if distance and (not nearest or distance < nearest) then
						nearest = distance
					end
				end
			end
			-- A step with any quest in the player's zone goes first: in Loch Modan at level 9 Westfall's
			-- Furlbrow's Deed, 5900 yards away, beat Loch Modan's step whose pickups were taken.
			local here = false
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and currentZone and taskHasWaypointInZone(task, currentZone) then
					here = true
					break
				end
			end
			if not bestIndex or (here and not bestHere)
				or (here == bestHere and nearest and (not bestDistance or nearest < bestDistance)) then
				bestIndex, bestDistance, bestHere = index, nearest, here
			end
		end
	end
	return bestIndex
end

local function isNotesStepPassed(step, index)
	if not step or step.questId or step.questIds or step.factionNotice then
		return false
	end
	for laterIndex = index + 1, #state.activeGuide.steps do
		local later = state.activeGuide.steps[laterIndex]
		if (later.questId or later.questIds) and stepIsAvailable(later) and stepHasActionableQuest(later) then
			return true
		end
	end
	return false
end

findCurrentStep = function()
	if not state.activeGuide then
		return nil
	end
	local stepCount = #state.activeGuide.steps
	if stepCount == 0 then
		state.currentStep = 1
		saveCurrentStep()
		return nil
	end
	state.currentStep = normalizeStepIndex(state.currentStep, stepCount)
	local selectedStep = state.activeGuide.steps[state.currentStep]
	-- Until the server's completed quests are known (just after login or /reload), keep the saved step as it is
	-- instead of choosing, and saving, one from half the data.
	if not addon.QuestState.isLoginDataReady() then
		return selectedStep
	end
	local currentZone = getCurrentZoneName()
	if currentZone then
		for index, step in ipairs(state.activeGuide.steps) do
			if not step.factionNotice and stepIsRaceAvailable(step)
				and stepHasQuestInZone(step, currentZone)
				and not areStepPrerequisitesMet(step) then
				for previousIndex = 1, index - 1 do
					local previousStep = state.activeGuide.steps[previousIndex]
					if stepIsAvailable(previousStep) and not isCompleted(previousStep) then
						state.currentStep = previousIndex
						saveCurrentStep()
						return previousStep
					end
				end
				if selectedStep and not selectedStep.factionNotice
					and stepHasQuestInZone(selectedStep, currentZone) then
					return selectedStep
				end
				state.currentStep = index
				saveCurrentStep()
				return step
			end
		end
		-- Prefer a step with something to do now, so a step waiting on a later step's chain
		-- does not hold the guide; fall back to the first open step in the zone, unless a later step has
		-- a quest to do now: in Dun Morogh at level 10 the Kharanos step, with nothing left the player could
		-- do, held the guide away from Loch Modan.
		for _, requireActionable in ipairs({true, false}) do
			for index = 1, stepCount do
				local step = state.activeGuide.steps[index]
				if not step.factionNotice and stepIsAvailable(step) and stepHasQuestInZone(step, currentZone)
					and (requireActionable and stepHasActionableQuest(step)
						or not requireActionable and not hasLaterActionableStep(index)) then
					state.currentStep = index
					saveCurrentStep()
					return step
				end
			end
		end
		local factionNotice = findOpposingFactionZoneNotice(currentZone)
		if factionNotice then
			return factionNotice
		end
		local level = UnitLevel("player") or 1
		local selectedRace = state.db and state.db.guideRaces and state.db.guideRaces[state.activeGuideId]
		local selectedStepHasWaypointInZone = false
		for _, task in ipairs(selectedStep and selectedStep.tasks or {}) do
			if type(task) == "table" and taskHasWaypointInZone(task, currentZone) then
				selectedStepHasWaypointInZone = true
				break
			end
		end
		local inLevelRange = selectedStep
			and (not selectedStep.minLevel or level >= selectedStep.minLevel)
			and (not selectedStep.expiresAtLevel or level < selectedStep.expiresAtLevel)
			and (selectedRace or not selectedStep.maxLevel or level <= selectedStep.maxLevel)
		-- A finished step is only kept while passing through a zone the guide has no route in (a sea
		-- crossing); in a routed zone the guide moves on to the next open step.
		local zoneIsRouted = false
		for _, step in ipairs(state.activeGuide.steps) do
			if not zoneIsRouted and not step.factionNotice and stepIsRaceAvailable(step) then
				for _, task in ipairs(step.tasks or {}) do
					if type(task) == "table" and taskHasWaypointInZone(task, currentZone) then
						zoneIsRouted = true
						break
					end
				end
			end
		end
		if selectedStep and not selectedStep.factionNotice and stepIsRaceAvailable(selectedStep)
			and not selectedStepHasWaypointInZone and inLevelRange
			and (stepIsAvailable(selectedStep) or (isCompleted(selectedStep) and not zoneIsRouted))
			and not isNotesStepPassed(selectedStep, state.currentStep)
			-- Not a step that only waits for a level while a later one has quests for now: in Ironforge at 56 the
			-- Plaguelands' step, its last quests at 57, was kept with Un'Goro Crater open.
			and (stepHasActionableQuest(selectedStep) or not stepWaitsForLevel(selectedStep)
				or not hasLaterActionableStep(state.currentStep)) then
			-- Away from its zone the saved step is kept, but not past an earlier open step with quests in
			-- the log: in Westfall at 13 the saved Redridge step said to fly to Lakeshire while Loch Modan,
			-- before it, had Filthy Paws and Stormpike's Delivery in the log.
			for index = 1, state.currentStep - 1 do
				local step = state.activeGuide.steps[index]
				if stepIsAvailable(step) and stepHasQuestInLog(step) then
					state.currentStep = index
					saveCurrentStep()
					return step
				end
			end
			return selectedStep
		end
	end
	-- An open step with something to do before the saved one beats waiting for a level: the saved
	-- index can run ahead (steps inserted by an update, or a step reached too early).
	local openEarlierIndex
	for index = 1, state.currentStep - 1 do
		local step = state.activeGuide.steps[index]
		if stepIsAvailable(step) and stepHasActionableQuest(step) then
			openEarlierIndex = index
			break
		end
	end
	-- A step waiting for a level only wins when no later step has a quest to do now: a return step
	-- (level 36 in Southshore) must not hold up the zones a level 32 character can still quest in.
	local waitingIndex
	for index = state.currentStep, stepCount do
		local step = state.activeGuide.steps[index]
		if not waitingIndex and stepIsAvailable(step) and not stepHasActionableQuest(step) and stepWaitsForLevel(step) then
			-- Open, but everything left waits for a level (Refuge Pointe at 32 with only red quests in
			-- the log): go on to Stranglethorn and come back when the level is there.
			waitingIndex = index
		elseif stepIsAvailable(step) and (not waitingIndex or stepHasActionableQuest(step))
			and (stepHasActionableQuest(step) or not hasLaterActionableStep(index)) then
			state.currentStep = index
			saveCurrentStep()
			return step
		elseif waitingIndex then
			-- Keep looking past the waiting step.
		elseif openEarlierIndex and step.minLevel and (UnitLevel("player") or 1) < step.minLevel then
			state.currentStep = openEarlierIndex
			saveCurrentStep()
			return state.activeGuide.steps[openEarlierIndex]
		elseif step.minLevel
			and (UnitLevel("player") or 1) < step.minLevel
			and (not step.expiresAtLevel or (UnitLevel("player") or 1) < step.expiresAtLevel)
			and stepIsRaceAvailable(step)
			and not ((step.questId or step.questIds) and isCompleted(step)) then
			waitingIndex = index
		end
	end
	-- Waiting for a level with nothing to do: a step one level away with quests for now goes first.
	local earlyIndex = (waitingIndex or not openEarlierIndex) and findEarlyStepIndex()
	if earlyIndex then
		state.currentStep = earlyIndex
		saveCurrentStep()
		return state.activeGuide.steps[earlyIndex]
	end
	if waitingIndex then
		state.currentStep = waitingIndex
		saveCurrentStep()
		return state.activeGuide.steps[waitingIndex]
	end
	if openEarlierIndex then
		state.currentStep = openEarlierIndex
		saveCurrentStep()
		return state.activeGuide.steps[openEarlierIndex]
	end
	for index = stepCount, 1, -1 do
		local step = state.activeGuide.steps[index]
		if step and not step.factionNotice and stepIsRaceAvailable(step) then
			state.currentStep = index
			saveCurrentStep()
			return step
		end
	end
	if state.currentStep >= 1 and state.currentStep <= stepCount and state.activeGuide.steps[state.currentStep] then
		local fallbackStep = state.activeGuide.steps[state.currentStep]
		saveCurrentStep()
		return fallbackStep
	end
	state.currentStep = 1
	return nil
end

local function loadActiveGuide()
	addon:FinalizeGuides()
	state.activeGuideId = state.db.guideId or "eastern_kingdoms"
	state.activeGuide = addon.guides and addon.guides[state.activeGuideId]
	if not state.activeGuide then
		return false
	end
	state.currentStep = normalizeStepIndex(state.db.guideSteps[state.activeGuideId], #state.activeGuide.steps)
	return true
end

Steps.saveCurrentStep = saveCurrentStep
Steps.normalizeStepIndex = normalizeStepIndex
Steps.isCompleted = isCompleted
Steps.areStepPrerequisitesMet = areStepPrerequisitesMet
Steps.stepIsRaceAvailable = stepIsRaceAvailable
Steps.findRaceAvailableStepIndex = findRaceAvailableStepIndex
Steps.stepIsAvailable = stepIsAvailable
Steps.isClosedProgressionStep = isClosedProgressionStep
Steps.getStepText = getStepText
Steps.isFlightPathKnown = isFlightPathKnown
Steps.getStepTasks = getStepTasks
Steps.getStepReminders = getStepReminders
Steps.learnBindLocation = learnBindLocation
Steps.getVisibleRouteWaypoints = getVisibleRouteWaypoints
Steps.canToggleTaskSkip = canToggleTaskSkip
Steps.taskHasWaypointInZone = taskHasWaypointInZone
Steps.getCurrentZoneName = getCurrentZoneName
Steps.stepHasQuestInZone = stepHasQuestInZone
Steps.stepHasActionableQuest = stepHasActionableQuest
Steps.findOpposingFactionZoneNotice = findOpposingFactionZoneNotice
Steps.findCurrentStep = findCurrentStep
Steps.loadActiveGuide = loadActiveGuide
