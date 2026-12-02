local addon = AzerothQuest
if not addon then return end
local state = addon.state

-- Quest progress: completed, skipped and logged quests, task eligibility and prerequisites,
-- and each guide task's status (pickup, active, turnin, done, skipped, locked).
local QuestState = {}
addon.QuestState = QuestState

-- Sort order shared by the tracker and the automatic waypoint picker.
QuestState.STATUS_PRIORITY = {turnin = 1, active = 2, pickup = 3, locked = 4}

local scanQuestLog
local taskIsPlayerRaceAvailable

-- Completed-quest tracking.
-- IsQuestFlaggedCompleted does not exist on the 3.3.x client, and the server-side list
-- (GetQuestsCompleted) only updates after QUEST_QUERY_COMPLETE, which can lag or drop.
-- So the tracker updates optimistically the instant a tracked quest disappears from the
-- quest log (the common case: it was turned in), and self-corrects afterwards once the
-- server's list comes back - if a quest we marked done isn't actually on that list and
-- isn't back in the log either, it was abandoned, not completed, and gets un-marked.
local completedCache = {}
local questLogSnapshot = {}

-- Quests handed in a moment ago. The server offers the next chain quest (RewardNextQuest) at once,
-- before the quest log update that marks the turn-in, so without this the follow-up still looks
-- locked and auto-accept skips it. A failed hand-in (full bags) simply expires.
local RECENT_TURN_IN_SECONDS = 10
local recentTurnIns = {}

local function isRecentlyTurnedIn(questId)
	local turnedInAt = recentTurnIns[questId]
	return turnedInAt and (not GetTime or GetTime() - turnedInAt <= RECENT_TURN_IN_SECONDS) or false
end

local function isQuestCompleted(questId)
	if not questId then
		return false
	end
	if IsQuestFlaggedCompleted and IsQuestFlaggedCompleted(questId) then
		return true
	end
	if state.db and state.db.completedOnceQuests and state.db.completedOnceQuests[questId] then
		return true
	end
	if completedCache[questId] then
		return true
	end
	if state.db and state.db.completedQuests and state.db.completedQuests[questId] then
		return true
	end
	return isRecentlyTurnedIn(questId)
end

local function isQuestConfiguredCompleteOnce(questId)
	for _, guide in pairs(addon.guides or {}) do
		for _, step in ipairs(guide.steps or {}) do
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and task.completeOnce and task.questId == questId then
					return true
				end
			end
		end
	end
	return false
end

local function isQuestSkipped(questId)
	return questId and state.db and state.db.skippedQuests and state.db.skippedQuests[questId] or false
end

-- A class quest whose chain teaches spells the character already knows (addon.QUEST_LEARNED_SPELLS): a level 24
-- hunter made by playerbots, with a pet and Tame Beast, was told to take Taming the Beast from Dazalar. Not while the
-- quest is in the log: then the player is doing it.
local function isSpellKnown(spellId)
	if IsSpellKnown then
		return IsSpellKnown(spellId) and true or false
	end
	-- Without IsSpellKnown, a spell name looked up by name is only found in the player's spellbook.
	local name = GetSpellInfo and GetSpellInfo(spellId)
	return name ~= nil and GetSpellInfo(name) ~= nil
end

local function isRewardLearned(questId)
	local spells = questId and addon.QUEST_LEARNED_SPELLS and addon.QUEST_LEARNED_SPELLS[questId]
	if not spells or scanQuestLog()[questId] then
		return false
	end
	for _, spellId in ipairs(spells) do
		if not isSpellKnown(spellId) then
			return false
		end
	end
	return true
end

local function isQuestSatisfied(questId)
	return isQuestCompleted(questId) or isQuestSkipped(questId) or isRewardLearned(questId)
end

-- A quest in the log is never superseded: the player has it and the guide follows it.
local isQuestReadyToTurnIn

local function isTaskSuperseded(task)
	if task.questId and scanQuestLog()[task.questId] then
		return false
	end
	-- A helper taken only while its parent is in the log is not needed once the parent is done: with The
	-- Embalmer's Heart looted, Bride of the Embalmer is ready, and Digging Through the Dirt summons Eliza for nothing.
	local parents = task.activeParentQuestIds
	if parents and #parents > 0 then
		local allReady = true
		for _, parent in ipairs(parents) do
			if not isQuestReadyToTurnIn(parent) then
				allReady = false
				break
			end
		end
		if allReady then
			return true
		end
	end
	for _, questId in ipairs(task.supersededByQuestIds or {}) do
		if isQuestSatisfied(questId) or scanQuestLog()[questId] then
			return true
		end
	end
	return false
end

-- A quest whose prerequisite was skipped (and is not done) can never be taken: Spirit of the Boar after a skipped
-- A Boar's Vitality waited as locked for good and held the Blasted Lands step, with no arrow. It counts as skipped.
local function isPrerequisiteSkipped(task)
	if task.questId and scanQuestLog()[task.questId] then
		return false
	end
	for _, questId in ipairs(task.prerequisiteQuestIds or {}) do
		if isQuestSkipped(questId) and not isQuestCompleted(questId) then
			return true
		end
	end
	return false
end

local serverListReceivedAt

local function refreshCompletedCache()
	if GetQuestsCompleted then
		wipe(completedCache)
		GetQuestsCompleted(completedCache)
		serverListReceivedAt = GetTime and GetTime() or 0
	end
end

local firstRequestAt
local function requestCompletedQuests()
	if QueryQuestsCompleted then
		firstRequestAt = firstRequestAt or (GetTime and GetTime() or 0)
		QueryQuestsCompleted()
	end
end

-- Whether the guide knows enough to choose steps: after login or /reload the server's list of completed quests
-- arrives a moment later, and steps chosen before it (and saved) were wrong: other quests and steps than before
-- logging out. Ready once the list is in, or LOGIN_DATA_WAIT seconds after asking for it, or without the API.
local LOGIN_DATA_WAIT = 10
function QuestState.isLoginDataReady()
	if serverListReceivedAt or not QueryQuestsCompleted or not GetTime then
		return true
	end
	return firstRequestAt ~= nil and GetTime() - firstRequestAt >= LOGIN_DATA_WAIT
end

-- Drops anything from our optimistic local record that the authoritative
-- server list disagrees with (and that isn't back in the log either) -
-- i.e. quests that were abandoned rather than turned in.
-- An optional guide quest the player abandoned is skipped, so the arrow does not send them back for it: Cortello's
-- Riddle, abandoned, had the arrow at its scroll on the shore again. Required quests stay; the guide needs them.
local function isOptionalGuideQuest(questId)
	local optional = false
	for _, guide in pairs(addon.guides or {}) do
		for _, step in ipairs(guide.steps or {}) do
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and task.questId == questId then
					if not task.optional then
						return false
					end
					optional = true
				end
			end
		end
	end
	return optional
end
QuestState.isOptionalGuideQuest = isOptionalGuideQuest

local function reconcileCompletedQuests()
	if not state.db or not state.db.completedQuests then
		return
	end
	for questId in pairs(state.db.completedQuests) do
		if not completedCache[questId] and not questLogSnapshot[questId] then
			state.db.completedQuests[questId] = nil
			-- A repeatable quest handed in is never on the server's list either; it is done, not abandoned.
			local handedIn = state.db.completedOnceQuests and state.db.completedOnceQuests[questId]
			if state.db.skippedQuests and not handedIn and isOptionalGuideQuest(questId) then
				state.db.skippedQuests[questId] = true
			end
		end
	end
end

-- GetQuestLogTitle return order differs between client versions:
--   3.3.5:  title, level, questTag, suggestedGroup, isHeader, isCollapsed, isComplete, isDaily, questID
--   Cata+:  title, level, suggestedGroup, isHeader, isCollapsed, isComplete, frequency, questID
-- In the Cata+ layout the 3rd value is a number; in 3.3.5 it is questTag (string or nil).
-- A quest with nothing to do but hand in (QUEST_DELIVERIES, and the deliveries among QUEST_WAIT_TO_HAND_IN) is
-- never marked complete by the server: with no objective in the log it is ready to hand in. Auntie Marlene and
-- Uncle Carlin counted as quests in progress, and the arrow went 1100 yards to the termites past Marlene.
-- Escorts and scripted events are on neither list: they have no objective in the log either until done.
local function isDeliveryReady(questId, questLogIndex)
	local deliveries, waiting = addon.QUEST_DELIVERIES, addon.QUEST_WAIT_TO_HAND_IN
	return questId and ((deliveries and deliveries[questId]) or (waiting and waiting[questId]))
		and GetNumQuestLeaderBoards and GetNumQuestLeaderBoards(questLogIndex) == 0 or false
end

local function readQuestLogEntry(questLogIndex)
	local title, _, third, fourth, fifth, sixth, seventh, eighth, ninth = GetQuestLogTitle(questLogIndex)
	local isHeader, isComplete, questId = fifth, seventh, ninth
	if type(third) == "number" then
		isHeader, isComplete, questId = fourth, sixth, eighth
	end
	if not isHeader and isComplete == nil and isDeliveryReady(questId, questLogIndex) then
		isComplete = 1
	end
	return title, isHeader, isComplete, questId
end

-- The quest log read once per frame. GetTime() does not change within a frame, so one tracker refresh
-- reads the log once instead of once per guide task: about 14,000 GetQuestLogTitle calls per refresh
-- with 20 quests in the log before. Without GetTime (tests) nothing is cached.
local frameCache = {}

local function getFrameCache()
	local stamp = GetTime and GetTime()
	if not stamp then
		return nil
	end
	if frameCache.stamp ~= stamp then
		frameCache.stamp, frameCache.log, frameCache.entries = stamp, nil, {}
	end
	return frameCache
end

-- QUEST_LOG_UPDATE can come in the same frame as an earlier read: looting Felix's Bucket of Bolts fires
-- BAG_UPDATE first, whose refresh cached the log before the objective changed, and the quest log refresh
-- then reused it, so the arrow stayed on the bucket until the player moved. A log event starts a new read.
local function invalidateFrameCache()
	frameCache.stamp, frameCache.log, frameCache.entries = nil, nil, {}
end

scanQuestLog = function()
	local cache = getFrameCache()
	if cache and cache.log then
		return cache.log
	end
	local current = {}
	if not GetNumQuestLogEntries or not GetQuestLogTitle then
		return current
	end
	for questLogIndex = 1, (GetNumQuestLogEntries()) do
		local title, isHeader, isComplete, questId = readQuestLogEntry(questLogIndex)
		if title and not isHeader and questId then
			current[questId] = {
				title = title,
				complete = (isComplete == 1 or isComplete == true),
				index = questLogIndex,
			}
		end
	end
	if cache then
		cache.log = current
	end
	return current
end

isQuestReadyToTurnIn = function(questId)
	if isQuestSatisfied(questId) then
		return true
	end
	if not GetNumQuestLogEntries or not GetQuestLogTitle then
		return true
	end
	for questLogIndex = 1, GetNumQuestLogEntries() do
		local _, isHeader, isComplete, loggedQuestId = readQuestLogEntry(questLogIndex)
		if not isHeader and loggedQuestId == questId then
			return isComplete == 1 or isComplete == true
		end
	end
	return false
end

-- Any tracked quest that disappears from the log is marked done right away
-- (see the comment above); requestCompletedQuests() then asks the server
-- for the real list so reconcileCompletedQuests() can undo a false positive.
-- Quests that left the log (handed in) this session: their follow-ups carry on the chain from anywhere (Waypoints).
local handedInThisSession = {}
function QuestState.wasHandedInThisSession(questId)
	return handedInThisSession[questId] == true
end
function QuestState.noteHandedInThisSession(questId)
	handedInThisSession[questId] = true
end

local function trackQuestLogChanges()
	local current = scanQuestLog()
	local changed = false
	-- A quest in the log is being done, whatever was skipped: The Absent Minded Prospector's escort, skipped when
	-- Remtravel's window still showed the list from before the first part was handed in, had no arrow in the log.
	for questId in pairs(current) do
		if state.db and state.db.skippedQuests and state.db.skippedQuests[questId] then
			state.db.skippedQuests[questId] = nil
			changed = true
		end
	end
	for questId in pairs(questLogSnapshot) do
		if not current[questId] then
			local previousEntry = questLogSnapshot[questId]
			if previousEntry.complete and isQuestConfiguredCompleteOnce(questId)
				and state.db and state.db.completedOnceQuests then
				state.db.completedOnceQuests[questId] = true
			end
			if state.db and state.db.completedQuests and not state.db.completedQuests[questId] then
				state.db.completedQuests[questId] = true
			end
			handedInThisSession[questId] = true
			changed = true
		end
	end
	questLogSnapshot = current
	return changed
end

local function isTaskCompleted(task)
	local questIds = task.questIds or (task.questId and {task.questId})
	if not questIds then
		return false
	end
	if isTaskSuperseded(task) or isPrerequisiteSkipped(task) then
		return true
	end
	for _, questId in ipairs(questIds) do
		if not isQuestSatisfied(questId) then
			return false
		end
	end
	return true
end

-- A quest started by a rare random drop (randomDrop, Pendant of Myzrael) that the player has not
-- looted yet: no arrow, no tracker row, and steps do not wait for it or for the quests after it
-- (randomDropPrerequisites, set by FinalizeGuides). Looting the item or taking the quest ends it.
local function isRandomDropWaiting(task)
	if not task.randomDrop or isTaskCompleted(task) or scanQuestLog()[task.questId] then
		return false
	end
	-- Several items, all needed before the quest is worth taking: the pages of a Green Hills of Stranglethorn
	-- chapter drop from any troll in the vale.
	if task.dropItemIds then
		for _, itemId in ipairs(task.dropItemIds) do
			if not (GetItemCount and GetItemCount(itemId) > 0) then
				return true
			end
		end
		return false
	end
	local item = task.startItemId or task.startItem
	return not (item and GetItemCount and GetItemCount(item) > 0)
end

local function isRandomDropPending(task)
	if not task then
		return false
	end
	if isRandomDropWaiting(task) then
		return true
	end
	for _, dropTask in ipairs(task.randomDropPrerequisites or {}) do
		if isRandomDropWaiting(dropTask) then
			return true
		end
	end
	return false
end

-- The player's reputation value with a faction, from the reputation list (barValue is the same raw value
-- the server compares: Friendly starts at 3000), or nil when the faction is not listed (not met yet, or
-- under a collapsed header).
local function getReputationValue(factionName)
	for index = 1, (GetNumFactions and GetNumFactions() or 0) do
		local name, _, _, _, _, value, _, _, isHeader = GetFactionInfo(index)
		if name == factionName and not isHeader then
			return value
		end
	end
end

-- A quest whose reputation requirement (addon.QUEST_REPUTATION, from the server) the player does not meet:
-- Traitor to the Bloodsail needs Booty Bay below Neutral. Not in the log and not done, it gets no arrow and
-- steps do not wait for it. A faction that is not listed counts as not met; without the reputation API
-- (outside the game) nothing is blocked.
local function isReputationBlocked(task)
	local requirement = task and addon.QUEST_REPUTATION and addon.QUEST_REPUTATION[task.questId]
	if not requirement or not GetNumFactions or not GetFactionInfo then
		return false
	end
	if isTaskCompleted(task) or scanQuestLog()[task.questId] then
		return false
	end
	local atLeast, atLeastValue, below, belowValue = requirement[1], requirement[2], requirement[3], requirement[4]
	if atLeast then
		local value = getReputationValue(atLeast)
		if not value or value < atLeastValue then
			return true
		end
	end
	if below then
		local value = getReputationValue(below)
		if not value or value >= belowValue then
			return true
		end
	end
	return false
end

-- A quest offered only while its parent is in the log (Guarded Thunderbrew Barrel during Bitter Rivals) can no
-- longer be taken once the parent is handed in: the Kharanos step waited for it for good.
local function isParentWindowMissed(task)
	if not task.activeParentQuestIds or #task.activeParentQuestIds == 0 then
		return false
	end
	local questLog = scanQuestLog()
	if task.questId and questLog[task.questId] then
		return false
	end
	for _, parentQuestId in ipairs(task.activeParentQuestIds) do
		if questLog[parentQuestId] or not isQuestSatisfied(parentQuestId) then
			return false
		end
	end
	return true
end

-- A quest done after others at the same place (task.afterQuestIds): A-Me 01's escort starts in U'cha's cave, so
-- with The Mighty U'cha in the log it waits until U'cha is dead. A quest not in the log holds nothing back.
local function isWaitingForOtherQuest(task)
	local log = task and task.afterQuestIds and scanQuestLog()
	for _, questId in ipairs(log and task.afterQuestIds or {}) do
		if log[questId] and not log[questId].complete then
			return true
		end
	end
	return false
end
QuestState.isWaitingForOtherQuest = isWaitingForOtherQuest

local function isTaskRequired(task)
	return task and not task.optional and not isRandomDropPending(task) and not isReputationBlocked(task)
		and not isParentWindowMissed(task)
end

-- The player's skills by name, read once until SKILL_LINES_CHANGED. nil while a collapsed header hides some of
-- them, or without the API: then no quest is hidden for a skill that may be there.
local playerSkills, playerSkillsRead

local function readPlayerSkills()
	if playerSkillsRead then
		return playerSkills
	end
	playerSkillsRead = true
	playerSkills = nil
	if not GetNumSkillLines or not GetSkillLineInfo then
		return nil
	end
	local skills = {}
	for index = 1, GetNumSkillLines() do
		local name, isHeader, isExpanded, rank = GetSkillLineInfo(index)
		if isHeader and not isExpanded then
			return nil
		end
		if name and not isHeader then
			skills[name] = rank or 0
		end
	end
	playerSkills = skills
	return skills
end

function QuestState.invalidateSkills()
	playerSkillsRead = false
end

-- False for a quest needing a profession the player lacks (Liquid Stone without Alchemy), unless it is in the log.
local function hasRequiredSkill(questId)
	local required = addon.QUEST_SKILLS and addon.QUEST_SKILLS[questId]
	if not required or scanQuestLog()[questId] then
		return true
	end
	local skills = readPlayerSkills()
	return not skills or (skills[required[1]] ~= nil and skills[required[1]] >= required[2])
end
QuestState.hasRequiredSkill = hasRequiredSkill

-- The quest pack (sql/*_quest_pack_*.sql, Guides/QuestPack.lua) exists only on servers that applied it. Each pack
-- has quest items of its own (task.packItem): the server answers an item query only for items it knows, so the
-- pack's quests are offered once GetItemInfo knows its item. The query goes out once per item; the client keeps
-- the answer in its item cache between sessions. In the log, a quest exists whatever the cache says.
local packQueried = {}
local packTooltip

function QuestState.isPackInstalled(itemId)
	if not itemId then
		return true
	end
	if GetItemInfo and GetItemInfo(itemId) then
		return true
	end
	if not packQueried[itemId] and CreateFrame then
		packQueried[itemId] = true
		packTooltip = packTooltip or CreateFrame("GameTooltip", "AzerothQuestPackScanTooltip", UIParent, "GameTooltipTemplate")
		packTooltip:SetOwner(UIParent, "ANCHOR_NONE")
		pcall(packTooltip.SetHyperlink, packTooltip, "item:" .. itemId)
		packTooltip:Hide()
	end
	return false
end

-- An NPC mod-individual-progression shows only from (or until) some progression stage (addon.PROGRESSION_NPCS):
-- Jessica Chambers, the innkeeper at Light's Hope Chapel, only after Ahn'Qiraj. The stage comes from the hidden
-- quests the module rewards (ProgressionTab).
local function isNpcHidden(name)
	local window = name and addon.PROGRESSION_NPCS and addon.PROGRESSION_NPCS[name]
	if not window then
		return false
	end
	local stage = addon.ProgressionTab and addon.ProgressionTab.getStage() or 0
	return stage < window[1] or stage >= window[2]
end
QuestState.isNpcHidden = isNpcHidden

taskIsPlayerRaceAvailable = function(task)
	if not task then
		return false
	end
	if task.packItem and not QuestState.isPackInstalled(task.packItem)
		and not (task.questId and scanQuestLog()[task.questId]) then
		return false
	end
	-- Above the quest's highest level (quest_template_addon.MaxLevel) the server no longer offers it: Witherbark
	-- Cruelty stops at 49, and a level 51 was sent to its giver. One already in the log is still done.
	-- Its giver not shown at the player's progression stage: not offered.
	local giver = task.pickupWaypoint and (task.pickupWaypoint.title or task.pickupWaypoint.text)
	if giver and isNpcHidden(giver) and not (task.questId and scanQuestLog()[task.questId]) then
		return false
	end
	local maxLevel = task.questId and addon.QUEST_MAX_LEVELS and addon.QUEST_MAX_LEVELS[task.questId]
	if maxLevel and (UnitLevel and UnitLevel("player") or 1) > maxLevel and not scanQuestLog()[task.questId] then
		return false
	end
	if task.questId and not hasRequiredSkill(task.questId) then
		return false
	end
	if task.races then
		local _, playerRace = UnitRace("player")
		local raceMatches = false
		for _, race in ipairs(task.races) do
			if race == playerRace then
				raceMatches = true
				break
			end
		end
		if not raceMatches then
			return false
		end
	end
	if task.classes then
		local _, playerClass = UnitClass("player")
		local classMatches = false
		for _, class in ipairs(task.classes) do
			if class == playerClass then
				classMatches = true
				break
			end
		end
		if not classMatches then
			return false
		end
	end
	return true
end

local function areTaskPrerequisitesMet(task)
	for _, prerequisiteQuestId in ipairs(task.prerequisiteQuestIds or {}) do
		if not isQuestCompleted(prerequisiteQuestId) then
			return false
		end
	end

	-- Quests offered only while a parent quest is in the log (server PrevQuestID < 0).
	if task.activeParentQuestIds and #task.activeParentQuestIds > 0 then
		local questLog = scanQuestLog()
		for _, parentQuestId in ipairs(task.activeParentQuestIds) do
			if not questLog[parentQuestId] then
				return false
			end
		end
	end

	local anyPrerequisiteQuestIds = task.prerequisiteQuestAnyIds
	if anyPrerequisiteQuestIds and #anyPrerequisiteQuestIds > 0 then
		for _, prerequisiteQuestId in ipairs(anyPrerequisiteQuestIds) do
			if isQuestCompleted(prerequisiteQuestId) then
				return true
			end
		end
		return false
	end

	return true
end

local function getQuestMonsterTargetName(objectiveText)
	if type(objectiveText) ~= "string" then
		return nil
	end
	local objectiveName = objectiveText:match("^(.-):%s*%d+%s*/%s*%d+")
	if not objectiveName then
		return nil
	end
	local targetName = objectiveName:match("^[Kk]ill%s+%d+%s+(.+)$")
		or objectiveName:match("^[Ss]lay%s+%d+%s+(.+)$")
	if not targetName and objectiveName:match("%s+[Ss]lain$") then
		targetName = objectiveName:gsub("%s+[Ss]lain$", "")
	elseif not targetName and objectiveName:match("%s+[Kk]illed$") then
		targetName = objectiveName:gsub("%s+[Kk]illed$", "")
	end
	if not targetName then
		return nil
	end
	targetName = targetName:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	targetName = targetName:gsub("[\r\n]", " "):gsub('"', "")
	targetName = targetName:match("^%s*(.-)%s*$")
	return targetName ~= "" and targetName or nil
end

local readQuestLogDetails

local function findQuestLogEntry(questId)
	if not GetNumQuestLogEntries or not GetQuestLogTitle then
		return nil
	end
	local cache = getFrameCache()
	if cache and cache.entries[questId] ~= nil then
		return cache.entries[questId] or nil
	end
	local logged = scanQuestLog()[questId]
	local entry = logged and readQuestLogDetails(questId, logged.index) or nil
	if cache then
		cache.entries[questId] = entry or false
	end
	return entry
end

-- Objectives and kill targets of the quest at a quest log index.
readQuestLogDetails = function(questId, questLogIndex)
	do
		local title, isHeader, isComplete = readQuestLogEntry(questLogIndex)
		if title and not isHeader then
			local objectives = {}
			local monsterTargetName
			local monsterNames = {}
			local collectTarget
			local objectiveCount = 0
			local allObjectivesComplete = true
			if GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
				for objectiveIndex = 1, GetNumQuestLeaderBoards(questLogIndex) do
					local objectiveText, objectiveType, objectiveComplete =
						GetQuestLogLeaderBoard(objectiveIndex, questLogIndex)
					objectiveCount = objectiveCount + 1
					if objectiveComplete ~= true then
						allObjectivesComplete = false
					end
					if objectiveText and objectiveText ~= "" then
						table.insert(objectives, objectiveText)
						-- An objective without a count (Traverse Dun Algaz) says only here that it is done.
						if objectiveComplete then
							objectives.done = objectives.done or {}
							objectives.done[objectiveText] = true
						end
					end
					if objectiveType == "monster" then
						local name = getQuestMonsterTargetName(objectiveText)
						if name then
							monsterNames[#monsterNames + 1] = name
						end
						if not objectiveComplete then
							monsterTargetName = monsterTargetName or name
						end
					elseif objectiveType == "item" and not objectiveComplete and objectiveText then
						collectTarget = collectTarget or objectiveText:match("^(.-):%s*%d")
					end
				end
			end
			-- Targeting by the first word ("Torn") is only safe when no other kill objective of the
			-- quest shares it; otherwise it would pick a finished one (Torn Fin Tidehunter).
			local targetPrefix = monsterTargetName and monsterTargetName:match("^(%S+)")
			local prefixShared = false
			for _, name in ipairs(monsterNames) do
				if name ~= monsterTargetName and name:match("^(%S+)") == targetPrefix then
					prefixShared = true
				end
			end
			local byPrefix = monsterTargetName and not prefixShared or false
			-- With no kill objective left, target the mobs that drop the next item to collect
			-- (QuestTargets.lua), such as the Torn Fin murlocs for Farren's Proof's Murloc Heads.
			local alternates
			local drops = not monsterTargetName and collectTarget and addon.QUEST_ITEM_DROPS
				and addon.QUEST_ITEM_DROPS[questId] and addon.QUEST_ITEM_DROPS[questId][collectTarget]
			if drops and drops[1] then
				-- A shared name start ("Torn Fin") goes first: /target picks the nearest of them all,
				-- where trying the names in turn would pick a farther first name over a closer mob.
				monsterTargetName, byPrefix, alternates = drops.prefix or drops[1], false, {}
				for index = drops.prefix and 1 or 2, #drops do
					alternates[#alternates + 1] = drops[index]
				end
			end
			return {
				isComplete = isComplete,
				objectivesComplete = objectiveCount > 0 and allObjectivesComplete,
				objectives = objectives,
				monsterTargetName = monsterTargetName,
				monsterTargetByPrefix = byPrefix,
				monsterTargetAlternates = alternates,
			}
		end
	end
end

addon._questItemContext = {
	isQuestSatisfied = isQuestSatisfied,
	findQuestLogEntry = findQuestLogEntry,
	readQuestLogEntry = readQuestLogEntry,
}

local function getQuestTaskState(task)
	local questIds = task.questIds or (task.questId and {task.questId})
	if not questIds then
		return "note", {}, false
	end
	if isTaskSuperseded(task) then
		return "done", {}, false
	end
	if isPrerequisiteSkipped(task) then
		return "skipped", {}, false
	end

	local completeCount, skippedCount, turnInCount, activeCount = 0, 0, 0, 0
	local objectives = {}
	local monsterTargetName, monsterTargetByPrefix, monsterTargetAlternates
	for _, questId in ipairs(questIds) do
		if isQuestCompleted(questId) or isRewardLearned(questId) then
			completeCount = completeCount + 1
		elseif isQuestSkipped(questId) then
			skippedCount = skippedCount + 1
		else
			local questLogEntry = findQuestLogEntry(questId)
			if questLogEntry then
				if questLogEntry.isComplete == 1 or questLogEntry.isComplete == true
					or questLogEntry.objectivesComplete then
					turnInCount = turnInCount + 1
				else
					activeCount = activeCount + 1
					if not monsterTargetName and questLogEntry.monsterTargetName then
						monsterTargetName = questLogEntry.monsterTargetName
						monsterTargetByPrefix = questLogEntry.monsterTargetByPrefix
						monsterTargetAlternates = questLogEntry.monsterTargetAlternates
					end
				end
				for _, objective in ipairs(questLogEntry.objectives) do
					table.insert(objectives, objective)
					if questLogEntry.objectives.done and questLogEntry.objectives.done[objective] then
						objectives.done = objectives.done or {}
						objectives.done[objective] = true
					end
				end
			end
		end
	end

	if completeCount + skippedCount == #questIds then
		if skippedCount > 0 then
			return "skipped", objectives, false
		end
		return "done", objectives, false
	elseif turnInCount > 0 and completeCount + turnInCount == #questIds then
		return "turnin", objectives, false
	elseif activeCount > 0 or turnInCount > 0 then
		-- The fourth value says whether the kill button may fall back to the name's first word; the
		-- fifth lists other mobs to try (more droppers of the item to collect).
		return "active", objectives, monsterTargetName, monsterTargetByPrefix, monsterTargetAlternates
	end
	local level = UnitLevel("player") or 1
	if task.minLevel and level < task.minLevel then
		-- The item that starts it already in the bags: its fight is done, so the level lead no longer holds it back,
		-- only the server's level. Margol's Horn, looted from the level 48 elite, waited for 46 at 43.
		local starter = task.startItemId or task.startItem
		local carried = starter and GetItemCount and GetItemCount(starter) > 0
		if not (carried and level >= (task.serverMinLevel or task.minLevel)) then
			return "locked", objectives, false
		end
	end
	if not areTaskPrerequisitesMet(task) then
		return "locked", objectives, false
	end
	return "pickup", objectives, false
end

-- What the addon knows about one quest, for /aq quest: each source of completion separately.
function QuestState.describeQuest(questId)
	local db = state.db or {}
	return {
		serverCompleted = completedCache[questId] == true,
		serverListReceived = serverListReceivedAt ~= nil,
		recordedTurnIn = (db.completedQuests or {})[questId] == true,
		completedOnce = (db.completedOnceQuests or {})[questId] == true,
		skipped = isQuestSkipped(questId) == true,
		inQuestLog = scanQuestLog()[questId] ~= nil,
	}
end

-- Number of quests in the server's completed list (for /aq debug).
function QuestState.countServerCompleted()
	local count = 0
	for _ in pairs(completedCache) do
		count = count + 1
	end
	return count
end

QuestState.isQuestCompleted = isQuestCompleted

-- Completed by the server's own record only (no remembered turn-ins): for hidden marker quests the
-- server can take back, such as mod-individual-progression's stage quests.
function QuestState.isServerCompleted(questId)
	if IsQuestFlaggedCompleted and IsQuestFlaggedCompleted(questId) then
		return true
	end
	return completedCache[questId] == true
end
QuestState.isQuestSkipped = isQuestSkipped
QuestState.isQuestSatisfied = isQuestSatisfied
QuestState.isTaskSuperseded = isTaskSuperseded
QuestState.isPrerequisiteSkipped = isPrerequisiteSkipped
QuestState.refreshCompletedCache = refreshCompletedCache
QuestState.requestCompletedQuests = requestCompletedQuests
QuestState.reconcileCompletedQuests = reconcileCompletedQuests
QuestState.readQuestLogEntry = readQuestLogEntry
QuestState.scanQuestLog = scanQuestLog

-- The quest log holds 25 quests; taking a new one with it full fails.
QuestState.MAX_LOGGED_QUESTS = 25
function QuestState.getQuestLogCount()
	local count = 0
	for _ in pairs(scanQuestLog()) do
		count = count + 1
	end
	return count
end

function QuestState.isQuestLogFull()
	return QuestState.getQuestLogCount() >= QuestState.MAX_LOGGED_QUESTS
end

-- From this many quests the tracker names quests to abandon (Steps.lua).
QuestState.LOG_ALMOST_FULL = 23
-- Room to take a quest for later: with it the log stays below the point where the tracker asks to abandon
-- quests. Zanzil's Secret was offered for later, and once taken named as the quest to abandon.
function QuestState.hasRoomForLater()
	return QuestState.getQuestLogCount() + 1 < QuestState.LOG_ALMOST_FULL
end
QuestState.isQuestReadyToTurnIn = isQuestReadyToTurnIn
QuestState.invalidateFrameCache = invalidateFrameCache
QuestState.trackQuestLogChanges = trackQuestLogChanges

-- Grey for the player: more than GetQuestGreenRange() levels below them, as the quest log colours it.
-- Quest levels come from QuestLevels.lua; a scaling (-1) or unknown level is never grey.
-- Seconds left on a timed quest in the log (GetQuestTimers lists one entry per running timer and
-- GetQuestIndexForTimer gives its quest log index), or nil when the quest has no running timer.
function QuestState.getQuestTimeLeft(questId)
	if not GetQuestTimers or not GetQuestIndexForTimer or not GetQuestLogTitle then
		return nil
	end
	local timers = {GetQuestTimers()}
	for timerIndex, seconds in ipairs(timers) do
		local questLogIndex = GetQuestIndexForTimer(timerIndex)
		if questLogIndex then
			local _, _, _, loggedQuestId = readQuestLogEntry(questLogIndex)
			if loggedQuestId == questId then
				return tonumber(seconds)
			end
		end
	end
end

-- The level a quest in progress waits for, or nil: a red quest in the log waits for its own minLevel, as does
-- a delivery taken or handed in among creatures well above its minimum level (QUEST_WAIT_TO_HAND_IN),
-- and one done together with another (task.companionTask, from doWithQuestId) waits for that one's,
-- whatever its state. With the Small Brass Key in the bags The Hidden Key was ready to hand in at 33,
-- sending the player into Kurzen's Compound before Colonel Kurzen (35) could be done there.
function QuestState.getWaitLevel(task, status)
	local level = UnitLevel("player") or 1
	if status == "active" and task.minLevel and level < task.minLevel then
		return task.minLevel
	end
	-- The Hermit is ready to hand in as soon as it is taken, but Abercrombie stands among level 28 mobs; so is
	-- Deliveries to Sven, with the supplies Elaine Carevin hands over, for Sven on the Duskwood coast.
	if status == "turnin" and task.minLevel and level < task.minLevel and task.questId
		and addon.QUEST_WAIT_TO_HAND_IN and addon.QUEST_WAIT_TO_HAND_IN[task.questId] then
		return task.minLevel
	end
	local companion = task.companionTask
	if companion and status ~= "done" and status ~= "skipped" and companion.minLevel and level < companion.minLevel then
		return companion.minLevel
	end
end

-- The XP a quest gives the player, as the server works it out (Quest::XPValue, quest XP rate 1): the quest's
-- XP at its own level (addon.QUEST_XP) times 2 * (quest level - player level) + 20, kept within 1..10, over 10,
-- rounded to 5, 10, 25 or 50. A level 40 quest worth 6550 gives a level 42 player all of it (the factor is 10 up
-- to 5 levels above the quest); at level 47 the factor is 6: 3950. Nil for a quest without the data.
local function roundQuestXP(xp)
	local floor = math.floor
	if xp <= 100 then
		return 5 * floor((xp + 2) / 5)
	elseif xp <= 500 then
		return 10 * floor((xp + 5) / 10)
	elseif xp <= 1000 then
		return 25 * floor((xp + 12) / 25)
	end
	return 50 * floor((xp + 25) / 50)
end

function QuestState.getQuestXP(questId, playerLevel)
	local base = addon.QUEST_XP and addon.QUEST_XP[questId]
	local questLevel = addon.QUEST_LEVELS and addon.QUEST_LEVELS[questId]
	if not base or not questLevel or questLevel <= 0 then
		return nil
	end
	playerLevel = playerLevel or (UnitLevel and UnitLevel("player")) or 1
	local factor = math.max(1, math.min(10, 2 * (questLevel - playerLevel) + 20))
	return roundQuestXP(math.floor(factor * base / 10))
end

-- The XP of the quests in the log ready to hand in: total, how many, and how many without the data.
function QuestState.getReadyTurnInXP()
	local total, count, unknown = 0, 0, 0
	for questId, logged in pairs(scanQuestLog()) do
		if logged.complete then
			local xp = QuestState.getQuestXP(questId)
			if xp then
				total, count = total + xp, count + 1
			else
				unknown = unknown + 1
			end
		end
	end
	return total, count, unknown
end

function QuestState.isQuestTrivial(questId)
	local questLevel = addon.QUEST_LEVELS and addon.QUEST_LEVELS[questId]
	if not questLevel or questLevel <= 0 then
		return false
	end
	local greenRange = GetQuestGreenRange and GetQuestGreenRange() or 8
	return (UnitLevel("player") or 1) - questLevel > greenRange
end

-- Called when a reward is taken (GetQuestReward); the quest is still in the log at that moment.
function QuestState.recordTurnIn(questTitle)
	if not questTitle or not GetNumQuestLogEntries or not GetQuestLogTitle then
		return
	end
	for questLogIndex = 1, GetNumQuestLogEntries() do
		local title, isHeader, _, questId = readQuestLogEntry(questLogIndex)
		if title == questTitle and not isHeader and questId then
			recentTurnIns[questId] = GetTime and GetTime() or 0
			return questId
		end
	end
end
QuestState.isTaskCompleted = isTaskCompleted
QuestState.isTaskRequired = isTaskRequired
QuestState.isParentWindowMissed = isParentWindowMissed
QuestState.isRandomDropPending = isRandomDropPending
QuestState.isReputationBlocked = isReputationBlocked
QuestState.taskIsPlayerRaceAvailable = taskIsPlayerRaceAvailable
QuestState.areTaskPrerequisitesMet = areTaskPrerequisitesMet
QuestState.getQuestMonsterTargetName = getQuestMonsterTargetName
QuestState.findQuestLogEntry = findQuestLogEntry
QuestState.getQuestTaskState = getQuestTaskState
